package kz.fangapp.backend.iiko.controller;

import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.Order;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.iiko.client.IikoClient;
import kz.fangapp.backend.iiko.dto.IikoDictionaryDtos.*;
import kz.fangapp.backend.iiko.dto.IikoSettingsDto;
import kz.fangapp.backend.iiko.service.IikoMenuSyncService;
import kz.fangapp.backend.iiko.service.IikoMenuSyncService.MenuSyncResult;
import kz.fangapp.backend.iiko.service.IikoOrderSyncService;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.security.AuthenticatedUser;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/staff/iiko")
public class IikoController {

    private final RestaurantRepository restaurantRepository;
    private final IikoClient iikoClient;
    private final IikoOrderSyncService orderSyncService;
    private final IikoMenuSyncService menuSyncService;

    public IikoController(
        RestaurantRepository restaurantRepository,
        IikoClient iikoClient,
        IikoOrderSyncService orderSyncService,
        IikoMenuSyncService menuSyncService
    ) {
        this.restaurantRepository = restaurantRepository;
        this.iikoClient = iikoClient;
        this.orderSyncService = orderSyncService;
        this.menuSyncService = menuSyncService;
    }

    private Restaurant getMyRestaurant(AuthenticatedUser user) {
        return restaurantRepository.findFirstByOwnerId(user.id())
            .orElseThrow(() -> new ForbiddenException("You don't manage any restaurant"));
    }

    @GetMapping("/settings")
    public IikoSettingsDto getSettings(@AuthenticationPrincipal AuthenticatedUser user) {
        Restaurant restaurant = getMyRestaurant(user);
        return new IikoSettingsDto(
            restaurant.isIikoEnabled(),
            restaurant.getIikoApiLogin(),
            restaurant.getIikoOrganizationId(),
            restaurant.getIikoTerminalGroupId(),
            restaurant.getIikoDeliveryOrderTypeId(),
            restaurant.getIikoPickupOrderTypeId(),
            restaurant.getIikoCashPaymentTypeId(),
            restaurant.getIikoCardPaymentTypeId()
        );
    }

    @PutMapping("/settings")
    public IikoSettingsDto updateSettings(
        @AuthenticationPrincipal AuthenticatedUser user,
        @RequestBody IikoSettingsDto dto
    ) {
        Restaurant restaurant = getMyRestaurant(user);
        restaurant.setIikoEnabled(dto.enabled());
        restaurant.setIikoApiLogin(dto.apiLogin());
        restaurant.setIikoOrganizationId(dto.organizationId());
        restaurant.setIikoTerminalGroupId(dto.terminalGroupId());
        restaurant.setIikoDeliveryOrderTypeId(dto.deliveryOrderTypeId());
        restaurant.setIikoPickupOrderTypeId(dto.pickupOrderTypeId());
        restaurant.setIikoCashPaymentTypeId(dto.cashPaymentTypeId());
        restaurant.setIikoCardPaymentTypeId(dto.cardPaymentTypeId());
        restaurantRepository.save(restaurant);

        return dto;
    }

    public record TestConnectionRequest(String apiLogin) {}
    public record TestConnectionResponse(boolean success, String message, List<OrganizationItem> organizations) {}

    @PostMapping("/test-connection")
    public TestConnectionResponse testConnection(
        @AuthenticationPrincipal AuthenticatedUser user,
        @RequestBody(required = false) TestConnectionRequest req
    ) {
        Restaurant restaurant = getMyRestaurant(user);
        String login = (req != null && req.apiLogin() != null && !req.apiLogin().isBlank())
            ? req.apiLogin()
            : restaurant.getIikoApiLogin();

        try {
            List<OrganizationItem> organizations = iikoClient.getOrganizations(login);
            return new TestConnectionResponse(true, "Successfully connected to iikoCloud", organizations);
        } catch (Exception e) {
            return new TestConnectionResponse(false, "Connection error: " + e.getMessage(), List.of());
        }
    }

    @GetMapping("/terminal-groups")
    public List<TerminalGroupOrgItem> getTerminalGroups(
        @AuthenticationPrincipal AuthenticatedUser user,
        @RequestParam(required = false) String organizationId
    ) {
        Restaurant restaurant = getMyRestaurant(user);
        String orgId = organizationId != null ? organizationId : restaurant.getIikoOrganizationId();
        if (orgId == null || orgId.isBlank()) {
            return List.of();
        }
        return iikoClient.getTerminalGroups(restaurant.getIikoApiLogin(), List.of(orgId));
    }

    @GetMapping("/order-types")
    public List<OrderTypeOrgItem> getOrderTypes(
        @AuthenticationPrincipal AuthenticatedUser user,
        @RequestParam(required = false) String organizationId
    ) {
        Restaurant restaurant = getMyRestaurant(user);
        String orgId = organizationId != null ? organizationId : restaurant.getIikoOrganizationId();
        if (orgId == null || orgId.isBlank()) {
            return List.of();
        }
        return iikoClient.getOrderTypes(restaurant.getIikoApiLogin(), List.of(orgId));
    }

    @GetMapping("/payment-types")
    public List<PaymentTypeItem> getPaymentTypes(
        @AuthenticationPrincipal AuthenticatedUser user,
        @RequestParam(required = false) String organizationId
    ) {
        Restaurant restaurant = getMyRestaurant(user);
        String orgId = organizationId != null ? organizationId : restaurant.getIikoOrganizationId();
        if (orgId == null || orgId.isBlank()) {
            return List.of();
        }
        return iikoClient.getPaymentTypes(restaurant.getIikoApiLogin(), List.of(orgId));
    }

    @PostMapping("/sync-menu")
    public MenuSyncResult syncMenu(@AuthenticationPrincipal AuthenticatedUser user) {
        Restaurant restaurant = getMyRestaurant(user);
        return menuSyncService.syncMenuFromIiko(restaurant.getId());
    }

    public record OrderSyncStatusResponse(
        String orderId,
        String iikoOrderId,
        String correlationId,
        String status,
        String errorMessage
    ) {}

    @PostMapping("/orders/{orderId}/retry")
    public OrderSyncStatusResponse retryOrder(
        @AuthenticationPrincipal AuthenticatedUser user,
        @PathVariable UUID orderId
    ) {
        Restaurant restaurant = getMyRestaurant(user);
        Order order = orderSyncService.syncOrderToIiko(orderId);
        if (!order.getCafeId().equals(restaurant.getId())) {
            throw new ForbiddenException("This order does not belong to your restaurant");
        }
        return new OrderSyncStatusResponse(
            order.getId().toString(),
            order.getIikoOrderId(),
            order.getIikoCorrelationId(),
            order.getIikoStatus(),
            order.getIikoErrorMessage()
        );
    }

    @GetMapping("/orders/{orderId}/status")
    public OrderSyncStatusResponse checkStatus(
        @AuthenticationPrincipal AuthenticatedUser user,
        @PathVariable UUID orderId
    ) {
        Restaurant restaurant = getMyRestaurant(user);
        Order order = orderSyncService.checkOrderStatus(orderId);
        if (!order.getCafeId().equals(restaurant.getId())) {
            throw new ForbiddenException("This order does not belong to your restaurant");
        }
        return new OrderSyncStatusResponse(
            order.getId().toString(),
            order.getIikoOrderId(),
            order.getIikoCorrelationId(),
            order.getIikoStatus(),
            order.getIikoErrorMessage()
        );
    }
}
