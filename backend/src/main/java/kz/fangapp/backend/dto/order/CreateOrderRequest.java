package kz.fangapp.backend.dto.order;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Pattern;
import java.util.List;

public record CreateOrderRequest(
    @NotBlank String cafeId,
    @NotBlank @Pattern(regexp = "delivery|pickup") String orderType,
    @NotBlank @Pattern(regexp = "cash|kaspi|kaspi_pay|halyk_epay") String paymentMethod,
    @NotBlank String customerName,
    @NotBlank String customerPhone,
    String deliveryAddress,
    String notes,
    @NotEmpty @Valid List<OrderItemRequest> items
) {
    public record OrderItemRequest(
        @NotBlank String menuItemId,
        int quantity
    ) {}
}
