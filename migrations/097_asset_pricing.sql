-- NV139 provider only. Asset-based service pricing; existing issued quotes/invoices are not rewritten.
-- New optional project/site/remote fees default to 0, and old building discounts are not repurposed.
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
    if v_q > 0 then v_lines := v_lines || (public.nv_price_line('view', 'مشاهدة البيانات بعد التسليم (شهرياً)', v_q, public.nv_price_num(c->'service'->'view_month')) || '{"g":"sub"}'); end if;
  end if;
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
    'year1', case when v_mode = 'rent' then round(v_monthly * least(12, v_months) + v_once, 2) end);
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
    'v130', true, 'asset_pricing', true, 'levels', c->'levels', 'label', c->'label',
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
create or replace function public.nv_req_apply(p_id uuid, p_in jsonb) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare i jsonb := p_in; f record; s text; n int; b jsonb := '{}'; d jsonb; qi int;
begin
  if i->>'mode' = 'service' then
    select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'buildings' and ok;
    if f.request_id is not null then
      for s, n in select k, (v)::int from jsonb_each_text(coalesce(f.tally->'size', '{}')) x(k, v) loop b := b || jsonb_build_object(s, n); end loop;
      i := i || jsonb_build_object('buildings', b, 'building_count', f.rows, 'far', coalesce((f.tally->'far'->>'نعم')::int, 0), 'from_file', jsonb_build_object('buildings', f.rows));
    end if;
  end if;
  select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'assets' and ok;
  if f.request_id is not null then
    d := public.nv_xtpl_def('assets');
    select i2 - 1 into qi from jsonb_array_elements(d->'cols') with ordinality x(c, i2) where c->>'k' = 'qty';
    i := i || jsonb_build_object('estimated',false,'assets', coalesce((select sum(greatest(1, coalesce(nullif(r->>qi, '')::numeric, 1))) from jsonb_array_elements(f.data) r), f.rows))
          || jsonb_build_object('from_file', coalesce(i->'from_file', '{}') || jsonb_build_object('assets', f.rows));
  end if;
  return i;
end $f$;

create or replace function public.nv_request_quote(p_token text) returns jsonb language plpgsql security definer set search_path=public, extensions as $f$
declare r public.nv_requests; q public.nv_quotes; v_no text; v_n int; v_key text; v_buyer jsonb; v_seller jsonb; v_until date; v_ver int; u uuid;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  perform public.nv_req_reprice(r.id);
  select * into r from public.nv_requests where id = r.id for update;
  if r.mode='service' and coalesce(r.input->>'estimated','false')='true' then raise exception 'confirm asset count before formal quote'; end if;
  if not public.nv_req_files_ok(r) then raise exception 'files incomplete'; end if;
  if r.quote is null or r.quote ? 'error' or coalesce((r.quote->>'total')::numeric, 0) <= 0 then raise exception 'price unavailable'; end if;
  select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
  if q.id is not null and q.status = 'issued' and q.valid_until >= (now() at time zone 'Asia/Riyadh')::date and q.input = r.input and q.quote = r.quote
     and q.price_ver = coalesce(r.price_ver, 0) and q.project = coalesce(r.project, '{}') then
    return public.nv_req_quote_view(q) || jsonb_build_object('reused', true);
  end if;
  if (select count(*) from public.nv_quotes where request_id = r.id and issued_at > now() - interval '1 day') >= 20 then raise exception 'too many quotes'; end if;
  update public.nv_quotes set status = 'superseded' where request_id = r.id and status = 'issued';
  v_seller := public.nv_req_seller();
  v_buyer := jsonb_build_object('name', r.name, 'company', r.company, 'email', r.email, 'phone', r.phone, 'city', r.city, 'owner_code', r.owner_code) || coalesce(r.buyer, '{}');
  v_until := (now() at time zone 'Asia/Riyadh')::date + 30;
  v_ver := coalesce(q.ver, 0) + 1;
  perform pg_advisory_xact_lock(hashtext('nv_quotes'));
  v_key := 'QT-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY');
  insert into public.nv_inv_seq(k, n) values (v_key, 0) on conflict do nothing;
  update public.nv_inv_seq set n = n + 1 where k = v_key returning n into v_n;
  v_no := v_key || '-' || lpad(v_n::text, 4, '0');
  insert into public.nv_quotes(no, request_id, ver, valid_until, input, quote, price_ver, project, buyer, seller, hash)
  values (v_no, r.id, v_ver, v_until, r.input, r.quote, coalesce(r.price_ver, 0), coalesce(r.project, '{}'), v_buyer, v_seller,
    encode(digest(v_no || '|' || r.code || '|' || r.input::text || '|' || r.quote::text || '|' || coalesce(r.project, '{}')::text || '|' || v_until::text, 'sha256'), 'hex'))
  returning * into q;
  update public.nv_requests set quote_id = q.id, status = 'quoted', updated_at = now() where id = r.id;
  begin
    for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
      perform public.nv_push_add(u, 'lead', '📄 عرض سعر ' || q.no, r.code || ' — ' || coalesce(r.company, r.name) || ' — ' || coalesce(r.quote->>'total', '') || ' SAR', '#admin/requests', 'qt-' || r.code);
    end loop;
  exception when others then null; end;
  return public.nv_req_quote_view(q) || jsonb_build_object('reused', false);
end $f$;
-- Keep existing workbook column positions/fingerprint: only loosen metadata validation (no structural change).
update public.nv_xtpl
set cols=(select jsonb_agg(case when x->>'k'='size' then x||jsonb_build_object('req',false,'hint','اختياري للتخطيط فقط — لا يؤثر في السعر') else x end order by n) from jsonb_array_elements(cols) with ordinality a(x,n)),
 note=case when note='كل سطر مبنى واحد. معرّف المبنى لا يتكرر، والحجم من القائمة.' then 'كل سطر مبنى واحد. معرّف المبنى لا يتكرر. الحجم اختياري للتخطيط فقط ولا يؤثر في السعر.' else note end
where id='buildings' and exists(select 1 from jsonb_array_elements(cols) x where x->>'k'='size');
commit;
