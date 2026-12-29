package com.takemyhelp.backend.modules.auth.dto;

import com.takemyhelp.backend.common.util.PhoneNumbers;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record CheckPhoneRequest(
		@NotBlank(message = "Phone number is required")
		@Pattern(regexp = PhoneNumbers.NATIONAL_REGEX, message = "Enter a valid 10-digit mobile number")
		String phone) {
}
