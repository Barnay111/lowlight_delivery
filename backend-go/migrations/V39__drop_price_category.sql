-- The "₸₸" price tier is no longer shown anywhere in the apps; drop the column.
ALTER TABLE restaurants DROP COLUMN IF EXISTS price_category;
