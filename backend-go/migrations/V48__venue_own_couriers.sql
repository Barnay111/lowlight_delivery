-- Delivery by the venue's own couriers: the platform does not hire couriers for now, so only
-- venues that deliver themselves offer delivery. Off until the venue turns it on in its app.
alter table restaurants add column has_own_couriers boolean not null default false;
