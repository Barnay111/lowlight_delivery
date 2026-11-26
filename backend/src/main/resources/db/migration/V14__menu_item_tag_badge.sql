-- "ЖАҢА НОВИНКА" style marketing chip on the grid card's discount-badge counterpart —
-- mazir-ios/mazir-customer-android already carry an optional tagBadge field waiting
-- for this column (see MenuItem.swift / RestaurantModels.kt).
ALTER TABLE menu_items ADD COLUMN tag_badge varchar(64);
