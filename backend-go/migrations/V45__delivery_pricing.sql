-- Delivery priced like the big aggregators: distance tariff, cheaper for bigger baskets,
-- a small-basket surcharge and a demand multiplier. The courier is paid from a separate,
-- distance-based courier fee so a discounted (or free) delivery never cuts the courier's pay.
alter table orders
    add column delivery_latitude    numeric(9, 6),
    add column delivery_longitude   numeric(9, 6),
    add column delivery_distance_km numeric(6, 2),
    add column small_order_fee      numeric(10, 2) not null default 0,
    add column surge_multiplier     numeric(4, 2)  not null default 1,
    add column courier_fee          numeric(10, 2);

-- Orders made before this change paid the courier from the delivery fee.
update orders set courier_fee = delivery_fee where order_type = 'delivery';
