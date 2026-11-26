package kz.fangapp.backend.service.payment;

import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.exception.NotFoundException;
import org.springframework.stereotype.Service;

@Service
public class PaymentGatewayService {

    private final Map<String, PaymentProvider> providersByName;

    public PaymentGatewayService(List<PaymentProvider> providers) {
        this.providersByName = providers.stream().collect(Collectors.toMap(PaymentProvider::providerName, Function.identity()));
    }

    public boolean supports(String paymentMethod) {
        return providersByName.containsKey(paymentMethod);
    }

    public PaymentProvider.PaymentInitResult initPayment(String paymentMethod, Order order) {
        PaymentProvider provider = providersByName.get(paymentMethod);
        if (provider == null) {
            throw new NotFoundException("Unknown payment provider: " + paymentMethod);
        }
        return provider.initPayment(order);
    }
}
