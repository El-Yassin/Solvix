-- NV99 — the survey plan (خطة الحصر). Run in EVERY client database after 073. Idempotent.
--  One plan row per project × building: wave, dates, team leader, supervisor, approver (sign-in accounts), note.
--  Assessors per building (nv_employees), each with the level-1 categories he records (empty = every category).
--  nv_survey_cfg.mode: warn (default — the field app warns) | block (the server refuses an asset whose category
--  is not given to that assessor in that building). Writes only through the RPCs below (perm edit).
begin;
create table if not exists public.nv_survey_plan(
  id uuid primary key default gen_random_uuid(),
  project_id text references public.nv_projects(id) on delete cascade,
  school_id text not null references public.nv_schools(id) on delete cascade,
  wave text not null default '' check(length(wave)<=60),
  start_on date, end_on date,
  leader_id uuid references auth.users(id) on delete set null,
  supervisor_id uuid references auth.users(id) on delete set null,
  approver_id uuid references auth.users(id) on delete set null,
  note text not null default '' check(length(note)<=1000),
  revision int not null default 1,
  updated_at timestamptz not null default now(), updated_by uuid,
  check(end_on is null or start_on is null or end_on>=start_on));
create unique index if not exists nv_survey_plan_uq on public.nv_survey_plan(coalesce(project_id,''),school_id);
create table if not exists public.nv_survey_assign(
  plan_id uuid not null references public.nv_survey_plan(id) on delete cascade,
  emp_id text not null references public.nv_employees(id) on delete cascade,
  cats text[] not null default '{}',
  primary key(plan_id,emp_id));
create index if not exists nv_survey_assign_emp on public.nv_survey_assign(emp_id);
create table if not exists public.nv_survey_cfg(id int primary key default 1 check(id=1), mode text not null default 'warn' check(mode in('warn','block')),
  updated_at timestamptz not null default now(), updated_by uuid);
insert into public.nv_survey_cfg(id) values(1) on conflict do nothing;
create table if not exists public.nv_survey_events(id bigint generated always as identity primary key, at timestamptz not null default now(),
  actor uuid, action text not null, project_id text, school_id text, detail jsonb not null default '{}');
do $$declare t text;begin
  foreach t in array array['nv_survey_plan','nv_survey_assign','nv_survey_cfg','nv_survey_events'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on public.%I from public,anon,authenticated',t);
  end loop;
end $$;

-- a sign-in account that may hold a plan role: an active staff member, or a field employee with a sign-in
create or replace function public.nv_survey_user_ok(p uuid) returns boolean language sql stable security definer set search_path=public as $$
  select p is null or exists(select 1 from public.nv_staff s where s.user_id=p and s.active) or exists(select 1 from public.nv_employees e where e.user_id=p) $$;

-- people the plan can name (staff + field employees); readers of the plan only
create or replace function public.nv_survey_people() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_perm('edit') or public.nv_can_read()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object(
    'staff',coalesce((select jsonb_agg(jsonb_build_object('id',s.user_id,'name',s.name,'email',s.email,'role',s.role) order by s.name) from public.nv_staff s where s.active),'[]'),
    'emps',coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'number',e.number,'name',e.name,'email',e.email,'user_id',e.user_id) order by e.name) from public.nv_employees e),'[]'));
end $$;

create or replace function public.nv_survey_row(p public.nv_survey_plan) returns jsonb language sql stable security definer set search_path=public as $$
  select to_jsonb(p)||jsonb_build_object('assess',coalesce((select jsonb_agg(jsonb_build_object('emp',a.emp_id,'cats',to_jsonb(a.cats)) order by a.emp_id) from public.nv_survey_assign a where a.plan_id=p.id),'[]')) $$;
revoke all on function public.nv_survey_row(public.nv_survey_plan) from public,anon,authenticated;

