package kz.fangapp.backend.service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.repository.CourierProfileRepository;
import kz.fangapp.backend.repository.OrderRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * Delivery price, aggregator style:
 * <ol>
 *   <li><b>Distance</b>: base fare for the first km, then a price per km (road distance ≈ straight line × 1.3).</li>
 *   <li><b>Basket ladder</b>: the bigger the order, the cheaper the delivery —
 *       full price below half the venue's free-delivery threshold, half price up to it, free from it.</li>
 *   <li><b>Small basket</b>: a fixed surcharge below a minimum basket.</li>
 *   <li><b>Demand</b>: when many orders wait for few couriers on shift, delivery costs more.</li>
 * </ol>
 * The courier is paid the full distance price × demand regardless of the basket discount, so a cheap or free
 * delivery for the client never cuts the courier's pay; the platform covers the difference.
 */
@Service
public class DeliveryPricingService {

    public record Step(BigDecimal fromAmount, BigDecimal fee) {}

    public record Price(
        boolean outOfZone,
        BigDecimal distanceKm,
        boolean distanceEstimated,
        /** What the client pays for delivery. */
        BigDecimal fee,
        /** Distance price × demand, before the basket discount. */
        BigDecimal fullFee,
        BigDecimal smallOrderFee,
        BigDecimal smallOrderThreshold,
        BigDecimal surgeMultiplier,
        String surgeLabel,
        List<Step> steps,
        /** Next cheaper step: add this much to the basket to pay {@code nextStepFee}; null at the cheapest step. */
        BigDecimal addForNextStep,
        BigDecimal nextStepFee,
        /** Courier's pay before commission. */
        BigDecimal courierFee
    ) {}

    private static final BigDecimal TEN = BigDecimal.TEN;

    private final OrderRepository orderRepository;
    private final CourierProfileRepository courierProfileRepository;

    @Value("${lowlight.delivery.base-fare:490}") private BigDecimal baseFare;
    @Value("${lowlight.delivery.included-km:2}") private double includedKm;
    @Value("${lowlight.delivery.price-per-km:100}") private BigDecimal pricePerKm;
    @Value("${lowlight.delivery.max-km:25}") private double maxKm;
    @Value("${lowlight.delivery.road-factor:1.3}") private double roadFactor;
    /** Used when the client's point is unknown (address typed without a map point). */
    @Value("${lowlight.delivery.default-km:3}") private double defaultKm;
    @Value("${lowlight.delivery.free-threshold:10000}") private BigDecimal defaultFreeThreshold;
    @Value("${lowlight.delivery.small-order-threshold:2000}") private BigDecimal smallOrderThreshold;
    @Value("${lowlight.delivery.small-order-fee:200}") private BigDecimal smallOrderFee;

    public DeliveryPricingService(OrderRepository orderRepository, CourierProfileRepository courierProfileRepository) {
        this.orderRepository = orderRepository;
        this.courierProfileRepository = courierProfileRepository;
    }

    public Price price(Restaurant restaurant, BigDecimal itemsTotal, Double latitude, Double longitude) {
        BigDecimal basket = itemsTotal == null ? BigDecimal.ZERO : itemsTotal;

        Double km = distanceKm(restaurant, latitude, longitude);
        boolean estimated = km == null;
        double distance = estimated ? defaultKm : km;
        BigDecimal distanceKm = BigDecimal.valueOf(distance).setScale(1, RoundingMode.HALF_UP);
        if (distance > maxKm) {
            return new Price(true, distanceKm, estimated, null, null, BigDecimal.ZERO, smallOrderThreshold,
                BigDecimal.ONE, null, List.of(), null, null, null);
        }

        BigDecimal distanceFee = roundUp(baseFare.add(pricePerKm.multiply(BigDecimal.valueOf(Math.max(0, distance - includedKm)))));
        BigDecimal surge = surgeMultiplier();
        BigDecimal fullFee = roundUp(distanceFee.multiply(surge));

        // Basket ladder: [0, T/2) full, [T/2, T) half, T+ free. T = 0 means the venue always delivers free.
        BigDecimal threshold = restaurant.getFreeDeliveryThreshold() != null ? restaurant.getFreeDeliveryThreshold() : defaultFreeThreshold;
        List<Step> steps = new ArrayList<>();
        if (threshold.signum() <= 0) {
            steps.add(new Step(BigDecimal.ZERO, BigDecimal.ZERO));
        } else {
            steps.add(new Step(BigDecimal.ZERO, fullFee));
            steps.add(new Step(roundUp(threshold.divide(BigDecimal.TWO)), roundUp(fullFee.divide(BigDecimal.TWO))));
            steps.add(new Step(threshold, BigDecimal.ZERO));
        }
        int current = 0;
        for (int i = 0; i < steps.size(); i++) {
            if (basket.compareTo(steps.get(i).fromAmount()) >= 0) current = i;
        }
        Step next = current + 1 < steps.size() ? steps.get(current + 1) : null;

        BigDecimal small = basket.compareTo(smallOrderThreshold) < 0 ? smallOrderFee : BigDecimal.ZERO;
        return new Price(false, distanceKm, estimated, steps.get(current).fee(), fullFee, small, smallOrderThreshold,
            surge, surgeLabel(surge), steps,
            next == null ? null : next.fromAmount().subtract(basket), next == null ? null : next.fee(),
            fullFee);
    }

    /** Orders waiting for a courier per courier on shift → 1, 1.25 or 1.5. */
    BigDecimal surgeMultiplier() {
        long waiting = orderRepository.countWaitingForCourier(Instant.now().minus(Duration.ofHours(2)));
        long couriers = courierProfileRepository.countByOnShiftTrue();
        double ratio = (double) waiting / Math.max(1, couriers);
        if (ratio >= 3) return new BigDecimal("1.50");
        if (ratio >= 1.5) return new BigDecimal("1.25");
        return BigDecimal.ONE;
    }

    private static String surgeLabel(BigDecimal surge) {
        if (surge.compareTo(new BigDecimal("1.5")) >= 0) return "Очень высокий спрос";
        if (surge.compareTo(BigDecimal.ONE) > 0) return "Повышенный спрос";
        return null;
    }

    private Double distanceKm(Restaurant r, Double lat, Double lng) {
        if (lat == null || lng == null || r.getLatitude() == null || r.getLongitude() == null) return null;
        double lat1 = Math.toRadians(r.getLatitude().doubleValue()), lat2 = Math.toRadians(lat);
        double dLat = lat2 - lat1, dLng = Math.toRadians(lng - r.getLongitude().doubleValue());
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2) + Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
        return 6371.0 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)) * roadFactor;
    }

    /** Up to the next 10 ₸. */
    private static BigDecimal roundUp(BigDecimal v) {
        return v.divide(TEN, 0, RoundingMode.CEILING).multiply(TEN);
    }
}
