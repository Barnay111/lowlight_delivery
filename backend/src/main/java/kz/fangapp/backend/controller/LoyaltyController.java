package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.List;
import kz.fangapp.backend.dto.loyalty.LoyaltyBalanceResponse;
import kz.fangapp.backend.dto.loyalty.LoyaltyProgramResponse;
import kz.fangapp.backend.dto.loyalty.LoyaltyProgramUpsertRequest;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.LoyaltyService;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
public class LoyaltyController {

    private final LoyaltyService loyaltyService;

    public LoyaltyController(LoyaltyService loyaltyService) {
        this.loyaltyService = loyaltyService;
    }

    /** Client: bonus balances across venues. */
    @GetMapping("/api/v1/loyalty/balances")
    public List<LoyaltyBalanceResponse> balances(@AuthenticationPrincipal AuthenticatedUser user) {
        return loyaltyService.balancesFor(user.id());
    }

    /** Venue owner: current program rules (404 until the venue creates one). */
    @GetMapping("/api/v1/staff/loyalty/program")
    public LoyaltyProgramResponse program(@AuthenticationPrincipal AuthenticatedUser user) {
        return loyaltyService.programForOwner(user.id());
    }

    /** Venue owner: create or change the program rules. */
    @PutMapping("/api/v1/staff/loyalty/program")
    public LoyaltyProgramResponse upsertProgram(
        @AuthenticationPrincipal AuthenticatedUser user,
        @Valid @RequestBody LoyaltyProgramUpsertRequest request
    ) {
        return loyaltyService.upsertForOwner(user.id(), request);
    }
}
