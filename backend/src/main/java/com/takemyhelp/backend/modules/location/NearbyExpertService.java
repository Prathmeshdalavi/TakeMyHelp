package com.takemyhelp.backend.modules.location;

import java.time.Clock;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;
import com.takemyhelp.backend.modules.auth.service.RateLimiter;
import com.takemyhelp.backend.modules.configuration.ConfigurationService;
import com.takemyhelp.backend.modules.configuration.SettingCatalog;
import com.takemyhelp.backend.modules.zone.ZoneService;

/**
 * Worker discovery for customers. Rules: default radius 3 km, never more than 5 km, only fresh and valid
 * positions. The answer is the minimum a customer needs to choose a worker: an id, a first name, a rating
 * and a rounded distance. No coordinates, phone, code or history leave this class.
 */
@Service
public class NearbyExpertService {

	static final double DEFAULT_RADIUS_KM = 3;
	static final double MAX_RADIUS_KM = 5;
	static final double MIN_RADIUS_KM = 0.1;
	private static final int MAX_RESULTS = 20;
	/** Distances are shown in steps this big, so repeated searches cannot pin a worker to a spot. */
	private static final int DISTANCE_STEP_METERS = 100;
	private static final int SEARCHES_PER_MINUTE = 30;

	private final ExpertLocationSource source;
	private final RateLimiter limiter;
	private final Clock clock;
	private final Duration fresh;
	private final ZoneService zones;
	private final ConfigurationService configuration;
	private final SettingCatalog settings;

	public NearbyExpertService(ExpertLocationSource source, ZoneService zones, RateLimiter limiter, Clock clock,
			ConfigurationService configuration, SettingCatalog settings,
			@Value("${platform.nearby.fresh-for:5m}") Duration fresh) {
		this.source = source;
		this.zones = zones;
		this.limiter = limiter;
		this.clock = clock;
		this.fresh = fresh;
		this.configuration = configuration;
		this.settings = settings;
	}

	/** Never older than job offers accept, so nobody is listed who could not be offered the visit. */
	private Duration freshFor() {
		Duration offers = Duration.ofSeconds(configuration.current().get(settings.locationFreshSeconds));
		return offers.compareTo(fresh) < 0 ? offers : fresh;
	}

	public Map<String, Object> search(UUID customer, double latitude, double longitude, Double radiusKm) {
		if (!Double.isFinite(latitude) || !Double.isFinite(longitude) || latitude < -90 || latitude > 90
				|| longitude < -180 || longitude > 180) {
			throw new ApiException(ErrorCode.VALIDATION_FAILED, "That location is not valid.");
		}
		double radius = radiusKm == null ? DEFAULT_RADIUS_KM : radiusKm;
		if (!Double.isFinite(radius) || radius < MIN_RADIUS_KM || radius > MAX_RADIUS_KM) {
			throw new ApiException(ErrorCode.VALIDATION_FAILED,
					"The search radius must be between " + MIN_RADIUS_KM + " and " + MAX_RADIUS_KM + " km.");
		}
		limiter.hit("nearby-experts", customer.toString(), SEARCHES_PER_MINUTE, Duration.ofMinutes(1));

		List<Map<String, Object>> experts = source
				.within(latitude, longitude, radius * 1000, clock.instant().minus(freshFor()), customer, MAX_RESULTS)
				.stream().map(m -> {
					Map<String, Object> out = new LinkedHashMap<>();
					out.put("expertId", m.expertId());
					out.put("firstName", m.firstName());
					out.put("rating", m.rating() == null ? null : Math.round(m.rating() * 10) / 10.0);
					out.put("distanceMeters", roundUp(m.distanceMeters()));
					return out;
				}).toList();
		Map<String, Object> out = new LinkedHashMap<>();
		out.put("radiusKm", radius);
		// Whether a visit can be booked at this point, by the same rule booking applies.
		out.put("serviceable", zones.serviceable(latitude, longitude));
		out.put("experts", experts);
		return out;
	}

	static long roundUp(double meters) {
		return Math.max(DISTANCE_STEP_METERS, (long) Math.ceil(meters / DISTANCE_STEP_METERS) * DISTANCE_STEP_METERS);
	}
}
