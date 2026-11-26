package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.dto.reservation.CreateReservationRequest;
import kz.fangapp.backend.dto.reservation.ReservationResponse;
import kz.fangapp.backend.dto.reservation.RestaurantTableResponse;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.ReservationService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class ReservationController {

    private final ReservationService reservationService;

    public ReservationController(ReservationService reservationService) {
        this.reservationService = reservationService;
    }

    @GetMapping("/restaurants/{cafeId}/tables")
    public List<RestaurantTableResponse> tables(@PathVariable UUID cafeId) {
        return reservationService.listTables(cafeId);
    }

    @PostMapping("/reservations")
    @ResponseStatus(HttpStatus.CREATED)
    public ReservationResponse create(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody CreateReservationRequest request) {
        return reservationService.create(user.id(), request);
    }

    @GetMapping("/reservations")
    public List<ReservationResponse> list(@AuthenticationPrincipal AuthenticatedUser user) {
        return reservationService.listForUser(user.id());
    }

    @GetMapping("/reservations/{id}")
    public ReservationResponse detail(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        return reservationService.getForUser(user.id(), id);
    }
}
