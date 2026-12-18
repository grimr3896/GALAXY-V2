alter table public.sales drop constraint if exists sales_payment_method_check;
alter table public.sales add constraint sales_payment_method_check check (payment_method = any (array['CASH','MPESA','CARD','SPLIT']));
alter table public.payments drop constraint if exists payments_method_check;
alter table public.payments add constraint payments_method_check check (method = any (array['CASH','MPESA','CARD']));

create or replace function public.galaxy_checkout(
 p_business_id uuid,
 p_cashier_id uuid,
 p_inventory_code text,
 p_client_tx_id text,
 p_payment_method text,
 p_amount_received numeric,
 p_mpesa_reference text,
 p_items jsonb
) returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
 v_existing public.sales;
 v_sale public.sales;
 v_item jsonb;
 v_product public.products;
 v_inv public.inventories;
 v_mode text;
 v_qty integer;
 v_volume integer;
 v_price numeric;
 v_cost numeric;
 v_line numeric;
 v_subtotal numeric:=0;
 v_change numeric:=0;
begin
 if p_inventory_code not in ('ADMIN_1','ADMIN_2') then raise exception 'Invalid inventory'; end if;
 if p_client_tx_id is null or length(trim(p_client_tx_id))<8 then raise exception 'A valid client transaction ID is required'; end if;
 if p_payment_method not in ('CASH','MPESA','CARD') then raise exception 'Invalid payment method'; end if;
 select * into v_existing from public.sales where business_id=p_business_id and client_tx_id=p_client_tx_id;
 if found then
  return jsonb_build_object('sale_id',v_existing.id,'receipt_number',v_existing.receipt_number,'total',v_existing.total_amount,'change',v_existing.change_given,'duplicate',true);
 end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Cart is empty'; end if;
 for v_item in select * from jsonb_array_elements(p_items) loop
  v_qty:=coalesce((v_item->>'quantity')::integer,0);
  if v_qty<=0 then raise exception 'Sale quantity must be a positive integer'; end if;
  v_mode:=upper(coalesce(v_item->>'mode','UNIT'));
  select * into v_product from public.products
   where id=(v_item->>'productId')::bigint and business_id=p_business_id
    and owner_code=p_inventory_code and coalesce(is_archived,false)=false for update;
  if not found then raise exception 'Product not found in selected inventory'; end if;
  if v_mode='SHOT' then
   v_volume:=coalesce(v_product.shot_size_ml,0);v_price:=coalesce(v_product.shot_selling_price,0);
  elsif v_mode='SEALED_BOTTLE' then
   v_volume:=coalesce(v_product.bottle_size_ml,0);v_price:=coalesce(v_product.selling_price,0);
  elsif v_mode='UNIT' then
   v_volume:=coalesce(v_product.bottle_size_ml,0);v_price:=coalesce(v_product.selling_price,0);
  else raise exception 'Unsupported sale mode: %',v_mode;
  end if;
  if v_price<=0 then raise exception 'Product has no valid selling price: %',v_product.name; end if;
  v_line:=v_price*v_qty;v_subtotal:=v_subtotal+v_line;
  select * into v_inv from public.inventories
   where business_id=p_business_id and product_id=v_product.id and owner_code=p_inventory_code for update;
  if not found then raise exception 'No stock record exists for %',v_product.name; end if;
  if v_mode='SEALED_BOTTLE' then
   if coalesce(v_inv.sealed_quantity,0)<v_qty then raise exception 'Insufficient sealed stock for %',v_product.name; end if;
   update public.inventories set sealed_quantity=sealed_quantity-v_qty,updated_at=now() where id=v_inv.id;
  elsif v_mode='SHOT' then
   if v_volume<=0 then raise exception 'Shot size is not configured for %',v_product.name; end if;
   if coalesce(v_inv.remaining_volume_ml,0)<v_volume*v_qty then raise exception 'Insufficient open-bottle volume for %',v_product.name; end if;
   update public.inventories set remaining_volume_ml=remaining_volume_ml-v_volume*v_qty,updated_at=now() where id=v_inv.id;
  else
   if coalesce(v_inv.unit_quantity,0)<v_qty then raise exception 'Insufficient unit stock for %',v_product.name; end if;
   update public.inventories set unit_quantity=unit_quantity-v_qty,updated_at=now() where id=v_inv.id;
  end if;
  insert into public.stock_movements(
   business_id,product_id,owner_code,movement_type,quantity_delta,volume_delta_ml,
   reason,reference_id,created_by
  ) values(
   p_business_id,v_product.id,p_inventory_code,'SALE',
   case when v_mode='SHOT' then 0 else -v_qty end,
   case when v_mode='SHOT' then -(v_volume*v_qty) else 0 end,
   'POS sale',p_client_tx_id,p_cashier_id
  );
 end loop;
 if p_payment_method='CASH' and coalesce(p_amount_received,0)<v_subtotal then
  raise exception 'Cash received is less than sale total';
 end if;
 v_change:=case when p_payment_method='CASH' then greatest(0,coalesce(p_amount_received,0)-v_subtotal) else 0 end;
 insert into public.sales(
  business_id,receipt_number,client_tx_id,cashier_id,subtotal,total_amount,
  admin1_total,admin2_total,payment_method,amount_received,change_given,
  mpesa_reference,status
 ) values(
  p_business_id,
  'GAL-'||to_char(now(),'YYYYMMDDHH24MISSMS')||'-'||upper(substr(md5(gen_random_uuid()::text),1,5)),
  p_client_tx_id,p_cashier_id,v_subtotal,v_subtotal,
  case when p_inventory_code='ADMIN_1' then v_subtotal else 0 end,
  case when p_inventory_code='ADMIN_2' then v_subtotal else 0 end,
  p_payment_method,coalesce(p_amount_received,v_subtotal),v_change,
  case when p_payment_method='MPESA' then p_mpesa_reference else null end,'COMPLETED'
 ) returning * into v_sale;
 for v_item in select * from jsonb_array_elements(p_items) loop
  v_qty:=(v_item->>'quantity')::integer;v_mode:=upper(coalesce(v_item->>'mode','UNIT'));
  select * into v_product from public.products where id=(v_item->>'productId')::bigint and business_id=p_business_id;
  if v_mode='SHOT' then v_volume:=v_product.shot_size_ml;v_price:=v_product.shot_selling_price;
  else v_volume:=coalesce(v_product.bottle_size_ml,0);v_price:=v_product.selling_price; end if;
  v_cost:=coalesce(v_product.purchase_price,0);
  insert into public.sale_items(
   business_id,sale_id,product_id,product_name_snapshot,owner_code_snapshot,
   sale_mode,quantity,volume_ml_sold,unit_selling_price,
   unit_purchase_cost_snapshot,line_total,cogs_total
  ) values(
   p_business_id,v_sale.id,v_product.id,v_product.name,p_inventory_code,
   v_mode,v_qty,case when v_mode='SHOT' then v_volume*v_qty else 0 end,
   v_price,v_cost,v_price*v_qty,v_cost*v_qty
  );
 end loop;
 insert into public.payments(business_id,sale_id,method,amount,reference,received_by)
 values(p_business_id,v_sale.id,p_payment_method,v_subtotal,
  case when p_payment_method='MPESA' then p_mpesa_reference else null end,p_cashier_id);
 insert into public.audit_logs(
  business_id,user_id,username_snapshot,role_snapshot,action,entity_type,record_id,new_value
 ) values(
  p_business_id,p_cashier_id,'','CASHIER','SALE_COMPLETED','sale',v_sale.id::text,
  jsonb_build_object('receipt_number',v_sale.receipt_number,'total',v_subtotal,'inventory',p_inventory_code)
 );
 return jsonb_build_object(
  'sale_id',v_sale.id,'receipt_number',v_sale.receipt_number,
  'total',v_subtotal,'change',v_change,'duplicate',false
 );
end;
$function$;