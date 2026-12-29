package com.takemyhelp.backend.modules;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;

import com.takemyhelp.backend.IntegrationTestSupport;
import com.takemyhelp.backend.common.provider.Providers;
import com.takemyhelp.backend.modules.helper.service.OfferDispatchJob;

/** One visit from a worker coming on duty to going off it, through the public API. */
@Import(LocationJourneyIntegrationTest.RecordingPush.class)
class LocationJourneyIntegrationTest extends IntegrationTestSupport {

	static final List<Map<String, String>> PUSHED = new CopyOnWriteArrayList<>();

	@TestConfiguration
	static class RecordingPush {
		@Bean
		@Primary
		Providers.Push recording() {
			return (user, title, body, data, ttl) -> {
				if ("JOB_OFFER".equals(data.get("type"))) {
					PUSHED.add(Map.of("user", user.toString(), "offerId", data.get("offerId")));
				}
				return new Providers.Delivery(true, true, "TEST");
			};
		}
	}

	@Autowired
	private OfferDispatchJob dispatcher;

	private static final String HERE = "latitude=19.0330&longitude=73.0297";

	private Reply locate(Login expert, double latitude) {
		return put("/experts/me/location", expert,
				"{\"latitude\":" + latitude + ",\"longitude\":73.0297,\"accuracyMeters\":10}");
	}

	private boolean found(Login customer, Login expert) {
		return get("/customers/me/nearby-experts?" + HERE, customer).ok().body().contains(expert.id().toString());
	}

	@Test
	void fromComingOnDutyToSigningOut() {
		quietDispatch();
		PUSHED.clear();
		Login expert = onlineExpert(admin());
		put("/notifications/devices", expert,
				"{\"token\":\"token-" + UUID.randomUUID() + "\",\"platform\":\"ANDROID\"}").ok();
		Login customer = customer();

		// Not found until a usable position arrives.
		jdbc.update("update experts set location_at = null where user_id = ?", expert.id());
		assertThat(found(customer, expert)).isFalse();
		assertThat(locate(expert, 91).status()).isEqualTo(400);
		put("/experts/me/location", expert, "{\"latitude\":0,\"longitude\":0}").ok();
		assertThat(found(customer, expert)).isFalse();
		locate(expert, 19.0340).ok();
		assertThat(found(customer, expert)).isTrue();

		// Only customers search, and nobody is shown outside the service area.
		assertThat(get("/customers/me/nearby-experts?" + HERE, expert).status()).isEqualTo(403);
		Reply away = get("/customers/me/nearby-experts?latitude=-45&longitude=-140", customer).ok();
		assertThat(away.<Boolean>at("$.data.serviceable")).isFalse();
		assertThat((List<?>) away.at("$.data.experts")).isEmpty();

		// A position that has grown old no longer counts.
		jdbc.update("update experts set location_at = now() - interval '10 minutes' where user_id = ?", expert.id());
		assertThat(found(customer, expert)).isFalse();
		locate(expert, 19.0340).ok();

		topUp(customer, 1000);
		String booking = instantBooking(customer, null);
		payByWallet(customer, booking).ok();
		dispatcher.run();
		// Other tests' waiting offers may be delivered in the same round, so only this expert's count.
		List<Map<String, String>> mine = PUSHED.stream().filter(p -> p.get("user").equals(expert.id().toString()))
				.toList();
		assertThat(mine).hasSize(1);
		post("/experts/me/offers/" + mine.get(0).get("offerId") + "/accept", expert, null).ok();

		// Busy, so not offered to anyone else.
		assertThat(found(customer, expert)).isFalse();

		locate(expert, 19.0600).ok();
		post("/experts/me/jobs/" + booking + "/arrive", expert, null).fails(409, "INVALID_STATE");
		locate(expert, 19.0330).ok();
		post("/experts/me/jobs/" + booking + "/arrive", expert, null).ok();

		// Off duty and signed out: gone from discovery, and the session is over.
		put("/experts/me/availability", expert, "{\"online\":false}").ok();
		assertThat(found(customer, expert)).isFalse();
		post("/auth/logout", expert, "{\"refreshToken\":\"" + expert.refresh() + "\"}").ok();
		assertThat(post("/auth/refresh", null, "{\"refreshToken\":\"" + expert.refresh() + "\"}").status())
				.isEqualTo(401);
	}
}
