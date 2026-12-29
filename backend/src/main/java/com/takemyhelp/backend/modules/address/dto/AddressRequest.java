package com.takemyhelp.backend.modules.address.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Same minimum lengths as the app's address form. Coordinates are optional. */
public record AddressRequest(
		@NotBlank(message = "Label is required") @Size(max = 30) String label,
		@NotBlank(message = "House and street are required")
		@Size(min = 4, max = 160, message = "Enter at least 4 characters") String line1,
		@NotBlank(message = "Area and city are required")
		@Size(min = 4, max = 160, message = "Enter at least 4 characters") String line2,
		@DecimalMin("-90") @DecimalMax("90") Double latitude,
		@DecimalMin("-180") @DecimalMax("180") Double longitude) {

	/** Half a location would pass the service-area check as no location at all. */
	@Schema(hidden = true) // a validation rule, not a field of the request
	@AssertTrue(message = "Give both latitude and longitude, or neither")
	public boolean isLocationComplete() {
		return (latitude == null) == (longitude == null);
	}
}
