-- NV126 — the client's request page (#req/<token>) (PROVIDER / site project; tables only where nv_clients exists).
-- With his private link the client edits his project data (working mode, kind, levels, counts, project name / city / start / notes),
-- downloads the protected templates his project needs (NV124, by kind and working mode), fills and uploads them. Each upload is
-- checked by nv_xtpl_check (NV124) on the server; a good file is stored and DRIVES the price: the buildings file sets the buildings
-- by size and the far ones, the asset register sets the asset count. The quote is always recomputed by nv_price_calc (NV123).

do $m$ begin
if to_regclass('public.nv_requests') is null then return; end if;
alter table public.nv_requests add column if not exists project jsonb not null default '{}';
alter table public.nv_requests add column if not exists ready_at timestamptz;
alter table public.nv_requests add column if not exists edits int not null default 0;
alter table public.nv_requests add column if not exists typed jsonb;  -- what the client typed; input = typed + what the good files say
create table if not exists public.nv_request_files(
  request_id uuid not null references public.nv_requests(id) on delete cascade,
  tpl_id text not null,
  ver int not null,
  file_name text not null default '',
  ok boolean not null,
  structure text not null,
  msg text not null default '',
  rows int not null default 0,
  bad_rows int not null default 0,
  total_errors int not null default 0,
  errors jsonb not null default '[]',
  tally jsonb not null default '{}',
  ids jsonb not null default '[]',
  data jsonb,
  tries int not null default 1,
  at timestamptz not null default now(),
  primary key (request_id, tpl_id));
alter table public.nv_request_files enable row level security;
revoke all on public.nv_request_files from public, anon, authenticated;
create table if not exists public.nv_request_uploads(request_id uuid not null, at timestamptz not null default now());
create index if not exists nv_request_uploads_i on public.nv_request_uploads(request_id, at);
alter table public.nv_request_uploads enable row level security;
revoke all on public.nv_request_uploads from public, anon, authenticated;
end $m$;

-- the request of a private link (internal)
create or replace function public.nv_req_by_token(p_token text) returns public.nv_requests language plpgsql stable security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  if coalesce(p_token, '') !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_requests where token = p_token;
  if r.id is null then raise exception 'invalid link'; end if;
  return r;
end $f$;

-- the templates a request needs: active, offered for its working mode, and not «no» for its kind
create or replace function public.nv_req_tpls(p_mode text, p_kind text) returns jsonb language sql stable security definer set search_path=public as $$
  select coalesce(jsonb_agg(public.nv_xtpl_def(id) || jsonb_build_object('need', use->>p_kind) order by ord, id), '[]')
  from public.nv_xtpl where active and p_mode = any(modes) and coalesce(use->>p_kind, 'no') in ('req','opt') $$;

-- the input with what the good files say (buildings by size + far from the buildings file, assets from the asset register)
create or replace function public.nv_req_apply(p_id uuid, p_in jsonb) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare i jsonb := p_in; f record; s text; n int; b jsonb := '{}'; d jsonb; qi int;
begin
  if i->>'mode' = 'service' then
    select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'buildings' and ok;
    if f.request_id is not null then
      for s, n in select k, (v)::int from jsonb_each_text(coalesce(f.tally->'size', '{}')) x(k, v) loop b := b || jsonb_build_object(s, n); end loop;
      i := i || jsonb_build_object('buildings', b, 'far', coalesce((f.tally->'far'->>'نعم')::int, 0), 'from_file', jsonb_build_object('buildings', f.rows));
    end if;
  end if;
  select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'assets' and ok;
  if f.request_id is not null then
    d := public.nv_xtpl_def('assets');
    select i2 - 1 into qi from jsonb_array_elements(d->'cols') with ordinality x(c, i2) where c->>'k' = 'qty';
    i := i || jsonb_build_object('assets', coalesce((select sum(greatest(1, coalesce(nullif(r->>qi, '')::numeric, 1))) from jsonb_array_elements(f.data) r), f.rows))
          || jsonb_build_object('from_file', coalesce(i->'from_file', '{}') || jsonb_build_object('assets', f.rows));
  end if;
  return i;