-- the plan of a project (null project = buildings without a project)
create or replace function public.nv_survey_list(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_perm('edit') or public.nv_can_read()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('mode',(select mode from public.nv_survey_cfg where id=1),'can',public.nv_perm('edit'),'can_cfg',public.nv_perm('settings'),
    'rows',coalesce((select jsonb_agg(public.nv_survey_row(p) order by p.wave,p.start_on nulls last) from public.nv_survey_plan p
      where p.project_id is not distinct from nullif(p_project,'') and public.nv_sch_in(p.school_id)),'[]'));
end $$;

-- save rows (all or nothing). p_rows: [{school_id, wave, start_on, end_on, leader_id, supervisor_id, approver_id, note, assess:[{emp, cats[]}]}]
-- p_replace: true = the plan of this project becomes exactly these rows (buildings not listed leave the plan)
create or replace function public.nv_survey_save(p_project text, p_rows jsonb, p_replace boolean default false) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r jsonb; a jsonb; pid uuid; pr text:=nullif(p_project,''); n int:=0; i int:=0; sid text; seen text[]:='{}'; cat text; used text[]; c text;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_rows)<>'array' then raise exception 'rows must be an array'; end if;
  if jsonb_array_length(p_rows)>5000 then raise exception 'too many rows'; end if;
  if pr is not null and not exists(select 1 from public.nv_projects where id=pr) then raise exception 'project not found'; end if;
  if pr is not null and not public.nv_proj_in(pr) then raise exception 'not allowed' using errcode='42501'; end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    i:=i+1; sid:=r->>'school_id';
    if sid is null or not exists(select 1 from public.nv_schools where id=sid) then raise exception 'row %: building not found', i; end if;
    if not public.nv_sch_in(sid) then raise exception 'row %: building out of your projects', i; end if;
    if sid = any(seen) then raise exception 'row %: building repeated', i; end if;
    seen:=seen||sid;
    if not (public.nv_survey_user_ok(nullif(r->>'leader_id','')::uuid) and public.nv_survey_user_ok(nullif(r->>'supervisor_id','')::uuid) and public.nv_survey_user_ok(nullif(r->>'approver_id','')::uuid))
      then raise exception 'row %: unknown account', i; end if;
    used:='{}';
    for a in select * from jsonb_array_elements(coalesce(r->'assess','[]')) loop
      if not exists(select 1 from public.nv_employees where id=a->>'emp') then raise exception 'row %: unknown assessor', i; end if;
      for cat in select jsonb_array_elements_text(coalesce(a->'cats','[]')) loop
        if not exists(select 1 from public.nv_categories where id=cat) then raise exception 'row %: unknown category', i; end if;
        if cat = any(used) then raise exception 'row %: category given twice: %', i, cat; end if;
        used:=used||cat;
      end loop;
    end loop;
    insert into public.nv_survey_plan(project_id,school_id,wave,start_on,end_on,leader_id,supervisor_id,approver_id,note,updated_by)
      values(pr,sid,coalesce(r->>'wave',''),nullif(r->>'start_on','')::date,nullif(r->>'end_on','')::date,nullif(r->>'leader_id','')::uuid,
        nullif(r->>'supervisor_id','')::uuid,nullif(r->>'approver_id','')::uuid,coalesce(r->>'note',''),auth.uid())
      on conflict(coalesce(project_id,''),school_id) do update set wave=excluded.wave,start_on=excluded.start_on,end_on=excluded.end_on,
        leader_id=excluded.leader_id,supervisor_id=excluded.supervisor_id,approver_id=excluded.approver_id,note=excluded.note,
        revision=nv_survey_plan.revision+1,updated_at=now(),updated_by=auth.uid()
      returning id into pid;
    delete from public.nv_survey_assign where plan_id=pid;
    insert into public.nv_survey_assign(plan_id,emp_id,cats)
      select pid,x->>'emp',coalesce(array(select jsonb_array_elements_text(coalesce(x->'cats','[]'))),'{}')
      from jsonb_array_elements(coalesce(r->'assess','[]')) x on conflict(plan_id,emp_id) do update set cats=excluded.cats;
    n:=n+1;
  end loop;
  if p_replace then
    delete from public.nv_survey_plan p where p.project_id is not distinct from pr and not (p.school_id = any(seen)) and public.nv_sch_in(p.school_id);
  end if;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),case when p_replace then 'replace' else 'save' end,pr,jsonb_build_object('rows',n));
  return jsonb_build_object('saved',n);
end $$;

create or replace function public.nv_survey_delete(p_project text, p_schools text[]) returns jsonb language plpgsql security definer set search_path=public as $$
declare n int;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  delete from public.nv_survey_plan p where p.project_id is not distinct from nullif(p_project,'') and p.school_id = any(p_schools) and public.nv_sch_in(p.school_id);
  get diagnostics n=row_count;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),'delete',nullif(p_project,''),jsonb_build_object('n',n,'schools',to_jsonb(p_schools)));
  return jsonb_build_object('deleted',n);
end $$;

-- hand an assessor's work to another one (all his buildings of the project, or the given ones); merges categories
create or replace function public.nv_survey_reassign(p_project text, p_from text, p_to text, p_schools text[] default null, p_reason text default '') returns jsonb
language plpgsql security definer set search_path=public as $$
declare r record; n int:=0;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if p_from=p_to or not exists(select 1 from public.nv_employees where id=p_to) then raise exception 'invalid assessor'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  for r in select a.plan_id,a.cats from public.nv_survey_assign a join public.nv_survey_plan p on p.id=a.plan_id
      where a.emp_id=p_from and p.project_id is not distinct from nullif(p_project,'') and (p_schools is null or p.school_id=any(p_schools)) and public.nv_sch_in(p.school_id) loop
    insert into public.nv_survey_assign(plan_id,emp_id,cats) values(r.plan_id,p_to,r.cats)
      on conflict(plan_id,emp_id) do update set cats=case when cardinality(nv_survey_assign.cats)=0 or cardinality(excluded.cats)=0 then '{}'
        else array(select distinct unnest(nv_survey_assign.cats||excluded.cats)) end;
    delete from public.nv_survey_assign where plan_id=r.plan_id and emp_id=p_from;
    update public.nv_survey_plan set revision=revision+1,updated_at=now(),updated_by=auth.uid() where id=r.plan_id;
    n:=n+1;
  end loop;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),'reassign',nullif(p_project,''),jsonb_build_object('from',p_from,'to',p_to,'n',n,'reason',p_reason));
  return jsonb_build_object('moved',n);
