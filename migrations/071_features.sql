-- NV93 — feature status and extra survey fields. Run in EVERY database (client databases and the platform project) after 070. Idempotent.
--  (1) settings key «features» {key: 'on' | 'beta' | 'soon'}: the system Admin sets each part of the platform as launched, trial or coming soon.
--      It is a display rule: the app labels trial parts and hides parts that are coming soon from everyone but the system Admin;
--      nv_public_settings returns it so the public front page shows the same badges.
--  (2) settings key «afields» {fields:[{k, l, en, d, t text|number|date|select|yesno, opts[], req, on}]}: extra data the field team
--      collects for every asset (shown in the field form, the asset page and the register export). Values in nv_collections.xf {k: value}.
begin;
alter table public.nv_collections add column if not exists xf jsonb;
do $do$ begin
  alter table public.nv_collections add constraint nv_coll_xf_chk check (xf is null or (jsonb_typeof(xf)='object' and pg_column_size(xf)<=8000));
exception when duplicate_object then null; end $do$;

create or replace function public.nv_features_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare k text;
begin
  if jsonb_typeof(p) is distinct from 'object' then return false; end if;
  if (select count(*) from jsonb_object_keys(p))>80 then return false; end if;
  for k in select jsonb_object_keys(p) loop
    if k !~ '^[a-z0-9_]{1,30}$' or jsonb_typeof(p->k) is distinct from 'string' or p->>k not in ('on','beta','soon') then return false; end if;
  end loop;
  return true;
end $$;

create or replace function public.nv_afields_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare x jsonb; o jsonb; seen text[]:='{}';
begin
  if jsonb_typeof(p) is distinct from 'object' or exists(select 1 from jsonb_object_keys(p) k where k <> 'fields') then return false; end if;
  if jsonb_typeof(p->'fields') is distinct from 'array' or jsonb_array_length(p->'fields')>30 or pg_column_size(p)>20000 then return false; end if;
  for x in select * from jsonb_array_elements(p->'fields') loop
    if jsonb_typeof(x) is distinct from 'object' or exists(select 1 from jsonb_object_keys(x) k where k not in ('k','l','en','d','t','opts','req','on')) then return false; end if;
    if jsonb_typeof(x->'k') is distinct from 'string' or x->>'k' !~ '^f[0-9]{1,4}$' or x->>'k' = any(seen) then return false; end if;
    seen:=seen||(x->>'k');
    if jsonb_typeof(x->'l') is distinct from 'string' or length(btrim(x->>'l')) not between 1 and 60 then return false; end if;
    if x ? 'en' and (jsonb_typeof(x->'en') is distinct from 'string' or length(x->>'en')>60) then return false; end if;
    if x ? 'd' and (jsonb_typeof(x->'d') is distinct from 'string' or length(x->>'d')>300) then return false; end if;
    if jsonb_typeof(x->'t') is distinct from 'string' or x->>'t' not in ('text','number','date','select','yesno') then return false; end if;
    if x ? 'req' and jsonb_typeof(x->'req') is distinct from 'boolean' then return false; end if;
    if x ? 'on' and jsonb_typeof(x->'on') is distinct from 'boolean' then return false; end if;
    if x ? 'opts' then
      if jsonb_typeof(x->'opts') is distinct from 'array' or jsonb_array_length(x->'opts')>50 then return false; end if;
      for o in select * from jsonb_array_elements(x->'opts') loop
        if jsonb_typeof(o) is distinct from 'string' or length(btrim(o#>>'{}')) not between 1 and 60 then return false; end if;
      end loop;
    end if;
    if x->>'t'='select' and coalesce(jsonb_array_length(x->'opts'),0)<1 then return false; end if;
  end loop;
  return true;
end $$;

-- settings: accept and project «features» and «afields» (the rest is the NV90 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos','catalog','features','afields')) then raise exception 'unknown setting'; end if;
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
     ||case when jsonb_typeof(d->'afields')='object' then jsonb_build_object('afields',d->'afields') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- the front page reads the contact details and the feature status with the public key
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',38,'lifecycle_version',44,'leads',true,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo',
   'contact',case when jsonb_typeof(data->'contact')='object' then data->'contact' else null end,
   'features',case when jsonb_typeof(data->'features')='object' then data->'features' else null end)) from public.nv_settings where id=1
$$;
revoke all on function public.nv_public_settings() from public;
grant execute on function public.nv_public_settings() to anon,authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','071','items',jsonb_build_array(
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
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf'))));
end $$;
notify pgrst, 'reload schema';
commit;