end $f$;

-- what the page shows (anon, by link)
create or replace function public.nv_request_page(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; t jsonb; fl jsonb; need int; good int;
begin
  r := public.nv_req_by_token(p_token);
  update public.nv_requests set seen_at = coalesce(seen_at, now()) where id = r.id;
  t := public.nv_req_tpls(r.mode, r.kind);
  select coalesce(jsonb_object_agg(tpl_id, jsonb_build_object('ver', ver, 'file_name', file_name, 'ok', ok, 'structure', structure, 'msg', msg, 'rows', rows, 'bad_rows', bad_rows,
      'total_errors', total_errors, 'errors', errors, 'tally', tally, 'at', at, 'stale', ver <> coalesce((public.nv_xtpl_def(tpl_id)->>'ver')::int, ver))), '{}')
    into fl from public.nv_request_files where request_id = r.id;
  select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and coalesce((fl->(x->>'id')->>'ok')::boolean, false))
    into need, good from jsonb_array_elements(t) x;
  return jsonb_build_object('code', r.code, 'owner_code', r.owner_code, 'name', r.name, 'company', r.company, 'email', r.email, 'phone', r.phone, 'city', r.city,
    'mode', r.mode, 'kind', r.kind, 'input', r.input, 'typed', coalesce(r.typed, r.input), 'quote', r.quote, 'status', r.status, 'project', r.project, 'created_at', r.created_at,
    'editable', r.status in ('new','contacted','quoted'), 'templates', t, 'files', fl, 'need', need, 'good', good, 'ready', need = good);
end $f$;

-- recompute and store the price after any change; tell the platform owners once when every required file is good
create or replace function public.nv_req_reprice(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; i jsonb; q jsonb; need int; good int; v int := 0; u uuid;
begin
  select * into r from public.nv_requests where id = p_id;
  i := public.nv_req_apply(r.id, public.nv_req_input(coalesce(r.typed, r.input)));
  begin q := public.nv_price_calc(public.nv_price_cur(), public.nv_req_input(i)); exception when others then q := r.quote || jsonb_build_object('error', sqlerrm); end;
  begin select ver into v from public.nv_price_cfg limit 1; exception when others then v := 0; end;
  select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and exists(select 1 from public.nv_request_files f where f.request_id = r.id and f.tpl_id = x->>'id' and f.ok))
    into need, good from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x;
  update public.nv_requests set input = i, quote = q, price_ver = coalesce(v, 0), updated_at = now(),
    ready_at = case when need = good then coalesce(ready_at, now()) else null end where id = r.id;
  if need = good and r.ready_at is null and need > 0 then
    begin
      for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
        perform public.nv_push_add(u, 'lead', '📎 اكتملت ملفات الطلب ' || r.code, r.name || ' — ' || coalesce(q->>'total', '') || ' ' || coalesce(q->>'currency', 'SAR'), '#admin/requests', 'reqok-' || r.code);
      end loop;
    exception when others then null; end;
  end if;
  return q;
end $f$;

