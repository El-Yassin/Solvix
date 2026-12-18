-- NV128 — a paid price request becomes a client: the platform owner approves it, then prepares the client's space (PROVIDER / site
-- project; does nothing in a client database: everything is guarded by nv_requests / nv_clients).
-- 1) Approve: only the platform owner, only a «paid» request (nv_request_approve). Nothing is created by the payment alone.
-- 2) Prepare: the owner creates an empty Supabase project for the client (solvix_setup.sql run in it) and gives its address and keys;
--    client-manager «create» with request_id makes the nv_clients row from the request draft (nv_request_draft) and links it
--    (nv_request_client_link_svc) BEFORE the database is prepared: the client keeps the owner code CL-#### he got with his first request,
--    his tax data, his contract and his invoice. An owner who already has a client account is linked to it instead (no new database).
-- 3) After provisioning the page registers the project (NV98 registry, kind of the request), sends it to the client database and
--    imports the buildings of his uploaded file (client-manager project_push / schools_import), then nv_request_done records it.
-- Idempotent: safe to run again.

do $m$ begin
if to_regclass('public.nv_requests') is null or to_regclass('public.nv_clients') is null then return; end if;
alter table public.nv_requests add column if not exists approved_at timestamptz;
alter table public.nv_requests add column if not exists approved_by uuid;
alter table public.nv_requests add column if not exists approved_name text;
alter table public.nv_requests add column if not exists approve_note text;
alter table public.nv_requests add column if not exists linked_at timestamptz;
alter table public.nv_requests add column if not exists provisioned_at timestamptz;
alter table public.nv_requests add column if not exists cproj_id uuid;
end $m$;

