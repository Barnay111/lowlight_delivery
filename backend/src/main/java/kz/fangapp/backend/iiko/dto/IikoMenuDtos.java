package kz.fangapp.backend.iiko.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import java.math.BigDecimal;
import java.util.List;

public final class IikoMenuDtos {
    private IikoMenuDtos() {}

    public record NomenclatureRequest(
        String organizationId,
        Long startRevision
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record NomenclatureResponse(
        String correlationId,
        List<GroupDto> groups,
        List<ProductCategoryDto> productCategories,
        List<ProductDto> products,
        Long revision
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record GroupDto(
        String id,
        String name,
        String description,
        Integer order,
        String parentGroup,
        List<String> imageLinks,
        Boolean isDeleted
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record ProductCategoryDto(
        String id,
        String name,
        Boolean isDeleted
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record ProductDto(
        String id,
        String name,
        String description,
        BigDecimal price,
        String parentGroup,
        String productCategoryId,
        String type, // "dish", "good", "modifier"
        List<String> imageLinks,
        BigDecimal weight,
        Boolean isDeleted
    ) {}
}
