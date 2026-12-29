package com.takemyhelp.backend.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.time.Clock;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import com.sun.net.httpserver.HttpServer;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** The FCM adapter against a stand-in for Google, with a key made for the test. */
class FcmPushTest {

	private final ObjectMapper json = new ObjectMapper();
	private final List<String> sends = new ArrayList<>();
	private final List<String> forgotten = new ArrayList<>();
	private int signIns;
	private HttpServer google;
	private FcmPush push;

	@BeforeEach
	void start() throws Exception {
		google = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
		google.createContext("/token", x -> {
			signIns++;
			reply(x, 200, "{\"access_token\":\"test-access\",\"expires_in\":3600}");
		});
		google.createContext("/send", x -> {
			String body = new String(x.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
			assertThat(x.getRequestHeaders().getFirst("Authorization")).isEqualTo("Bearer test-access");
			sends.add(body);
			if (body.contains("gone-token")) {
				reply(x, 404, "{\"error\":{\"details\":[{\"errorCode\":\"UNREGISTERED\"}]}}");
			} else {
				reply(x, 200, "{\"name\":\"projects/p/messages/1\"}");
			}
		});
		google.start();
		KeyPairGenerator keys = KeyPairGenerator.getInstance("RSA");
		keys.initialize(2048);
		KeyPair pair = keys.generateKeyPair();
		URI base = URI.create("http://127.0.0.1:" + google.getAddress().getPort());
		push = new FcmPush("push@test.invalid", pair.getPrivate(), base.resolve("/token"), base.resolve("/send"),
				user -> List.of("good-token", "gone-token"), forgotten::add, json, Clock.systemUTC());
	}

	@AfterEach
	void stop() {
		google.stop(0);
	}

	private static void reply(com.sun.net.httpserver.HttpExchange x, int status, String body) throws IOException {
		byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
		x.sendResponseHeaders(status, bytes.length);
		x.getResponseBody().write(bytes);
		x.close();
	}

	@Test
	void sendsToEveryDeviceAndDropsTheDeadOne() {
		var sent = push.send(UUID.randomUUID(), "Cleaning", "New job", Map.of("type", "JOB_OFFER", "offerId", "o1"),
				Duration.ofSeconds(45));
		push.send(UUID.randomUUID(), "Cleaning", "New job", Map.of("type", "JOB_ASSIGNED"), null);

		assertThat(sent.accepted()).isTrue();
		assertThat(sent.simulated()).isFalse();
		assertThat(forgotten).containsExactly("gone-token", "gone-token");
		assertThat(signIns).isEqualTo(1);
		JsonNode message = json.readTree(sends.get(0)).path("message");
		assertThat(message.path("android").path("priority").asString()).isEqualTo("HIGH");
		assertThat(message.path("android").path("ttl").asString()).isEqualTo("45s");
		assertThat(message.path("android").path("notification").path("tag").asString()).isEqualTo("o1");
		assertThat(message.path("android").path("notification").path("channel_id").asString()).isEqualTo("job_offers");
		assertThat(message.path("apns").path("headers").path("apns-collapse-id").asString()).isEqualTo("o1");
	}

	@Test
	void aBrokenCredentialsFileStopsTheStartWithoutQuotingIt(@TempDir Path dir) throws IOException {
		Path file = Files.writeString(dir.resolve("key.json"), "{\"private_key\":\"SECRET-TEXT\"}");
		assertThatThrownBy(() -> FcmPush.fromCredentials(file.toString(), null, json))
				.isInstanceOf(IllegalStateException.class).hasMessageNotContaining("SECRET");
	}
}
