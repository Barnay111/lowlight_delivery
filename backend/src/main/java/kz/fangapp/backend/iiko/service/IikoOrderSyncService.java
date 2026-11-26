package kz.fangapp.backend.iiko.service;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import kz.fangapp.backend.domain.MenuItem;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.OrderItem;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.iiko.client.IikoClient;
import kz.fangapp.backend.iiko.dto.IikoOrderDtos.*;
import kz.fangapp.backend.repository.MenuItemRepository;
import kz.fangapp.backend.repository.OrderRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

@Service
public class IikoOrderSyncService {

    private static final Logger log = LoggerFactory.getLogger(IikoOrderSyncService.class);

    private final OrderRepository orderRepository;
    private final RestaurantRepository restaurantRepository;
    private final MenuItemRepository menuItemRepository;
    private final IikoClient iikoClient;

    public IikoOrderSyncService(
        OrderRepository orderRepository,
        RestaurantRepository restaurantRepository,
        MenuItemRepository menuItemRepository,
        IikoClient iikoClient
    ) {
        this.orderRepository = orderRepository;
        this.restaurantRepository = restaurantRepository;
        this.menuItemRepository = menuItemRepository;
        this.iikoClient = iikoClient;
    }

    /**
     * Dispatches an order to iiko asynchronously (or synchronously for manual retry).
     * Errors do not fail the caller or disrupt the client order flow.
     */
    @Async
    @Transactional
    public void dispatchOrderAsync(UUID orderId) {
        try {
            syncOrderToIiko(orderId);
        } catch (Exception e) {
            log.error("Async error dispatching order {} to iiko: {}", orderId, e.getMessage(), e);
        }
    }

