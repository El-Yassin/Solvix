-- NV140 provider migration: shared add-ons and separately quoted after-delivery subscription.
begin;
create or replace function public.nv_price_default() returns jsonb language sql immutable as $$ select $j${
  "currency": "SAR", "vat": 15, "min_total": 5000, "label": 2.5,
  "kinds": {
    "baseline":       {"on": true, "mult": 1,   "l": "حصر"},
    "validation":     {"on": true, "mult": 0.6, "l": "تدقيق"},
    "reconciliation": {"on": true, "mult": 1.3, "l": "مطابقة"}},
  "levels": {"1": 0.85, "2": 0.9, "3": 0.95, "4": 1, "5": 1.1, "6": 1.2},
  "rent": {
    "base_month": 500, "users_incl": 5, "user_month": 50, "yearly": 0, "rise": 5,
    "tiers": [{"upto": 1000, "price": 1.5}, {"upto": 5000, "price": 1.2}, {"upto": 20000, "price": 0.9}, {"upto": 0, "price": 0.6}],
    "terms": [],
    "modules": {
      "ai":        {"l": "المساعد الذكي", "month": 40, "per": "user", "g": "لكل مستخدم", "d": "يقرأ صورة الأصل ولوحة بياناته ويقترح التصنيف والحالة، ويجيب عن أسئلة الفريق.", "on": true},
      "live":      {"l": "المتابعة المباشرة", "month": 200, "g": "الميدان والمتابعة", "d": "أين كل مُقيِّم الآن، وما أنجزه اليوم، وتنبيه عند التوقف.", "on": true},
      "map":       {"l": "خريطة المباني", "month": 100, "g": "الميدان والمتابعة", "d": "كل المباني على الخريطة ملونة بحالة الحصر.", "on": true},
      "reports":   {"l": "التقارير المتقدمة", "month": 200, "g": "التقارير والتحليل", "d": "تقارير المبنى الشاملة بالصور وتقارير الحالة والصيانة.", "on": true},
      "analytics": {"l": "التحليلات", "month": 150, "g": "التقارير والتحليل", "d": "تحليل الأصول حسب الفئة والحالة والقيمة والموقع.", "on": true},
      "projects":  {"l": "المشاريع المتعددة", "month": 250, "g": "المشاريع والجرد", "d": "أكثر من مشروع في نفس المساحة، كل مشروع بمبانيه وفريقه.", "on": true},
      "recon":     {"l": "المطابقة والجرد الدوري", "month": 300, "g": "المشاريع والجرد", "d": "دورات جرد ومطابقة الميدان مع سجل الأصول.", "on": true}},
    "svc": {"setup_mult": 3, "setup_min": 3750, "training": 560, "custom": 1875, "tagging": 4, "whitelabel": 11250},
    "host": {"onprem_mult": 2, "onprem_min_year": 67500, "enterprise_assets": 10000}},
  "addons": {
    "premium_support":{"l":"الدعم الفني المميز","on":false,"price":0,"unit":"month","rent":true,"service":true},
    "field_audit":{"l":"التدقيق الميداني الدوري (لكل زيارة)","on":false,"price":0,"unit":"once","rent":true,"service":true}
  },
  "service": {
    "bld": {"كبير": 1500, "وسط": 900, "صغير": 500},
    "asset": 8, "far_pct": 15, "view_month": 300,
    "project_setup": 0, "site_visit": 0, "remote_visit": 0, "asset_vol": [],
    "reports": {"basic": {"l": "التقارير الأساسية", "amount": 0}, "full": {"l": "حزمة التقارير الكاملة بالصور", "amount": 3000}},
    "vol": [{"min": 100, "pct": 5}, {"min": 300, "pct": 10}]}
}$j$::jsonb $$;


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
  for k in select unnest(array['project_setup','site_visit','remote_visit']) loop
    if c->'service' ? k and public.nv_price_num(c->'service'->k,-1) < 0 then return 'service.'||k; end if;
  end loop;
  if c->'service' ? 'asset_vol' and jsonb_typeof(c->'service'->'asset_vol') is distinct from 'array' then return 'service.asset_vol'; end if;
  for v in select * from jsonb_array_elements(coalesce(c->'service'->'asset_vol','[]')) loop
    if public.nv_price_num(v->'min',-1) < 1 or public.nv_price_num(v->'pct',-1) not between 0 and 100 then return 'service.asset_vol'; end if;
  end loop;
  -- NV130: hosting, one-time services, annual rise, per-user modules and groups (missing keys are filled from the default)
  if public.nv_price_num(c->'rent'->'rise', 0) not between 0 and 100 then return 'rent.rise'; end if;
  for k in select unnest(array['setup_mult','setup_min','training','custom','tagging','whitelabel']) loop
    if c->'rent'->'svc' ? k and public.nv_price_num(c->'rent'->'svc'->k, -1) < 0 then return 'rent.svc.' || k; end if;
  end loop;
  for k in select unnest(array['onprem_mult','onprem_min_year','enterprise_assets']) loop
    if c->'rent'->'host' ? k and public.nv_price_num(c->'rent'->'host'->k, -1) < 0 then return 'rent.host.' || k; end if;
  end loop;
  if c->'rent'->'host' ? 'onprem_mult' and public.nv_price_num(c->'rent'->'host'->'onprem_mult') < 1 then return 'rent.host.onprem_mult'; end if;
  for k, v in select * from jsonb_each(coalesce(c->'rent'->'modules', '{}')) loop
    if coalesce(v->>'per', 'org') not in ('org', 'user') or length(coalesce(v->>'g', '')) > 40 or length(coalesce(v->>'d', '')) > 200 then return 'rent.modules.' || k; end if;
  end loop;
  if c ? 'addons' then
    if jsonb_typeof(c->'addons') is distinct from 'object' or (select count(*) from jsonb_object_keys(c->'addons')) > 40 then return 'addons'; end if;
    for k,v in select * from jsonb_each(c->'addons') loop
      if k !~ '^[a-z0-9_]{1,30}$' or jsonb_typeof(v) is distinct from 'object' or length(btrim(coalesce(v->>'l',''))) not between 1 and 80
         or jsonb_typeof(v->'on') is distinct from 'boolean' or jsonb_typeof(v->'rent') is distinct from 'boolean' or jsonb_typeof(v->'service') is distinct from 'boolean'
         or coalesce(v->>'unit','') not in ('month','once') or jsonb_typeof(v->'price') is distinct from 'number' or public.nv_price_num(v->'price',-1) not between 0 and 10000000
         or ((v->>'on')::boolean and public.nv_price_num(v->'price')<=0) then return 'addons.'||k; end if;
    end loop;
  end if;
  return null;
