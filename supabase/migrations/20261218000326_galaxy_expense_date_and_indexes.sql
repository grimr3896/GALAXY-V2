alter table public.expenses add column if not exists expense_date date not null default current_date;
create index if not exists expenses_business_date_idx on public.expenses(business_id,expense_date desc);
create index if not exists sales_business_created_idx on public.sales(business_id,created_at desc);
create index if not exists products_business_owner_idx on public.products(business_id,owner_code) where is_archived=false;
create index if not exists stock_movements_product_created_idx on public.stock_movements(business_id,product_id,created_at desc);
create index if not exists waiter_issuances_waiter_issued_idx on public.waiter_issuances(business_id,waiter_id,issued_at desc);