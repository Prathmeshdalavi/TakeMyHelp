package com.takemyhelp.backend.modules.auth.dto;

import com.takemyhelp.backend.common.util.PhoneNumbers;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/** Like {@link VerifyOtpRequest}, with the MSG91 widget's access token in place of the code. */
public record VerifyWidgetRequest(
		@NotBlank(message = "Phone number is required")
		@Pattern(regexp = PhoneNumbers.NATIONAL_REGEX, message = "Enter a valid 10-digit mobile number")
		String phone,

		@NotBlank(message = "Access token is required")
		@Size(max = 4096, message = "Access token is too long")
		String accessToken,

		@Size(max = 60, message = "Name must be at most 60 characters")
		@Pattern(regexp = "^[^0-9]*$", message = "Name cannot contain digits")
		String name,

		@Size(max = 254, message = "Email is too long")
		String email) {
}