end $f$;


-- NV130: keys added after a table was saved take their default values (svc, host, rise)
create or replace function public.nv_price_fill(c jsonb) returns jsonb language plpgsql immutable as $f$
declare d jsonb := public.nv_price_default(); k text;
begin
  if jsonb_typeof(c) is distinct from 'object' or jsonb_typeof(c->'rent') is distinct from 'object' then return c; end if;
  foreach k in array array['svc', 'host', 'rise'] loop
    if not (c->'rent') ? k then c := jsonb_set(c, array['rent', k], d->'rent'->k); end if;
  end loop;
  foreach k in array array['setup_mult','setup_min','training','custom','tagging','whitelabel'] loop
    if not (c->'rent'->'svc') ? k then c := jsonb_set(c, array['rent', 'svc', k], d->'rent'->'svc'->k); end if;
  end loop;
  foreach k in array array['onprem_mult','onprem_min_year','enterprise_assets'] loop
    if not (c->'rent'->'host') ? k then c := jsonb_set(c, array['rent', 'host', k], d->'rent'->'host'->k); end if;
  end loop;
  foreach k in array array['project_setup','site_visit','remote_visit','asset_vol'] loop
    if not (c->'service') ? k then c := jsonb_set(c, array['service', k], d->'service'->k); end if;
  end loop;
  if not c ? 'addons' then c:=c||jsonb_build_object('addons',d->'addons'); end if;
  return c;
end $f$;

/* THE price function (NV130 adds to the NV123 one). rent input also:
   host cloud|onprem|enterprise, mod_users {module: users} (per-user modules), training (sessions), custom_days, tagging (bool: we tag and
   count every asset), whitelabel (bool). Every line has g = sub (the subscription, recurring) or once (one-time).
   Output adds: host, contact (enterprise: priced with the client), monthly (first-year monthly subscription before VAT, after discounts),
   once (one-time total before VAT), year1 (first-year subscription + one-time, before VAT), sub_total, rise_pct. */
create or replace function public.nv_price_calc(c jsonb, i jsonb) returns jsonb language plpgsql immutable as $f$
declare
  v_mode text := coalesce(nullif(i->>'mode', ''), 'rent');
  v_kind text := coalesce(nullif(i->>'kind', ''), 'baseline');
  v_host text := coalesce(nullif(i->>'host', ''), 'cloud');
  v_lv int; v_assets numeric; v_months int; v_users numeric; v_labels numeric;
  v_km numeric; v_lm numeric; v_tier numeric; v_k text; v_v jsonb; v_q numeric; v_nb numeric := 0; v_bsum numeric := 0;
  v_lines jsonb := '[]'; v_disc jsonb := '[]'; v_warn jsonb := '[]'; v_sub numeric; v_base numeric; v_pct numeric; v_after numeric;
  v_min numeric; v_min_applied boolean := false; v_vat numeric; v_far numeric; v_dsum numeric := 0;
  v_rec numeric := 0; v_f numeric; v_r numeric; v_m int; v_monthly numeric; v_once numeric := 0; v_subsum numeric := 0; v_contact boolean := false; v_s jsonb;
  v_add jsonb; v_after_q jsonb; v_after_lines jsonb:='[]'; v_after_input jsonb; v_access text; v_am int; v_at numeric; v_ad numeric; v_av numeric;
