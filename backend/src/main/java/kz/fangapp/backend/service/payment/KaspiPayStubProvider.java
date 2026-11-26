package kz.fangapp.backend.service.payment;

import java.util.UUID;
import kz.fangapp.backend.domain.Order;
import org.springframework.stereotype.Component;

/** Stub for Kaspi Pay's deep-link/SDK flow. Real integration would sign a request with
 * merchant credentials and return Kaspi's actual checkout deep link. */
@Component
public class KaspiPayStubProvider implements PaymentProvider {

    @Override
    public String providerName() {
        return "kaspi_pay";
    }

    @Override
    public PaymentInitResult initPayment(Order order) {
        String reference = UUID.randomUUID().toString();
        String url = "https://stub-payments.mazirapp.local/kaspi_pay/" + reference
            + "?orderId=" + order.getId() + "&amount=" + order.getTotalAmount();
        return new PaymentInitResult(url, reference);
    }
}
