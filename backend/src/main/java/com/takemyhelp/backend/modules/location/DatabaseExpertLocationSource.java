package com.takemyhelp.backend.modules.location;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import org.springframework.stereotype.Component;

import com.takemyhelp.backend.common.persistence.Db;
import com.takemyhelp.backend.modules.booking.service.ScheduleRules;
import com.takemyhelp.backend.modules.zone.ZoneService;

/**
 * Nearby workers from PostgreSQL. With PostGIS the filter is {@code ST_DWithin} on a geography (metres,
 * SRID 4326) and the distance is {@code ST_Distance}; the expression is the one indexed by
 * {@code ix_experts_online_location_spatial} in afterMigrate.sql, so the index narrows the rows first.
 * Without PostGIS the same rules run on a great-circle formula in SQL.
 *
 * <p>Eligible means: online, active, an active account, a valid and fresh position, not on a live visit,
 * not on approved leave today, not blocked either way, and inside one of the worker's service areas when the worker has any.
 */
@Component
public class DatabaseExpertLocationSource implements ExpertLocationSource {

	/** The same expression as the index. Do not change one without the other. */
	private static final String WORKER_POINT = "(ST_SetSRID(ST_MakePoint(e.longitude, e.latitude), 4326))::geography";
	private static final String SEARCH_POINT = "ST_SetSRID(ST_MakePoint(?::float8, ?::float8), 4326)::geography";
	private static final String HAVERSINE = "12742000 * asin(least(1, sqrt(power(sin(radians(?::float8 - %1$s.latitude) / 2), 2)"
			+ " + cos(radians(%1$s.latitude)) * cos(radians(?::float8))"
			+ " * power(sin(radians(?::float8 - %1$s.longitude) / 2), 2))))";
	/** A position stamped slightly in the future is a clock fault, not a fresh fix. */
	private static final Duration CLOCK_SKEW = Duration.ofMinutes(1);

	private final Db db;
	private final ZoneService zones;
	private final Clock clock;
	private final ScheduleRules schedule;

	public DatabaseExpertLocationSource(Db db, ZoneService zones, Clock clock, ScheduleRules schedule) {
		this.schedule = schedule;
		this.db = db;
		this.zones = zones;
		this.clock = clock;
	}

	@Override
	public List<Match> within(double latitude, double longitude, double radiusMeters, Instant freshAfter,
			UUID customer, int limit) {
		boolean postgis = zones.usesPostgis();
		List<Object> args = new ArrayList<>();
		StringBuilder sql = new StringBuilder("SELECT e.user_id, u.full_name, ");
		distance(sql, args, postgis, "e", latitude, longitude);
		sql.append(" AS meters, (SELECT avg(r.stars)::float8 FROM booking_ratings r JOIN bookings x ON x.id = r.booking_id"
				+ " WHERE x.expert_id = e.user_id) AS rating"
				+ " FROM experts e JOIN users u ON u.id = e.user_id AND u.status = 'ACTIVE'"
				+ " WHERE e.online AND e.status = 'ACTIVE' AND e.latitude IS NOT NULL AND e.longitude IS NOT NULL"
				+ " AND e.latitude BETWEEN -90 AND 90 AND e.longitude BETWEEN -180 AND 180"
				+ " AND NOT (e.latitude = 0 AND e.longitude = 0)"
				+ " AND e.location_at > ? AND e.location_at <= ? AND e.user_id <> ? AND ");
		args.add(freshAfter);
		args.add(clock.instant().plus(CLOCK_SKEW));
		args.add(customer);
		if (postgis) {
			sql.append("ST_DWithin(").append(WORKER_POINT).append(", ").append(SEARCH_POINT).append(", ?::float8)");
			args.add(longitude);
			args.add(latitude);
			args.add(radiusMeters);
		} else {
			sql.append("(");
			distance(sql, args, false, "e", latitude, longitude);
			sql.append(") <= ?::float8");
			args.add(radiusMeters);
		}
		sql.append(" AND NOT EXISTS (SELECT 1 FROM bookings x WHERE x.expert_id = e.user_id"
				+ " AND x.status IN ('ASSIGNED', 'ARRIVED', 'IN_PROGRESS'))"
				+ " AND NOT EXISTS (SELECT 1 FROM leaves l WHERE l.expert_id = e.user_id AND l.status = 'APPROVED'"
				+ " AND ? BETWEEN l.from_date AND l.to_date)"
				+ " AND NOT EXISTS (SELECT 1 FROM user_blocks k WHERE (k.blocker_id = ? AND k.blocked_id = e.user_id)"
				+ " OR (k.blocker_id = e.user_id AND k.blocked_id = ?))"
				+ " AND (NOT EXISTS (SELECT 1 FROM expert_zones z WHERE z.expert_id = e.user_id)"
				+ " OR EXISTS (SELECT 1 FROM expert_zones z JOIN service_zones s ON s.id = z.zone_id AND s.active"
				+ " WHERE z.expert_id = e.user_id AND CASE WHEN s.boundary_geojson IS NOT NULL"
				+ " THEN zone_outline_covers(s.boundary_geojson, ?::float8, ?::float8) ELSE ");
		args.add(schedule.today());
		args.add(customer);
		args.add(customer);
		args.add(latitude);
		args.add(longitude);
		if (postgis) {
			sql.append("ST_DWithin((ST_SetSRID(ST_MakePoint(s.longitude, s.latitude), 4326))::geography, ")
					.append(SEARCH_POINT).append(", s.radius_km * 1000) END))");
			args.add(longitude);
			args.add(latitude);
		} else {
			distance(sql, args, false, "s", latitude, longitude);
			sql.append(" <= s.radius_km * 1000 END))");
		}
		sql.append(" ORDER BY meters, e.user_id LIMIT ?");
		args.add(limit);

		return db.rows(sql.toString(), args.toArray()).stream()
				.map(r -> new Match(r.uuid("user_id"), firstName(r.str("full_name")), r.dbl("rating"),
						r.dbl("meters")))
				.toList();
	}

	/** Metres from the worker (or zone centre) alias to the search point, in the engine's own form. */
	private static void distance(StringBuilder sql, List<Object> args, boolean postgis, String alias, double latitude,
			double longitude) {
		if (postgis) {
			sql.append("ST_Distance((ST_SetSRID(ST_MakePoint(").append(alias).append(".longitude, ").append(alias)
					.append(".latitude), 4326))::geography, ").append(SEARCH_POINT).append(")");
			args.add(longitude);
			args.add(latitude);
		} else {
			sql.append(String.format(HAVERSINE, alias));
			args.add(latitude);
			args.add(latitude);
			args.add(longitude);
		}
	}

	private static String firstName(String fullName) {
		if (fullName == null || fullName.isBlank()) {
			return "Helper";
		}
		return fullName.trim().split("\\s+")[0];
	}
}
