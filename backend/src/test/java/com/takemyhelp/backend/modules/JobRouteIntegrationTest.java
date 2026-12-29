package com.takemyhelp.backend.modules;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyDouble;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import com.takemyhelp.backend.IntegrationTestSupport;
import com.takemyhelp.backend.modules.helper.service.GoogleRoutes;

/** The road on the worker's job map: for the assigned expert, until they arrive. */
class JobRouteIntegrationTest extends IntegrationTestSupport {

	@MockitoBean
	private GoogleRoutes roads;

	@Test
	void onlyTheAssignedExpertGetsTheRoadAndOnlyOnTheWay() {
		quietDispatch();
		Login expert = onlineExpert(admin());
		Login other = onlineExpert(admin());
		Login customer = customer();
		topUp(customer, 1000);
		String booking = instantBooking(customer, expert);
		payByWallet(customer, booking).ok();
		String offer = get("/experts/me/offers/current", expert).ok().at("$.data.offerId");
		post("/experts/me/offers/" + offer + "/accept", expert, null).ok();
		String path = "/experts/me/jobs/" + booking + "/route";

		// Without a key nobody's position goes anywhere.
		Reply none = get(path, expert).ok();
		assertThat((Boolean) none.at("$.data.available")).isFalse();
		verify(roads, never()).find(anyDouble(), anyDouble(), anyDouble(), anyDouble(), any());

		when(roads.configured()).thenReturn(true);
		when(roads.find(anyDouble(), anyDouble(), anyDouble(), anyDouble(), any()))
				.thenReturn(Optional.of(new GoogleRoutes.Road("abc", 772, 165, true)));
		Reply r = get(path, expert).ok();
		assertThat((String) r.at("$.data.route.polyline")).isEqualTo("abc");
		assertThat(r.number("$.data.route.durationSeconds")).isEqualTo(165.0);
		assertThat(r.number("$.data.route.distanceMeters")).isEqualTo(772.0);
		assertThat((Boolean) r.at("$.data.route.traffic")).isTrue();

		// The phone lost its position: no way is worked out from an old one.
		jdbc.update("update experts set location_at = now() - interval '3 minutes' where user_id = ?", expert.id());
		assertThat((Object) get(path, expert).ok().at("$.data.route")).isNull();

		get(path, other).fails(404, "NOT_FOUND");
		assertThat(get(path, customer).status()).isEqualTo(403);
		put("/experts/me/location", expert, "{\"latitude\":19.0330,\"longitude\":73.0297,\"accuracyMeters\":10}").ok();
		post("/experts/me/jobs/" + booking + "/arrive", expert, null).ok();
		get(path, expert).fails(404, "NOT_FOUND");
	}
}
