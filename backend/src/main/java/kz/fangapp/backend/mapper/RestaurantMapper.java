package kz.fangapp.backend.mapper;

import java.util.List;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.dto.menu.WorkingHoursResponse;
import kz.fangapp.backend.dto.restaurant.RestaurantResponse;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

@Mapper(componentModel = "spring")
public interface RestaurantMapper {

    @Mapping(target = "workingHours", source = "workingHours")
    RestaurantResponse toResponse(Restaurant restaurant, List<WorkingHoursResponse> workingHours);

    /** For call sites that don't have hours loaded (e.g. the nested restaurant inside
     * RestaurantDetailResponse, which carries its own top-level working-hours list). */
    default RestaurantResponse toResponse(Restaurant restaurant) {
        return toResponse(restaurant, List.of());
    }
}
