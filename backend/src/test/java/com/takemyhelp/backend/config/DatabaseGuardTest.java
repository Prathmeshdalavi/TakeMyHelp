package com.takemyhelp.backend.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.sql.DriverManager;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;

class DatabaseGuardTest {

	private static MockEnvironment env(String profile, String... properties) {
		MockEnvironment env = new MockEnvironment();
		env.setActiveProfiles(profile);
		for (int i = 0; i < properties.length; i += 2) {
			env.setProperty(properties[i], properties[i + 1]);
		}
		return env;
	}

	@Test
	void theDatabaseIsReadFromAJdbcUrl() {
		assertThat(DatabaseGuard.databaseName("jdbc:postgresql://db:5432/takemyhelp")).isEqualTo("takemyhelp");
		assertThat(DatabaseGuard.databaseName("jdbc:postgresql:///helper_app?socketFactory=x/y")).isEqualTo("helper_app");
		assertThat(DatabaseGuard.databaseName("jdbc:postgresql:takemyhelp")).isEqualTo("takemyhelp");
		assertThat(DatabaseGuard.databaseName("jdbc:postgresql://db:5432")).isEmpty();
		assertThat(DatabaseGuard.databaseName("")).isEmpty();
	}

	@Test
	void productionUsesOnlyTheNamedDatabaseAndInitialisesOnlyWhenTold() {
		var prod = env("prod", "platform.db.name", "takemyhelp");
		assertThat(DatabaseGuard.refusal(prod, "takemyhelp", true, true)).isEmpty();
		assertThat(DatabaseGuard.refusal(prod, "postgres", true, false)).get().asString().contains("DB_NAME");
		assertThat(DatabaseGuard.refusal(prod, "takemyhelp", false, false)).get().asString()
				.contains("DB_ALLOW_INITIALIZE");
		var first = env("staging", "platform.db.name", "takemyhelp", "platform.db.allow-initialize", "true");
		assertThat(DatabaseGuard.refusal(first, "takemyhelp", false, false)).isEmpty();
		// Permission to initialise is not permission to use another database.
		assertThat(DatabaseGuard.refusal(first, "other", false, false)).isPresent();
	}

	@Test
	void aDeveloperIsStoppedOnlyWhenOldDataWouldBeLeftBehind() {
		var dev = env("dev");
		assertThat(DatabaseGuard.refusal(dev, "takemyhelp", false, true)).get().asString().contains("helper_app");
		assertThat(DatabaseGuard.refusal(dev, "takemyhelp", false, false)).isEmpty();
		assertThat(DatabaseGuard.refusal(dev, "takemyhelp", true, true)).isEmpty();
		assertThat(DatabaseGuard.refusal(dev, "helper_app", false, true)).isEmpty();
		assertThat(DatabaseGuard.refusal(env("dev", "platform.db.allow-initialize", "true"), "takemyhelp", false, true))
				.isEmpty();
		assertThat(DatabaseGuard.refusal(env("test"), "takemyhelp_test", false, true)).isEmpty();
	}

	/** Against the real test database, in a schema of its own that stands in for an empty database. */
	@Test
	void aRefusedDatabaseIsLeftUntouched() throws Exception {
		String url = System.getenv("TEST_DB_URL");
		String user = System.getenv("TEST_DB_USER");
		String password = System.getenv("TEST_DB_PASSWORD");
		String schema = "guard_empty";
		Flyway flyway = Flyway.configure().dataSource(url, user, password).schemas(schema).defaultSchema(schema)
				.locations("classpath:db/migration").load();
		try (var connection = DriverManager.getConnection(url, user, password);
				var statement = connection.createStatement()) {
			statement.execute("DROP SCHEMA IF EXISTS " + schema + " CASCADE");
			String database = connection.getCatalog();
			try {
				assertThatThrownBy(() -> DatabaseGuard.migrate(env("prod", "platform.db.name", database), flyway))
						.hasMessageContaining("Not touching the database");
				try (var found = statement.executeQuery(
						"SELECT count(*) FROM information_schema.tables WHERE table_schema = '" + schema + "'")) {
					found.next();
					assertThat(found.getInt(1)).isZero();
				}
				DatabaseGuard.migrate(env("prod", "platform.db.name", database, "platform.db.allow-initialize", "true"),
						flyway);
				// Once initialised, later starts need no permission.
				DatabaseGuard.migrate(env("prod", "platform.db.name", database), flyway);
				assertThat(flyway.info().applied()).isNotEmpty();
			} finally {
				statement.execute("DROP SCHEMA IF EXISTS " + schema + " CASCADE");
			}
		}
	}
}
