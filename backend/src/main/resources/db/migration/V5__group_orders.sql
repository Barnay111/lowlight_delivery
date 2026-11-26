create table group_orders (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid not null references restaurants(id),
    host_user_id uuid not null references clients(id),
    status varchar(16) not null default 'active',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table group_order_items (
    id uuid primary key default gen_random_uuid(),
    group_order_id uuid not null references group_orders(id) on delete cascade,
    user_id uuid not null references clients(id),
    user_name varchar(255) not null,
    menu_item_id uuid not null references menu_items(id),
    quantity integer not null check (quantity > 0),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (group_order_id, user_id, menu_item_id)
);

create index idx_group_order_items_group on group_order_items(group_order_id);
