package com.takemyhelp.backend.modules.tracking;

import java.util.Map;
import java.util.UUID;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.takemyhelp.backend.common.api.ApiResponse;
import com.takemyhelp.backend.common.security.CurrentUser;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** The customer's view of an expert on the way, and the expert's own switch for it. */
@RestController
@RequestMapping("/api/v1")
public class TrackingController {

	public record Agree(@NotBlank @Size(max = 20) String version) {
	}

	private final TrackingService tracking;

	public TrackingController(TrackingService tracking) {
		this.tracking = tracking;
	}

	@GetMapping("/bookings/{id}/tracking")
	public ApiResponse<Map<String, Object>> track(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
		return ApiResponse.ok(tracking.track(CurrentUser.id(jwt), id));
	}

	@GetMapping("/experts/me/location-sharing")
	public ApiResponse<Map<String, Object>> sharing(@AuthenticationPrincipal Jwt jwt) {
		return ApiResponse.ok(tracking.sharing(CurrentUser.id(jwt)));
	}

	@PutMapping("/experts/me/location-sharing")
	public ApiResponse<Map<String, Object>> agree(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Agree req) {
		return ApiResponse.ok(tracking.agree(CurrentUser.id(jwt), req.version()));
	}

	@DeleteMapping("/experts/me/location-sharing")
	public ApiResponse<Map<String, Object>> withdraw(@AuthenticationPrincipal Jwt jwt) {
		return ApiResponse.ok(tracking.withdraw(CurrentUser.id(jwt)));
	}
}
