-- NV120 — monthly usage history per client (PROVIDER / site project; harmless in a client database: it does nothing there).
-- Each time client-manager refreshes nv_clients.usage, the month's row is kept (the latest snapshot of that month wins),
-- so the owner page can draw usage month by month. Only counts are stored (the same snapshot as nv_clients.usage).
do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;

create table if not exists public.nv_client_usage_hist(
  client_id uuid not null references public.nv_clients(id) on delete cascade,
  month date not null,
  usage jsonb not null,
  at timestamptz not null default now(),
  primary key (client_id, month));
alter table public.nv_client_usage_hist enable row level security;
revoke all on public.nv_client_usage_hist from public, anon, authenticated;

create or replace function public.nv_usage_hist_trg() returns trigger language plpgsql security definer set search_path = public as $f$
begin
  if new.usage is null or (tg_op = 'UPDATE' and new.usage is not distinct from old.usage) then return new; end if;
  begin
    insert into public.nv_client_usage_hist(client_id, month, usage, at)
    values (new.id, date_trunc('month', coalesce(new.usage_at, now()) at time zone 'Asia/Riyadh')::date, new.usage, coalesce(new.usage_at, now()))
    on conflict (client_id, month) do update set usage = excluded.usage, at = excluded.at
      where public.nv_client_usage_hist.at <= excluded.at;
  exception when others then null; end;
  return new;
end $f$;
drop trigger if exists nv_usage_hist_t on public.nv_clients;
create trigger nv_usage_hist_t after insert or update of usage on public.nv_clients for each row execute function public.nv_usage_hist_trg();

-- keep what is already there
insert into public.nv_client_usage_hist(client_id, month, usage, at)
select id, date_trunc('month', coalesce(usage_at, now()) at time zone 'Asia/Riyadh')::date, usage, coalesce(usage_at, now())
from public.nv_clients where usage is not null
on conflict (client_id, month) do nothing;
end $m$;

-- months of one client (or every client the caller may see when p_client is null), newest first
create or replace function public.nv_client_usage_hist(p_client uuid default null, p_months int default 12) returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_client_usage_hist') is null then return '[]'::jsonb; end if;
  if not coalesce(public.nv_plat('clients', false), false) then raise exception 'not allowed'; end if;
  if p_client is not null and not coalesce(public.nv_plat_cl(p_client), false) then raise exception 'not allowed'; end if;
  execute $q$
    select coalesce(jsonb_agg(jsonb_build_object('client_id', h.client_id, 'month', to_char(h.month, 'YYYY-MM'), 'at', h.at,
      'schools', h.usage->'schools', 'schools_done', h.usage->'schools_done', 'assets', h.usage->'assets', 'assets_30', h.usage->'assets_30',
      'field', h.usage->'field', 'staff', h.usage->'staff', 'projects', h.usage->'projects', 'active_7', h.usage->'active_7')
      order by h.client_id, h.month desc), '[]'::jsonb)
    from public.nv_client_usage_hist h
    where ($1 is null or h.client_id = $1) and public.nv_plat_cl(h.client_id)
      and h.month >= (date_trunc('month', now() at time zone 'Asia/Riyadh') - make_interval(months => greatest(1, least(coalesce($2, 12), 36)) - 1))::date $q$
  into r using p_client, p_months;
  return r;
end $f$;
revoke all on function public.nv_client_usage_hist(uuid, int) from public, anon;
grant execute on function public.nv_client_usage_hist(uuid, int) to authenticated;
