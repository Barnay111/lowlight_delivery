package kz.fangapp.backend.dto.order;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

public record OrderResponse(
    String id,
    String cafeId,
    String orderType,
    String status,
    String paymentMethod,
    String paymentStatus,
    String paymentUrl,
    String customerName,
    String customerPhone,
    String deliveryAddress,
    String notes,
    BigDecimal itemsTotal,
    BigDecimal deliveryFee,
    BigDecimal totalAmount,
    List<OrderItemResponse> items,
    Instant createdAt
) {
    public record OrderItemResponse(
        String menuItemId,
        String name,
        BigDecimal price,
        int quantity
    ) {}
}
