-- NV125 — public price calculator and price requests (PROVIDER / site project; tables only where nv_clients exists).
-- A visitor prices his project on the front page: every number comes from nv_price_calc (NV123) with the CURRENT price table.
-- Sending the request stores it with the server's own price, a request code RQ-YYYY-#### and a private link token, and gives the
-- client a FIXED owner code CL-####: the code of the platform client with that e-mail, else the code of his earlier request, else a
-- new one taken from the same series as nv_clients.code (so the code he gets now is the code his company keeps after provisioning).

do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;
create table if not exists public.nv_requests(
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  token text not null unique check (token ~ '^[0-9a-f]{64}$'),
  owner_code text not null,
  client_id uuid,
  name text not null, company text not null default '', email text not null, phone text not null, city text not null default '',
  mode text not null check (mode in ('rent','service')),
  kind text not null,
  input jsonb not null,
  quote jsonb not null,
  price_ver int not null default 0,
  status text not null default 'new' check (status in ('new','contacted','quoted','won','lost','cancelled')),
  note text not null default '',
  source text not null default 'calc',
  mailed_at timestamptz,
  seen_at timestamptz,
  handled_by uuid, handled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now());
create index if not exists nv_requests_created on public.nv_requests(created_at desc);
create index if not exists nv_requests_email on public.nv_requests(lower(email));
create index if not exists nv_requests_owner on public.nv_requests(lower(owner_code));
alter table public.nv_requests enable row level security;
revoke all on public.nv_requests from public, anon, authenticated;
end $m$;

-- the CL-#### series is shared by platform clients and price requests
create or replace function public.nv_client_next_code() returns text language plpgsql volatile security definer set search_path=public as $f$
declare n int;
begin
  select coalesce(max(substring(code from '^CL-([0-9]+)$')::int), 0) into n from public.nv_clients;
  if to_regclass('public.nv_requests') is not null then
    execute $q$ select greatest($1, coalesce(max(substring(owner_code from '^CL-([0-9]+)$')::int), 0)) from public.nv_requests $q$ into n using n;
  end if;
  return 'CL-' || lpad((n + 1)::text, 4, '0');
end $f$;
revoke all on function public.nv_client_next_code() from public, anon, authenticated;

create or replace function public.nv_req_phone(p text) returns text language sql immutable as $$
  select case
    when d ~ '^9665[0-9]{8}$' then '0' || substr(d, 4)
    when d ~ '^05[0-9]{8}$' then d
    when d ~ '^5[0-9]{8}$' then '0' || d
    else null end
  from (select regexp_replace(translate(coalesce(p, ''), '٠١٢٣٤٥٦٧٨٩', '0123456789'), '[^0-9]', '', 'g') d) x $$;

-- what the front page needs to draw the form: names and choices only, no prices
create or replace function public.nv_price_public() returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare c jsonb;
begin
  if to_regclass('public.nv_price_cfg') is null then return jsonb_build_object('ok', false); end if;
  c := public.nv_price_cur();
  return jsonb_build_object('ok', true, 'currency', c->>'currency', 'vat', c->'vat',
    'kinds', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l')), '{}') from jsonb_each(c->'kinds') x(k, v) where coalesce((v->>'on')::boolean, true)),
    'sizes', (select coalesce(jsonb_agg(k order by (c->'service'->'bld'->>k)::numeric desc, k), '[]') from jsonb_object_keys(c->'service'->'bld') k),
    'modules', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l')), '{}') from jsonb_each(c->'rent'->'modules') x(k, v) where coalesce((v->>'on')::boolean, true)),
    'reports', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l')), '{}') from jsonb_each(c->'service'->'reports') x(k, v)),
    'users_incl', c->'rent'->'users_incl', 'yearly', c->'rent'->'yearly', 'terms', c->'rent'->'terms', 'vol', c->'service'->'vol', 'min_total', c->'min_total');
end $f$;

