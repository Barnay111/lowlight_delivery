package kz.fangapp.backend.service;

import java.util.UUID;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.dto.onboarding.OnboardRestaurantRequest;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.mapper.RestaurantMapper;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.security.AuthenticatedUser;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Previously the ONLY way to add a restaurant was a hand-written Flyway migration
 * (see V2__seed_data.sql) — this is the self-serve replacement: anyone with an account
 * can submit a restaurant, but it starts `moderation_status='pending_approval'` and
 * `status='closed'`, invisible to customers and unable to toggle open/closed, until an
 * admin approves it via {@link #decide}.
 */
@Service
public class RestaurantOnboardingService {

    private final RestaurantRepository restaurantRepository;
    private final RestaurantMapper restaurantMapper;

    public RestaurantOnboardingService(RestaurantRepository restaurantRepository, RestaurantMapper restaurantMapper) {
        this.restaurantRepository = restaurantRepository;
        this.restaurantMapper = restaurantMapper;
    }

    @Transactional
    public RestaurantResponse submit(UUID ownerId, OnboardRestaurantRequest request) {
        if (restaurantRepository.findFirstByOwnerId(ownerId).isPresent()) {
            throw new ConflictException("You already have a restaurant registered");
        }
        Restaurant restaurant = Restaurant.builder()
            .ownerId(ownerId)
            .nameRu(request.nameRu())
            .nameKk(request.nameKk())
            .address(request.address())
            .phone(request.phone())
            .city(request.city() != null ? request.city() : "Алматы")
            .requisitesUrl(request.requisitesUrl())
            .moderationStatus("pending_approval")
            .status("closed")
            .open(false)
            .build();
        restaurantRepository.save(restaurant);
        return restaurantMapper.toResponse(restaurant);
    }

    @Transactional
    public RestaurantResponse decide(AuthenticatedUser admin, UUID restaurantId, String decision) {
        requireAdmin(admin);
        Restaurant restaurant = restaurantRepository.findById(restaurantId)
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + restaurantId));
        restaurant.setModerationStatus(decision);
        // Approval doesn't auto-open the restaurant — the owner still flips that themselves.
        restaurantRepository.save(restaurant);
        return restaurantMapper.toResponse(restaurant);
    }

    private void requireAdmin(AuthenticatedUser user) {
        if (!"admin".equals(user.role())) {
            throw new ForbiddenException("Admin role required");
        }
    }
}
