
-- Remove permissive duplicate and overly broad baseline policies before narrowing access.
drop policy if exists profile_update on public.profiles;
drop policy if exists businesses_members_read_own_business on public.businesses;
drop policy if exists businesses_read on public.businesses;
drop policy if exists categories_insert on public.categories;
drop policy if exists categories_update on public.categories;
drop policy if exists customers_insert on public.customers;
drop policy if exists customers_update on public.customers;
drop policy if exists sales_insert on public.sales;
drop policy if exists sales_update on public.sales;
drop policy if exists sale_items_insert on public.sale_items;
drop policy if exists sale_items_update on public.sale_items;
drop policy if exists payments_insert on public.payments;
drop policy if exists payments_update on public.payments;
drop policy if exists cashups_insert on public.cashups;
drop policy if exists cashups_update on public.cashups;
drop policy if exists business_settings_insert on public.business_settings;
drop policy if exists business_settings_update on public.business_settings;
drop policy if exists waiters_insert on public.waiters;
drop policy if exists waiters_update on public.waiters;
drop policy if exists waiter_issuances_insert on public.waiter_issuances;
drop policy if exists waiter_issuances_update on public.waiter_issuances;
drop policy if exists waiter_issuance_items_insert on public.waiter_issuance_items;
drop policy if exists waiter_issuance_items_update on public.waiter_issuance_items;
drop policy if exists waiter_collections_insert on public.waiter_collections;
drop policy if exists waiter_collections_update on public.waiter_collections;
drop policy if exists waiter_collection_allocations_insert on public.waiter_collection_allocations;
drop policy if exists waiter_collection_allocations_update on public.waiter_collection_allocations;
drop policy if exists waiter_returns_insert on public.waiter_returns;
drop policy if exists waiter_returns_update on public.waiter_returns;
drop policy if exists waiter_incidents_insert on public.waiter_incidents;
drop policy if exists waiter_incidents_update on public.waiter_incidents;
drop policy if exists device_authorisations_insert on public.device_authorisations;
drop policy if exists device_authorisations_update on public.device_authorisations;
drop policy if exists audit_logs_insert on public.audit_logs;
drop policy if exists audit_logs_update on public.audit_logs;
drop policy if exists suspended_orders_insert on public.suspended_orders;
drop policy if exists suspended_orders_update on public.suspended_orders;
drop policy if exists suspended_order_items_insert on public.suspended_order_items;
drop policy if exists suspended_order_items_update on public.suspended_order_items;

drop policy if exists products_read on public.products;
drop policy if exists product_pour_variants_read on public.product_pour_variants;
drop policy if exists inventories_read on public.inventories;
drop policy if exists stock_batches_read on public.stock_batches;
drop policy if exists bottles_read on public.bottles;
drop policy if exists stock_movements_read on public.stock_movements;

-- Cashiers can work the till but cannot edit stock, business configuration, owner accounts or audit history.
create policy categories_admin_read on public.categories for select to authenticated using(private.is_business_admin(business_id));
create policy categories_admin_write on public.categories for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy customers_member_read on public.customers for select to authenticated using(private.is_business_member(business_id));
create policy customers_member_write on public.customers for insert to authenticated with check(private.is_business_member(business_id));
create policy customers_admin_update on public.customers for update to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy sales_member_read on public.sales for select to authenticated using(private.is_business_member(business_id));
create policy sales_member_insert on public.sales for insert to authenticated with check(private.is_business_member(business_id));
create policy sales_admin_update on public.sales for update to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy sale_items_member_read on public.sale_items for select to authenticated using(private.is_business_member(business_id));
create policy sale_items_member_insert on public.sale_items for insert to authenticated with check(private.is_business_member(business_id));
create policy sale_items_admin_update on public.sale_items for update to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy payments_member_read on public.payments for select to authenticated using(private.is_business_member(business_id));
create policy payments_member_insert on public.payments for insert to authenticated with check(private.is_business_member(business_id));

create policy cashups_member_read on public.cashups for select to authenticated using(private.is_business_member(business_id));
create policy cashups_own_insert on public.cashups for insert to authenticated with check(cashier_id=(select auth.uid()) and private.is_business_member(business_id));
create policy cashups_own_update on public.cashups for update to authenticated using(cashier_id=(select auth.uid()) or private.is_business_admin(business_id)) with check(cashier_id=(select auth.uid()) or private.is_business_admin(business_id));

