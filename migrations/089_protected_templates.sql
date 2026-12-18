-- NV124 — protected Excel templates (PROVIDER / site project; the table only where nv_clients exists).
-- The platform owner defines each template (sheet, columns, what each column accepts, for which project kind / working mode).
-- The platform builds a locked Excel file from it (header and layout locked, a hidden sheet holds template id + version + fingerprint);
-- nv_xtpl_check is the real protection: a file whose structure differs from the CURRENT version is refused, whatever was used to change it,
-- and every row is checked against the column rules. Later the request page (NV126) and provisioning (NV128) call the same check.

do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;
create table if not exists public.nv_xtpl(
  id text primary key check (id ~ '^[a-z0-9_]{2,30}$'),
  title text not null check (length(btrim(title)) between 1 and 80),
  sheet text not null check (length(sheet) between 1 and 31 and sheet !~ '[\[\]:*?/\\]' and sheet <> '_solvix'),
  ord int not null default 100,
  cols jsonb not null,
  use jsonb not null default '{"baseline":"req","validation":"req","reconciliation":"req"}',
  modes text[] not null default array['rent','service'],
  note text check (note is null or length(note) <= 2000),
  ver int not null default 1,
  fp text not null,
  active boolean not null default true,
  builtin boolean not null default false,
  edited boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid,
  updated_name text);
create table if not exists public.nv_xtpl_vers(
  tpl_id text not null references public.nv_xtpl(id) on delete cascade,
  ver int not null,
  def jsonb not null,
  fp text not null,
  note text,
  at timestamptz not null default now(),
  by_name text,
  primary key (tpl_id, ver));
alter table public.nv_xtpl enable row level security;
alter table public.nv_xtpl_vers enable row level security;
revoke all on public.nv_xtpl from public, anon, authenticated;
revoke all on public.nv_xtpl_vers from public, anon, authenticated;
end $m$;

