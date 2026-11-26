package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.dto.order.CreateOrderRequest;
import kz.fangapp.backend.dto.order.OrderResponse;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.OrderService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/orders")
public class OrderController {

    private final OrderService orderService;

    public OrderController(OrderService orderService) {
        this.orderService = orderService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public OrderResponse create(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody CreateOrderRequest request) {
        return orderService.create(user.id(), request);
    }

    @GetMapping
    public List<OrderResponse> list(@AuthenticationPrincipal AuthenticatedUser user) {
        return orderService.listForUser(user.id());
    }

    @GetMapping("/{id}")
    public OrderResponse detail(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        return orderService.getForUser(user.id(), id);
    }
}
