package kz.fangapp.backend.dto.staff;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PositiveOrZero;
import java.math.BigDecimal;

public record MenuItemUpsertRequest(
    String categoryId,
    String nameKk,
    String nameRu,
    String nameEn,
    String descriptionKk,
    String descriptionRu,
    String descriptionEn,
    String imageUrl,
    String imageKey,
    @NotNull @PositiveOrZero BigDecimal price,
    BigDecimal originalPrice,
    Boolean available,
    Boolean popular,
    Boolean stopList
) {}
