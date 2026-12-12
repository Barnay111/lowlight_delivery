package service

import (
	"context"
	"math"
	"time"

	"github.com/shopspring/decimal"

	"lowlight/backend/internal/db"
	"lowlight/backend/internal/store"
)

// Delivery price, aggregator style:
//  1. Distance: base fare for the first km, then a price per km (road ≈ straight line × 1.3).
//  2. Basket ladder: full price below half the venue's free-delivery threshold, half price up
//     to it, free from it.
//  3. Small basket: a fixed surcharge below a minimum basket.
//  4. Demand: when many orders wait for few couriers on shift, delivery costs more.
//
// The courier is paid the full distance price × demand regardless of the basket discount.

type PriceStep struct {
	FromAmount decimal.Decimal `json:"fromAmount"`
	Fee        decimal.Decimal `json:"fee"`
}

// DeliveryQuote is shown in the cart; the order is priced again the same way on creation.
type DeliveryQuote struct {
	OutOfZone           bool             `json:"outOfZone"`
	DistanceKm          decimal.Decimal  `json:"distanceKm"`
	DistanceEstimated   bool             `json:"distanceEstimated"`
	Fee                 *decimal.Decimal `json:"fee"`     // what the client pays for delivery
	FullFee             *decimal.Decimal `json:"fullFee"` // distance price × demand, before the basket discount
	SmallOrderFee       decimal.Decimal  `json:"smallOrderFee"`
	SmallOrderThreshold decimal.Decimal  `json:"smallOrderThreshold"`
	SurgeMultiplier     decimal.Decimal  `json:"surgeMultiplier"`
	SurgeLabel          *string          `json:"surgeLabel"`
	Steps               []PriceStep      `json:"steps"`
	AddForNextStep      *decimal.Decimal `json:"addForNextStep"` // add this much to reach the next cheaper step
	NextStepFee         *decimal.Decimal `json:"nextStepFee"`
	CourierFee          *decimal.Decimal `json:"-"` // courier's pay before commission
}

var ten = decimal.NewFromInt(10)

// roundUp rounds up to the next 10 ₸.
func roundUp(v decimal.Decimal) decimal.Decimal { return v.Div(ten).Ceil().Mul(ten) }

func (s *Service) price(ctx context.Context, q db.DBTX, r *store.Restaurant, itemsTotal *decimal.Decimal, lat, lng *float64) (*DeliveryQuote, error) {
	d := s.cfg.Delivery
	basket := decimal.Zero
	if itemsTotal != nil {
		basket = *itemsTotal
	}
	km, ok := distanceKm(r, lat, lng, d.RoadFactor)
	estimated := !ok
	if estimated {
		km = d.DefaultKm
	}
	distance := decimal.NewFromFloat(km).Round(1)
	if km > d.MaxKm {
		return &DeliveryQuote{OutOfZone: true, DistanceKm: distance, DistanceEstimated: estimated,
			SmallOrderFee: decimal.Zero, SmallOrderThreshold: d.SmallOrderThreshold, SurgeMultiplier: decimal.NewFromInt(1),
			Steps: []PriceStep{}}, nil
	}
	extraKm := decimal.NewFromFloat(math.Max(0, km-d.IncludedKm))
	distanceFee := roundUp(d.BaseFare.Add(d.PricePerKm.Mul(extraKm)))
	surge := decimal.NewFromInt(1) // no platform couriers, so no courier shortage to price in
	if !d.VenueCouriersOnly {
		var err error
		if surge, err = s.surgeMultiplier(ctx, q); err != nil {
			return nil, err
		}
	}
	fullFee := roundUp(distanceFee.Mul(surge))

	// [0, T/2) full, [T/2, T) half, T+ free. T = 0 means the venue always delivers free.
	threshold := d.FreeThreshold
	if r.FreeDeliveryThreshold != nil {
		threshold = *r.FreeDeliveryThreshold
	}
	if d.FreeForAll {
		threshold = decimal.Zero // the platform covers delivery; the courier still gets fullFee
	}
	two := decimal.NewFromInt(2)
	var steps []PriceStep
	if threshold.Sign() <= 0 {
		steps = []PriceStep{{FromAmount: decimal.Zero, Fee: decimal.Zero}}
	} else {
		steps = []PriceStep{
			{FromAmount: decimal.Zero, Fee: fullFee},
			{FromAmount: roundUp(threshold.Div(two)), Fee: roundUp(fullFee.Div(two))},
			{FromAmount: threshold, Fee: decimal.Zero},
		}
	}
	current := 0
	for i, step := range steps {
		if basket.GreaterThanOrEqual(step.FromAmount) {
			current = i
		}
	}
	small := decimal.Zero
	if !d.FreeForAll && basket.LessThan(d.SmallOrderThreshold) {
		small = d.SmallOrderFee
	}
	fee := steps[current].Fee
	quote := &DeliveryQuote{
		DistanceKm: distance, DistanceEstimated: estimated, Fee: &fee, FullFee: &fullFee,
		SmallOrderFee: small, SmallOrderThreshold: d.SmallOrderThreshold, SurgeMultiplier: surge,
		SurgeLabel: surgeLabel(surge), Steps: steps, CourierFee: &fullFee,
	}
	if current+1 < len(steps) {
		next := steps[current+1]
		add := next.FromAmount.Sub(basket)
		quote.AddForNextStep, quote.NextStepFee = &add, &next.Fee
	}
	return quote, nil
}

