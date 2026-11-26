package kz.fangapp.backend.service;

import java.util.List;
import kz.fangapp.backend.dto.menu.CategoryResponse;
import kz.fangapp.backend.dto.menu.MenuItemResponse;
import kz.fangapp.backend.mapper.CategoryMapper;
import kz.fangapp.backend.mapper.MenuItemMapper;
import kz.fangapp.backend.repository.CategoryRepository;
import kz.fangapp.backend.repository.MenuItemRepository;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.data.domain.Limit;
import org.springframework.stereotype.Service;

@Service
public class MenuService {

    private final CategoryRepository categoryRepository;
    private final MenuItemRepository menuItemRepository;
    private final CategoryMapper categoryMapper;
    private final MenuItemMapper menuItemMapper;

    public MenuService(
        CategoryRepository categoryRepository,
        MenuItemRepository menuItemRepository,
        CategoryMapper categoryMapper,
        MenuItemMapper menuItemMapper
    ) {
        this.categoryRepository = categoryRepository;
        this.menuItemRepository = menuItemRepository;
        this.categoryMapper = categoryMapper;
        this.menuItemMapper = menuItemMapper;
    }

    @Cacheable(cacheNames = "categories:global")
    public List<CategoryResponse> fetchGlobalCategories() {
        return categoryRepository.findByCafeIdIsNullAndActiveTrueOrderBySortOrderAsc().stream()
            .map(categoryMapper::toResponse)
            .toList();
    }

    @Cacheable(cacheNames = "menu-items:popular")
    public List<MenuItemResponse> fetchPopularItems() {
        return menuItemRepository.findByAvailableTrueAndStopListFalseOrderByCreatedAtDesc(Limit.of(10)).stream()
            .map(menuItemMapper::toResponse)
            .toList();
    }
}
