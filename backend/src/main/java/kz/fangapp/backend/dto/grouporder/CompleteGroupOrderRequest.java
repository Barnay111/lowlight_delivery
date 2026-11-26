package kz.fangapp.backend.dto.grouporder;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record CompleteGroupOrderRequest(
    @NotBlank @Pattern(regexp = "delivery|pickup") String orderType,
    @NotBlank @Pattern(regexp = "cash|kaspi") String paymentMethod,
    @NotBlank String customerName,
    @NotBlank String customerPhone,
    String deliveryAddress,
    String notes
) {}
