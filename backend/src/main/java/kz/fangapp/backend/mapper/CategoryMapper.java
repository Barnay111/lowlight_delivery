package kz.fangapp.backend.mapper;

import kz.fangapp.backend.domain.Category;
import kz.fangapp.backend.dto.menu.CategoryResponse;
import org.mapstruct.Mapper;

@Mapper(componentModel = "spring")
public interface CategoryMapper {
    CategoryResponse toResponse(Category category);
}
