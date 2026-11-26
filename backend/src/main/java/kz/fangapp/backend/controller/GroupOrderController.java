package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.UUID;
import kz.fangapp.backend.dto.grouporder.CompleteGroupOrderRequest;
import kz.fangapp.backend.dto.grouporder.CreateGroupOrderRequest;
import kz.fangapp.backend.dto.grouporder.GroupOrderResponse;
import kz.fangapp.backend.dto.grouporder.UpsertGroupOrderItemRequest;
import kz.fangapp.backend.dto.order.OrderResponse;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.GroupOrderService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/group-orders")
public class GroupOrderController {

    private final GroupOrderService groupOrderService;

    public GroupOrderController(GroupOrderService groupOrderService) {
        this.groupOrderService = groupOrderService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public GroupOrderResponse create(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody CreateGroupOrderRequest request) {
        return groupOrderService.create(user.id(), request);
    }

    @GetMapping("/{id}")
    public GroupOrderResponse detail(@PathVariable UUID id) {
        return groupOrderService.getDetail(id);
    }

    @PutMapping("/{id}/items")
    public GroupOrderResponse upsertItem(
        @AuthenticationPrincipal AuthenticatedUser user,
        @PathVariable UUID id,
        @Valid @RequestBody UpsertGroupOrderItemRequest request
    ) {
        return groupOrderService.upsertItem(id, user.id(), request);
    }

    @PostMapping("/{id}/complete")
    public OrderResponse complete(
        @AuthenticationPrincipal AuthenticatedUser user,
        @PathVariable UUID id,
        @Valid @RequestBody CompleteGroupOrderRequest request
    ) {
        return groupOrderService.complete(user.id(), id, request);
    }
}
