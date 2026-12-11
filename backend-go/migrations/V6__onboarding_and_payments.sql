alter table restaurants add column moderation_status varchar(24) not null default 'approved';
alter table restaurants add column requisites_url text;

alter table orders add column payment_url text;
alter table orders add column payment_provider varchar(32);

-- The seeded demo restaurant predates moderation — treat it as already approved.
update restaurants set moderation_status = 'approved' where slug = 'mazir-demo';