// surgeMultiplier: orders waiting for a courier per courier on shift → 1, 1.25 or 1.5.
func (s *Service) surgeMultiplier(ctx context.Context, q db.DBTX) (decimal.Decimal, error) {
	waiting, err := store.CountWaitingForCourier(ctx, q, time.Now().Add(-2*time.Hour))
	if err != nil {
		return decimal.Zero, err
	}
	couriers, err := store.CountCouriersOnShift(ctx, q)
	if err != nil {
		return decimal.Zero, err
	}
	ratio := float64(waiting) / float64(max(1, couriers))
	switch {
	case ratio >= 3:
		return decimal.RequireFromString("1.50"), nil
	case ratio >= 1.5:
		return decimal.RequireFromString("1.25"), nil
	default:
		return decimal.NewFromInt(1), nil
	}
}

func surgeLabel(surge decimal.Decimal) *string {
	var label string
	switch {
	case surge.GreaterThanOrEqual(decimal.RequireFromString("1.5")):
		label = "Очень высокий спрос"
	case surge.GreaterThan(decimal.NewFromInt(1)):
		label = "Повышенный спрос"
	default:
		return nil
	}
	return &label
}

// distanceKm is the haversine distance × road factor; false when a point is unknown.
func distanceKm(r *store.Restaurant, lat, lng *float64, roadFactor float64) (float64, bool) {
	if lat == nil || lng == nil || r.Latitude == nil || r.Longitude == nil {
		return 0, false
	}
	rLat, _ := r.Latitude.Float64()
	rLng, _ := r.Longitude.Float64()
	lat1, lat2 := rad(rLat), rad(*lat)
	dLat, dLng := lat2-lat1, rad(*lng-rLng)
	a := math.Sin(dLat/2)*math.Sin(dLat/2) + math.Cos(lat1)*math.Cos(lat2)*math.Sin(dLng/2)*math.Sin(dLng/2)
	return 6371.0 * 2 * math.Atan2(math.Sqrt(a), math.Sqrt(1-a)) * roadFactor, true
}

func rad(deg float64) float64 { return deg * math.Pi / 180 }

type DeliveryQuoteRequest struct {
	CafeID     string           `json:"cafeId"`
	ItemsTotal *decimal.Decimal `json:"itemsTotal"`
	Latitude   *float64         `json:"latitude"`
	Longitude  *float64         `json:"longitude"`
}

func (s *Service) Quote(ctx context.Context, cafeID string, req DeliveryQuoteRequest) (*DeliveryQuote, error) {
	id, err := parseID("cafeId", cafeID)
	if err != nil {
		return nil, err
	}
	r, err := store.GetRestaurant(ctx, s.pool, id)
	if err != nil {
		return nil, orNotFound(err, "Restaurant not found: %s", id)
	}
	return s.price(ctx, s.pool, r, req.ItemsTotal, req.Latitude, req.Longitude)
}
