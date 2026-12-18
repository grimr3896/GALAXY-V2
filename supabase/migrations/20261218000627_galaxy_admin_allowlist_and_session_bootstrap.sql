
insert into public.admin_allowlist(email,owner_scope) values
 ('tonylangat3896@gmail.com','ADMIN_1'),
 ('mosesmutai10@gmail.com','ADMIN_2')
on conflict(email) do update set owner_scope=excluded.owner_scope;

create or replace function private.create_profile_for_auth_user() returns trigger
language plpgsql security definer set search_path='' as $$
declare
 v_business uuid;
 v_owner text;
 v_role text := 'CASHIER';
 v_active boolean := false;
begin
 select id into v_business from public.businesses order by created_at limit 1;
 if v_business is null then
   insert into public.businesses(name) values('POS-GALAXY Spirits & Lounge') returning id into v_business;
   insert into public.business_settings(business_id) values(v_business);
 end if;
 select owner_scope into v_owner from public.admin_allowlist where lower(email)=lower(new.email);
 if v_owner is not null then
   v_role := v_owner;
   v_active := true;
 end if;
 insert into public.profiles(id,business_id,email,full_name,role_code,owner_scope,is_active)
 values(new.id,v_business,lower(new.email),coalesce(new.raw_user_meta_data->>'full_name',''),v_role,v_owner,v_active)
 on conflict(id) do update set email=excluded.email;
 return new;
end $$;

-- Existing non-allowlisted profiles are not silently granted an active cashier session.
update public.profiles set is_active=false
where lower(email) not in (select lower(email) from public.admin_allowlist);

create or replace function public.create_app_session(p_device_label text default null)
returns public.app_sessions
language plpgsql security invoker
set search_path=public,private,pg_temp
as $$
declare
 v_profile public.profiles;
 v_session public.app_sessions;
begin
 select * into v_profile from public.profiles
 where id=auth.uid() and is_active=true;
 if not found then raise exception 'Account is not authorised for GALAXY.' using errcode='42501'; end if;
 update public.app_sessions set revoked_at=now()
 where user_id=v_profile.id and revoked_at is null;
 insert into public.app_sessions(user_id,business_id,device_label,expires_at)
 values(v_profile.id,v_profile.business_id,left(p_device_label,160),now()+interval '3 hours')
 returning * into v_session;
 return v_session;
end $$;
grant execute on function public.create_app_session(text) to authenticated;
