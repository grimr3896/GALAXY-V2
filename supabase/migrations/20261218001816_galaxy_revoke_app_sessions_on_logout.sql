create or replace function public.revoke_app_sessions() returns void language plpgsql security definer set search_path=public as $$ begin update public.app_sessions set revoked_at=now() where user_id=auth.uid() and revoked_at is null; end $$;
revoke all on function public.revoke_app_sessions() from public,anon;
grant execute on function public.revoke_app_sessions() to authenticated;