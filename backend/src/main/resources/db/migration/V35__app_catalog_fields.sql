-- Fields the mobile apps need so the whole catalog (venues, menus, categories) lives in the
-- database instead of being hard-coded in the iOS/Android clients.

-- Venues shown in the apps carry a stable app_key ("rest_bk"); the apps use it as the venue id.
ALTER TABLE restaurants
    ADD COLUMN app_key                 VARCHAR(64) UNIQUE,
    ADD COLUMN reviews_count           INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN price_category          VARCHAR(8),
    ADD COLUMN cuisine_kk              VARCHAR(255),
    ADD COLUMN cuisine_ru              VARCHAR(255),
    ADD COLUMN cuisine_en              VARCHAR(255),
    ADD COLUMN free_delivery_threshold NUMERIC(10, 2),
    ADD COLUMN app_tags                TEXT[] NOT NULL DEFAULT '{}',
    ADD COLUMN sort_order              INTEGER NOT NULL DEFAULT 0;

-- Global food categories on the home screen ("cat_burger"); per-venue rows stay menu sections.
ALTER TABLE categories
    ADD COLUMN catalog_key VARCHAR(32) UNIQUE,
    ADD COLUMN emoji       VARCHAR(16);

ALTER TABLE menu_items
    ADD COLUMN weight          VARCHAR(32),          -- portion as printed on the menu: "547 г", "500 мл"
    ADD COLUMN rating          NUMERIC(2, 1),
    ADD COLUMN category_key    VARCHAR(32),          -- global category for home filtering / personalization
    ADD COLUMN options_enabled BOOLEAN NOT NULL DEFAULT FALSE; -- app-side personalization options apply

CREATE INDEX idx_restaurants_app_key ON restaurants (app_key) WHERE app_key IS NOT NULL;
