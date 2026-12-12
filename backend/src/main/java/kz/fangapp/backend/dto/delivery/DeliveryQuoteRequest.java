package kz.fangapp.backend.dto.delivery;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.PositiveOrZero;
import java.math.BigDecimal;

public record DeliveryQuoteRequest(
    @NotBlank String cafeId,
    @PositiveOrZero BigDecimal itemsTotal,
    Double latitude,
    Double longitude
) {}
