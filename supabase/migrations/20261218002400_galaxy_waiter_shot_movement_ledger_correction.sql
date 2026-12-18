create or replace function public.galaxy_issue_to_waiter(
 p_business_id uuid,p_actor_id uuid,p_actor_role text,p_waiter_id uuid,p_client_tx_id text,p_notes text,p_items jsonb
) returns jsonb
language plpgsql security definer set search_path to 'public'
as $function$
declare v_head public.waiter_issuances; v_line jsonb; v_product public.products; v_inv public.inventories;
 v_qty integer; v_mode text; v_price numeric; v_amount numeric; v_total numeric:=0; v_owner text;
begin
 select * into v_head from public.waiter_issuances where business_id=p_business_id and client_tx_id=p_client_tx_id;
 if found then return jsonb_build_object('issuance',to_jsonb(v_head),'duplicate',true); end if;
 if p_actor_role not in ('ADMIN_1','ADMIN_2','CASHIER') then raise exception 'Invalid staff role'; end if;
 if p_client_tx_id is null or length(trim(p_client_tx_id))<8 then raise exception 'A valid transaction ID is required'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'No stock items were supplied'; end if;
 if not exists(select 1 from public.waiters where id=p_waiter_id and business_id=p_business_id and employment_status='ACTIVE') then raise exception 'Active waiter not found'; end if;
 insert into public.waiter_issuances(business_id,waiter_id,issued_by,cashier_id,client_tx_id,total_amount,paid_amount,status,notes)
 values(p_business_id,p_waiter_id,p_actor_id,p_actor_id,p_client_tx_id,0,0,'OPEN',p_notes) returning * into v_head;
 for v_line in select * from jsonb_array_elements(p_items) loop
  v_qty:=(v_line->>'quantity')::integer;v_mode:=upper(coalesce(v_line->>'mode','SEALED_BOTTLE'));
  if v_qty<=0 then raise exception 'Invalid issue quantity'; end if;
  select * into v_product from public.products where id=(v_line->>'productId')::bigint and business_id=p_business_id and not coalesce(is_archived,false) for update;
  if not found then raise exception 'Product not found'; end if;
  v_owner:=v_product.owner_code;
  if p_actor_role in ('ADMIN_1','ADMIN_2') and p_actor_role<>v_owner then raise exception 'Cannot issue another administrator inventory'; end if;
  select * into v_inv from public.inventories where business_id=p_business_id and product_id=v_product.id and owner_code=v_owner for update;
  if not found then raise exception 'Inventory row missing'; end if;
  if v_mode='SHOT' then
   if coalesce(v_product.shot_size_ml,0)<=0 or v_inv.remaining_volume_ml<v_product.shot_size_ml*v_qty then raise exception 'Insufficient open bottle volume'; end if;
   v_price:=coalesce(v_product.shot_selling_price,0);
   update public.inventories set remaining_volume_ml=remaining_volume_ml-v_product.shot_size_ml*v_qty,updated_at=now() where id=v_inv.id;
  elsif v_mode='SEALED_BOTTLE' then
   if v_inv.sealed_quantity<v_qty then raise exception 'Insufficient sealed stock'; end if;
   v_price:=coalesce(v_product.selling_price,0);
   update public.inventories set sealed_quantity=sealed_quantity-v_qty,updated_at=now() where id=v_inv.id;
  elsif v_mode='UNIT' then
   if v_inv.unit_quantity<v_qty then raise exception 'Insufficient unit stock'; end if;
   v_price:=coalesce(v_product.selling_price,0);
   update public.inventories set unit_quantity=unit_quantity-v_qty,updated_at=now() where id=v_inv.id;
  else raise exception 'Unsupported issue mode: %',v_mode;
  end if;
  v_amount:=v_price*v_qty;v_total:=v_total+v_amount;
  insert into public.waiter_issuance_items(business_id,issuance_id,waiter_id,cashier_id,product_id,product_name_snapshot,quantity,sale_mode,amount,owner_code,owner_id_snapshot,volume_ml_issued,unit_selling_price_snapshot,unit_purchase_cost_snapshot,total_amount_due,paid_amount,returned_quantity,status)
  values(p_business_id,v_head.id,p_waiter_id,p_actor_id,v_product.id,v_product.name,v_qty,v_mode,v_amount,v_owner,v_owner,case when v_mode='SHOT' then v_product.shot_size_ml*v_qty else 0 end,v_price,coalesce(v_product.purchase_price,0),v_amount,0,0,'OPEN');
  insert into public.stock_movements(business_id,product_id,owner_code,movement_type,quantity_delta,volume_delta_ml,reason,reference_id,created_by)
  values(p_business_id,v_product.id,v_owner,'WAITER_ISSUE',case when v_mode='SHOT' then 0 else -v_qty end,case when v_mode='SHOT' then -v_product.shot_size_ml*v_qty else 0 end,'Issued to waiter',v_head.id::text,p_actor_id);
 end loop;
 update public.waiter_issuances set total_amount=v_total,
  admin1_total=(select coalesce(sum(total_amount_due),0) from public.waiter_issuance_items where issuance_id=v_head.id and owner_code='ADMIN_1'),
  admin2_total=(select coalesce(sum(total_amount_due),0) from public.waiter_issuance_items where issuance_id=v_head.id and owner_code='ADMIN_2')
 where id=v_head.id returning * into v_head;
 return jsonb_build_object('issuance',to_jsonb(v_head),'duplicate',false);
end;
$function$;
revoke all on function public.galaxy_issue_to_waiter(uuid,uuid,text,uuid,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.galaxy_issue_to_waiter(uuid,uuid,text,uuid,text,text,jsonb) to service_role;