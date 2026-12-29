package com.takemyhelp.backend.modules.location;

import java.util.Map;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.takemyhelp.backend.common.api.ApiResponse;
import com.takemyhelp.backend.common.security.CurrentUser;

/** Under /customers/**, which SecurityRules already restricts to the CUSTOMER role. */
@RestController
@RequestMapping("/api/v1/customers/me")
public class NearbyExpertController {

	private final NearbyExpertService nearby;

	public NearbyExpertController(NearbyExpertService nearby) {
		this.nearby = nearby;
	}

	@GetMapping("/nearby-experts")
	public ApiResponse<Map<String, Object>> nearbyExperts(@AuthenticationPrincipal Jwt jwt,
			@RequestParam double latitude, @RequestParam double longitude,
			@RequestParam(required = false) Double radiusKm) {
		return ApiResponse.ok(nearby.search(CurrentUser.id(jwt), latitude, longitude, radiusKm));
	}
}