-- the clean input a visitor may send (anything else is dropped)
create or replace function public.nv_req_input(i jsonb) returns jsonb language plpgsql immutable as $f$
declare o jsonb := '{}'; b jsonb := '{}'; k text; v jsonb;
begin
  if jsonb_typeof(i) is distinct from 'object' then raise exception 'invalid request'; end if;
  o := jsonb_build_object('mode', case when i->>'mode' = 'rent' then 'rent' else 'service' end,
    'kind', left(coalesce(i->>'kind', 'baseline'), 30),
    'levels', least(6, greatest(1, coalesce(public.nv_price_num(i->'levels', 4), 4)))::int,
    'assets', least(10000000, greatest(0, coalesce(public.nv_price_num(i->'assets', 0), 0)))::bigint,
    'labels', least(10000000, greatest(0, coalesce(public.nv_price_num(i->'labels', 0), 0)))::bigint);
  if o->>'mode' = 'rent' then
    o := o || jsonb_build_object('users', least(100000, greatest(0, coalesce(public.nv_price_num(i->'users', 0), 0)))::int,
      'months', least(60, greatest(1, coalesce(public.nv_price_num(i->'months', 12), 12)))::int,
      'billing', case when i->>'billing' = 'year' then 'year' else 'month' end,
      'modules', coalesce((select jsonb_agg(distinct x) from jsonb_array_elements_text(case when jsonb_typeof(i->'modules') = 'array' then i->'modules' else '[]' end) x where x ~ '^[a-z0-9_]{1,30}$'), '[]'));
  else
    if jsonb_typeof(i->'buildings') = 'object' then
      for k, v in select * from jsonb_each(i->'buildings') loop
        if length(k) <= 30 and public.nv_price_num(v, 0) > 0 then b := b || jsonb_build_object(k, least(100000, floor(public.nv_price_num(v, 0)))::int); end if;
      end loop;
    end if;
    o := o || jsonb_build_object('buildings', b, 'far', least(100000, greatest(0, coalesce(public.nv_price_num(i->'far', 0), 0)))::int,
      'reports', left(coalesce(i->>'reports', ''), 30), 'view_months', least(60, greatest(0, coalesce(public.nv_price_num(i->'view_months', 0), 0)))::int);
  end if;
  return o;
end $f$;

-- the live price on the front page (anon). Pure computation from the current table.
create or replace function public.nv_price_quote(i jsonb) returns jsonb language plpgsql stable security definer set search_path=public as $f$
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available'; end if;
  return public.nv_price_calc(public.nv_price_cur(), public.nv_req_input(i));
end $f$;

-- a visitor sends his request (anon): checked, rate limited, priced by the server
create or replace function public.nv_request_new(p jsonb) returns jsonb language plpgsql security definer set search_path=public, extensions as $f$
declare v_name text := btrim(coalesce(p->>'name', '')); v_email text := lower(btrim(coalesce(p->>'email', ''))); v_phone text := public.nv_req_phone(p->>'phone');
  v_in jsonb; v_q jsonb; v_owner text; v_cl uuid; v_code text; v_tok text; v_id uuid; v_ver int := 0; v_old boolean := false; u uuid;
begin
  if to_regclass('public.nv_requests') is null then raise exception 'requests not available'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid request'; end if;
  if coalesce(p->>'website', '') <> '' then return jsonb_build_object('ok', true); end if;
  if length(v_name) not between 2 and 120 then raise exception 'name required'; end if;
  if length(v_email) > 160 or v_email !~ '^[^@\s]+@[^@\s]+\.[a-z]{2,}$' then raise exception 'invalid email'; end if;
  if v_phone is null then raise exception 'invalid phone'; end if;
  if (select count(*) from public.nv_requests where created_at > now() - interval '1 day' and (lower(email) = v_email or phone = v_phone)) >= 5 then raise exception 'too many requests'; end if;
  if (select count(*) from public.nv_requests where created_at > now() - interval '1 hour') >= 120 then raise exception 'busy'; end if;
  v_in := public.nv_req_input(coalesce(p->'input', '{}'));
  v_q := public.nv_price_calc(public.nv_price_cur(), v_in);
  begin select ver into v_ver from public.nv_price_cfg limit 1; exception when others then v_ver := 0; end;
  perform pg_advisory_xact_lock(hashtext('nv_client_code'));
  select id, code into v_cl, v_owner from public.nv_clients where lower(email) = v_email and code is not null order by created_at limit 1;
  if v_owner is null then select owner_code into v_owner from public.nv_requests where lower(email) = v_email order by created_at limit 1; end if;
  v_old := v_owner is not null;
  if v_owner is null then v_owner := public.nv_client_next_code(); end if;
  perform pg_advisory_xact_lock(hashtext('nv_request_code'));
  select 'RQ-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-' || lpad((coalesce(max(substring(code from '^RQ-\d{4}-(\d+)$')::int), 0) + 1)::text, 4, '0')
    into v_code from public.nv_requests where code like 'RQ-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-%';
  v_tok := encode(gen_random_bytes(32), 'hex');
  insert into public.nv_requests(code, token, owner_code, client_id, name, company, email, phone, city, mode, kind, input, quote, price_ver, source)
  values (v_code, v_tok, v_owner, v_cl, v_name, left(btrim(coalesce(p->>'company', '')), 160), v_email, v_phone, left(btrim(coalesce(p->>'city', '')), 80),
    v_in->>'mode', v_in->>'kind', v_in, v_q, coalesce(v_ver, 0), left(coalesce(nullif(p->>'source', ''), 'calc'), 40))
  returning id into v_id;
  -- tell the platform owner(s); a notification never blocks the request
  begin
    for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
      perform public.nv_push_add(u, 'lead', '🧮 طلب سعر جديد ' || v_code, v_name || coalesce(' — ' || nullif(left(btrim(coalesce(p->>'company', '')), 60), ''), '') || ' — ' || (v_q->>'total') || ' ' || coalesce(v_q->>'currency', 'SAR'), '#admin/requests', 'req-' || v_code);
    end loop;
  exception when others then null; end;
  return jsonb_build_object('ok', true, 'id', v_id, 'code', v_code, 'owner_code', v_owner, 'owner_known', v_old, 'token', v_tok, 'quote', v_q);
