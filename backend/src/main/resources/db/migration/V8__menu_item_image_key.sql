-- Dish photos moved to Cloudflare R2 (three WebP renditions per item). Rows store only
-- the object key ("dishes/<uuid>"); the public domain lives in config so the bucket can
-- move behind a CDN without a data migration.
-- image_url is kept for rows still pointing at the legacy /uploads or external URLs.
ALTER TABLE menu_items ADD COLUMN image_key TEXT;
ALTER TABLE restaurants ADD COLUMN image_key TEXT;
