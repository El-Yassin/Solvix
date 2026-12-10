-- Solvix — upgrade 061 → 064 (NV81–NV84) for a database that already ran solvix_setup.sql up to 060 (NV78).
-- Run it whole in Supabase → SQL Editor, in EVERY database (yours and every client's). Safe to run again.
-- 062 (client files archive) only acts in the provider database (it does nothing without nv_clients).

-- ===== NV81 (migration 061): report logos =====
-- NV81 — logos of the client, its consultant and the project owner on every report.
-- Run in EVERY database (client databases and the provider). Idempotent.
-- Client database: settings key «logos» {client, consultant, owner: PNG / JPEG / WebP data URL | null, names: {client, consultant, owner}}.
-- Provider database: nv_clients.logos (same shape); client-manager copies it into the client database.

do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists logos jsonb;
  end if;
end $do$;

create or replace function public.nv_logos_ok(p jsonb) returns boolean language plpgsql immutable set search_path=public as $$
declare k text; v jsonb;
begin
  if p is null or p='null'::jsonb then return true; end if;
  if jsonb_typeof(p)<>'object' or pg_column_size(p)>620000 then return false; end if;
  for k,v in select * from jsonb_each(p) loop
    if k in ('client','consultant','owner') then
      if v<>'null'::jsonb and (jsonb_typeof(v)<>'string' or length(v#>>'{}')>200000 or (v#>>'{}') !~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$') then return false; end if;
    elsif k='names' then
      if jsonb_typeof(v)<>'object' or exists(select 1 from jsonb_each(v) n where n.key not in ('client','consultant','owner') or jsonb_typeof(n.value)<>'string' or length(n.value#>>'{}')>120) then return false; end if;
    else return false; end if;
  end loop;
  return true;
end $$;

do $do$ begin
  if to_regclass('public.nv_clients') is not null and not exists(select 1 from pg_constraint where conname='nv_clients_logos_ok') then
    alter table public.nv_clients add constraint nv_clients_logos_ok check (public.nv_logos_ok(logos));
  end if;
end $do$;

-- settings: accept and project «logos» (the rest is the NV65 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  if p_data ? 'logos' and (jsonb_typeof(p_data->'logos') is distinct from 'object' or not public.nv_logos_ok(p_data->'logos')) then raise exception 'invalid logos'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'logos')='object' then jsonb_build_object('logos',d->'logos') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- ===== NV81 (migration 062): client profile archive =====
-- NV82 — the client profile archive (PROVIDER project; harmless elsewhere: it does nothing without nv_clients).
-- Every document the platform owner keeps with a client (signed contract, purchase order, invoices, letters, handover minutes…)
-- is stored in the private bucket nv-client-docs under <client id>/… and listed in nv_client_files. Files are never deleted:
-- «حذف» moves them to the archive with a reason, and they stay downloadable for the platform owner.
do $do$ begin
  if to_regclass('public.nv_clients') is null then return; end if;
  create table if not exists public.nv_client_files(
    id uuid primary key default gen_random_uuid(),
    client_id uuid not null references public.nv_clients(id) on delete restrict,
    kind text not null default 'other' check (kind in ('contract','po','invoice','letter','handover','legal','tech','other')),
    title text not null check (length(title) between 1 and 200),
    note text not null default '' check (length(note)<=2000),
    path text not null unique check (length(path)<=400),
    name text not null check (length(name) between 1 and 200),
    mime text not null default '' check (length(mime)<=120),
    size bigint not null default 0 check (size>=0 and size<=26214400),
    created_at timestamptz not null default now(),
    created_by uuid,
    created_email text not null default '',
    deleted_at timestamptz,
    deleted_by uuid,
    delete_reason text
  );
  create index if not exists nv_client_files_client on public.nv_client_files(client_id,created_at desc);
  alter table public.nv_client_files enable row level security;
  revoke all on public.nv_client_files from public,anon,authenticated;
end $do$;

insert into storage.buckets(id,name,public,file_size_limit) values('nv-client-docs','nv-client-docs',false,26214400) on conflict(id) do nothing;
update storage.buckets set public=false,file_size_limit=26214400 where id='nv-client-docs';

do $do$ begin
  execute $q$drop policy if exists p_nv_cdoc_read on storage.objects$q$;
  execute $q$drop policy if exists p_nv_cdoc_insert on storage.objects$q$;
  if to_regprocedure('public.nv_platform()') is not null then
    execute $q$create policy p_nv_cdoc_read on storage.objects for select using (bucket_id='nv-client-docs' and public.nv_platform())$q$;
    execute $q$create policy p_nv_cdoc_insert on storage.objects for insert with check (bucket_id='nv-client-docs' and public.nv_platform())$q$;
  end if;
exception when insufficient_privilege then
  raise notice 'nv-client-docs: لم تُحدَّث سياسات التخزين (لا صلاحية على storage.objects) — أضف سياستي القراءة والرفع لمالك المنصة من Storage ← Policies';
end $do$;

do $do$ begin
  if to_regclass('public.nv_client_files') is null then return; end if;

  execute $f$
  create or replace function public.nv_client_files_list(p_client uuid) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(to_jsonb(f) order by f.deleted_at nulls first,f.created_at desc) from public.nv_client_files f where f.client_id=p_client),'[]'::jsonb);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_add(p_client uuid,p jsonb) returns jsonb
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files; v_path text:=coalesce(p->>'path','');
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    if not exists(select 1 from public.nv_clients where id=p_client) then raise exception 'invalid client'; end if;
    -- the file must sit in this client's folder and already be uploaded
    if v_path !~ ('^'||p_client::text||'/[A-Za-z0-9._-]{1,250}$') then raise exception 'invalid path'; end if;
    if not exists(select 1 from storage.objects o where o.bucket_id='nv-client-docs' and o.name=v_path) then raise exception 'file not uploaded'; end if;
    insert into public.nv_client_files(client_id,kind,title,note,path,name,mime,size,created_by,created_email)
    values(p_client,coalesce(nullif(p->>'kind',''),'other'),left(coalesce(nullif(trim(p->>'title'),''),p->>'name','ملف'),200),left(coalesce(p->>'note',''),2000),v_path,
           left(coalesce(nullif(p->>'name',''),'file'),200),left(coalesce(p->>'mime',''),120),greatest(0,coalesce((p->>'size')::bigint,0)),auth.uid(),coalesce((select email from auth.users where id=auth.uid()),''))
    returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ADDED',p_client::text,jsonb_build_object('file',r.id,'title',r.title,'kind',r.kind,'name',r.name));
    return to_jsonb(r);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_archive(p_id uuid,p_reason text) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
    update public.nv_client_files set deleted_at=now(),deleted_by=auth.uid(),delete_reason=left(trim(p_reason),500) where id=p_id and deleted_at is null returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ARCHIVED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title,'reason',r.delete_reason));
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_restore(p_id uuid) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    update public.nv_client_files set deleted_at=null,deleted_by=null,delete_reason=null where id=p_id returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_RESTORED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title));
  end $b$;$f$;

  -- the client's history: audit rows of the client and of its files, newest first
  execute $f$
  create or replace function public.nv_client_history(p_client uuid,p_limit int default 200) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(x order by x.at desc) from (select a.at as at,a.operation as op,a.table_name as t,a.new_data as d,(select email from auth.users u where u.id=a.actor) as by
      from public.nv_audit a where a.row_id=p_client::text and a.table_name in ('nv_clients','nv_client_files') order by a.at desc limit least(greatest(coalesce(p_limit,200),1),1000)) x),'[]'::jsonb);
  end $b$;$f$;

  execute 'revoke all on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) from public,anon';
  execute 'grant execute on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) to authenticated';
