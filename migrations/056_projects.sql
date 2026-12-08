-- NV74: projects inside the client's database (phase 1 of the SaaS roadmap).
--  One Supabase project per client company; inside it the client may run several projects. A project groups buildings
--  (nv_schools.project_id) and through them every asset, room and report. Projects are written only through nv_project_save /
--  nv_project_delete (permission «edit»); everyone who may read the data (management, read-only, field supervisors) reads them.
--  The subscription gets max_projects (null = no limit): active and paused projects count, closed ones do not.
begin;
create table if not exists public.nv_projects(
 id text primary key default ('p'||replace(gen_random_uuid()::text,'-','')),
 code text not null check(length(trim(code)) between 1 and 40),
 name text not null check(length(trim(name)) between 1 and 160),
 client text not null default '',
 status text not null default 'active' check(status in('active','paused','closed')),
 starts_on date, ends_on date,
 notes text not null default '',
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), updated_by text);
create unique index if not exists nv_projects_code on public.nv_projects(lower(trim(code)));
alter table public.nv_projects enable row level security;
revoke all on public.nv_projects from public,anon,authenticated;
grant select on public.nv_projects to authenticated;
drop policy if exists nv_projects_read on public.nv_projects;
create policy nv_projects_read on public.nv_projects for select to authenticated using (public.nv_can_read() or public.nv_my_emp() is not null);
alter table public.nv_schools add column if not exists project_id text references public.nv_projects(id) on delete set null;
create index if not exists nv_schools_project on public.nv_schools(project_id);
alter table public.nv_subscription add column if not exists max_projects int check(max_projects>=0);

-- create / edit a project; returns the saved row
create or replace function public.nv_project_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_projects; v_id text:=nullif(trim(p->>'id'),''); v_status text:=coalesce(nullif(p->>'status',''),'active');
  lim int; n int; who text:=(select email from public.nv_staff where user_id=auth.uid());
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if v_status not in('active','paused','closed') then raise exception 'invalid status'; end if;
  if length(trim(coalesce(p->>'code','')))=0 or length(trim(coalesce(p->>'name','')))=0 then raise exception 'code and name required'; end if;
  if nullif(p->>'starts_on','') is not null and nullif(p->>'ends_on','') is not null and (p->>'ends_on')::date<(p->>'starts_on')::date then raise exception 'end before start'; end if;
  if exists(select 1 from public.nv_projects where lower(trim(code))=lower(trim(p->>'code')) and id is distinct from v_id) then raise exception 'project code exists'; end if;
  if v_status<>'closed' and not public.nv_is_sys() then
    select max_projects into lim from public.nv_subscription where id=1;
    select count(*) into n from public.nv_projects where status<>'closed' and id is distinct from v_id;
    if lim is not null and n+1>lim then raise exception 'subscription limit reached: projects (%)',lim; end if;
  end if;
  if v_id is null then
    insert into public.nv_projects(code,name,client,status,starts_on,ends_on,notes,updated_by)
    values(trim(p->>'code'),trim(p->>'name'),coalesce(p->>'client',''),v_status,nullif(p->>'starts_on','')::date,nullif(p->>'ends_on','')::date,coalesce(p->>'notes',''),who) returning * into r;
  else
    update public.nv_projects set code=trim(p->>'code'),name=trim(p->>'name'),client=coalesce(p->>'client',client),status=v_status,
      starts_on=nullif(p->>'starts_on','')::date,ends_on=nullif(p->>'ends_on','')::date,notes=coalesce(p->>'notes',notes),updated_at=now(),updated_by=who
    where id=v_id returning * into r;
    if not found then raise exception 'project not found'; end if;
  end if;
  return to_jsonb(r);
end $$;
-- delete a project only when no building belongs to it (close it instead when it has buildings)
create or replace function public.nv_project_delete(p_id text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_perm('delete') then raise exception 'not allowed' using errcode='42501'; end if;
  if exists(select 1 from public.nv_schools where project_id=p_id) then raise exception 'project has buildings'; end if;
  delete from public.nv_projects where id=p_id;
end $$;
revoke all on function public.nv_project_save(jsonb), public.nv_project_delete(text) from public,anon;
grant execute on function public.nv_project_save(jsonb), public.nv_project_delete(text) to authenticated;

-- the subscription knows the projects: limit + usage
create or replace function public.nv_sub_get() returns jsonb language sql stable security definer set search_path = public as $$
  select case when public.nv_member() then to_jsonb(s) - 'updated_by' || jsonb_build_object('ok', public.nv_sub_ok(), 'now', now(),
    'usage', jsonb_build_object('schools', (select count(*) from public.nv_schools), 'field', (select count(*) from public.nv_employees),
      'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active), 'assets', (select count(*) from public.nv_collections where type_id is not null),
      'projects', (select count(*) from public.nv_projects where status <> 'closed')),
    'log', case when public.nv_is_sys() then coalesce((select jsonb_agg(l order by l.at desc) from (select * from public.nv_sub_log order by at desc limit 50) l), '[]') end) end
  from public.nv_subscription s where s.id = 1 $$;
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
    notes = coalesce(p->>'notes', notes), updated_at = now(), updated_by = who where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, coalesce(nullif(p_action,''),'edit'), p);
  return public.nv_sub_get();
end $$;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','056','items',jsonb_build_array(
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
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects'))));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;
