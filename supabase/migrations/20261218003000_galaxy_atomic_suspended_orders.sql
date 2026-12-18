create or replace function public.galaxy_suspend_order(
 p_business_id uuid,p_actor_id uuid,p_actor_role text,p_order_label text,p_notes text,p_items jsonb
) returns jsonb language plpgsql security definer set search_path to 'public'
as $function$
declare v_order public.suspended_orders;v_item jsonb;v_product public.products;v_qty integer;v_price numeric;v_mode text;v_rows jsonb:='[]'::jsonb;
begin
 if p_actor_role not in ('ADMIN_1','ADMIN_2','CASHIER') then raise exception 'Invalid staff role'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Cannot suspend an empty cart'; end if;
 insert into public.suspended_orders(business_id,order_label,cashier_id,notes,status)
 values(p_business_id,left(coalesce(nullif(trim(p_order_label),''),'Held order'),120),p_actor_id,p_notes,'SUSPENDED') returning * into v_order;
 for v_item in select * from jsonb_array_elements(p_items) loop
  v_qty:=coalesce((v_item->>'quantity')::integer,0);v_price:=coalesce((v_item->>'unitPrice')::numeric,-1);v_mode:=upper(coalesce(v_item->>'saleMode','SEALED_BOTTLE'));
  if v_qty<=0 or v_price<0 or v_mode not in ('UNIT','SEALED_BOTTLE','SHOT') then raise exception 'Invalid suspended-order item'; end if;
  select * into v_product from public.products where id=(v_item->>'productId')::bigint and business_id=p_business_id and not coalesce(is_archived,false) and coalesce(is_active,true) for update;
  if not found then raise exception 'Product not found'; end if;
  if p_actor_role in ('ADMIN_1','ADMIN_2') and v_product.owner_code<>p_actor_role then raise exception 'Cannot suspend another administrator inventory'; end if;
  insert into public.suspended_order_items(business_id,suspended_order_id,product_id,sale_mode,pour_variant_id,quantity,unit_price)
  values(p_business_id,v_order.id,v_product.id,v_mode,nullif(v_item->>'pourVariantId','')::bigint,v_qty,v_price);
 end loop;
 select coalesce(jsonb_agg(to_jsonb(i) order by i.id),'[]'::jsonb) into v_rows from public.suspended_order_items i where i.suspended_order_id=v_order.id;
 return jsonb_build_object('order',to_jsonb(v_order),'items',v_rows);
end;
$function$;
revoke all on function public.galaxy_suspend_order(uuid,uuid,text,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.galaxy_suspend_order(uuid,uuid,text,text,text,jsonb) to service_role;

create or replace function public.galaxy_update_suspended_order(
 p_business_id uuid,p_order_id uuid,p_actor_id uuid,p_action text
) returns jsonb language plpgsql security definer set search_path to 'public'
as $function$
declare v_order public.suspended_orders;v_items jsonb;
begin
 if p_action not in ('RESUME','CANCEL') then raise exception 'Invalid suspended-order action'; end if;
 select * into v_order from public.suspended_orders where id=p_order_id and business_id=p_business_id and status='SUSPENDED' for update;
 if not found then raise exception 'Suspended order not found'; end if;
 update public.suspended_orders set status=case when p_action='RESUME' then 'RESUMED' else 'CANCELLED' end,updated_at=now() where id=p_order_id returning * into v_order;
 select coalesce(jsonb_agg(to_jsonb(i) order by i.id),'[]'::jsonb) into v_items from public.suspended_order_items i where i.suspended_order_id=p_order_id and i.business_id=p_business_id;
 insert into public.audit_logs(business_id,user_id,action,entity_type,record_id,new_value)
 values(p_business_id,p_actor_id,'SUSPENDED_ORDER_'||p_action,'suspended_order',p_order_id::text,jsonb_build_object('items',v_items));
 return jsonb_build_object('order',to_jsonb(v_order),'items',v_items);
end;
$function$;
revoke all on function public.galaxy_update_suspended_order(uuid,uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.galaxy_update_suspended_order(uuid,uuid,uuid,text) to service_role;