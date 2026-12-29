package com.takemyhelp.backend.modules.helper.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyDouble;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;
import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.modules.auth.service.RateLimiter;

/** What a road costs: who is counted, and when no call is made. */
class JobRouteServiceTest {

	private final Db db = mock(Db.class);
	private final RateLimiter limiter = mock(RateLimiter.class);
	private final GoogleRoutes roads = mock(GoogleRoutes.class);
	private final Clock clock = mock(Clock.class);
	private final UUID expert = UUID.randomUUID();
	private final UUID booking = UUID.randomUUID();
	private final Instant start = Instant.parse("2026-12-29T10:00:00Z");
	private final JobRouteService service = new JobRouteService(db, mock(ExpertService.class), limiter, roads, clock,
			500);

	@BeforeEach
	void setUp() {
		when(clock.instant()).thenReturn(start);
		when(db.require(anyString(), anyString(), any(), any())).thenReturn(new Db.Row(Map.of("latitude", 19.03,
				"longitude", 73.02, "from_lat", 19.01, "from_lng", 73.01, "fresh", true)));
		when(roads.configured()).thenReturn(true);
		when(roads.find(anyDouble(), anyDouble(), anyDouble(), anyDouble(), any())).thenAnswer(call -> {
			call.<Runnable>getArgument(4).run();
			return Optional.of(new GoogleRoutes.Road("abc", 772, 165, true));
		});
	}

	private void asked(int times) {
		verify(roads, times(times)).find(anyDouble(), anyDouble(), anyDouble(), anyDouble(), any());
	}

	@Test
	void everyCallCountsForTheExpertAndForAll() {
		service.route(expert, booking);
		verify(limiter).hit("job-route", expert.toString(), 60, Duration.ofHours(1));
		verify(limiter).hit("google-routes", "all", 500, Duration.ofDays(1));
	}

	@Test
	void theDailyTotalStopsEveryone() {
		doThrow(new ApiException(ErrorCode.RATE_LIMITED, "used up")).when(limiter).hit(eq("google-routes"),
				anyString(), anyInt(), any());
		assertThatThrownBy(() -> service.route(expert, booking)).isInstanceOf(ApiException.class);
	}

	@Test
	void aRepeatWithinSecondsIsAnsweredFromMemory() {
		Object first = service.route(expert, booking).get("route");
		when(clock.instant()).thenReturn(start.plusSeconds(14));
		assertThat(service.route(expert, booking).get("route")).isNotNull().isEqualTo(first);
		asked(1);
		verify(limiter, times(1)).hit(eq("google-routes"), anyString(), anyInt(), any());

		when(clock.instant()).thenReturn(start.plusSeconds(15));
		service.route(expert, booking);
		asked(2);
	}

	@Test
	void aRoadIsNotSharedBetweenJobsOrExperts() {
		service.route(expert, booking);
		service.route(expert, UUID.randomUUID());
		service.route(UUID.randomUUID(), booking);
		asked(3);
	}

	@Test
	void noRoadIsNotRemembered() {
		doReturn(Optional.empty()).when(roads).find(anyDouble(), anyDouble(), anyDouble(), anyDouble(), any());
		assertThat(service.route(expert, booking).get("route")).isNull();
		service.route(expert, booking);
		asked(2);
	}
}
