package kz.fangapp.backend.controller;

import java.util.UUID;
import kz.fangapp.backend.dto.restaurant.RestaurantDetailResponse;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.service.RestaurantService;
import java.util.List;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/restaurants")
public class RestaurantController {

    private final RestaurantService restaurantService;

    public RestaurantController(RestaurantService restaurantService) {
        this.restaurantService = restaurantService;
    }

    @GetMapping
    public List<RestaurantResponse> list(
        @RequestParam(required = false) String query,
        @RequestParam(required = false) String city,
        /** One of the fixed cuisine-filter chips (Бургеры/Пицца/Суши/...) — see
         * Restaurant.cuisineTags. */
        @RequestParam(required = false) String tag,
        /** "rating_desc" (default) or "rating_asc". */
        @RequestParam(required = false) String sort
    ) {
        boolean noFilters = isBlank(query) && isBlank(city) && isBlank(tag) && isBlank(sort);
        if (noFilters) {
            return restaurantService.fetchTop();
        }
        return restaurantService.search(query, city, tag, sort);
    }

    @GetMapping("/{id}")
    public RestaurantDetailResponse detail(@PathVariable UUID id) {
        return restaurantService.fetchDetail(id);
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }
}
