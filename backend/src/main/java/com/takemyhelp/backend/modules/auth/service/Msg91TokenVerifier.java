package com.takemyhelp.backend.modules.auth.service;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Map;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Asks MSG91 whether the access token its OTP widget gave the app is genuine, and for which number.
 * Needs the account's Auth Key (env MSG91_AUTH_KEY), which never leaves the server.
 */
@Component
public class Msg91TokenVerifier {

	private static final Logger log = LoggerFactory.getLogger(Msg91TokenVerifier.class);

	private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
	private final URI url;
	private final String authKey;
	private final ObjectMapper json;

	@Autowired
	public Msg91TokenVerifier(
			@Value("${msg91.verify-url:https://control.msg91.com/api/v5/widget/verifyAccessToken}") URI url,
			@Value("${msg91.auth-key:${MSG91_AUTH_KEY:}}") String authKey, ObjectMapper json) {
		this.url = url;
		this.authKey = authKey.trim();
		this.json = json;
	}

	/** Returns only if MSG91 confirms that the token was issued for this 10 digit number. */
	public void confirm(String phone, String accessToken) {
		if (authKey.isEmpty()) {
			log.warn("MSG91_AUTH_KEY is not set, so widget sign-in is off");
			throw unavailable();
		}
		JsonNode answer = ask(accessToken);
		if (!"success".equals(answer.path("type").asString(""))) {
			// MSG91's reason (bad key, blocked IP, used token) holds no secret and is what setup needs.
			log.warn("MSG91 rejected an access token: {}", answer.path("message").asString(""));
			throw new ApiException(ErrorCode.OTP_INVALID, "Could not confirm the OTP. Please request a new one.");
		}
		// A genuine token for another number must not open this account.
		if (!("91" + phone).equals(answer.path("message").asString(""))) {
			log.warn("MSG91 confirmed a token, but not for the number that is signing in");
			throw new ApiException(ErrorCode.OTP_INVALID, "Could not confirm the OTP. Please request a new one.");
		}
	}

	private JsonNode ask(String accessToken) {
		HttpRequest request = HttpRequest.newBuilder(url)
				.timeout(Duration.ofSeconds(8))
				.header("Content-Type", "application/json")
				.POST(HttpRequest.BodyPublishers.ofString(
						json.writeValueAsString(Map.of("authkey", authKey, "access-token", accessToken))))
				.build();
		try {
			HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
			if (response.statusCode() >= 500) {
				throw unavailable();
			}
			return json.readTree(response.body());
		} catch (IOException | tools.jackson.core.JacksonException e) {
			log.warn("MSG91 token check failed: {}", e.getClass().getSimpleName());
			throw unavailable();
		} catch (InterruptedException e) {
			Thread.currentThread().interrupt();
			throw unavailable();
		}
	}

	private static ApiException unavailable() {
		return new ApiException(ErrorCode.SMS_UNAVAILABLE, "Sign-in by OTP is not available right now");
	}
}