end $f$;

-- the client's private link (anon, by token): his request and its price — the request page itself comes in NV126
create or replace function public.nv_request_view(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r record;
begin
  if to_regclass('public.nv_requests') is null or coalesce(p_token, '') !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  execute 'select * from public.nv_requests where token = $1' into r using p_token;
  if r.id is null then raise exception 'invalid link'; end if;
  execute 'update public.nv_requests set seen_at = now() where id = $1 and seen_at is null' using r.id;
  return jsonb_build_object('code', r.code, 'owner_code', r.owner_code, 'name', r.name, 'company', r.company, 'email', r.email, 'phone', r.phone, 'city', r.city,
    'mode', r.mode, 'kind', r.kind, 'input', r.input, 'quote', r.quote, 'status', r.status, 'created_at', r.created_at);
end $f$;

-- service role (solvix-mail kind «request»): the welcome mail, once, within 30 minutes
create or replace function public.nv_request_mail_claim(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r record;
begin
  execute 'update public.nv_requests set mailed_at = now() where id = $1 and mailed_at is null and created_at > now() - interval ''30 minutes'' returning *' into r using p_id;
  if r.id is null then return null; end if;
  return jsonb_build_object('to', r.email, 'name', r.name, 'company', r.company, 'code', r.code, 'owner_code', r.owner_code, 'token', r.token,
    'mode', r.mode, 'kind', r.kind, 'total', r.quote->'total', 'currency', r.quote->'currency', 'contact', coalesce((select data->'contact' from public.nv_settings limit 1), '{}'));
end $f$;

-- the platform team: list and follow
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', id, 'code', code, 'owner_code', owner_code, 'client_id', client_id, 'name', name, 'company', company,
      'email', email, 'phone', phone, 'city', city, 'mode', mode, 'kind', kind, 'input', input, 'total', quote->'total', 'quote', quote, 'price_ver', price_ver,
      'status', status, 'note', note, 'mailed', mailed_at is not null, 'seen_at', seen_at, 'created_at', created_at, 'handled_at', handled_at) order by created_at desc), '[]')
    from public.nv_requests where created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

create or replace function public.nv_request_set(p_id uuid, p_status text, p_note text default null) returns jsonb language plpgsql security definer set search_path=public as $f$
declare n int;
begin
  if not coalesce(public.nv_plat('leads', true), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  if p_status not in ('new','contacted','quoted','won','lost','cancelled') then raise exception 'invalid status'; end if;
  execute 'update public.nv_requests set status = $2, note = coalesce(left($3, 2000), note), handled_by = auth.uid(), handled_at = now(), updated_at = now() where id = $1'
    using p_id, p_status, p_note;
  get diagnostics n = row_count;
  if n = 0 then raise exception 'not found'; end if;
  return jsonb_build_object('ok', true);
end $f$;

do $g$ begin
  revoke all on function public.nv_req_input(jsonb) from public, anon, authenticated;
  revoke all on function public.nv_request_mail_claim(uuid) from public, anon, authenticated;
  grant execute on function public.nv_request_mail_claim(uuid) to service_role;
  revoke all on function public.nv_price_public() from public;
  revoke all on function public.nv_price_quote(jsonb) from public;
  revoke all on function public.nv_request_new(jsonb) from public;
  revoke all on function public.nv_request_view(text) from public;
  grant execute on function public.nv_price_public(), public.nv_price_quote(jsonb), public.nv_request_new(jsonb), public.nv_request_view(text) to anon, authenticated;
  revoke all on function public.nv_requests_list(int) from public, anon;
  revoke all on function public.nv_request_set(uuid, text, text) from public, anon;
  grant execute on function public.nv_requests_list(int), public.nv_request_set(uuid, text, text) to authenticated;
end $g$;
