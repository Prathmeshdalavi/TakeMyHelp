package com.takemyhelp.backend.modules;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.HttpMethod;

import com.takemyhelp.backend.IntegrationTestSupport;
import com.takemyhelp.backend.common.provider.Providers;
import com.takemyhelp.backend.modules.helper.service.OfferDispatchJob;
import com.takemyhelp.backend.modules.notification.NotificationService;

/** Job offers by push: who is told, what the message holds, and what is never sent. */
@Import(PushNotificationIntegrationTest.RecordingPush.class)
class PushNotificationIntegrationTest extends IntegrationTestSupport {

	record Sent(UUID user, String title, String body, Map<String, String> data, Duration ttl) {
	}

	static final List<Sent> SENT = new CopyOnWriteArrayList<>();

	@TestConfiguration
	static class RecordingPush {
		@Bean
		@Primary
		Providers.Push recording() {
			return (user, title, body, data, ttl) -> {
				SENT.add(new Sent(user, title, body, data, ttl));
				return new Providers.Delivery(true, true, "TEST");
			};
		}
	}

	@Autowired
	private OfferDispatchJob dispatcher;

	@Autowired
	private NotificationService notifications;

	@BeforeEach
	void quiet() {
		quietDispatch();
		jdbc.update("update notification_outbox set status = 'FAILED' where status = 'PENDING'");
		SENT.clear();
	}

	private Login reachableExpert() {
		Login e = onlineExpert(admin());
		put("/experts/me/location", e, "{\"latitude\":19.0330,\"longitude\":73.0297,\"accuracyMeters\":10}").ok();
		register(e, "token-" + UUID.randomUUID());
		return e;
	}

	private Reply register(Login who, String token) {
		return put("/notifications/devices", who, "{\"token\":\"" + token + "\",\"platform\":\"ANDROID\"}").ok();
	}

	private String paidBooking() {
		Login c = customer();
		topUp(c, 1000);
		String booking = instantBooking(c, null);
		payByWallet(c, booking).ok();
		return booking;
	}

	private List<Sent> offersTo(Login who) {
		return SENT.stream().filter(s -> s.user().equals(who.id()) && "JOB_OFFER".equals(s.data().get("type"))).toList();
	}

	private long tokens(Login who) {
		return jdbc.queryForObject("select count(*) from device_tokens where user_id = ?", Long.class, who.id());
	}

	@Test
	void anOnlineExpertIsPushedAnOfferOnceWithoutTheirAppAsking() {
		Login e = reachableExpert();
		String booking = paidBooking();

		dispatcher.run();
		dispatcher.run();

		assertThat(offersTo(e)).hasSize(1);
		Sent sent = offersTo(e).get(0);
		Reply offer = get("/experts/me/offers/current", e).ok();
		assertThat(sent.data()).containsOnlyKeys("type", "offerId");
		assertThat(sent.data().get("offerId")).isEqualTo(offer.<String>at("$.data.offerId"));
		assertThat(sent.ttl()).isBetween(Duration.ofSeconds(1), Duration.ofMinutes(10));
		// No name, address or booking number of the customer travels with it.
		assertThat(sent.title() + sent.body() + sent.data()).doesNotContain("Asha", "Lake View", "Koramangala",
				booking);
	}

	@Test
	void nothingIsPushedToOfflineStaleOrUnregisteredExperts() {
		Login offline = reachableExpert();
		put("/experts/me/availability", offline, "{\"online\":false}").ok();
		Login stale = reachableExpert();
		jdbc.update("update experts set location_at = now() - interval '10 minutes' where user_id = ?", stale.id());
		Login unregistered = onlineExpert(admin());
		put("/experts/me/location", unregistered, "{\"latitude\":19.0330,\"longitude\":73.0297}").ok();
		paidBooking();

		dispatcher.run();

		assertThat(SENT).noneMatch(s -> "JOB_OFFER".equals(s.data().get("type")));
		assertThat(jdbc.queryForObject("select count(*) from job_offers where expert_id in (?, ?, ?)", Long.class,
				offline.id(), stale.id(), unregistered.id())).isZero();
	}

	@Test
	void everyEligibleExpertIsPushedTheSameVisitAndOnlyOneGetsIt() {
		Login first = reachableExpert();
		Login second = reachableExpert();
		paidBooking();

		dispatcher.run();

		assertThat(offersTo(first)).hasSize(1);
		assertThat(offersTo(second)).hasSize(1);
		post("/experts/me/offers/" + offersTo(first).get(0).data().get("offerId") + "/accept", first, null).ok();
		post("/experts/me/offers/" + offersTo(second).get(0).data().get("offerId") + "/accept", second, null)
				.fails(409, "INVALID_STATE");
	}

