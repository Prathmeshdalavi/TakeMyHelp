package com.helper_backend.modules.auth.controller;

import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.helper_backend.common.api.ApiResponse;
import com.helper_backend.common.util.PhoneNumbers;
import com.helper_backend.modules.auth.dto.AuthResponse;
import com.helper_backend.modules.auth.dto.VerifyWidgetRequest;
import com.helper_backend.modules.auth.service.AuthService;
import com.helper_backend.modules.auth.service.Msg91TokenVerifier;
import com.helper_backend.modules.auth.service.StaffAuthService;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;

/** Sign-in for apps that let MSG91's OTP widget send and check the code. */
@RestController
@RequestMapping("/api/v1/auth")
public class WidgetAuthController {

	private final AuthService auth;
	private final Msg91TokenVerifier msg91;

	private final StaffAuthService staff;

	public WidgetAuthController(AuthService auth, StaffAuthService staff, Msg91TokenVerifier msg91) {
		this.auth = auth;
		this.staff = staff;
		this.msg91 = msg91;
	}

	@PostMapping("/verify-widget")
	public ApiResponse<AuthResponse> verifyWidget(@Valid @RequestBody VerifyWidgetRequest req,
			HttpServletRequest http) {
		auth.limitVerify(req.phone(), http.getRemoteAddr());
		msg91.confirm(req.phone(), req.accessToken());
		return ApiResponse.ok(auth.signIn(PhoneNumbers.toE164(req.phone()), req.name(), req.email()));
	}

	/** The expert app's counterpart. Name and email are ignored: onboarding collects them. */
	@PostMapping("/worker/verify-widget")
	public ApiResponse<AuthResponse> verifyWorkerWidget(@Valid @RequestBody VerifyWidgetRequest req,
			HttpServletRequest http) {
		auth.limitVerify(req.phone(), http.getRemoteAddr());
		msg91.confirm(req.phone(), req.accessToken());
		return ApiResponse.ok(staff.signInExpert(PhoneNumbers.toE164(req.phone())));
	}
}