    @Transactional
    public Order syncOrderToIiko(UUID orderId) {
        Order order = orderRepository.findByIdFetchingItems(orderId)
            .orElseThrow(() -> new NotFoundException("Order not found: " + orderId));

        Restaurant restaurant = restaurantRepository.findById(order.getCafeId())
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + order.getCafeId()));

        if (!restaurant.isIikoEnabled()) {
            log.debug("iiko integration is disabled for restaurant: {}", restaurant.getId());
            order.setIikoStatus("DISABLED");
            return orderRepository.save(order);
        }

        if (!StringUtils.hasText(restaurant.getIikoOrganizationId()) || !StringUtils.hasText(restaurant.getIikoTerminalGroupId())) {
            String msg = "Missing required iiko settings (organizationId or terminalGroupId)";
            log.warn("Cannot sync order {} to iiko: {}", orderId, msg);
            order.setIikoStatus("CONFIG_ERROR");
            order.setIikoErrorMessage(msg);
            return orderRepository.save(order);
        }

        try {
            CreateDeliveryRequest request = buildCreateDeliveryRequest(restaurant, order);
            log.info("Sending order {} to iikoCloud (Org: {}, Terminal: {})...", order.getId(), restaurant.getIikoOrganizationId(), restaurant.getIikoTerminalGroupId());

            CreateDeliveryResponse response = iikoClient.createDeliveryOrder(restaurant.getIikoApiLogin(), request);

            order.setIikoCorrelationId(response.correlationId());
            if (response.orderInfo() != null) {
                order.setIikoOrderId(response.orderInfo().id());
                order.setIikoStatus(response.orderInfo().creationStatus() != null ? response.orderInfo().creationStatus() : "SENT");
            } else {
                order.setIikoStatus("SENT");
            }
            order.setIikoErrorMessage(null);
            log.info("Successfully sent order {} to iiko. CorrelationId: {}", order.getId(), response.correlationId());
        } catch (Exception e) {
            log.error("Failed to push order {} to iiko: {}", order.getId(), e.getMessage());
            order.setIikoStatus("ERROR");
            order.setIikoErrorMessage(e.getMessage());
        }

        return orderRepository.save(order);
    }

    /**
     * Polls iiko for command status if correlationId is present.
     */
    @Transactional
    public Order checkOrderStatus(UUID orderId) {
        Order order = orderRepository.findById(orderId)
            .orElseThrow(() -> new NotFoundException("Order not found: " + orderId));

        if (!StringUtils.hasText(order.getIikoCorrelationId())) {
            return order;
        }

        Restaurant restaurant = restaurantRepository.findById(order.getCafeId())
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + order.getCafeId()));

        try {
            CommandStatusResponse statusResponse = iikoClient.checkCommandStatus(
                restaurant.getIikoApiLogin(),
                restaurant.getIikoOrganizationId(),
                order.getIikoCorrelationId()
            );

            if (statusResponse != null && statusResponse.state() != null) {
                order.setIikoStatus(statusResponse.state());
                if (statusResponse.errorDescription() != null) {
                    order.setIikoErrorMessage(statusResponse.errorDescription());
                }
                orderRepository.save(order);
            }
        } catch (Exception e) {
            log.warn("Failed to check iiko command status for order {}: {}", orderId, e.getMessage());
        }

        return order;
    }

    private CreateDeliveryRequest buildCreateDeliveryRequest(Restaurant restaurant, Order order) {
        // 1. Fetch menu items for iikoItemId mapping
        List<UUID> menuItemIds = order.getItems().stream()
            .map(OrderItem::getMenuItemId)
            .filter(java.util.Objects::nonNull)
            .toList();

        Map<UUID, MenuItem> menuItems = menuItemRepository.findAllById(menuItemIds).stream()
            .collect(Collectors.toMap(MenuItem::getId, mi -> mi));

        // 2. Map items
        List<OrderItemPayload> items = new ArrayList<>();
        for (OrderItem item : order.getItems()) {
            MenuItem mi = menuItems.get(item.getMenuItemId());
            String iikoProductId = (mi != null && StringUtils.hasText(mi.getIikoItemId()))
                ? mi.getIikoItemId()
                : (mi != null ? mi.getId().toString() : item.getId().toString());

            items.add(new OrderItemPayload(
                iikoProductId,
                item.getPriceSnapshot(),
                "Product",
                BigDecimal.valueOf(item.getQuantity()),
                item.getNameSnapshot()
            ));
        }

        // 3. Resolve order type
        String orderTypeId = "pickup".equalsIgnoreCase(order.getOrderType())
            ? restaurant.getIikoPickupOrderTypeId()
            : restaurant.getIikoDeliveryOrderTypeId();

        // 4. Resolve delivery point
        DeliveryPointPayload deliveryPoint = null;
        if ("delivery".equalsIgnoreCase(order.getOrderType())) {
            deliveryPoint = new DeliveryPointPayload(
                null,
                new AddressPayload(
                    new StreetPayload(order.getDeliveryAddress() != null ? order.getDeliveryAddress() : "Адрес клиента"),
                    "", "", "", "", ""
                ),
                order.getNotes()
            );
        }

        // 5. Customer payload
        CustomerPayload customer = new CustomerPayload(order.getCustomerName());

        // 6. Payments
        List<PaymentPayload> payments = new ArrayList<>();
        boolean isCash = "cash".equalsIgnoreCase(order.getPaymentMethod());
        String paymentTypeId = isCash
            ? restaurant.getIikoCashPaymentTypeId()
            : restaurant.getIikoCardPaymentTypeId();

        if (StringUtils.hasText(paymentTypeId)) {
            payments.add(new PaymentPayload(
                isCash ? "Cash" : "Card",
                order.getTotalAmount(),
                paymentTypeId,
                !isCash // isProcessedExternally = true for online payments
            ));
        }

        // 7. Assemble OrderPayload
        OrderPayload orderPayload = new OrderPayload(
            order.getId().toString(),
            "FANG-" + order.getId().toString().substring(0, 8).toUpperCase(),
            formatPhone(order.getCustomerPhone()),
            customer,
            orderTypeId,
            deliveryPoint,
            order.getNotes(),
            items,
            payments.isEmpty() ? null : payments
        );

        return new CreateDeliveryRequest(
            restaurant.getIikoOrganizationId(),
            restaurant.getIikoTerminalGroupId(),
            new CreateOrderSettings(8),
            orderPayload
        );
    }

    private String formatPhone(String phone) {
        if (!StringUtils.hasText(phone)) {
            return "+77000000000";
        }
        String cleaned = phone.replaceAll("[^0-9+]", "");
        if (!cleaned.startsWith("+")) {
            if (cleaned.startsWith("8")) {
                cleaned = "+7" + cleaned.substring(1);
            } else {
                cleaned = "+" + cleaned;
            }
        }
        return cleaned;
    }
}