begin
  c := public.nv_price_fill(c);
  if v_mode not in ('rent', 'service') then raise exception 'invalid mode'; end if;
  if v_kind not in ('baseline', 'validation', 'reconciliation') then raise exception 'invalid kind'; end if;
  if v_host not in ('cloud', 'onprem', 'enterprise') then raise exception 'invalid host'; end if;
  if not coalesce((c->'kinds'->v_kind->>'on')::boolean, true) then raise exception 'kind not offered'; end if;
  v_lv := greatest(1, least(6, round(public.nv_price_num(i->'levels', 4))::int));
  v_assets := greatest(0, least(10000000, floor(public.nv_price_num(i->'assets', 0))));
  v_labels := greatest(0, least(10000000, floor(public.nv_price_num(i->'labels', 0))));
  v_km := public.nv_price_num(c->'kinds'->v_kind->'mult', 1);
  v_lm := public.nv_price_num(c->'levels'->(v_lv::text), 1);
  if v_mode = 'rent' then
    v_s := c->'rent'->'svc';
    v_months := greatest(1, least(60, round(public.nv_price_num(i->'months', 12))::int));
    v_users := greatest(0, least(100000, floor(public.nv_price_num(i->'users', 0))));
    select public.nv_price_num(t->'price') into v_tier from jsonb_array_elements(c->'rent'->'tiers') t
      where public.nv_price_num(t->'upto') = 0 or v_assets <= public.nv_price_num(t->'upto')
      order by (public.nv_price_num(t->'upto') = 0), public.nv_price_num(t->'upto') limit 1;
    v_lines := v_lines || (public.nv_price_line('base', 'رسوم المنصة الأساسية (شهرياً)', v_months, public.nv_price_num(c->'rent'->'base_month')) || '{"g":"sub"}');
    if v_assets > 0 then
      v_lines := v_lines || (public.nv_price_line('assets', 'سجل الأصول: ' || v_assets || ' أصل (' || v_months || ' شهر، ' || v_lv || ' مستويات تصنيف، ' || coalesce(c->'kinds'->v_kind->>'l', v_kind) || ')',
        v_assets, coalesce(v_tier, 0) * v_km * v_lm * v_months) || jsonb_build_object('g', 'sub', 'pm', round(v_assets * coalesce(v_tier, 0) * v_km * v_lm, 2)));
    end if;
    v_q := greatest(0, v_users - public.nv_price_num(c->'rent'->'users_incl'));
    if v_q > 0 then v_lines := v_lines || (public.nv_price_line('users', 'مستخدمون إضافيون فوق ' || public.nv_price_num(c->'rent'->'users_incl') || ' (لكل الفترة)', v_q, public.nv_price_num(c->'rent'->'user_month') * v_months) || '{"g":"sub"}'); end if;
    for v_k in select distinct value from jsonb_array_elements_text(case when jsonb_typeof(i->'modules') = 'array' then i->'modules' else '[]' end) loop
      v_v := c->'rent'->'modules'->v_k;
      if v_v is null or not coalesce((v_v->>'on')::boolean, true) then v_warn := v_warn || to_jsonb('وحدة غير متاحة: ' || v_k); continue; end if;
      if coalesce(v_v->>'per', 'org') = 'user' then
        v_q := greatest(1, least(100000, floor(public.nv_price_num(i->'mod_users'->v_k, greatest(1, v_users)))));
        v_lines := v_lines || (public.nv_price_line('mod:' || v_k, (v_v->>'l') || ': ' || v_q || ' مستخدم (لكل الفترة)', v_q, public.nv_price_num(v_v->'month') * v_months)
          || jsonb_build_object('g', 'sub', 'users', v_q, 'pm', round(v_q * public.nv_price_num(v_v->'month'), 2)));
      else
        v_lines := v_lines || (public.nv_price_line('mod:' || v_k, (v_v->>'l') || ' (لكل الفترة)', 1, public.nv_price_num(v_v->'month') * v_months) || jsonb_build_object('g', 'sub', 'pm', public.nv_price_num(v_v->'month')));
      end if;
    end loop;
    for v_k,v_add in select * from jsonb_each(case when jsonb_typeof(i->'addons')='object' then i->'addons' else '{}' end) loop
      v_v:=c->'addons'->v_k;
      if v_v is null or not coalesce((v_v->>'on')::boolean,false) or not coalesce((v_v->>'rent')::boolean,false) then raise exception 'addon unavailable: %',v_k; end if;
      if v_v->>'unit'='month' and public.nv_price_num(v_add)>0 then
        v_lines:=v_lines||(public.nv_price_line('addon:'||v_k,(v_v->>'l')||' (لكل الفترة)',1,public.nv_price_num(v_v->'price')*v_months)||jsonb_build_object('g','sub','pm',public.nv_price_num(v_v->'price')));
      end if;
    end loop;
    select coalesce(sum((x->>'amount')::numeric), 0) into v_rec from jsonb_array_elements(v_lines) x;
    if v_host = 'onprem' then
      v_r := public.nv_price_num(c->'rent'->'host'->'onprem_mult', 2);
      if v_r > 1 then v_lines := v_lines || (public.nv_price_line('onprem', 'التشغيل على خوادمكم (× ' || v_r || ')', 1, v_rec * (v_r - 1)) || '{"g":"sub"}'); end if;
      v_rec := v_rec * v_r;
      v_q := public.nv_price_num(c->'rent'->'host'->'onprem_min_year') * v_months / 12.0;
      if v_rec < v_q then
        v_lines := v_lines || (public.nv_price_line('onprem_min', 'رفع إلى الحد الأدنى للتشغيل على خوادمكم (' || public.nv_price_num(c->'rent'->'host'->'onprem_min_year') || ' سنوياً)', 1, v_q - v_rec) || '{"g":"sub"}');
        v_rec := v_q;
      end if;
    end if;
    if v_host = 'enterprise' or (public.nv_price_num(c->'rent'->'host'->'enterprise_assets') > 0 and v_assets > public.nv_price_num(c->'rent'->'host'->'enterprise_assets')) then
      v_contact := true; v_warn := v_warn || to_jsonb('باقة المؤسسات: السعر يُتفق عليه معكم — السعر المعروض استرشادي.'::text);
    end if;
    v_monthly := round(v_rec / v_months, 2);
    v_r := public.nv_price_num(c->'rent'->'rise', 0);
    if v_months > 12 and v_r > 0 then
      v_f := 0;
      for v_m in 0 .. v_months - 1 loop v_f := v_f + power(1 + v_r / 100.0, floor(v_m / 12)); end loop;
      v_f := v_f / v_months;
      v_lines := v_lines || (public.nv_price_line('rise', 'الزيادة السنوية ' || v_r || '٪ بعد السنة الأولى', 1, v_rec * (v_f - 1)) || '{"g":"sub"}');
    end if;
    -- one-time services
    v_q := greatest(public.nv_price_num(v_s->'setup_min'), public.nv_price_num(v_s->'setup_mult') * v_monthly);
    if v_q > 0 then v_lines := v_lines || (public.nv_price_line('setup', 'التجهيز والتدريب الأساسي (' || public.nv_price_num(v_s->'setup_mult') || ' × السعر الشهري، بحد أدنى ' || public.nv_price_num(v_s->'setup_min') || ')', 1, v_q) || '{"g":"once"}'); end if;
    v_q := greatest(0, least(500, floor(public.nv_price_num(i->'training', 0))));
    if v_q > 0 then v_lines := v_lines || (public.nv_price_line('training', 'جلسات تدريب إضافية', v_q, public.nv_price_num(v_s->'training')) || '{"g":"once"}'); end if;
    v_q := greatest(0, least(500, floor(public.nv_price_num(i->'custom_days', 0))));
    if v_q > 0 then v_lines := v_lines || (public.nv_price_line('custom', 'تخصيص وربط مع أنظمتكم (يوم عمل)', v_q, public.nv_price_num(v_s->'custom')) || '{"g":"once"}'); end if;
    if coalesce((i->>'tagging')::boolean, false) and v_assets > 0 then
      v_lines := v_lines || (public.nv_price_line('tagging', 'الحصر ولصق الملصقات ننفذها لكم (لكل أصل)', v_assets, public.nv_price_num(v_s->'tagging') * v_km) || '{"g":"once"}');
    end if;
    if coalesce((i->>'whitelabel')::boolean, false) then v_lines := v_lines || (public.nv_price_line('whitelabel', 'نسخة بشعاركم واسمكم', 1, public.nv_price_num(v_s->'whitelabel')) || '{"g":"once"}'); end if;
  else
    -- Buildings and site size are never invoice items. Legacy building counts remain scope metadata.
    if jsonb_typeof(i->'buildings') = 'object' then
      select least(100000,coalesce(sum(greatest(0,least(100000,floor(public.nv_price_num(v,0))))),0)) into v_nb from jsonb_each(i->'buildings') x(k,v);
    end if;
    v_nb := greatest(0,least(100000,floor(public.nv_price_num(i->'building_count',v_nb))));
    if coalesce(i->>'estimated','false')='true' then
      v_assets := greatest(0,least(10000000, greatest(0,least(10000000,floor(public.nv_price_num(i->'estimate_rooms',0))))*greatest(0,least(100000,floor(public.nv_price_num(i->'estimate_per_room',0))))+greatest(0,least(10000000,floor(public.nv_price_num(i->'estimate_shared',0))))));
      v_warn := v_warn || to_jsonb('عدد الأصول تقديري؛ السعر استرشادي حتى تأكيد العدد أو رفع سجل أصول.'::text);
    end if;
    if v_assets <= 0 then raise exception 'positive asset count required'; end if;
    v_q := greatest(0, least(100000, floor(public.nv_price_num(i->'site_count',0))));
    v_far := greatest(0, least(100000, floor(public.nv_price_num(i->'remote_sites',0))));
    if v_far > v_q then raise exception 'remote sites exceed site count'; end if;
    if v_q=0 and (public.nv_price_num(c->'service'->'site_visit')>0 or public.nv_price_num(c->'service'->'remote_visit')>0) then raise exception 'site count required'; end if;
    if public.nv_price_num(c->'service'->'project_setup')>0 then
      v_lines := v_lines || (public.nv_price_line('project_setup','تجهيز المشروع (مرة واحدة)',1,public.nv_price_num(c->'service'->'project_setup')) || '{"g":"once"}');
    end if;
    if v_q>0 and public.nv_price_num(c->'service'->'site_visit')>0 then
      v_lines := v_lines || (public.nv_price_line('site_visit','تجهيز وزيارة المواقع الجغرافية',v_q,public.nv_price_num(c->'service'->'site_visit')) || '{"g":"once"}');
    end if;
    if v_far>0 and public.nv_price_num(c->'service'->'remote_visit')>0 then
      v_lines := v_lines || (public.nv_price_line('remote_visit','انتقال إضافي للمواقع البعيدة',v_far,public.nv_price_num(c->'service'->'remote_visit')) || '{"g":"once"}');
    end if;
    v_lines := v_lines || (public.nv_price_line('assets', 'الأصول (' || v_lv || ' مستويات تصنيف)', v_assets, public.nv_price_num(c->'service'->'asset') * v_km * v_lm) || '{"g":"once"}');
    v_k := nullif(i->>'reports', '');
    if v_k is not null then
      v_v := c->'service'->'reports'->v_k;
      if v_v is null then v_warn := v_warn || to_jsonb('خيار تقارير غير معروف: ' || v_k);
      elsif public.nv_price_num(v_v->'amount') > 0 then v_lines := v_lines || (public.nv_price_line('rep:' || v_k, v_v->>'l', 1, public.nv_price_num(v_v->'amount')) || '{"g":"once"}'); end if;
    end if;
    v_q := greatest(0, least(60, floor(public.nv_price_num(i->'view_months', 0))));
    if v_q > 0 and not i ? 'after_access' then v_lines := v_lines || (public.nv_price_line('view', 'مشاهدة البيانات بعد التسليم (شهرياً)', v_q, public.nv_price_num(c->'service'->'view_month')) || '{"g":"sub"}'); end if;
    -- Existing service prices reused for one-time additions, not charged again in the deferred subscription.
    v_s:=c->'rent'->'svc';
    v_q:=greatest(0,least(500,floor(public.nv_price_num(i->'training',0))));
    if v_q>0 then v_lines:=v_lines||(public.nv_price_line('training','جلسات تدريب إضافية',v_q,public.nv_price_num(v_s->'training'))||'{"g":"once"}'); end if;
    v_q:=greatest(0,least(500,floor(public.nv_price_num(i->'custom_days',0))));
    if v_q>0 then v_lines:=v_lines||(public.nv_price_line('custom','تخصيص وربط مع أنظمتكم (يوم عمل)',v_q,public.nv_price_num(v_s->'custom'))||'{"g":"once"}'); end if;
    if i->>'whitelabel'='true' then v_lines:=v_lines||(public.nv_price_line('whitelabel','نسخة بشعاركم واسمكم',1,public.nv_price_num(v_s->'whitelabel'))||'{"g":"once"}'); end if;
    -- Never include the after-delivery estimate in the current payable project total.
    v_access:=coalesce(i->>'after_access','none');
    if v_access not in ('none','view','full') then raise exception 'invalid after access'; end if;
    v_am:=greatest(1,least(60,floor(public.nv_price_num(i->'after_months',12))))::int;
    v_after_input:='{}';
    for v_k,v_add in select * from jsonb_each(case when jsonb_typeof(i->'addons')='object' then i->'addons' else '{}' end) loop
      v_v:=c->'addons'->v_k;
      if v_v is null or not coalesce((v_v->>'on')::boolean,false) or not coalesce((v_v->>'service')::boolean,false) then raise exception 'addon unavailable: %',v_k; end if;
      if v_v->>'unit'='month' and public.nv_price_num(v_add)>0 then
        v_after_lines:=v_after_lines||(public.nv_price_line('addon:'||v_k,(v_v->>'l')||' (لكل الفترة)',1,public.nv_price_num(v_v->'price')*v_am)||jsonb_build_object('g','sub','pm',public.nv_price_num(v_v->'price')));
      end if;
    end loop;
    if v_access='full' then
      -- Rental components are calculated by the same canonical server formula; no tagging, labels or selected one-time services.
      v_after_q:=public.nv_price_calc(c,jsonb_build_object('mode','rent','kind','baseline','levels',v_lv,'assets',v_assets,'users',public.nv_price_num(i->'after_users',5),'months',v_am,'billing',coalesce(i->>'after_billing','month'),'modules',coalesce(i->'after_modules','[]'),'mod_users',coalesce(i->'after_mod_users','{}'),'host',coalesce(i->>'after_host','cloud')));
      -- Generic recurring service-only add-ons are separate from the rental plan (not discounted twice).
      select coalesce(sum((x->>'amount')::numeric),0) into v_at from jsonb_array_elements(v_after_lines) x;
      v_ad:=(v_after_q->>'after')::numeric+v_at;
      v_av:=round(v_ad*public.nv_price_num(c->'vat')/100,2);
      v_after_q:=v_after_q||jsonb_build_object('lines',(v_after_q->'lines')||v_after_lines,
       'sub',(v_after_q->>'sub')::numeric+v_at,'sub_total',(v_after_q->>'sub_total')::numeric+v_at,
       'after',v_ad,'vat',v_av,'total',v_ad+v_av,'monthly',round(coalesce((v_after_q->>'monthly')::numeric,0)+v_at/v_am,2),
       'per_month',round((v_ad+v_av)/v_am,2),'year1',(v_after_q->>'year1')::numeric+v_at*least(v_am,12)/v_am);
    else
      if v_access='view' then v_after_lines:=v_after_lines||(public.nv_price_line('view','مشاهدة البيانات بعد التسليم (شهرياً)',v_am,public.nv_price_num(c->'service'->'view_month'))||jsonb_build_object('g','sub','pm',public.nv_price_num(c->'service'->'view_month'))); end if;
      if jsonb_array_length(v_after_lines)>0 then
        select coalesce(sum((x->>'amount')::numeric),0) into v_at from jsonb_array_elements(v_after_lines) x;
        v_av:=round(v_at*public.nv_price_num(c->'vat')/100,2);
        v_after_q:=jsonb_build_object('lines',v_after_lines,'after',v_at,'vat',v_av,'total',v_at+v_av,'monthly',round(v_at/v_am,2),'once',0);
      end if;
    end if;
    if v_after_q is not null then v_after_q:=v_after_q||jsonb_build_object('access',v_access,'months',v_am,'start','after_delivery','payable_now',false); end if;
  end if;
  for v_k,v_add in select * from jsonb_each(case when jsonb_typeof(i->'addons')='object' then i->'addons' else '{}' end) loop
    v_v:=c->'addons'->v_k;
    if v_v is null or not coalesce((v_v->>'on')::boolean,false) or not coalesce((v_v->>v_mode)::boolean,false) then raise exception 'addon unavailable: %',v_k; end if;
    v_q:=greatest(0,least(500,floor(public.nv_price_num(v_add))));
    if v_q>0 and v_v->>'unit'='once' then v_lines:=v_lines||(public.nv_price_line('addon:'||v_k,v_v->>'l',v_q,public.nv_price_num(v_v->'price'))||'{"g":"once"}'); end if;
  end loop;
  if v_labels > 0 then v_lines := v_lines || (public.nv_price_line('labels', 'ملصقات QR مطبوعة', v_labels, public.nv_price_num(c->'label')) || '{"g":"once"}'); end if;
  select coalesce(sum((x->>'amount')::numeric), 0) into v_sub from jsonb_array_elements(v_lines) x;
  select coalesce(sum((x->>'amount')::numeric), 0) into v_subsum from jsonb_array_elements(v_lines) x where x->>'g' = 'sub';
  if v_mode = 'rent' then
    v_base := v_subsum;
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
    if v_subsum > 0 and v_dsum > 0 then v_monthly := round(v_monthly * (1 - v_dsum / v_subsum), 2); end if;
  else
    select coalesce(sum((x->>'amount')::numeric), 0) into v_base from jsonb_array_elements(v_lines) x where x->>'k' = 'assets';
    select public.nv_price_num(t->'pct') into v_pct from jsonb_array_elements(coalesce(c->'service'->'asset_vol', '[]')) t
      where v_assets >= public.nv_price_num(t->'min') order by public.nv_price_num(t->'min') desc limit 1;
    if coalesce(v_pct, 0) > 0 then
      v_disc := v_disc || jsonb_build_object('k', 'vol', 'l', 'خصم الكمية (' || v_assets || ' أصل)', 'pct', v_pct, 'base', v_base, 'amount', round(v_base * v_pct / 100, 2));
      v_dsum := v_dsum + round(v_base * v_pct / 100, 2);
    end if;
  end if;
  select coalesce(sum((x->>'amount')::numeric), 0) into v_once from jsonb_array_elements(v_lines) x where x->>'g' = 'once';
  v_after := v_sub - v_dsum;
  v_min := public.nv_price_num(c->'min_total');
  if v_after < v_min then v_after := v_min; v_min_applied := true; end if;
  v_vat := round(v_after * public.nv_price_num(c->'vat') / 100, 2);
  return jsonb_build_object('ok', true, 'mode', v_mode, 'kind', v_kind, 'levels', v_lv, 'lines', v_lines, 'sub', v_sub, 'discounts', v_disc,
    'after', v_after, 'min_applied', v_min_applied, 'min_total', v_min, 'vat_pct', public.nv_price_num(c->'vat'), 'vat', v_vat, 'total', v_after + v_vat,
    'currency', coalesce(c->>'currency', 'SAR'), 'months', v_months, 'buildings', v_nb,
    'per_month', case when v_mode = 'rent' then round((v_after + v_vat) / v_months, 2) end, 'warnings', v_warn,
    'host', case when v_mode = 'rent' then v_host end, 'contact', v_contact, 'monthly', case when v_mode = 'rent' then v_monthly end,
    'once', v_once, 'sub_total', v_subsum - v_dsum, 'rise_pct', case when v_mode = 'rent' then public.nv_price_num(c->'rent'->'rise', 0) end,
    'year1', case when v_mode = 'rent' then round(v_monthly * least(12, v_months) + v_once, 2) end) || case when v_after_q is null then '{}'::jsonb else jsonb_build_object('after_sales',v_after_q) end;
