package com.takemyhelp.backend.modules.helper.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.regex.Pattern;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;

import com.sun.net.httpserver.HttpServer;

import tools.jackson.databind.ObjectMapper;

@ExtendWith(OutputCaptureExtension.class)
class GoogleRoutesTest {

	private HttpServer server;
	private volatile int status = 200;
	/** Google fails when asked with traffic. */
	private volatile boolean trafficDown;
	private final AtomicInteger calls = new AtomicInteger();
	/** Calls announced before they are made. */
	private final AtomicInteger counted = new AtomicInteger();
	private Instant now = Instant.parse("2026-12-29T10:00:00Z");
	private volatile String answer = "{}";
	private volatile String asked;
	private volatile String key;

	@BeforeEach
	void start() throws IOException {
		server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
		server.createContext("/", exchange -> {
			asked = new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
			key = exchange.getRequestHeaders().getFirst("X-Goog-Api-Key");
			calls.incrementAndGet();
			int code = trafficDown && asked.contains("TRAFFIC_AWARE") ? 503 : status;
			byte[] body = answer.getBytes(StandardCharsets.UTF_8);
			exchange.sendResponseHeaders(code, body.length);
			exchange.getResponseBody().write(body);
			exchange.close();
		});
		server.start();
	}

	@AfterEach
	void stop() {
		server.stop(0);
	}

	private GoogleRoutes roads(String key) {
		return roads("http://127.0.0.1:" + server.getAddress().getPort() + "/", key);
	}

	private GoogleRoutes roads(String url, String key) {
		return new GoogleRoutes(URI.create(url), key,
				new ObjectMapper(), new Clock() {
					@Override
					public Instant instant() {
						return now;
					}

					@Override
					public ZoneId getZone() {
						return ZoneOffset.UTC;
					}

					@Override
					public Clock withZone(ZoneId zone) {
						return this;
					}
				});
	}

	private static String road(String line, int meters, int seconds) {
		return "{\"distanceMeters\":" + meters + ",\"duration\":\"" + seconds
				+ "s\",\"polyline\":{\"encodedPolyline\":\"" + line + "\"}}";
	}

	@Test
	void takesTheFastestEvenWhenItIsLonger() {
		answer = "{\"routes\":[" + road("short", 700, 300) + "," + road("fast", 900, 200) + "]}";
		assertThat(roads("k").find(1, 1, 2, 2, counted::incrementAndGet)).contains(new GoogleRoutes.Road("fast", 900, 200, true));
		assertThat(asked).contains("TRAFFIC_AWARE_OPTIMAL", "HIGH_QUALITY");
	}

	@Test
	void withoutTrafficItSaysSo() {
		trafficDown = true;
		answer = "{\"routes\":[" + road("abc", 700, 300) + "]}";
		assertThat(roads("k").find(1, 1, 2, 2, counted::incrementAndGet)).contains(new GoogleRoutes.Road("abc", 700, 300, false));
		assertThat(calls).hasValue(2);
		assertThat(counted).as("both are paid for").hasValue(2);

		trafficDown = false;
		answer = "{\"routes\":[" + road("abc", 700, 300)
				+ "],\"fallbackInfo\":{\"routingMode\":\"FALLBACK_TRAFFIC_UNAWARE\"}}";
		assertThat(roads("k").find(1, 1, 2, 2, counted::incrementAndGet)).contains(new GoogleRoutes.Road("abc", 700, 300, false));
	}

