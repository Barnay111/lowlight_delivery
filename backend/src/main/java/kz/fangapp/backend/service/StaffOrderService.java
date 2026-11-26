package kz.fangapp.backend.service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.dto.order.OrderResponse;
import kz.fangapp.backend.dto.staff.AnalyticsResponse;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.repository.OrderRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The restaurant-side counterpart to {@link OrderService} — everything here is scoped
 * to "the restaurant the caller owns" (RestaurantRepository.owner_id), never to an
 * arbitrary restaurant id the caller might pass in. This is what finally lets a
 * restaurant see and act on its incoming orders instead of them only ever sitting at
 * "pending" forever (previously nothing in the system could ever change an order's
 * status — see the removed OrderController QA hook this replaces).
 */
@Service
public class StaffOrderService {

    private final RestaurantRepository restaurantRepository;
    private final OrderRepository orderRepository;
    private final OrderService orderService;

    public StaffOrderService(RestaurantRepository restaurantRepository, OrderRepository orderRepository, OrderService orderService) {
        this.restaurantRepository = restaurantRepository;
        this.orderRepository = orderRepository;
        this.orderService = orderService;
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> listIncoming(UUID ownerId, String statusFilter) {
        Restaurant restaurant = myRestaurant(ownerId);
        return orderRepository.findByCafeIdOrderByCreatedAtDesc(restaurant.getId()).stream()
            .filter(OrderService::isVisibleToKitchen)
            .filter(o -> statusFilter == null || statusFilter.isBlank() || o.getStatus().equals(statusFilter))
            .map(orderService::toResponse)
            .toList();
    }

    @Transactional
    public OrderResponse updateStatus(UUID ownerId, UUID orderId, String status) {
        Restaurant restaurant = myRestaurant(ownerId);
        return orderService.updateStatusForRestaurant(restaurant.getId(), orderId, status);
    }

    private static final ZoneId ALMATY = ZoneId.of("Asia/Almaty");

    @Transactional(readOnly = true)
    public AnalyticsResponse todayAnalytics(UUID ownerId) {
        Restaurant restaurant = myRestaurant(ownerId);
        LocalDate today = LocalDate.now(ALMATY);

        List<Order> todayOrders = orderRepository.findByCafeIdOrderByCreatedAtDesc(restaurant.getId()).stream()
            .filter(OrderService::isVisibleToKitchen)
            .filter(o -> !"cancelled".equals(o.getStatus()))
            .filter(o -> o.getCreatedAt().atZone(ALMATY).toLocalDate().equals(today))
            .toList();

        BigDecimal revenue = todayOrders.stream().map(Order::getTotalAmount).reduce(BigDecimal.ZERO, BigDecimal::add);
        int count = todayOrders.size();
        BigDecimal average = count == 0 ? BigDecimal.ZERO : revenue.divide(BigDecimal.valueOf(count), 2, RoundingMode.HALF_UP);

        return new AnalyticsResponse(today, count, revenue, average);
    }

    Restaurant myRestaurant(UUID ownerId) {
        return restaurantRepository.findFirstByOwnerId(ownerId)
            .orElseThrow(() -> new ForbiddenException("You don't manage any restaurant"));
    }
}
