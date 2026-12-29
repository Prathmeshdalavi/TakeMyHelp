package com.takemyhelp.backend.modules;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

import com.takemyhelp.backend.IntegrationTestSupport;

/**
 * Nearby-worker search. Every test works in an empty part of the map that differs per run, so workers made
 * by other tests never fall inside the search circle. Runs on whichever engine the database has: with PostGIS
 * the query uses ST_DWithin and ST_Distance, without it the SQL great-circle formula.
 */
class NearbyExpertIntegrationTest extends IntegrationTestSupport {

	private static final double KM_PER_DEGREE = 111.195;

	private final double lat = 24 + ThreadLocalRandom.current().nextDouble(3);
	private final double lon = 70 + ThreadLocalRandom.current().nextDouble(10);
	private final List<String> zones = new ArrayList<>();

	@AfterEach
	void tidy() {
		zones.forEach(id -> {
			jdbc.update("delete from expert_zones where zone_id = ?::uuid", id);
			jdbc.update("update service_zones set active = false where id = ?::uuid", id);
		});
	}

	private double north(double km) {
		return lat + km / KM_PER_DEGREE;
	}

	private Login workerAt(double latitude, double longitude) {
		Login e = onlineExpert(admin());
		jdbc.update("update experts set latitude = ?, longitude = ?, location_at = now() where user_id = ?", latitude,
				longitude, e.id());
		return e;
	}

	private Reply search(Login who, String query) {
		return get("/customers/me/nearby-experts?latitude=" + lat + "&longitude=" + lon + query, who);
	}

	private List<String> ids(Reply reply) {
		return reply.ok().at("$.data.experts[*].expertId");
	}

	@Test
	void defaultsToThreeKilometresAndOrdersByDistance() {
		Login near = workerAt(north(1.0), lon);
		Login edge = workerAt(north(2.9), lon);
		Login far = workerAt(north(3.2), lon);
		Reply found = search(customer(), "");
		assertThat(found.ok().number("$.data.radiusKm")).isEqualTo(3.0);
		assertThat(ids(found)).containsExactly(near.id().toString(), edge.id().toString());
		assertThat(ids(found)).doesNotContain(far.id().toString());
		// ST_Distance gives about a kilometre, shown in steps of 100 m, never below 100 m.
		assertThat(found.number("$.data.experts[0].distanceMeters")).isBetween(1000.0, 1100.0);
		assertThat(found.number("$.data.experts[1].distanceMeters")).isBetween(2900.0, 3000.0);
	}

	@Test
	void largerRadiusIsAllowedUpToFiveKilometres() {
		Login worker = workerAt(north(4.5), lon);
		assertThat(ids(search(customer(), ""))).doesNotContain(worker.id().toString());
		assertThat(ids(search(customer(), "&radiusKm=5"))).contains(worker.id().toString());
		assertThat(search(customer(), "&radiusKm=5.1").status()).isEqualTo(400);
		assertThat(search(customer(), "&radiusKm=0").status()).isEqualTo(400);
		assertThat(search(customer(), "&radiusKm=-2").status()).isEqualTo(400);
		assertThat(get("/customers/me/nearby-experts?latitude=95&longitude=10", customer()).status()).isEqualTo(400);
	}

	@Test
	void staleInvalidOfflineAndSuspendedWorkersAreNeverReturned() {
		Login ok = workerAt(north(1), lon);
		Login stale = workerAt(north(1), lon);
		jdbc.update("update experts set location_at = now() - interval '10 minutes' where user_id = ?", stale.id());
		Login never = workerAt(north(1), lon);
		jdbc.update("update experts set location_at = null where user_id = ?", never.id());
		Login future = workerAt(north(1), lon);
		jdbc.update("update experts set location_at = now() + interval '1 hour' where user_id = ?", future.id());
		Login offline = workerAt(north(1), lon);
		jdbc.update("update experts set online = false where user_id = ?", offline.id());
		Login suspended = workerAt(north(1), lon);
		jdbc.update("update experts set status = 'SUSPENDED' where user_id = ?", suspended.id());
		Login blockedAccount = workerAt(north(1), lon);
		jdbc.update("update users set status = 'BLOCKED' where id = ?", blockedAccount.id());

		List<String> found = ids(search(customer(), ""));
		assertThat(found).contains(ok.id().toString());
		assertThat(found).doesNotContain(stale.id().toString(), never.id().toString(), future.id().toString(),
				offline.id().toString(), suspended.id().toString(), blockedAccount.id().toString());
	}

	@Test
	void workersOnALiveVisitOrBlockedEitherWayAreLeftOut() {
		Login customer = customer();
		Login busy = workerAt(north(1), lon);
		Login blockedByMe = workerAt(north(1), lon);
		Login blockedMe = workerAt(north(1), lon);
		Login free = workerAt(north(1), lon);
		jdbc.update("insert into user_blocks (blocker_id, blocked_id) values (?, ?)", customer.id(), blockedByMe.id());
		jdbc.update("insert into user_blocks (blocker_id, blocked_id) values (?, ?)", blockedMe.id(), customer.id());
		UUID booking = UUID.randomUUID();
		insertLiveBooking(booking, customer, busy);

		List<String> found = ids(search(customer, ""));
		assertThat(found).contains(free.id().toString());
		assertThat(found).doesNotContain(busy.id().toString(), blockedByMe.id().toString(),
				blockedMe.id().toString());
	}

