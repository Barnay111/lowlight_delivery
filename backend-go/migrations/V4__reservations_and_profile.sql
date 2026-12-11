alter table clients add column notify_order_updates boolean not null default true;
alter table clients add column notify_promotions boolean not null default true;

create table restaurant_tables (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid not null references restaurants(id) on delete cascade,
    table_number varchar(32) not null,
    capacity integer not null default 2,
    is_active boolean not null default true
);

create index idx_restaurant_tables_cafe on restaurant_tables(cafe_id);

create table reservations (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid not null references restaurants(id),
    table_id uuid not null references restaurant_tables(id),
    user_id uuid not null references clients(id),
    customer_name varchar(255) not null,
    customer_phone varchar(64) not null,
    reservation_date date not null,
    reservation_time time not null,
    duration_minutes integer not null default 90,
    guests_count integer not null default 1,
    status varchar(24) not null default 'pending',
    notes text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index idx_reservations_user on reservations(user_id);
create index idx_reservations_table_date on reservations(table_id, reservation_date);

update restaurants set is_booking_enabled = true where slug = 'mazir-demo';

insert into restaurant_tables (id, cafe_id, table_number, capacity)
values
    ('44444444-4444-4444-4444-444444444441', '11111111-1111-1111-1111-111111111111', 'A1', 2),
    ('44444444-4444-4444-4444-444444444442', '11111111-1111-1111-1111-111111111111', 'A2', 4),
    ('44444444-4444-4444-4444-444444444443', '11111111-1111-1111-1111-111111111111', 'B1', 6);
