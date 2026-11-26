package kz.fangapp.backend.service;

import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.Favorite;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.repository.FavoriteRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class FavoriteService {

    private final FavoriteRepository favoriteRepository;
    private final RestaurantService restaurantService;

    public FavoriteService(FavoriteRepository favoriteRepository, RestaurantService restaurantService) {
        this.favoriteRepository = favoriteRepository;
        this.restaurantService = restaurantService;
    }

    public List<RestaurantResponse> listFavoriteRestaurants(UUID userId) {
        List<UUID> cafeIds = favoriteRepository.findByUserId(userId).stream().map(Favorite::getCafeId).toList();
        if (cafeIds.isEmpty()) return List.of();
        return restaurantService.fetchByIds(cafeIds);
    }

    @Transactional
    public boolean toggle(UUID userId, UUID cafeId) {
        var existing = favoriteRepository.findByUserIdAndCafeId(userId, cafeId);
        if (existing.isPresent()) {
            favoriteRepository.delete(existing.get());
            return false;
        }
        favoriteRepository.save(Favorite.builder().userId(userId).cafeId(cafeId).build());
        return true;
    }
}
