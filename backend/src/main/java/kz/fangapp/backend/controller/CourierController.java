package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.dto.courier.CourierEarningsResponse;
import kz.fangapp.backend.dto.courier.CourierMeResponse;
import kz.fangapp.backend.dto.courier.CourierOrderResponse;
import kz.fangapp.backend.dto.courier.LocationRequest;
import kz.fangapp.backend.dto.courier.ShiftRequest;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.CourierService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

/** Courier app API. Only accounts with role 'courier' get here (SecurityConfig). */
@RestController
@RequestMapping("/api/v1/courier")
public class CourierController {

    private final CourierService courierService;

    public CourierController(CourierService courierService) {
        this.courierService = courierService;
    }

    @GetMapping("/me")
    public CourierMeResponse me(@AuthenticationPrincipal AuthenticatedUser user) {
        return courierService.me(user.id());
    }

    // POST too: Android's HttpURLConnection cannot send PATCH.
    @RequestMapping(value = "/me/shift", method = {RequestMethod.PATCH, RequestMethod.POST})
    public CourierMeResponse setShift(@AuthenticationPrincipal AuthenticatedUser user, @RequestBody ShiftRequest request) {
        return courierService.setShift(user.id(), request.onShift());
    }

    @PutMapping("/me/location")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void location(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody LocationRequest request) {
        courierService.updateLocation(user.id(), request.latitude(), request.longitude());
    }

    @GetMapping("/orders/available")
    public List<CourierOrderResponse> available(@AuthenticationPrincipal AuthenticatedUser user) {
        return courierService.available(user.id());
    }

    @GetMapping("/orders/active")
    public List<CourierOrderResponse> active(@AuthenticationPrincipal AuthenticatedUser user) {
        return courierService.active(user.id());
    }

    @PostMapping("/orders/{id}/accept")
    public CourierOrderResponse accept(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        return courierService.accept(user.id(), id);
    }

    @PostMapping("/orders/{id}/pickup")
    public CourierOrderResponse pickUp(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        return courierService.pickUp(user.id(), id);
    }

    @PostMapping("/orders/{id}/deliver")
    public CourierOrderResponse deliver(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        return courierService.deliver(user.id(), id);
    }

    @PostMapping("/orders/{id}/release")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void release(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        courierService.release(user.id(), id);
    }

    @GetMapping("/earnings")
    public CourierEarningsResponse earnings(@AuthenticationPrincipal AuthenticatedUser user, @RequestParam(defaultValue = "today") String period) {
        return courierService.earnings(user.id(), period);
    }
}