end $f$;
revoke all on function public.nv_price_calc(jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.nv_price_fill(jsonb) from public, anon, authenticated;
revoke all on function public.nv_price_cfg_ok(jsonb) from public, anon;


-- the clean input a visitor may send (NV130 adds the rent keys host, mod_users, training, custom_days, tagging, whitelabel)
create or replace function public.nv_req_input(i jsonb) returns jsonb language plpgsql immutable as $f$
declare o jsonb := '{}'; b jsonb := '{}'; u jsonb := '{}'; k text; v jsonb;
begin
  if jsonb_typeof(i) is distinct from 'object' then raise exception 'invalid request'; end if;
  o := jsonb_build_object('mode', case when i->>'mode' = 'rent' then 'rent' else 'service' end,
    'kind', left(coalesce(i->>'kind', 'baseline'), 30),
    'levels', least(6, greatest(1, coalesce(public.nv_price_num(i->'levels', 4), 4)))::int,
    'assets', least(10000000, greatest(0, coalesce(public.nv_price_num(i->'assets', 0), 0)))::bigint,
    'labels', least(10000000, greatest(0, coalesce(public.nv_price_num(i->'labels', 0), 0)))::bigint);
  if o->>'mode' = 'rent' then
    if jsonb_typeof(i->'mod_users') = 'object' then
      for k, v in select * from jsonb_each(i->'mod_users') loop
        if k ~ '^[a-z0-9_]{1,30}$' and public.nv_price_num(v, 0) > 0 then u := u || jsonb_build_object(k, least(100000, floor(public.nv_price_num(v, 0)))::int); end if;
      end loop;
    end if;
    o := o || jsonb_build_object('users', least(100000, greatest(0, coalesce(public.nv_price_num(i->'users', 0), 0)))::int,
      'months', least(60, greatest(1, coalesce(public.nv_price_num(i->'months', 12), 12)))::int,
      'billing', case when i->>'billing' = 'year' then 'year' else 'month' end,
      'modules', coalesce((select jsonb_agg(distinct x) from jsonb_array_elements_text(case when jsonb_typeof(i->'modules') = 'array' then i->'modules' else '[]' end) x where x ~ '^[a-z0-9_]{1,30}$'), '[]'),
      'host', case when i->>'host' in ('onprem', 'enterprise') then i->>'host' else 'cloud' end,
      'mod_users', u,
      'training', least(500, greatest(0, coalesce(public.nv_price_num(i->'training', 0), 0)))::int,
      'custom_days', least(500, greatest(0, coalesce(public.nv_price_num(i->'custom_days', 0), 0)))::int,
      'tagging', coalesce(i->>'tagging', '') in ('true', '1'),
      'whitelabel', coalesce(i->>'whitelabel', '') in ('true', '1'));
  else
    if jsonb_typeof(i->'buildings') = 'object' then
      for k, v in select * from jsonb_each(i->'buildings') loop
        if length(k) <= 30 and public.nv_price_num(v, 0) > 0 then b := b || jsonb_build_object(k, least(100000, floor(public.nv_price_num(v, 0)))::int); end if;
      end loop;
    end if;
    o := o || jsonb_build_object('building_count', least(100000,greatest(0,floor(public.nv_price_num(i->'building_count',coalesce((select sum((x.value #>> '{}')::numeric) from jsonb_each(b) x),0))))),
      'site_count',least(100000,greatest(0,floor(public.nv_price_num(i->'site_count',0)))),
      'remote_sites',least(100000,greatest(0,floor(public.nv_price_num(i->'remote_sites',0)))),
      'estimated',coalesce(i->>'estimated','false')='true',
      'estimate_rooms',least(10000000,greatest(0,floor(public.nv_price_num(i->'estimate_rooms',0)))),
      'estimate_per_room',least(100000,greatest(0,floor(public.nv_price_num(i->'estimate_per_room',0)))),
      'estimate_shared',least(10000000,greatest(0,floor(public.nv_price_num(i->'estimate_shared',0)))),
      'buildings', b, 'far', least(100000, greatest(0, coalesce(public.nv_price_num(i->'far', 0), 0)))::int,
      'reports', left(coalesce(i->>'reports', ''), 30), 'view_months', least(60, greatest(0, coalesce(public.nv_price_num(i->'view_months', 0), 0)))::int);
  end if;
  if jsonb_typeof(i->'addons')='object' then
    o:=o||jsonb_build_object('addons',coalesce((select jsonb_object_agg(x.k,least(500,floor(public.nv_price_num(x.v)))) from jsonb_each(i->'addons') x(k,v) where x.k ~ '^[a-z0-9_]{1,30}$' and public.nv_price_num(x.v)>=1),'{}'::jsonb));
  end if;
  if o->>'mode'='service' then
    o:=o||jsonb_build_object('training',least(500,greatest(0,floor(public.nv_price_num(i->'training',0)))),'custom_days',least(500,greatest(0,floor(public.nv_price_num(i->'custom_days',0)))),'whitelabel',i->>'whitelabel'='true');
    if i ? 'after_access' then
      if coalesce(i->>'after_access','') not in ('none','view','full') then raise exception 'invalid after access'; end if;
      o:=o||jsonb_build_object('after_access',i->>'after_access','after_months',least(60,greatest(1,floor(public.nv_price_num(i->'after_months',12)))),'after_users',least(100000,greatest(1,floor(public.nv_price_num(i->'after_users',5)))),'after_billing',case when i->>'after_billing'='year' then 'year' else 'month' end,'after_host',case when i->>'after_host' in ('onprem','enterprise') then i->>'after_host' else 'cloud' end,
      'after_modules',coalesce((select jsonb_agg(distinct x) from jsonb_array_elements_text(case when jsonb_typeof(i->'after_modules')='array' then i->'after_modules' else '[]' end) x where x ~ '^[a-z0-9_]{1,30}$'),'[]'));
      o:=o||'{"view_months":0}'::jsonb;
    end if;
  end if;
  if o->>'mode'='service' and o->>'estimated'='true' then
    o := o || jsonb_build_object('assets',least(10000000, (o->>'estimate_rooms')::numeric*(o->>'estimate_per_room')::numeric+(o->>'estimate_shared')::numeric));
  end if;
  return o;
end $f$;

-- the public projection: NV130 shows every unit price on the calculator (the owner chose open prices)
create or replace function public.nv_price_public() returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare c jsonb;
begin
  if to_regclass('public.nv_price_cfg') is null then return jsonb_build_object('ok', false); end if;
  c := public.nv_price_fill(public.nv_price_cur());
  return jsonb_build_object('ok', true, 'currency', c->>'currency', 'vat', c->'vat',
    'kinds', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l', 'mult', v->'mult')), '{}') from jsonb_each(c->'kinds') x(k, v) where coalesce((v->>'on')::boolean, true)),
    'sizes', (select coalesce(jsonb_agg(k order by (c->'service'->'bld'->>k)::numeric desc, k), '[]') from jsonb_object_keys(c->'service'->'bld') k),
    'modules', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l', 'month', v->'month', 'per', coalesce(v->>'per', 'org'), 'g', coalesce(v->>'g', ''), 'd', coalesce(v->>'d', ''))), '{}') from jsonb_each(c->'rent'->'modules') x(k, v) where coalesce((v->>'on')::boolean, true)),
    'reports', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l', 'amount', v->'amount')), '{}') from jsonb_each(c->'service'->'reports') x(k, v)),
    'users_incl', c->'rent'->'users_incl', 'yearly', c->'rent'->'yearly', 'terms', c->'rent'->'terms', 'vol', c->'service'->'asset_vol', 'min_total', c->'min_total',
    'v130', true, 'asset_pricing', true, 'after_sales_v140', true, 'addons',(select coalesce(jsonb_object_agg(k,v),'{}') from jsonb_each(c->'addons') x(k,v) where (v->>'on')::boolean), 'levels', c->'levels', 'label', c->'label',
    'rent', jsonb_build_object('base_month', c->'rent'->'base_month', 'user_month', c->'rent'->'user_month', 'tiers', c->'rent'->'tiers', 'rise', c->'rent'->'rise',
      'svc', c->'rent'->'svc', 'host', c->'rent'->'host'),
    'service', jsonb_build_object('asset', c->'service'->'asset', 'project_setup', c->'service'->'project_setup', 'site_visit', c->'service'->'site_visit', 'remote_visit', c->'service'->'remote_visit', 'view_month', c->'service'->'view_month'));
end $f$;

do $g$ begin
  if to_regclass('public.nv_price_cfg') is null then return; end if;
  revoke all on function public.nv_req_input(jsonb) from public, anon, authenticated;
  revoke all on function public.nv_price_public() from public;
  grant execute on function public.nv_price_public() to anon, authenticated;
end $g$;
commit;
