package kz.fangapp.backend.iiko.service;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import kz.fangapp.backend.domain.Category;
import kz.fangapp.backend.domain.MenuItem;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.exception.BadRequestException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.iiko.client.IikoClient;
import kz.fangapp.backend.iiko.dto.IikoMenuDtos.*;
import kz.fangapp.backend.repository.CategoryRepository;
import kz.fangapp.backend.repository.MenuItemRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

@Service
public class IikoMenuSyncService {

    private static final Logger log = LoggerFactory.getLogger(IikoMenuSyncService.class);

    private final RestaurantRepository restaurantRepository;
    private final CategoryRepository categoryRepository;
    private final MenuItemRepository menuItemRepository;
    private final IikoClient iikoClient;

    public IikoMenuSyncService(
        RestaurantRepository restaurantRepository,
        CategoryRepository categoryRepository,
        MenuItemRepository menuItemRepository,
        IikoClient iikoClient
    ) {
        this.restaurantRepository = restaurantRepository;
        this.categoryRepository = categoryRepository;
        this.menuItemRepository = menuItemRepository;
        this.iikoClient = iikoClient;
    }

    public record MenuSyncResult(
        int categoriesCreated,
        int itemsImported,
        int itemsUpdated
    ) {}

    /**
     * Imports or syncs dishes and categories from iiko into the restaurant's catalog in Fang.
     */
    @Transactional
    public MenuSyncResult syncMenuFromIiko(UUID cafeId) {
        Restaurant restaurant = restaurantRepository.findById(cafeId)
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + cafeId));

        if (!StringUtils.hasText(restaurant.getIikoOrganizationId())) {
            throw new BadRequestException("Restaurant does not have an iiko organizationId configured");
        }

        NomenclatureResponse nomenclature = iikoClient.getNomenclature(
            restaurant.getIikoApiLogin(),
            restaurant.getIikoOrganizationId()
        );

        if (nomenclature == null || nomenclature.products() == null) {
            return new MenuSyncResult(0, 0, 0);
        }

        // 1. Map existing categories by name
        List<Category> existingCategories = categoryRepository.findByCafeIdOrderBySortOrderAsc(cafeId);
        Map<String, Category> categoriesByName = existingCategories.stream()
            .filter(c -> c.getNameRu() != null)
            .collect(Collectors.toMap(c -> c.getNameRu().trim().toLowerCase(), c -> c, (a, b) -> a));

        int categoriesCreated = 0;
        // Group dictionary from iiko (id -> group name)
        Map<String, String> groupNames = nomenclature.groups() != null
            ? nomenclature.groups().stream().collect(Collectors.toMap(GroupDto::id, GroupDto::name, (a, b) -> a))
            : Map.of();

        // 2. Fetch existing menu items for the cafe
        List<MenuItem> existingItems = menuItemRepository.findByCafeIdOrderBySortOrderAsc(cafeId);
        Map<String, MenuItem> itemsByIikoId = existingItems.stream()
            .filter(i -> StringUtils.hasText(i.getIikoItemId()))
            .collect(Collectors.toMap(MenuItem::getIikoItemId, i -> i, (a, b) -> a));

        Map<String, MenuItem> itemsByName = existingItems.stream()
            .filter(i -> StringUtils.hasText(i.getNameRu()))
            .collect(Collectors.toMap(i -> i.getNameRu().trim().toLowerCase(), i -> i, (a, b) -> a));

        int itemsImported = 0;
        int itemsUpdated = 0;

        for (ProductDto product : nomenclature.products()) {
            if (Boolean.TRUE.equals(product.isDeleted())) {
                continue;
            }
            // Skip non-dish modifier types if needed
            if (product.type() != null && "modifier".equalsIgnoreCase(product.type())) {
                continue;
            }

            // Find or create category
            UUID categoryId = null;
            if (StringUtils.hasText(product.parentGroup()) && groupNames.containsKey(product.parentGroup())) {
                String groupName = groupNames.get(product.parentGroup());
                String key = groupName.trim().toLowerCase();
                Category cat = categoriesByName.get(key);
                if (cat == null) {
                    cat = Category.builder()
                        .cafeId(cafeId)
                        .nameRu(groupName)
                        .nameKk(groupName)
                        .nameEn(groupName)
                        .sortOrder(categoriesByName.size())
                        .build();
                    categoryRepository.save(cat);
                    categoriesByName.put(key, cat);
                    categoriesCreated++;
                }
                categoryId = cat.getId();
            }

            // Check if item already exists by iikoItemId or by Name
            MenuItem item = itemsByIikoId.get(product.id());
            if (item == null && StringUtils.hasText(product.name())) {
                item = itemsByName.get(product.name().trim().toLowerCase());
            }

            BigDecimal price = product.price() != null ? product.price() : BigDecimal.ZERO;
            String imageUrl = (product.imageLinks() != null && !product.imageLinks().isEmpty())
                ? product.imageLinks().get(0)
                : null;

            if (item != null) {
                // Update item
                item.setIikoItemId(product.id());
                item.setPrice(price);
                if (categoryId != null && item.getCategoryId() == null) {
                    item.setCategoryId(categoryId);
                }
                menuItemRepository.save(item);
                itemsUpdated++;
            } else {
                // Create new item
                MenuItem newItem = MenuItem.builder()
                    .cafeId(cafeId)
                    .categoryId(categoryId)
                    .iikoItemId(product.id())
                    .nameRu(product.name())
                    .nameKk(product.name())
                    .nameEn(product.name())
                    .descriptionRu(product.description())
                    .descriptionKk(product.description())
                    .descriptionEn(product.description())
                    .price(price)
                    .imageUrl(imageUrl)
                    .available(true)
                    .stopList(false)
                    .preparationTime(15)
                    .build();
                menuItemRepository.save(newItem);
                itemsImported++;
            }
        }

        log.info("Finished iiko menu sync for cafe {}: created {} categories, imported {} items, updated {} items",
            cafeId, categoriesCreated, itemsImported, itemsUpdated);

        return new MenuSyncResult(categoriesCreated, itemsImported, itemsUpdated);
    }
}
