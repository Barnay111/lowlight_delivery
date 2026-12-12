package kz.fangapp.backend.domain;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "orders")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Order {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(name = "cafe_id", nullable = false)
    private UUID cafeId;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "order_type", nullable = false)
    private String orderType;

    @Column(nullable = false)
    @Builder.Default
    private String status = "pending";

    @Column(name = "payment_method", nullable = false)
    private String paymentMethod;

    @Column(name = "payment_status", nullable = false)
    @Builder.Default
    private String paymentStatus = "pending";

    @Column(name = "payment_url")
    private String paymentUrl;

    @Column(name = "payment_provider")
    private String paymentProvider;

    @Column(name = "customer_name", nullable = false)
    private String customerName;

    @Column(name = "customer_phone", nullable = false)
    private String customerPhone;

    @Column(name = "delivery_address")
    private String deliveryAddress;

    private String notes;

    @Column(name = "items_total", nullable = false)
    private BigDecimal itemsTotal;

    @Column(name = "delivery_fee", nullable = false)
    @Builder.Default
    private BigDecimal deliveryFee = BigDecimal.ZERO;

    /** What the client pays: items + delivery + small-order fee − bonusSpent. */
    @Column(name = "total_amount", nullable = false)
    private BigDecimal totalAmount;

    /** Venue bonuses spent on this order. Funded by the venue: it is deducted from the venue's payout. */
    @Column(name = "bonus_spent", nullable = false)
    @Builder.Default
    private BigDecimal bonusSpent = BigDecimal.ZERO;

    /** Venue bonuses credited once the order is delivered. */
    @Column(name = "bonus_earned", nullable = false)
    @Builder.Default
    private BigDecimal bonusEarned = BigDecimal.ZERO;

    /** Accrual rate fixed at creation; null = the venue had no active program. */
    @Column(name = "bonus_accrual_percent")
    private BigDecimal bonusAccrualPercent;

    @Column(name = "iiko_order_id")
    private String iikoOrderId;

    @Column(name = "iiko_correlation_id")
    private String iikoCorrelationId;

    @Column(name = "iiko_status", nullable = false)
    @Builder.Default
    private String iikoStatus = "NONE";

    @Column(name = "iiko_error_message")
    private String iikoErrorMessage;

    /** Courier who took the order; null until someone accepts it. */
    @Column(name = "courier_id")
    private UUID courierId;

    @Column(name = "courier_assigned_at")
    private Instant courierAssignedAt;

    @Column(name = "picked_up_at")
    private Instant pickedUpAt;

    @Column(name = "delivered_at")
    private Instant deliveredAt;

    /** Platform commission kept from the delivery fee, fixed when the order is delivered. */
    @Column(name = "courier_commission")
    private BigDecimal courierCommission;

    @Column(name = "delivery_latitude")
    private BigDecimal deliveryLatitude;
    @Column(name = "delivery_longitude")
    private BigDecimal deliveryLongitude;
    @Column(name = "delivery_distance_km")
    private BigDecimal deliveryDistanceKm;

    /** Surcharge for a basket below the small-order threshold; part of totalAmount. */
    @Column(name = "small_order_fee", nullable = false)
    @Builder.Default
    private BigDecimal smallOrderFee = BigDecimal.ZERO;

    /** Demand multiplier applied when the order was priced (1 = normal). */
    @Column(name = "surge_multiplier", nullable = false)
    @Builder.Default
    private BigDecimal surgeMultiplier = BigDecimal.ONE;

    /** What the courier earns before the platform commission; independent of the client's basket discount. */
    @Column(name = "courier_fee")
    private BigDecimal courierFee;

    @OneToMany(mappedBy = "order", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    @Builder.Default
    private List<OrderItem> items = new ArrayList<>();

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

    public void addItem(OrderItem item) {
        items.add(item);
        item.setOrder(this);
    }
}