create policy settings_admin_read on public.business_settings for select to authenticated using(private.is_business_admin(business_id));
create policy settings_admin_write on public.business_settings for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy waiters_admin_read on public.waiters for select to authenticated using(private.is_business_admin(business_id));
create policy waiters_admin_write on public.waiters for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy waiter_issuances_admin_read on public.waiter_issuances for select to authenticated using(private.is_business_admin(business_id));
create policy waiter_issuances_admin_write on public.waiter_issuances for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));
create policy waiter_issuance_items_admin_read on public.waiter_issuance_items for select to authenticated using(private.is_business_admin(business_id));
create policy waiter_issuance_items_admin_write on public.waiter_issuance_items for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));
create policy waiter_collections_admin_read on public.waiter_collections for select to authenticated using(private.is_business_admin(business_id));
create policy waiter_collections_admin_write on public.waiter_collections for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));
create policy waiter_collection_allocations_admin_read on public.waiter_collection_allocations for select to authenticated using(private.is_business_admin(business_id));
create policy waiter_collection_allocations_admin_write on public.waiter_collection_allocations for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));
create policy waiter_returns_admin_read on public.waiter_returns for select to authenticated using(private.is_business_admin(business_id));
create policy waiter_returns_admin_write on public.waiter_returns for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));
create policy waiter_incidents_admin_read on public.waiter_incidents for select to authenticated using(private.is_business_admin(business_id));
create policy waiter_incidents_admin_write on public.waiter_incidents for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy devices_admin_read on public.device_authorisations for select to authenticated using(private.is_business_admin(business_id));
create policy devices_admin_write on public.device_authorisations for all to authenticated using(private.is_business_admin(business_id)) with check(private.is_business_admin(business_id));

create policy audit_admin_read on public.audit_logs for select to authenticated using(private.is_business_admin(business_id));
create policy audit_member_insert on public.audit_logs for insert to authenticated with check(private.is_business_member(business_id));

create policy suspended_orders_own_read on public.suspended_orders for select to authenticated using(cashier_id=(select auth.uid()) or private.is_business_admin(business_id));
create policy suspended_orders_own_write on public.suspended_orders for all to authenticated using(cashier_id=(select auth.uid()) or private.is_business_admin(business_id)) with check(cashier_id=(select auth.uid()) or private.is_business_admin(business_id));
create policy suspended_items_business_read on public.suspended_order_items for select to authenticated using(private.is_business_member(business_id));
create policy suspended_items_business_write on public.suspended_order_items for all to authenticated using(private.is_business_member(business_id)) with check(private.is_business_member(business_id));

create policy expense_read_member on public.expenses for select to authenticated using(private.is_business_member(business_id));
create policy expense_insert_owner on public.expenses for insert to authenticated with check(private.is_business_owner(business_id,owner_code) or (owner_code='SHARED' and private.is_business_admin(business_id)));
create policy expense_update_owner on public.expenses for update to authenticated using(private.is_business_owner(business_id,owner_code) or (owner_code='SHARED' and private.is_business_admin(business_id))) with check(private.is_business_owner(business_id,owner_code) or (owner_code='SHARED' and private.is_business_admin(business_id)));

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('product-images','product-images',true,5242880,array['image/png','image/jpeg','image/webp'])
on conflict(id) do update set public=true,file_size_limit=5242880,allowed_mime_types=array['image/png','image/jpeg','image/webp'];

drop policy if exists "GALAXY product images public read" on storage.objects;
create policy "GALAXY product images public read" on storage.objects for select to public using(bucket_id='product-images');
drop policy if exists "GALAXY product images authenticated upload" on storage.objects;
create policy "GALAXY product images authenticated upload" on storage.objects for insert to authenticated with check(bucket_id='product-images' and private.is_business_member(((storage.foldername(name))[1])::uuid));
drop policy if exists "GALAXY product images admin update" on storage.objects;
create policy "GALAXY product images admin update" on storage.objects for update to authenticated using(bucket_id='product-images' and private.is_business_admin(((storage.foldername(name))[1])::uuid)) with check(bucket_id='product-images' and private.is_business_admin(((storage.foldername(name))[1])::uuid));
