package kz.fangapp.backend.service;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.GroupOrder;
import kz.fangapp.backend.domain.GroupOrderItem;
import kz.fangapp.backend.domain.MenuItem;
import kz.fangapp.backend.dto.grouporder.CompleteGroupOrderRequest;
import kz.fangapp.backend.dto.grouporder.CreateGroupOrderRequest;
import kz.fangapp.backend.dto.grouporder.GroupOrderResponse;
import kz.fangapp.backend.dto.grouporder.UpsertGroupOrderItemRequest;
import kz.fangapp.backend.dto.order.CreateOrderRequest;
import kz.fangapp.backend.dto.order.OrderResponse;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.repository.GroupOrderItemRepository;
import kz.fangapp.backend.repository.GroupOrderRepository;
import kz.fangapp.backend.repository.MenuItemRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Mirrors client/app/group-order/[id]/page.tsx's "casual, no-real-auth" UX (anyone
 * with the link can join and add items under a typed display name) — the deliberate
 * difference from web: every participant still needs a valid JWT (even an anonymous
 * guest one, which mazir-backend already hands out for free), so "userId" here is a
 * real, stable identity instead of a bare localStorage name string, and only the host
 * can trigger completion. Completion reuses OrderService's server-validated price
 * recomputation rather than the web app's non-atomic client-side balance updates.
 */
@Service
public class GroupOrderService {

    private final GroupOrderRepository groupOrderRepository;
    private final GroupOrderItemRepository itemRepository;
    private final RestaurantRepository restaurantRepository;
    private final MenuItemRepository menuItemRepository;
    private final OrderService orderService;

    public GroupOrderService(
        GroupOrderRepository groupOrderRepository,
        GroupOrderItemRepository itemRepository,
        RestaurantRepository restaurantRepository,
        MenuItemRepository menuItemRepository,
        OrderService orderService
    ) {
        this.groupOrderRepository = groupOrderRepository;
        this.itemRepository = itemRepository;
        this.restaurantRepository = restaurantRepository;
        this.menuItemRepository = menuItemRepository;
        this.orderService = orderService;
    }

    @Transactional
    public GroupOrderResponse create(UUID userId, CreateGroupOrderRequest request) {
        UUID cafeId = UUID.fromString(request.cafeId());
        restaurantRepository.findById(cafeId).orElseThrow(() -> new NotFoundException("Restaurant not found: " + cafeId));

        GroupOrder groupOrder = GroupOrder.builder().cafeId(cafeId).hostUserId(userId).build();
        groupOrderRepository.save(groupOrder);
        return toResponse(groupOrder);
    }

    @Transactional(readOnly = true)
    public GroupOrderResponse getDetail(UUID groupOrderId) {
        GroupOrder groupOrder = findActive(groupOrderId);
        return toResponse(groupOrder);
    }

    @Transactional
    public GroupOrderResponse upsertItem(UUID groupOrderId, UUID userId, UpsertGroupOrderItemRequest request) {
        GroupOrder groupOrder = findActive(groupOrderId);
        UUID menuItemId = UUID.fromString(request.menuItemId());
        MenuItem menuItem = menuItemRepository.findById(menuItemId)
            .orElseThrow(() -> new NotFoundException("Menu item not found: " + menuItemId));
        if (!menuItem.getCafeId().equals(groupOrder.getCafeId())) {
            throw new ConflictException("Menu item does not belong to this group order's restaurant");
        }
        if (!menuItem.isOrderable()) {
            throw new ConflictException("Menu item is not available");
        }

        if (request.quantity() <= 0) {
            itemRepository.findByGroupOrderIdAndUserIdAndMenuItemId(groupOrderId, userId, menuItemId)
                .ifPresent(itemRepository::delete);
        } else {
            GroupOrderItem item = itemRepository.findByGroupOrderIdAndUserIdAndMenuItemId(groupOrderId, userId, menuItemId)
                .orElseGet(() -> GroupOrderItem.builder()
                    .groupOrderId(groupOrderId)
                    .userId(userId)
                    .menuItemId(menuItemId)
                    .build());
            item.setUserName(request.userName());
            item.setQuantity(request.quantity());
            itemRepository.save(item);
        }

        return toResponse(groupOrder);
    }

    @Transactional
    public OrderResponse complete(UUID userId, UUID groupOrderId, CompleteGroupOrderRequest request) {
        GroupOrder groupOrder = findActive(groupOrderId);
        if (!groupOrder.getHostUserId().equals(userId)) {
            throw new ForbiddenException("Only the host who created this group order can complete it");
        }

        List<GroupOrderItem> items = itemRepository.findByGroupOrderIdOrderByCreatedAtAsc(groupOrderId);
        if (items.isEmpty()) {
            throw new ConflictException("Group order has no items yet");
        }

        List<CreateOrderRequest.OrderItemRequest> orderItems = items.stream()
            .map(i -> new CreateOrderRequest.OrderItemRequest(i.getMenuItemId().toString(), i.getQuantity()))
            .toList();

        CreateOrderRequest orderRequest = new CreateOrderRequest(
            groupOrder.getCafeId().toString(),
            request.orderType(),
            request.paymentMethod(),
            request.customerName(),
            request.customerPhone(),
            request.deliveryAddress(),
            request.notes(),
            orderItems,
            null, // group orders don't spend bonuses; the host still earns them on delivery
            null, null // no map point: priced at the default distance
        );

        OrderResponse order = orderService.create(userId, orderRequest);

        groupOrder.setStatus("completed");
        groupOrderRepository.save(groupOrder);

        return order;
    }

    private GroupOrder findActive(UUID groupOrderId) {
        GroupOrder groupOrder = groupOrderRepository.findById(groupOrderId)
            .orElseThrow(() -> new NotFoundException("Group order not found: " + groupOrderId));
        if (!"active".equals(groupOrder.getStatus())) {
            throw new ConflictException("This group order is no longer active");
        }
        return groupOrder;
    }

    private GroupOrderResponse toResponse(GroupOrder groupOrder) {
        List<GroupOrderItem> items = itemRepository.findByGroupOrderIdOrderByCreatedAtAsc(groupOrder.getId());
        List<MenuItem> menuItems = menuItemRepository.findAllById(items.stream().map(GroupOrderItem::getMenuItemId).toList());
        var menuItemsById = menuItems.stream().collect(java.util.stream.Collectors.toMap(MenuItem::getId, m -> m));

        BigDecimal total = BigDecimal.ZERO;
        List<GroupOrderResponse.Item> responseItems = new java.util.ArrayList<>();
        for (GroupOrderItem item : items) {
            MenuItem menuItem = menuItemsById.get(item.getMenuItemId());
            BigDecimal price = menuItem != null ? menuItem.getPrice() : BigDecimal.ZERO;
            String name = menuItem != null ? (menuItem.getNameRu() != null ? menuItem.getNameRu() : menuItem.getNameKk()) : "?";
            total = total.add(price.multiply(BigDecimal.valueOf(item.getQuantity())));
            responseItems.add(new GroupOrderResponse.Item(
                item.getId().toString(), item.getUserId().toString(), item.getUserName(),
                item.getMenuItemId().toString(), name, price, item.getQuantity()
            ));
        }

        return new GroupOrderResponse(
            groupOrder.getId().toString(),
            groupOrder.getCafeId().toString(),
            groupOrder.getHostUserId().toString(),
            groupOrder.getStatus(),
            responseItems,
            total
        );
    }
}
