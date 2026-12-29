package com.takemyhelp.backend.modules.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import com.takemyhelp.backend.common.audit.Audit;
import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;
import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.config.PlatformProperties;
import com.takemyhelp.backend.modules.auth.dto.VerifyWidgetRequest;
import com.takemyhelp.backend.modules.auth.service.TokenService.TokenPair;
import com.takemyhelp.backend.modules.user.domain.User;
import com.takemyhelp.backend.modules.user.domain.UserRole;
import com.takemyhelp.backend.modules.user.dto.UserResponse;
import com.takemyhelp.backend.modules.user.service.UserService;

class StaffAuthServiceTest {

	private static final String PHONE = "9876543210";
	private static final String E164 = "+919876543210";
	private static final Instant NOW = Instant.parse("2026-12-29T10:00:00Z");

	private final UserService users = mock(UserService.class);
	private final TokenService tokens = mock(TokenService.class);
	private final Db db = mock(Db.class);
	private final Msg91TokenVerifier msg91 = mock(Msg91TokenVerifier.class);
	private StaffAuthService service;

	@BeforeEach
	void setUp() {
		service = new StaffAuthService(users, mock(OtpService.class), tokens, mock(RateLimiter.class), db,
				mock(Audit.class), mock(PlatformProperties.class), Clock.fixed(NOW, ZoneOffset.UTC), msg91);
		service.setWhitelistEnforced(true);
		when(tokens.issue(any(), any())).thenReturn(new TokenPair("access", "refresh", 900));
		when(users.toResponse(any())).thenReturn(new UserResponse(UUID.randomUUID(), null, PHONE, null, NOW));
	}

	private void experts(long existingExpertRows, long whitelistRows) {
		when(db.count(contains("FROM experts e JOIN users u ON u.id = e.user_id WHERE"), eq(E164)))
				.thenReturn(existingExpertRows);
		when(db.count(contains("FROM expert_whitelist"), eq(E164))).thenReturn(whitelistRows);
	}

	private static VerifyWidgetRequest request() {
		return new VerifyWidgetRequest(PHONE, "jwt", null, null);
	}

	@Test
	void anUnlistedNumberCannotSignUpAsAWorker() {
		experts(0, 0);

		assertThatThrownBy(() -> service.verifyExpertWidget(request(), "1.2.3.4")).isInstanceOf(ApiException.class)
				.extracting("code").isEqualTo(ErrorCode.FORBIDDEN);
		verify(users, never()).createAccount(anyString(), any(), any());
		verifyNoInteractions(tokens);
	}

	@Test
	void anApprovedNumberSignsUpAndIsMarkedUsed() {
		experts(0, 1);
		when(users.findByPhone(E164)).thenReturn(Optional.empty());
		User created = User.newCustomer(E164, null, null, NOW);
		when(users.createAccount(E164, UserRole.CUSTOMER, NOW)).thenReturn(created);
		when(db.update(contains("INSERT INTO experts"), any())).thenReturn(1);

		var res = service.verifyExpertWidget(request(), "1.2.3.4");

		assertThat(res.accessToken()).isEqualTo("access");
		assertThat(res.isNewUser()).isTrue();
		verify(db).update(contains("UPDATE expert_whitelist SET used_at"), eq(E164));
	}

	@Test
	void anExistingWorkerStillSignsInWithoutBeingListed() {
		experts(1, 0);
		User existing = User.newCustomer(E164, null, null, NOW);
		when(users.findByPhone(E164)).thenReturn(Optional.of(existing));
		when(db.update(contains("INSERT INTO experts"), any())).thenReturn(0);

		var res = service.verifyExpertWidget(request(), "1.2.3.4");

		assertThat(res.isNewUser()).isFalse();
	}

	@Test
	void aRefusedMsg91TokenStopsEverything() {
		doThrow(new ApiException(ErrorCode.OTP_INVALID, "no")).when(msg91).confirm(PHONE, "jwt");

		assertThatThrownBy(() -> service.verifyExpertWidget(request(), "1.2.3.4")).extracting("code")
				.isEqualTo(ErrorCode.OTP_INVALID);
		verifyNoInteractions(tokens);
	}

	@Test
	void checkPhoneTellsWhetherTheNumberIsAllowed() {
		experts(0, 1);
		when(db.count(contains("profile_completed_at IS NOT NULL"), eq(E164))).thenReturn(0L);

		var status = service.expertStatus(PHONE, "1.2.3.4");

		assertThat(status).containsEntry("registered", false).containsEntry("allowed", true);
	}
}
