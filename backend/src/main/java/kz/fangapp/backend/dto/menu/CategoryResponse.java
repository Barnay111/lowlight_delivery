package kz.fangapp.backend.dto.menu;

public record CategoryResponse(
    String id,
    String cafeId,
    String nameKk,
    String nameRu,
    String nameEn,
    String iconUrl,
    Integer sortOrder,
    boolean homeVisible
) {}