	@Test
	void expiredCancelledAndWithdrawnOffersAreNeverPushed() {
		Login expired = reachableExpert();
		String one = paidBooking();
		get("/experts/me/offers/current", expired).ok();
		jdbc.update("update job_offers set expires_at = now() - interval '1 second' where booking_id = ?::uuid", one);

		Login withdrawn = reachableExpert();
		jdbc.update("update experts set online = false where user_id = ?", expired.id());
		String two = paidBooking();
		get("/experts/me/offers/current", withdrawn).ok();
		// Going offline withdraws the waiting offer.
		put("/experts/me/availability", withdrawn, "{\"online\":false}").ok();

		notifications.deliver();

		assertThat(SENT).noneMatch(s -> "JOB_OFFER".equals(s.data().get("type")));
		assertThat(jdbc.queryForObject("select count(*) from notification_outbox o join notifications n on "
				+ "n.id = o.notification_id where n.booking_id in (?::uuid, ?::uuid) and n.type = 'JOB_OFFER' "
				+ "and o.status = 'FAILED'", Long.class, one, two)).isEqualTo(2);
	}

	@Test
	void anotherPersonCannotAnswerAPushedOffer() {
		Login e = reachableExpert();
		paidBooking();
		dispatcher.run();
		String offer = offersTo(e).get(0).data().get("offerId");

		Login stranger = reachableExpert();
		assertThat(post("/experts/me/offers/" + offer + "/accept", stranger, null).status()).isEqualTo(404);
		post("/experts/me/offers/" + offer + "/accept", e, null).ok();
	}

	@Test
	void tokensBelongToTheirOwnerAndOnlyTheNewestAreKept() {
		Login a = newExpert();
		Login b = newExpert();
		String shared = "token-" + UUID.randomUUID();
		register(a, shared);
		// Another account cannot remove it.
		call(HttpMethod.DELETE, "/notifications/devices?token=" + shared, b, null).ok();
		assertThat(tokens(a)).isEqualTo(1);
		// The same phone signing in as someone else moves it.
		register(b, shared);
		assertThat(tokens(a)).isZero();
		assertThat(tokens(b)).isEqualTo(1);
		for (int i = 0; i < 7; i++) {
			register(a, "token-" + UUID.randomUUID());
		}
		assertThat(tokens(a)).isEqualTo(5);
		call(HttpMethod.DELETE, "/notifications/devices?token=" + shared, b, null).ok();
		assertThat(tokens(b)).isZero();
		assertThat(call(HttpMethod.PUT, "/notifications/devices", null,
				"{\"token\":\"x\",\"platform\":\"ANDROID\"}").status()).isEqualTo(401);
	}

	@Test
	void repeatedServiceabilityChecksAreSlowedDown() {
		Login c = customer();
		for (int i = 0; i < 60; i++) {
			get("/zones/check?latitude=19&longitude=73", c).ok();
		}
		// The window is a clock minute, which may turn over part way: keep going until one window is full.
		int status = 200;
		for (int i = 0; i < 61 && status == 200; i++) {
			status = get("/zones/check?latitude=19&longitude=73", c).status();
		}
		assertThat(status).isEqualTo(429);
	}

	@Test
	void theWaitingListCannotBeFloodedWithPlaces() {
		Login c = customer();
		for (int i = 0; i < 10; i++) {
			post("/zones/waitlist", c, "{\"latitude\":" + (10 + i) + ",\"longitude\":70}").ok();
		}
		assertThat(post("/zones/waitlist", c, "{\"latitude\":30,\"longitude\":70}").status()).isEqualTo(429);
	}

	@Test
	void anOffDutyExpertIsNotTrackedEvenIfTheirPhoneSends() {
		Login e = reachableExpert();
		put("/experts/me/availability", e, "{\"online\":false}").ok();
		long before = tracked(e);

		put("/experts/me/location", e, "{\"latitude\":19.5,\"longitude\":73.5}").ok();

		assertThat(tracked(e)).isEqualTo(before);
		assertThat(jdbc.queryForObject("select latitude from experts where user_id = ?", Double.class, e.id()))
				.isEqualTo(19.0330);
	}

	@Test
	void anOnlineExpertWithoutACurrentPositionIsNeitherOfferedNorListed() {
		Login e = reachableExpert();
		Login c = customer();
		paidBooking();
		// Permission removed or the app closed: the server still has them online.
		jdbc.update("update experts set location_at = now() - interval '2 minutes' where user_id = ?", e.id());

		assertThat(get("/experts/me/offers/current", e).ok().body()).doesNotContain("offerId");
		assertThat(get("/booking/instant/availability", c).ok().body()).doesNotContain(e.id().toString());
		assertThat(jdbc.queryForObject("select online from experts where user_id = ?", Boolean.class, e.id())).isTrue();

		jdbc.update("update experts set location_at = null where user_id = ?", e.id());
		assertThat(get("/experts/me/offers/current", e).ok().body()).doesNotContain("offerId");

		// Sharing again is all it takes.
		put("/experts/me/location", e, "{\"latitude\":19.0330,\"longitude\":73.0297}").ok();
		assertThat(get("/booking/instant/availability", c).ok().body()).contains(e.id().toString());
		assertThat(get("/experts/me/offers/current", e).ok().body()).contains("offerId");
	}

	private long tracked(Login who) {
		return jdbc.queryForObject("select count(*) from location_history where expert_id = ?", Long.class, who.id());
	}
}
