-- Start every catalog venue on a default bonus program, so each venue has one from day one.
-- These are only starting rules: each venue changes or switches off its own program through
-- PUT /api/v1/staff/loyalty/program, and this migration never touches a program that already exists.
--
--   5%   of the food total is credited after delivery
--   30%  of the food total at most can be paid with bonuses
--   180  days without an order at the venue and the balance burns

INSERT INTO loyalty_programs (restaurant_id, enabled, accrual_percent, max_redeem_percent, inactivity_expiry_days)
SELECT id, TRUE, 5, 30, 180
FROM restaurants
WHERE app_key IS NOT NULL
ON CONFLICT (restaurant_id) DO NOTHING;
