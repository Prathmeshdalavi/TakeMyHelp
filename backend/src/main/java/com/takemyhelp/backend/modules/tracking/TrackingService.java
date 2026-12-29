package com.takemyhelp.backend.modules.tracking;

import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.takemyhelp.backend.common.audit.Audit;
import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;
import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.common.util.Hashes;
import com.takemyhelp.backend.config.VisitProperties;
import com.takemyhelp.backend.modules.auth.service.RateLimiter;
import com.takemyhelp.backend.modules.configuration.ConfigurationService;
import com.takemyhelp.backend.modules.configuration.SettingCatalog;
import com.takemyhelp.backend.modules.helper.service.ExpertService;

/**
 * Lets a customer see the expert travelling to them. Off unless the feature flag {@code live-tracking=on}.
 * Even then a position leaves the server only while every condition in {@link #SHARED} holds, so ending any
 * one of them (arriving, going offline, withdrawing consent, reassignment) ends sharing with the next request.
 */
@Service
@Transactional
public class TrackingService {

	public static final String FLAG = "live-tracking";
	/** Change this whenever the wording the worker agrees to changes: everyone is then asked again. */
	public static final String CONSENT_VERSION = "2026-12b";

	/** A booking whose expert the customer may see now. Parameters: consent version, seconds before the start. */
	private static final String SHARED = """
			  FROM bookings b
			  JOIN experts e ON e.user_id = b.expert_id AND e.online AND e.status = 'ACTIVE'
			  JOIN location_sharing_consents c ON c.expert_id = b.expert_id AND c.withdrawn_at IS NULL
			       AND c.version = ?
			 WHERE b.status = 'ASSIGNED' AND b.start_at <= now() + make_interval(secs => ?)
			   AND NOT EXISTS (SELECT 1 FROM user_blocks x WHERE (x.blocker_id, x.blocked_id)
			       IN ((b.expert_id, b.customer_id), (b.customer_id, b.expert_id)))
			""";

	private final Db db;
	private final Audit audit;
	private final RateLimiter limiter;
	private final ExpertService experts;
	private final VisitProperties visit;
	private final ConfigurationService configuration;
	private final SettingCatalog settings;

	public TrackingService(Db db, Audit audit, RateLimiter limiter, ExpertService experts, VisitProperties visit,
			ConfigurationService configuration, SettingCatalog settings) {
		this.db = db;
		this.audit = audit;
		this.limiter = limiter;
		this.experts = experts;
		this.visit = visit;
		this.configuration = configuration;
		this.settings = settings;
	}

	/** What the customer of this booking may see. The expert's first name only, and never a past position. */
	public Map<String, Object> track(UUID customer, UUID id) {
		limiter.hit("tracking", customer.toString(), 60, Duration.ofMinutes(1));
		Db.Row b = db.require("Booking", """
				SELECT b.id, b.status, b.expert_id, b.assigned_at, b.latitude, b.longitude, b.address_label,
				       b.service_title, u.full_name,
				       (SELECT round(avg(r.stars), 1) FROM booking_ratings r JOIN bookings x ON x.id = r.booking_id
				         WHERE x.expert_id = b.expert_id) AS rating
				  FROM bookings b LEFT JOIN users u ON u.id = b.expert_id
				 WHERE b.id = ? AND b.customer_id = ?
				""", id, customer);
		if (!on()) {
			throw new ApiException(ErrorCode.INVALID_STATE, "Live tracking is not available");
		}
		if (b.uuid("expert_id") == null || b.dbl("latitude") == null || b.dbl("longitude") == null) {
			throw new ApiException(ErrorCode.INVALID_STATE, "This visit cannot be tracked");
		}
		boolean sharing = db.count("SELECT count(*) " + SHARED + " AND b.id = ?", CONSENT_VERSION,
				visit.trackingBefore().toSeconds(), id) > 0;
		String name = b.str("full_name");
		Map<String, Object> helper = new LinkedHashMap<>();
		helper.put("firstName", name == null || name.isBlank() ? "Your expert" : name.strip().split("\\s+")[0]);
		helper.put("rating", b.dbl("rating"));
		helper.put("serviceName", b.str("service_title"));

		Map<String, Object> out = new LinkedHashMap<>();
		// Changes with every assignment and says nothing about who the expert is.
		out.put("assignmentId", Hashes.sha256Hex(id + ":" + b.uuid("expert_id") + ":" + b.time("assigned_at"))
				.substring(0, 16));
		out.put("status", b.str("status"));
		out.put("home", Map.of("latitude", b.dbl("latitude"), "longitude", b.dbl("longitude")));
		out.put("addressLabel", b.str("address_label"));
		out.put("helper", helper);
		out.put("sharing", sharing);
		out.put("position", sharing ? position(id) : null);
		return out;
	}