end $do$;

-- ===== NV83 (migration 063): end of project =====
-- NV83 — end of a project. Run in EVERY database (client databases: stage of the subscription; provider: nv_clients.stage).
-- stage 'work'   = normal work (as before: after ends_at + grace the platform is read only).
-- stage 'view'   = read-only viewing rental: nobody writes; reading and export stay until ends_at + grace, then it closes by itself.
-- stage 'closed' = handed over and closed: only the system Admin (sysadmin) sees anything; the data stays until the platform owner deletes it.
alter table public.nv_subscription add column if not exists stage text not null default 'work';
alter table public.nv_subscription add column if not exists closed_at timestamptz;
alter table public.nv_subscription add column if not exists closed_note text not null default '';
alter table public.nv_subscription add column if not exists handover_at timestamptz;
do $do$ begin
  if not exists(select 1 from pg_constraint where conname='nv_subscription_stage_ok') then
    alter table public.nv_subscription add constraint nv_subscription_stage_ok check (stage in ('work','view','closed'));
  end if;
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists stage text not null default 'work';
    alter table public.nv_clients add column if not exists closed_note text not null default '';
    if not exists(select 1 from pg_constraint where conname='nv_clients_stage_ok') then
      alter table public.nv_clients add constraint nv_clients_stage_ok check (stage in ('work','view','closed'));
    end if;
  end if;
end $do$;

create or replace function public.nv_sub_closed() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select s.stage = 'closed' or (s.stage = 'view' and s.ends_at is not null and now() >= s.ends_at + make_interval(days => s.grace_days))
    from public.nv_subscription s where s.id = 1), false) $$;
-- writes need stage 'work' (and the period running)
create or replace function public.nv_sub_ok() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select s.stage = 'work' and (s.ends_at is null or now() < s.ends_at + make_interval(days => s.grace_days)) from public.nv_subscription s where s.id = 1), true) $$;
-- view / export stop too once the project is closed (the system Admin keeps everything)
create or replace function public.nv_perm(p text) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_is_sys() or (exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and coalesce((s.perms->>p)::boolean, public.nv_role_perm(s.role, p)))
     and (p in ('view','export') or public.nv_sub_ok()) and not public.nv_sub_closed()) $$;
create or replace function public.nv_can_read() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role <> 'client')
    and (public.nv_is_sys() or not public.nv_sub_closed()) $$;
create or replace function public.nv_member() returns boolean language sql stable as $$
  select public.nv_can_read() or (public.nv_my_emp() is not null and not public.nv_sub_closed()) $$;
create or replace function public.nv_client_project(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role = 'client' and (s.projects is null or p_id = any(s.projects))) $$;
create or replace function public.nv_client_school(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s join public.nv_schools b on b.id = p_id
    where s.user_id = auth.uid() and s.active and s.role = 'client' and (s.projects is null or b.project_id = any(s.projects))) $$;
revoke all on function public.nv_sub_closed() from public, anon;
grant execute on function public.nv_sub_closed() to authenticated;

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
    stage = case when p ? 'stage' and p->>'stage' in ('work','view','closed') then p->>'stage' else stage end,
    closed_at = case when p ? 'stage' and p->>'stage' = 'closed' and stage <> 'closed' then now() when p ? 'stage' and p->>'stage' <> 'closed' then null else closed_at end,
    closed_note = case when p ? 'closed_note' then left(coalesce(p->>'closed_note',''),500) else closed_note end,
    notes = coalesce(p->>'notes', notes), updated_at = now(), updated_by = who where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, coalesce(nullif(p_action,''),'edit'), p);
  return public.nv_sub_get();
end $$;

create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'role', case when public.nv_perm('edit') or public.nv_perm('catalog') or public.nv_perm('users') or public.nv_perm('settings') or public.nv_perm('review') then 'admin'
                 when public.nv_can_read() then 'reader' when public.nv_is_client() then 'client' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'sys', public.nv_is_sys(),
    'platform', public.nv_platform(),
    'hide', (select to_jsonb(st.hide) from public.nv_staff st where st.user_id = auth.uid() and st.active),
    'doc_access',public.nv_document_access45(),
    'perms', case when public.nv_can_read() then (select coalesce(jsonb_agg(k), '[]') from unnest(array['view','edit','delete','users','settings','catalog','review','export','import','backup']) k where public.nv_perm(k))
                  when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules, 'max_projects', s.max_projects, 'max_client', s.max_client, 'signoff', s.signoff, 'stage', s.stage, 'closed', public.nv_sub_closed(), 'closed_note', s.closed_note) from public.nv_subscription s where s.id = 1),
    'projects', (select to_jsonb(st.projects) from public.nv_staff st where st.user_id = auth.uid() and st.active and st.role = 'client'),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;

-- the handover package was downloaded (recorded in the subscription log; the platform owner sees it before closing)
create or replace function public.nv_handover_mark(p jsonb) returns void language plpgsql security definer set search_path = public as $$
declare who text := (select email from public.nv_staff where user_id = auth.uid());
begin
  if not (public.nv_perm('export') or public.nv_is_sys()) then raise exception 'not allowed' using errcode = '42501'; end if;
  update public.nv_subscription set handover_at = now() where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, 'handover', coalesce(p, '{}'::jsonb));
end $$;
revoke all on function public.nv_handover_mark(jsonb) from public, anon;
grant execute on function public.nv_handover_mark(jsonb) to authenticated;

-- ===== NV84 (migration 064): job titles, permission matrix, projects per person, platform team =====
-- NV84 — job titles with a permission matrix, every person on his own projects, and the platform team (page by page, client by client).
-- Runs in EVERY database (client databases and the provider). Idempotent.

