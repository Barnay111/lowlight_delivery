create extension if not exists pgcrypto;

create table clients (
    id uuid primary key default gen_random_uuid(),
    email varchar(255) unique,
    password_hash varchar(255),
    full_name varchar(255),
    phone varchar(64),
    is_anonymous boolean not null default false,
    role varchar(32) not null default 'client',
    loyalty_points numeric(12, 2) not null default 0,
    fcm_token varchar(512),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table restaurants (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid references clients(id),
    name_kk varchar(255),
    name_ru varchar(255),
    name_en varchar(255),
    description_kk text,
    description_ru text,
    description_en text,
    image_url text,
    banner_url text,
    address varchar(500),
    phone varchar(64),
    city varchar(120) default 'Алматы',
    rating numeric(2, 1),
    latitude numeric(9, 6),
    longitude numeric(9, 6),
    delivery_time_min integer,
    delivery_time_max integer,
    delivery_fee numeric(10, 2),
    minimum_order numeric(10, 2),
    is_open boolean not null default true,
    status varchar(32) not null default 'open',
    slug varchar(120) unique,
    kaspi_link text,
    is_delivery_enabled boolean not null default true,
    is_pickup_enabled boolean not null default true,
    is_booking_enabled boolean not null default false,
    is_certificates_enabled boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index idx_restaurants_status on restaurants(status);
create index idx_restaurants_owner on restaurants(owner_id);

create table categories (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid references restaurants(id) on delete cascade,
    name_kk varchar(255),
    name_ru varchar(255),
    name_en varchar(255),
    icon_url text,
    sort_order integer not null default 0,
    home_visible boolean not null default false,
    is_active boolean not null default true,
    created_at timestamptz not null default now()
);

create index idx_categories_cafe on categories(cafe_id);

create table menu_items (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid not null references restaurants(id) on delete cascade,
    category_id uuid references categories(id) on delete set null,
    name_kk varchar(255),
    name_ru varchar(255),
    name_en varchar(255),
    description_kk text,
    description_ru text,
    description_en text,
    image_url text,
    price numeric(10, 2) not null,
    original_price numeric(10, 2),
    is_available boolean not null default true,
    is_popular boolean not null default false,
    is_stop_list boolean not null default false,
    preparation_time integer default 15,
    sort_order integer default 0,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create index idx_menu_items_cafe on menu_items(cafe_id);
create index idx_menu_items_category on menu_items(category_id);

create table working_hours (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid not null references restaurants(id) on delete cascade,
    day_of_week integer not null check (day_of_week between 0 and 6),
    open_time time,
    close_time time,
    is_day_off boolean not null default false,
    unique (cafe_id, day_of_week)
);

create table promotions (
    id uuid primary key default gen_random_uuid(),
    cafe_id uuid references restaurants(id) on delete cascade,
    title_kk varchar(255),
    title_ru varchar(255),
    title_en varchar(255),
    description_kk text,
    description_ru text,
    description_en text,
    image_url text,
    discount_percentage integer,
    discount_amount numeric(10, 2),
    promo_code varchar(64) unique,
    min_order_amount numeric(10, 2),
    valid_from timestamptz,
    valid_until timestamptz,
    is_active boolean not null default true
);

create table favorites (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references clients(id) on delete cascade,
    cafe_id uuid not null references restaurants(id) on delete cascade,
    created_at timestamptz not null default now(),
    unique (user_id, cafe_id)
);

create table refresh_tokens (
    id uuid primary key default gen_random_uuid(),
    user_id uuid not null references clients(id) on delete cascade,
    token_hash varchar(255) not null unique,
    expires_at timestamptz not null,
    revoked boolean not null default false,
    created_at timestamptz not null default now()
);

create index idx_refresh_tokens_user on refresh_tokens(user_id);