-- the client edits his project data (anon, by link): the input is cleaned, the file counts win, the price is recomputed
create or replace function public.nv_request_update(p_token text, p jsonb) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; i jsonb; pr jsonb := '{}'; k text;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  if r.edits >= 300 then raise exception 'too many changes'; end if;
  if jsonb_typeof(p->'input') = 'object' then
    i := public.nv_req_input(p->'input');
    perform public.nv_price_calc(public.nv_price_cur(), i);  -- refuse an input that cannot be priced (kind off, nothing to price…)
  else i := coalesce(r.typed, public.nv_req_input(r.input)); end if;
  if jsonb_typeof(p->'project') = 'object' then
    for k in select unnest(array['name','city','start','notes','sites']) loop
      if coalesce(p->'project'->>k, '') <> '' then pr := pr || jsonb_build_object(k, left(btrim(p->'project'->>k), case when k = 'notes' then 2000 else 160 end)); end if;
    end loop;
    if pr ? 'start' and (pr->>'start') !~ '^\d{4}-\d{2}-\d{2}$' then pr := pr - 'start'; end if;
  else pr := r.project; end if;
  update public.nv_requests set typed = i, input = i, mode = i->>'mode', kind = i->>'kind', project = pr, edits = edits + 1, updated_at = now() where id = r.id;
  perform public.nv_req_reprice(r.id);
  return public.nv_request_page(p_token);
end $f$;

-- the client uploads a filled template (anon, by link): checked by nv_xtpl_check, stored, and the price follows
create or replace function public.nv_request_upload(p_token text, p_tpl text, p jsonb) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; t jsonb; chk jsonb; bld jsonb; v_ok boolean; a jsonb; d jsonb;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  select x into t from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x where x->>'id' = p_tpl;
  if t is null then raise exception 'template not needed'; end if;
  if (select count(*) from public.nv_request_uploads where request_id = r.id and at > now() - interval '1 day') >= 60 then raise exception 'too many uploads'; end if;
  if pg_column_size(p) > 12000000 then raise exception 'file too large'; end if;
  insert into public.nv_request_uploads(request_id) values (r.id);
  select to_jsonb(coalesce(ids, '[]')) into bld from public.nv_request_files where request_id = r.id and tpl_id = 'buildings' and ok;
  chk := public.nv_xtpl_check(jsonb_build_object('meta', p->'meta', 'sheet', p->'sheet', 'headers', p->'headers', 'rows', p->'rows',
    'ctx', jsonb_build_object('req', r.code) || case when p_tpl <> 'buildings' and bld is not null then jsonb_build_object('buildings', bld) else '{}' end));
  v_ok := coalesce((chk->>'ok')::boolean, false);
  insert into public.nv_request_files(request_id, tpl_id, ver, file_name, ok, structure, msg, rows, bad_rows, total_errors, errors, tally, ids, data)
  values (r.id, p_tpl, coalesce((chk->>'ver')::int, (t->>'ver')::int), left(coalesce(p->>'file', ''), 200), v_ok, coalesce(chk->>'structure', 'error'), coalesce(chk->>'msg', ''),
    coalesce((chk->>'rows')::int, 0), coalesce((chk->>'bad_rows')::int, 0), coalesce((chk->>'total_errors')::int, 0), coalesce(chk->'errors', '[]'), coalesce(chk->'tally', '{}'),
    case when v_ok then coalesce(chk->'ids', '[]') else '[]' end, case when v_ok then p->'rows' end)
  on conflict (request_id, tpl_id) do update set ver = excluded.ver, file_name = excluded.file_name, ok = excluded.ok, structure = excluded.structure, msg = excluded.msg,
    rows = excluded.rows, bad_rows = excluded.bad_rows, total_errors = excluded.total_errors, errors = excluded.errors, tally = excluded.tally, ids = excluded.ids,
    data = excluded.data, tries = public.nv_request_files.tries + 1, at = now();
  -- a new buildings file: the stored asset register is checked again against its buildings
  if p_tpl = 'buildings' and v_ok then
    select data into d from public.nv_request_files where request_id = r.id and tpl_id = 'assets' and ok;
    if d is not null then
      a := public.nv_xtpl_def('assets');
      chk := public.nv_xtpl_check(jsonb_build_object('meta', jsonb_build_object('id', 'assets', 'ver', a->'ver', 'fp', a->>'fp', 'req', r.code), 'sheet', a->>'sheet',
        'headers', (select jsonb_agg(c->'h' order by n) from jsonb_array_elements(a->'cols') with ordinality x(c, n)), 'rows', d,
        'ctx', jsonb_build_object('req', r.code, 'buildings', (select ids from public.nv_request_files where request_id = r.id and tpl_id = 'buildings'))));
      update public.nv_request_files set ok = coalesce((chk->>'ok')::boolean, false), structure = coalesce(chk->>'structure', 'error'),
        msg = case when coalesce((chk->>'ok')::boolean, false) then msg else 'أُعيد فحص السجل بعد تغيير ملف المباني: ' || coalesce(chk->>'msg', '') end,
        bad_rows = coalesce((chk->>'bad_rows')::int, 0), total_errors = coalesce((chk->>'total_errors')::int, 0), errors = coalesce(chk->'errors', '[]'),
        data = case when coalesce((chk->>'ok')::boolean, false) then data end
      where request_id = r.id and tpl_id = 'assets';
    end if;
  end if;
  perform public.nv_req_reprice(r.id);
  return public.nv_request_page(p_token) || jsonb_build_object('check', chk - 'ids');
