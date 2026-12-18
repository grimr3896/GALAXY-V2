alter table public.profiles add column if not exists role text;
alter table public.profiles add column if not exists display_name text;
update public.profiles set role=coalesce(role,role_code),display_name=coalesce(display_name,full_name);
alter table public.profiles alter column role set default 'CASHIER';
alter table public.profiles alter column display_name set default '';
