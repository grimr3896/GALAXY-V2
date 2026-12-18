drop function if exists public.create_app_session(text);
create or replace function public.create_app_session(p_user_id uuid,p_device_label text default null)
returns public.app_sessions
language plpgsql
security definer
set search_path to 'public','private','pg_temp'
as $function$
declare v_profile public.profiles; v_session public.app_sessions;
begin
 select * into v_profile from public.profiles where id=p_user_id and is_active=true;
 if not found then raise exception 'Account is not authorised for GALAXY.' using errcode='42501'; end if;
 update public.app_sessions set revoked_at=now() where user_id=v_profile.id and revoked_at is null;
 insert into public.app_sessions(user_id,business_id,device_label,expires_at)
 values(v_profile.id,v_profile.business_id,left(p_device_label,160),now()+interval '3 hours')
 returning * into v_session;
 return v_session;
end;
$function$;
revoke all on function public.create_app_session(uuid,text) from public, anon, authenticated;
grant execute on function public.create_app_session(uuid,text) to service_role;
