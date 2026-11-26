package kz.fangapp.backend.domain;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "menu_items")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MenuItem {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(name = "cafe_id", nullable = false)
    private UUID cafeId;

    @Column(name = "category_id")
    private UUID categoryId;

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

    /** R2 object key without variant suffix, e.g. "dishes/<uuid>" (see ImageUrlResolver). */
    @Column(name = "image_key")
    private String imageKey;

    @Column(nullable = false)
    private BigDecimal price;

    @Column(name = "original_price")
    private BigDecimal originalPrice;

    @Column(name = "is_available", nullable = false)
    @Builder.Default
    private boolean available = true;

    @Column(name = "is_popular", nullable = false)
    @Builder.Default
    private boolean popular = false;

    @Column(name = "is_stop_list", nullable = false)
    @Builder.Default
    private boolean stopList = false;

    @Column(name = "preparation_time")
    @Builder.Default
    private Integer preparationTime = 15;

    @Column(name = "rating_percentage")
    private Integer ratingPercentage;

    @Column(name = "reviews_count")
    private Integer reviewsCount;

    @Column(name = "tag_badge")
    private String tagBadge;

    @Column(name = "sort_order")
    @Builder.Default
    private Integer sortOrder = 0;

    /** External item / product UUID in iikoCloud */
    @Column(name = "iiko_item_id")
    private String iikoItemId;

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

    /** Always check both flags together — a lesson learned from the web app's iOS-audit-discovered bug. */
    @Transient
    public boolean isOrderable() {
        return available && !stopList;
    }
}
