package com.takemyhelp.backend.modules;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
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
import com.takemyhelp.backend.modules.notification.NotificationService;

/**
 * The application's clock and the database's are not the same clock, and the database's can be ahead. What has
 * just been saved must still count as current: a queued message goes out, and a new coupon can be used.
 */
@Import(ClockSkewTest.SlowClock.class)
class ClockSkewTest extends IntegrationTestSupport {

	/** Who was pushed. */
	static final List<UUID> SENT = new CopyOnWriteArrayList<>();

	/** When set, the application clock stands still here, as a coarse one does for some milliseconds. */
	static volatile Instant STOPPED;

	@TestConfiguration
	static class SlowClock {
		@Bean
		@Primary
		Clock behindTheDatabase() {
			return new Clock() {
				@Override
				public Instant instant() {
					Instant held = STOPPED;
					return held != null ? held : Instant.now().minusSeconds(5);
				}

				@Override
				public ZoneId getZone() {
					return ZoneOffset.UTC;
				}

				@Override
				public Clock withZone(ZoneId zone) {
					return this;
				}
			};
		}

		@Bean
		@Primary
		Providers.Push recordingPush() {
			return (user, title, body, data, ttl) -> {
				SENT.add(user);
				return new Providers.Delivery(true, true, "TEST");
			};
		}
	}

	@Autowired
	private NotificationService notifications;

	@Test
	void aPushJustQueuedIsSentInTheSameRound() {
		Login c = customer();
		jdbc.update("update notification_outbox set status = 'FAILED' where status = 'PENDING'");

		notifications.event(c.id(), "BOOKING_CONFIRMED", "Cleaning", null, UUID.randomUUID().toString());
		notifications.deliver();

		assertThat(SENT).contains(c.id());
	}

	@Test
	void anSmsJustQueuedIsTriedInTheSameRound() {
		Login expert = onlineExpert(admin());
		jdbc.update("update sms_outbox set status = 'FAILED' where status = 'PENDING'");
		post("/experts/me/referrals", expert, "{\"name\":\"Pooja\",\"phone\":\"" + randomPhone() + "\"}").ok();

		notifications.deliver();

		Map<String, Object> sms = jdbc.queryForMap("select * from sms_outbox where created_by = ?", expert.id());
		assertThat(sms).containsEntry("attempts", 1);
		// A failed try waits for its retry, measured by the same clock that decides what is due.
		assertThat(jdbc.queryForObject("select next_attempt_at > now() + interval '30 seconds' from sms_outbox "
				+ "where created_by = ? and status = 'PENDING'", Boolean.class, expert.id())).isTrue();
	}

	@Test
	void aCouponJustSavedIsAlreadyOffered() {
		Login admin = admin();
		Login c = customer();
		String code = "SKEW" + randomPhone().substring(4);
		put("/admin/coupons", admin, "{\"code\":\"" + code + "\",\"percent\":10,\"maxDiscount\":50,\"minService\":0,"
				+ "\"firstBookingOnly\":false,\"perUserLimit\":1,\"active\":true,\"advertised\":true}").ok();

		assertThat(get("/offers", c).ok().body()).contains(code);
	}

	@Test
	void aTimeSavedWithMoreDigitsThanTheDatabaseKeepsIsNotInTheFuture() {
		Login admin = admin();
		Login c = customer();
		String code = "TICK" + randomPhone().substring(4);
		// Seven digits after the second; the database keeps six and would round this one up.
		STOPPED = Instant.now().truncatedTo(ChronoUnit.SECONDS).plusNanos(123_456_700);
		try {
			put("/admin/coupons", admin, "{\"code\":\"" + code + "\",\"percent\":10,\"maxDiscount\":50,\"minService\":0,"
					+ "\"firstBookingOnly\":false,\"perUserLimit\":1,\"active\":true,\"advertised\":true}").ok();

			assertThat(get("/offers", c).ok().body()).contains(code);
		} finally {
			STOPPED = null;
		}
	}
}