end $f$;

create or replace function public.nv_request_file_del(p_token text, p_tpl text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  delete from public.nv_request_files where request_id = r.id and tpl_id = p_tpl;
  perform public.nv_req_reprice(r.id);
  return public.nv_request_page(p_token);
end $f$;

-- the platform team: the list adds the project, the files and readiness; a stored file can be read back
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'code', q.code, 'owner_code', q.owner_code, 'client_id', q.client_id, 'name', q.name, 'company', q.company,
      'email', q.email, 'phone', q.phone, 'city', q.city, 'mode', q.mode, 'kind', q.kind, 'input', q.input, 'total', q.quote->'total', 'quote', q.quote, 'price_ver', q.price_ver,
      'status', q.status, 'note', q.note, 'mailed', q.mailed_at is not null, 'seen_at', q.seen_at, 'created_at', q.created_at, 'handled_at', q.handled_at,
      'project', q.project, 'ready_at', q.ready_at,
      'files', (select coalesce(jsonb_agg(jsonb_build_object('tpl', f.tpl_id, 'ok', f.ok, 'rows', f.rows, 'errors', f.total_errors, 'at', f.at, 'file', f.file_name) order by f.tpl_id), '[]')
                from public.nv_request_files f where f.request_id = q.id)) order by q.created_at desc), '[]')
    from public.nv_requests q where q.created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

create or replace function public.nv_request_file_get(p_id uuid, p_tpl text) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare f record; d jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into f from public.nv_request_files where request_id = p_id and tpl_id = p_tpl;
  if f.request_id is null then raise exception 'not found'; end if;
  d := public.nv_xtpl_def(p_tpl);
  return jsonb_build_object('tpl', p_tpl, 'ver', f.ver, 'ok', f.ok, 'file', f.file_name, 'sheet', d->>'sheet',
    'headers', (select jsonb_agg(c->'h' order by n) from jsonb_array_elements(d->'cols') with ordinality x(c, n)), 'rows', coalesce(f.data, '[]'), 'errors', f.errors);
end $f$;

do $g$ begin
  revoke all on function public.nv_req_by_token(text), public.nv_req_tpls(text, text), public.nv_req_apply(uuid, jsonb), public.nv_req_reprice(uuid) from public, anon, authenticated;
  revoke all on function public.nv_request_page(text), public.nv_request_update(text, jsonb), public.nv_request_upload(text, text, jsonb), public.nv_request_file_del(text, text) from public;
  grant execute on function public.nv_request_page(text), public.nv_request_update(text, jsonb), public.nv_request_upload(text, text, jsonb), public.nv_request_file_del(text, text) to anon, authenticated;
  revoke all on function public.nv_request_file_get(uuid, text) from public, anon;
  grant execute on function public.nv_request_file_get(uuid, text) to authenticated;
end $g$;
