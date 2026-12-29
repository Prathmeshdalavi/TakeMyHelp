package com.takemyhelp.backend.modules.auth.service;

/** Delivers an OTP to a phone. A real provider is not integrated yet. */
public interface SmsSender {

	void sendOtp(String phoneE164, String code);

	/** A plain transactional message (for example a referral invite). */
	default void sendMessage(String phoneE164, String text) {
		throw new com.takemyhelp.backend.common.exception.ApiException(
				com.takemyhelp.backend.common.exception.ErrorCode.SMS_UNAVAILABLE, "SMS delivery is not available right now");
	}
}
