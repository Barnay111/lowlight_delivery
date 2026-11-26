package kz.fangapp.backend.dto.restaurant;

import java.math.BigDecimal;
import java.util.List;
import kz.fangapp.backend.dto.menu.WorkingHoursResponse;

public record RestaurantResponse(
    String id,
    String ownerId,
    String nameKk,
    String nameRu,
    String nameEn,
    String descriptionKk,
    String descriptionRu,
    String descriptionEn,
    String imageUrl,
    String bannerUrl,
    String address,
    String phone,
    String city,
    BigDecimal rating,
    BigDecimal latitude,
    BigDecimal longitude,
    Integer deliveryTimeMin,
    Integer deliveryTimeMax,
    BigDecimal deliveryFee,
    BigDecimal minimumOrder,
    boolean open,
    String status,
    String slug,
    String kaspiLink,
    boolean deliveryEnabled,
    boolean pickupEnabled,
    boolean bookingEnabled,
    boolean certificatesEnabled,
    String moderationStatus,
    /** Restaurant-list filter chips (Бургеры/Пицца/Суши/...). */
    List<String> cuisineTags,
    /** Populated on list endpoints so the card can compute "open now / opens at HH:mm"
     * without a second round-trip; the detail endpoint carries its own top-level copy
     * (see RestaurantDetailResponse) so this is empty there. */
    List<WorkingHoursResponse> workingHours
) {}
