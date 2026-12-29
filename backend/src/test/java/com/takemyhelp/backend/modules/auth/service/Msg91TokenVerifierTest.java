package com.takemyhelp.backend.modules.auth.service;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import com.takemyhelp.backend.common.exception.ApiException;
import com.sun.net.httpserver.HttpServer;

import tools.jackson.databind.ObjectMapper;

class Msg91TokenVerifierTest {

	private HttpServer server;
	private volatile String answer;

	@BeforeEach
	void start() throws IOException {
		server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
		server.createContext("/", exchange -> {
			byte[] body = answer.getBytes(StandardCharsets.UTF_8);
			exchange.sendResponseHeaders(200, body.length);
			exchange.getResponseBody().write(body);
			exchange.close();
		});
		server.start();
	}

	@AfterEach
	void stop() {
		server.stop(0);
	}

	private Msg91TokenVerifier verifier(String key) {
		URI url = URI.create("http://127.0.0.1:" + server.getAddress().getPort() + "/");
		return new Msg91TokenVerifier(url, key, new ObjectMapper());
	}

	@Test
	void acceptsATokenForTheSameNumber() {
		answer = "{\"type\":\"success\",\"message\":\"919876543210\"}";
		assertThatCode(() -> verifier("key").confirm("9876543210", "token")).doesNotThrowAnyException();
	}

	@Test
	void refusesATokenForAnotherNumber() {
		answer = "{\"type\":\"success\",\"message\":\"919000000000\"}";
		assertThatThrownBy(() -> verifier("key").confirm("9876543210", "token")).isInstanceOf(ApiException.class);
	}

	@Test
	void refusesARejectedToken() {
		answer = "{\"type\":\"error\",\"message\":\"invalid access-token\"}";
		assertThatThrownBy(() -> verifier("key").confirm("9876543210", "token")).isInstanceOf(ApiException.class);
	}

	@Test
	void isOffWithoutAnAuthKey() {
		answer = "{\"type\":\"success\",\"message\":\"919876543210\"}";
		assertThatThrownBy(() -> verifier(" ").confirm("9876543210", "token")).isInstanceOf(ApiException.class);
	}
}
