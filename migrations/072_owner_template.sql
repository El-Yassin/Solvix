-- NV94 — the owner's project agreement (template). Run in EVERY database after 071. Idempotent.
--  Settings key «tpl» {ok:{step: true}, owner:{name, rep, phone, email, ref, consultant}, scope:{types:[type ids]} (no scope = every asset type),
--  notes, agreed_at, agreed_by}: what was agreed with the owner when the project was added — who approves the survey (the approval path),
--  the classification levels («catalog»), which assets are surveyed (scope), the project type (nv_projects.kind), the owner and the logos
--  («logos»), and the other data (building form, extra fields, label). The field form lists only the asset types in scope.
begin;
create or replace function public.nv_tpl_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare k text; x jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' or pg_column_size(p)>120000 then return false; end if;
  for k in select jsonb_object_keys(p) loop if k not in ('ok','owner','scope','notes','agreed_at','agreed_by') then return false; end if; end loop;
  if p ? 'ok' and jsonb_typeof(p->'ok') is distinct from 'object' then return false; end if;
  if p ? 'ok' and exists(select 1 from jsonb_each(p->'ok') e where e.key !~ '^[a-z0-9_]{1,20}$' or jsonb_typeof(e.value) is distinct from 'boolean') then return false; end if;
  if p ? 'owner' then
    if jsonb_typeof(p->'owner') is distinct from 'object' then return false; end if;
    for k in select jsonb_object_keys(p->'owner') loop
      if k not in ('name','rep','phone','email','ref','consultant') or jsonb_typeof(p->'owner'->k) is distinct from 'string' or length(p->'owner'->>k)>200 then return false; end if;
    end loop;
  end if;
  if p ? 'scope' and jsonb_typeof(p->'scope') is distinct from 'null' then
    if jsonb_typeof(p->'scope') is distinct from 'object' or jsonb_typeof(p->'scope'->'types') is distinct from 'array' or jsonb_array_length(p->'scope'->'types')>5000 then return false; end if;
    for x in select * from jsonb_array_elements(p->'scope'->'types') loop if jsonb_typeof(x) is distinct from 'string' or length(x#>>'{}')>80 then return false; end if; end loop;
  end if;
  if p ? 'notes' and (jsonb_typeof(p->'notes') is distinct from 'string' or length(p->>'notes')>4000) then return false; end if;
  if p ? 'agreed_at' and jsonb_typeof(p->'agreed_at') not in ('string','null') then return false; end if;
  if p ? 'agreed_by' and jsonb_typeof(p->'agreed_by') not in ('string','null') then return false; end if;
  return true;
end $$;

-- settings: accept and project «tpl» (the rest is the NV93 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos','catalog','features','afields','tpl')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  if p_data ? 'logos' and (jsonb_typeof(p_data->'logos') is distinct from 'object' or not public.nv_logos_ok(p_data->'logos')) then raise exception 'invalid logos'; end if;
  if p_data ? 'catalog' and not public.nv_catalog_ok(p_data->'catalog') then raise exception 'invalid catalog levels'; end if;
  if p_data ? 'features' then
    if not public.nv_features_ok(p_data->'features') then raise exception 'invalid feature status'; end if;
    -- only the system Admin decides what is launched, trial or coming soon
    if not public.nv_is_sys() then
      select data into d from public.nv_settings where id=1;
      if (p_data->'features') is distinct from coalesce(d->'features','{}'::jsonb) then raise exception 'not allowed' using errcode='42501'; end if;
    end if;
  end if;
  if p_data ? 'afields' and not public.nv_afields_ok(p_data->'afields') then raise exception 'invalid extra fields'; end if;
  if p_data ? 'tpl' and not public.nv_tpl_ok(p_data->'tpl') then raise exception 'invalid project template'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'logos')='object' then jsonb_build_object('logos',d->'logos') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'catalog')='object' then jsonb_build_object('catalog',d->'catalog') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'features')='object' then jsonb_build_object('features',d->'features') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'afields')='object' then jsonb_build_object('afields',d->'afields') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'tpl')='object' then jsonb_build_object('tpl',d->'tpl') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','072','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf')),
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok'))));
end $$;
notify pgrst, 'reload schema';
commit;
