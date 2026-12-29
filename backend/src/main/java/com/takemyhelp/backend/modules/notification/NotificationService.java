package com.takemyhelp.backend.modules.notification;

import java.time.Clock;
import java.time.Duration;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.common.provider.Providers;
import com.takemyhelp.backend.common.security.Crypto;
import com.takemyhelp.backend.modules.configuration.ConfigurationService;
import com.takemyhelp.backend.modules.configuration.SettingCatalog;
import com.takemyhelp.backend.modules.auth.service.RateLimiter;
import com.takemyhelp.backend.modules.auth.service.SmsSender;

/**
 * Stored notification history plus a transactional outbox: the row is written with the change that
 * caused it, and delivery is retried separately. A dedupe key stops repeats.
 * Texts are sent in English, Hindi or Marathi; the Hindi and Marathi wording needs a native review.
 * Service names are the catalogue names and are not translated.
 */
@Service
@Transactional
public class NotificationService {

	private static final int MAX_ATTEMPTS = 5;
	private static final int MAX_DEVICES = 5;
	/** How long a claimed batch is left alone before another try is allowed. */
	private static final Duration LEASE = Duration.ofMinutes(5);

	/** Message key to text in English, Hindi and Marathi, in that order. */
	private final Db db;
	private final Providers.Push push;
	private final Clock clock;

	private final SmsSender sms;
	private final ConfigurationService configuration;
	private final SettingCatalog settings;
	private final Crypto crypto;
	private final RateLimiter limiter;

	public NotificationService(Db db, Providers.Push push, SmsSender sms, Crypto crypto, Clock clock,
			ConfigurationService configuration, SettingCatalog settings, RateLimiter limiter) {
		this.limiter = limiter;
		this.configuration = configuration;
		this.settings = settings;
		this.sms = sms;
		this.crypto = crypto;
		this.db = db;
		this.push = push;
		this.clock = clock;
	}

	/** Tells the customer, and the expert too when a visit is given or taken away. */
	public void bookingStatus(UUID bookingId, String status) {
		if (!NotificationTemplates.TEXT.containsKey("BOOKING_" + status)) {
			return;
		}
		db.find("SELECT customer_id, expert_id, service_title FROM bookings WHERE id = ?", bookingId).ifPresent(b -> {
			// A visit can reach the same state again after a change of expert or time.
			String time = String.valueOf(db.count("SELECT count(*) FROM booking_status_history WHERE booking_id = ? "
					+ "AND status = ?", bookingId, status));
			event(b.uuid("customer_id"), "BOOKING_" + status, b.str("service_title"), bookingId, time);
			if (b.uuid("expert_id") != null && (status.equals("ASSIGNED") || status.equals("CANCELLED"))) {
				event(b.uuid("expert_id"), "JOB_" + status, b.str("service_title"), bookingId, time);
			}
		});
	}

	/** Stores one message in the person's language; the same occurrence is never stored twice. */
	public void event(UUID user, String type, String title, UUID bookingId, String occurrence) {
		String language = db.find("SELECT coalesce((SELECT language FROM notification_preferences WHERE user_id = u.id), "
				+ "(SELECT language FROM experts WHERE user_id = u.id), 'English') AS language FROM users u WHERE u.id = ?",
				user).map(r -> r.str("language")).orElse("English");
		String spoken = NotificationTemplates.LANGUAGES.contains(language) ? language : "English";
		String body = (String) configuration.current().get(settings.require(NotificationTemplates.key(type, spoken)));
		UUID id = UUID.randomUUID();
		int added = db.update("INSERT INTO notifications (id, user_id, type, title, body, booking_id, dedupe_key) "
				+ "VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT (dedupe_key) DO NOTHING", id, user, type, title, body,
				bookingId, type + ":" + bookingId + ":" + user + ":" + occurrence);
		if (added == 1) {
			db.update("INSERT INTO notification_outbox (notification_id, channel) VALUES (?, 'PUSH')", id);
		}
	}

	public void preferences(UUID user, String language, boolean marketing) {
		db.update("INSERT INTO notification_preferences (user_id, language, marketing) VALUES (?, ?, ?) "
				+ "ON CONFLICT (user_id) DO UPDATE SET language = excluded.language, marketing = excluded.marketing, "
				+ "updated_at = now()", user, language, marketing);
	}

	@Transactional(readOnly = true)
	public List<Map<String, Object>> history(UUID user) {
		return db.json("SELECT id AS \"id\", type AS \"type\", title AS \"title\", body AS \"body\", "
				+ "booking_id AS \"bookingId\", read_at IS NOT NULL AS \"read\", created_at AS \"createdAt\" "
				+ "FROM notifications WHERE user_id = ? ORDER BY created_at DESC LIMIT 100", user);
	}

	public void markAllRead(UUID user) {
		db.update("UPDATE notifications SET read_at = now() WHERE user_id = ? AND read_at IS NULL", user);
	}

