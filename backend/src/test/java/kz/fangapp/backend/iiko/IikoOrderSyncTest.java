package kz.fangapp.backend.iiko;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.OrderItem;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.iiko.client.IikoClient;
import kz.fangapp.backend.iiko.config.IikoProperties;
import kz.fangapp.backend.iiko.dto.IikoOrderDtos.CreateDeliveryRequest;
import kz.fangapp.backend.iiko.dto.IikoOrderDtos.CreateDeliveryResponse;
import kz.fangapp.backend.iiko.dto.IikoOrderDtos.OrderInfo;
import kz.fangapp.backend.iiko.service.IikoOrderSyncService;
import kz.fangapp.backend.repository.MenuItemRepository;
import kz.fangapp.backend.repository.OrderRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class IikoOrderSyncTest {

    private OrderRepository orderRepository;
    private RestaurantRepository restaurantRepository;
    private MenuItemRepository menuItemRepository;
    private IikoClient iikoClient;
    private IikoOrderSyncService syncService;

    @BeforeEach
    void setUp() {
        orderRepository = mock(OrderRepository.class);
        restaurantRepository = mock(RestaurantRepository.class);
        menuItemRepository = mock(MenuItemRepository.class);
        iikoClient = mock(IikoClient.class);
        syncService = new IikoOrderSyncService(orderRepository, restaurantRepository, menuItemRepository, iikoClient);
    }

    @Test
    void testSyncOrderToIiko_WhenDisabled_SetsDisabledStatus() {
        UUID orderId = UUID.randomUUID();
        UUID cafeId = UUID.randomUUID();

        Restaurant restaurant = Restaurant.builder()
            .id(cafeId)
            .iikoEnabled(false)
            .build();

        Order order = Order.builder()
            .id(orderId)
            .cafeId(cafeId)
            .build();

        when(orderRepository.findByIdFetchingItems(orderId)).thenReturn(Optional.of(order));
        when(restaurantRepository.findById(cafeId)).thenReturn(Optional.of(restaurant));
        when(orderRepository.save(any(Order.class))).thenAnswer(i -> i.getArgument(0));

        Order result = syncService.syncOrderToIiko(orderId);

        assertEquals("DISABLED", result.getIikoStatus());
        verify(iikoClient, never()).createDeliveryOrder(any(), any());
    }

    @Test
    void testSyncOrderToIiko_Success() {
        UUID orderId = UUID.randomUUID();
        UUID cafeId = UUID.randomUUID();

        Restaurant restaurant = Restaurant.builder()
            .id(cafeId)
            .iikoEnabled(true)
            .iikoApiLogin("test_login")
            .iikoOrganizationId("org-123")
            .iikoTerminalGroupId("term-456")
            .iikoDeliveryOrderTypeId("deliv-789")
            .iikoCashPaymentTypeId("cash-111")
            .build();

        OrderItem item = OrderItem.builder()
            .id(UUID.randomUUID())
            .nameSnapshot("Burger")
            .priceSnapshot(BigDecimal.valueOf(2500))
            .quantity(2)
            .build();

        Order order = Order.builder()
            .id(orderId)
            .cafeId(cafeId)
            .orderType("delivery")
            .paymentMethod("cash")
            .customerName("Arman")
            .customerPhone("+77011234567")
            .deliveryAddress("Al-Farabi 77")
            .totalAmount(BigDecimal.valueOf(5000))
            .items(List.of(item))
            .build();

        when(orderRepository.findByIdFetchingItems(orderId)).thenReturn(Optional.of(order));
        when(restaurantRepository.findById(cafeId)).thenReturn(Optional.of(restaurant));
        when(orderRepository.save(any(Order.class))).thenAnswer(i -> i.getArgument(0));

        OrderInfo orderInfo = new OrderInfo("iiko-order-uuid", "FANG-123", "org-123", 1000L, "InProgress", null);
        CreateDeliveryResponse response = new CreateDeliveryResponse("corr-999", orderInfo);
        when(iikoClient.createDeliveryOrder(eq("test_login"), any(CreateDeliveryRequest.class))).thenReturn(response);

        Order result = syncService.syncOrderToIiko(orderId);

        assertEquals("InProgress", result.getIikoStatus());
        assertEquals("corr-999", result.getIikoCorrelationId());
        assertEquals("iiko-order-uuid", result.getIikoOrderId());
        verify(iikoClient, times(1)).createDeliveryOrder(eq("test_login"), any(CreateDeliveryRequest.class));
    }

    @Test
    void testIikoProperties_DefaultValues() {
        IikoProperties props = new IikoProperties();
        assertEquals("https://api-ru.iiko.services", props.getBaseUrl());
        assertEquals(50, props.getTokenCacheTtlMinutes());
    }
}
