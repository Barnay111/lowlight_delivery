package kz.fangapp.backend.dto.catalog;

import java.math.BigDecimal;
import java.util.List;

/**
 * Everything the mobile apps show in their catalog, in one payload: home categories and every
 * venue with its menu. Image fields are paths served by this backend ("/catalog/logo_kfc.png").
 */
public record CatalogResponse(List<Category> categories, List<Venue> restaurants) {

    public record Category(String id, String nameKk, String nameRu, String nameEn, String imageUrl, String emoji) {}

    public record Venue(
        String id,           // stable app key, e.g. "rest_bk"
        String uuid,         // database id (orders, favorites on the server)
        String name,
        BigDecimal rating,
        int reviewsCount,
        Integer deliveryTimeMin,
        Integer deliveryTimeMax,
        String cuisineKk,
        String cuisineRu,
        String cuisineEn,
        String imageUrl,
        String bannerUrl,
        String address,
        String city,
        String phone,
        BigDecimal deliveryFee,
        BigDecimal freeDeliveryThreshold,
        boolean open,
        List<String> tags,
        List<Section> sections,
        List<MenuItem> menuItems,
        List<WorkingDay> workingHours, // empty when the venue has not entered its hours
        Loyalty loyalty                // null when the venue has no active bonus program
    ) {}

    /** The venue's own bonus program, for the "+5%" badge and the cart's "spend bonuses" limit. */
    public record Loyalty(BigDecimal accrualPercent, BigDecimal maxRedeemPercent, int inactivityExpiryDays) {}

    /** One row of working_hours: dayOfWeek 0=Sunday..6=Saturday, times "HH:mm" */
    public record WorkingDay(int dayOfWeek, String open, String close, boolean dayOff) {}

    /** The venue's own menu section ("Комбо", "Бургеры") */
    public record Section(String id, String nameKk, String nameRu, String nameEn) {}

    public record MenuItem(
        String id,
        String sectionId,
        String categoryKey,
        String nameKk,
        String nameRu,
        String nameEn,
        String descriptionKk,
        String descriptionRu,
        String descriptionEn,
        String imageUrl,
        BigDecimal price,
        BigDecimal originalPrice,
        BigDecimal rating,
        int reviewsCount,
        boolean popular,
        Integer preparationTime,
        String weight,
        boolean optionsEnabled
    ) {}
}
