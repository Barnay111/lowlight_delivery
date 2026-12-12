package kz.fangapp.backend.service;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import kz.fangapp.backend.domain.Client;
import kz.fangapp.backend.domain.CourierProfile;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.dto.courier.CourierEarningsResponse;
import kz.fangapp.backend.dto.courier.CourierMeResponse;
import kz.fangapp.backend.dto.courier.CourierOrderResponse;
import kz.fangapp.backend.exception.BadRequestException;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.repository.ClientRepository;
import kz.fangapp.backend.repository.CourierProfileRepository;
import kz.fangapp.backend.repository.OrderRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The courier side of an order. Flow: a venue accepts a delivery order → it shows up in
 * {@link #available} for couriers on shift → one courier takes it ({@link #accept}, atomic) →
 * picks it up at the venue ({@link #pickUp}, status delivering) → hands it over
 * ({@link #deliver}, status delivered). The courier earns the delivery fee minus the
 * platform commission (10% by default).
 */
@Service
public class CourierService {

    private static final ZoneId ALMATY = ZoneId.of("Asia/Almaty");
    /** A courier may carry this many orders at once. */
    private static final int MAX_ACTIVE_ORDERS = 3;
    private static final Set<String> FINISHED = Set.of("delivered", "cancelled");

    private final OrderRepository orderRepository;
    private final RestaurantRepository restaurantRepository;
    private final ClientRepository clientRepository;
    private final CourierProfileRepository profileRepository;
    private final OrderService orderService;

    public CourierService(
        OrderRepository orderRepository,
        RestaurantRepository restaurantRepository,
        ClientRepository clientRepository,
        CourierProfileRepository profileRepository,
        OrderService orderService
    ) {
        this.orderRepository = orderRepository;
        this.restaurantRepository = restaurantRepository;
        this.clientRepository = clientRepository;
        this.profileRepository = profileRepository;
        this.orderService = orderService;
    }

    // --- Profile & shift -----------------------------------------------------------

    @Transactional
    public CourierMeResponse me(UUID courierId) {
        Client client = clientRepository.findById(courierId)
            .orElseThrow(() -> new NotFoundException("Courier not found"));
        CourierProfile profile = profile(courierId);
        List<Order> today = deliveredBetween(courierId, startOf(LocalDate.now(ALMATY)), Instant.now());
        return new CourierMeResponse(
            client.getId().toString(),
            client.getFullName(),
            client.getPhone(),
            client.getEmail(),
            profile.isOnShift(),
            orderService.getCommissionPercent(),
            today.size(),
            today.stream().map(this::payout).reduce(BigDecimal.ZERO, BigDecimal::add)
        );
    }

    @Transactional
    public CourierMeResponse setShift(UUID courierId, boolean onShift) {
        CourierProfile profile = profile(courierId);
        profile.setOnShift(onShift);
        profileRepository.save(profile);
        return me(courierId);
    }

    @Transactional
    public void updateLocation(UUID courierId, BigDecimal latitude, BigDecimal longitude) {
        CourierProfile profile = profile(courierId);
        profile.setLatitude(latitude);
        profile.setLongitude(longitude);
        profile.setLocationUpdatedAt(Instant.now());
        profileRepository.save(profile);
    }

    // --- Orders ----------------------------------------------------------------------

    /** Open delivery orders from the last 6 hours; empty while the courier is off shift. */
    @Transactional(readOnly = true)
    public List<CourierOrderResponse> available(UUID courierId) {
        if (!profile(courierId).isOnShift()) return List.of();
        List<Order> orders = orderRepository.findUnassignedDeliveries(Instant.now().minus(Duration.ofHours(6))).stream()
            .filter(OrderService::isVisibleToKitchen)
            .toList();
        return toResponses(orders);
    }

    /** Orders the courier has taken and not finished yet. */
    @Transactional(readOnly = true)
    public List<CourierOrderResponse> active(UUID courierId) {
        return toResponses(activeOrders(courierId));
    }

    @Transactional
    public CourierOrderResponse accept(UUID courierId, UUID orderId) {
        if (!profile(courierId).isOnShift()) {
            throw new BadRequestException("Начните смену, чтобы брать заказы");
        }
        Order existing = load(orderId);
        if (courierId.equals(existing.getCourierId())) {
            return toResponse(existing); // a repeated tap on "accept" is not an error
        }
        if (activeOrders(courierId).size() >= MAX_ACTIVE_ORDERS) {
            throw new ConflictException("Можно везти не больше " + MAX_ACTIVE_ORDERS + " заказов одновременно");
        }
        if (orderRepository.assignCourier(orderId, courierId, Instant.now()) == 0) {
            throw new ConflictException("Заказ уже взял другой курьер");
        }
        Order order = load(orderId);
        orderService.broadcastUpdate(order);
        return toResponse(order);
    }

    @Transactional
    public CourierOrderResponse pickUp(UUID courierId, UUID orderId) {
        Order order = mine(courierId, orderId);
        switch (order.getStatus()) {
            case "ready", "delivering" -> { }
            case "cancelled" -> throw new ConflictException("Заведение отменило заказ");
            default -> throw new ConflictException("Заказ ещё готовится — дождитесь, пока заведение отметит его готовым");
        }
        order.setStatus("delivering");
        if (order.getPickedUpAt() == null) order.setPickedUpAt(Instant.now());
        orderRepository.save(order);
        orderService.broadcastUpdate(order);
        return toResponse(order);
    }

    @Transactional
    public CourierOrderResponse deliver(UUID courierId, UUID orderId) {
        Order order = mine(courierId, orderId);
        if (!"delivering".equals(order.getStatus())) {
            throw new ConflictException("Сначала заберите заказ в заведении");
        }
        orderService.markDelivered(order);
        orderRepository.save(order);
        orderService.broadcastUpdate(order);
        return toResponse(order);
    }

    /** Lets a courier give an order back before picking it up (e.g. a flat tyre). */
    @Transactional
    public void release(UUID courierId, UUID orderId) {
        Order order = mine(courierId, orderId);
        if (order.getPickedUpAt() != null || FINISHED.contains(order.getStatus())) {
            throw new ConflictException("Заказ уже забран — отказаться нельзя");
        }
        order.setCourierId(null);
        order.setCourierAssignedAt(null);
        orderRepository.save(order);
        orderService.broadcastUpdate(order);
    }

    // --- Earnings --------------------------------------------------------------------

    @Transactional(readOnly = true)
    public CourierEarningsResponse earnings(UUID courierId, String period) {
        LocalDate today = LocalDate.now(ALMATY);
        LocalDate from = switch (period == null ? "today" : period) {
            case "week" -> today.minusDays(6);
            case "month" -> today.minusDays(29);
            case "today" -> today;
            default -> throw new BadRequestException("period must be today, week or month");
        };
        List<Order> orders = deliveredBetween(courierId, startOf(from), Instant.now());
        BigDecimal fees = orders.stream().map(this::fee).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal commission = orders.stream().map(this::commission).reduce(BigDecimal.ZERO, BigDecimal::add);
        return new CourierEarningsResponse(
            period == null ? "today" : period, orders.size(), fees, commission, fees.subtract(commission), toResponses(orders));
    }

    // --- Helpers ---------------------------------------------------------------------

    private CourierProfile profile(UUID courierId) {
        return profileRepository.findById(courierId)
            .orElseGet(() -> profileRepository.save(CourierProfile.builder().clientId(courierId).build()));
    }

    private List<Order> activeOrders(UUID courierId) {
        return orderRepository.findByCourierId(courierId).stream()
            .filter(o -> !FINISHED.contains(o.getStatus()))
            .toList();
    }

    private List<Order> deliveredBetween(UUID courierId, Instant from, Instant to) {
        return orderRepository.findByCourierId(courierId).stream()
            .filter(o -> "delivered".equals(o.getStatus()) && o.getDeliveredAt() != null)
            .filter(o -> !o.getDeliveredAt().isBefore(from) && !o.getDeliveredAt().isAfter(to))
            .sorted((a, b) -> b.getDeliveredAt().compareTo(a.getDeliveredAt()))
            .toList();
    }

    private Order load(UUID orderId) {
        return orderRepository.findByIdFetchingItems(orderId)
            .orElseThrow(() -> new NotFoundException("Order not found: " + orderId));
    }

    private Order mine(UUID courierId, UUID orderId) {
        Order order = load(orderId);
        if (!courierId.equals(order.getCourierId())) {
            throw new ForbiddenException("Это не ваш заказ");
        }
        return order;
    }

    private static Instant startOf(LocalDate day) {
        return day.atStartOfDay(ALMATY).toInstant();
    }

    private BigDecimal fee(Order order) {
        return OrderService.courierFee(order);
    }

    /** Fixed at delivery; before that, what it will be at the current rate. */
    private BigDecimal commission(Order order) {
        return order.getCourierCommission() != null ? order.getCourierCommission() : orderService.courierCommission(fee(order));
    }

    private BigDecimal payout(Order order) {
        return fee(order).subtract(commission(order));
    }

    private List<CourierOrderResponse> toResponses(List<Order> orders) {
        Set<UUID> venueIds = orders.stream().map(Order::getCafeId).collect(Collectors.toSet());
        Map<UUID, Restaurant> venues = restaurantRepository.findAllById(venueIds).stream()
            .collect(Collectors.toMap(Restaurant::getId, Function.identity()));
        return orders.stream().map(o -> toResponse(o, venues.get(o.getCafeId()))).toList();
    }

    private CourierOrderResponse toResponse(Order order) {
        return toResponse(order, restaurantRepository.findById(order.getCafeId()).orElse(null));
    }

    private CourierOrderResponse toResponse(Order order, Restaurant venue) {
        boolean paidOnline = OrderService.requiresOnlinePayment(order.getPaymentMethod());
        return new CourierOrderResponse(
            order.getId().toString(),
            order.getStatus(),
            venue == null ? null : new CourierOrderResponse.Venue(
                venue.getId().toString(),
                venue.getNameRu() != null ? venue.getNameRu() : venue.getNameEn(),
                venue.getAddress(),
                venue.getPhone(),
                venue.getLatitude(),
                venue.getLongitude()
            ),
            order.getCustomerName(),
            order.getCustomerPhone(),
            order.getDeliveryAddress(),
            order.getNotes(),
            order.getItems().stream().map(i -> new CourierOrderResponse.Item(i.getNameSnapshot(), i.getQuantity())).toList(),
            order.getTotalAmount(),
            order.getPaymentMethod(),
            paidOnline ? BigDecimal.ZERO : order.getTotalAmount(),
            fee(order),
            commission(order),
            payout(order),
            order.getCreatedAt(),
            order.getCourierAssignedAt(),
            order.getPickedUpAt(),
            order.getDeliveredAt()
        );
    }
}
