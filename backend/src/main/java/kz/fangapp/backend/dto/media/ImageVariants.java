package kz.fangapp.backend.dto.media;

/**
 * The three renditions every dish photo is published as. Clients pick by usage:
 * small for cart/order rows, medium for the menu grid, large for the detail card.
 */
public record ImageVariants(String small, String medium, String large) {}