	private void insertLiveBooking(UUID booking, Login customer, Login expert) {
		jdbc.update("""
				insert into bookings (id, code, customer_id, service_title, kind, status, start_at, minutes,
				                      service_paise, original_paise, platform_fee_paise, tax_paise, total_paise,
				                      address_label, address_line1, address_line2, expert_id, check_in_code, check_out_code)
				values (?, ?, ?, 'Cleaning', 'INSTANT', 'ASSIGNED', now(), 60, 10000, 10000, 0, 0, 10000,
				        'Home', 'x', 'y', ?, '1234', '5678')
				""", booking, "N" + booking.toString().substring(0, 8), customer.id(), expert.id());
	}

	@Test
	void serviceAreaRestrictsWorkersWhoHaveOne() {
		Login unrestricted = workerAt(north(1), lon);
		Login inside = workerAt(north(1), lon);
		Login outside = workerAt(north(1), lon);
		String around = zone(lat, lon, 4);
		String elsewhere = zone(lat + 1, lon + 1, 4);
		jdbc.update("insert into expert_zones (expert_id, zone_id) values (?, ?::uuid)", inside.id(), around);
		jdbc.update("insert into expert_zones (expert_id, zone_id) values (?, ?::uuid)", outside.id(), elsewhere);

		List<String> found = ids(search(customer(), ""));
		assertThat(found).contains(unrestricted.id().toString(), inside.id().toString());
		assertThat(found).doesNotContain(outside.id().toString());
	}

	private String zone(double latitude, double longitude, double radiusKm) {
		String name = "Near " + UUID.randomUUID().toString().substring(0, 12);
		jdbc.update("insert into service_zones (name, city, latitude, longitude, radius_km) values (?, 'Test City', ?, ?, ?)",
				name, latitude, longitude, radiusKm);
		String id = jdbc.queryForObject("select id::text from service_zones where name = ?", String.class, name);
		zones.add(id);
		return id;
	}

	@Test
	void answersCarryNoLocationOrPrivateDetails() {
		workerAt(north(1), lon);
		String body = search(customer(), "").ok().body();
		assertThat(body).contains("expertId", "firstName", "distanceMeters");
		assertThat(body).doesNotContainIgnoringCase("latitude\":").doesNotContainIgnoringCase("longitude\":")
				.doesNotContainIgnoringCase("phone").doesNotContain("Devi");
	}

	@Test
	void onlyCustomersMaySearch() {
		Login worker = workerAt(north(1), lon);
		assertThat(search(worker, "").status()).isEqualTo(403);
		assertThat(search(admin(), "").status()).isEqualTo(403);
		assertThat(search(null, "").status()).isEqualTo(401);
	}

	@Test
	void theSpatialIndexExistsWhenPostgisIsInstalled() {
		Boolean postgis = jdbc.queryForObject(
				"select to_regprocedure('st_makepoint(double precision, double precision)') is not null", Boolean.class);
		Integer index = jdbc.queryForObject(
				"select count(*) from pg_indexes where indexname = 'ix_experts_online_location_spatial' "
						+ "and indexdef ilike '%using gist%'", Integer.class);
		assertThat(index).isEqualTo(Boolean.TRUE.equals(postgis) ? 1 : 0);
	}

	@Test
	void coordinateBoundariesAreAcceptedAndInvalidOrMissingValuesRefused() {
		Login customer = customer();
		String path = "/customers/me/nearby-experts?";
		// The limits themselves are valid places, and nobody works there.
		for (String edge : List.of("latitude=90&longitude=180", "latitude=-90&longitude=-180")) {
			assertThat(ids(get(path + edge, customer))).as(edge).isEmpty();
		}
		for (String bad : List.of("latitude=90.1&longitude=0", "latitude=0&longitude=-180.1", "latitude=NaN&longitude=0",
				"latitude=0&longitude=Infinity", "latitude=abc&longitude=0", "latitude=10", "longitude=10", "")) {
			assertThat(get(path + bad, customer).status()).as(bad).isEqualTo(400);
		}
		assertThat(search(customer, "&radiusKm=NaN").status()).isEqualTo(400);
	}

	@Test
	void workersOnApprovedLeaveTodayAreNotOffered() {
		Login worker = workerAt(north(1), lon);
		jdbc.update("insert into leaves (expert_id, from_date, to_date, reason, status) "
				+ "values (?, current_date - 1, current_date + 1, 'Sick', 'PENDING')", worker.id());
		assertThat(ids(search(customer(), ""))).contains(worker.id().toString());
		jdbc.update("update leaves set status = 'APPROVED' where expert_id = ?", worker.id());
		assertThat(ids(search(customer(), ""))).doesNotContain(worker.id().toString());
	}

	@Test
	void theAnswerSaysWhetherThePointCanBeBooked() {
		assertThat(search(customer(), "").ok().<Boolean>at("$.data.serviceable")).isFalse();
		zone(lat, lon, 5);
		assertThat(search(customer(), "").ok().<Boolean>at("$.data.serviceable")).isTrue();
	}

	@Test
	void aWorkerWhoStoppedReportingIsNoLongerListedOnceOffersStop() {
		Login worker = workerAt(north(1), lon);
		jdbc.update("update experts set location_at = now() - interval '30 seconds' where user_id = ?", worker.id());
		assertThat(ids(search(customer(), ""))).contains(worker.id().toString());
		// Older than allocation.location-fresh-seconds (60): the same age at which new offers stop.
		jdbc.update("update experts set location_at = now() - interval '90 seconds' where user_id = ?", worker.id());
		assertThat(ids(search(customer(), ""))).doesNotContain(worker.id().toString());
	}
}
