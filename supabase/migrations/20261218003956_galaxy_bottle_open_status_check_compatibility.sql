create or replace function public.galaxy_open_bottles(
 p_business_id uuid,p_actor_id uuid,p_actor_role text,p_product_id bigint,p_quantity integer
) returns jsonb language plpgsql security definer set search_path to 'public'
as $function$
declare v_product public.products;v_inv public.inventories;v_size integer;v_i integer;v_code text;
begin
 if p_actor_role not in ('ADMIN_1','ADMIN_2') then raise exception 'Only administrators may open bottles'; end if;
 if p_quantity is null or p_quantity<=0 then raise exception 'Quantity must be positive'; end if;
 select * into v_product from public.products where id=p_product_id and business_id=p_business_id and owner_code=p_actor_role and not coalesce(is_archived,false) for update;
 if not found then raise exception 'Product not found in your inventory'; end if;
 v_size:=coalesce(v_product.bottle_size_ml,0);
 if v_size<=0 then raise exception 'Bottle size is not configured'; end if;
 select * into v_inv from public.inventories where business_id=p_business_id and product_id=p_product_id and owner_code=p_actor_role for update;
 if not found or coalesce(v_inv.sealed_quantity,0)<p_quantity then raise exception 'Not enough sealed bottles in stock'; end if;
 update public.inventories set sealed_quantity=sealed_quantity-p_quantity,opened_bottles_count=opened_bottles_count+p_quantity,remaining_volume_ml=remaining_volume_ml+v_size*p_quantity,updated_at=now() where id=v_inv.id;
 for v_i in 1..p_quantity loop
  v_code:='B-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,16));
  insert into public.bottles(business_id,product_id,owner_code,bottle_code,capacity_ml,remaining_ml,status,shots_sold,opened_at)
  values(p_business_id,p_product_id,p_actor_role,v_code,v_size,v_size,'OPENED',0,now());
 end loop;
 insert into public.stock_movements(business_id,product_id,owner_code,movement_type,quantity_delta,volume_delta_ml,reason,created_by)
 values(p_business_id,p_product_id,p_actor_role,'BOTTLE_OPENED',-p_quantity,v_size*p_quantity,'Opened sealed bottle',p_actor_id);
 insert into public.audit_logs(business_id,user_id,role_snapshot,action,entity_type,record_id,new_value)
 values(p_business_id,p_actor_id,p_actor_role,'BOTTLES_OPENED','product',p_product_id::text,jsonb_build_object('quantity',p_quantity,'volume_added_ml',v_size*p_quantity));
 return jsonb_build_object('opened',p_quantity,'volumeAddedMl',v_size*p_quantity);
end;
$function$;
revoke all on function public.galaxy_open_bottles(uuid,uuid,text,bigint,integer) from public,anon,authenticated;
grant execute on function public.galaxy_open_bottles(uuid,uuid,text,bigint,integer) to service_role;