package kz.fangapp.backend.domain;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

@Entity
@Table(name = "restaurants")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Restaurant {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(name = "owner_id")
    private UUID ownerId;

    @Column(name = "name_kk")
    private String nameKk;
    @Column(name = "name_ru")
    private String nameRu;
    @Column(name = "name_en")
    private String nameEn;

    @Column(name = "description_kk")
    private String descriptionKk;
    @Column(name = "description_ru")
    private String descriptionRu;
    @Column(name = "description_en")
    private String descriptionEn;

    @Column(name = "image_url")
    private String imageUrl;

    /** R2 object key without variant suffix (see ImageUrlResolver). */
    @Column(name = "image_key")
    private String imageKey;
    @Column(name = "banner_url")
    private String bannerUrl;

    private String address;
    private String phone;
    private String city;
    private BigDecimal rating;

    /** Restaurant-list filter chips (Бургеры/Пицца/Суши/...) — tags the restaurant
     * itself, unlike {@link Category} which tags menu items within one cafe. */
    @JdbcTypeCode(SqlTypes.ARRAY)
    @Column(name = "cuisine_tags", columnDefinition = "text[]")
    @Builder.Default
    private List<String> cuisineTags = List.of();
    private BigDecimal latitude;
    private BigDecimal longitude;

    @Column(name = "delivery_time_min")
    private Integer deliveryTimeMin;
    @Column(name = "delivery_time_max")
    private Integer deliveryTimeMax;
    @Column(name = "delivery_fee")
    private BigDecimal deliveryFee;
    @Column(name = "minimum_order")
    private BigDecimal minimumOrder;
    /** Basket from which delivery is free (null = the platform default). */
    @Column(name = "free_delivery_threshold")
    private BigDecimal freeDeliveryThreshold;

    @Column(name = "is_open", nullable = false)
    @Builder.Default
    private boolean open = true;

    @Column(nullable = false)
    @Builder.Default
    private String status = "open";

    private String slug;

    /** Stable venue id used by the mobile apps ("rest_bk"); managed by catalog migrations (V35+). */
    @Column(name = "app_key", insertable = false, updatable = false)
    private String appKey;

    @Column(name = "kaspi_link")
    private String kaspiLink;

    /** pending_approval | approved | rejected — separate from `status` (open/closed/paused),
     * which only makes sense once a restaurant has cleared moderation. */
    @Column(name = "moderation_status", nullable = false)
    @Builder.Default
    private String moderationStatus = "approved";

    @Column(name = "requisites_url")
    private String requisitesUrl;

    @Column(name = "is_delivery_enabled", nullable = false)
    @Builder.Default
    private boolean deliveryEnabled = true;
    @Column(name = "is_pickup_enabled", nullable = false)
    @Builder.Default
    private boolean pickupEnabled = true;
    @Column(name = "is_booking_enabled", nullable = false)
    @Builder.Default
    private boolean bookingEnabled = false;
    @Column(name = "is_certificates_enabled", nullable = false)
    @Builder.Default
    private boolean certificatesEnabled = false;

    @Column(name = "iiko_enabled", nullable = false)
    @Builder.Default
    private boolean iikoEnabled = false;

    @Column(name = "iiko_api_login")
    private String iikoApiLogin;

    @Column(name = "iiko_organization_id")
    private String iikoOrganizationId;

    @Column(name = "iiko_terminal_group_id")
    private String iikoTerminalGroupId;

    @Column(name = "iiko_delivery_order_type_id")
    private String iikoDeliveryOrderTypeId;

    @Column(name = "iiko_pickup_order_type_id")
    private String iikoPickupOrderTypeId;

    @Column(name = "iiko_cash_payment_type_id")
    private String iikoCashPaymentTypeId;

    @Column(name = "iiko_card_payment_type_id")
    private String iikoCardPaymentTypeId;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        createdAt = now;
        updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = Instant.now();
    }
}