-- ---------- 1) job titles ----------
-- مدير المنصة = sysadmin, مالك المشروع = owner, مدير المشروع = manager, منسق المشروع = coordinator, مشرف = supervisor, مدقق = auditor,
-- قائد فريق = leader (also a field account, same e-mail), ممثل الجهة المالكة = owner_rep, ممثل الاستشاري = consultant_rep, ممثل العميل = client
alter table public.nv_staff drop constraint if exists nv_staff_role_check;
alter table public.nv_staff add constraint nv_staff_role_check check(role in ('sysadmin','owner','manager','coordinator','admin','reader','client',
  'supervisor','auditor','leader','owner_rep','consultant_rep'));
-- the representatives of the client side read only their projects, through the client policies of 059
create or replace function public.nv_rep_role(r text) returns boolean language sql immutable as $$ select r in ('client','owner_rep','consultant_rep') $$;
create or replace function public.nv_role_perm(p_role text, p text) returns boolean language sql immutable as $$
  select case p_role
    when 'sysadmin' then true
    when 'owner' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'admin' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'manager' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'coordinator' then p in ('view','edit','delete','catalog','review','export','import')
    when 'supervisor' then p in ('view','edit','review','export','import')
    when 'auditor' then p in ('view','review','export')
    when 'leader' then p in ('view','review','export')
    when 'reader' then p in ('view','export')
    when 'client' then p in ('view','export')
    when 'owner_rep' then p in ('view','export')
    when 'consultant_rep' then p in ('view','export')
    when 'field' then p in ('collect','edit_sent','finish','gallery','extra')
    else false end $$;

-- ---------- 2) the matrix by title (set by the system Admin; a person's own perms still override it) ----------
create table if not exists public.nv_title_perms(role text primary key, perms text[] not null default '{}', updated_at timestamptz not null default now(), updated_by text);
alter table public.nv_title_perms enable row level security;
revoke all on public.nv_title_perms from public, anon, authenticated;
create or replace function public.nv_staff_keys() returns text[] language sql immutable as $$
  select array['view','edit','delete','users','settings','catalog','review','export','import','backup'] $$;
create or replace function public.nv_title_perm(p_role text, p text) returns boolean language sql stable security definer set search_path = public as $$
  select case when p_role = 'sysadmin' then true
    else coalesce((select p = any(t.perms) from public.nv_title_perms t where t.role = case when p_role = 'admin' then 'owner' else p_role end), public.nv_role_perm(p_role, p)) end $$;
create or replace function public.nv_title_perms_get() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_perm('users') then raise exception 'not allowed' using errcode = '42501'; end if;
  return (select jsonb_agg(jsonb_build_object('role', r, 'perms', (select coalesce(jsonb_agg(k), '[]') from unnest(public.nv_staff_keys()) k where public.nv_title_perm(r, k)),
      'custom', exists(select 1 from public.nv_title_perms t where t.role = r),
      'n', (select count(*) from public.nv_staff s where s.active and case when s.role = 'admin' then 'owner' else s.role end = r)) order by o)
    from unnest(array['owner','manager','coordinator','supervisor','auditor','leader','reader','owner_rep','consultant_rep','client']) with ordinality x(r, o));
end $$;
create or replace function public.nv_title_perms_set(p_role text, p_perms text[]) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode = '42501'; end if;
  if p_role not in ('owner','manager','coordinator','supervisor','auditor','leader','reader','owner_rep','consultant_rep','client') then raise exception 'invalid title'; end if;
  if p_perms is null then delete from public.nv_title_perms where role = p_role; return; end if;
  if exists(select 1 from unnest(p_perms) k where k <> all(public.nv_staff_keys())) then raise exception 'invalid permission'; end if;
  if public.nv_rep_role(p_role) and exists(select 1 from unnest(p_perms) k where k not in ('view','export')) then raise exception 'a representative reads only'; end if;
  if 'view' <> all(p_perms) and cardinality(p_perms) > 0 then raise exception 'view is required'; end if;
  insert into public.nv_title_perms(role, perms, updated_at, updated_by) values (p_role, (select coalesce(array_agg(distinct k), '{}') from unnest(p_perms) k), now(), (select email from auth.users where id = auth.uid()))
    on conflict (role) do update set perms = excluded.perms, updated_at = now(), updated_by = excluded.updated_by;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_title_perms', 'SET', p_role, jsonb_build_object('perms', p_perms));
end $$;
revoke all on function public.nv_title_perms_get(), public.nv_title_perms_set(text, text[]) from public, anon;
grant execute on function public.nv_title_perms_get(), public.nv_title_perms_set(text, text[]) to authenticated;

create or replace function public.nv_perm(p text) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_is_sys() or (exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and coalesce((s.perms->>p)::boolean, public.nv_title_perm(s.role, p)))
     and (p in ('view','export') or public.nv_sub_ok()) and not public.nv_sub_closed()) $$;
