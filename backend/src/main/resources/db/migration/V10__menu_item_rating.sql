-- Per-item "👍 X% (N)" social-proof line on the grid card — nullable since most items
-- carry no review data yet; the client already treats a null rating as "don't show it".
ALTER TABLE menu_items ADD COLUMN rating_percentage smallint CHECK (rating_percentage BETWEEN 0 AND 100);
ALTER TABLE menu_items ADD COLUMN reviews_count integer;
