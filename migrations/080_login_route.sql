-- NV107: sign in from the main Solvix app with an account of a client project.
-- The main app is connected to the site's own project; a client owner's account lives only in his company's project,
-- so «wrong e-mail or password». These two anon RPCs (in the SITE / provider project; a no-op elsewhere) return the
-- PUBLIC connection (project address + publishable key) of the client project an e-mail or a company code belongs to.
-- The app then signs in there and remembers that project on the device. No secret is returned. Re-run safe.
create table if not exists public.nv_login_route_log(id bigint generated always as identity primary key, k text not null, at timestamptz not null default now());
create index if not exists nv_login_route_log_k on public.nv_login_route_log(k, at desc);
alter table public.nv_login_route_log enable row level security;
revoke all on public.nv_login_route_log from public, anon, authenticated;

create or replace function public.nv_login_route_rate(p_k text) returns void language plpgsql security definer set search_path = public as $$
begin
  delete from public.nv_login_route_log where at < now() - interval '1 day';
  if (select count(*) from public.nv_login_route_log where k = p_k and at > now() - interval '1 hour') >= 10
    or (select count(*) from public.nv_login_route_log where at > now() - interval '1 hour') >= 600 then
    raise exception 'too many attempts, try later';
  end if;
  insert into public.nv_login_route_log(k) values (p_k);
end $$;

-- e-mail → the client projects whose contact (or cc) is that e-mail
create or replace function public.nv_login_route(p_email text) returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare e text := lower(btrim(coalesce(p_email, ''))); out jsonb := '[]';
begin
  if to_regclass('public.nv_clients') is null then return out; end if;
  if e !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or length(e) > 200 then return out; end if;
  perform public.nv_login_route_rate('e:' || md5(e));
  execute $q$select coalesce(jsonb_agg(jsonb_build_object('name', name, 'code', to_jsonb(c)->>'code', 'url', project_url, 'key', publishable_key) order by created_at), '[]')
    from public.nv_clients c where provisioned_at is not null and status <> 'contract' and coalesce(project_url, '') like 'https://%' and coalesce(publishable_key, '') <> ''
     and (lower(email) = $1 or $1 = any(select lower(x) from unnest(coalesce(cc, '{}')) x))$q$ into out using e;
  return out;
end $$;

-- company code (CL-####, NV98) → that client project
create or replace function public.nv_login_code(p_code text) returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare k text := upper(btrim(coalesce(p_code, ''))); out jsonb;
begin
  if to_regclass('public.nv_clients') is null or k !~ '^[A-Z0-9][A-Z0-9_-]{1,39}$' then return null; end if;
  if not exists(select 1 from information_schema.columns where table_schema = 'public' and table_name = 'nv_clients' and column_name = 'code') then return null; end if;
  perform public.nv_login_route_rate('c:' || k);
  execute $q$select jsonb_build_object('name', name, 'code', code, 'url', project_url, 'key', publishable_key) from public.nv_clients
    where upper(code) = $1 and provisioned_at is not null and status <> 'contract' and coalesce(project_url, '') like 'https://%' and coalesce(publishable_key, '') <> '' limit 1$q$ into out using k;
  return out;
end $$;
revoke all on function public.nv_login_route_rate(text) from public, anon, authenticated;
revoke all on function public.nv_login_route(text), public.nv_login_code(text) from public;
grant execute on function public.nv_login_route(text), public.nv_login_code(text) to anon, authenticated;
notify pgrst, 'reload schema';