create or replace function public.nv_approval_path_save(p_name text,p_stages jsonb,p_requirements jsonb,p_migrate boolean default false,p_reason text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare s jsonb; x text; p public.nv_approval_paths; r public.nv_approval_runs; c record; count_moved int:=0;
begin
 if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501';end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 120 or jsonb_typeof(p_stages) is distinct from 'array' then raise exception 'invalid approval path';end if;
 if jsonb_array_length(p_stages) not between 1 and 8 then raise exception 'approval path needs 1 to 8 stages';end if;
 if jsonb_typeof(p_requirements) is distinct from 'object' or exists(select 1 from jsonb_each(p_requirements) e where e.key not in('photos','serial','review') or jsonb_typeof(e.value)<>'boolean') then raise exception 'invalid approval requirements';end if;
 for s in select * from jsonb_array_elements(p_stages) loop
  if jsonb_typeof(s) is distinct from 'object' or length(trim(coalesce(s->>'name',''))) not between 1 and 120 or length(coalesce(s->>'id','')) not between 1 and 80 then raise exception 'invalid stage';end if;
  if jsonb_typeof(s->'roles') is distinct from 'array' or jsonb_typeof(s->'users') is distinct from 'array' then raise exception 'invalid stage assignees';end if;
  if jsonb_array_length(s->'roles')+jsonb_array_length(s->'users')=0 then raise exception 'stage requires an assignee';end if;
  for x in select jsonb_array_elements_text(s->'roles') loop
   if x not in('sysadmin','owner','manager','coordinator','reader') then raise exception 'invalid stage role';end if;
  end loop;
  for x in select jsonb_array_elements_text(s->'users') loop
   if not exists(select 1 from public.nv_staff where user_id::text=x and active) then raise exception 'stage user is not active';end if;
  end loop;
  if not exists(select 1 from public.nv_staff u where u.active and
   (u.role='sysadmin' or coalesce((u.perms->>'review')::boolean,public.nv_title_perm(u.role,'review'))) and
   ((s->'roles') ? u.role or (s->'users') ? u.user_id::text)) then raise exception 'stage has no active reviewer';end if;
 end loop;
 if (select count(distinct value->>'id') from jsonb_array_elements(p_stages))<>jsonb_array_length(p_stages) then raise exception 'duplicate stage identifiers';end if;
 if p_migrate and length(trim(coalesce(p_reason,''))) not between 1 and 2000 then raise exception 'reason required for rerouting existing inventory';end if;
 -- Every path editor locks the same row. Existing asset runs retain immutable path versions.
 perform 1 from public.nv_settings where id=1 for update;
 update public.nv_approval_paths set active=false where active;
 insert into public.nv_approval_paths(name,stages,requirements,active,created_by)
 values(trim(p_name),p_stages,p_requirements,true,auth.uid()) returning * into p;
 if p_migrate then
  -- Use the same asset -> run lock order as edit and decision operations.
  for c in select a.id from public.nv_collections a join public.nv_approval_runs w on w.asset_id=a.id where w.status<>'approved' order by a.id loop
   perform 1 from public.nv_collections where id=c.id for update;
   select * into r from public.nv_approval_runs where asset_id=c.id for update;
   if r.asset_id is not null and r.status<>'approved' then
    update public.nv_approval_runs set path_id=p.id,stage_index=0,status='pending',last_note=trim(p_reason),revision=revision+1,updated_at=now() where asset_id=c.id returning * into r;
    insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
    values(r.asset_id,auth.uid(),coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin'),'rerouted',p.id,0,trim(p_reason),r.revision);
    count_moved:=count_moved+1;
   end if;
  end loop;
 end if;
 insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PATH_CREATED',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',count_moved));
 return to_jsonb(p)||jsonb_build_object('migrated',count_moved);
end $$;
create or replace function public.nv_is_client() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role)) $$;
create or replace function public.nv_can_read() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and not public.nv_rep_role(s.role))
    and (public.nv_is_sys() or not public.nv_sub_closed()) $$;
create or replace function public.nv_client_project(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role) and (s.projects is null or p_id = any(s.projects))) $$;
create or replace function public.nv_client_school(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s join public.nv_schools b on b.id = p_id
    where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role) and (s.projects is null or b.project_id = any(s.projects))) $$;
create or replace function public.nv_limit_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare s public.nv_subscription; n int; lim int; what text;
begin
  if public.nv_is_sys() then return new; end if;
  select * into s from public.nv_subscription where id = 1 for update;
  if tg_table_name = 'nv_schools' then lim := s.max_schools; what := 'schools'; select count(*) into n from public.nv_schools;
  elsif tg_table_name = 'nv_employees' then lim := s.max_field; what := 'field supervisors'; select count(*) into n from public.nv_employees where not archived;
  elsif tg_table_name = 'nv_staff' then if new.role = 'sysadmin' or not new.active then return new; end if;
    if tg_op = 'UPDATE' and old.active and old.role is not distinct from new.role then return new; end if;
    if public.nv_rep_role(new.role) then lim := s.max_client; what := 'client accounts';
      select count(*) into n from public.nv_staff where public.nv_rep_role(role) and active and user_id <> new.user_id;
    else lim := s.max_staff; what := 'management accounts';
      select count(*) into n from public.nv_staff where role <> 'sysadmin' and not public.nv_rep_role(role) and active and user_id <> new.user_id; end if;
  else
    if new.type_id is null or (tg_op = 'UPDATE' and old.type_id is not null) then return new; end if;
    lim := s.max_assets; what := 'assets'; select count(*) into n from public.nv_collections where type_id is not null;
  end if;
  if lim is not null and n >= lim then raise exception 'subscription limit reached: % (%)', what, lim using errcode = 'P0001'; end if;
  return new;
end $$;
create or replace function public.nv_staff_create(p_email text, p_password text, p_name text, p_role text) returns uuid
language plpgsql security definer set search_path = public, extensions, auth as $$
declare v_id uuid; v_email text := lower(trim(p_email));
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' or v_email like '%@novaro.local' then raise exception 'invalid email'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader','client','supervisor','auditor','leader','owner_rep','consultant_rep') then raise exception 'invalid role'; end if;
  if p_role = 'sysadmin' and not public.nv_is_sys() then raise exception 'only the system Admin can add an Admin' using errcode = '42501'; end if;
  if p_role = 'owner' and not public.nv_is_owner() then raise exception 'only an owner can add an owner' using errcode = '42501'; end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role = 'sysadmin') and not public.nv_is_sys() then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role in ('owner','admin')) and not public.nv_is_owner() then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1))), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  insert into public.nv_staff(user_id, email, name, role) values (v_id, v_email, coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1)), p_role)
  on conflict (user_id) do update set name = excluded.name, role = excluded.role, active = true;
  return v_id;
end $$;
create or replace function public.nv_staff_set(p_user uuid, p_role text, p_active boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader','client','supervisor','auditor','leader','owner_rep','consultant_rep') then raise exception 'invalid role'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own role or access'; end if;
  if not public.nv_is_sys() and (p_role = 'sysadmin' or exists(select 1 from public.nv_staff where user_id = p_user and role = 'sysadmin')) then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if not public.nv_is_owner() and (p_role = 'owner' or exists(select 1 from public.nv_staff where user_id = p_user and role in ('owner','admin'))) then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  update public.nv_staff set role = p_role, active = p_active, projects = case when p_role = 'sysadmin' then null else projects end where user_id = p_user;
  if not found then raise exception 'user not found'; end if;
end $$;
create or replace function public.nv_emp_set_login(p_emp text, p_password text) returns text
language plpgsql security definer set search_path = public, extensions, auth as $$
declare e public.nv_employees; v_email text; v_id uuid;
begin
  if not public.nv_is_admin() then raise exception 'not allowed' using errcode = '42501'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  select * into e from public.nv_employees where id = p_emp;
  if e.id is null or e.archived then raise exception 'employee not found'; end if;
  if coalesce(trim(e.email),'') <> '' then
    v_email := lower(trim(e.email));
    if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'invalid email'; end if;
    if exists(select 1 from public.nv_staff s join auth.users u on u.id = s.user_id where lower(u.email) = v_email and s.role <> 'leader') then raise exception 'this e-mail belongs to a management account'; end if;
    -- the supervisor already has a sign-in (old nv<number>@novaro.local or another e-mail): move it to the new e-mail, same account
    if e.user_id is not null and not exists(select 1 from auth.users where lower(email) = v_email) then
      update auth.users set email = v_email, email_confirmed_at = coalesce(email_confirmed_at, now()), updated_at = now() where id = e.user_id;
      update auth.identities set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(v_email)) where user_id = e.user_id and provider = 'email';
    end if;
  else
    v_email := 'nv' || lower(regexp_replace(e.number, '[^A-Za-z0-9]', '', 'g')) || '@novaro.local';
  end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_employees x where x.user_id = v_id and x.id <> e.id) then raise exception 'this e-mail is used by another field supervisor'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', e.name, 'novaro', true), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  update public.nv_employees set user_id = v_id where id = p_emp;
  return v_email;
