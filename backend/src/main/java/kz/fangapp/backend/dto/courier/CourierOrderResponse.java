package kz.fangapp.backend.dto.courier;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

/**
 * An order as the courier sees it: where to pick it up, where to take it, how much cash to
 * collect and what the courier earns. {@code payout} = deliveryFee − commission.
 */
public record CourierOrderResponse(
    String id,
    String status,
    Venue venue,
    String customerName,
    String customerPhone,
    String deliveryAddress,
    String notes,
    List<Item> items,
    BigDecimal totalAmount,
    String paymentMethod,
    /** What the courier must collect from the client: the total for cash orders, 0 when paid online. */
    BigDecimal cashToCollect,
    BigDecimal deliveryFee,
    BigDecimal commission,
    BigDecimal payout,
    Instant createdAt,
    Instant assignedAt,
    Instant pickedUpAt,
    Instant deliveredAt
) {
    public record Venue(String id, String name, String address, String phone, BigDecimal latitude, BigDecimal longitude) {}

    public record Item(String name, int quantity) {}
}