	/** The newest position sent for this booking since it was assigned and agreed to, if it is still fresh. */
	private Map<String, Object> position(UUID booking) {
		return db.find("""
				SELECT h.latitude, h.longitude, greatest(0, extract(epoch FROM now() - h.recorded_at))::int AS age
				  FROM location_history h
				  JOIN bookings b ON b.id = h.booking_id AND b.expert_id = h.expert_id
				  JOIN location_sharing_consents c ON c.expert_id = h.expert_id AND c.withdrawn_at IS NULL
				 WHERE b.id = ? AND h.recorded_at >= greatest(b.assigned_at, c.accepted_at)
				   AND h.recorded_at > now() - interval '5 minutes'
				 ORDER BY h.recorded_at DESC, h.id DESC LIMIT 1
				""", booking).map(p -> {
			Map<String, Object> out = new LinkedHashMap<>();
			out.put("latitude", p.dbl("latitude"));
			out.put("longitude", p.dbl("longitude"));
			// An age, not a time: the customer's phone may have a wrong clock.
			out.put("ageSeconds", p.num("age"));
			return out;
		}).orElse(null);
	}

	/** The expert's own switch, and whether a customer can see them right now. */
	public Map<String, Object> sharing(UUID expert) {
		Map<String, Object> out = new LinkedHashMap<>();
		out.put("available", on());
		out.put("version", CONSENT_VERSION);
		out.put("given", db.count("SELECT count(*) FROM location_sharing_consents WHERE expert_id = ? "
				+ "AND withdrawn_at IS NULL AND version = ?", expert, CONSENT_VERSION) > 0);
		out.put("visibleNow", on() && db.count("SELECT count(*) " + SHARED + " AND b.expert_id = ?", CONSENT_VERSION,
				visit.trackingBefore().toSeconds(), expert) > 0);
		return out;
	}

	public Map<String, Object> agree(UUID expert, String version) {
		// Locks the expert's row, so two taps cannot record two agreements.
		experts.require(expert, true);
		if (!on()) {
			throw new ApiException(ErrorCode.INVALID_STATE, "Live tracking is not available");
		}
		// The agreement has to be to the words the worker was actually shown.
		if (!CONSENT_VERSION.equals(version)) {
			throw new ApiException(ErrorCode.INVALID_STATE, "Update the app to turn this on");
		}
		db.update("UPDATE location_sharing_consents SET withdrawn_at = now() WHERE expert_id = ? "
				+ "AND withdrawn_at IS NULL AND version <> ?", expert, version);
		if (db.update("INSERT INTO location_sharing_consents (expert_id, version) SELECT ?, ? WHERE NOT EXISTS "
				+ "(SELECT 1 FROM location_sharing_consents WHERE expert_id = ? AND withdrawn_at IS NULL)", expert,
				version, expert) > 0) {
			audit.record(expert, "LOCATION_SHARING_AGREED", "expert", expert, version);
		}
		return sharing(expert);
	}

	/** Always allowed. Hides the expert at once; they have to agree again before they can next go online. */
	public Map<String, Object> withdraw(UUID expert) {
		if (db.update("UPDATE location_sharing_consents SET withdrawn_at = now() WHERE expert_id = ? "
				+ "AND withdrawn_at IS NULL", expert) > 0) {
			audit.record(expert, "LOCATION_SHARING_WITHDRAWN", "expert", expert, null);
		}
		return sharing(expert);
	}

	private boolean on() {
		return settings.featureOn(configuration.current(), FLAG, false);
	}
}
