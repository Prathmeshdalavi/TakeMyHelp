-- Runs after every Flyway migrate. It creates the spatial indexes only when a database administrator
-- has installed PostGIS in this database; without it nothing happens and the application computes
-- coverage itself. Safe to repeat. The application never installs the extension. It also does nothing
-- when the extension's functions are not on this schema's search path, or when the migration stopped
-- before this schema had the zone outline column (V14), instead of failing.
DO $$
BEGIN
    IF to_regprocedure('st_makepoint(double precision, double precision)') IS NOT NULL
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = current_schema()
                   AND table_name = 'service_zones' AND column_name = 'boundary_geojson') THEN
        EXECUTE 'CREATE INDEX IF NOT EXISTS ix_zone_centre_spatial ON service_zones '
             || 'USING gist (((ST_SetSRID(ST_MakePoint(longitude, latitude), 4326))::geography))';
        EXECUTE 'CREATE INDEX IF NOT EXISTS ix_zone_boundary_spatial ON service_zones '
             || 'USING gist (((ST_SetSRID(ST_GeomFromGeoJSON(boundary_geojson), 4326))::geography)) '
             || 'WHERE boundary_geojson IS NOT NULL';
    END IF;
END $$;

-- Nearby-worker search (NearbyExpertService). The expression is exactly the one the query uses, and the
-- WHERE clause is implied by the query's own filters, so the planner can use the index. Only workers who
-- are online with a position are indexed, which keeps it small and cheap to update. Nothing is indexed on
-- addresses, bookings or location_history: no query there filters by distance, and location_history is
-- written on every position update. Skipped when PostGIS is absent. Safe to repeat.
DO $$
BEGIN
    IF to_regprocedure('st_makepoint(double precision, double precision)') IS NOT NULL
       AND EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = current_schema()
                   AND table_name = 'experts' AND column_name = 'location_at') THEN
        EXECUTE 'CREATE INDEX IF NOT EXISTS ix_experts_online_location_spatial ON experts '
             || 'USING gist (((ST_SetSRID(ST_MakePoint(longitude, latitude), 4326))::geography)) '
             || 'WHERE online AND latitude IS NOT NULL AND longitude IS NOT NULL';
    END IF;
END $$;
