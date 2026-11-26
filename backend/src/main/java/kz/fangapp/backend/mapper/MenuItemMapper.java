package kz.fangapp.backend.mapper;

import kz.fangapp.backend.domain.MenuItem;
import kz.fangapp.backend.dto.menu.MenuItemResponse;
import kz.fangapp.backend.service.ImageUrlResolver;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;
import org.springframework.beans.factory.annotation.Autowired;

/**
 * Abstract rather than an interface so the R2 public-domain lookup can be injected —
 * the {@code image} field is derived from the stored key at read time, never persisted.
 */
@Mapper(componentModel = "spring")
public abstract class MenuItemMapper {

    @Autowired
    protected ImageUrlResolver imageUrlResolver;

    @Mapping(target = "image", expression = "java(imageUrlResolver.variants(menuItem.getImageKey()))")
    public abstract MenuItemResponse toResponse(MenuItem menuItem);
}
