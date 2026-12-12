package kz.fangapp.backend.dto.delivery;

import java.math.BigDecimal;
import java.util.List;
import kz.fangapp.backend.service.DeliveryPricingService;

/** Delivery price shown in the cart before ordering; the order is priced again the same way on creation. */
public record DeliveryQuoteResponse(
    boolean outOfZone,
    BigDecimal distanceKm,
    boolean distanceEstimated,
    BigDecimal fee,
    BigDecimal fullFee,
    BigDecimal smallOrderFee,
    BigDecimal smallOrderThreshold,
    BigDecimal surgeMultiplier,
    String surgeLabel,
    List<DeliveryPricingService.Step> steps,
    BigDecimal addForNextStep,
    BigDecimal nextStepFee
) {
    public static DeliveryQuoteResponse of(DeliveryPricingService.Price p) {
        return new DeliveryQuoteResponse(p.outOfZone(), p.distanceKm(), p.distanceEstimated(), p.fee(), p.fullFee(),
            p.smallOrderFee(), p.smallOrderThreshold(), p.surgeMultiplier(), p.surgeLabel(), p.steps(),
            p.addForNextStep(), p.nextStepFee());
    }
}
