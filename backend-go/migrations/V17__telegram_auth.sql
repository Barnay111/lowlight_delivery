alter table clients add column telegram_chat_id bigint unique;
alter table clients add constraint clients_phone_unique unique (phone);
