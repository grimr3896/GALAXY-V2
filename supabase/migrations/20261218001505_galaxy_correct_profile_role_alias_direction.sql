create or replace function public.galaxy_sync_api_aliases() returns trigger language plpgsql as $$
begin
 if tg_table_name='profiles' then
  new.role:=new.role_code;
  new.display_name:=new.full_name;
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