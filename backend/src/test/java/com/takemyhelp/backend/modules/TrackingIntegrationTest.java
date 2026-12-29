package com.takemyhelp.backend.modules;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.UUID;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;

import com.takemyhelp.backend.IntegrationTestSupport;
import com.takemyhelp.backend.modules.configuration.ConfigurationService;
import com.takemyhelp.backend.modules.configuration.ConfigurationService.Target;

/** Who may see an expert on the way, and everything that must stop it. */
class TrackingIntegrationTest extends IntegrationTestSupport {

	private static final String SHARING = "/experts/me/location-sharing";

	@Autowired
	private ConfigurationService config;

	private boolean switched;

	@AfterEach
	void switchBack() {
		if (switched) {
			flags(null);
		}
	}

	private void flags(String value) {
		switched = true;
		UUID maker = newAdmin();
		UUID id = config.draft(maker, "app.feature-flags", Target.GLOBAL, value, null, "tracking test");
		config.submit(maker, id);
		config.approve(newAdmin(), id, null, true);
	}

	private UUID newAdmin() {
		return jdbc.queryForObject("insert into users (id, phone_e164, full_name, role) values (gen_random_uuid(), ?, "
				+ "'Config admin', 'ADMIN') returning id", UUID.class, "+91" + randomPhone());
	}

	private Reply agree(Login expert) {
		String version = get(SHARING, expert).ok().at("$.data.version");
		return put(SHARING, expert, "{\"version\":\"" + version + "\"}");
	}

	private void move(Login expert, double latitude) {
		put("/experts/me/location", expert, "{\"latitude\":" + latitude + ",\"longitude\":73.0297,"
				+ "\"accuracyMeters\":10}").ok();
	}

	private record Visit(Login customer, Login expert, String id) {
		String path() {
			return "/bookings/" + id + "/tracking";
		}
	}

	/** An accepted instant visit with the expert still on the way. */
	private Visit visit() {
		quietDispatch();
		Login expert = onlineExpert(admin());
		Login customer = customer();
		topUp(customer, 1000);
		String booking = instantBooking(customer, null);
		payByWallet(customer, booking).ok();
		String offer = get("/experts/me/offers/current", expert).ok().at("$.data.offerId");
		post("/experts/me/offers/" + offer + "/accept", expert, null).ok();
		return new Visit(customer, expert, booking);
	}

	private void seen(Visit v, double latitude) {
		Reply r = get(v.path(), v.customer()).ok();
		assertThat((Boolean) r.at("$.data.sharing")).isTrue();
		assertThat((Double) r.at("$.data.position.latitude")).isEqualTo(latitude);
		assertThat((Boolean) get(SHARING, v.expert()).ok().at("$.data.visibleNow")).isTrue();
	}

	private void unseen(Visit v) {
		Reply r = get(v.path(), v.customer()).ok();
		assertThat((Boolean) r.at("$.data.sharing")).isFalse();
		assertThat((Object) r.at("$.data.position")).isNull();
		assertThat((Boolean) get(SHARING, v.expert()).ok().at("$.data.visibleNow")).isFalse();
	}

	@Test
	void nothingIsSharedWhileTheFeatureIsOff() {
		Visit v = visit();
		assertThat((Boolean) get(SHARING, v.expert()).ok().at("$.data.available")).isFalse();
		get(v.path(), v.customer()).fails(409, "INVALID_STATE");
		agree(v.expert()).fails(409, "INVALID_STATE");

		// Switching it off again hides an expert who had agreed.
		flags("live-tracking=on");
		agree(v.expert()).ok();
		move(v.expert(), 19.0400);
		seen(v, 19.0400);
		flags("live-tracking=off");
		Reply off = get(v.path(), v.customer());
		off.fails(409, "INVALID_STATE");
		assertThat(off.body()).doesNotContain("19.04");
	}

	@Test
	void onlyAnExpertWhoAgreedIsSeenAndOnlyFromThen() {
		Visit v = visit();
		flags("live-tracking=on");
		move(v.expert(), 19.0390);
		unseen(v);

		put(SHARING, v.expert(), "{\"version\":\"1999-01\"}").fails(409, "INVALID_STATE");
		unseen(v);
		agree(v.expert()).ok();
		agree(v.expert()).ok();
		// The position sent before agreeing stays private.
		Reply waiting = get(v.path(), v.customer()).ok();
		assertThat((Boolean) waiting.at("$.data.sharing")).isTrue();
		assertThat((Object) waiting.at("$.data.position")).isNull();
		move(v.expert(), 19.0400);
		seen(v, 19.0400);

		call(HttpMethod.DELETE, SHARING, v.expert(), null).ok();
		unseen(v);
		assertThat(jdbc.queryForObject("select count(*) from location_sharing_consents where expert_id = ? "
				+ "and withdrawn_at is not null", Long.class, v.expert().id())).isEqualTo(1);

		// Agreeing again starts afresh, and changed wording has to be agreed to again.
		agree(v.expert()).ok();
		move(v.expert(), 19.0410);
		seen(v, 19.0410);
		jdbc.update("update location_sharing_consents set version = 'older' where expert_id = ? "
				+ "and withdrawn_at is null", v.expert().id());
		unseen(v);
	}

