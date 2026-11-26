package kz.fangapp.backend.dto.staff;

public record CategoryUpsertRequest(
    String nameKk,
    String nameRu,
    String nameEn,
    String iconUrl,
    Integer sortOrder
) {}
