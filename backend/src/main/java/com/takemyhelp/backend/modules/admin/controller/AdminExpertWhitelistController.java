package com.takemyhelp.backend.modules.admin.controller;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.takemyhelp.backend.common.api.ApiResponse;
import com.takemyhelp.backend.common.security.CurrentUser;
import com.takemyhelp.backend.common.util.PhoneNumbers;
import com.takemyhelp.backend.modules.admin.service.AdminService;
import com.takemyhelp.backend.modules.admin.service.ExpertWhitelistService;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/** The office approves worker phone numbers here; only those numbers can sign up in the worker app. */
@RestController
@RequestMapping("/api/v1/admin/expert-whitelist")
public class AdminExpertWhitelistController {

	public record Entry(
			@NotBlank @Pattern(regexp = PhoneNumbers.NATIONAL_REGEX, message = "Enter a valid 10-digit mobile number") String phone,
			@Size(max = 60) String name, @Size(max = 200) String note) {
	}

	private final AdminService admin;
	private final ExpertWhitelistService whitelist;

	public AdminExpertWhitelistController(AdminService admin, ExpertWhitelistService whitelist) {
		this.admin = admin;
		this.whitelist = whitelist;
	}

	@GetMapping
	public ApiResponse<List<Map<String, Object>>> list(@AuthenticationPrincipal Jwt jwt) {
		caller(jwt);
		return ApiResponse.ok(whitelist.list());
	}

	@PostMapping
	public ApiResponse<Void> add(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Entry req) {
		whitelist.add(caller(jwt), req.phone(), req.name(), req.note());
		return ApiResponse.ok(null);
	}

	@DeleteMapping("/{phone}")
	public ApiResponse<Void> remove(@AuthenticationPrincipal Jwt jwt, @PathVariable String phone) {
		if (!phone.matches(PhoneNumbers.NATIONAL_REGEX)) {
			throw new com.takemyhelp.backend.common.exception.ApiException(
					com.takemyhelp.backend.common.exception.ErrorCode.VALIDATION_FAILED, "Enter a valid 10-digit mobile number");
		}
		whitelist.remove(caller(jwt), phone);
		return ApiResponse.ok(null);
	}

	private UUID caller(Jwt jwt) {
		UUID id = CurrentUser.id(jwt);
		admin.guard(id);
		return id;
	}
}
