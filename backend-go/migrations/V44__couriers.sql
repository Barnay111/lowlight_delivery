-- V44: couriers. A courier is a client with role 'courier'; the team creates these accounts.
-- Orders get the courier who took them, the delivery timestamps and the platform commission
-- kept from the delivery fee (10% by default, lowlight.courier.commission-percent).

alter table orders add column courier_id uuid references clients(id);
alter table orders add column courier_assigned_at timestamptz;
alter table orders add column picked_up_at timestamptz;
alter table orders add column delivered_at timestamptz;
alter table orders add column courier_commission numeric(10, 2);

create index idx_orders_courier on orders(courier_id);
create index idx_orders_unassigned_delivery on orders(status) where courier_id is null and order_type = 'delivery';

create table courier_profiles (
    client_id uuid primary key references clients(id) on delete cascade,
    on_shift boolean not null default false,
    latitude numeric(9, 6),
    longitude numeric(9, 6),
    location_updated_at timestamptz,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);
