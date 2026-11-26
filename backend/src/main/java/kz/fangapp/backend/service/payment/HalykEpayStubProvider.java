package kz.fangapp.backend.service.payment;

import java.util.UUID;
import kz.fangapp.backend.domain.Order;
import org.springframework.stereotype.Component;

/** Stub for Halyk Epay's hosted-checkout flow. Real integration would call Halyk's
 * init-payment API with merchant credentials and return their actual hosted page URL. */
@Component
public class HalykEpayStubProvider implements PaymentProvider {

    @Override
    public String providerName() {
        return "halyk_epay";
    }

    @Override
    public PaymentInitResult initPayment(Order order) {
        String reference = UUID.randomUUID().toString();
        String url = "https://stub-payments.mazirapp.local/halyk_epay/" + reference
            + "?orderId=" + order.getId() + "&amount=" + order.getTotalAmount();
        return new PaymentInitResult(url, reference);
    }
}
