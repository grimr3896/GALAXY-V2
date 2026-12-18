revoke all on function public.create_app_session(text) from anon;
grant execute on function public.create_app_session(text) to authenticated;
revoke all on function public.revoke_app_sessions() from anon;
grant execute on function public.revoke_app_sessions() to authenticated;