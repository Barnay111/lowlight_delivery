package kz.fangapp.backend.service;

import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.Category;
import kz.fangapp.backend.domain.MenuItem;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.domain.WorkingHours;
import kz.fangapp.backend.dto.menu.CategoryResponse;
import kz.fangapp.backend.dto.menu.MenuItemResponse;
import kz.fangapp.backend.dto.menu.WorkingHoursResponse;
import kz.fangapp.backend.dto.staff.CategoryUpsertRequest;
import kz.fangapp.backend.dto.staff.MenuItemUpsertRequest;
import kz.fangapp.backend.dto.staff.WorkingHoursEntry;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.mapper.CategoryMapper;
import kz.fangapp.backend.mapper.MenuItemMapper;
import kz.fangapp.backend.mapper.RestaurantMapper;
import kz.fangapp.backend.mapper.WorkingHoursMapper;
import kz.fangapp.backend.repository.CategoryRepository;
import kz.fangapp.backend.repository.MenuItemRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.repository.WorkingHoursRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Everything a restaurant owner needs to run their own listing without touching SQL
 * directly (previously the only way to add/edit a menu item or working hours was a
 * hand-written migration — see V2__seed_data.sql). Every mutation is scoped to the
 * caller's own restaurant via RestaurantRepository.findFirstByOwnerId.
 */
@Service
public class StaffMenuService {

    private final RestaurantRepository restaurantRepository;
    private final CategoryRepository categoryRepository;
    private final MenuItemRepository menuItemRepository;
    private final WorkingHoursRepository workingHoursRepository;
    private final CategoryMapper categoryMapper;
    private final MenuItemMapper menuItemMapper;
    private final WorkingHoursMapper workingHoursMapper;
    private final RestaurantMapper restaurantMapper;

    public StaffMenuService(
        RestaurantRepository restaurantRepository,
        CategoryRepository categoryRepository,
        MenuItemRepository menuItemRepository,
        WorkingHoursRepository workingHoursRepository,
        CategoryMapper categoryMapper,
        MenuItemMapper menuItemMapper,
        WorkingHoursMapper workingHoursMapper,
        RestaurantMapper restaurantMapper
    ) {
        this.restaurantRepository = restaurantRepository;
        this.categoryRepository = categoryRepository;
        this.menuItemRepository = menuItemRepository;
        this.workingHoursRepository = workingHoursRepository;
        this.categoryMapper = categoryMapper;
        this.menuItemMapper = menuItemMapper;
        this.workingHoursMapper = workingHoursMapper;
        this.restaurantMapper = restaurantMapper;
    }

    Restaurant myRestaurant(UUID ownerId) {
        return restaurantRepository.findFirstByOwnerId(ownerId)
            .orElseThrow(() -> new ForbiddenException("You don't manage any restaurant"));
    }

    @Transactional(readOnly = true)
    public RestaurantResponse getMyRestaurant(UUID ownerId) {
        return restaurantMapper.toResponse(myRestaurant(ownerId));
    }

    /** The "Ресторан ашық/жабық" shift toggle — gated on moderation, since a
     * pending/rejected restaurant should never be orderable regardless of this flag. */
    @Transactional
    public RestaurantResponse setOpen(UUID ownerId, boolean open) {
        Restaurant restaurant = myRestaurant(ownerId);
        if (!"approved".equals(restaurant.getModerationStatus())) {
            throw new kz.fangapp.backend.exception.ConflictException("Restaurant is not approved yet");
        }
        restaurant.setOpen(open);
        restaurant.setStatus(open ? "open" : "closed");
        restaurantRepository.save(restaurant);
        return restaurantMapper.toResponse(restaurant);
    }

