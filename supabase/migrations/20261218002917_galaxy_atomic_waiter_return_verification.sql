create or replace function public.galaxy_verify_waiter_return(
 p_business_id uuid,p_return_id uuid,p_actor_id uuid,p_actor_role text,p_decision text,p_notes text default null
) returns jsonb
language plpgsql security definer set search_path to 'public'
as $function$
declare
 v_return public.waiter_returns; v_item public.waiter_issuance_items;
 v_inv public.inventories; v_volume integer:=0; v_mode text;
begin
 if p_actor_role not in ('ADMIN_1','ADMIN_2') then raise exception 'Only administrators may verify waiter returns'; end if;
 if p_decision not in ('ACCEPT','REJECT') then raise exception 'Invalid return decision'; end if;
 select * into v_return from public.waiter_returns
  where id=p_return_id and business_id=p_business_id for update;
 if not found then raise exception 'Return not found'; end if;
 if v_return.verification_status<>'PENDING' then raise exception 'Return has already been reviewed'; end if;
 if p_decision='ACCEPT' then
  if v_return.owner_id_snapshot<>p_actor_role then raise exception 'You may only verify returns from your inventory'; end if;
  select * into v_item from public.waiter_issuance_items
   where id=v_return.issuance_item_id and issuance_id=v_return.issuance_id and business_id=p_business_id for update;
  if not found then raise exception 'Original issuance item not found'; end if;
  if v_return.quantity_returned<=0 or v_return.quantity_returned>v_item.quantity-coalesce(v_item.returned_quantity,0) then
   raise exception 'Return quantity is outside the outstanding issued quantity';
  end if;
  select * into v_inv from public.inventories
   where business_id=p_business_id and product_id=v_return.product_id and owner_code=v_return.owner_id_snapshot for update;
  if not found then raise exception 'Inventory record missing'; end if;
  v_mode:=upper(coalesce(v_item.sale_mode,'SEALED_BOTTLE'));
  if v_mode='SHOT' then
   v_volume:=round(coalesce(v_item.volume_ml_issued,0)::numeric/nullif(v_item.quantity,0)*v_return.quantity_returned)::integer;
   update public.inventories set remaining_volume_ml=remaining_volume_ml+v_volume,updated_at=now() where id=v_inv.id;
  elsif v_mode='UNIT' then
   update public.inventories set unit_quantity=unit_quantity+v_return.quantity_returned,updated_at=now() where id=v_inv.id;
  else
   update public.inventories set sealed_quantity=sealed_quantity+v_return.quantity_returned,updated_at=now() where id=v_inv.id;
  end if;
  update public.waiter_issuance_items
   set returned_quantity=coalesce(returned_quantity,0)+v_return.quantity_returned,
       returned_amount=coalesce(returned_amount,0)+coalesce(v_return.credit_amount,0),
       status=case when coalesce(returned_quantity,0)+v_return.quantity_returned>=quantity then 'RETURNED' else 'PART_RETURNED' end
   where id=v_item.id;
  update public.waiter_issuances
   set returned_amount=coalesce(returned_amount,0)+coalesce(v_return.credit_amount,0)
   where id=v_return.issuance_id;
  insert into public.stock_movements(business_id,product_id,owner_code,movement_type,quantity_delta,volume_delta_ml,reason,reference_id,created_by)
  values(p_business_id,v_return.product_id,v_return.owner_id_snapshot,'WAITER_RETURN',
   case when v_mode='SHOT' then 0 when v_mode='UNIT' then v_return.quantity_returned else v_return.quantity_returned end,
   v_volume,'Verified waiter return',p_return_id::text,p_actor_id);
 end if;
 update public.waiter_returns
  set verification_status=case when p_decision='ACCEPT' then 'APPROVED' else 'REJECTED' end,
      status=case when p_decision='ACCEPT' then 'APPROVED' else 'REJECTED' end,
      stock_restored=(p_decision='ACCEPT'),verified_by=p_actor_id,verified_at=now(),
      notes=coalesce(p_notes,notes)
  where id=p_return_id returning * into v_return;
 insert into public.audit_logs(business_id,user_id,role_snapshot,action,entity_type,record_id,new_value)
 values(p_business_id,p_actor_id,p_actor_role,'WAITER_RETURN_'||p_decision,'waiter_return',p_return_id::text,
  jsonb_build_object('quantity',v_return.quantity_returned,'credit_amount',v_return.credit_amount,'stock_restored',v_return.stock_restored));
 return jsonb_build_object('returnRecord',to_jsonb(v_return),'stockRestored',v_return.stock_restored);
end;
$function$;
revoke all on function public.galaxy_verify_waiter_return(uuid,uuid,uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.galaxy_verify_waiter_return(uuid,uuid,uuid,text,text,text) to service_role;