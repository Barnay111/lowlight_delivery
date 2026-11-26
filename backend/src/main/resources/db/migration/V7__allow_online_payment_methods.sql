alter table orders drop constraint orders_payment_method_check;
alter table orders add constraint orders_payment_method_check
    check (payment_method in ('cash', 'kaspi', 'kaspi_pay', 'halyk_epay'));
