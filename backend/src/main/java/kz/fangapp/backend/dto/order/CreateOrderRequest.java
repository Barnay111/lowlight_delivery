package kz.fangapp.backend.dto.order;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.PositiveOrZero;
import java.math.BigDecimal;
import java.util.List;

public record CreateOrderRequest(
    @NotBlank String cafeId,
    @NotBlank @Pattern(regexp = "delivery|pickup") String orderType,
    @NotBlank @Pattern(regexp = "cash|kaspi|kaspi_pay|halyk_epay") String paymentMethod,
    @NotBlank String customerName,
    @NotBlank String customerPhone,
    String deliveryAddress,
    String notes,
    @NotEmpty @Valid List<OrderItemRequest> items,
    /** Venue bonuses to spend on this order; null or 0 = none. Checked against balance and the venue's limit. */
    @PositiveOrZero BigDecimal bonusToSpend,
    /** Point picked on the map / geocoded address; prices delivery by distance. Optional. */
    Double deliveryLatitude,
    Double deliveryLongitude
) {
    public record OrderItemRequest(
        @NotBlank String menuItemId,
        int quantity
    ) {}
}
