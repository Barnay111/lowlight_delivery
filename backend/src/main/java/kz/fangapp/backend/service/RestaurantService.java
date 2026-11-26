package kz.fangapp.backend.service;

import java.math.BigDecimal;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.domain.WorkingHours;
import kz.fangapp.backend.dto.menu.WorkingHoursResponse;
import kz.fangapp.backend.dto.restaurant.RestaurantDetailResponse;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.mapper.CategoryMapper;
import kz.fangapp.backend.mapper.MenuItemMapper;
import kz.fangapp.backend.mapper.RestaurantMapper;
import kz.fangapp.backend.mapper.WorkingHoursMapper;
import kz.fangapp.backend.repository.CategoryRepository;
import kz.fangapp.backend.repository.MenuItemRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.repository.WorkingHoursRepository;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.stereotype.Service;

@Service
public class RestaurantService {

    private final RestaurantRepository restaurantRepository;
    private final CategoryRepository categoryRepository;
    private final MenuItemRepository menuItemRepository;
    private final WorkingHoursRepository workingHoursRepository;
    private final RestaurantMapper restaurantMapper;
    private final CategoryMapper categoryMapper;
    private final MenuItemMapper menuItemMapper;
    private final WorkingHoursMapper workingHoursMapper;

    public RestaurantService(
        RestaurantRepository restaurantRepository,
        CategoryRepository categoryRepository,
        MenuItemRepository menuItemRepository,
        WorkingHoursRepository workingHoursRepository,
        RestaurantMapper restaurantMapper,
        CategoryMapper categoryMapper,
        MenuItemMapper menuItemMapper,
        WorkingHoursMapper workingHoursMapper
    ) {
        this.restaurantRepository = restaurantRepository;
        this.categoryRepository = categoryRepository;
        this.menuItemRepository = menuItemRepository;
        this.workingHoursRepository = workingHoursRepository;
        this.restaurantMapper = restaurantMapper;
        this.categoryMapper = categoryMapper;
        this.menuItemMapper = menuItemMapper;
        this.workingHoursMapper = workingHoursMapper;
    }

    @Cacheable(cacheNames = "restaurants:top")
    public List<RestaurantResponse> fetchTop() {
        return withWorkingHours(restaurantRepository.findByStatusOrderByRatingDesc("open"));
    }

    /**
     * @param tag one of the fixed cuisine-filter chips (Бургеры/Пицца/...), or blank for none.
     * @param sort "rating_asc" reverses the repository's default rating-desc order; anything
     *             else (including null) keeps it.
     */
    public List<RestaurantResponse> search(String query, String city, String tag, String sort) {
        List<RestaurantResponse> responses = withWorkingHours(restaurantRepository.search(query, city, tag));
        if ("rating_asc".equals(sort)) {
            responses = responses.stream()
                .sorted(Comparator.comparing(r -> r.rating() == null ? BigDecimal.ZERO : r.rating()))
                .toList();
        }
        return responses;
    }

    @Cacheable(cacheNames = "restaurants:detail", key = "#id")
    public RestaurantDetailResponse fetchDetail(UUID id) {
        Restaurant restaurant = restaurantRepository.findById(id)
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + id));

        List<Restaurant> siblings = restaurant.getOwnerId() == null
            ? List.of()
            : restaurantRepository.findByOwnerIdAndStatusAndIdNot(restaurant.getOwnerId(), "open", id);

        return new RestaurantDetailResponse(
            restaurantMapper.toResponse(restaurant),
            categoryRepository.findByCafeIdAndActiveTrueOrderBySortOrderAsc(id).stream().map(categoryMapper::toResponse).toList(),
            menuItemRepository.findByCafeIdOrderBySortOrderAsc(id).stream().map(menuItemMapper::toResponse).toList(),
            workingHoursRepository.findByCafeId(id).stream().map(workingHoursMapper::toResponse).toList(),
            siblings.stream().map(restaurantMapper::toResponse).toList()
        );
    }

    public List<RestaurantResponse> fetchByIds(List<UUID> ids) {
        return withWorkingHours(restaurantRepository.findByIdIn(ids));
    }

    /** One batched query for all N restaurants' hours instead of N — this list only
     * ever holds a handful of rows (list/search results), so this stays cheap. */
    private List<RestaurantResponse> withWorkingHours(List<Restaurant> restaurants) {
        if (restaurants.isEmpty()) return List.of();
        List<UUID> ids = restaurants.stream().map(Restaurant::getId).toList();
        Map<UUID, List<WorkingHours>> hoursByCafe = workingHoursRepository.findByCafeIdIn(ids).stream()
            .collect(Collectors.groupingBy(WorkingHours::getCafeId));
        return restaurants.stream()
            .map(r -> restaurantMapper.toResponse(
                r,
                hoursByCafe.getOrDefault(r.getId(), List.of()).stream().map(workingHoursMapper::toResponse).toList()))
            .toList();
    }
}
