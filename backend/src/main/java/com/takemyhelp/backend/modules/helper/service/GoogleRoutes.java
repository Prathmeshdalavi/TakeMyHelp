package com.takemyhelp.backend.modules.helper.service;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpConnectTimeoutException;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * The way by road, from the Google Routes API. Needs a server key (env GOOGLE_MAPS_SERVER_KEY), which never
 * leaves the server. Google is sent two points and nothing about who they belong to. Every call is billed.
 */
@Component
public class GoogleRoutes {

	/** {@code polyline} is in Google's encoded format. {@code traffic} when the time counts live traffic. */
	public record Road(String polyline, int meters, int seconds, boolean traffic) {
	}

	/** Together shorter than the app waits for an answer. */
	private static final Duration TRAFFIC_WAIT = Duration.ofSeconds(6);
	private static final Duration PLAIN_WAIT = Duration.ofSeconds(4);

	/** A refused key stays refused until someone changes it at Google or here. */
	private static final Duration PAUSE = Duration.ofMinutes(15);

	/**
	 * After two to three quiet minutes a connection can be dead and still look open, and a call on it only times out.
	 * So connections are never kept nearly that long.
	 */
	private static final Duration KEEP_CONNECTIONS = Duration.ofSeconds(60);

	private static final Logger log = LoggerFactory.getLogger(GoogleRoutes.class);

	private final URI url;
	private final String key;
	private final ObjectMapper json;
	private final Clock clock;
	private volatile Instant pausedUntil = Instant.MIN;
	private HttpClient http;
	private Instant httpSince = Instant.MIN;

	@Autowired
	public GoogleRoutes(
			@Value("${google.routes-url:https://routes.googleapis.com/directions/v2:computeRoutes}") URI url,
			@Value("${GOOGLE_MAPS_SERVER_KEY:}") String key, ObjectMapper json, Clock clock) {
		this.url = url;
		this.json = json;
		this.clock = clock;
		String given = key.trim();
		// Java quotes a header it cannot send in its error, which would put a badly pasted key in the log.
		boolean usable = given.matches("[\\x21-\\x7e]*");
		this.key = usable ? given : "";
		if (!usable) {
			log.warn("GOOGLE_MAPS_SERVER_KEY holds a space, a line break or another character no key has, "
					+ "so job maps show no road");
		} else if (given.isEmpty()) {
			log.warn("GOOGLE_MAPS_SERVER_KEY is not set, so job maps show no road");
		}
	}

	public boolean configured() {
		return !key.isEmpty();
	}

	/**
	 * The way with the shortest travel time in the traffic of this moment. If Google cannot work that out in time,
	 * the usual way without traffic. Empty when there is no way by road or Google did not answer or was not reached.
	 *
	 * @param beforeCall runs before each call to Google, of which there can be two; what it throws stops the call. A
	 *                   call that then fails stays counted, since Google may still have worked it out
	 */
	public Optional<Road> find(double fromLat, double fromLng, double toLat, double toLng,
			Runnable beforeCall) {
		if (!configured() || clock.instant().isBefore(pausedUntil)) {
			return Optional.empty();
		}
		Map<String, Object> ask = new HashMap<>(Map.of("origin", point(fromLat, fromLng), "destination",
				point(toLat, toLng), "travelMode", "DRIVE", "polylineQuality", "HIGH_QUALITY"));
		ask.put("routingPreference", "TRAFFIC_AWARE_OPTIMAL");
		ask.put("computeAlternativeRoutes", true);
		try {
			HttpResponse<String> response;
			boolean traffic = true;
			try {
				beforeCall.run();
				response = send(ask, TRAFFIC_WAIT);
			} catch (HttpConnectTimeoutException e) {
				// Google was not reached, so asking for less would not help.
				throw e;
			} catch (HttpTimeoutException e) {
				response = null;
			}
			if (response == null || response.statusCode() >= 500) {
				log.warn("Google Routes gave no way with traffic, asking without");
				traffic = false;
				ask.put("routingPreference", "TRAFFIC_UNAWARE");
				ask.remove("computeAlternativeRoutes");
				beforeCall.run();
				response = send(ask, PLAIN_WAIT);
			}
			if (refused(response)) {
				pausedUntil = clock.instant().plus(PAUSE);
				log.warn("Google refused the server key ({}). Not asking again for {} minutes", response.statusCode(),
						PAUSE.toMinutes());
				return Optional.empty();
			}
			if (response.statusCode() != 200) {
				// 429 is the quota. The body can hold positions, so it is not logged.
				log.warn("Google Routes answered {}", response.statusCode());
				return Optional.empty();
			}
			JsonNode answer = json.readTree(response.body());
			// Google says so when it had to leave the traffic out.
			JsonNode fallback = answer.path("fallbackInfo");
			boolean live = traffic && (fallback.isMissingNode()
					|| "FALLBACK_TRAFFIC_AWARE".equals(fallback.path("routingMode").asString("")));
			Road best = null;
			for (JsonNode route : answer.path("routes")) {
				String line = route.path("polyline").path("encodedPolyline").asString("");
				// A duration looks like "165s".
				int seconds = (int) Double.parseDouble(route.path("duration").asString("0s").replace("s", ""));
				if (!line.isEmpty() && (best == null || seconds < best.seconds())) {
					best = new Road(line, route.path("distanceMeters").asInt(0), seconds, live);
				}
			}
			return Optional.ofNullable(best);
		} catch (IOException | tools.jackson.core.JacksonException | NumberFormatException e) {
			log.warn("Google Routes failed: {}", e.getClass().getSimpleName());
			return Optional.empty();
		} catch (InterruptedException e) {
			Thread.currentThread().interrupt();
			return Optional.empty();
		}
	}

	/** A wrong, restricted or unpaid key, or the API not switched on. Google answers 400 to a key it does not know. */
	private static boolean refused(HttpResponse<String> response) {
		return switch (response.statusCode()) {
			case 401, 403 -> true;
			case 400 -> response.body().contains("API_KEY_INVALID");
			default -> false;
		};
	}

	private HttpResponse<String> send(Map<String, Object> ask, Duration wait) throws IOException, InterruptedException {
		return client().send(HttpRequest.newBuilder(url)
				.timeout(wait)
				.header("Content-Type", "application/json")
				.header("X-Goog-Api-Key", key)
				.header("X-Goog-FieldMask", "routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline,"
						+ "fallbackInfo")
				.POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(ask)))
				.build(), HttpResponse.BodyHandlers.ofString());
	}

	/**
	 * Java 17 cannot limit how long one client keeps a connection, so the client is replaced; the old one ends by
	 * itself. Not HTTP/2, where every call shares one connection: here a call that timed out takes its connection with
	 * it, and the second call gets a new one.
	 */
	private synchronized HttpClient client() {
		Instant now = clock.instant();
		if (http == null || !now.isBefore(httpSince.plus(KEEP_CONNECTIONS))) {
			http = HttpClient.newBuilder().version(HttpClient.Version.HTTP_1_1).connectTimeout(Duration.ofSeconds(3))
					.build();
			httpSince = now;
		}
		return http;
	}

	private static Map<String, Object> point(double lat, double lng) {
		return Map.of("location", Map.of("latLng", Map.of("latitude", lat, "longitude", lng)));
	}
}