	@Test
	void theAnswerNamesOnlyTheFirstNameAndGoesOnlyToThisCustomer() {
		Visit v = visit();
		flags("live-tracking=on");
		agree(v.expert()).ok();
		move(v.expert(), 19.0400);
		Reply r = get(v.path(), v.customer()).ok();
		assertThat((String) r.at("$.data.status")).isEqualTo("ASSIGNED");
		assertThat((String) r.at("$.data.helper.firstName")).isEqualTo("Meena");
		assertThat((Double) r.at("$.data.home.latitude")).isEqualTo(19.0330);
		assertThat(r.number("$.data.position.ageSeconds")).isBetween(0.0, 60.0);
		assertThat(r.body()).doesNotContain("Devi", v.expert().phone(), v.expert().id().toString());

		get(v.path(), customer()).fails(404, "NOT_FOUND");
		assertThat(get(v.path(), v.expert()).status()).isEqualTo(403);
		assertThat(get(v.path(), null).status()).isEqualTo(401);
		assertThat(get(SHARING, v.customer()).status()).isEqualTo(403);
	}

	@Test
	void sharingEndsWithTheJourney() {
		Visit v = visit();
		flags("live-tracking=on");
		agree(v.expert()).ok();
		move(v.expert(), 19.0400);
		seen(v, 19.0400);

		// Off duty, and back.
		put("/experts/me/availability", v.expert(), "{\"online\":false}").ok();
		unseen(v);
		put("/experts/me/availability", v.expert(), "{\"online\":true}").ok();
		seen(v, 19.0400);

		// An old position is not shown.
		jdbc.update("update location_history set recorded_at = recorded_at - interval '6 minutes' where expert_id = ?",
				v.expert().id());
		assertThat((Object) get(v.path(), v.customer()).ok().at("$.data.position")).isNull();

		move(v.expert(), 19.0330);
		seen(v, 19.0330);
		post("/experts/me/jobs/" + v.id() + "/arrive", v.expert(), null).ok();
		unseen(v);
		assertThat((String) get(v.path(), v.customer()).ok().at("$.data.status")).isEqualTo("ARRIVED");
	}

	@Test
	void agreeingIsNeededToGoOnlineWhileTrackingIsOn() {
		Login expert = onlineExpert(admin());
		String duty = "/experts/me/availability";
		put(duty, expert, "{\"online\":false}").ok();
		flags("live-tracking=on");
		put(duty, expert, "{\"online\":true}").fails(409, "INVALID_STATE");
		agree(expert).ok();
		put(duty, expert, "{\"online\":true}").ok();

		// Withdrawing, or older wording, means being asked again. Going offline is never refused.
		call(HttpMethod.DELETE, SHARING, expert, null).ok();
		put(duty, expert, "{\"online\":false}").ok();
		put(duty, expert, "{\"online\":true}").fails(409, "INVALID_STATE");
		agree(expert).ok();
		jdbc.update("update location_sharing_consents set version = '2026-12' where expert_id = ? "
				+ "and withdrawn_at is null", expert.id());
		put(duty, expert, "{\"online\":true}").fails(409, "INVALID_STATE");
		flags("live-tracking=off");
		put(duty, expert, "{\"online\":true}").ok();
	}

	@Test
	void aVisitThatIsHoursAwayIsNotSharedYet() {
		Visit v = visit();
		flags("live-tracking=on");
		agree(v.expert()).ok();
		move(v.expert(), 19.0400);
		seen(v, 19.0400);
		jdbc.update("update bookings set start_at = now() + interval '3 hours' where id = ?", UUID.fromString(v.id()));
		unseen(v);
	}

	@Test
	void blockingAndReassignmentEndIt() {
		Visit v = visit();
		Login other = onlineExpert(admin());
		flags("live-tracking=on");
		agree(v.expert()).ok();
		move(v.expert(), 19.0400);
		String before = get(v.path(), v.customer()).ok().at("$.data.assignmentId");
		jdbc.update("insert into user_blocks (blocker_id, blocked_id, reason) values (?, ?, 'test')", v.expert().id(),
				v.customer().id());
		unseen(v);
		jdbc.update("delete from user_blocks where blocker_id = ?", v.expert().id());
		seen(v, 19.0400);

		// Another expert takes over: nothing of the first one is left, and their own agreement is needed.
		jdbc.update("update bookings set expert_id = ?, assigned_at = now() where id = ?", other.id(),
				UUID.fromString(v.id()));
		move(other, 19.0500);
		Reply r = get(v.path(), v.customer()).ok();
		assertThat((Object) r.at("$.data.position")).isNull();
		assertThat((String) r.at("$.data.assignmentId")).isNotEqualTo(before);
	}

	@Test
	void theExpertsExportListsWhatTheyAgreedTo() {
		Login expert = onlineExpert(admin());
		flags("live-tracking=on");
		agree(expert).ok();
		call(HttpMethod.DELETE, SHARING, expert, null).ok();
		assertThat(get("/users/me/export", expert).ok().body()).contains("locationSharingConsents", "2026-12");
	}
}