	/** A router forgets a quiet connection: it still looks open, and nothing comes back on it any more. */
	@Test
	void aConnectionThatWentDeadIsNotUsedAgain() throws IOException {
		byte[] body = ("{\"routes\":[" + road("abc", 700, 300) + "]}").getBytes(StandardCharsets.UTF_8);
		try (ServerSocket quiet = new ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))) {
			inBackground(() -> {
				while (!quiet.isClosed()) {
					try {
						Socket each = quiet.accept();
						inBackground(() -> answerOnce(each, body));
					} catch (IOException e) {
						return;
					}
				}
			});
			GoogleRoutes roads = roads("http://127.0.0.1:" + quiet.getLocalPort() + "/", "k");
			assertThat(roads.find(1, 1, 2, 2, counted::incrementAndGet)).get().matches(GoogleRoutes.Road::traffic);
			assertThat(counted).hasValue(1);

			now = now.plus(Duration.ofSeconds(60));
			assertThat(roads.find(1, 1, 2, 2, counted::incrementAndGet))
					.as("after a quiet minute nothing old is used").get().matches(GoogleRoutes.Road::traffic);
			assertThat(counted).hasValue(2);

			assertThat(roads.find(1, 1, 2, 2, counted::incrementAndGet))
					.as("the second call gets a connection of its own").get().matches(r -> !r.traffic());
			assertThat(counted).hasValue(4);
		}
	}

	private static void inBackground(Runnable work) {
		Thread thread = new Thread(work);
		thread.setDaemon(true);
		thread.start();
	}

	/** Answers the first request on a connection and then goes silent without closing it. */
	private static void answerOnce(Socket socket, byte[] body) {
		try {
			var in = socket.getInputStream();
			StringBuilder head = new StringBuilder();
			while (head.indexOf("\r\n\r\n") < 0) {
				head.append((char) in.read());
			}
			var length = Pattern.compile("(?i)content-length: (\\d+)").matcher(head);
			in.readNBytes(length.find() ? Integer.parseInt(length.group(1)) : 0);
			var out = socket.getOutputStream();
			out.write(("HTTP/1.1 200 OK\r\nContent-Length: " + body.length + "\r\n\r\n")
					.getBytes(StandardCharsets.US_ASCII));
			out.write(body);
			out.flush();
			while (in.read() >= 0) {
				// Heard, never answered.
			}
		} catch (IOException e) {
			// The client gave up on it.
		}
	}

	@Test
	void whenGoogleIsNotReachedItIsNotAskedTwice() {
		// Reserved for documentation, so nobody answers there.
		assertThat(roads("http://192.0.2.1/", "k").find(1, 1, 2, 2, counted::incrementAndGet)).isEmpty();
		assertThat(counted).hasValue(1);
	}

	@Test
	void aRefusedKeyIsLeftAloneForAWhile(CapturedOutput output) {
		GoogleRoutes roads = roads("secret-made-for-this-test");
		status = 403;
		assertThat(roads.find(1, 1, 2, 2, counted::incrementAndGet)).isEmpty();
		status = 200;
		answer = "{\"routes\":[" + road("abc", 700, 300) + "]}";
		now = now.plus(Duration.ofMinutes(14));
		assertThat(roads.find(1, 1, 2, 2, counted::incrementAndGet)).isEmpty();
		assertThat(calls).hasValue(1);
		assertThat(counted).hasValue(1);

		now = now.plus(Duration.ofMinutes(1));
		assertThat(roads.find(1, 1, 2, 2, counted::incrementAndGet)).isPresent();
		assertThat(output).contains("refused the server key (403)").doesNotContain("secret-made-for-this-test");
	}

	@Test
	void onlyAnUnknownKeyMakesABadRequestPause() {
		GoogleRoutes roads = roads("k");
		status = 400;
		answer = "{\"error\":{\"status\":\"INVALID_ARGUMENT\"}}";
		roads.find(1, 1, 2, 2, counted::incrementAndGet);
		answer = "{\"error\":{\"details\":[{\"reason\":\"API_KEY_INVALID\"}]}}";
		roads.find(1, 1, 2, 2, counted::incrementAndGet);
		roads.find(1, 1, 2, 2, counted::incrementAndGet);
		assertThat(calls).hasValue(2);
	}

	@Test
	void whatTheCounterThrowsStopsTheCall() {
		assertThatThrownBy(() -> roads("k").find(1, 1, 2, 2, () -> {
			throw new IllegalStateException("used up");
		})).hasMessage("used up");
		assertThat(calls).hasValue(0);
	}

	@Test
	void aMissingOrBrokenKeyIsSaidAtStartAndNeverPrinted(CapturedOutput output) {
		assertThat(roads("").configured()).isFalse();
		assertThat(output).contains("GOOGLE_MAPS_SERVER_KEY is not set");
		assertThat(roads("first-half\nsecond-half").configured()).isFalse();
		assertThat(output).contains("holds a space, a line break").doesNotContain("first-half", "second-half");
	}

	@Test
	void readsTheRoad() {
		answer = "{\"routes\":[" + road("abc", 772, 165) + "]}";
		assertThat(roads("k").find(19.1, 73.1, 19.2, 73.2, counted::incrementAndGet)).contains(new GoogleRoutes.Road("abc", 772, 165, true));
		assertThat(key).isEqualTo("k");
		assertThat(asked).contains("19.1", "73.2", "DRIVE");
	}

	@Test
	void noRoadIsEmpty() {
		assertThat(roads("k").find(1, 1, 2, 2, counted::incrementAndGet)).isEmpty();
		answer = "not json";
		assertThat(roads("k").find(1, 1, 2, 2, counted::incrementAndGet)).isEmpty();
		status = 403;
		assertThat(roads("k").find(1, 1, 2, 2, counted::incrementAndGet)).isEmpty();
	}

	@Test
	void withoutAKeyNothingIsSent() {
		assertThat(roads(" ").configured()).isFalse();
		assertThat(roads(" ").find(1, 1, 2, 2, counted::incrementAndGet)).isEmpty();
		assertThat(asked).isNull();
	}
}