    // --- Menu items -----------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<MenuItemResponse> listMenuItems(UUID ownerId) {
        Restaurant restaurant = myRestaurant(ownerId);
        return menuItemRepository.findByCafeIdOrderBySortOrderAsc(restaurant.getId()).stream()
            .map(menuItemMapper::toResponse)
            .toList();
    }

    @Transactional
    public MenuItemResponse createMenuItem(UUID ownerId, MenuItemUpsertRequest request) {
        Restaurant restaurant = myRestaurant(ownerId);
        MenuItem item = MenuItem.builder().cafeId(restaurant.getId()).price(request.price()).build();
        applyMenuItem(item, request);
        menuItemRepository.save(item);
        return menuItemMapper.toResponse(item);
    }

    @Transactional
    public MenuItemResponse updateMenuItem(UUID ownerId, UUID itemId, MenuItemUpsertRequest request) {
        Restaurant restaurant = myRestaurant(ownerId);
        MenuItem item = menuItemRepository.findById(itemId)
            .orElseThrow(() -> new NotFoundException("Menu item not found: " + itemId));
        if (!item.getCafeId().equals(restaurant.getId())) {
            throw new ForbiddenException("This menu item does not belong to your restaurant");
        }
        applyMenuItem(item, request);
        menuItemRepository.save(item);
        return menuItemMapper.toResponse(item);
    }

    @Transactional
    public void deleteMenuItem(UUID ownerId, UUID itemId) {
        Restaurant restaurant = myRestaurant(ownerId);
        MenuItem item = menuItemRepository.findById(itemId)
            .orElseThrow(() -> new NotFoundException("Menu item not found: " + itemId));
        if (!item.getCafeId().equals(restaurant.getId())) {
            throw new ForbiddenException("This menu item does not belong to your restaurant");
        }
        menuItemRepository.delete(item);
    }

    private void applyMenuItem(MenuItem item, MenuItemUpsertRequest request) {
        if (request.categoryId() != null && !request.categoryId().isBlank()) {
            item.setCategoryId(UUID.fromString(request.categoryId()));
        }
        item.setNameKk(request.nameKk());
        item.setNameRu(request.nameRu());
        item.setNameEn(request.nameEn());
        item.setDescriptionKk(request.descriptionKk());
        item.setDescriptionRu(request.descriptionRu());
        item.setDescriptionEn(request.descriptionEn());
        item.setImageUrl(request.imageUrl());
        item.setImageKey(request.imageKey());
        item.setPrice(request.price());
        item.setOriginalPrice(request.originalPrice());
        if (request.available() != null) item.setAvailable(request.available());
        if (request.popular() != null) item.setPopular(request.popular());
        if (request.stopList() != null) item.setStopList(request.stopList());
    }

    // --- Categories -------------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<CategoryResponse> listCategories(UUID ownerId) {
        Restaurant restaurant = myRestaurant(ownerId);
        return categoryRepository.findByCafeIdAndActiveTrueOrderBySortOrderAsc(restaurant.getId()).stream()
            .map(categoryMapper::toResponse)
            .toList();
    }

    @Transactional
    public CategoryResponse createCategory(UUID ownerId, CategoryUpsertRequest request) {
        Restaurant restaurant = myRestaurant(ownerId);
        Category category = Category.builder().cafeId(restaurant.getId()).build();
        applyCategory(category, request);
        categoryRepository.save(category);
        return categoryMapper.toResponse(category);
    }

    @Transactional
    public CategoryResponse updateCategory(UUID ownerId, UUID categoryId, CategoryUpsertRequest request) {
        Restaurant restaurant = myRestaurant(ownerId);
        Category category = categoryRepository.findById(categoryId)
            .orElseThrow(() -> new NotFoundException("Category not found: " + categoryId));
        if (category.getCafeId() == null || !category.getCafeId().equals(restaurant.getId())) {
            throw new ForbiddenException("This category does not belong to your restaurant");
        }
        applyCategory(category, request);
        categoryRepository.save(category);
        return categoryMapper.toResponse(category);
    }

    @Transactional
    public void deleteCategory(UUID ownerId, UUID categoryId) {
        Restaurant restaurant = myRestaurant(ownerId);
        Category category = categoryRepository.findById(categoryId)
            .orElseThrow(() -> new NotFoundException("Category not found: " + categoryId));
        if (category.getCafeId() == null || !category.getCafeId().equals(restaurant.getId())) {
            throw new ForbiddenException("This category does not belong to your restaurant");
        }
        categoryRepository.delete(category);
    }

    private void applyCategory(Category category, CategoryUpsertRequest request) {
        category.setNameKk(request.nameKk());
        category.setNameRu(request.nameRu());
        category.setNameEn(request.nameEn());
        category.setIconUrl(request.iconUrl());
        if (request.sortOrder() != null) category.setSortOrder(request.sortOrder());
        category.setActive(true);
    }

    // --- Working hours ------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<WorkingHoursResponse> getWorkingHours(UUID ownerId) {
        Restaurant restaurant = myRestaurant(ownerId);
        return workingHoursRepository.findByCafeId(restaurant.getId()).stream()
            .map(workingHoursMapper::toResponse)
            .toList();
    }

    @Transactional
    public List<WorkingHoursResponse> setWorkingHours(UUID ownerId, List<WorkingHoursEntry> entries) {
        Restaurant restaurant = myRestaurant(ownerId);
        List<WorkingHours> existing = workingHoursRepository.findByCafeId(restaurant.getId());

        for (WorkingHoursEntry entry : entries) {
            WorkingHours row = existing.stream()
                .filter(h -> h.getDayOfWeek() == entry.dayOfWeek())
                .findFirst()
                .orElseGet(() -> WorkingHours.builder().cafeId(restaurant.getId()).dayOfWeek(entry.dayOfWeek()).build());
            row.setOpenTime(entry.openTime());
            row.setCloseTime(entry.closeTime());
            row.setDayOff(entry.dayOff());
            workingHoursRepository.save(row);
        }

        return getWorkingHours(ownerId);
    }
}
