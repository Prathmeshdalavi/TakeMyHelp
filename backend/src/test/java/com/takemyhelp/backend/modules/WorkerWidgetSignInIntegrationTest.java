package com.takemyhelp.backend.modules;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;

import org.junit.jupiter.api.Test;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import com.takemyhelp.backend.IntegrationTestSupport;
import com.takemyhelp.backend.common.exception.ApiException;
import com.takemyhelp.backend.common.exception.ErrorCode;
import com.takemyhelp.backend.modules.auth.service.Msg91TokenVerifier;

/** The expert app signing in with MSG91's widget. MSG91 itself is stood in for. */
class WorkerWidgetSignInIntegrationTest extends IntegrationTestSupport {

	@MockitoBean
	private Msg91TokenVerifier msg91;

	private static String body(String phone) {
		return "{\"phone\":\"" + phone + "\",\"accessToken\":\"widget-token\"}";
	}

	private int experts(String phone) {
		return jdbc.queryForObject("SELECT count(*) FROM experts e JOIN users u ON u.id = e.user_id "
				+ "WHERE u.phone_e164 = ?", Integer.class, "+91" + phone);
	}

	@Test
	void aConfirmedTokenSignsAnExpertInOnce() {
		String phone = randomPhone();
		Reply first = post("/auth/worker/verify-widget", null, body(phone)).ok();
		verify(msg91).confirm(phone, "widget-token");
		assertThat((Boolean) first.at("$.data.isNewUser")).isTrue();
		assertThat((String) first.at("$.data.accessToken")).isNotBlank();
		assertThat(experts(phone)).isEqualTo(1);

		Reply again = post("/auth/worker/verify-widget", null, body(phone)).ok();
		assertThat((Boolean) again.at("$.data.isNewUser")).isFalse();
		assertThat(experts(phone)).isEqualTo(1);
	}

	@Test
	void aRefusedTokenCreatesNothing() {
		String phone = randomPhone();
		doThrow(new ApiException(ErrorCode.OTP_INVALID, "no")).when(msg91).confirm(phone, "widget-token");
		post("/auth/worker/verify-widget", null, body(phone)).fails(400, "OTP_INVALID");
		assertThat(experts(phone)).isZero();
		assertThat(jdbc.queryForObject("SELECT count(*) FROM users WHERE phone_e164 = ?", Integer.class,
				"+91" + phone)).isZero();
	}
}
