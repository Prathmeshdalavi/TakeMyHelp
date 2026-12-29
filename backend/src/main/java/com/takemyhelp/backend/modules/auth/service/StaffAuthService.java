package com.takemyhelp.backend.modules.auth.service;

import java.time.Clock;
import java.time.Duration;
import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.takemyhelp.backend.common.audit.Audit;
import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;
import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.common.util.PhoneNumbers;
import com.takemyhelp.backend.config.PlatformProperties;
import com.takemyhelp.backend.modules.auth.dto.AuthResponse;
import com.takemyhelp.backend.modules.auth.dto.OtpCodeRequest;
import com.takemyhelp.backend.modules.auth.dto.VerifyWidgetRequest;
import com.takemyhelp.backend.modules.auth.service.TokenService.TokenPair;
import com.takemyhelp.backend.modules.user.domain.User;
import com.takemyhelp.backend.modules.user.domain.UserRole;
import com.takemyhelp.backend.modules.user.service.UserService;

/** Phone + OTP sign-in for the expert app and for administrators. */
@Service
public class StaffAuthService {

	private static final Duration HOUR = Duration.ofHours(1);

	private final UserService users;
	private final OtpService otp;
	private final TokenService tokens;
	private final RateLimiter limiter;
	private final Db db;
	private final Audit audit;
	private final PlatformProperties props;
	private final Clock clock;
	private final Msg91TokenVerifier msg91;

	/** Off for now: any number may sign up with an OTP. Set app.expert-whitelist.enforced=true to require the approved list again. */
	@Value("${app.expert-whitelist.enforced:false}")
	private boolean whitelistEnforced;

	void setWhitelistEnforced(boolean enforced) {
		this.whitelistEnforced = enforced;
	}

	public StaffAuthService(UserService users, OtpService otp, TokenService tokens, RateLimiter limiter, Db db,
			Audit audit, PlatformProperties props, Clock clock, Msg91TokenVerifier msg91) {
		this.users = users;
		this.otp = otp;
		this.tokens = tokens;
		this.limiter = limiter;
		this.db = db;
		this.audit = audit;
		this.props = props;
		this.clock = clock;
		this.msg91 = msg91;
	}

	/** registered: the worker finished sign-up before. allowed: the office approved this number (or they are registered). */
	public Map<String, Boolean> expertStatus(String phone, String ip) {
		limiter.hit("wchk-ip", ip, 30, Duration.ofMinutes(10));
		limiter.hit("wchk-phone", phone, 10, Duration.ofMinutes(10));
		String e164 = PhoneNumbers.toE164(phone);
		boolean registered = db.count("SELECT count(*) FROM experts e JOIN users u ON u.id = e.user_id "
				+ "WHERE u.phone_e164 = ? AND e.profile_completed_at IS NOT NULL", e164) > 0;
		return Map.of("registered", registered, "allowed", registered || mayRegister(e164));
	}

	/** An expert row already exists, or the office put the number on the list. */
	private boolean mayRegister(String e164) {
		return !whitelistEnforced || db.count("SELECT count(*) FROM experts e JOIN users u ON u.id = e.user_id WHERE u.phone_e164 = ?", e164) > 0
				|| db.count("SELECT count(*) FROM expert_whitelist WHERE phone_e164 = ?", e164) > 0;
	}

	@Transactional(noRollbackFor = ApiException.class)
	public AuthResponse verifyExpert(OtpCodeRequest req, String ip) {
		String phone = check(req.phone(), ip);
		var challenge = otp.verifyCode(phone, req.otp());
		AuthResponse response = signInExpert(phone);
		otp.consume(challenge);
		return response;
	}

	/** Same sign-in, after MSG91's widget checked the code and the server confirmed the token with MSG91. */
	@Transactional
	public AuthResponse verifyExpertWidget(VerifyWidgetRequest req, String ip) {
		String phone = check(req.phone(), ip);
		msg91.confirm(req.phone(), req.accessToken());
		return signInExpert(phone);
	}

	/** Only experts who already exist, and numbers the office approved, may sign in or sign up. */
	private AuthResponse signInExpert(String phone) {
		if (!mayRegister(phone)) {
			throw new ApiException(ErrorCode.FORBIDDEN,
					"Your number is not approved yet. Please contact the TakeMyHelp office.");
		}
		User user = users.findByPhone(phone)
				.orElseGet(() -> users.createAccount(phone, UserRole.CUSTOMER, clock.instant()));
		requireActive(user);
		int created = db.update("INSERT INTO experts (user_id, code) VALUES (?, 'TMH-' || nextval('expert_code_seq')) "
				+ "ON CONFLICT (user_id) DO NOTHING", user.getId());
		db.update("UPDATE expert_whitelist SET used_at = now() WHERE phone_e164 = ? AND used_at IS NULL", phone);
		db.update("UPDATE expert_referrals SET status = 'Joined' WHERE phone_e164 = ? AND status = 'Invited'", phone);
		return respond(user, UserRole.HELPER, created == 1);
	}

	@Transactional(noRollbackFor = ApiException.class)
	public AuthResponse verifyAdmin(OtpCodeRequest req, String ip) {
		String phone = check(req.phone(), ip);
		var challenge = otp.verifyCode(phone, req.otp());
		boolean allowed = props.admin().phones().contains(req.phone());
		User user = users.findByPhone(phone).orElse(null);
		if (!allowed) {
			otp.consume(challenge);
			throw new ApiException(ErrorCode.FORBIDDEN, "Administrator access is not available for this number");
		}
		if (user == null) {
			user = users.createAccount(phone, UserRole.ADMIN, clock.instant());
		} else if (user.getRole() != UserRole.ADMIN) {
			user = users.promoteToAdmin(user.getId());
		}
		requireActive(user);
		otp.consume(challenge);
		audit.record(user.getId(), "ADMIN_SIGN_IN", "user", user.getId(), null);
		return respond(user, UserRole.ADMIN, false);
	}

	private String check(String nationalPhone, String ip) {
		limiter.hit("ver-ip", ip, 60, HOUR);
		limiter.hit("ver-phone", nationalPhone, 15, HOUR);
		return PhoneNumbers.toE164(nationalPhone);
	}

	private static void requireActive(User user) {
		if (!user.isActive()) {
			throw new ApiException(ErrorCode.FORBIDDEN, "This account is unavailable");
		}
	}

	private AuthResponse respond(User user, UserRole audience, boolean isNew) {
		TokenPair pair = tokens.issue(user, audience);
		return new AuthResponse(pair.accessToken(), pair.refreshToken(), "Bearer", pair.expiresInSeconds(), isNew,
				users.toResponse(user));
	}
}
