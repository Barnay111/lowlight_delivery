package kz.fangapp.backend.dto.payment;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

/** Body a real Kaspi Pay / Halyk Epay server-to-server callback would send — stood in
 * for manually here since there's no real gateway account to receive real callbacks from. */
public record PaymentWebhookRequest(
    @NotBlank String orderId,
    @NotBlank @Pattern(regexp = "paid|failed") String status
) {}
