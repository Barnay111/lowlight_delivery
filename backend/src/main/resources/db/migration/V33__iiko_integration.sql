-- Migration V33: Add iiko integration support to restaurants, menu_items, and orders

-- 1. Restaurant-level iiko settings
ALTER TABLE restaurants
    ADD COLUMN IF NOT EXISTS iiko_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS iiko_api_login VARCHAR(255),
    ADD COLUMN IF NOT EXISTS iiko_organization_id VARCHAR(100),
    ADD COLUMN IF NOT EXISTS iiko_terminal_group_id VARCHAR(100),
    ADD COLUMN IF NOT EXISTS iiko_delivery_order_type_id VARCHAR(100),
    ADD COLUMN IF NOT EXISTS iiko_pickup_order_type_id VARCHAR(100),
    ADD COLUMN IF NOT EXISTS iiko_cash_payment_type_id VARCHAR(100),
    ADD COLUMN IF NOT EXISTS iiko_card_payment_type_id VARCHAR(100);

-- 2. Menu items iiko external product ID mapping
ALTER TABLE menu_items
    ADD COLUMN IF NOT EXISTS iiko_item_id VARCHAR(100);

CREATE INDEX IF NOT EXISTS idx_menu_items_iiko_item_id ON menu_items (iiko_item_id);

-- 3. Orders iiko tracking
ALTER TABLE orders
    ADD COLUMN IF NOT EXISTS iiko_order_id VARCHAR(100),
    ADD COLUMN IF NOT EXISTS iiko_correlation_id VARCHAR(100),
    ADD COLUMN IF NOT EXISTS iiko_status VARCHAR(50) NOT NULL DEFAULT 'NONE',
    ADD COLUMN IF NOT EXISTS iiko_error_message TEXT;

CREATE INDEX IF NOT EXISTS idx_orders_iiko_correlation_id ON orders (iiko_correlation_id);
