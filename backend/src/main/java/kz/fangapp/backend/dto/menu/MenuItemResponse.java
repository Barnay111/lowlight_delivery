package kz.fangapp.backend.dto.menu;

import java.math.BigDecimal;
import kz.fangapp.backend.dto.media.ImageVariants;

public record MenuItemResponse(
    String id,
    String cafeId,
    String categoryId,
    String nameKk,
    String nameRu,
    String nameEn,
    String descriptionKk,
    String descriptionRu,
    String descriptionEn,
    String imageUrl,
    String imageKey,
    /** Three R2 renditions; null for items with no uploaded photo. Prefer this over imageUrl. */
    ImageVariants image,
    BigDecimal price,
    BigDecimal originalPrice,
    boolean available,
    boolean popular,
    boolean stopList,
    Integer preparationTime,
    Integer ratingPercentage,
    Integer reviewsCount,
    String tagBadge
) {
    /** Mirrors MenuItem.isOrderable() — always check both flags, never just one. */
    public boolean isOrderable() {
        return available && !stopList;
    }
}
