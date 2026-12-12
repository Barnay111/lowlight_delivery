package kz.fangapp.backend.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import kz.fangapp.backend.domain.MenuItem;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.OrderItem;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.dto.order.CreateOrderRequest;
import kz.fangapp.backend.dto.order.OrderResponse;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.iiko.service.IikoOrderSyncService;
import kz.fangapp.backend.repository.ClientRepository;
import kz.fangapp.backend.repository.MenuItemRepository;
import kz.fangapp.backend.repository.OrderRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.service.payment.PaymentGatewayService;
import kz.fangapp.backend.service.payment.PaymentProvider;
import kz.fangapp.backend.ws.KitchenOrderBroadcastHandler;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Order creation deliberately never trusts client-submitted prices/totals — every
 * line item's price is re-read from the current menu_items row server-side, and
 * unavailable/stop-listed/cross-restaurant items are rejected outright. This is the
 * "introduce a real server-validated create path" approach the original plan called
 * for instead of porting the web app's race-condition-prone client-side writes.
 *
 * Payment gating: orders paid via an online provider (kaspi_pay/halyk_epay) are NOT
 * broadcast to the kitchen tablet until {@link #confirmPayment} reports success — cash
 * (and the static "kaspi" link, same as the original web app) skip this gate entirely
 * since there's no online payment step to wait for.
 */
@Service
public class OrderService {

    private static final Logger log = LoggerFactory.getLogger(OrderService.class);
    private static final Set<String> ONLINE_PAYMENT_METHODS = Set.of("kaspi_pay", "halyk_epay");

    private final OrderRepository orderRepository;
    private final RestaurantRepository restaurantRepository;
    private final MenuItemRepository menuItemRepository;
    private final PaymentGatewayService paymentGatewayService;
    private final KitchenOrderBroadcastHandler broadcastHandler;
    private final IikoOrderSyncService iikoOrderSyncService;
    private final LoyaltyService loyaltyService;
    private final ClientRepository clientRepository;
    private final DeliveryPricingService deliveryPricingService;
    // Not DI'd: this is purely an internal serialization detail for WS broadcast
    // payloads, not something that needs the app-wide Jackson configuration.
    private final ObjectMapper objectMapper = new ObjectMapper()
        .findAndRegisterModules()
        .disable(com.fasterxml.jackson.databind.SerializationFeature.WRITE_DATES_AS_TIMESTAMPS);

    public OrderService(
        OrderRepository orderRepository,
        RestaurantRepository restaurantRepository,
        MenuItemRepository menuItemRepository,
        PaymentGatewayService paymentGatewayService,
        KitchenOrderBroadcastHandler broadcastHandler,
        IikoOrderSyncService iikoOrderSyncService,
        LoyaltyService loyaltyService,
        ClientRepository clientRepository,
        DeliveryPricingService deliveryPricingService
    ) {
        this.deliveryPricingService = deliveryPricingService;
        this.clientRepository = clientRepository;
        this.orderRepository = orderRepository;
        this.restaurantRepository = restaurantRepository;
        this.menuItemRepository = menuItemRepository;
        this.paymentGatewayService = paymentGatewayService;
        this.broadcastHandler = broadcastHandler;
        this.iikoOrderSyncService = iikoOrderSyncService;
        this.loyaltyService = loyaltyService;
    }

    @Transactional
    public OrderResponse create(UUID userId, CreateOrderRequest request) {
        UUID cafeId = UUID.fromString(request.cafeId());
        Restaurant restaurant = restaurantRepository.findById(cafeId)
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + cafeId));

        if (!"open".equals(restaurant.getStatus())) {
            throw new ConflictException("Restaurant is currently closed");
        }
        if ("delivery".equals(request.orderType()) && !restaurant.isDeliveryEnabled()) {
            throw new ConflictException("Restaurant does not accept delivery orders");
        }
        if ("pickup".equals(request.orderType()) && !restaurant.isPickupEnabled()) {
            throw new ConflictException("Restaurant does not accept pickup orders");
        }

        List<UUID> menuItemIds = request.items().stream().map(i -> UUID.fromString(i.menuItemId())).toList();
        Map<UUID, MenuItem> menuItemsById = menuItemRepository.findAllById(menuItemIds).stream()
            .collect(Collectors.toMap(MenuItem::getId, mi -> mi));

        Order order = Order.builder()
            .cafeId(cafeId)
            .userId(userId)
            .orderType(request.orderType())
            .paymentMethod(request.paymentMethod())
            .customerName(request.customerName())
            .customerPhone(request.customerPhone())
            .deliveryAddress(request.deliveryAddress())
            .notes(request.notes())
            .itemsTotal(BigDecimal.ZERO)
            .totalAmount(BigDecimal.ZERO)
            .build();

        BigDecimal itemsTotal = BigDecimal.ZERO;
        for (CreateOrderRequest.OrderItemRequest itemRequest : request.items()) {
            UUID menuItemId = UUID.fromString(itemRequest.menuItemId());
            MenuItem menuItem = menuItemsById.get(menuItemId);
            if (menuItem == null) {
                throw new NotFoundException("Menu item not found: " + menuItemId);
            }
            if (!menuItem.getCafeId().equals(cafeId)) {
                throw new ConflictException("Menu item does not belong to this restaurant: " + menuItemId);
            }
            if (!menuItem.isOrderable()) {
                throw new ConflictException("Menu item is not available: " + menuItem.getNameRu());
            }
            if (itemRequest.quantity() <= 0) {
                throw new ConflictException("Quantity must be positive for item: " + menuItemId);
            }

            BigDecimal lineTotal = menuItem.getPrice().multiply(BigDecimal.valueOf(itemRequest.quantity()));
            itemsTotal = itemsTotal.add(lineTotal);

            order.addItem(OrderItem.builder()
                .menuItemId(menuItem.getId())
                .nameSnapshot(menuItem.getNameRu() != null ? menuItem.getNameRu() : menuItem.getNameKk())
                .priceSnapshot(menuItem.getPrice())
                .quantity(itemRequest.quantity())
                .build());
        }

        BigDecimal deliveryFee = BigDecimal.ZERO;
        BigDecimal smallOrderFee = BigDecimal.ZERO;
        if ("delivery".equals(request.orderType())) {
            var price = deliveryPricingService.price(restaurant, itemsTotal, request.deliveryLatitude(), request.deliveryLongitude());
            if (price.outOfZone()) {
                throw new ConflictException("Адрес вне зоны доставки (" + price.distanceKm() + " км)");
            }
            deliveryFee = price.fee();
            smallOrderFee = price.smallOrderFee();
            order.setCourierFee(price.courierFee());
            order.setSurgeMultiplier(price.surgeMultiplier());
            order.setDeliveryDistanceKm(price.distanceKm());
            if (request.deliveryLatitude() != null && request.deliveryLongitude() != null) {
                order.setDeliveryLatitude(BigDecimal.valueOf(request.deliveryLatitude()));
                order.setDeliveryLongitude(BigDecimal.valueOf(request.deliveryLongitude()));
            }
        }

        order.setItemsTotal(itemsTotal);
        order.setDeliveryFee(deliveryFee);
        order.setSmallOrderFee(smallOrderFee);
        order.setTotalAmount(itemsTotal.add(deliveryFee).add(smallOrderFee));
        order.setBonusAccrualPercent(loyaltyService.snapshotAccrualPercent(cafeId));

        orderRepository.save(order); // assigns order.id, needed below for the stub payment URL

        // Must run before payment init: spending bonuses lowers the amount to charge.
        if (loyaltyService.redeem(order, restaurant, request.bonusToSpend()).signum() > 0) {
            orderRepository.save(order);
        }

        if (requiresOnlinePayment(order.getPaymentMethod())) {
            PaymentProvider.PaymentInitResult init = paymentGatewayService.initPayment(order.getPaymentMethod(), order);
            order.setPaymentUrl(init.paymentUrl());
            order.setPaymentProvider(order.getPaymentMethod());
            orderRepository.save(order);
        }

        if (isVisibleToKitchen(order)) {
            broadcast(cafeId, "new_order", order);
            iikoOrderSyncService.dispatchOrderAsync(order.getId());
        }

        return toResponse(order);
    }

    /**
     * The stub payment webhook lands here (see PaymentWebhookController). Only once
     * this fires with status=paid does the order become visible to the kitchen —
     * mirrors what a real Kaspi/Halyk server-to-server callback would do.
     */
    @Transactional
    public OrderResponse confirmPayment(UUID orderId, String paymentStatus) {
        Order order = orderRepository.findByIdFetchingItems(orderId)
            .orElseThrow(() -> new NotFoundException("Order not found: " + orderId));
        boolean wasVisible = isVisibleToKitchen(order);
        order.setPaymentStatus(paymentStatus);
        if ("failed".equals(paymentStatus)) {
            loyaltyService.onPaymentFailed(order);
        }
        orderRepository.save(order);

        if (!wasVisible && isVisibleToKitchen(order)) {
            broadcast(order.getCafeId(), "new_order", order);
            iikoOrderSyncService.dispatchOrderAsync(order.getId());
        }
        return toResponse(order);
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> listForUser(UUID userId) {
        return orderRepository.findByUserIdOrderByCreatedAtDesc(userId).stream().map(this::toResponse).toList();
    }

    /**
     * Called by {@link StaffOrderService} only, after it has already verified the
     * caller owns {@code cafeId} — customers can never change their own order's status
     * (that used to be a temporary QA hook before the restaurant-side dashboard existed).
     */
    @Transactional
    public OrderResponse updateStatusForRestaurant(UUID cafeId, UUID orderId, String status) {
        Order order = orderRepository.findByIdFetchingItems(orderId)
            .orElseThrow(() -> new NotFoundException("Order not found: " + orderId));
        if (!order.getCafeId().equals(cafeId)) {
            throw new ForbiddenException("This order does not belong to your restaurant");
        }
        order.setStatus(status);
        if ("delivering".equals(status) && order.getPickedUpAt() == null) {
            order.setPickedUpAt(java.time.Instant.now());
        }
        if ("delivered".equals(status)) {
            markDelivered(order);
        } else if ("cancelled".equals(status)) {
            loyaltyService.onOrderCancelled(order);
        }
        orderRepository.save(order);
        broadcast(cafeId, "order_updated", order);
        return toResponse(order);
    }

    @Transactional(readOnly = true)
    public OrderResponse getForUser(UUID userId, UUID orderId) {
        Order order = orderRepository.findByIdFetchingItems(orderId)
            .orElseThrow(() -> new NotFoundException("Order not found: " + orderId));
        if (!order.getUserId().equals(userId)) {
            throw new ForbiddenException("This order does not belong to you");
        }
        return toResponse(order);
    }

    public static boolean requiresOnlinePayment(String paymentMethod) {
        return ONLINE_PAYMENT_METHODS.contains(paymentMethod);
    }

    public static boolean isVisibleToKitchen(Order order) {
        return !requiresOnlinePayment(order.getPaymentMethod()) || "paid".equals(order.getPaymentStatus());
    }

    /**
     * Final step of any order: credits bonuses, stamps the time and, for a courier delivery,
     * fixes the platform commission kept from the delivery fee (floor, whole tenge).
     */
    void markDelivered(Order order) {
        order.setStatus("delivered");
        if (order.getDeliveredAt() == null) order.setDeliveredAt(java.time.Instant.now());
        if (order.getCourierId() != null && order.getCourierCommission() == null) {
            order.setCourierCommission(courierCommission(courierFee(order)));
        }
        loyaltyService.onOrderDelivered(order);
    }

    private int commissionPercent = 10;

    @org.springframework.beans.factory.annotation.Value("${lowlight.courier.commission-percent:10}")
    void setCommissionPercent(int percent) {
        this.commissionPercent = percent;
    }

    public int getCommissionPercent() {
        return commissionPercent;
    }

    /** What the courier earns before commission; older orders (before V45) paid from the delivery fee. */
    public static BigDecimal courierFee(Order order) {
        if (order.getCourierFee() != null) return order.getCourierFee();
        return order.getDeliveryFee() == null ? BigDecimal.ZERO : order.getDeliveryFee();
    }

    public BigDecimal courierCommission(BigDecimal deliveryFee) {
        if (deliveryFee == null) return BigDecimal.ZERO;
        return deliveryFee.multiply(BigDecimal.valueOf(commissionPercent))
            .divide(BigDecimal.valueOf(100), 0, java.math.RoundingMode.FLOOR);
    }

    /** Tells the venue's tablets that an order changed (used by the courier flow too). */
    public void broadcastUpdate(Order order) {
        broadcast(order.getCafeId(), "order_updated", order);
    }

    private void broadcast(UUID cafeId, String type, Order order) {
        try {
            String payload = objectMapper.writeValueAsString(Map.of("type", type, "order", toResponse(order)));
            broadcastHandler.broadcast(cafeId, payload);
        } catch (Exception e) {
            log.warn("Failed to broadcast {} for order {}", type, order.getId(), e);
        }
    }

    /** Package-visible so StaffOrderService (same package) can reuse the exact same response shape. */
    OrderResponse toResponse(Order order) {
        List<OrderResponse.OrderItemResponse> items = order.getItems().stream()
            .map(item -> new OrderResponse.OrderItemResponse(
                item.getMenuItemId() == null ? null : item.getMenuItemId().toString(),
                item.getNameSnapshot(),
                item.getPriceSnapshot(),
                item.getQuantity()
            ))
            .toList();

        var courier = order.getCourierId() == null ? null : clientRepository.findById(order.getCourierId()).orElse(null);
        return new OrderResponse(
            order.getId().toString(),
            order.getCafeId().toString(),
            order.getOrderType(),
            order.getStatus(),
            order.getPaymentMethod(),
            order.getPaymentStatus(),
            order.getPaymentUrl(),
            order.getCustomerName(),
            order.getCustomerPhone(),
            order.getDeliveryAddress(),
            order.getNotes(),
            order.getItemsTotal(),
            order.getDeliveryFee(),
            order.getSmallOrderFee(),
            order.getSurgeMultiplier(),
            order.getDeliveryDistanceKm(),
            order.getTotalAmount(),
            items,
            order.getCreatedAt(),
            order.getBonusSpent(),
            order.getBonusEarned(),
            courier == null ? null : courier.getFullName(),
            courier == null ? null : courier.getPhone()
        );
    }
}
