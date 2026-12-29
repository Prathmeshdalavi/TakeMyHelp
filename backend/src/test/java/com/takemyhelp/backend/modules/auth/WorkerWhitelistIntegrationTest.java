package com.takemyhelp.backend.modules.auth;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.test.context.TestPropertySource;

import com.takemyhelp.backend.IntegrationTestSupport;

/** With app.expert-whitelist.enforced=true, only numbers the office approved can sign up in the worker app. */
@TestPropertySource(properties = "app.expert-whitelist.enforced=true")
class WorkerWhitelistIntegrationTest extends IntegrationTestSupport {

	@Test
	void anUnlistedNumberIsRefusedAndNoAccountIsCreated() {
		String phone = randomPhone();
		String code = requestOtp(phone);

		post("/auth/worker/verify-otp", null, "{\"phone\":\"" + phone + "\",\"otp\":\"" + code + "\"}")
				.fails(403, "FORBIDDEN");

		assertThat(jdbc.queryForObject("select count(*) from users where phone_e164 = ?", Long.class, "+91" + phone))
				.isZero();
	}

	@Test
	void checkPhoneSaysWhetherTheNumberIsApproved() {
		String phone = randomPhone();
		assertThat((Boolean) post("/auth/worker/check-phone", null, "{\"phone\":\"" + phone + "\"}").ok()
				.at("$.data.allowed")).isFalse();

		jdbc.update("insert into expert_whitelist (phone_e164) values (?)", "+91" + phone);

		assertThat((Boolean) post("/auth/worker/check-phone", null, "{\"phone\":\"" + phone + "\"}").ok()
				.at("$.data.allowed")).isTrue();
	}

	@Test
	void aListedNumberSignsUpAndIsMarkedUsed() {
		Login worker = newExpert();

		assertThat(jdbc.queryForObject("select used_at is not null from expert_whitelist where phone_e164 = ?",
				Boolean.class, "+91" + worker.phone())).isTrue();
	}

	@Test
	void theOfficeAddsListsAndRemovesNumbers() {
		String phone = randomPhone();
		post("/admin/expert-whitelist", admin(), "{\"phone\":\"" + phone + "\",\"name\":\"Meena\"}").ok();
		post("/admin/expert-whitelist", admin(), "{\"phone\":\"" + phone + "\"}").fails(409, "CONFLICT");

		assertThat(get("/admin/expert-whitelist", admin()).ok().body()).contains(phone);

		call(HttpMethod.DELETE, "/admin/expert-whitelist/" + phone, admin(), null).ok();
		call(HttpMethod.DELETE, "/admin/expert-whitelist/" + phone, admin(), null).fails(404, "NOT_FOUND");
	}

	@Test
	void customersCannotUseTheOfficeList() {
		get("/admin/expert-whitelist", customer()).fails(403, "FORBIDDEN");
	}
}
