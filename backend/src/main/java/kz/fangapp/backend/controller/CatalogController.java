package kz.fangapp.backend.controller;

import kz.fangapp.backend.dto.catalog.CatalogResponse;
import kz.fangapp.backend.service.CatalogService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Public catalog for the iOS/Android apps (venues, menus, home categories). */
@RestController
@RequestMapping("/api/v1/catalog")
public class CatalogController {

    private final CatalogService catalogService;

    public CatalogController(CatalogService catalogService) {
        this.catalogService = catalogService;
    }

    @GetMapping
    public CatalogResponse catalog() {
        return catalogService.fetchCatalog();
    }
}
