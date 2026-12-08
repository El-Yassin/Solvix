-- NV75 — platform parts per client + usage snapshot for the provider's owner dashboard (phase 2).
-- Runs in every client database AND in the provider's own project (the central nv_clients columns are added only where that table exists).
-- Idempotent: safe to run again.
begin;

-- 1) parts of the platform each client bought. modules = null → every part (older subscriptions keep working);
--    an object {key: true|false} → only the keys set to true. Keys: ai, recon, live, reports, analytics, map, projects.
alter table public.nv_subscription add column if not exists modules jsonb;
create or replace function public.nv_mod_keys() returns text[] language sql immutable as $$
  select array['ai','recon','live','reports','analytics','map','projects'] $$;
create or replace function public.nv_mods_clean(j jsonb) returns jsonb language sql immutable as $$
  select case when j is null or jsonb_typeof(j)<>'object' then null
    else (select coalesce(jsonb_object_agg(k, coalesce((j->>k)::boolean,false)),'{}'::jsonb) from unnest(public.nv_mod_keys()) k where j ? k) end $$;
create or replace function public.nv_mod(k text) returns boolean language sql stable security definer set search_path=public as $$
  select coalesce((select s.modules is null or coalesce((s.modules->>k)::boolean,false) from public.nv_subscription s where s.id=1), true) $$;
revoke all on function public.nv_mod(text) from public,anon;
grant execute on function public.nv_mod(text), public.nv_mod_keys(), public.nv_mods_clean(jsonb) to authenticated;

-- a part that is off refuses new rows on the server (the pages are hidden in the app as well)
create or replace function public.nv_mod_guard() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if tg_argv[0]='recon' then
    if not coalesce((to_jsonb(new)->>'recon')::boolean,false) then return new; end if;
  end if;
  if not public.nv_mod(tg_argv[0]) then raise exception 'module disabled: %', tg_argv[0] using errcode='42501'; end if;
  return new;
end $$;
drop trigger if exists nv_mod_ai on public.nv_ai_usage;
create trigger nv_mod_ai before insert or update on public.nv_ai_usage for each row execute function public.nv_mod_guard('ai');
drop trigger if exists nv_mod_projects on public.nv_projects;
create trigger nv_mod_projects before insert on public.nv_projects for each row execute function public.nv_mod_guard('projects');
drop trigger if exists nv_mod_recon on public.nv_inventory_cycles;
create trigger nv_mod_recon before insert on public.nv_inventory_cycles for each row execute function public.nv_mod_guard('recon');

-- the signed-in person learns the parts (nv_me.sub.modules)
create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'role', case when public.nv_perm('edit') or public.nv_perm('catalog') or public.nv_perm('users') or public.nv_perm('settings') or public.nv_perm('review') then 'admin'
                 when public.nv_can_read() then 'reader' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'sys', public.nv_is_sys(),
    'doc_access',public.nv_document_access45(),
    'perms', case when public.nv_can_read() then (select coalesce(jsonb_agg(k), '[]') from unnest(array['view','edit','delete','users','settings','catalog','review','export','import','backup']) k where public.nv_perm(k))
                  when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules, 'max_projects', s.max_projects) from public.nv_subscription s where s.id = 1),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;

create or replace function public.nv_sub_save(p jsonb, p_action text default 'edit') returns jsonb language plpgsql security definer set search_path = public as $$
declare who text := (select email from public.nv_staff where user_id = auth.uid());
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode = '42501'; end if;
  update public.nv_subscription set customer = coalesce(p->>'customer', customer), plan = coalesce(p->>'plan', plan),
    starts_at = case when p ? 'starts_at' then nullif(p->>'starts_at','')::timestamptz else starts_at end,
    ends_at = case when p ? 'ends_at' then nullif(p->>'ends_at','')::timestamptz else ends_at end,
    grace_days = coalesce((p->>'grace_days')::int, grace_days),
    max_schools = case when p ? 'max_schools' then nullif(p->>'max_schools','')::int else max_schools end,
    max_field = case when p ? 'max_field' then nullif(p->>'max_field','')::int else max_field end,
    max_staff = case when p ? 'max_staff' then nullif(p->>'max_staff','')::int else max_staff end,
    max_assets = case when p ? 'max_assets' then nullif(p->>'max_assets','')::int else max_assets end,
    max_projects = case when p ? 'max_projects' then nullif(p->>'max_projects','')::int else max_projects end,
    modules = case when p ? 'modules' then public.nv_mods_clean(p->'modules') else modules end,
    notes = coalesce(p->>'notes', notes), updated_at = now(), updated_by = who where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, coalesce(nullif(p_action,''),'edit'), p);
  return public.nv_sub_get();
end $$;

-- 2) usage snapshot read by the provider's control plane with the client's service key (never by a browser).
--    Numbers only: no names, buildings or assets leave the client database.
create or replace function public.nv_usage_snapshot() returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object(
    'at', now(),
    'schools', (select count(*) from public.nv_schools),
    'schools_done', (select count(*) from public.nv_schools where completed_at is not null),
    'field', (select count(*) from public.nv_employees),
    'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active),
    'assets', (select count(*) from public.nv_collections where type_id is not null),
    'assets_7', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '7 days'),
    'assets_30', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '30 days'),
    'projects', (select count(*) from public.nv_projects where status <> 'closed'),
    'active_7', (select count(*) from public.nv_presence where at > now() - interval '7 days'),
    'last_asset', (select max(submitted_at) from public.nv_collections),
    'last_seen', (select max(at) from public.nv_presence),
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules,
        'max_schools', s.max_schools, 'max_field', s.max_field, 'max_staff', s.max_staff, 'max_assets', s.max_assets, 'max_projects', s.max_projects)
      from public.nv_subscription s where s.id = 1),
    'schema', '057') $$;
revoke all on function public.nv_usage_snapshot() from public,anon,authenticated;
grant execute on function public.nv_usage_snapshot() to service_role;

-- 3) the provider's own project: the client list keeps the parts, the project limit and the last usage snapshot
do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists max_projects int check(max_projects>=0);
    alter table public.nv_clients add column if not exists modules jsonb;
    alter table public.nv_clients add column if not exists usage jsonb;
    alter table public.nv_clients add column if not exists usage_at timestamptz;
    alter table public.nv_clients add column if not exists usage_error text;
  end if;
end $do$;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','057','items',jsonb_build_array(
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
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot'))));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;
