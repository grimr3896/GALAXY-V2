create or replace function public.galaxy_receive_stock(
 p_business_id uuid,p_actor_id uuid,p_actor_role text,p_product_id bigint,p_quantity integer,
 p_unit_purchase_cost numeric,p_supplier_name text default null,p_reference_note text default null
) returns jsonb
language plpgsql security definer set search_path to 'public'
as $function$
declare v_product public.products; v_inv public.inventories; v_batch public.stock_batches;
begin
 if p_actor_role not in ('ADMIN_1','ADMIN_2') then raise exception 'Only administrators may receive stock'; end if;
 if p_quantity is null or p_quantity<=0 or p_unit_purchase_cost is null or p_unit_purchase_cost<0 then raise exception 'Invalid stock quantity or unit cost'; end if;
 select * into v_product from public.products where id=p_product_id and business_id=p_business_id and owner_code=p_actor_role and not coalesce(is_archived,false) for update;
 if not found then raise exception 'Product not found in your inventory'; end if;
 select * into v_inv from public.inventories where business_id=p_business_id and product_id=p_product_id and owner_code=p_actor_role for update;
 if not found then raise exception 'Inventory record not found'; end if;
 insert into public.stock_batches(business_id,product_id,owner_code,quantity_added,unit_purchase_cost,total_cost,supplier_name,reference_note,created_by)
 values(p_business_id,p_product_id,p_actor_role,p_quantity,p_unit_purchase_cost,p_quantity*p_unit_purchase_cost,p_supplier_name,p_reference_note,p_actor_id)
 returning * into v_batch;
 update public.inventories set sealed_quantity=coalesce(sealed_quantity,0)+p_quantity,updated_at=now() where id=v_inv.id;
 insert into public.stock_movements(business_id,product_id,owner_code,movement_type,quantity_delta,volume_delta_ml,reason,reference_id,created_by)
 values(p_business_id,p_product_id,p_actor_role,'STOCK_IN',p_quantity,0,'Stock received',v_batch.id::text,p_actor_id);
 insert into public.audit_logs(business_id,user_id,role_snapshot,action,entity_type,record_id,new_value)
 values(p_business_id,p_actor_id,p_actor_role,'STOCK_RECEIVED','stock_batch',v_batch.id::text,
  jsonb_build_object('product_id',p_product_id,'quantity',p_quantity,'unit_purchase_cost',p_unit_purchase_cost,'total_cost',p_quantity*p_unit_purchase_cost));
 return jsonb_build_object('batch',to_jsonb(v_batch),'stockAdded',p_quantity);
end;
$function$;
revoke all on function public.galaxy_receive_stock(uuid,uuid,text,bigint,integer,numeric,text,text) from public,anon,authenticated;
grant execute on function public.galaxy_receive_stock(uuid,uuid,text,bigint,integer,numeric,text,text) to service_role;