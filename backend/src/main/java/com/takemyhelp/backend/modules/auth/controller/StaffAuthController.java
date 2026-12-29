package com.takemyhelp.backend.modules.auth.controller;

import java.util.Map;

import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.takemyhelp.backend.common.api.ApiResponse;
import com.takemyhelp.backend.modules.auth.dto.AuthResponse;
import com.takemyhelp.backend.modules.auth.dto.CheckPhoneRequest;
import com.takemyhelp.backend.modules.auth.dto.OtpCodeRequest;
import com.takemyhelp.backend.modules.auth.dto.VerifyWidgetRequest;
import com.takemyhelp.backend.modules.auth.service.StaffAuthService;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;

/** send-otp, refresh and logout are shared with the customer app. */
@RestController
@RequestMapping("/api/v1/auth")
public class StaffAuthController {

	private final StaffAuthService auth;

	public StaffAuthController(StaffAuthService auth) {
		this.auth = auth;
	}

	@PostMapping("/worker/check-phone")
	public ApiResponse<Map<String, Boolean>> checkPhone(@Valid @RequestBody CheckPhoneRequest req,
			HttpServletRequest http) {
		return ApiResponse.ok(auth.expertStatus(req.phone(), http.getRemoteAddr()));
	}

	@PostMapping("/worker/verify-otp")
	public ApiResponse<AuthResponse> worker(@Valid @RequestBody OtpCodeRequest req, HttpServletRequest http) {
		return ApiResponse.ok(auth.verifyExpert(req, http.getRemoteAddr()));
	}

	/** Worker sign-in after MSG91's widget checked the code in the app. */
	@PostMapping("/worker/verify-widget")
	public ApiResponse<AuthResponse> workerWidget(@Valid @RequestBody VerifyWidgetRequest req,
			HttpServletRequest http) {
		return ApiResponse.ok(auth.verifyExpertWidget(req, http.getRemoteAddr()));
	}

	@PostMapping("/admin/verify-otp")
	public ApiResponse<AuthResponse> admin(@Valid @RequestBody OtpCodeRequest req, HttpServletRequest http) {
		return ApiResponse.ok(auth.verifyAdmin(req, http.getRemoteAddr()));
	}
}
