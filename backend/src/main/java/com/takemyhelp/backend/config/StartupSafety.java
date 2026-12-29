package com.takemyhelp.backend.config;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import org.springframework.beans.factory.config.BeanFactoryPostProcessor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;

/**
 * Refuses to start in an unsafe state, before any other bean is built. There is no default profile:
 * every run names one. The production rules (also used by staging) reject development secrets,
 * simulated providers and local-only conveniences, and report every problem at once.
 */
@Configuration
public class StartupSafety {

	/** Fragments of the secrets that ship in this repository, in examples and in CI. */
	private static final List<String> KNOWN_WEAK = List.of("dev-only", "test-only", "change_me", "change-me",
			"changeme", "hercare_dev", "takemyhelp_dev", "ci_password", "unused-trust");

	@Bean
	static BeanFactoryPostProcessor startupSafetyCheck(Environment env) {
		return factory -> {
			List<String> problems = problems(env);
			if (!problems.isEmpty()) {
				throw new IllegalStateException("Unsafe configuration, not starting: " + String.join("; ", problems));
			}
		};
	}

	/** Customers and experts sign in by phone, so a server needs a way to check or send their codes. */
	private static void signIn(Environment env, List<String> found) {
		boolean widget = !env.getProperty("msg91.auth-key", env.getProperty("MSG91_AUTH_KEY", "")).isBlank();
		boolean relay = "http".equals(env.getProperty("app.sms.provider", "none"))
				&& !env.getProperty("app.sms.http.url", "").isBlank();
		if (!widget && !relay) {
			found.add("nobody could sign in to the apps: set MSG91_AUTH_KEY, or SMS_PROVIDER=http with SMS_HTTP_URL");
		}
		// The Auth Key travels in this request.
		String verify = env.getProperty("msg91.verify-url", "https://");
		if (!verify.regionMatches(true, 0, "https://", 0, 8)) {
			found.add("msg91.verify-url must use https");
		}
	}

	/** The server key travels in this request, and so do the positions of the expert and the home. */
	private static void maps(Environment env, List<String> found) {
		if (!env.getProperty("google.routes-url", "https://").regionMatches(true, 0, "https://", 0, 8)) {
			found.add("google.routes-url must use https");
		}
	}

	static List<String> problems(Environment env) {
		boolean prod = env.acceptsProfiles(Profiles.of("prod", "staging"));
		boolean local = env.acceptsProfiles(Profiles.of("dev", "test"));
		List<String> found = new ArrayList<>();
		if (!prod && !local) {
			found.add("no profile chosen. Set SPRING_PROFILES_ACTIVE to dev (your own computer), staging or prod");
		}
		if (prod && local) {
			found.add("dev or test cannot be combined with prod or staging");
		}
		if (!prod) {
			return found;
		}
		database(env, found);
		secrets(env, found);
		signIn(env, found);
		maps(env, found);
		if ("log".equals(env.getProperty("app.sms.provider", "none"))) {
			found.add("app.sms.provider=log writes codes to the log");
		}
		if ("sandbox".equals(env.getProperty("platform.payments.provider", "none"))) {
			found.add("platform.payments.provider=sandbox is a simulation");
		}
		for (String name : List.of("push", "whatsapp", "calling", "payout")) {
			if ("local".equals(env.getProperty("providers." + name, "none"))) {
				found.add("providers." + name + "=local is a simulation");
			}
		}
		for (String flag : List.of("admin.phone-login", "admin.insecure-cookie", "springdoc.api-docs.enabled",
				"springdoc.swagger-ui.enabled")) {
			if (env.getProperty(flag, Boolean.class, false)) {
				found.add(flag + " must be false");
			}
		}
		if (env.getProperty("app.cors.allowed-origins", "").contains("*")) {
			found.add("app.cors.allowed-origins must list exact origins");
		}
		return found;
	}

	/** The database is named twice on purpose, so that one mistyped setting cannot move the application. */
	private static void database(Environment env, List<String> found) {
		String name = env.getProperty("platform.db.name", "");
		if (name.isBlank()) {
			found.add("DB_NAME must name the database the application is meant to use");
		} else if (!name.equals(DatabaseGuard.databaseName(env.getProperty("spring.datasource.url", "")))) {
			found.add("spring.datasource.url does not point at the database named by DB_NAME");
		}
	}

	/** Values are never put in a message: only the name of the setting is. */
	private static void secrets(Environment env, List<String> found) {
		Map<String, String> seen = new HashMap<>();
		List<String> required = new ArrayList<>(
				List.of("app.jwt.secret", "app.otp.pepper", "platform.data.encryption-key"));
		if (!"none".equals(env.getProperty("platform.payments.provider", "none"))) {
			required.add("platform.payments.webhook-secret");
		}
		for (String name : required) {
			String value = env.getProperty(name, "");
			if (value.getBytes(StandardCharsets.UTF_8).length < 32) {
				found.add(name + " must be at least 32 bytes");
			} else if (weak(value)) {
				found.add(name + " is a development or example value");
			}
			String other = seen.put(value, name);
			if (other != null && !value.isEmpty()) {
				found.add(name + " and " + other + " must be different");
			}
		}
		for (String name : List.of("spring.datasource.password", "admin.bootstrap.password",
				"platform.data.previous-keys")) {
			if (weak(env.getProperty(name, ""))) {
				found.add(name + " is a development or example value");
			}
		}
	}

	private static boolean weak(String value) {
		String lower = value.toLowerCase(Locale.ROOT);
		return KNOWN_WEAK.stream().anyMatch(lower::contains);
	}
}