end $$;

-- ---------- 3) every person on his own projects ----------
-- nv_staff.projects (059) now holds the projects of ANY management account (null = all projects of the database; the system Admin always all)
create or replace function public.nv_scope_projects() returns text[] language sql stable security definer set search_path = public as $$
  select s.projects from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role <> 'sysadmin' $$;
create or replace function public.nv_proj_in(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select case when x is null then true else p_id = any(x) end from (select public.nv_scope_projects() x) q $$;
create or replace function public.nv_sch_in(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select case when x is null then true else exists(select 1 from public.nv_schools b where b.id = p_id and b.project_id = any(x)) end from (select public.nv_scope_projects() x) q $$;
drop policy if exists p_nv_sch_scope84 on public.nv_schools;
create policy p_nv_sch_scope84 on public.nv_schools as restrictive for all to authenticated using (public.nv_proj_in(project_id)) with check (public.nv_proj_in(project_id));
drop policy if exists p_nv_coll_scope84 on public.nv_collections;
create policy p_nv_coll_scope84 on public.nv_collections as restrictive for all to authenticated using (public.nv_sch_in(school_id)) with check (public.nv_sch_in(school_id));
drop policy if exists p_nv_proj_scope84 on public.nv_projects;
create policy p_nv_proj_scope84 on public.nv_projects as restrictive for select to authenticated using (public.nv_proj_in(id));
revoke all on function public.nv_scope_projects(), public.nv_proj_in(text), public.nv_sch_in(text) from public, anon;
grant execute on function public.nv_scope_projects(), public.nv_proj_in(text), public.nv_sch_in(text) to authenticated;

create or replace function public.nv_staff_projects(p_user uuid, p_projects text[]) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if not exists(select 1 from public.nv_staff where user_id = p_user and role <> 'sysadmin') then raise exception 'user not found'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own projects'; end if;
  -- a person limited to some projects can only give those
  if public.nv_scope_projects() is not null and (p_projects is null or coalesce(array_length(p_projects, 1), 0) = 0 or exists(select 1 from unnest(p_projects) x where x <> all(public.nv_scope_projects()))) then
    raise exception 'outside your projects' using errcode = '42501'; end if;
  if p_projects is not null and exists(select 1 from unnest(p_projects) x where not exists(select 1 from public.nv_projects p where p.id = x)) then raise exception 'project not found'; end if;
  update public.nv_staff set projects = case when coalesce(array_length(p_projects, 1), 0) = 0 then null else p_projects end where user_id = p_user;
end $$;

-- ---------- 4) the platform team (provider): the platform owner gives a person pages (view / edit) and clients (all or some) ----------
alter table public.nv_staff add column if not exists plat_pages jsonb;
alter table public.nv_staff add column if not exists plat_clients uuid[];
alter table public.nv_staff drop constraint if exists nv_staff_plat_pages_ok;
create or replace function public.nv_plat_pages_ok(p jsonb) returns boolean language sql immutable as $$
  select p is null or (jsonb_typeof(p) = 'object' and not exists(select 1 from jsonb_each(p) e where e.key not in ('clients','contracts','billing','leads') or e.value not in ('"view"'::jsonb,'"edit"'::jsonb))) $$;
alter table public.nv_staff add constraint nv_staff_plat_pages_ok check(public.nv_plat_pages_ok(plat_pages));
create or replace function public.nv_plat(p_page text, p_edit boolean) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_platform() or exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and not s.platform
    and (s.plat_pages->>p_page = 'edit' or (not p_edit and s.plat_pages->>p_page = 'view'))) $$;
create or replace function public.nv_plat_cl(p_client uuid) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_platform() or exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.plat_pages is not null
    and (s.plat_clients is null or p_client = any(s.plat_clients))) $$;
create or replace function public.nv_plat_team_set(p_user uuid, p_pages jsonb, p_clients uuid[]) returns void language plpgsql security definer set search_path = public as $$
declare v jsonb := case when p_pages is null or p_pages = '{}'::jsonb then null else (select jsonb_object_agg(key, value) from jsonb_each(p_pages) where value <> '"none"'::jsonb) end;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode = '42501'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own access'; end if;
  if exists(select 1 from public.nv_staff where user_id = p_user and platform) then raise exception 'already a platform owner'; end if;
  if to_regclass('public.nv_clients') is not null and p_clients is not null
     and exists(select 1 from unnest(p_clients) c where not exists(select 1 from public.nv_clients x where x.id = c)) then raise exception 'client not found'; end if;
  update public.nv_staff set plat_pages = v, plat_clients = case when v is null or coalesce(array_length(p_clients, 1), 0) = 0 then null else p_clients end
    where user_id = p_user and active;
  if not found then raise exception 'user not found'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_staff', 'PLATFORM_TEAM', p_user::text, jsonb_build_object('pages', v, 'clients', p_clients));
end $$;
create or replace function public.nv_plat_team_list() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('user_id', s.user_id, 'name', s.name, 'email', s.email, 'role', s.role, 'platform', s.platform,
     'pages', s.plat_pages, 'clients', to_jsonb(s.plat_clients)) order by s.platform desc, s.name) from public.nv_staff s where s.active), '[]');
end $$;
revoke all on function public.nv_plat(text, boolean), public.nv_plat_cl(uuid), public.nv_plat_team_set(uuid, jsonb, uuid[]), public.nv_plat_team_list() from public, anon;
grant execute on function public.nv_plat(text, boolean), public.nv_plat_cl(uuid), public.nv_plat_team_set(uuid, jsonb, uuid[]), public.nv_plat_team_list() to authenticated;

