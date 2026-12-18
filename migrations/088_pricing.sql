-- NV123 — price table + ONE price function on the server (PROVIDER / site project).
-- The platform owner keeps the price table here (every save = a version). nv_price_calc(cfg, input) is the only place a price is computed:
-- the owner's «جرّب سعراً» now, the public calculator / request page / quotation / invoice later (NV125–NV127) all call it, so a number sent by
-- a browser is never trusted. Two working modes: rent (the client's team uses the platform: subscription) and service (our teams do the survey).
-- Every value of the default table is an EXAMPLE for the owner to replace.

do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;
create table if not exists public.nv_price_cfg(
  id int primary key default 1 check (id = 1),
  cfg jsonb not null,
  ver int not null default 1,
  updated_at timestamptz not null default now(),
  updated_by uuid,
  updated_name text);
create table if not exists public.nv_price_vers(
  ver int primary key,
  cfg jsonb not null,
  note text check (note is null or length(note) <= 500),
  at timestamptz not null default now(),
  by_id uuid,
  by_name text);
alter table public.nv_price_cfg enable row level security;
alter table public.nv_price_vers enable row level security;
revoke all on public.nv_price_cfg from public, anon, authenticated;
revoke all on public.nv_price_vers from public, anon, authenticated;
end $m$;

-- a number from json (number or numeric string), else the default
create or replace function public.nv_price_num(j jsonb, d numeric default 0) returns numeric language sql immutable as $$
  select case when jsonb_typeof(j) = 'number' then (j #>> '{}')::numeric
              when jsonb_typeof(j) = 'string' and btrim(j #>> '{}') ~ '^-?[0-9]+(\.[0-9]+)?$' then btrim(j #>> '{}')::numeric
              else d end $$;

create or replace function public.nv_price_default() returns jsonb language sql immutable as $$ select $j${
  "currency": "SAR", "vat": 15, "min_total": 5000, "label": 2.5,
  "kinds": {
    "baseline":       {"on": true, "mult": 1,   "l": "حصر"},
    "validation":     {"on": true, "mult": 0.6, "l": "تدقيق"},
    "reconciliation": {"on": true, "mult": 1.3, "l": "مطابقة"}},
  "levels": {"1": 0.85, "2": 0.9, "3": 0.95, "4": 1, "5": 1.1, "6": 1.2},
  "rent": {
    "base_month": 500, "users_incl": 5, "user_month": 50, "yearly": 10,
    "tiers": [{"upto": 1000, "price": 1.5}, {"upto": 5000, "price": 1.2}, {"upto": 20000, "price": 0.9}, {"upto": 0, "price": 0.6}],
    "terms": [{"min": 6, "pct": 5}, {"min": 12, "pct": 10}, {"min": 24, "pct": 15}],
    "modules": {
      "ai":        {"l": "المساعد الذكي", "month": 300, "on": true},
      "live":      {"l": "المتابعة المباشرة", "month": 200, "on": true},
      "reports":   {"l": "التقارير المتقدمة", "month": 200, "on": true},
      "analytics": {"l": "التحليلات", "month": 150, "on": true},
      "map":       {"l": "خريطة المباني", "month": 100, "on": true},
      "projects":  {"l": "المشاريع المتعددة", "month": 250, "on": true},
      "recon":     {"l": "المطابقة والجرد الدوري", "month": 300, "on": true}}},
  "service": {
    "bld": {"كبير": 1500, "وسط": 900, "صغير": 500},
    "asset": 8, "far_pct": 15, "view_month": 300,
    "reports": {"basic": {"l": "التقارير الأساسية", "amount": 0}, "full": {"l": "حزمة التقارير الكاملة بالصور", "amount": 3000}},
    "vol": [{"min": 100, "pct": 5}, {"min": 300, "pct": 10}]}
}$j$::jsonb $$;

-- the price table is checked before it is saved: a problem names its place («invalid price table: …»)
create or replace function public.nv_price_cfg_ok(c jsonb) returns text language plpgsql immutable as $f$
declare k text; v jsonb; n int := 0; last numeric := -1;
begin
  if jsonb_typeof(c) <> 'object' then return 'not an object'; end if;
  if public.nv_price_num(c->'vat', -1) not between 0 and 100 then return 'vat'; end if;
  if public.nv_price_num(c->'min_total', -1) < 0 then return 'min_total'; end if;
  if public.nv_price_num(c->'label', -1) < 0 then return 'label'; end if;
  for k in select unnest(array['baseline','validation','reconciliation']) loop
    if jsonb_typeof(c->'kinds'->k) <> 'object' or public.nv_price_num(c->'kinds'->k->'mult', -1) <= 0 then return 'kinds.' || k; end if;
  end loop;
  for k in select generate_series(1, 6)::text loop
    if public.nv_price_num(c->'levels'->k, -1) <= 0 then return 'levels.' || k; end if;
  end loop;
  if jsonb_typeof(c->'rent') <> 'object' then return 'rent'; end if;
  for k in select unnest(array['base_month','users_incl','user_month','yearly']) loop
    if public.nv_price_num(c->'rent'->k, -1) < 0 then return 'rent.' || k; end if;
  end loop;
  if public.nv_price_num(c->'rent'->'yearly') > 100 then return 'rent.yearly'; end if;
  if jsonb_typeof(c->'rent'->'tiers') <> 'array' or jsonb_array_length(c->'rent'->'tiers') = 0 or jsonb_array_length(c->'rent'->'tiers') > 20 then return 'rent.tiers'; end if;
  for v in select * from jsonb_array_elements(c->'rent'->'tiers') loop
    n := n + 1;
    if public.nv_price_num(v->'price', -1) < 0 or public.nv_price_num(v->'upto', -1) < 0 then return 'rent.tiers.' || n; end if;
    if public.nv_price_num(v->'upto') = 0 and n < jsonb_array_length(c->'rent'->'tiers') then return 'rent.tiers.' || n || ' (open tier must be last)'; end if;
    if public.nv_price_num(v->'upto') > 0 and public.nv_price_num(v->'upto') <= last then return 'rent.tiers.' || n || ' (ascending)'; end if;
    last := public.nv_price_num(v->'upto');
  end loop;
  if public.nv_price_num(c->'rent'->'tiers'->-1->'upto') <> 0 then return 'rent.tiers (last tier must be open)'; end if;
  for v in select * from jsonb_array_elements(coalesce(c->'rent'->'terms', '[]')) loop
    if public.nv_price_num(v->'min', -1) < 1 or public.nv_price_num(v->'pct', -1) not between 0 and 100 then return 'rent.terms'; end if;
  end loop;
  for k, v in select * from jsonb_each(coalesce(c->'rent'->'modules', '{}')) loop
    if k !~ '^[a-z0-9_]{1,30}$' or public.nv_price_num(v->'month', -1) < 0 or length(coalesce(v->>'l', '')) not between 1 and 80 then return 'rent.modules.' || k; end if;
  end loop;
  if jsonb_typeof(c->'service') <> 'object' then return 'service'; end if;
  if jsonb_typeof(c->'service'->'bld') <> 'object' or (select count(*) from jsonb_object_keys(c->'service'->'bld')) = 0 then return 'service.bld'; end if;
  for k, v in select * from jsonb_each(c->'service'->'bld') loop
    if length(k) not between 1 and 30 or public.nv_price_num(v, -1) < 0 then return 'service.bld.' || k; end if;
  end loop;
  for k in select unnest(array['asset','far_pct','view_month']) loop
    if public.nv_price_num(c->'service'->k, -1) < 0 then return 'service.' || k; end if;
  end loop;
  if public.nv_price_num(c->'service'->'far_pct') > 500 then return 'service.far_pct'; end if;
  for k, v in select * from jsonb_each(coalesce(c->'service'->'reports', '{}')) loop
    if k !~ '^[a-z0-9_]{1,30}$' or public.nv_price_num(v->'amount', -1) < 0 or length(coalesce(v->>'l', '')) not between 1 and 80 then return 'service.reports.' || k; end if;
  end loop;
  for v in select * from jsonb_array_elements(coalesce(c->'service'->'vol', '[]')) loop
    if public.nv_price_num(v->'min', -1) < 1 or public.nv_price_num(v->'pct', -1) not between 0 and 100 then return 'service.vol'; end if;
  end loop;
  return null;
end $f$;

create or replace function public.nv_price_line(k text, l text, q numeric, unit numeric) returns jsonb language sql immutable as $$
  select jsonb_build_object('k', k, 'l', l, 'q', q, 'unit', round(unit, 4), 'amount', round(q * unit, 2)) $$;

/* THE price function. input:
   {mode rent|service, kind baseline|validation|reconciliation, levels 1–6, assets,
    rent:    users, modules [keys], months 1–60, billing month|year, labels,
    service: buildings {size: count}, far (buildings in far cities), labels, reports (key), view_months}
   → {ok, mode, kind, levels, lines [{k, l, q, unit, amount}], sub, discounts [{k, l, pct, base, amount}], after, min_applied,
      vat_pct, vat, total, currency, months, per_month, warnings} */
create or replace function public.nv_price_calc(c jsonb, i jsonb) returns jsonb language plpgsql immutable as $f$
declare
  v_mode text := coalesce(nullif(i->>'mode', ''), 'rent');
  v_kind text := coalesce(nullif(i->>'kind', ''), 'baseline');
  v_lv int; v_assets numeric; v_months int; v_users numeric; v_labels numeric;
  v_km numeric; v_lm numeric; v_tier numeric; v_k text; v_v jsonb; v_q numeric; v_nb numeric := 0; v_bsum numeric := 0;
  v_lines jsonb := '[]'; v_disc jsonb := '[]'; v_warn jsonb := '[]'; v_sub numeric; v_base numeric; v_pct numeric; v_after numeric;
  v_min numeric; v_min_applied boolean := false; v_vat numeric; v_far numeric; v_dsum numeric := 0;
begin
  if v_mode not in ('rent', 'service') then raise exception 'invalid mode'; end if;
  if v_kind not in ('baseline', 'validation', 'reconciliation') then raise exception 'invalid kind'; end if;
  if not coalesce((c->'kinds'->v_kind->>'on')::boolean, true) then raise exception 'kind not offered'; end if;
  v_lv := greatest(1, least(6, round(public.nv_price_num(i->'levels', 4))::int));
  v_assets := greatest(0, least(10000000, floor(public.nv_price_num(i->'assets', 0))));
  v_labels := greatest(0, least(10000000, floor(public.nv_price_num(i->'labels', 0))));
  v_km := public.nv_price_num(c->'kinds'->v_kind->'mult', 1);
  v_lm := public.nv_price_num(c->'levels'->(v_lv::text), 1);
  if v_mode = 'rent' then
    v_months := greatest(1, least(60, round(public.nv_price_num(i->'months', 12))::int));
    v_users := greatest(0, least(100000, floor(public.nv_price_num(i->'users', 0))));
    select public.nv_price_num(t->'price') into v_tier from jsonb_array_elements(c->'rent'->'tiers') t
      where public.nv_price_num(t->'upto') = 0 or v_assets <= public.nv_price_num(t->'upto')
      order by (public.nv_price_num(t->'upto') = 0), public.nv_price_num(t->'upto') limit 1;
    v_lines := v_lines || public.nv_price_line('base', 'رسوم المنصة الأساسية (شهرياً)', v_months, public.nv_price_num(c->'rent'->'base_month'));
    if v_assets > 0 then
      v_lines := v_lines || public.nv_price_line('assets', 'الأصول (' || v_months || ' شهر، ' || v_lv || ' مستويات تصنيف، ' || coalesce(c->'kinds'->v_kind->>'l', v_kind) || ')',
        v_assets, coalesce(v_tier, 0) * v_km * v_lm * v_months);
    end if;
    v_q := greatest(0, v_users - public.nv_price_num(c->'rent'->'users_incl'));
    if v_q > 0 then v_lines := v_lines || public.nv_price_line('users', 'مستخدمون إضافيون فوق ' || public.nv_price_num(c->'rent'->'users_incl') || ' (لكل الفترة)', v_q, public.nv_price_num(c->'rent'->'user_month') * v_months); end if;
    for v_k in select distinct value from jsonb_array_elements_text(case when jsonb_typeof(i->'modules') = 'array' then i->'modules' else '[]' end) loop
      v_v := c->'rent'->'modules'->v_k;
      if v_v is null or not coalesce((v_v->>'on')::boolean, true) then v_warn := v_warn || to_jsonb('وحدة غير متاحة: ' || v_k); continue; end if;
      v_lines := v_lines || public.nv_price_line('mod:' || v_k, (v_v->>'l') || ' (لكل الفترة)', 1, public.nv_price_num(v_v->'month') * v_months);
    end loop;
  else
    if jsonb_typeof(i->'buildings') = 'object' then
      for v_k, v_v in select * from jsonb_each(i->'buildings') loop
        v_q := greatest(0, least(100000, floor(public.nv_price_num(v_v, 0))));
        if v_q = 0 then continue; end if;
        if not (c->'service'->'bld') ? v_k then raise exception 'invalid size: %', v_k; end if;
        v_lines := v_lines || public.nv_price_line('bld:' || v_k, 'مبانٍ حجم ' || v_k || ' (' || coalesce(c->'kinds'->v_kind->>'l', v_kind) || ')', v_q, public.nv_price_num(c->'service'->'bld'->v_k) * v_km);
        v_nb := v_nb + v_q; v_bsum := v_bsum + round(v_q * public.nv_price_num(c->'service'->'bld'->v_k) * v_km, 2);
      end loop;
    end if;
    if v_nb = 0 and v_assets = 0 then raise exception 'buildings or assets required'; end if;
    if v_assets > 0 then
      v_lines := v_lines || public.nv_price_line('assets', 'الأصول (' || v_lv || ' مستويات تصنيف)', v_assets, public.nv_price_num(c->'service'->'asset') * v_km * v_lm);
    end if;
    v_far := greatest(0, least(v_nb, floor(public.nv_price_num(i->'far', 0))));
    if public.nv_price_num(i->'far', 0) > v_nb then v_warn := v_warn || to_jsonb('عدد المباني البعيدة أكبر من عدد المباني — اعتُمد ' || v_nb::text); end if;
    if v_far > 0 and v_nb > 0 then
      v_lines := v_lines || public.nv_price_line('far', 'مبانٍ في مدن بعيدة (' || public.nv_price_num(c->'service'->'far_pct') || '٪ من متوسط سعر المبنى)', v_far,
        (v_bsum / v_nb) * public.nv_price_num(c->'service'->'far_pct') / 100);
    end if;
    v_k := nullif(i->>'reports', '');
    if v_k is not null then
      v_v := c->'service'->'reports'->v_k;
      if v_v is null then v_warn := v_warn || to_jsonb('خيار تقارير غير معروف: ' || v_k);
      elsif public.nv_price_num(v_v->'amount') > 0 then v_lines := v_lines || public.nv_price_line('rep:' || v_k, v_v->>'l', 1, public.nv_price_num(v_v->'amount')); end if;
    end if;
    v_q := greatest(0, least(60, floor(public.nv_price_num(i->'view_months', 0))));
    if v_q > 0 then v_lines := v_lines || public.nv_price_line('view', 'مشاهدة البيانات بعد التسليم (شهرياً)', v_q, public.nv_price_num(c->'service'->'view_month')); end if;
  end if;
  if v_labels > 0 then v_lines := v_lines || public.nv_price_line('labels', 'ملصقات QR مطبوعة', v_labels, public.nv_price_num(c->'label')); end if;
  select coalesce(sum((x->>'amount')::numeric), 0) into v_sub from jsonb_array_elements(v_lines) x;
  if v_mode = 'rent' then
    select coalesce(sum((x->>'amount')::numeric), 0) into v_base from jsonb_array_elements(v_lines) x where x->>'k' <> 'labels';
    select public.nv_price_num(t->'pct') into v_pct from jsonb_array_elements(coalesce(c->'rent'->'terms', '[]')) t
      where v_months >= public.nv_price_num(t->'min') order by public.nv_price_num(t->'min') desc limit 1;
    if coalesce(v_pct, 0) > 0 then
      v_disc := v_disc || jsonb_build_object('k', 'term', 'l', 'خصم مدة ' || v_months || ' شهراً', 'pct', v_pct, 'base', v_base, 'amount', round(v_base * v_pct / 100, 2));
      v_dsum := v_dsum + round(v_base * v_pct / 100, 2); v_base := v_base - round(v_base * v_pct / 100, 2);
    end if;
    if coalesce(i->>'billing', 'month') = 'year' and public.nv_price_num(c->'rent'->'yearly') > 0 then
      v_pct := public.nv_price_num(c->'rent'->'yearly');
      v_disc := v_disc || jsonb_build_object('k', 'yearly', 'l', 'خصم الدفع السنوي مقدماً', 'pct', v_pct, 'base', v_base, 'amount', round(v_base * v_pct / 100, 2));
      v_dsum := v_dsum + round(v_base * v_pct / 100, 2);
    end if;
  else
    select coalesce(sum((x->>'amount')::numeric), 0) into v_base from jsonb_array_elements(v_lines) x where x->>'k' like 'bld:%' or x->>'k' in ('assets', 'far');
    select public.nv_price_num(t->'pct') into v_pct from jsonb_array_elements(coalesce(c->'service'->'vol', '[]')) t
      where v_nb >= public.nv_price_num(t->'min') order by public.nv_price_num(t->'min') desc limit 1;
    if coalesce(v_pct, 0) > 0 then
      v_disc := v_disc || jsonb_build_object('k', 'vol', 'l', 'خصم الكمية (' || v_nb || ' مبنى)', 'pct', v_pct, 'base', v_base, 'amount', round(v_base * v_pct / 100, 2));
      v_dsum := v_dsum + round(v_base * v_pct / 100, 2);
    end if;
  end if;
  v_after := v_sub - v_dsum;
  v_min := public.nv_price_num(c->'min_total');
  if v_after < v_min then v_after := v_min; v_min_applied := true; end if;
  v_vat := round(v_after * public.nv_price_num(c->'vat') / 100, 2);
  return jsonb_build_object('ok', true, 'mode', v_mode, 'kind', v_kind, 'levels', v_lv, 'lines', v_lines, 'sub', v_sub, 'discounts', v_disc,
    'after', v_after, 'min_applied', v_min_applied, 'min_total', v_min, 'vat_pct', public.nv_price_num(c->'vat'), 'vat', v_vat, 'total', v_after + v_vat,
    'currency', coalesce(c->>'currency', 'SAR'), 'months', v_months, 'buildings', v_nb,
    'per_month', case when v_mode = 'rent' then round((v_after + v_vat) / v_months, 2) end, 'warnings', v_warn);
end $f$;
revoke all on function public.nv_price_calc(jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.nv_price_cfg_ok(jsonb) from public, anon;

-- the current table (seeded with the example values the first time)
create or replace function public.nv_price_cur() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available here'; end if;
  execute 'select cfg from public.nv_price_cfg where id = 1' into r;
  return coalesce(r, public.nv_price_default());
end $f$;
revoke all on function public.nv_price_cur() from public, anon, authenticated;

create or replace function public.nv_price_get() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select jsonb_build_object('cfg', coalesce((select cfg from public.nv_price_cfg where id = 1), public.nv_price_default()),
      'ver', coalesce((select ver from public.nv_price_cfg where id = 1), 0),
      'at', (select updated_at from public.nv_price_cfg where id = 1), 'by_name', (select updated_name from public.nv_price_cfg where id = 1),
      'default', public.nv_price_default(),
      'vers', coalesce((select jsonb_agg(jsonb_build_object('ver', ver, 'at', at, 'by_name', by_name, 'note', note) order by ver desc) from (select * from public.nv_price_vers order by ver desc limit 50) v), '[]'::jsonb)) $q$ into r;
  return r;
end $f$;

-- save the whole table as a new version; p_base = the version the editor opened (0 = never saved)
create or replace function public.nv_price_set(p_cfg jsonb, p_base int, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_bad text; v_cur int; v_name text; v_ver int;
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  v_bad := public.nv_price_cfg_ok(p_cfg);
  if v_bad is not null then raise exception 'invalid price table: %', v_bad; end if;
  if length(p_cfg::text) > 60000 then raise exception 'invalid price table: too large'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_price_cfg'));
  select ver into v_cur from public.nv_price_cfg where id = 1;
  if coalesce(v_cur, 0) <> coalesce(p_base, 0) then raise exception 'version conflict'; end if;
  select coalesce(nullif(name, ''), email) into v_name from public.nv_staff where user_id = auth.uid();
  v_ver := coalesce(v_cur, 0) + 1;
  insert into public.nv_price_cfg(id, cfg, ver, updated_at, updated_by, updated_name) values (1, p_cfg, v_ver, now(), auth.uid(), v_name)
    on conflict (id) do update set cfg = excluded.cfg, ver = excluded.ver, updated_at = excluded.updated_at, updated_by = excluded.updated_by, updated_name = excluded.updated_name;
  insert into public.nv_price_vers(ver, cfg, note, at, by_id, by_name) values (v_ver, p_cfg, nullif(btrim(coalesce(p_note, '')), ''), now(), auth.uid(), v_name);
  return jsonb_build_object('ver', v_ver);
end $f$;

create or replace function public.nv_price_version(p_ver int) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_price_vers') is null then raise exception 'pricing not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute 'select cfg from public.nv_price_vers where ver = $1' into r using p_ver;
  if r is null then raise exception 'version not found'; end if;
  return r;
end $f$;

-- «جرّب سعراً»: the owner prices with the saved table, or with the table he is editing (p_cfg, checked first)
create or replace function public.nv_price_try(p_input jsonb, p_cfg jsonb default null) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare v_bad text;
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  if p_cfg is not null then
    v_bad := public.nv_price_cfg_ok(p_cfg);
    if v_bad is not null then raise exception 'invalid price table: %', v_bad; end if;
    return public.nv_price_calc(p_cfg, p_input);
  end if;
  return public.nv_price_calc(public.nv_price_cur(), p_input);
end $f$;

do $g$ begin
  revoke all on function public.nv_price_get() from public, anon;
  revoke all on function public.nv_price_set(jsonb, int, text) from public, anon;
  revoke all on function public.nv_price_version(int) from public, anon;
  revoke all on function public.nv_price_try(jsonb, jsonb) from public, anon;
  grant execute on function public.nv_price_get() to authenticated;
  grant execute on function public.nv_price_set(jsonb, int, text) to authenticated;
  grant execute on function public.nv_price_version(int) to authenticated;
  grant execute on function public.nv_price_try(jsonb, jsonb) to authenticated;
end $g$;