	public void registerDevice(UUID user, String token, String platform) {
		limiter.hit("device-token", user.toString(), 30, Duration.ofHours(1));
		db.update("INSERT INTO device_tokens (token, user_id, platform) VALUES (?, ?, ?) "
				+ "ON CONFLICT (token) DO UPDATE SET user_id = excluded.user_id, platform = excluded.platform, "
				+ "updated_at = now()", token, user, platform);
		// Reinstalls leave old tokens behind; only the newest few are kept.
		db.update("DELETE FROM device_tokens WHERE user_id = ? AND token NOT IN (SELECT token FROM device_tokens "
				+ "WHERE user_id = ? ORDER BY updated_at DESC LIMIT ?)", user, user, MAX_DEVICES);
	}

	public void removeDevice(UUID user, String token) {
		db.update("DELETE FROM device_tokens WHERE token = ? AND user_id = ?", token, user);
	}

	/**
	 * Delivers what is due, outside any database transaction. A short update claims a batch and pushes
	 * its next attempt past the lease, so a slow provider holds no locks, other servers skip the batch,
	 * and a crash only delays it. Delivery is at least once.
	 *
	 * <p>Due times are stamped and compared by the database's clock alone. It can run some milliseconds
	 * ahead of the application's, which made a message just queued look not yet due.
	 */
	@Scheduled(fixedDelayString = "${platform.outbox-interval:15s}", initialDelayString = "20s")
	@Transactional(propagation = Propagation.NOT_SUPPORTED)
	public void deliver() {
		for (Db.Row row : db.rows("""
				UPDATE notification_outbox o SET attempts = o.attempts + 1,
				       next_attempt_at = now() + make_interval(secs => ?)
				  FROM notifications n
				 WHERE n.id = o.notification_id AND o.id IN (SELECT q.id FROM notification_outbox q
				       JOIN notifications m ON m.id = q.notification_id
				       WHERE q.status = 'PENDING' AND q.next_attempt_at <= now()
				       -- An offer lasts about a minute, so it does not wait behind other messages.
				       ORDER BY (m.type = 'JOB_OFFER') DESC, q.next_attempt_at LIMIT 20 FOR UPDATE OF q SKIP LOCKED)
				RETURNING o.id, o.attempts, n.user_id, n.type, n.booking_id, n.title, n.body
				""", LEASE.toSeconds())) {
			String error = "No push provider is configured";
			boolean sent = false;
			try {
				Map<String, String> data = new HashMap<>(Map.of("type", row.str("type")));
				Duration ttl = null;
				if ("JOB_OFFER".equals(row.str("type"))) {
					// Nothing is sent for an offer that has expired, been answered or been withdrawn.
					var offer = db.find("SELECT id, expires_at FROM job_offers WHERE booking_id = ? AND expert_id = ? "
							+ "AND status = 'PENDING' AND expires_at > ?", row.uuid("booking_id"), row.uuid("user_id"),
							clock.instant());
					if (offer.isEmpty()) {
						db.update("UPDATE notification_outbox SET status = 'FAILED', last_error = 'Offer no longer open' "
								+ "WHERE id = ? AND attempts = ?", row.uuid("id"), row.num("attempts"));
						continue;
					}
					data.put("offerId", offer.get().uuid("id").toString());
					ttl = Duration.between(clock.instant(), offer.get().time("expires_at"));
				}
				sent = push.send(row.uuid("user_id"), row.str("title"), row.str("body"), data, ttl).accepted();
			} catch (RuntimeException e) {
				error = e.getClass().getSimpleName();
			}
			finish("notification_outbox", row, sent, error);
		}
		for (Db.Row row : db.rows("""
				UPDATE sms_outbox SET attempts = attempts + 1, next_attempt_at = now() + make_interval(secs => ?)
				 WHERE id IN (SELECT id FROM sms_outbox WHERE status = 'PENDING' AND next_attempt_at <= now()
				       ORDER BY next_attempt_at LIMIT 20 FOR UPDATE SKIP LOCKED)
				RETURNING id, attempts, phone_enc, message
				""", LEASE.toSeconds())) {
			String error = null;
			try {
				sms.sendMessage(crypto.decryptText(row.str("phone_enc")), row.str("message"));
			} catch (RuntimeException e) {
				error = e.getClass().getSimpleName();
			}
			finish("sms_outbox", row, error == null, error);
			// The number is not needed once the message has gone or been given up on.
			db.update("UPDATE sms_outbox SET phone_enc = NULL WHERE id = ? AND status <> 'PENDING'", row.uuid("id"));
		}
	}

	/** Matching on the attempt number stops a worker whose lease ran out from overwriting a newer try. */
	private void finish(String table, Db.Row row, boolean sent, String error) {
		int attempts = row.num("attempts");
		if (sent) {
			db.update("UPDATE " + table + " SET status = 'SENT', sent_at = now(), last_error = NULL "
					+ "WHERE id = ? AND attempts = ?", row.uuid("id"), attempts);
		} else {
			db.update("UPDATE " + table + " SET status = ?, next_attempt_at = now() + make_interval(secs => ?), "
					+ "last_error = ? WHERE id = ? AND attempts = ?", attempts >= MAX_ATTEMPTS ? "FAILED" : "PENDING",
					30L << attempts, error, row.uuid("id"), attempts);
		}
	}
}
