-- QR menu at the table: every table gets an unguessable token printed as a QR code;
-- scanning it opens the venue's menu, and the order is served to that table.

alter table restaurant_tables add column qr_token varchar(64);
update restaurant_tables set qr_token = replace(gen_random_uuid()::text, '-', '') where qr_token is null;
alter table restaurant_tables alter column qr_token set not null;
create unique index uq_restaurant_tables_qr_token on restaurant_tables(qr_token);

alter table orders drop constraint orders_order_type_check;
alter table orders add constraint orders_order_type_check
    check (order_type in ('delivery', 'pickup', 'dine_in'));

-- Snapshot of the table number: the waiter must still see "стол 5" if the table is renamed later.
alter table orders add column table_id uuid references restaurant_tables(id) on delete set null;
alter table orders add column table_number varchar(32);
alter table orders add constraint orders_dine_in_table_check
    check (order_type <> 'dine_in' or table_number is not null);

create index idx_orders_cafe_dine_in on orders(cafe_id, status) where order_type = 'dine_in';
