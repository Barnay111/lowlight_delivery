package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import kz.fangapp.backend.dto.favorite.ToggleFavoriteRequest;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.FavoriteService;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/favorites")
public class FavoriteController {

    private final FavoriteService favoriteService;

    public FavoriteController(FavoriteService favoriteService) {
        this.favoriteService = favoriteService;
    }

    @GetMapping
    public List<RestaurantResponse> list(@AuthenticationPrincipal AuthenticatedUser user) {
        return favoriteService.listFavoriteRestaurants(user.id());
    }

    @PostMapping("/toggle")
    public Map<String, Boolean> toggle(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody ToggleFavoriteRequest request) {
        boolean isFavoriteNow = favoriteService.toggle(user.id(), UUID.fromString(request.cafeId()));
        return Map.of("isFavorite", isFavoriteNow);
    }
}
