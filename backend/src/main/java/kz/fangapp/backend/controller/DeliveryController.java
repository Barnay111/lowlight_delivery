package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.UUID;
import kz.fangapp.backend.dto.delivery.DeliveryQuoteRequest;
import kz.fangapp.backend.dto.delivery.DeliveryQuoteResponse;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.service.DeliveryPricingService;
import org.springframework.web.bind.annotation.*;

/** Public delivery price quote for the cart (no sign-in needed, like the catalog). */
@RestController
@RequestMapping("/api/v1/delivery")
public class DeliveryController {

    private final DeliveryPricingService pricing;
    private final RestaurantRepository restaurantRepository;

    public DeliveryController(DeliveryPricingService pricing, RestaurantRepository restaurantRepository) {
        this.pricing = pricing;
        this.restaurantRepository = restaurantRepository;
    }

    @PostMapping("/quote")
    public DeliveryQuoteResponse quote(@Valid @RequestBody DeliveryQuoteRequest request) {
        UUID cafeId = UUID.fromString(request.cafeId());
        var restaurant = restaurantRepository.findById(cafeId)
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + cafeId));
        return DeliveryQuoteResponse.of(pricing.price(restaurant, request.itemsTotal(), request.latitude(), request.longitude()));
    }
}
