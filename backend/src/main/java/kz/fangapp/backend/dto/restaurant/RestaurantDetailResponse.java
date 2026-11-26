package kz.fangapp.backend.dto.restaurant;

import java.util.List;
import kz.fangapp.backend.dto.menu.CategoryResponse;
import kz.fangapp.backend.dto.menu.MenuItemResponse;
import kz.fangapp.backend.dto.menu.WorkingHoursResponse;

public record RestaurantDetailResponse(
    RestaurantResponse restaurant,
    List<CategoryResponse> categories,
    List<MenuItemResponse> menuItems,
    List<WorkingHoursResponse> workingHours,
    List<RestaurantResponse> siblingBranches
) {}
