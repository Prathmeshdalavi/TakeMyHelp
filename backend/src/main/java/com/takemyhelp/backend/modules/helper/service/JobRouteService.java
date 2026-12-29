package com.takemyhelp.backend.modules.helper.service;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.modules.auth.service.RateLimiter;

/** The road from the expert to the home they are travelling to. Not transactional: it waits for Google. */
@Service
public class JobRouteService {

	/** The app needs about 20 an hour on an ordinary trip, and more only when the expert keeps leaving the road. */
	private static final int PER_HOUR = 60;

	/**
	 * Shorter than the 20 seconds the app waits at the least, so that someone who left the road gets a new one. Only in
	 * memory: Google does not allow its roads to be stored.
	 */
	private static final Duration REUSE = Duration.ofSeconds(15);

	private static final Logger log = LoggerFactory.getLogger(JobRouteService.class);

	private record Trip(UUID expert, UUID booking, double toLat, double toLng) {
	}

	private record Recent(GoogleRoutes.Road road, Instant at) {
	}

	private final Map<Trip, Recent> recent = new ConcurrentHashMap<>();

	private final Db db;
	private final ExpertService experts;
	private final RateLimiter limiter;
	private final GoogleRoutes roads;
	private final Clock clock;
	private final int perDay;

	public JobRouteService(Db db, ExpertService experts, RateLimiter limiter, GoogleRoutes roads, Clock clock,
			@Value("${GOOGLE_ROUTES_DAILY_LIMIT:1000}") int perDay) {
		this.db = db;
		this.experts = experts;
		this.limiter = limiter;
		this.roads = roads;
		this.clock = clock;
		this.perDay = perDay;
	}

	/** {@code available} is false when this server has no key. An old position gives no route: it would mislead. */
	public Map<String, Object> route(UUID expert, UUID booking) {
		experts.require(expert, false);
		Db.Row b = db.require("Job", """
				SELECT b.latitude, b.longitude, e.latitude AS from_lat, e.longitude AS from_lng,
				       e.location_at > now() - interval '2 minutes' AS fresh
				  FROM bookings b JOIN experts e ON e.user_id = b.expert_id
				 WHERE b.id = ? AND b.expert_id = ? AND b.status = 'ASSIGNED'
				""", booking, expert);
		Map<String, Object> out = new LinkedHashMap<>();
		out.put("available", roads.configured());
		out.put("route", null);
		if (!roads.configured() || b.dbl("latitude") == null || b.dbl("longitude") == null
				|| b.dbl("from_lat") == null || b.dbl("from_lng") == null || !b.bool("fresh")) {
			return out;
		}
		Trip trip = new Trip(expert, booking, b.dbl("latitude"), b.dbl("longitude"));
		Instant now = clock.instant();
		recent.values().removeIf(r -> !now.isBefore(r.at().plus(REUSE)));
		Recent last = recent.get(trip);
		Optional<GoogleRoutes.Road> road = last != null ? Optional.of(last.road())
				: roads.find(b.dbl("from_lat"), b.dbl("from_lng"), trip.toLat(), trip.toLng(), () -> count(expert));
		if (last == null) {
			road.ifPresent(r -> recent.put(trip, new Recent(r, clock.instant())));
		}
		road.ifPresent(r -> out.put("route", Map.of("polyline", r.polyline(), "distanceMeters", r.meters(),
						"durationSeconds", r.seconds(), "traffic", r.traffic())));
		return out;
	}

	/** Each call to Google costs money: one expert cannot use up everyone's, and all together stay under a daily total. */
	private void count(UUID expert) {
		limiter.hit("job-route", expert.toString(), PER_HOUR, Duration.ofHours(1));
		try {
			limiter.hit("google-routes", "all", perDay, Duration.ofDays(1));
		} catch (ApiException e) {
			log.warn("The {} Google Routes calls of today are used up (GOOGLE_ROUTES_DAILY_LIMIT)", perDay);
			throw e;
		}
	}
}
