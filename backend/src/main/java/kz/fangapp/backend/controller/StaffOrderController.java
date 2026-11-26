package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.dto.order.OrderResponse;
import kz.fangapp.backend.dto.order.UpdateOrderStatusRequest;
import kz.fangapp.backend.dto.staff.AnalyticsResponse;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.StaffOrderService;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/staff/orders")
public class StaffOrderController {

    private final StaffOrderService staffOrderService;

    public StaffOrderController(StaffOrderService staffOrderService) {
        this.staffOrderService = staffOrderService;
    }

    @GetMapping
    public List<OrderResponse> list(@AuthenticationPrincipal AuthenticatedUser user, @RequestParam(required = false) String status) {
        return staffOrderService.listIncoming(user.id(), status);
    }

    @GetMapping("/analytics/today")
    public AnalyticsResponse analyticsToday(@AuthenticationPrincipal AuthenticatedUser user) {
        return staffOrderService.todayAnalytics(user.id());
    }

    @PatchMapping("/{id}/status")
    public OrderResponse updateStatus(
        @AuthenticationPrincipal AuthenticatedUser user,
        @PathVariable UUID id,
        @Valid @RequestBody UpdateOrderStatusRequest request
    ) {
        return staffOrderService.updateStatus(user.id(), id, request.status());
    }
}
