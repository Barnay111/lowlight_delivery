-- Central Coffee had no working_hours (unlike the V9-seeded restaurants), so it showed
-- as permanently "closed" in the app. Every day, 09:00-22:00, matching the V9 pattern.
INSERT INTO working_hours (cafe_id, day_of_week, open_time, close_time, is_day_off)
SELECT r.id, day, '09:00', '22:00', false
FROM restaurants r
CROSS JOIN generate_series(0, 6) AS day
WHERE r.slug = 'central-coffee';