create or replace function public.nv_clients_list() returns setof jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('clients', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return query select to_jsonb(c)-array['credential_cipher','lock_token'] || jsonb_build_object('contract',
      (select jsonb_build_object('id', x.id, 'no', x.no, 'status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end, 'accepted_at', x.accepted_at, 'activated_at', x.activated_at, 'activate_error', x.activate_error)
       from public.nv_contracts x where x.client_id = c.id order by x.created_at desc limit 1))
    from public.nv_clients c where public.nv_plat_cl(c.id) order by c.created_at desc;
end $$;
create or replace function public.nv_client_tax_set(p_client uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_vat text := regexp_replace(coalesce(p->>'vat_no',''), '\s', '', 'g');
begin
  if not public.nv_plat('clients', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(p_client) then raise exception 'client not allowed' using errcode='42501'; end if;
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  update public.nv_clients set vat_no = v_vat, cr_no = left(trim(coalesce(p->>'cr_no','')), 30), address = left(trim(coalesce(p->>'address','')), 300),
    city = left(trim(coalesce(p->>'city','')), 80) where id = p_client;
  if not found then raise exception 'client not found'; end if;
  return (select jsonb_build_object('id', id, 'vat_no', vat_no, 'cr_no', cr_no, 'address', address, 'city', city) from public.nv_clients where id = p_client);
end $$;
create or replace function public.nv_onboard_mark(p_client uuid, p_step text, p_on boolean) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v jsonb;
begin
  if not public.nv_plat('clients', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(p_client) then raise exception 'client not allowed' using errcode='42501'; end if;
  if coalesce(p_step,'') !~ '^[a-z_]{2,20}$' then raise exception 'invalid step'; end if;
  update public.nv_clients set onboard = case when p_on then coalesce(onboard,'{}') || jsonb_build_object(p_step, now()) else coalesce(onboard,'{}') - p_step end
    where id = p_client returning onboard into v;
  if not found then raise exception 'client not found'; end if;
  return v;
end $$;
create or replace function public.nv_contract_tpl_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('contracts', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.code, t.version desc) from public.nv_contract_templates t), '[]');
end $$;
create or replace function public.nv_contract_tpl_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contract_templates; v_code text := lower(trim(coalesce(p->>'code','')));
begin
  if not public.nv_plat('contracts', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_platform() and exists(select 1 from public.nv_staff where user_id = auth.uid() and plat_clients is not null) then raise exception 'client not allowed' using errcode='42501'; end if;
  if v_code !~ '^[a-z0-9_-]{2,40}$' then raise exception 'invalid template code'; end if;
  if length(trim(coalesce(p->>'title',''))) = 0 or length(trim(coalesce(p->>'body_ar',''))) = 0 then raise exception 'title and arabic text required'; end if;
  if coalesce(p->>'kind','licence') not in ('licence','service') then raise exception 'invalid model'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_tpl:'||v_code));
  update public.nv_contract_templates set active = false where code = v_code;
  insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en, active, created_by)
  values (v_code, coalesce((select max(version) from public.nv_contract_templates where code = v_code), 0) + 1, coalesce(p->>'kind','licence'),
    trim(p->>'title'), p->>'body_ar', coalesce(p->>'body_en',''), true, (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_contract_create(p jsonb) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare c public.nv_clients; tp public.nv_contract_templates; t jsonb; v_no text; v_tok text; v_ar text; v_en text; r public.nv_contracts;
  v_mail text := lower(trim(coalesce(p->'signer'->>'email','')));
begin
  if not public.nv_plat('contracts', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(nullif(p->>'client_id','')::uuid) then raise exception 'client not allowed' using errcode='42501'; end if;
  select * into c from public.nv_clients where id = nullif(p->>'client_id','')::uuid; if not found then raise exception 'client not found'; end if;
  select * into tp from public.nv_contract_templates where id = nullif(p->>'template_id','')::uuid; if not found then raise exception 'template not found'; end if;
  if v_mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'signer e-mail required'; end if;
  if length(trim(coalesce(p->'signer'->>'name',''))) = 0 then raise exception 'signer name required'; end if;
  t := public.nv_contract_terms_clean(p->'terms') || jsonb_build_object('model', tp.kind);
  perform pg_advisory_xact_lock(hashtext('nv_contract_no'));
  v_no := 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-'||lpad((coalesce((select count(*) from public.nv_contracts where no like 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-%'),0)+1)::text, 4, '0');
  v_tok := encode(gen_random_bytes(32), 'hex');
  v_ar := public.nv_contract_render(tp.body_ar, c, t, v_no); v_en := public.nv_contract_render(tp.body_en, c, t, v_no);
  insert into public.nv_contracts(no, client_id, template_id, kind, token, terms, text_ar, text_en, text_hash, signer_name, signer_capacity, signer_email, signer_mobile, expires_at, created_by)
  values (v_no, c.id, tp.id, tp.kind, v_tok, t, v_ar, v_en,
    encode(digest(v_ar||E'\n--\n'||v_en||E'\n--\n'||t::text, 'sha256'), 'hex'),
    trim(p->'signer'->>'name'), nullif(trim(coalesce(p->'signer'->>'capacity','')),''), v_mail, nullif(trim(coalesce(p->'signer'->>'mobile','')),''),
    now() + make_interval(days => greatest(1, least(90, coalesce(nullif(p->>'days','')::int, 14)))),
    (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'CREATED', r.id::text, jsonb_build_object('no', r.no, 'client', c.name, 'total', t->>'total'));
  return jsonb_build_object('id', r.id, 'no', r.no, 'token', r.token, 'expires_at', r.expires_at, 'text_hash', r.text_hash);
end $$;
create or replace function public.nv_contract_void(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_plat('contracts', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_contracts where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_contracts set status = 'void', void_reason = trim(p_reason), otp_hash = null where id = p_id and status = 'sent';
  if not found then raise exception 'only a contract waiting for acceptance can be cancelled'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'VOID', p_id::text, jsonb_build_object('reason', p_reason));
end $$;
create or replace function public.nv_contracts_list(p_client uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('contracts', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(x) - array['otp_hash','text_ar','text_en'] || jsonb_build_object('status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end) order by x.created_at desc)
    from public.nv_contracts x where (p_client is null or x.client_id = p_client) and public.nv_plat_cl(x.client_id)), '[]');
end $$;
create or replace function public.nv_billing_get() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('billing', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return (select to_jsonb(b) from public.nv_billing b where id = 1);
end $$;
create or replace function public.nv_billing_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('billing', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return jsonb_build_object('cfg', (select to_jsonb(b) from public.nv_billing b where id = 1),
    'invoices', coalesce((select jsonb_agg(to_jsonb(i) - 'hash' order by i.issue_at desc) from public.nv_invoices i where public.nv_plat_cl(i.client_id)), '[]'),
    'payments', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('no', i.no, 'client_id', i.client_id) order by x.created_at desc)
      from public.nv_payments x join public.nv_invoices i on i.id = x.invoice_id where public.nv_plat_cl(i.client_id)), '[]'),
    'plans', coalesce((select jsonb_agg(to_jsonb(x) order by x.client_id, x.seq) from public.nv_pay_plan x where public.nv_plat_cl(x.client_id)), '[]'),
    'clients', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'email', c.email, 'contact_name', c.contact_name, 'cc', c.cc, 'status', c.status,
       'plan', c.plan, 'starts_at', c.starts_at, 'ends_at', c.ends_at, 'vat_no', c.vat_no, 'cr_no', c.cr_no, 'address', c.address, 'city', c.city) order by c.name) from public.nv_clients c where public.nv_plat_cl(c.id)), '[]'),
    'contracts', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'no', x.no, 'client_id', x.client_id, 'status', x.status, 'terms', x.terms, 'accepted_at', x.accepted_at) order by x.created_at desc)
      from public.nv_contracts x where x.status = 'accepted' and public.nv_plat_cl(x.client_id)), '[]'));
