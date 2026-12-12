package kz.fangapp.backend.dto.courier;

import java.math.BigDecimal;
import java.util.List;

/** Delivered orders in a period with totals: fees earned, commission kept, net payout. */
public record CourierEarningsResponse(
    String period,
    int deliveries,
    BigDecimal deliveryFees,
    BigDecimal commission,
    BigDecimal payout,
    List<CourierOrderResponse> orders
) {}
