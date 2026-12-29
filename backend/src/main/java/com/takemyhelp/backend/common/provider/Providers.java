package com.takemyhelp.backend.common.provider;

import java.time.Duration;
import java.util.Map;
import java.util.UUID;

/**
 * Seams for services that are not bought yet. SMS ({@code SmsSender}), payments
 * ({@code PaymentGateway}) and file storage ({@code FileStore}) already live in their own modules.
 * Every result says whether it was simulated, so nothing simulated can pass for real.
 */
public final class Providers {

	private Providers() {
	}

	public record Delivery(boolean accepted, boolean simulated, String reference) {
	}

	public record Route(double distanceKm, int etaMinutes, boolean simulated) {
	}

	/**
	 * To every device the user has registered. {@code data} is read by the app; {@code ttl} is how long the
	 * message is worth delivering, or null for the provider's own limit.
	 */
	public interface Push {
		Delivery send(UUID userId, String title, String body, Map<String, String> data, Duration ttl);
	}

	/** Future: MSG91 WhatsApp Business API. */
	public interface WhatsApp {
		Delivery send(UUID userId, String template, String body);
	}

	/** Future: Google Maps Platform. */
	public interface Maps {
		Route route(double fromLat, double fromLng, double toLat, double toLng);
	}

	/** Future: Exotel number masking. */
	public interface MaskedCalling {
		Delivery connect(UUID bookingId, UUID callerId, UUID calleeId);
	}

	/** Future: Razorpay or Cashfree. A local adapter must never answer VERIFIED. */
	public interface BankVerification {
		Verification verify(UUID expertId);
	}

	/** Future: IDfy. Today an administrator reviews the documents by hand. */
	public interface Kyc {
		Verification submit(UUID expertId, String documentType);
	}

	/** Future: Razorpay payouts. Today finance transfers by hand and records the result. */
	public interface Payout {
		Delivery transfer(UUID payoutId, long amountPaise);
	}

	public enum Verification {
		PENDING, VERIFIED, REJECTED
	}
}