end $$;
create or replace function public.nv_inv_issue(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices; v_client uuid := nullif(p->>'client_id','')::uuid; v_contract uuid := nullif(p->>'contract_id','')::uuid;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(nullif(p->>'client_id','')::uuid) then raise exception 'client not allowed' using errcode='42501'; end if;
  if v_contract is not null and not exists(select 1 from public.nv_contracts where id = v_contract and client_id = v_client) then raise exception 'contract not found'; end if;
  r := public.nv_inv_make(v_client, v_contract, null, p->'lines', nullif(p->>'supply_from','')::date, nullif(p->>'supply_to','')::date, nullif(p->>'due_date','')::date,
    p->>'note', 'invoice', null, nullif(p->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
  return to_jsonb(r);
end $$;
create or replace function public.nv_inv_credit(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; r public.nv_invoices;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_invoices where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice already credited'; end if;
  if exists(select 1 from public.nv_payments where invoice_id = o.id and status = 'posted') then raise exception 'void payments first'; end if;
  r := public.nv_inv_make(o.client_id, o.contract_id, null, o.lines, o.supply_from, o.supply_to, (now() at time zone 'Asia/Riyadh')::date,
    'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), 'credit', o.id, o.vat_pct, (select email from auth.users where id = auth.uid()));
  update public.nv_invoices set status = 'credited', reason = trim(p_reason) where id = o.id;
  update public.nv_pay_plan set status = 'planned', invoice_id = null where invoice_id = o.id;
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_add(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; v_amt numeric := round(coalesce(nullif(p->>'amount','')::numeric, 0), 2); r public.nv_payments;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_invoices where id = nullif(p->>'invoice_id','')::uuid)) then raise exception 'client not allowed' using errcode='42501'; end if;
  select * into o from public.nv_invoices where id = nullif(p->>'invoice_id','')::uuid for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice credited'; end if;
  if v_amt <= 0 then raise exception 'invalid amount'; end if;
  if v_amt > o.total - o.paid then raise exception 'more than remaining'; end if;
  if coalesce(p->>'method','') not in ('bank','card','mada','applepay','stcpay','cash','cheque','other') then raise exception 'invalid method'; end if;
  insert into public.nv_payments(invoice_id, amount, method, ref, paid_on, note, created_by)
    values (o.id, v_amt, p->>'method', left(trim(coalesce(p->>'ref','')), 120), coalesce(nullif(p->>'paid_on','')::date, (now() at time zone 'Asia/Riyadh')::date),
      left(coalesce(p->>'note',''), 300), (select email from auth.users where id = auth.uid())) returning * into r;
  perform public.nv_inv_refresh(o.id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT', r.id::text, jsonb_build_object('invoice', o.no, 'amount', v_amt, 'method', r.method));
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_void(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_payments;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select i.client_id from public.nv_payments x join public.nv_invoices i on i.id = x.invoice_id where x.id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_payments set status = 'void', void_reason = trim(p_reason) where id = p_id and status = 'posted' returning * into r;
  if r.id is null then raise exception 'payment not found'; end if;
  perform public.nv_inv_refresh(r.invoice_id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT_VOID', r.id::text, jsonb_build_object('reason', p_reason));
  return to_jsonb(r);
end $$;
create or replace function public.nv_plan_set(p_client uuid, p_contract uuid, p_rows jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare x jsonb; i int := 0; v_base int;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(p_client) then raise exception 'client not allowed' using errcode='42501'; end if;
  if not exists(select 1 from public.nv_clients where id = p_client) then raise exception 'client not found'; end if;
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 60 then raise exception 'invalid plan'; end if;
  delete from public.nv_pay_plan where client_id = p_client and status <> 'invoiced';
  select coalesce(max(seq),0) into v_base from public.nv_pay_plan where client_id = p_client;
  for x in select * from jsonb_array_elements(p_rows) loop
    i := i + 1;
    if nullif(x->>'due_date','') is null or length(trim(coalesce(x->>'label',''))) = 0 then raise exception 'due date and label required'; end if;
    if coalesce(nullif(x->>'amount','')::numeric, -1) < 0 then raise exception 'invalid amount'; end if;
    insert into public.nv_pay_plan(client_id, contract_id, seq, due_date, label, amount, created_by)
      values (p_client, p_contract, v_base + i, (x->>'due_date')::date, left(trim(x->>'label'), 200), round((x->>'amount')::numeric, 2), (select email from auth.users where id = auth.uid()));
  end loop;
  return coalesce((select jsonb_agg(to_jsonb(r) order by r.seq) from public.nv_pay_plan r where client_id = p_client), '[]');
end $$;
create or replace function public.nv_plan_act(p_id uuid, p_act text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pl public.nv_pay_plan; r public.nv_invoices; c public.nv_contracts;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_pay_plan where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  select * into pl from public.nv_pay_plan where id = p_id for update; if pl.id is null then raise exception 'plan row not found'; end if;
  if p_act = 'skip' then if pl.status <> 'planned' then raise exception 'plan row not open'; end if; update public.nv_pay_plan set status = 'skipped' where id = p_id;
  elsif p_act = 'restore' then if pl.status <> 'skipped' then raise exception 'plan row not skipped'; end if; update public.nv_pay_plan set status = 'planned' where id = p_id;
  elsif p_act = 'invoice' then
    if pl.status <> 'planned' then raise exception 'plan row not open'; end if;
    if pl.amount <= 0 then raise exception 'invoice total must be positive'; end if;
    if pl.contract_id is not null then select * into c from public.nv_contracts where id = pl.contract_id; end if;
    r := public.nv_inv_make(pl.client_id, pl.contract_id, pl.id, jsonb_build_array(jsonb_build_object('t', pl.label, 'q', 1, 'p', pl.amount)),
      null, null, greatest(pl.due_date, (now() at time zone 'Asia/Riyadh')::date), case when c.no is not null then 'العقد ' || c.no else '' end,
      'invoice', null, nullif(c.terms->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
    update public.nv_pay_plan set status = 'invoiced', invoice_id = r.id where id = p_id;
    return to_jsonb(r);
  else raise exception 'invalid action'; end if;
  return (select to_jsonb(x) from public.nv_pay_plan x where id = p_id);
end $$;
create or replace function public.nv_leads_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('leads', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(l) order by l.created_at desc) from (select * from public.nv_leads order by created_at desc limit 1000) l),'[]'::jsonb);
end $$;
create or replace function public.nv_lead_set(p_id uuid,p_status text,p_note text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_plat('leads', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if p_status not in('new','contacted','won','lost') then raise exception 'invalid status'; end if;
  update public.nv_leads set status=p_status,note=left(coalesce(p_note,''),2000),handled_by=auth.uid(),handled_at=now() where id=p_id;
  if not found then raise exception 'request not found'; end if;
end $$;
do $do$ begin
  if to_regclass('public.nv_client_files') is null then return; end if;

  execute $f$
  create or replace function public.nv_client_files_list(p_client uuid) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_plat('clients',false) or not public.nv_plat_cl(p_client) then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(to_jsonb(f) order by f.deleted_at nulls first,f.created_at desc) from public.nv_client_files f where f.client_id=p_client),'[]'::jsonb);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_add(p_client uuid,p jsonb) returns jsonb
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files; v_path text:=coalesce(p->>'path','');
  begin
    if not public.nv_plat('clients',true) or not public.nv_plat_cl(p_client) then raise exception 'not allowed' using errcode='42501'; end if;
    if not exists(select 1 from public.nv_clients where id=p_client) then raise exception 'invalid client'; end if;
    -- the file must sit in this client's folder and already be uploaded
    if v_path !~ ('^'||p_client::text||'/[A-Za-z0-9._-]{1,250}$') then raise exception 'invalid path'; end if;
    if not exists(select 1 from storage.objects o where o.bucket_id='nv-client-docs' and o.name=v_path) then raise exception 'file not uploaded'; end if;
    insert into public.nv_client_files(client_id,kind,title,note,path,name,mime,size,created_by,created_email)
    values(p_client,coalesce(nullif(p->>'kind',''),'other'),left(coalesce(nullif(trim(p->>'title'),''),p->>'name','ملف'),200),left(coalesce(p->>'note',''),2000),v_path,
           left(coalesce(nullif(p->>'name',''),'file'),200),left(coalesce(p->>'mime',''),120),greatest(0,coalesce((p->>'size')::bigint,0)),auth.uid(),coalesce((select email from auth.users where id=auth.uid()),''))
    returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ADDED',p_client::text,jsonb_build_object('file',r.id,'title',r.title,'kind',r.kind,'name',r.name));
    return to_jsonb(r);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_archive(p_id uuid,p_reason text) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_plat('clients',true) or not public.nv_plat_cl((select client_id from public.nv_client_files where id=p_id)) then raise exception 'not allowed' using errcode='42501'; end if;
    if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
    update public.nv_client_files set deleted_at=now(),deleted_by=auth.uid(),delete_reason=left(trim(p_reason),500) where id=p_id and deleted_at is null returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ARCHIVED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title,'reason',r.delete_reason));
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_restore(p_id uuid) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_plat('clients',true) or not public.nv_plat_cl((select client_id from public.nv_client_files where id=p_id)) then raise exception 'not allowed' using errcode='42501'; end if;
    update public.nv_client_files set deleted_at=null,deleted_by=null,delete_reason=null where id=p_id returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_RESTORED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title));
  end $b$;$f$;

  -- the client's history: audit rows of the client and of its files, newest first
  execute $f$
  create or replace function public.nv_client_history(p_client uuid,p_limit int default 200) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_plat('clients',false) or not public.nv_plat_cl(p_client) then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(x order by x.at desc) from (select a.at as at,a.operation as op,a.table_name as t,a.new_data as d,(select email from auth.users u where u.id=a.actor) as by
      from public.nv_audit a where a.row_id=p_client::text and a.table_name in ('nv_clients','nv_client_files') order by a.at desc limit least(greatest(coalesce(p_limit,200),1),1000)) x),'[]'::jsonb);
  end $b$;$f$;

  execute 'revoke all on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) from public,anon';
  execute 'grant execute on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) to authenticated';
end $do$;

do $do$ begin
  execute $q$drop policy if exists p_nv_cdoc_read on storage.objects$q$;
  execute $q$drop policy if exists p_nv_cdoc_insert on storage.objects$q$;
  execute $q$create policy p_nv_cdoc_read on storage.objects for select using (bucket_id='nv-client-docs' and public.nv_plat('clients', false) and public.nv_plat_cl(nullif(split_part(name,'/',1),'')::uuid))$q$;
  execute $q$create policy p_nv_cdoc_insert on storage.objects for insert with check (bucket_id='nv-client-docs' and public.nv_plat('clients', true) and public.nv_plat_cl(nullif(split_part(name,'/',1),'')::uuid))$q$;
exception when insufficient_privilege then
  raise notice 'nv-client-docs: لم تُحدَّث سياسات التخزين (لا صلاحية على storage.objects)';
when invalid_text_representation then null;
end $do$;

create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'role', case when public.nv_perm('edit') or public.nv_perm('catalog') or public.nv_perm('users') or public.nv_perm('settings') or public.nv_perm('review') then 'admin'
                 when public.nv_can_read() then 'reader' when public.nv_is_client() then 'client' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'sys', public.nv_is_sys(),
    'platform', public.nv_platform(),
    'hide', (select to_jsonb(st.hide) from public.nv_staff st where st.user_id = auth.uid() and st.active),
    'doc_access',public.nv_document_access45(),
    'perms', case when public.nv_can_read() then (select coalesce(jsonb_agg(k), '[]') from unnest(array['view','edit','delete','users','settings','catalog','review','export','import','backup']) k where public.nv_perm(k))
                  when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules, 'max_projects', s.max_projects, 'max_client', s.max_client, 'signoff', s.signoff, 'stage', s.stage, 'closed', public.nv_sub_closed(), 'closed_note', s.closed_note) from public.nv_subscription s where s.id = 1),
    'projects', (select to_jsonb(st.projects) from public.nv_staff st where st.user_id = auth.uid() and st.active and st.role <> 'sysadmin'),
    'plat', (select jsonb_build_object('pages', st.plat_pages, 'clients', to_jsonb(st.plat_clients)) from public.nv_staff st where st.user_id = auth.uid() and st.active and st.plat_pages is not null),
    'eperms', case when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;
notify pgrst, 'reload schema';