end $$;

create or replace function public.nv_survey_mode(p_mode text) returns jsonb language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if p_mode not in('warn','block') then raise exception 'invalid mode'; end if;
  update public.nv_survey_cfg set mode=p_mode,updated_at=now(),updated_by=auth.uid() where id=1;
  insert into public.nv_survey_events(actor,action,detail) values(auth.uid(),'mode',jsonb_build_object('mode',p_mode));
  return jsonb_build_object('mode',p_mode);
end $$;

create or replace function public.nv_survey_log(p_project text, p_limit int default 100) returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_perm('edit') or public.nv_can_read()) then raise exception 'not allowed' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(x) from (select e.at,e.action,e.detail,coalesce((select s.name from public.nv_staff s where s.user_id=e.actor),(select m.name from public.nv_employees m where m.user_id=e.actor),'') actor
    from public.nv_survey_events e where e.project_id is not distinct from nullif(p_project,'') or e.action='mode' order by e.id desc limit least(greatest(p_limit,1),500)) x),'[]');
end $$;

-- the field employee's own plan (also a team leader with a shared sign-in)
create or replace function public.nv_survey_my() returns jsonb language plpgsql stable security definer set search_path=public as $$
declare e text:=public.nv_my_emp();
begin
  return jsonb_build_object('mode',(select mode from public.nv_survey_cfg where id=1),'emp',e,
    'rows',coalesce((select jsonb_agg(jsonb_build_object('school_id',p.school_id,'project_id',p.project_id,'wave',p.wave,'start_on',p.start_on,'end_on',p.end_on,
      'cats',to_jsonb(a.cats),'team',(select jsonb_agg(jsonb_build_object('emp',b.emp_id,'name',m.name,'cats',to_jsonb(b.cats))) from public.nv_survey_assign b join public.nv_employees m on m.id=b.emp_id where b.plan_id=p.id),
      'leader',(select coalesce(s.name,m.name) from (select 1) z left join public.nv_staff s on s.user_id=p.leader_id left join public.nv_employees m on m.user_id=p.leader_id),
      'supervisor',(select coalesce(s.name,m.name) from (select 1) z left join public.nv_staff s on s.user_id=p.supervisor_id left join public.nv_employees m on m.user_id=p.supervisor_id),
      'approver',(select coalesce(s.name,m.name) from (select 1) z left join public.nv_staff s on s.user_id=p.approver_id left join public.nv_employees m on m.user_id=p.approver_id)))
      from public.nv_survey_plan p join public.nv_survey_assign a on a.plan_id=p.id where e is not null and a.emp_id=e),'[]'));
end $$;

-- block mode: an assessor with categories in this building may only record those
create or replace function public.nv_survey_guard_trg() returns trigger language plpgsql security definer set search_path=public as $$
declare cats text[]; found_any boolean; any_all boolean;
begin
  if new.category_id is null or (tg_op='UPDATE' and old.category_id is not distinct from new.category_id and old.school_id=new.school_id) then return new; end if;
  if coalesce((select mode from public.nv_survey_cfg where id=1),'warn')<>'block' or public.nv_perm('edit') then return new; end if;
  select bool_or(true), bool_or(cardinality(a.cats)=0) into found_any, any_all from public.nv_survey_assign a join public.nv_survey_plan p on p.id=a.plan_id
    where a.emp_id=new.employee_id and p.school_id=new.school_id;
  if found_any is null or any_all then return new; end if;
  select array(select distinct unnest(a.cats) from public.nv_survey_assign a join public.nv_survey_plan p on p.id=a.plan_id where a.emp_id=new.employee_id and p.school_id=new.school_id) into cats;
  if not (new.category_id = any(cats)) then raise exception 'category not assigned: %', new.category_id using errcode='42501'; end if;
  return new;
end $$;
drop trigger if exists nv_survey_guard_t on public.nv_collections;
create trigger nv_survey_guard_t before insert or update of category_id,school_id on public.nv_collections for each row execute function public.nv_survey_guard_trg();

revoke all on function public.nv_survey_user_ok(uuid), public.nv_survey_people(), public.nv_survey_list(text), public.nv_survey_save(text,jsonb,boolean),
  public.nv_survey_delete(text,text[]), public.nv_survey_reassign(text,text,text,text[],text), public.nv_survey_mode(text), public.nv_survey_log(text,int),
  public.nv_survey_my() from public,anon;
grant execute on function public.nv_survey_people(), public.nv_survey_list(text), public.nv_survey_save(text,jsonb,boolean),
  public.nv_survey_delete(text,text[]), public.nv_survey_reassign(text,text,text,text[],text), public.nv_survey_mode(text), public.nv_survey_log(text,int),
  public.nv_survey_my() to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','074','items',jsonb_build_array(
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
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok')),
    jsonb_build_object('m','073','name','المشاريع من المنصة وكود المالك','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='agreement')),
    jsonb_build_object('m','074','name','خطة الحصر وفرق المباني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_survey_plan'))));
end $$;
notify pgrst, 'reload schema';
commit;
