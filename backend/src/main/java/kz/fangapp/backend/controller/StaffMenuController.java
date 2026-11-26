package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.dto.menu.CategoryResponse;
import kz.fangapp.backend.dto.menu.MenuItemResponse;
import kz.fangapp.backend.dto.menu.WorkingHoursResponse;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import kz.fangapp.backend.dto.staff.CategoryUpsertRequest;
import kz.fangapp.backend.dto.staff.MenuItemUpsertRequest;
import kz.fangapp.backend.dto.staff.SetOpenRequest;
import kz.fangapp.backend.dto.staff.WorkingHoursEntry;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.StaffMenuService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/staff")
public class StaffMenuController {

    private final StaffMenuService staffMenuService;

    public StaffMenuController(StaffMenuService staffMenuService) {
        this.staffMenuService = staffMenuService;
    }

    @GetMapping("/restaurant")
    public RestaurantResponse restaurant(@AuthenticationPrincipal AuthenticatedUser user) {
        return staffMenuService.getMyRestaurant(user.id());
    }

    @PatchMapping("/restaurant/open")
    public RestaurantResponse setOpen(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody SetOpenRequest request) {
        return staffMenuService.setOpen(user.id(), request.open());
    }

    @GetMapping("/menu-items")
    public List<MenuItemResponse> listMenuItems(@AuthenticationPrincipal AuthenticatedUser user) {
        return staffMenuService.listMenuItems(user.id());
    }

    @PostMapping("/menu-items")
    @ResponseStatus(HttpStatus.CREATED)
    public MenuItemResponse createMenuItem(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody MenuItemUpsertRequest request) {
        return staffMenuService.createMenuItem(user.id(), request);
    }

    @PutMapping("/menu-items/{id}")
    public MenuItemResponse updateMenuItem(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id, @Valid @RequestBody MenuItemUpsertRequest request) {
        return staffMenuService.updateMenuItem(user.id(), id, request);
    }

    @DeleteMapping("/menu-items/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteMenuItem(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        staffMenuService.deleteMenuItem(user.id(), id);
    }

    @GetMapping("/categories")
    public List<CategoryResponse> listCategories(@AuthenticationPrincipal AuthenticatedUser user) {
        return staffMenuService.listCategories(user.id());
    }

    @PostMapping("/categories")
    @ResponseStatus(HttpStatus.CREATED)
    public CategoryResponse createCategory(@AuthenticationPrincipal AuthenticatedUser user, @Valid @RequestBody CategoryUpsertRequest request) {
        return staffMenuService.createCategory(user.id(), request);
    }

    @PutMapping("/categories/{id}")
    public CategoryResponse updateCategory(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id, @Valid @RequestBody CategoryUpsertRequest request) {
        return staffMenuService.updateCategory(user.id(), id, request);
    }

    @DeleteMapping("/categories/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteCategory(@AuthenticationPrincipal AuthenticatedUser user, @PathVariable UUID id) {
        staffMenuService.deleteCategory(user.id(), id);
    }

    @GetMapping("/working-hours")
    public List<WorkingHoursResponse> getWorkingHours(@AuthenticationPrincipal AuthenticatedUser user) {
        return staffMenuService.getWorkingHours(user.id());
    }

    @PutMapping("/working-hours")
    public List<WorkingHoursResponse> setWorkingHours(@AuthenticationPrincipal AuthenticatedUser user, @RequestBody List<WorkingHoursEntry> entries) {
        return staffMenuService.setWorkingHours(user.id(), entries);
    }
}
