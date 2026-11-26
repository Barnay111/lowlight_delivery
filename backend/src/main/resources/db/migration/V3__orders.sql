create table orders (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid not null references restaurants(id),
    user_id uuid not null references clients(id),
    order_type varchar(16) not null check (order_type in ('delivery', 'pickup')),
    status varchar(24) not null default 'pending',
    payment_method varchar(16) not null check (payment_method in ('cash', 'kaspi')),
    payment_status varchar(16) not null default 'pending',
    customer_name varchar(255) not null,
    customer_phone varchar(64) not null,
    delivery_address varchar(500),
    notes text,
    items_total numeric(12, 2) not null,
    delivery_fee numeric(10, 2) not null default 0,
    total_amount numeric(12, 2) not null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index idx_orders_user on orders(user_id);
create index idx_orders_cafe on orders(cafe_id);

create table order_items (
    id uuid primary key default gen_random_uuid(),
    order_id uuid not null references orders(id) on delete cascade,
    menu_item_id uuid references menu_items(id) on delete set null,
    name_snapshot varchar(255) not null,
    price_snapshot numeric(10, 2) not null,
    quantity integer not null check (quantity > 0)
);

create index idx_order_items_order on order_items(order_id);
