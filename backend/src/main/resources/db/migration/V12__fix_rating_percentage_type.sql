-- V10 used smallint, but the MenuItem entity maps rating_percentage as a Java Integer
-- (Hibernate's validate-mode schema check requires an exact int4 match) — widen it
-- instead of editing V10, which Flyway has already applied and checksummed.
ALTER TABLE menu_items ALTER COLUMN rating_percentage TYPE integer;
