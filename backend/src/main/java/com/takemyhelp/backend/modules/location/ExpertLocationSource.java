package com.takemyhelp.backend.modules.location;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Where nearby-worker candidates come from. The business rules live in {@link NearbyExpertService}; this
 * seam only answers "which eligible workers are within this many metres of a point, closest first".
 *
 * <p>Today PostgreSQL/PostGIS answers it ({@link DatabaseExpertLocationSource}). Later a Redis-backed
 * implementation can supply the short-lived live positions (with a TTL) while PostGIS keeps the
 * persistent geography, and the service above does not change.
 */
public interface ExpertLocationSource {

	/** A worker found near the search point. Never carries coordinates. */
	record Match(UUID expertId, String firstName, Double rating, double distanceMeters) {
	}

	/**
	 * @param freshAfter workers whose last position is older than this are never returned
	 * @param customer   the person searching: they never see themselves or anyone blocked either way
	 */
	List<Match> within(double latitude, double longitude, double radiusMeters, Instant freshAfter, UUID customer,
			int limit);
}
