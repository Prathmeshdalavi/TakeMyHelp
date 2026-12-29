package com.takemyhelp.backend.config;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.GeneralSecurityException;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.spec.PKCS8EncodedKeySpec;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.function.Consumer;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.common.provider.Providers;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Firebase Cloud Messaging over its HTTP v1 API, signed with a service account key. The key file stays on
 * the server and is never committed; device tokens and access tokens are never logged.
 */
class FcmPush implements Providers.Push {

	private static final Logger log = LoggerFactory.getLogger(FcmPush.class);
	private static final String SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
	/** The Android notification channel the worker app creates. */
	static final String CHANNEL = "job_offers";

	private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();
	private final ObjectMapper json;
	private final Clock clock;
	private final String clientEmail;
	private final PrivateKey key;
	private final URI tokenUri;
	private final URI sendUri;
	private final Function<UUID, List<String>> devices;
	private final Consumer<String> forget;

	private String accessToken;
	private Instant accessTokenUntil = Instant.MIN;

	FcmPush(String clientEmail, PrivateKey key, URI tokenUri, URI sendUri, Function<UUID, List<String>> devices,
			Consumer<String> forget, ObjectMapper json, Clock clock) {
		this.clientEmail = clientEmail;
		this.key = key;
		this.tokenUri = tokenUri;
		this.sendUri = sendUri;
		this.devices = devices;
		this.forget = forget;
		this.json = json;
		this.clock = clock;
	}

	/** Reads the service account file Firebase issues. Stops the start-up if it is unusable. */
	static FcmPush fromCredentials(String file, Db db, ObjectMapper json) {
		try {
			JsonNode account = json.readTree(Files.readString(Path.of(file)));
			String pem = account.required("private_key").asString().replaceAll("-----[A-Z ]+-----", "")
					.replaceAll("\\s", "");
			PrivateKey key = KeyFactory.getInstance("RSA")
					.generatePrivate(new PKCS8EncodedKeySpec(Base64.getDecoder().decode(pem)));
			String project = account.required("project_id").asString();
			return new FcmPush(account.required("client_email").asString(), key,
					URI.create("https://oauth2.googleapis.com/token"),
					URI.create("https://fcm.googleapis.com/v1/projects/" + project + "/messages:send"),
					user -> db.rows("SELECT token FROM device_tokens WHERE user_id = ?", user).stream()
							.map(r -> r.str("token")).toList(),
					token -> db.update("DELETE FROM device_tokens WHERE token = ?", token), json, Clock.systemUTC());
		} catch (IOException | GeneralSecurityException | RuntimeException e) {
			// The cause could quote the file, so only its type is shown.
			throw new IllegalStateException(
					"providers.fcm.credentials-file cannot be used: " + e.getClass().getSimpleName());
		}
	}

	@Override
	public Providers.Delivery send(UUID userId, String title, String body, Map<String, String> data, Duration ttl) {
		String reference = null;
		for (String device : devices.apply(userId)) {
			String sent = sendTo(device, title, body, data, ttl);
			reference = sent == null ? reference : sent;
		}
		return new Providers.Delivery(reference != null, false, reference);
	}

	private String sendTo(String device, String title, String body, Map<String, String> data, Duration ttl) {
		Map<String, Object> message = new LinkedHashMap<>();
		message.put("token", device);
		message.put("notification", Map.of("title", title, "body", body));
		message.put("data", data);
		Map<String, Object> android = new LinkedHashMap<>();
		Map<String, Object> look = new LinkedHashMap<>();
		Map<String, Object> headers = new LinkedHashMap<>();
		android.put("priority", "HIGH");
		look.put("channel_id", CHANNEL);
		headers.put("apns-priority", "10");
		// One notification per offer, however many times it is delivered.
		String offer = data.get("offerId");
		if (offer != null) {
			look.put("tag", offer);
			headers.put("apns-collapse-id", offer);
		}
		if (ttl != null) {
			long seconds = Math.max(1, ttl.toSeconds());
			android.put("ttl", seconds + "s");
			headers.put("apns-expiration", String.valueOf(clock.instant().getEpochSecond() + seconds));
		}
		android.put("notification", look);
		message.put("android", android);
		message.put("apns", Map.of("headers", headers, "payload", Map.of("aps", Map.of("sound", "default"))));

		HttpRequest request = HttpRequest.newBuilder(sendUri).timeout(Duration.ofSeconds(15))
				.header("Authorization", "Bearer " + accessToken()).header("Content-Type", "application/json")
				.POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(Map.of("message", message))))
				.build();
		HttpResponse<String> response = call(request);
		if (response.statusCode() == 200) {
			return json.readTree(response.body()).path("name").asString("sent");
		}
		// The app was removed or the token replaced: it will never work again.
		if (response.statusCode() == 404 || response.body().contains("UNREGISTERED")) {
			forget.accept(device);
		}
		log.warn("Push was refused with status {}", response.statusCode());
		return null;
	}

	private synchronized String accessToken() {
		Instant now = clock.instant();
		if (now.isBefore(accessTokenUntil)) {
			return accessToken;
		}
		String claims = json.writeValueAsString(Map.of("iss", clientEmail, "scope", SCOPE, "aud", tokenUri.toString(),
				"iat", now.getEpochSecond(), "exp", now.getEpochSecond() + 3600));
		String unsigned = base64("{\"alg\":\"RS256\",\"typ\":\"JWT\"}".getBytes(StandardCharsets.UTF_8)) + "."
				+ base64(claims.getBytes(StandardCharsets.UTF_8));
		String assertion;
		try {
			Signature signature = Signature.getInstance("SHA256withRSA");
			signature.initSign(key);
			signature.update(unsigned.getBytes(StandardCharsets.UTF_8));
			assertion = unsigned + "." + base64(signature.sign());
		} catch (GeneralSecurityException e) {
			throw new IllegalStateException("The push credentials cannot sign", e);
		}
		String form = "grant_type=" + URLEncoder.encode("urn:ietf:params:oauth:grant-type:jwt-bearer",
				StandardCharsets.UTF_8) + "&assertion=" + assertion;
		HttpResponse<String> response = call(HttpRequest.newBuilder(tokenUri).timeout(Duration.ofSeconds(15))
				.header("Content-Type", "application/x-www-form-urlencoded")
				.POST(HttpRequest.BodyPublishers.ofString(form)).build());
		if (response.statusCode() != 200) {
			throw new IllegalStateException("Push sign-in was refused with status " + response.statusCode());
		}
		JsonNode answer = json.readTree(response.body());
		accessToken = answer.required("access_token").asString();
		// A minute early, so a token never expires on the way.
		accessTokenUntil = now.plusSeconds(answer.path("expires_in").asLong(3600) - 60);
		return accessToken;
	}

	private HttpResponse<String> call(HttpRequest request) {
		try {
			return http.send(request, HttpResponse.BodyHandlers.ofString());
		} catch (IOException e) {
			throw new IllegalStateException("The push service cannot be reached", e);
		} catch (InterruptedException e) {
			Thread.currentThread().interrupt();
			throw new IllegalStateException("Sending was interrupted", e);
		}
	}

	private static String base64(byte[] bytes) {
		return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
	}
}
