package kz.fangapp.backend.controller;

import java.util.List;
import kz.fangapp.backend.dto.menu.CategoryResponse;
import kz.fangapp.backend.dto.menu.MenuItemResponse;
import kz.fangapp.backend.service.MenuService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
public class MenuController {

    private final MenuService menuService;

    public MenuController(MenuService menuService) {
        this.menuService = menuService;
    }

    @GetMapping("/categories")
    public List<CategoryResponse> globalCategories() {
        return menuService.fetchGlobalCategories();
    }

    @GetMapping("/menu-items/popular")
    public List<MenuItemResponse> popularItems() {
        return menuService.fetchPopularItems();
    }
}
