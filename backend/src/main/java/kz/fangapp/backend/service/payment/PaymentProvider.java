package kz.fangapp.backend.service.payment;

import kz.fangapp.backend.domain.Order;

/**
 * Real Kaspi Pay / Halyk Epay integration needs merchant credentials this project
 * doesn't have (same situation as Freedom Pay in the original web app's audit) — these
 * implementations are deliberate stubs: they hand back a fake hosted-payment URL and
 * accept a webhook call to simulate the provider confirming payment. Swapping in a real
 * provider later means implementing this interface for real, nothing else changes —
 * OrderService/the webhook controller don't know or care which provider is behind it.
 */
public interface PaymentProvider {
    String providerName();

    PaymentInitResult initPayment(Order order);

    record PaymentInitResult(String paymentUrl, String providerReference) {}
}
