create or replace function public.galaxy_record_waiter_collection(p_business_id uuid,p_actor_id uuid,p_waiter_id uuid,p_amount numeric,p_method text,p_reference text,p_client_tx_id text,p_issuance_id uuid,p_notes text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_collection public.waiter_collections; v_iss public.waiter_issuances; v_item public.waiter_issuance_items; v_left numeric:=p_amount; v_due numeric; v_take numeric; v_admin1 numeric:=0;v_admin2 numeric:=0;
begin
 if p_amount<=0 then raise exception 'Collection amount must be positive'; end if;
 if p_method not in ('CASH','MPESA') then raise exception 'Invalid collection method'; end if;
 select * into v_collection from public.waiter_collections where business_id=p_business_id and client_tx_id=p_client_tx_id;
 if found then return jsonb_build_object('collection',to_jsonb(v_collection),'duplicate',true); end if;
 if p_issuance_id is not null then
  select * into v_iss from public.waiter_issuances where id=p_issuance_id and business_id=p_business_id and waiter_id=p_waiter_id for update;
  if not found then raise exception 'Waiter issuance not found'; end if;
 end if;
 insert into public.waiter_collections(business_id,waiter_id,collected_by,cashier_id,amount,amount_received,cash_amount,mpesa_amount,payment_method,reference,mpesa_reference,client_tx_id,notes,status)
 values(p_business_id,p_waiter_id,p_actor_id,p_actor_id,p_amount,p_amount,case when p_method='CASH' then p_amount else 0 end,case when p_method='MPESA' then p_amount else 0 end,p_method,p_reference,case when p_method='MPESA' then p_reference else null end,p_client_tx_id,p_notes,'COMPLETED') returning * into v_collection;
 if p_issuance_id is not null then
  for v_item in select * from public.waiter_issuance_items where issuance_id=p_issuance_id and business_id=p_business_id order by issued_at,id for update loop
   exit when v_left<=0;
   v_due:=greatest(0,coalesce(v_item.total_amount_due,0)-coalesce(v_item.paid_amount,0)-coalesce(v_item.returned_amount,0)-coalesce(v_item.adjusted_amount,0));
   v_take:=least(v_due,v_left);
   if v_take>0 then
    update public.waiter_issuance_items set paid_amount=coalesce(paid_amount,0)+v_take,status=case when coalesce(paid_amount,0)+v_take>=coalesce(total_amount_due,0)-coalesce(returned_amount,0)-coalesce(adjusted_amount,0) then 'SETTLED' else 'PART_PAID' end where id=v_item.id;
    insert into public.waiter_collection_allocations(business_id,collection_id,issuance_id,issuance_item_id,owner_id,allocated_amount,admin1_amount,admin2_amount)
    values(p_business_id,v_collection.id,p_issuance_id,v_item.id,v_item.owner_code,v_take,case when v_item.owner_code='ADMIN_1' then v_take else 0 end,case when v_item.owner_code='ADMIN_2' then v_take else 0 end);
    if v_item.owner_code='ADMIN_1' then v_admin1:=v_admin1+v_take;else v_admin2:=v_admin2+v_take;end if;
    v_left:=v_left-v_take;
   end if;
  end loop;
  update public.waiter_issuances set paid_amount=coalesce(paid_amount,0)+p_amount-v_left,admin1_settled=coalesce(admin1_settled,0)+v_admin1,admin2_settled=coalesce(admin2_settled,0)+v_admin2,status=case when coalesce(paid_amount,0)+p_amount-v_left>=coalesce(total_amount,0)-coalesce(returned_amount,0)-coalesce(adjusted_amount,0) then 'SETTLED' else 'PART_PAID' end where id=p_issuance_id;
 end if;
 update public.waiter_collections set admin1_allocated=v_admin1,admin2_allocated=v_admin2,allocation_policy_used='OLDEST_FIRST' where id=v_collection.id returning * into v_collection;
 return jsonb_build_object('collection',to_jsonb(v_collection),'allocated',p_amount-v_left,'unallocated',v_left,'duplicate',false);
end; $$;
revoke all on function public.galaxy_record_waiter_collection(uuid,uuid,uuid,numeric,text,text,text,uuid,text) from public,anon,authenticated;
grant execute on function public.galaxy_record_waiter_collection(uuid,uuid,uuid,numeric,text,text,text,uuid,text) to service_role;