package com.takemyhelp.backend.config;

import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Optional;

import org.flywaydb.core.Flyway;
import org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;

/**
 * Looks at the database before Flyway touches it. A wrong DB_URL must not quietly become a second, empty
 * installation: production and staging only build a schema when told to, and a developer's computer is
 * stopped when the data is evidently still under the old default name.
 */
@Configuration
public class DatabaseGuard {

	/** The default database name before the product was renamed. */
	static final String LEGACY_NAME = "helper_app";

	@Bean
	FlywayMigrationStrategy guardedMigration(Environment env) {
		return flyway -> migrate(env, flyway);
	}

	static void migrate(Environment env, Flyway flyway) {
		String database;
		boolean legacy;
		try (Connection connection = flyway.getConfiguration().getDataSource().getConnection();
				var statement = connection.createStatement()) {
			try (ResultSet row = statement.executeQuery("SELECT current_database(), "
					+ "EXISTS (SELECT 1 FROM pg_database WHERE datname = '" + LEGACY_NAME + "')")) {
				row.next();
				database = row.getString(1);
				legacy = row.getBoolean(2);
			}
		} catch (SQLException e) {
			throw new IllegalStateException("Cannot check the database before migrating it", e);
		}
		refusal(env, database, flyway.info().applied().length > 0, legacy).ifPresent(reason -> {
			throw new IllegalStateException("Not touching the database: " + reason);
		});
		flyway.migrate();
	}

	static Optional<String> refusal(Environment env, String database, boolean initialised, boolean legacyExists) {
		boolean prod = env.acceptsProfiles(Profiles.of("prod", "staging"));
		if (prod && !database.equals(env.getProperty("platform.db.name", ""))) {
			return Optional.of("connected to \"" + database + "\", which is not the database named by DB_NAME");
		}
		if (initialised || env.getProperty("platform.db.allow-initialize", Boolean.class, false)) {
			return Optional.empty();
		}
		if (prod) {
			return Optional.of("\"" + database + "\" holds no TakeMyHelp schema. Check DB_URL; for a first "
					+ "installation set DB_ALLOW_INITIALIZE=true for that one start");
		}
		if (env.acceptsProfiles(Profiles.of("dev")) && legacyExists && !database.equals(LEGACY_NAME)) {
			return Optional.of("\"" + database + "\" is empty but \"" + LEGACY_NAME + "\" exists on this server. "
					+ "To keep that data point DB_URL (and DB_NAME for compose) at " + LEGACY_NAME
					+ "; to start afresh set DB_ALLOW_INITIALIZE=true");
		}
		return Optional.empty();
	}

	/** The database a PostgreSQL JDBC URL names, or an empty string. */
	static String databaseName(String url) {
		if (!url.startsWith("jdbc:postgresql:")) {
			return "";
		}
		String rest = url.substring("jdbc:postgresql:".length()).split("\\?", 2)[0];
		if (!rest.startsWith("//")) {
			return rest;
		}
		int slash = rest.indexOf('/', 2);
		return slash < 0 ? "" : rest.substring(slash + 1);
	}
}