-- the column rules: null = fine, else the bad place («invalid template: <place>»)
create or replace function public.nv_xtpl_cols_ok(c jsonb) returns text language plpgsql immutable as $f$
declare v jsonb; n int := 0; ks text[] := '{}'; hs text[] := '{}'; o jsonb;
begin
  if jsonb_typeof(c) <> 'array' or jsonb_array_length(c) not between 1 and 60 then return 'cols'; end if;
  for v in select * from jsonb_array_elements(c) loop
    n := n + 1;
    if coalesce(v->>'k', '') !~ '^[a-z0-9_]{1,30}$' or (v->>'k') = any(ks) then return 'cols.' || n || '.k'; end if;
    if length(btrim(coalesce(v->>'h', ''))) not between 1 and 60 or btrim(v->>'h') = any(hs) then return 'cols.' || n || '.h'; end if;
    ks := ks || (v->>'k'); hs := hs || btrim(v->>'h');
    if coalesce(v->>'t', '') not in ('text','number','int','date','list','yesno','email','phone') then return 'cols.' || n || '.t'; end if;
    if v->>'t' = 'list' and coalesce(v->>'src', '') = '' then
      if jsonb_typeof(v->'opts') <> 'array' or jsonb_array_length(v->'opts') not between 1 and 200 then return 'cols.' || n || '.opts'; end if;
      for o in select * from jsonb_array_elements(v->'opts') loop
        if jsonb_typeof(o) <> 'string' or length(btrim(o #>> '{}')) not between 1 and 100 then return 'cols.' || n || '.opts'; end if;
      end loop;
    end if;
    if coalesce(v->>'src', '') not in ('', 'sizes') then return 'cols.' || n || '.src'; end if;
    if coalesce(v->>'ref', '') not in ('', 'bld') then return 'cols.' || n || '.ref'; end if;
    if v ? 'len' and public.nv_price_num(v->'len', -1) not between 1 and 2000 then return 'cols.' || n || '.len'; end if;
    if v ? 'min' and jsonb_typeof(v->'min') not in ('number', 'null') then return 'cols.' || n || '.min'; end if;
    if v ? 'max' and jsonb_typeof(v->'max') not in ('number', 'null') then return 'cols.' || n || '.max'; end if;
    if jsonb_typeof(v->'min') = 'number' and jsonb_typeof(v->'max') = 'number' and (v->>'min')::numeric > (v->>'max')::numeric then return 'cols.' || n || '.min'; end if;
    if length(coalesce(v->>'hint', '')) > 200 then return 'cols.' || n || '.hint'; end if;
  end loop;
  return null;
end $f$;

create or replace function public.nv_xtpl_fp(p_id text, p_ver int, p_sheet text, p_cols jsonb) returns text
language sql immutable set search_path = public, extensions as $$
  select encode(digest(p_id || '|' || p_ver || '|' || p_sheet || '|' ||
    coalesce((select string_agg(coalesce(c->>'k','') || ':' || btrim(coalesce(c->>'h','')) || ':' || coalesce(c->>'t',''), '|' order by i)
              from jsonb_array_elements(p_cols) with ordinality x(c, i)), ''), 'sha256'), 'hex') $$;

-- list values of a column: its own options, or the building sizes of the price table (src sizes)
create or replace function public.nv_xtpl_opts(c jsonb) returns text[] language plpgsql stable security definer set search_path = public as $f$
declare r text[];
begin
  if c->>'t' = 'yesno' then return array['نعم','لا']; end if;
  if c->>'t' <> 'list' then return null; end if;
  if c->>'src' = 'sizes' then
    begin select array_agg(k order by (public.nv_price_cur()->'service'->'bld'->>k)::numeric desc, k) into r from jsonb_object_keys(public.nv_price_cur()->'service'->'bld') k;
    exception when others then r := array['كبير','وسط','صغير']; end;
    return r;
  end if;
  select array_agg(btrim(o) order by i) into r from jsonb_array_elements_text(c->'opts') with ordinality x(o, i);
  return r;
end $f$;

-- the full definition the file generator / the checker use (options resolved)
create or replace function public.nv_xtpl_def(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare t record;
begin
  if to_regclass('public.nv_xtpl') is null then return null; end if;
  select * into t from public.nv_xtpl where id = p_id;
  if not found then return null; end if;
  return jsonb_build_object('id', t.id, 'title', t.title, 'sheet', t.sheet, 'ver', t.ver, 'fp', t.fp, 'use', t.use, 'modes', to_jsonb(t.modes), 'note', t.note, 'active', t.active,
    'cols', (select jsonb_agg(c || jsonb_build_object('opts', to_jsonb(public.nv_xtpl_opts(c))) order by i) from jsonb_array_elements(t.cols) with ordinality x(c, i)));
end $f$;
revoke all on function public.nv_xtpl_opts(jsonb) from public, anon, authenticated;
revoke all on function public.nv_xtpl_def(text) from public, anon, authenticated;

/* THE check. p = {meta {id, ver, fp, req}, sheets [names], sheet (the data sheet's name), headers [..], rows [[cell text]] ≤ 20 000,
   ctx {req (the request code the file must carry), buildings [ids the asset file may refer to]}}.
   → {ok, structure ok | not_template | unknown | inactive | old_version | modified | other_request, msg, template, ver, rows, ok_rows, bad_rows,
      errors [{r (Excel row), c (column number), h, m}] ≤ 300, total_errors, tally {col key: {value: n}} (list / yesno columns), ids [first column values] ≤ 20 000} */
create or replace function public.nv_xtpl_check(p jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare d jsonb; m jsonb := coalesce(p->'meta', '{}'); hs jsonb := coalesce(p->'headers', '[]'); rows jsonb := coalesce(p->'rows', '[]');
  cols jsonb; nc int; i int; j int; r jsonb; v text; c jsonb; t text; errs jsonb := '[]'; nerr int := 0; bad int := 0; rowbad boolean;
  seen jsonb := '{}'; tally jsonb := '{}'; bld text[]; ids jsonb := '[]'; opts text[]; num numeric; diff text := ''; n int;
begin
  if jsonb_typeof(rows) <> 'array' or jsonb_array_length(rows) > 20000 then raise exception 'too many rows'; end if;
  if coalesce(m->>'id', '') = '' then
    return jsonb_build_object('ok', false, 'structure', 'not_template', 'msg', 'الملف ليس قالباً من المنصة — نزّل القالب ثم عبّئه');
  end if;
  d := public.nv_xtpl_def(m->>'id');
  if d is null then return jsonb_build_object('ok', false, 'structure', 'unknown', 'msg', 'قالب غير معروف: ' || (m->>'id')); end if;
  if not coalesce((d->>'active')::boolean, true) then return jsonb_build_object('ok', false, 'structure', 'inactive', 'msg', 'هذا القالب متوقف'); end if;
  if public.nv_price_num(m->'ver', -1) <> (d->>'ver')::numeric then
    return jsonb_build_object('ok', false, 'structure', 'old_version', 'template', d->>'id', 'ver', (d->>'ver')::int,
      'msg', 'الملف من إصدار قديم للقالب (' || coalesce(m->>'ver', '?') || ') — نزّل الإصدار الحالي (' || (d->>'ver') || ') وانقل بياناتك إليه');
  end if;
  if coalesce(m->>'fp', '') <> (d->>'fp') then diff := 'بصمة القالب'; end if;
  if coalesce(p->>'sheet', '') <> (d->>'sheet') then diff := diff || case when diff = '' then '' else '، ' end || 'اسم الورقة'; end if;
  cols := d->'cols'; nc := jsonb_array_length(cols);
  if jsonb_typeof(hs) <> 'array' or jsonb_array_length(hs) <> nc then
    diff := diff || case when diff = '' then '' else '، ' end || 'عدد الأعمدة (' || coalesce(jsonb_array_length(hs), 0) || ' بدل ' || nc || ')';
  else
    for i in 0 .. nc - 1 loop
      if btrim(coalesce(hs->>i, '')) <> btrim(cols->i->>'h') then
        diff := diff || case when diff = '' then '' else '، ' end || 'العمود ' || (i + 1) || ' «' || coalesce(hs->>i, '') || '» بدل «' || (cols->i->>'h') || '»';
        exit;
      end if;
    end loop;
  end if;
  if diff <> '' then
    return jsonb_build_object('ok', false, 'structure', 'modified', 'template', d->>'id', 'ver', (d->>'ver')::int,
      'msg', 'تم تعديل شكل القالب (' || diff || ') — نزّل القالب الأصلي وانقل بياناتك إليه دون تغيير الأعمدة');
  end if;
  if coalesce(p->'ctx'->>'req', '') <> '' and coalesce(m->>'req', '') <> (p->'ctx'->>'req') then
    return jsonb_build_object('ok', false, 'structure', 'other_request', 'template', d->>'id', 'msg', 'هذا الملف نُزِّل لطلب آخر — نزّل القالب من صفحة طلبك');
  end if;
  if jsonb_typeof(p->'ctx'->'buildings') = 'array' then select array_agg(btrim(x)) into bld from jsonb_array_elements_text(p->'ctx'->'buildings') x; end if;
  n := jsonb_array_length(rows);
  for i in 0 .. n - 1 loop
    r := rows->i; rowbad := false;
    if jsonb_typeof(r) <> 'array' then continue; end if;
    -- a completely empty row is ignored
    if not exists(select 1 from jsonb_array_elements_text(r) x where btrim(x) <> '') then continue; end if;
    for j in 0 .. nc - 1 loop
      c := cols->j; t := c->>'t'; v := btrim(coalesce(r->>j, ''));
      if v = '' then
        if coalesce((c->>'req')::boolean, false) then rowbad := true; nerr := nerr + 1;
          if jsonb_array_length(errs) < 300 then errs := errs || jsonb_build_object('r', i + 2, 'c', j + 1, 'h', c->>'h', 'm', 'مطلوب'); end if;
        end if;
        continue;
      end if;
      declare e text := null;
      begin
        if t in ('number', 'int') then
          if v !~ '^-?[0-9]+(\.[0-9]+)?$' then e := 'يجب أن يكون رقماً';
          else num := v::numeric;
            if t = 'int' and num <> trunc(num) then e := 'يجب أن يكون عدداً صحيحاً';
            elsif jsonb_typeof(c->'min') = 'number' and num < (c->>'min')::numeric then e := 'أقل من ' || (c->>'min');
            elsif jsonb_typeof(c->'max') = 'number' and num > (c->>'max')::numeric then e := 'أكبر من ' || (c->>'max'); end if;
          end if;
        elsif t = 'date' then
          if v !~ '^\d{4}-\d{2}-\d{2}$' then e := 'تاريخ بالشكل YYYY-MM-DD';
          else begin perform v::date; exception when others then e := 'تاريخ غير صحيح'; end; end if;
        elsif t in ('list', 'yesno') then
          opts := public.nv_xtpl_opts(c);
          if t = 'yesno' then v := case when lower(v) in ('نعم','yes','y','1','true') then 'نعم' when lower(v) in ('لا','no','n','0','false') then 'لا' else v end; end if;
          if not (v = any(opts)) then e := 'قيمة غير مسموحة (المسموح: ' || array_to_string(opts[1:8], '، ') || case when array_length(opts, 1) > 8 then '…' else '' end || ')';
          else tally := jsonb_set(tally, array[c->>'k'], coalesce(tally->(c->>'k'), '{}') || jsonb_build_object(v, coalesce((tally->(c->>'k')->>v)::int, 0) + 1)); end if;
        elsif t = 'email' then
          if v !~* '^[^@\s]+@[^@\s]+\.[a-z]{2,}$' then e := 'بريد إلكتروني غير صحيح'; end if;
        elsif t = 'phone' then
          if regexp_replace(v, '[\s\-+()]', '', 'g') !~ '^(9665|05|5)[0-9]{8}$' then e := 'جوال غير صحيح (05xxxxxxxx)'; end if;
        end if;
        if e is null and length(v) > coalesce(public.nv_price_num(c->'len', 0), 0)::int and public.nv_price_num(c->'len', 0) > 0 then e := 'أطول من ' || (c->>'len') || ' حرفاً'; end if;
        if e is null and length(v) > 2000 then e := 'نص طويل جداً'; end if;
        if e is null and c->>'ref' = 'bld' and bld is not null and not (v = any(bld)) then e := 'المبنى غير موجود في ملف المباني'; end if;
        if e is null and coalesce((c->>'uniq')::boolean, false) then
          if seen ? ((c->>'k') || '|' || lower(v)) then e := 'مكرر (سبق في السطر ' || (seen->>((c->>'k') || '|' || lower(v))) || ')';
          else seen := seen || jsonb_build_object((c->>'k') || '|' || lower(v), i + 2); end if;
        end if;
        if e is not null then rowbad := true; nerr := nerr + 1;
          if jsonb_array_length(errs) < 300 then errs := errs || jsonb_build_object('r', i + 2, 'c', j + 1, 'h', c->>'h', 'm', e, 'v', left(v, 60)); end if;
        end if;
      end;
    end loop;
    if rowbad then bad := bad + 1; end if;
    if btrim(coalesce(r->>0, '')) <> '' then ids := ids || to_jsonb(btrim(r->>0)); end if;
  end loop;
  n := (select count(*) from jsonb_array_elements(rows) x where jsonb_typeof(x) = 'array' and exists(select 1 from jsonb_array_elements_text(x) y where btrim(y) <> ''));
  return jsonb_build_object('ok', nerr = 0 and n > 0, 'structure', 'ok', 'template', d->>'id', 'ver', (d->>'ver')::int,
    'msg', case when n = 0 then 'الملف لا يحتوي على بيانات' when nerr = 0 then 'الملف سليم' else 'في الملف أخطاء: صحّحها ثم ارفعه مرة أخرى' end,
    'rows', n, 'ok_rows', n - bad, 'bad_rows', bad, 'errors', errs, 'total_errors', nerr, 'tally', tally, 'ids', ids);
end $f$;
revoke all on function public.nv_xtpl_check(jsonb) from public, anon, authenticated;

create or replace function public.nv_xtpl_own() returns void language plpgsql stable security definer set search_path = public as $f$
begin
  if to_regclass('public.nv_xtpl') is null then raise exception 'templates not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
end $f$;
revoke all on function public.nv_xtpl_own() from public, anon, authenticated;

create or replace function public.nv_xtpl_list() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_xtpl_own();
  execute $q$ select coalesce(jsonb_agg(public.nv_xtpl_def(id) || jsonb_build_object('ord', ord, 'builtin', builtin, 'edited', edited, 'updated_at', updated_at, 'updated_name', updated_name,
      'raw', cols) order by ord, id), '[]'::jsonb) from public.nv_xtpl $q$ into r;
  return r;
end $f$;

-- add or change a template; a change of sheet / columns / their order or types makes a new version (old files are refused from then on)
create or replace function public.nv_xtpl_save(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_id text := lower(btrim(coalesce(p->>'id', ''))); v_bad text; cur record; v_ver int; v_fp text; v_name text;
  v_use jsonb := coalesce(p->'use', '{"baseline":"req","validation":"req","reconciliation":"req"}'); v_modes text[]; k text;
begin
  perform public.nv_xtpl_own();
  if v_id !~ '^[a-z0-9_]{2,30}$' then raise exception 'invalid template: id'; end if;
  if length(btrim(coalesce(p->>'title', ''))) not between 1 and 80 then raise exception 'invalid template: title'; end if;
  if length(coalesce(p->>'sheet', '')) not between 1 and 31 or (p->>'sheet') ~ '[\[\]:*?/\\]' or (p->>'sheet') = '_solvix' then raise exception 'invalid template: sheet'; end if;
  v_bad := public.nv_xtpl_cols_ok(p->'cols');
  if v_bad is not null then raise exception 'invalid template: %', v_bad; end if;
  for k in select unnest(array['baseline','validation','reconciliation']) loop
    if coalesce(v_use->>k, '') not in ('req', 'opt', 'no') then raise exception 'invalid template: use.%', k; end if;
  end loop;
  select array_agg(x) into v_modes from jsonb_array_elements_text(coalesce(p->'modes', '["rent","service"]')) x where x in ('rent', 'service');
  if v_modes is null then raise exception 'invalid template: modes'; end if;
  select coalesce(nullif(name, ''), email) into v_name from public.nv_staff where user_id = auth.uid();
  perform pg_advisory_xact_lock(hashtext('nv_xtpl:' || v_id));
  select * into cur from public.nv_xtpl where id = v_id;
  if found then
    if p ? 'base' and (p->>'base')::int <> cur.ver then raise exception 'version conflict'; end if;
    if cur.sheet = p->>'sheet' and public.nv_xtpl_fp(v_id, cur.ver, cur.sheet, cur.cols) = public.nv_xtpl_fp(v_id, cur.ver, p->>'sheet', p->'cols') then
      v_ver := cur.ver; else v_ver := cur.ver + 1; end if;
  else
    if p ? 'base' and (p->>'base')::int <> 0 then raise exception 'version conflict'; end if;
    v_ver := 1;
  end if;
  v_fp := public.nv_xtpl_fp(v_id, v_ver, p->>'sheet', p->'cols');
  insert into public.nv_xtpl(id, title, sheet, ord, cols, use, modes, note, ver, fp, active, edited, updated_at, updated_by, updated_name)
  values (v_id, btrim(p->>'title'), p->>'sheet', coalesce(public.nv_price_num(p->'ord', 100), 100)::int, p->'cols', v_use, v_modes,
    nullif(btrim(coalesce(p->>'note', '')), ''), v_ver, v_fp, coalesce((p->>'active')::boolean, true), true, now(), auth.uid(), v_name)
  on conflict (id) do update set title = excluded.title, sheet = excluded.sheet, ord = excluded.ord, cols = excluded.cols, use = excluded.use, modes = excluded.modes,
    note = excluded.note, ver = excluded.ver, fp = excluded.fp, active = excluded.active, edited = true, updated_at = now(), updated_by = excluded.updated_by, updated_name = excluded.updated_name;
  insert into public.nv_xtpl_vers(tpl_id, ver, def, fp, note, by_name)
  values (v_id, v_ver, jsonb_build_object('title', btrim(p->>'title'), 'sheet', p->>'sheet', 'cols', p->'cols', 'use', v_use, 'modes', to_jsonb(v_modes), 'note', p->>'note'), v_fp, p->>'vnote', v_name)
  on conflict (tpl_id, ver) do update set def = excluded.def, note = coalesce(excluded.note, public.nv_xtpl_vers.note), at = now(), by_name = excluded.by_name;
  return jsonb_build_object('id', v_id, 'ver', v_ver, 'new_version', v_ver <> coalesce(cur.ver, 0));
end $f$;

create or replace function public.nv_xtpl_versions(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_xtpl_own();
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('ver', ver, 'at', at, 'by_name', by_name, 'note', note, 'def', def) order by ver desc), '[]'::jsonb)
    from public.nv_xtpl_vers where tpl_id = $1 $q$ into r using p_id;
  return r;
end $f$;

-- the owner tries a file against a template (same check the request page will use)
create or replace function public.nv_xtpl_try(p jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $f$
begin
  perform public.nv_xtpl_own();
  return public.nv_xtpl_check(p);
end $f$;

do $g$ begin
  revoke all on function public.nv_xtpl_list() from public, anon;
  revoke all on function public.nv_xtpl_save(jsonb) from public, anon;
  revoke all on function public.nv_xtpl_versions(text) from public, anon;
  revoke all on function public.nv_xtpl_try(jsonb) from public, anon;
  grant execute on function public.nv_xtpl_list() to authenticated;
  grant execute on function public.nv_xtpl_save(jsonb) to authenticated;
  grant execute on function public.nv_xtpl_versions(text) to authenticated;
  grant execute on function public.nv_xtpl_try(jsonb) to authenticated;
end $g$;

-- the three built-in templates (headers = the names the platform's own importers already read). A re-run never touches an edited one.
do $s$
declare r record;
begin
if to_regclass('public.nv_xtpl') is null then return; end if;
for r in select * from (values
 ('buildings', 'المباني', 'المباني', 10, $j$[
  {"k":"ident","h":"معرّف المبنى","t":"text","req":true,"uniq":true,"len":60,"hint":"رقم ثابت لكل مبنى لا يتكرر"},
  {"k":"name","h":"اسم المبنى","t":"text","req":true,"len":150},
  {"k":"moe","h":"رقم المبنى","t":"text","len":40,"hint":"الرقم الرسمي إن وجد"},
  {"k":"city","h":"المحافظة","t":"text","req":true,"len":80},
  {"k":"district","h":"الحي / المكتب","t":"text","len":80},
  {"k":"site","h":"الموقع","t":"text","len":120},
  {"k":"size","h":"حجم المبنى","t":"list","src":"sizes","req":true,"hint":"يؤثر في السعر"},
  {"k":"far","h":"مدينة بعيدة","t":"yesno","hint":"نعم إذا كان المبنى خارج نطاق المدن الرئيسية"},
  {"k":"lat","h":"خط العرض","t":"number","min":16,"max":33},
  {"k":"lng","h":"خط الطول","t":"number","min":34,"max":56},
  {"k":"floors","h":"عدد الأدوار","t":"int","min":0,"max":200},
  {"k":"area","h":"المساحة (م²)","t":"number","min":0},
  {"k":"rep","h":"ممثل المبنى","t":"text","len":100},
  {"k":"rep_phone","h":"جوال ممثل المبنى","t":"phone"},
  {"k":"description","h":"الوصف","t":"text","len":300}]$j$, '{"baseline":"req","validation":"req","reconciliation":"req"}', array['rent','service'],
  'كل سطر مبنى واحد. معرّف المبنى لا يتكرر، والحجم من القائمة.'),
 ('assets', 'سجل الأصول الحالي', 'سجل الأصول', 20, $j$[
  {"k":"bld","h":"معرّف المبنى","t":"text","req":true,"ref":"bld","len":60,"hint":"نفس المعرّف في ملف المباني"},
  {"k":"floor","h":"الدور","t":"text","req":true,"len":40},
  {"k":"room","h":"رقم الغرفة","t":"text","req":true,"len":40},
  {"k":"room_name","h":"اسم الغرفة","t":"text","len":80},
  {"k":"category","h":"الفئة","t":"text","req":true,"len":100},
  {"k":"type","h":"نوع الأصل","t":"text","req":true,"len":150},
  {"k":"code","h":"رمز الأصل","t":"text","len":40},
  {"k":"tag","h":"رقم الأصل","t":"text","uniq":true,"len":120,"hint":"الكود أو الرقم المثبت على الأصل إن وجد"},
  {"k":"serial","h":"الرقم التسلسلي","t":"text","len":120},
  {"k":"brand","h":"الماركة","t":"text","len":80},
  {"k":"model","h":"الموديل","t":"text","len":80},
  {"k":"condition","h":"الحالة الفنية","t":"text","len":60},
  {"k":"qty","h":"الكمية","t":"int","min":1,"max":100000}]$j$, '{"baseline":"no","validation":"req","reconciliation":"req"}', array['rent','service'],
  'سجل الأصول الموجود لدى العميل (للتدقيق والمطابقة). كل سطر أصل واحد.'),
 ('users', 'المستخدمون', 'المستخدمون', 30, $j$[
  {"k":"name","h":"الاسم","t":"text","req":true,"len":100},
  {"k":"email","h":"البريد الإلكتروني","t":"email","req":true,"uniq":true},
  {"k":"phone","h":"الجوال","t":"phone"},
  {"k":"title","h":"المسمى","t":"list","req":true,"opts":["المُقيِّم","المشرف","قائد الفريق","مدير المشروع","ضمان الجودة الفنية","ممثل الجهة المالكة"]}]$j$, '{"baseline":"opt","validation":"opt","reconciliation":"opt"}', array['rent'],
  'حسابات فريق العميل في تأجير المنصة.')
) as t(id, title, sheet, ord, cols, use, modes, note)
loop
  insert into public.nv_xtpl(id, title, sheet, ord, cols, use, modes, note, ver, fp, builtin, updated_name)
  values (r.id, r.title, r.sheet, r.ord, r.cols::jsonb, r.use::jsonb, r.modes, r.note, 1, public.nv_xtpl_fp(r.id, 1, r.sheet, r.cols::jsonb), true, 'Solvix')
  on conflict (id) do update set title = excluded.title, ord = excluded.ord, use = excluded.use, modes = excluded.modes, note = excluded.note,
    sheet = excluded.sheet, cols = excluded.cols,
    ver = public.nv_xtpl.ver + case when public.nv_xtpl_fp(public.nv_xtpl.id, 0, public.nv_xtpl.sheet, public.nv_xtpl.cols) <> public.nv_xtpl_fp(public.nv_xtpl.id, 0, excluded.sheet, excluded.cols) then 1 else 0 end,
    updated_at = now(), updated_name = 'Solvix'
    where public.nv_xtpl.builtin and not public.nv_xtpl.edited and (public.nv_xtpl.cols is distinct from excluded.cols or public.nv_xtpl.sheet is distinct from excluded.sheet or public.nv_xtpl.note is distinct from excluded.note);
  update public.nv_xtpl set fp = public.nv_xtpl_fp(id, ver, sheet, cols) where id = r.id and fp <> public.nv_xtpl_fp(id, ver, sheet, cols);
  insert into public.nv_xtpl_vers(tpl_id, ver, def, fp, by_name)
  select id, ver, jsonb_build_object('title', title, 'sheet', sheet, 'cols', cols, 'use', use, 'modes', to_jsonb(modes), 'note', note), fp, 'Solvix' from public.nv_xtpl where id = r.id
  on conflict (tpl_id, ver) do nothing;
end loop;
end $s$;
