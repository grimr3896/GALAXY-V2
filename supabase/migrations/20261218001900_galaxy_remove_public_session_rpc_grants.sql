revoke all on function public.create_app_session(text) from public, anon;
grant execute on function public.create_app_session(text) to authenticated;
revoke all on function public.revoke_app_sessions() from public, anon;
grant execute on function public.revoke_app_sessions() to authenticated;
