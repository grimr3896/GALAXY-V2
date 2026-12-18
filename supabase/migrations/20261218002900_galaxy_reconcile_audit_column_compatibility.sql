create or replace function public.galaxy_reconcile_inventory(
 p_business_id uuid,p_actor_id uuid,p_actor_role text,p_product_id bigint,p_sealed_quantity integer,
 p_remaining_volume_ml integer,p_unit_quantity integer,p_reason text
) returns jsonb language plpgsql security definer set search_path to 'public'
as $function$
declare v_inv public.inventories;v_updated public.inventories;v_sealed_delta integer;v_volume_delta integer;
begin
 if p_actor_role not in ('ADMIN_1','ADMIN_2') then raise exception 'Only administrators may reconcile inventory'; end if;
 if p_sealed_quantity is null or p_sealed_quantity<0 or p_remaining_volume_ml is null or p_remaining_volume_ml<0 or p_unit_quantity is null or p_unit_quantity<0 or nullif(trim(p_reason),'') is null then
  raise exception 'Valid non-negative stock counts and a reason are required';
 end if;
 select * into v_inv from public.inventories where business_id=p_business_id and product_id=p_product_id and owner_code=p_actor_role for update;
 if not found then raise exception 'Inventory record not found'; end if;
 v_sealed_delta:=p_sealed_quantity-coalesce(v_inv.sealed_quantity,0);
 v_volume_delta:=p_remaining_volume_ml-coalesce(v_inv.remaining_volume_ml,0);
 update public.inventories set sealed_quantity=p_sealed_quantity,remaining_volume_ml=p_remaining_volume_ml,unit_quantity=p_unit_quantity,updated_at=now() where id=v_inv.id returning * into v_updated;
 insert into public.stock_movements(business_id,product_id,owner_code,movement_type,quantity_delta,volume_delta_ml,reason,expected_value,actual_value,created_by)
 values(p_business_id,p_product_id,p_actor_role,'RECONCILIATION',v_sealed_delta,v_volume_delta,p_reason,v_inv.sealed_quantity,p_sealed_quantity,p_actor_id);
 insert into public.audit_logs(business_id,user_id,role_snapshot,action,entity_type,record_id,previous_value,new_value)
 values(p_business_id,p_actor_id,p_actor_role,'INVENTORY_RECONCILED','inventory',v_inv.id::text,
  jsonb_build_object('sealed_quantity',v_inv.sealed_quantity,'remaining_volume_ml',v_inv.remaining_volume_ml,'unit_quantity',v_inv.unit_quantity),
  jsonb_build_object('sealed_quantity',p_sealed_quantity,'remaining_volume_ml',p_remaining_volume_ml,'unit_quantity',p_unit_quantity,'reason',p_reason));
 return jsonb_build_object('inventory',to_jsonb(v_updated),'sealedDelta',v_sealed_delta,'volumeDeltaMl',v_volume_delta);
end;
$function$;
revoke all on function public.galaxy_reconcile_inventory(uuid,uuid,text,bigint,integer,integer,integer,text) from public,anon,authenticated;
grant execute on function public.galaxy_reconcile_inventory(uuid,uuid,text,bigint,integer,integer,integer,text) to service_role;