package com.takemyhelp.backend.modules.helper.service;

import java.time.Clock;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.env.Environment;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.modules.configuration.ConfigurationService;
import com.takemyhelp.backend.modules.configuration.SettingCatalog;
import com.takemyhelp.backend.modules.notification.NotificationService;

/**
 * Offers waiting visits to online experts whose phone can be pushed to. Without it an offer exists only
 * once the expert's app asks, which a locked phone may not. Who is eligible is decided exactly as when
 * the app asks ({@link JobService#currentOffer}).
 */
@Component
public class OfferDispatchJob {

	private static final Logger log = LoggerFactory.getLogger(OfferDispatchJob.class);
	private static final int BATCH = 200;

	private final Db db;
	private final JobService jobs;
	private final NotificationService notifications;
	private final ConfigurationService configuration;
	private final SettingCatalog settings;
	private final Clock clock;
	private final boolean pushing;

	public OfferDispatchJob(Db db, JobService jobs, NotificationService notifications,
			ConfigurationService configuration, SettingCatalog settings, Clock clock, Environment env) {
		this.db = db;
		this.jobs = jobs;
		this.notifications = notifications;
		this.configuration = configuration;
		this.settings = settings;
		this.clock = clock;
		this.pushing = !"none".equals(env.getProperty("providers.push", "none"));
	}

	@Scheduled(fixedDelayString = "${platform.offer-dispatch-interval:5s}", initialDelayString = "25s")
	public void run() {
		if (!pushing) {
			return;
		}
		// Only a fresh position: with none, the distance to the visit could not be checked.
		var since = clock.instant().minusSeconds(configuration.current().get(settings.locationFreshSeconds));
		for (Db.Row expert : db.rows("""
				SELECT e.user_id FROM experts e
				 WHERE e.online AND e.location_at > ?
				   AND EXISTS (SELECT 1 FROM device_tokens d WHERE d.user_id = e.user_id)
				   AND NOT EXISTS (SELECT 1 FROM job_offers o WHERE o.expert_id = e.user_id
				                    AND o.status = 'PENDING' AND o.expires_at > now())
				 ORDER BY random() LIMIT ?
				""", since, BATCH)) {
			try {
				jobs.currentOffer(expert.uuid("user_id"));
			} catch (RuntimeException e) {
				// One expert who may not work must not stop the others.
				log.debug("No offer for {}: {}", expert.uuid("user_id"), e.getClass().getSimpleName());
			}
		}
		// Offers last about a minute, so they do not wait for the ordinary delivery round.
		notifications.deliver();
	}
}