-- the request's contract dates (accepted contract terms, else the same rule as the order: start = project start or today)
create or replace function public.nv_req_dates(r public.nv_requests) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare t jsonb; q public.nv_quotes; s date; e date; today date := (now() at time zone 'Asia/Riyadh')::date;
begin
  select terms into t from public.nv_contracts where id = r.contract_id and status = 'accepted';
  if t is not null and nullif(t->>'starts_at', '') is not null then return jsonb_build_object('starts_at', t->>'starts_at', 'ends_at', t->>'ends_at'); end if;
  select * into q from public.nv_quotes where id = r.quote_id;
  s := case when coalesce(q.project->>'start', r.project->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$' then coalesce(q.project->>'start', r.project->>'start')::date end;
  if s is null or s < today then s := today; end if;
  e := case when r.mode = 'rent' then s + make_interval(months => greatest(1, coalesce((coalesce(q.input, r.input)->>'months')::int, 12)))
    else s + make_interval(months => 3 + greatest(0, coalesce((coalesce(q.input, r.input)->>'view_months')::int, 0))) end;
  return jsonb_build_object('starts_at', s, 'ends_at', e);
end $f$;

-- the owner approves preparing the space of a paid request
create or replace function public.nv_request_approve(p_id uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into r from public.nv_requests where id = p_id for update;
  if r.id is null then raise exception 'not found'; end if;
  if r.status <> 'paid' then raise exception 'request not paid'; end if;
  update public.nv_requests set approved_at = coalesce(approved_at, now()), approved_by = coalesce(approved_by, auth.uid()),
    approved_name = coalesce(approved_name, (select coalesce(nullif(name, ''), email) from public.nv_staff where user_id = auth.uid())),
    approve_note = coalesce(left(nullif(btrim(p_note), ''), 1000), approve_note), updated_at = now() where id = r.id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_requests', 'APPROVE', r.id::text, jsonb_build_object('code', r.code, 'note', p_note));
  return public.nv_request_draft(p_id);
end $f$;

-- what the preparation dialog starts from (the owner can change every value before creating the client)
create or replace function public.nv_request_draft(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes; d jsonb; f record; i jsonb; c record; k record; nb int := 0;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into r from public.nv_requests where id = p_id;
  if r.id is null then raise exception 'not found'; end if;
  select * into q from public.nv_quotes where id = r.quote_id;
  i := coalesce(q.input, r.input, '{}');
  d := public.nv_req_dates(r);
  select rows into nb from public.nv_request_files where request_id = r.id and tpl_id = 'buildings' and ok;
  select id, name, code, email, status, provisioned_at into c from public.nv_clients
    where id = r.client_id or lower(email) = lower(r.email) or code = r.owner_code order by (id = r.client_id) desc nulls last, created_at limit 1;
  select no, status, accepted_at into k from public.nv_contracts where id = r.contract_id;
  return jsonb_build_object('id', r.id, 'code', r.code, 'owner_code', r.owner_code, 'status', r.status, 'mode', r.mode, 'kind', r.kind,
    'approved_at', r.approved_at, 'approved_name', r.approved_name, 'linked_at', r.linked_at, 'provisioned_at', r.provisioned_at, 'client_id', r.client_id, 'cproj_id', r.cproj_id,
    'quote', jsonb_build_object('no', q.no, 'total', q.quote->'total', 'after', q.quote->'after'), 'contract', case when k.no is not null then jsonb_build_object('no', k.no, 'status', k.status) end,
    'buildings_rows', coalesce(nb, 0),
    'existing', case when c.id is not null then jsonb_build_object('id', c.id, 'name', c.name, 'code', c.code, 'email', c.email, 'status', c.status, 'provisioned', c.provisioned_at is not null) end,
    'client', jsonb_build_object('name', coalesce(nullif(r.buyer->>'legal', ''), nullif(r.company, ''), r.name), 'contact_name', r.name, 'email', lower(r.email), 'phone', r.phone,
      'plan', 'custom', 'starts_at', d->>'starts_at', 'ends_at', d->>'ends_at', 'grace_days', 7,
      'max_assets', case when r.mode = 'rent' then nullif((i->>'assets')::int, 0) end,
      'max_schools', case when r.mode = 'rent' and coalesce(nb, 0) > 0 then nb end,
      'max_staff', case when r.mode = 'rent' then greatest(1, coalesce((i->>'users')::int, 0)) end,
      'max_projects', 1, 'max_client', case when r.mode = 'service' then 2 end, 'signoff', r.mode = 'service',
      'modules', case when r.mode = 'rent' and jsonb_typeof(i->'modules') = 'array' and jsonb_array_length(i->'modules') > 0 then (select jsonb_object_agg(m, true) from jsonb_array_elements_text(i->'modules') m) end,
      'vat_no', coalesce(r.buyer->>'vat_no', ''), 'cr_no', coalesce(r.buyer->>'cr_no', ''), 'address', coalesce(r.buyer->>'address', ''), 'city', coalesce(nullif(r.buyer->>'city', ''), r.city, '')),
    'project', jsonb_build_object('code', r.code, 'name', coalesce(nullif(r.project->>'name', ''), 'مشروع ' || r.code), 'kind', coalesce(r.kind, 'baseline'),
      'starts_on', d->>'starts_at', 'ends_on', d->>'ends_at', 'notes', coalesce(r.project->>'notes', '')));
end $f$;

-- link a paid, approved request to a client: the owner code, the tax data, the contract and the invoices follow (internal)
create or replace function public.nv_request_link_do(p_request uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; c public.nv_clients;
begin
  select * into r from public.nv_requests where id = p_request for update;
  if r.id is null then raise exception 'not found'; end if;
  if r.status not in ('paid','won') then raise exception 'request not paid'; end if;
  if r.approved_at is null then raise exception 'request not approved'; end if;
  if r.client_id is not null and r.client_id <> p_client and r.linked_at is not null then raise exception 'request linked to another client'; end if;
  select * into c from public.nv_clients where id = p_client for update;
  if c.id is null then raise exception 'client not found'; end if;
  -- the owner code he got with his first request (unless the client already carries another one, or it belongs to someone else)
  if c.code is distinct from r.owner_code and not exists(select 1 from public.nv_clients x where x.code = r.owner_code and x.id <> c.id)
     and (c.code is null or c.created_at > now() - interval '1 day') then
    update public.nv_clients set code = r.owner_code where id = c.id;
  end if;
  begin
    update public.nv_clients set vat_no = case when coalesce(vat_no, '') = '' then coalesce(r.buyer->>'vat_no', '') else vat_no end,
      cr_no = case when coalesce(cr_no, '') = '' then coalesce(r.buyer->>'cr_no', '') else cr_no end,
      address = case when coalesce(address, '') = '' then coalesce(r.buyer->>'address', '') else address end,
      city = case when coalesce(city, '') = '' then coalesce(nullif(r.buyer->>'city', ''), r.city, '') else city end where id = c.id;
  exception when undefined_column then null; end;
  update public.nv_contracts set client_id = c.id where request_id = r.id and client_id is null;
  update public.nv_invoices set client_id = c.id where request_id = r.id and client_id is null;
  if r.contract_id is not null and exists(select 1 from public.nv_contracts where id = r.contract_id and status = 'accepted') then
    begin update public.nv_clients set contract_id = r.contract_id where id = c.id and contract_id is null; exception when undefined_column then null; end;
  end if;
  update public.nv_requests set client_id = c.id, status = 'won', linked_at = coalesce(linked_at, now()), handled_at = now(), updated_at = now() where id = r.id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_requests', 'LINK_CLIENT', r.id::text, jsonb_build_object('code', r.code, 'client', c.id, 'owner_code', r.owner_code));
  return jsonb_build_object('ok', true, 'client_id', c.id, 'code', (select code from public.nv_clients where id = c.id));
end $f$;
-- the platform owner links to an existing client (no new database)
create or replace function public.nv_request_client_link(p_request uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  return public.nv_request_link_do(p_request, p_client);
end $f$;
-- client-manager «create» with request_id (service role), right after the client row is made
create or replace function public.nv_request_client_link_svc(p_request uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
begin return public.nv_request_link_do(p_request, p_client); end $f$;

-- the buildings of the request's good file in the client-manager «schools_import» shape
create or replace function public.nv_request_buildings(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare f record; d jsonb; ks text[]; o jsonb := '[]'; x jsonb; n int := 0;
  g text;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'buildings' and ok;
  if f.request_id is null or f.data is null then return '[]'; end if;
  d := public.nv_xtpl_def('buildings');
  select array_agg(c->>'k' order by w) into ks from jsonb_array_elements(d->'cols') with ordinality z(c, w);
  for x in select * from jsonb_array_elements(f.data) loop
    n := n + 1;
    o := o || jsonb_build_array((select jsonb_object_agg(ks[w], btrim(coalesce(v #>> '{}', ''))) from jsonb_array_elements(x) with ordinality y(v, w) where w <= array_length(ks, 1)) || jsonb_build_object('row', n + 1));
  end loop;
  -- what schools_import reads: ident, name, moe, site, district, city, description (+ size and floors in the description), lat, lng
  return (select coalesce(jsonb_agg(jsonb_build_object('row', b->'row', 'ident', b->>'ident', 'name', b->>'name', 'moe', coalesce(b->>'moe', ''), 'site', coalesce(b->>'site', ''),
      'district', coalesce(b->>'district', ''), 'city', coalesce(b->>'city', ''), 'lat', nullif(b->>'lat', ''), 'lng', nullif(b->>'lng', ''),
      'description', btrim(concat_ws(' · ', nullif(b->>'description', ''), case when coalesce(b->>'size', '') <> '' then 'الحجم: ' || (b->>'size') end,
        case when coalesce(b->>'floors', '') <> '' then 'الأدوار: ' || (b->>'floors') end, case when coalesce(b->>'area', '') <> '' then 'المساحة: ' || (b->>'area') || ' م²' end,
        case when coalesce(b->>'rep', '') <> '' then 'ممثل المبنى: ' || (b->>'rep') || coalesce(' ' || nullif(b->>'rep_phone', ''), '') end)))), '[]') from jsonb_array_elements(o) b);
end $f$;

-- the preparation is finished: the registry project of the request
create or replace function public.nv_request_done(p_id uuid, p_cproj uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into r from public.nv_requests where id = p_id for update;
  if r.id is null then raise exception 'not found'; end if;
  if r.linked_at is null or r.client_id is null then raise exception 'request not linked'; end if;
  if p_cproj is not null and not exists(select 1 from public.nv_client_projects where id = p_cproj and client_id = r.client_id) then raise exception 'project not found'; end if;
  update public.nv_requests set provisioned_at = coalesce(provisioned_at, now()), cproj_id = coalesce(p_cproj, cproj_id), updated_at = now() where id = r.id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_requests', 'PROVISIONED', r.id::text, jsonb_build_object('code', r.code, 'client', r.client_id, 'project', p_cproj));
  return public.nv_request_draft(p_id);
end $f$;

-- the client's page tells him where his space is once it is ready (the link only, the password goes by e-mail)
create or replace function public.nv_request_space(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; c record;
begin
  r := public.nv_req_by_token(p_token);
  if r.provisioned_at is null or r.client_id is null then return jsonb_build_object('ready', false, 'approved', r.approved_at is not null); end if;
  select name, email, code, project_url, publishable_key, portal_url, status into c from public.nv_clients where id = r.client_id;
  return jsonb_build_object('ready', c.status = 'active', 'approved', true, 'name', c.name, 'code', c.code,
    'email', regexp_replace(coalesce(c.email, ''), '^(.).*(@.*)$', '\1***\2'), 'project_url', c.project_url, 'publishable_key', c.publishable_key, 'at', r.provisioned_at);
end $f$;

-- the team list adds the approval and the client
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'code', q.code, 'owner_code', q.owner_code, 'client_id', q.client_id, 'name', q.name, 'company', q.company,
      'email', q.email, 'phone', q.phone, 'city', q.city, 'mode', q.mode, 'kind', q.kind, 'input', q.input, 'total', q.quote->'total', 'quote', q.quote, 'price_ver', q.price_ver,
      'status', q.status, 'note', q.note, 'mailed', q.mailed_at is not null, 'seen_at', q.seen_at, 'created_at', q.created_at, 'handled_at', q.handled_at,
      'project', q.project, 'ready_at', q.ready_at,
      'files', (select coalesce(jsonb_agg(jsonb_build_object('tpl', f.tpl_id, 'ok', f.ok, 'rows', f.rows, 'errors', f.total_errors, 'at', f.at, 'file', f.file_name) order by f.tpl_id), '[]')
                from public.nv_request_files f where f.request_id = q.id),
      'remind', q.remind, 'remind_n', q.remind_n, 'saved_at', q.saved_at, 'pay_mode', q.pay_mode, 'ordered_at', q.ordered_at, 'paid_at', q.paid_at, 'buyer', q.buyer,
      'qt', (select jsonb_build_object('no', x.no, 'status', x.status, 'valid_until', x.valid_until, 'total', x.quote->'total') from public.nv_quotes x where x.request_id = q.id order by x.ver desc limit 1),
      'ct', (select jsonb_build_object('no', k.no, 'status', k.status, 'accepted_at', k.accepted_at) from public.nv_contracts k where k.id = q.contract_id),
      'inv', (select jsonb_build_object('no', i.no, 'status', i.status, 'total', i.total, 'paid', i.paid) from public.nv_invoices i where i.id = q.invoice_id),
      'approved_at', q.approved_at, 'approved_name', q.approved_name, 'linked_at', q.linked_at, 'provisioned_at', q.provisioned_at,
      'client', (select jsonb_build_object('id', c.id, 'name', c.name, 'code', c.code, 'status', c.status) from public.nv_clients c where c.id = q.client_id))
      order by q.created_at desc), '[]')
    from public.nv_requests q where q.created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

do $g$ begin
  revoke all on function public.nv_req_dates(public.nv_requests), public.nv_request_link_do(uuid, uuid) from public, anon, authenticated;
  revoke all on function public.nv_request_client_link_svc(uuid, uuid) from public, anon, authenticated;
  grant execute on function public.nv_request_client_link_svc(uuid, uuid) to service_role;
  revoke all on function public.nv_request_approve(uuid, text), public.nv_request_draft(uuid), public.nv_request_client_link(uuid, uuid),
    public.nv_request_buildings(uuid), public.nv_request_done(uuid, uuid), public.nv_requests_list(int) from public, anon;
  grant execute on function public.nv_request_approve(uuid, text), public.nv_request_draft(uuid), public.nv_request_client_link(uuid, uuid),
    public.nv_request_buildings(uuid), public.nv_request_done(uuid, uuid), public.nv_requests_list(int) to authenticated;
  revoke all on function public.nv_request_space(text) from public;
  grant execute on function public.nv_request_space(text) to anon, authenticated;
exception when undefined_function or undefined_table or undefined_object then null;
end $g$;
