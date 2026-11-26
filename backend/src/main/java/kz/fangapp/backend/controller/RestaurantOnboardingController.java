package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.UUID;
import kz.fangapp.backend.dto.onboarding.ModerationDecisionRequest;
import kz.fangapp.backend.dto.onboarding.OnboardRestaurantRequest;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.RestaurantOnboardingService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
public class RestaurantOnboardingController {

    private final RestaurantOnboardingService onboardingService;

    public RestaurantOnboardingController(RestaurantOnboardingService onboardingService) {
        this.onboardingService = onboardingService;
    }

    @PostMapping("/api/v1/restaurants/onboarding")
    @ResponseStatus(HttpStatus.CREATED)
    public RestaurantResponse submit(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody OnboardRestaurantRequest request) {
        return onboardingService.submit(user.id(), request);
    }

    @PatchMapping("/api/v1/admin/restaurants/{id}/moderation")
    public RestaurantResponse decide(
        @AuthenticationPrincipal AuthenticatedUser user,
        @PathVariable UUID id,
        @Valid @RequestBody ModerationDecisionRequest request
    ) {
        return onboardingService.decide(user, id, request.status());
    }
}
