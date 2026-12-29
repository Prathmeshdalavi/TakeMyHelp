package com.takemyhelp.backend.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.time.Instant;
import java.util.List;

import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;

class JwtConfigTest {

	private static final AppProperties.Jwt SETTINGS = new AppProperties.Jwt("unused", "takemyhelp",
			List.of("old-name"), Duration.ofMinutes(15), Duration.ofDays(7));

	private static boolean accepts(String issuer, Instant expiresAt) {
		Jwt token = Jwt.withTokenValue("t").header("alg", "HS256").issuer(issuer)
				.issuedAt(expiresAt.minusSeconds(900)).expiresAt(expiresAt).build();
		return !JwtConfig.validator(SETTINGS).validate(token).hasErrors();
	}

	@Test
	void acceptsTheCurrentAndPreviousIssuersOnly() {
		Instant later = Instant.now().plusSeconds(600);
		assertThat(accepts("takemyhelp", later)).isTrue();
		assertThat(accepts("old-name", later)).isTrue();
		assertThat(accepts("someone-else", later)).isFalse();
	}

	@Test
	void anExpiredTokenFromAPreviousIssuerIsStillRejected() {
		assertThat(accepts("old-name", Instant.now().minusSeconds(3600))).isFalse();
	}
}
