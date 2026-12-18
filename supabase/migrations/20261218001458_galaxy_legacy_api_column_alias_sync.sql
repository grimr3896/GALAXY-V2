create or replace function public.galaxy_sync_api_aliases() returns trigger language plpgsql as $$
begin
 if tg_table_name='profiles' then
  if new.role is not null and (new.role_code is null or new.role='ADMIN_1' or new.role='ADMIN_2' or new.role='CASHIER') then new.role_code:=new.role; end if;
  if new.role_code is not null then new.role:=new.role_code; end if;
  if new.display_name is not null then new.full_name:=new.display_name; else new.display_name:=new.full_name; end if;
 elsif tg_table_name='products' then
  if new.inventory_code is not null then new.owner_code:=new.inventory_code; else new.inventory_code:=new.owner_code; end if;
  if new.is_active is not null then new.is_archived:=not new.is_active; else new.is_active:=not coalesce(new.is_archived,false); end if;
  if new.unit_volume_ml is not null then new.bottle_size_ml:=new.unit_volume_ml; else new.unit_volume_ml:=new.bottle_size_ml; end if;
  if new.cost_price is not null then new.purchase_price:=new.cost_price; else new.cost_price:=coalesce(new.purchase_price,0); end if;
 elsif tg_table_name='waiters' then
  if new.name is not null then new.full_name:=new.name; else new.name:=new.full_name; end if;
  if new.waiter_code is null then new.waiter_code:='W-'||upper(substr(md5(gen_random_uuid()::text),1,8)); end if;
  if new.employee_number is null then new.employee_number:=new.waiter_code; end if;
  if new.is_active is not null then new.employment_status:=case when new.is_active then 'ACTIVE' else 'INACTIVE' end; else new.is_active:=new.employment_status='ACTIVE'; end if;
 end if;
 return new;
end $$;
drop trigger if exists galaxy_profiles_alias_sync on public.profiles;
create trigger galaxy_profiles_alias_sync before insert or update on public.profiles for each row execute function public.galaxy_sync_api_aliases();
drop trigger if exists galaxy_products_alias_sync on public.products;
create trigger galaxy_products_alias_sync before insert or update on public.products for each row execute function public.galaxy_sync_api_aliases();
drop trigger if exists galaxy_waiters_alias_sync on public.waiters;
create trigger galaxy_waiters_alias_sync before insert or update on public.waiters for each row execute function public.galaxy_sync_api_aliases();