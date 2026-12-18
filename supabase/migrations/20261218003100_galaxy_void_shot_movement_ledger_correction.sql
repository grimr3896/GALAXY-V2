create or replace function public.galaxy_void_sale(
 p_business_id uuid,p_sale_id bigint,p_actor_id uuid,p_actor_role text,p_reason text
) returns jsonb language plpgsql security definer set search_path to 'public'
as $function$
declare v_sale public.sales;v_item public.sale_items;v_inv public.inventories;
begin
 if p_actor_role not in ('ADMIN_1','ADMIN_2') then raise exception 'Only administrators may void a sale'; end if;
 if length(trim(coalesce(p_reason,'')))<3 then raise exception 'A void reason is required'; end if;
 select * into v_sale from public.sales where id=p_sale_id and business_id=p_business_id for update;
 if not found then raise exception 'Sale not found'; end if;
 if v_sale.status<>'COMPLETED' then raise exception 'Sale is not in completed status'; end if;
 for v_item in select * from public.sale_items where sale_id=v_sale.id and business_id=p_business_id loop
  if v_item.owner_code_snapshot<>p_actor_role then raise exception 'You cannot void another administrator inventory sale'; end if;
  select * into v_inv from public.inventories where business_id=p_business_id and product_id=v_item.product_id and owner_code=v_item.owner_code_snapshot for update;
  if not found then raise exception 'Inventory row missing for product %',v_item.product_id; end if;
  if v_item.sale_mode='SEALED_BOTTLE' then
   update public.inventories set sealed_quantity=sealed_quantity+v_item.quantity,updated_at=now() where id=v_inv.id;
  elsif v_item.sale_mode='SHOT' then
   update public.inventories set remaining_volume_ml=remaining_volume_ml+v_item.volume_ml_sold,updated_at=now() where id=v_inv.id;
  else
   update public.inventories set unit_quantity=unit_quantity+v_item.quantity,updated_at=now() where id=v_inv.id;
  end if;
  insert into public.stock_movements(business_id,product_id,owner_code,movement_type,quantity_delta,volume_delta_ml,reason,reference_id,created_by)
  values(p_business_id,v_item.product_id,v_item.owner_code_snapshot,'SALE_VOID',
   case when v_item.sale_mode='SHOT' then 0 else v_item.quantity end,
   v_item.volume_ml_sold,'Void sale: '||p_reason,v_sale.id::text,p_actor_id);
 end loop;
 update public.sales set status='VOIDED',void_reason=p_reason,voided_by=p_actor_id,voided_at=now() where id=v_sale.id;
 insert into public.audit_logs(business_id,user_id,role_snapshot,action,entity_type,record_id,new_value)
 values(p_business_id,p_actor_id,p_actor_role,'SALE_VOIDED','sale',v_sale.id::text,jsonb_build_object('reason',p_reason));
 return jsonb_build_object('sale_id',v_sale.id,'status','VOIDED','stock_restored',true);
end;
$function$;
revoke all on function public.galaxy_void_sale(uuid,bigint,uuid,text,text) from public,anon,authenticated;
grant execute on function public.galaxy_void_sale(uuid,bigint,uuid,text,text) to service_role;