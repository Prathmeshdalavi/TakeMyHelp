package com.takemyhelp.backend.modules.auth.dto;

public record SendOtpResponse(int resendAfterSeconds, int expiresInSeconds) {
}
