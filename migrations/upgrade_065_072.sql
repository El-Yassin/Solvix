-- Solvix — upgrade 065 → 072 (NV86–NV94) for a database that already ran solvix_setup.sql up to 064 (NV84).
-- Run it whole in Supabase → SQL Editor, in EVERY database (yours and every client's). Safe to run again.
-- 070 (help and support) is used only in the platform (site) project; it is harmless in a client database.

-- ===================== 065_project_isolation.sql =====================
-- NV86 — every project on its own: a building may belong to several projects, work is recorded under its project,
-- closing or pausing one project stops writes only on the buildings it owns, and deliveries are per project.
-- Run in EVERY client database (harmless on the provider). Idempotent.
--
-- Model
--   nv_projects.kind            baseline | validation | reconciliation (the project type; validation never writes the register)
--   nv_projects.status          active | paused | closed (the operational state, unchanged column)
--   nv_projects.delivery_status not_started | ready | submitted | accepted | rejected (accepted / rejected only by the client sign-off)
--   nv_schools.project_id       the ONE project that writes this building's register now (baseline / reconciliation)
--   nv_project_buildings        every project a building belongs to (the writing project + any number of validation projects)
--   nv_collections.project_id   the project an asset was recorded under (provenance; set by the server)
begin;

-- ---------- 1) project type, delivery status ----------
alter table public.nv_projects add column if not exists kind text not null default 'baseline';
alter table public.nv_projects drop constraint if exists nv_projects_kind_check;
alter table public.nv_projects add constraint nv_projects_kind_check check(kind in ('baseline','validation','reconciliation'));
alter table public.nv_projects add column if not exists delivery_status text not null default 'not_started';
alter table public.nv_projects drop constraint if exists nv_projects_delivery_check;
alter table public.nv_projects add constraint nv_projects_delivery_check check(delivery_status in ('not_started','ready','submitted','accepted','rejected'));
alter table public.nv_projects add column if not exists delivery_at timestamptz;
alter table public.nv_projects add column if not exists delivery_note text not null default '';
alter table public.nv_projects add column if not exists closed_at timestamptz;
update public.nv_projects set closed_at = coalesce(closed_at, updated_at) where status = 'closed' and closed_at is null;
-- a project that the client already signed off is «accepted»
update public.nv_projects p set delivery_status = case x.decision when 'approved' then 'accepted' else 'rejected' end, delivery_at = x.at, delivery_note = x.note
  from (select distinct on (ref) ref, decision, at, note from public.nv_signoffs where kind = 'project' order by ref, at desc) x
  where x.ref = p.id and p.delivery_status = 'not_started';

-- ---------- 2) buildings in several projects ----------
create table if not exists public.nv_project_buildings(
  project_id text not null references public.nv_projects(id) on delete cascade,
  school_id text not null references public.nv_schools(id) on delete cascade,
  added_at timestamptz not null default now(), added_by text not null default '',
  primary key (project_id, school_id));
create index if not exists nv_project_buildings_school on public.nv_project_buildings(school_id);
alter table public.nv_project_buildings enable row level security;
revoke all on public.nv_project_buildings from public, anon, authenticated;
grant select on public.nv_project_buildings to authenticated;
insert into public.nv_project_buildings(project_id, school_id, added_by)
  select project_id, id, 'NV86' from public.nv_schools where project_id is not null on conflict do nothing;

-- the asset knows its project
alter table public.nv_collections add column if not exists project_id text references public.nv_projects(id) on delete set null;
create index if not exists nv_collections_project on public.nv_collections(project_id);
update public.nv_collections c set project_id = b.project_id from public.nv_schools b where b.id = c.school_id and c.project_id is null and b.project_id is not null;

-- ---------- 3) helpers ----------
-- a project that does not accept writes now
create or replace function public.nv_proj_locked(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select p_id is not null and exists(select 1 from public.nv_projects p where p.id = p_id and p.status <> 'active') $$;
-- a building whose writing project is paused / closed
create or replace function public.nv_sch_locked(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_schools b join public.nv_projects p on p.id = b.project_id where b.id = p_id and p.status <> 'active') $$;
-- every person on his own projects (NV84): a building is in scope when its writing project or any linked project is
create or replace function public.nv_sch_in(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select case when x is null then true else exists(select 1 from public.nv_schools b where b.id = p_id and b.project_id = any(x))
    or exists(select 1 from public.nv_project_buildings l where l.school_id = p_id and l.project_id = any(x)) end
  from (select public.nv_scope_projects() x) q $$;
create or replace function public.nv_client_school(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s join public.nv_schools b on b.id = p_id
    where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role) and (s.projects is null or b.project_id = any(s.projects)
      or exists(select 1 from public.nv_project_buildings l where l.school_id = b.id and l.project_id = any(s.projects)))) $$;
revoke all on function public.nv_proj_locked(text), public.nv_sch_locked(text) from public, anon;
grant execute on function public.nv_proj_locked(text), public.nv_sch_locked(text) to authenticated;

drop policy if exists p_nv_sch_scope84 on public.nv_schools;
create policy p_nv_sch_scope84 on public.nv_schools as restrictive for all to authenticated using (public.nv_sch_in(id)) with check (public.nv_proj_in(project_id));
drop policy if exists p_nv_pb_read on public.nv_project_buildings;
create policy p_nv_pb_read on public.nv_project_buildings for select to authenticated
  using (((public.nv_can_read() or public.nv_my_emp() is not null) and public.nv_proj_in(project_id)) or public.nv_client_project(project_id));

-- ---------- 4) server rules ----------
-- buildings: no change while the writing project is paused / closed, except handing the building to another project;
-- a validation project never writes the register
create or replace function public.nv_sch_p86() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op <> 'DELETE' and new.project_id is not null and exists(select 1 from public.nv_projects where id = new.project_id and kind = 'validation') then
    raise exception 'validation project cannot own a building'; end if;
  if public.nv_is_sys() then return case when tg_op = 'DELETE' then old else new end; end if;
  if tg_op = 'INSERT' then
    if public.nv_proj_locked(new.project_id) then raise exception 'project closed'; end if; return new; end if;
  if tg_op = 'DELETE' then
    if public.nv_proj_locked(old.project_id) then raise exception 'project closed'; end if; return old; end if;
  if public.nv_proj_locked(new.project_id) and new.project_id is distinct from old.project_id then raise exception 'project closed'; end if;
  if public.nv_proj_locked(old.project_id) and (to_jsonb(new) - 'project_id') is distinct from (to_jsonb(old) - 'project_id') then raise exception 'project closed'; end if;
  return new;
end $$;
drop trigger if exists nv_sch_p86_t on public.nv_schools;
create trigger nv_sch_p86_t before insert or update or delete on public.nv_schools for each row execute function public.nv_sch_p86();

-- the writing project changed: the building joins the new project; leaving an OPEN project moves its assets along,
-- leaving a CLOSED project keeps the old project's link and assets (they stay part of its delivery). Defined below (nv_sch_p86_after).
create or replace function public.nv_sch_p86_after() returns trigger language plpgsql as $$ begin return null; end $$;
drop trigger if exists nv_sch_p86_a on public.nv_schools;
create trigger nv_sch_p86_a after insert or update of project_id on public.nv_schools for each row execute function public.nv_sch_p86_after();

-- assets: recorded under the building's writing project; no write while that project is paused / closed
create or replace function public.nv_coll_p86() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    if not public.nv_is_sys() and public.nv_sch_locked(old.school_id) then raise exception 'project closed'; end if; return old; end if;
  if current_setting('solvix.p86', true) = 'on' then return new; end if;
  if tg_op = 'INSERT' or new.school_id is distinct from old.school_id then
    new.project_id := (select project_id from public.nv_schools where id = new.school_id);
  else new.project_id := old.project_id; end if;
  if not public.nv_is_sys() and (public.nv_sch_locked(new.school_id) or (tg_op = 'UPDATE' and public.nv_sch_locked(old.school_id))) then raise exception 'project closed'; end if;
  return new;
end $$;
drop trigger if exists nv_coll_p86_t on public.nv_collections;
create trigger nv_coll_p86_t before insert or update or delete on public.nv_collections for each row execute function public.nv_coll_p86();

-- moving the provenance of an asset is not a data change: the approval stays where it is
create or replace function public.nv_approval_track() returns trigger
language plpgsql security definer set search_path=public as $$
declare r public.nv_approval_runs; pid uuid; ignored text[]:=array['updated_at','review_status','review_note','reviewed_at','reviewed_by',
 'label_photo','label_at','label_by','label_check','label_printed_at','no','project_id'];
begin
 if new.submitted_at is null or new.type_id is null then
  if tg_op='UPDATE' and exists(select 1 from public.nv_approval_runs where asset_id=new.id) then
   raise exception 'submitted inventory cannot be reverted to a draft; return it for correction';
  end if;
  return null;
 end if;
 select * into r from public.nv_approval_runs where asset_id=new.id for update;
 if r.asset_id is null then
  select id into pid from public.nv_approval_paths where active;
  insert into public.nv_approval_runs(asset_id,path_id) values(new.id,pid) returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'submitted',pid,0,r.revision);
 elsif tg_op='UPDATE' and ((to_jsonb(old)-ignored) is distinct from (to_jsonb(new)-ignored) or (old.review_status='ok' and new.review_status is distinct from 'ok' and exists(select 1 from public.nv_approval_paths where id=r.path_id and coalesce((requirements->>'review')::boolean,false)))) then
  update public.nv_approval_runs set status='pending',stage_index=0,revision=revision+1,last_note='',updated_at=now() where asset_id=new.id returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'data_changed',r.path_id,0,'تغيرت بيانات الأصل؛ أعيد الاعتماد من المرحلة الأولى',r.revision);
 end if;
 return null;
end $$;

-- rooms marked done and inventory plans follow the same rule
create or replace function public.nv_sch_ref_p86() returns trigger language plpgsql security definer set search_path = public as $$
declare v text;
begin
  if public.nv_is_sys() then return case when tg_op = 'DELETE' then old else new end; end if;
  v := case when tg_op = 'DELETE' then to_jsonb(old)->>tg_argv[0] else to_jsonb(new)->>tg_argv[0] end;
  if public.nv_sch_locked(v) then raise exception 'project closed'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_room_p86_t on public.nv_room_done;
create trigger nv_room_p86_t before insert or update or delete on public.nv_room_done for each row execute function public.nv_sch_ref_p86('school_id');
drop trigger if exists nv_plan_p86_t on public.nv_inventory_plans;
create trigger nv_plan_p86_t before insert or update on public.nv_inventory_plans for each row execute function public.nv_sch_ref_p86('building_id');
drop trigger if exists nv_cycle_p86_t on public.nv_inventory_cycles;
create trigger nv_cycle_p86_t before insert on public.nv_inventory_cycles for each row execute function public.nv_sch_ref_p86('building_id');

-- the client's project sign-off sets the delivery status
create or replace function public.nv_signoff_p86() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.kind = 'project' then
    update public.nv_projects set delivery_status = case new.decision when 'approved' then 'accepted' else 'rejected' end,
      delivery_at = new.at, delivery_note = new.note where id = new.ref;
  end if;
  return null;
end $$;
drop trigger if exists nv_signoff_p86_t on public.nv_signoffs;
create trigger nv_signoff_p86_t after insert on public.nv_signoffs for each row execute function public.nv_signoff_p86();

-- ---------- 5) RPCs ----------
create or replace function public.nv_project_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_projects; o public.nv_projects; v_id text:=nullif(trim(p->>'id'),''); v_status text:=coalesce(nullif(p->>'status',''),'active');
  v_kind text; lim int; n int; who text:=(select email from public.nv_staff where user_id=auth.uid());
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if v_id is not null then select * into o from public.nv_projects where id=v_id; if o.id is null then raise exception 'project not found'; end if;
    if not public.nv_proj_in(v_id) then raise exception 'outside your projects' using errcode='42501'; end if; end if;
  v_kind:=coalesce(nullif(p->>'kind',''),o.kind,'baseline');
  if v_status not in('active','paused','closed') then raise exception 'invalid status'; end if;
  if v_kind not in('baseline','validation','reconciliation') then raise exception 'invalid kind'; end if;
  if o.id is not null and v_kind<>o.kind and (exists(select 1 from public.nv_project_buildings where project_id=v_id) or exists(select 1 from public.nv_collections where project_id=v_id)) then
    raise exception 'kind locked'; end if;
  if length(trim(coalesce(p->>'code','')))=0 or length(trim(coalesce(p->>'name','')))=0 then raise exception 'code and name required'; end if;
  if nullif(p->>'starts_on','') is not null and nullif(p->>'ends_on','') is not null and (p->>'ends_on')::date<(p->>'starts_on')::date then raise exception 'end before start'; end if;
  if exists(select 1 from public.nv_projects where lower(trim(code))=lower(trim(p->>'code')) and id is distinct from v_id) then raise exception 'project code exists'; end if;
  if v_status<>'closed' and not public.nv_is_sys() and (o.id is null or o.status='closed') then
    select max_projects into lim from public.nv_subscription where id=1;
    select count(*) into n from public.nv_projects where status<>'closed' and id is distinct from v_id;
    if lim is not null and n+1>lim then raise exception 'subscription limit reached: projects (%)',lim; end if;
  end if;
  if v_id is null then
    if public.nv_scope_projects() is not null then raise exception 'outside your projects' using errcode='42501'; end if;
    insert into public.nv_projects(code,name,client,status,kind,starts_on,ends_on,notes,updated_by,closed_at)
    values(trim(p->>'code'),trim(p->>'name'),coalesce(p->>'client',''),v_status,v_kind,nullif(p->>'starts_on','')::date,nullif(p->>'ends_on','')::date,coalesce(p->>'notes',''),who,
      case when v_status='closed' then now() end) returning * into r;
  else
    update public.nv_projects set code=trim(p->>'code'),name=trim(p->>'name'),client=coalesce(p->>'client',client),status=v_status,kind=v_kind,
      starts_on=nullif(p->>'starts_on','')::date,ends_on=nullif(p->>'ends_on','')::date,notes=coalesce(p->>'notes',notes),updated_at=now(),updated_by=who,
      closed_at=case when v_status='closed' then coalesce(closed_at,now()) end
    where id=v_id returning * into r;
    if o.status is distinct from v_status then
      insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_projects','STATUS',v_id,jsonb_build_object('from',o.status,'to',v_status)); end if;
  end if;
  return to_jsonb(r);
end $$;

create or replace function public.nv_project_delete(p_id text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_perm('delete') then raise exception 'not allowed' using errcode='42501'; end if;
  if not public.nv_proj_in(p_id) then raise exception 'outside your projects' using errcode='42501'; end if;
  if exists(select 1 from public.nv_schools where project_id=p_id) or exists(select 1 from public.nv_project_buildings where project_id=p_id)
     or exists(select 1 from public.nv_collections where project_id=p_id) then raise exception 'project has buildings'; end if;
  delete from public.nv_projects where id=p_id;
end $$;

-- add / remove buildings of a project. A baseline / reconciliation project becomes the writing project of a building
-- that has none or whose writing project is closed; a validation project only reads, any number of them per building.
create or replace function public.nv_project_link(p_project text, p_add text[], p_remove text[]) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr public.nv_projects; b public.nv_schools; x text; w text; added int:=0; removed int:=0; who text:=coalesce((select email from public.nv_staff where user_id=auth.uid()),'');
  busy jsonb:='[]';
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  select * into pr from public.nv_projects where id=p_project;
  if pr.id is null then raise exception 'project not found'; end if;
  if not public.nv_proj_in(p_project) then raise exception 'outside your projects' using errcode='42501'; end if;
  if pr.status='closed' and not public.nv_is_sys() then raise exception 'project closed'; end if;
  foreach x in array coalesce(p_add,'{}') loop
    select * into b from public.nv_schools where id=x for update;
    if b.id is null or not public.nv_sch_in(x) then raise exception 'building not found'; end if;
    if exists(select 1 from public.nv_project_buildings where project_id=p_project and school_id=x) then continue; end if;
    if pr.kind='validation' then
      insert into public.nv_project_buildings(project_id,school_id,added_by) values(p_project,x,who);
    else
      if b.project_id is not null and b.project_id<>p_project and exists(select 1 from public.nv_projects where id=b.project_id and status<>'closed') then
        select code into w from public.nv_projects where id=b.project_id;
        busy:=busy||jsonb_build_object('id',x,'name',b.name,'project',w); continue; end if;
      update public.nv_schools set project_id=p_project where id=x;
    end if;
    added:=added+1;
  end loop;
  foreach x in array coalesce(p_remove,'{}') loop
    if not exists(select 1 from public.nv_project_buildings where project_id=p_project and school_id=x) and not exists(select 1 from public.nv_schools where id=x and project_id=p_project) then continue; end if;
    if exists(select 1 from public.nv_schools where id=x and project_id=p_project) then
      perform set_config('solvix.p86keep','on',true);
      update public.nv_schools set project_id=null where id=x;
      perform set_config('solvix.p86keep','off',true);
    end if;
    delete from public.nv_project_buildings where project_id=p_project and school_id=x;
    removed:=removed+1;
  end loop;
  if busy<>'[]' and added=0 and removed=0 then raise exception 'building has an open writing project: %', (select string_agg(distinct v->>'project',', ') from jsonb_array_elements(busy) v); end if;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_project_buildings','LINK',p_project,
    jsonb_build_object('add',to_jsonb(coalesce(p_add,'{}')),'remove',to_jsonb(coalesce(p_remove,'{}')),'busy',busy));
  return jsonb_build_object('added',added,'removed',removed,'busy',busy);
end $$;

-- removing a building from its writing project keeps its assets recorded under that project
create or replace function public.nv_sch_p86_after() returns trigger language plpgsql security definer set search_path = public as $$
declare who text := coalesce((select email from public.nv_staff where user_id = auth.uid()), '');
begin
  if tg_op = 'UPDATE' and old.project_id is not distinct from new.project_id then return null; end if;
  if new.project_id is not null then
    insert into public.nv_project_buildings(project_id, school_id, added_by) values (new.project_id, new.id, who) on conflict do nothing; end if;
  if tg_op = 'UPDATE' and old.project_id is not null and current_setting('solvix.p86keep', true) is distinct from 'on'
     and not exists(select 1 from public.nv_projects where id = old.project_id and status = 'closed') then
    delete from public.nv_project_buildings where project_id = old.project_id and school_id = new.id;
    perform set_config('solvix.p86', 'on', true);
    update public.nv_collections set project_id = new.project_id where school_id = new.id and project_id is not distinct from old.project_id;
    perform set_config('solvix.p86', 'off', true);
  end if;
  return null;
end $$;

-- the team marks the delivery ready / submitted; accepted / rejected come only from the client's sign-off
create or replace function public.nv_project_delivery(p_project text, p_status text, p_note text default '') returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_projects;
begin
  if not (public.nv_perm('edit') or public.nv_perm('export')) then raise exception 'not allowed' using errcode='42501'; end if;
  if not public.nv_proj_in(p_project) then raise exception 'outside your projects' using errcode='42501'; end if;
  if p_status not in ('not_started','ready','submitted') then raise exception 'invalid delivery status'; end if;
  select * into r from public.nv_projects where id=p_project for update;
  if r.id is null then raise exception 'project not found'; end if;
  if r.delivery_status='accepted' and not public.nv_is_sys() then raise exception 'delivery already accepted'; end if;
  update public.nv_projects set delivery_status=p_status, delivery_at=now(), delivery_note=left(coalesce(p_note,''),500) where id=p_project returning * into r;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_projects','DELIVERY',p_project,jsonb_build_object('status',p_status,'note',r.delivery_note));
  return to_jsonb(r);
end $$;
revoke all on function public.nv_project_link(text,text[],text[]), public.nv_project_delivery(text,text,text) from public, anon;
grant execute on function public.nv_project_link(text,text[],text[]), public.nv_project_delivery(text,text,text) to authenticated;

-- ---------- 6) database status card ----------
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','065','items',jsonb_build_array(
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
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings'))));
end $$;
notify pgrst, 'reload schema';
commit;


-- ===================== 066_recon_rules.sql =====================
-- NV87 — reconciliation rules (phase 2 of the approved project design). Run in EVERY client database after 055 and 065. Idempotent.
--  (1) a room that could not be entered (locked, no key, no access) is recorded as «locked»: its assets stay «لم تُفحص» (not inspected),
--      never «مدرج ولم يُعثر عليه», even after the session is closed. «اكتمل حصر الغرفة» still turns the unseen assets of an entered room into not found.
--  (2) when the QR points to one unit but the serial read on the nameplate belongs to another unit (or differs from the unit's registered serial),
--      the result is one review item «تحتاج مراجعة»: no observation, no move, no link until a reviewer chooses the real unit.
begin;
alter table public.nv_recon_rooms add column if not exists state text not null default 'done';
alter table public.nv_recon_rooms drop constraint if exists nv_recon_rooms_state_check;
alter table public.nv_recon_rooms add constraint nv_recon_rooms_state_check check(state in ('done','locked'));
alter table public.nv_recon_rooms add column if not exists reason text not null default '';
alter table public.nv_recon_rooms add column if not exists photo text;
alter table public.nv_recon_entries drop constraint if exists nv_recon_entries_kind_check;
alter table public.nv_recon_entries add constraint nv_recon_entries_kind_check check(kind in('manual','unknown_code','dup_code','qr_serial'));
alter table public.nv_recon_entries add column if not exists serial_owner text;

-- a room is «done» (entered and finished) or «locked» (could not be entered: reason required); null reopens it
create or replace function public.nv_recon_room_state(p_cycle uuid,p_floor text,p_room text,p_state text,p_reason text default '',p_photo text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;r public.nv_recon_rooms;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_state is not null and p_state not in('done','locked') then raise exception 'invalid room state';end if;
 if p_state='locked' and length(btrim(coalesce(p_reason,''))) not between 3 and 300 then raise exception 'LOCK_REASON_REQUIRED: اكتب سبب تعذّر دخول الغرفة';end if;
 if p_state is null then
  delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);
 else
  delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room) and (floor,room_number)<>(btrim(p_floor),btrim(p_room));
  insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor,state,reason,photo) values(c.id,btrim(p_floor),btrim(p_room),auth.uid(),p_state,case when p_state='locked' then btrim(p_reason) else '' end,case when p_state='locked' then nullif(left(coalesce(p_photo,''),120),'') end)
  on conflict (cycle_id,floor,room_number) do update set state=excluded.state,reason=excluded.reason,photo=excluded.photo,done_at=now(),actor=auth.uid() returning * into r;
 end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,reason,actor) values(c.id,case p_state when 'done' then 'recon_room_done' when 'locked' then 'recon_room_locked' else 'recon_room_reopened' end,
  jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room),'state',p_state,'photo',r.photo),btrim(coalesce(p_reason,'')),auth.uid());
 return to_jsonb(r);
end $$;

create or replace function public.nv_recon_room(p_cycle uuid,p_floor text,p_room text,p_done boolean) returns void
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_done then insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor,state) values(c.id,btrim(p_floor),btrim(p_room),auth.uid(),'done') on conflict (cycle_id,floor,room_number) do update set state='done',reason='',photo=null,done_at=now(),actor=auth.uid();
 else delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,actor) values(c.id,case when p_done then 'recon_room_done' else 'recon_room_reopened' end,jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room)),auth.uid());
end $$;

create or replace function public.nv_recon_scan(p_cycle uuid,p_code text,p_no bigint,p_actual jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;a public.nv_collections;n int;o public.nv_inventory_observations;actual jsonb;code text:=left(btrim(coalesce(p_code,'')),120);e public.nv_recon_entries;sr text;other text;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_actual->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_actual->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p_actual->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p_actual->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p_actual->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_actual->>'room_name_id') then raise exception 'invalid room name';end if;
 actual:=jsonb_build_object('school_id',c.building_id,'floor',btrim(p_actual->>'floor'),'room_number',btrim(p_actual->>'room_number'),'room_name_id',nullif(p_actual->>'room_name_id',''),'condition_id',nullif(p_actual->>'condition_id',''),'note',left(coalesce(p_actual->>'note',''),1000));
 -- the unique number first: the Solvix number (QR) or the customer's asset number
 if p_no is not null then select count(*) into n from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else
  if public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
  select count(*) into n from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;
 end if;
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مسجل لأكثر من أصل في السجل' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 if p_no is not null then select * into a from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else select * into a from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;end if;
 -- NV87: the serial read on the nameplate must belong to the unit the QR points to; otherwise review, never an automatic link or move
 sr:=public.nv_identity_norm(p_actual->>'serial');
 if sr<>'' then
  select z.id into other from public.nv_collections z where z.id<>a.id and z.type_id is not null and z.submitted_at is not null and public.nv_identity_norm(z.serial)=sr order by z.no limit 1;
  if other is not null or (public.nv_identity_norm(a.serial)<>'' and public.nv_identity_norm(a.serial)<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=a.id and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),a.id,left(btrim(p_actual->>'serial'),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_actual->>'serial'),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=a.id;
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  -- the same QR in a second place: never merged, goes to review
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),a.id,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,a.id,public.nv_inventory_asset44(a),actual||jsonb_build_object('quantity',a.quantity),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',a.id,to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;

create or replace function public.nv_recon_items(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb:='[]';e jsonb;o public.nv_inventory_observations;en public.nv_recon_entries;a public.nv_collections;
 st text;why text;seen jsonb;cand jsonb;ids jsonb;rm public.nv_recon_rooms;ow public.nv_collections;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 select coalesce(jsonb_agg(x->>'id'),'[]') into ids from jsonb_array_elements(c.expected) x;
 for e in select * from jsonb_array_elements(c.expected) loop
  seen:=null;why:='';
  select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=e->>'id';
  if found then seen:=o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code');
  else
   select * into en from public.nv_recon_entries where cycle_id=c.id and linked_asset=e->>'id' and kind in('manual','qr_serial') order by at limit 1;
   if found then seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,'via','serial','entry',en.id);end if;
  end if;
  -- NV87: a unit whose QR was read with another unit's serial waits for the review item of that conflict
  if seen is null and exists(select 1 from public.nv_recon_entries x where x.cycle_id=c.id and x.kind='qr_serial' and x.asset_id=e->>'id' and x.linked_asset is null) then continue;end if;
  select * into rm from public.nv_recon_rooms r where r.cycle_id=c.id and public.nv_identity_norm(r.floor)=public.nv_identity_norm(e->>'floor') and public.nv_identity_norm(r.room_number)=public.nv_identity_norm(e->>'room_number');
  if seen is not null then st:=case when public.nv_recon_loc(e)=public.nv_recon_loc(seen) then 'matched' else 'moved' end;
  -- NV87: a locked room is «not inspected», never «empty» — not even after the session is closed
  elsif rm.state='locked' then st:='not_checked';why:='الغرفة مقفلة / تعذّر الوصول — لم تُفحص'||coalesce(nullif(': '||rm.reason,': '),'');
  elsif c.status='closed' or rm.state='done' then
   st:='not_found';why:=case when c.status='closed' then 'لم يُعثر عليه حتى إغلاق الجلسة' else 'لم يُعثر عليه بعد اكتمال حصر غرفته' end;
  else st:='not_checked';end if;
  items:=items||jsonb_build_object('key','a:'||(e->>'id'),'status',st,'why',why,'ref',e,'seen',seen,'room_locked',coalesce(rm.state='locked',false));
 end loop;
 -- an asset read by its code but registered outside the session's reference
 for o in select * from public.nv_inventory_observations x where x.cycle_id=c.id and not ids ? x.asset_id loop
  select * into a from public.nv_collections where id=o.asset_id;
  if c.category_id is null or a.category_id=c.category_id then st:='moved';why:='مسجل في السجل بموقع آخر خارج نطاق الجلسة';
  else st:='review';why:='الأصل من فئة أخرى غير فئة الجلسة';end if;
  items:=items||jsonb_build_object('key','o:'||o.asset_id,'status',st,'why',why,'ref',o.snapshot,'seen',o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code'));
 end loop;
 for en in select * from public.nv_recon_entries x where x.cycle_id=c.id order by x.at,x.id loop
  if en.kind in('manual','qr_serial') and en.linked_asset is not null and ids ? en.linked_asset then continue;end if;
  seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,
    'serial',en.serial,'type_id',en.type_id,'brand',en.brand,'model',en.model,'label_state',en.label_state,'plate_state',en.plate_state,'photo',en.photo,'code',en.code);
  cand:='[]';
  if en.kind='qr_serial' then
   select * into ow from public.nv_collections where id=en.serial_owner;
   if en.linked_asset is not null then st:='moved';why:='رُبط بأصل مسجل خارج نطاق الجلسة';
   else st:='review';why:='تعارض: الرمز «'||en.code||'» يشير إلى أصل، والرقم التسلسلي «'||en.serial||'» '||case when ow.id is not null then 'يخص أصلاً آخر في السجل' else 'لا يطابق الرقم المسجل لهذا الأصل' end||' — لا نقل ولا ربط تلقائي';end if;
   select coalesce(jsonb_agg(public.nv_inventory_asset44(z) order by z.no),'[]') into cand from public.nv_collections z where z.id in (en.asset_id,en.serial_owner);
   items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',(select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=coalesce(en.linked_asset,en.asset_id)),'seen',seen,'candidates',cand,'kind',en.kind);
   continue;
  elsif en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في السجل المعتمد';
  elsif en.kind='dup_code' then st:='review';why:=case when en.asset_id is null then 'الرقم «'||en.code||'» مسجل لأكثر من أصل' else 'رمز مكرر: نفس الرمز قُرئ في موقع آخر في هذه الجلسة' end;
  elsif en.linked_asset is not null then st:='unregistered';why:='أضيف للسجل بعد الاعتماد';
  else
   -- a proposed match needs the serial AND a supporting field (type, brand or model); never the name or the place alone
   select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x
    where public.nv_identity_norm(en.serial)<>'' and public.nv_identity_norm(x->>'serial')=public.nv_identity_norm(en.serial)
      and ((en.type_id is not null and x->>'type_id'=en.type_id) or (en.brand<>'' and public.nv_identity_norm(x->>'brand')=public.nv_identity_norm(en.brand)) or (en.model<>'' and public.nv_identity_norm(x->>'model')=public.nv_identity_norm(en.model)));
   if jsonb_array_length(cand)=1 then st:='review';why:='مطابقة مقترحة بالرقم التسلسلي — تحتاج تأكيد المراجع';
   elsif jsonb_array_length(cand)>1 then st:='review';why:='الرقم التسلسلي يطابق أكثر من أصل — لا ربط تلقائي';
   elsif public.nv_identity_norm(en.serial)='' and (en.label_state='unreadable' or en.plate_state='unreadable') then st:='review';why:='الملصق أو لوحة البيانات غير مقروءة';
   else st:='unregistered';why:='موجود ميدانيًا وغير مسجل في السجل';end if;
  end if;
  items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',case when en.asset_id is not null then (select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=en.asset_id) end,'seen',seen,'candidates',cand,'kind',en.kind);
 end loop;
 return items;
end $$;

create or replace function public.nv_recon_result(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb;sett jsonb;out jsonb:='[]';it jsonb;sv jsonb;cnt jsonb;
begin
 c:=public.nv_recon_cycle(p_cycle,false);
 items:=public.nv_recon_items(c.id);
 select coalesce(jsonb_object_agg(k,v),'{}') into sett from (select distinct on (item_key) item_key k,to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) v
  from public.nv_recon_settlements s where s.cycle_id=c.id order by item_key,at desc,id desc) q;
 for it in select * from jsonb_array_elements(items) loop
  sv:=sett->(it->>'key');
  it:=it||jsonb_build_object('settlement',sv,'exception',it->>'status' in('moved','unregistered','not_found','review'),
    'open',it->>'status' in('moved','unregistered','not_found','review') and not (sv is not null and sv->>'decision'='approved' and sv->>'action'<>'keep_open'));
  out:=out||it;
 end loop;
 select jsonb_build_object('matched',count(*) filter(where x->>'status'='matched'),'moved',count(*) filter(where x->>'status'='moved'),'unregistered',count(*) filter(where x->>'status'='unregistered'),
  'not_found',count(*) filter(where x->>'status'='not_found'),'review',count(*) filter(where x->>'status'='review'),'not_checked',count(*) filter(where x->>'status'='not_checked'),'locked',count(*) filter(where (x->>'room_locked')::boolean),
  'exceptions',count(*) filter(where (x->>'exception')::boolean),'open',count(*) filter(where (x->>'open')::boolean),'reference',jsonb_array_length(c.expected)) into cnt from jsonb_array_elements(out) x;
 return jsonb_build_object('cycle',to_jsonb(c)-'previous','items',out,'counts',cnt,
  'project',(select coalesce(nullif(s.customer,''),(select data->>'app_name' from public.nv_settings where id=1),'') from public.nv_subscription s where s.id=1),
  'rooms',coalesce((select jsonb_agg(jsonb_build_object('floor',f,'room_number',r,'assets',n,'done',coalesce(st,'')='done','state',coalesce(st,''),'reason',coalesce(rs,''),'photo',ph,'by',ab,'at',da) order by f,r) from (
     select g.f,g.r,g.n,z.state st,z.reason rs,z.photo ph,coalesce(z.actor_label,public.nv_inventory_actor44(z.actor)) ab,z.done_at da
     from (select x->>'floor' f,x->>'room_number' r,count(*) n from jsonb_array_elements(c.expected) x group by 1,2) g
     left join public.nv_recon_rooms z on z.cycle_id=c.id and public.nv_identity_norm(z.floor)=public.nv_identity_norm(g.f) and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(g.r)
     union all select z.floor,z.room_number,0,z.state,z.reason,z.photo,coalesce(z.actor_label,public.nv_inventory_actor44(z.actor)),z.done_at from public.nv_recon_rooms z where z.cycle_id=c.id and not exists(select 1 from jsonb_array_elements(c.expected) x where public.nv_identity_norm(z.floor)=public.nv_identity_norm(x->>'floor') and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(x->>'room_number'))) q),'[]'),
  'history',coalesce((select jsonb_agg(to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) order by s.at desc) from public.nv_recon_settlements s where s.cycle_id=c.id),'[]'),
  'can_settle',public.nv_perm('review') and public.nv_sub_ok());
end $$;

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in('nv_recon_items','nv_recon_scan','nv_recon_room','nv_recon_room_state','nv_recon_result') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_recon_(scan|room|room_state|result)\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','066','items',jsonb_build_array(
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
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state'))));
end $$;
notify pgrst, 'reload schema';
commit;


-- ===================== 067_project_reference.sql =====================
-- NV88 — project reference copy (phase 3 of the approved project design). Run in EVERY client database after 065 and 066. Idempotent.
--  (1) a validation / reconciliation project works against a FIXED, DATED reference copy of the register: taken from the register
--      (nv_project_ref_take) or imported from the customer's own Excel register (begin → add in chunks → seal). Once sealed it is
--      never changed: rows cannot be updated or deleted, its SHA-256 is stored and can be re-checked (nv_project_ref_verify).
--      Building a reference NEVER writes nv_collections.
--  (2) an inventory / matching plan may name a project and its sealed reference: the session then takes its expected list from the
--      reference (that building, category and rooms), not from the live register. An imported reference is matched on its own
--      numbers (customer asset number / Solvix number) and serials.
--  (3) a session of a validation project never changes the register: «تحديث الموقع» and «إضافة للسجل» are refused; the reviewer
--      records the decision only. A session of a paused / closed project accepts no new results.
begin;
-- ---------- 1) the reference copy ----------
create table if not exists public.nv_project_refs(
 id uuid primary key default gen_random_uuid(),
 project_id text not null references public.nv_projects(id),
 no int not null,
 source text not null check(source in('register','import')),
 status text not null default 'draft' check(status in('draft','sealed')),
 file_name text not null default '', note text not null default '',
 as_of date not null default current_date,
 total int not null default 0, n int not null default 0, buildings int not null default 0,
 sha256 text,
 created_at timestamptz not null default now(), created_by uuid, created_label text not null default '',
 sealed_at timestamptz);
create unique index if not exists nv_project_refs_no on public.nv_project_refs(project_id,no);
create table if not exists public.nv_project_ref_rows(
 ref_id uuid not null references public.nv_project_refs(id) on delete cascade,
 seq int not null, school_id text not null, data jsonb not null,
 primary key(ref_id,seq));
create index if not exists nv_project_ref_rows_school on public.nv_project_ref_rows(ref_id,school_id);
alter table public.nv_project_refs enable row level security;
alter table public.nv_project_ref_rows enable row level security;
revoke all on public.nv_project_refs, public.nv_project_ref_rows from public, anon, authenticated;
grant select on public.nv_project_refs to authenticated;
drop policy if exists p_nv_refs_read on public.nv_project_refs;
create policy p_nv_refs_read on public.nv_project_refs for select to authenticated using (public.nv_can_read() and public.nv_proj_in(project_id));

-- sealed = frozen: no row is added, changed or removed, and the header never changes
create or replace function public.nv_ref_rows_guard() returns trigger language plpgsql security definer set search_path = public as $$
declare st text;
begin
  select status into st from public.nv_project_refs where id = case when tg_op = 'DELETE' then old.ref_id else new.ref_id end;
  if st = 'sealed' and coalesce(current_setting('solvix.refdrop', true), '') <> 'on' then
    raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_ref_rows_guard_t on public.nv_project_ref_rows;
create trigger nv_ref_rows_guard_t before insert or update or delete on public.nv_project_ref_rows for each row execute function public.nv_ref_rows_guard();
create or replace function public.nv_refs_guard() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and old.status = 'sealed' then raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  if tg_op = 'DELETE' and old.status = 'sealed' and coalesce(current_setting('solvix.refdrop', true), '') <> 'on' then
    raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_refs_guard_t on public.nv_project_refs;
create trigger nv_refs_guard_t before update or delete on public.nv_project_refs for each row execute function public.nv_refs_guard();

-- the plans and sessions carry the project and its reference
alter table public.nv_inventory_plans add column if not exists project_id text references public.nv_projects(id);
alter table public.nv_inventory_plans add column if not exists ref_id uuid references public.nv_project_refs(id);
alter table public.nv_inventory_cycles add column if not exists project_id text references public.nv_projects(id);
alter table public.nv_inventory_cycles add column if not exists ref_id uuid references public.nv_project_refs(id);

-- ---------- 2) helpers ----------
create or replace function public.nv_ref_hash(p_ref uuid) returns text language sql stable security definer set search_path = public, extensions as $$
  select encode(digest(coalesce(string_agg(r.seq::text || '|' || r.school_id || '|' || r.data::text, E'\n' order by r.seq), ''), 'sha256'), 'hex')
  from public.nv_project_ref_rows r where r.ref_id = p_ref $$;
-- the buildings a project works on: its own (writing) buildings and the linked ones
create or replace function public.nv_proj_has_school(p_project text, p_school text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_project_buildings l where l.project_id = p_project and l.school_id = p_school)
      or exists(select 1 from public.nv_schools b where b.id = p_school and b.project_id = p_project) $$;
create or replace function public.nv_ref_proj(p_project text, p_write boolean) returns public.nv_projects
language plpgsql stable security definer set search_path = public as $$
declare pr public.nv_projects;
begin
  if p_write and (not public.nv_perm('edit') or not public.nv_sub_ok()) then raise exception 'not allowed' using errcode = '42501'; end if;
  if not p_write and not public.nv_can_read() then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into pr from public.nv_projects where id = p_project;
  if pr.id is null or not public.nv_proj_in(p_project) then raise exception 'project not found'; end if;
  if p_write and pr.status <> 'active' and not public.nv_is_sys() then raise exception 'project closed'; end if;
  if p_write and pr.kind not in ('validation','reconciliation') then raise exception 'REF_KIND: النسخة المرجعية لمشاريع التدقيق والمطابقة فقط'; end if;
  return pr;
end $$;
create or replace function public.nv_ref_label() returns text language sql stable security definer set search_path = public as $$
  select coalesce((select coalesce(nullif(s.name,''), s.email) from public.nv_staff s where s.user_id = auth.uid()),
                  (select e.name from public.nv_employees e where e.user_id = auth.uid()), '') $$;
create or replace function public.nv_ref_seal_i(p_ref uuid) returns public.nv_project_refs language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs; v_n int; v_b int;
begin
  select * into r from public.nv_project_refs where id = p_ref for update;
  select count(*), count(distinct school_id) into v_n, v_b from public.nv_project_ref_rows where ref_id = p_ref;
  if v_n <> r.total then raise exception 'REF_INCOMPLETE: وصل % من % سطر — أعد رفع الأجزاء الناقصة', v_n, r.total; end if;
  update public.nv_project_refs set status = 'sealed', n = v_n, buildings = v_b, sha256 = public.nv_ref_hash(p_ref), sealed_at = now() where id = p_ref returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data)
    values (auth.uid(), 'nv_project_refs', 'SEAL', p_ref::text, jsonb_build_object('project', r.project_id, 'no', r.no, 'source', r.source, 'n', r.n, 'sha256', r.sha256, 'as_of', r.as_of));
  return r;
end $$;

-- ---------- 3) RPCs ----------
-- (a) a copy of the register of the project's buildings, now. Sealed at once.
create or replace function public.nv_project_ref_take(p_project text, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare pr public.nv_projects; r public.nv_project_refs; v_n int;
begin
  pr := public.nv_ref_proj(p_project, true);
  perform pg_advisory_xact_lock(hashtext('nv_ref:' || p_project));
  select count(*) into v_n from public.nv_collections a where a.type_id is not null and a.submitted_at is not null and public.nv_proj_has_school(p_project, a.school_id);
  if v_n = 0 then raise exception 'REF_EMPTY: لا توجد أصول مرسلة في مباني المشروع'; end if;
  if v_n > 50000 then raise exception 'REF_TOO_BIG: أكثر من 50000 أصل'; end if;
  insert into public.nv_project_refs(project_id, no, source, note, as_of, total, created_by, created_label)
    values (p_project, coalesce((select max(no) from public.nv_project_refs where project_id = p_project), 0) + 1, 'register', left(btrim(coalesce(p_note,'')), 500),
            (now() at time zone 'Asia/Riyadh')::date, v_n, auth.uid(), public.nv_ref_label()) returning * into r;
  insert into public.nv_project_ref_rows(ref_id, seq, school_id, data)
    select r.id, row_number() over (order by a.school_id, a.no), a.school_id, public.nv_inventory_asset44(a)
    from public.nv_collections a where a.type_id is not null and a.submitted_at is not null and public.nv_proj_has_school(p_project, a.school_id);
  r := public.nv_ref_seal_i(r.id);
  return to_jsonb(r);
end $$;

-- (b) the customer's own register from Excel: begin → add (≤ 1000 rows a call, retry-safe by position) → seal
create or replace function public.nv_project_ref_begin(p_project text, p_file text, p_total int, p_as_of date, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare pr public.nv_projects; r public.nv_project_refs;
begin
  pr := public.nv_ref_proj(p_project, true);
  if coalesce(p_total, 0) not between 1 and 50000 then raise exception 'REF_TOO_BIG: من 1 إلى 50000 سطر'; end if;
  if p_as_of is null or p_as_of > current_date + 1 then raise exception 'REF_DATE: حدد تاريخ السجل (لا يكون في المستقبل)'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_ref:' || p_project));
  delete from public.nv_project_refs where project_id = p_project and status = 'draft' and created_by = auth.uid();
  insert into public.nv_project_refs(project_id, no, source, file_name, note, as_of, total, created_by, created_label)
    values (p_project, coalesce((select max(no) from public.nv_project_refs where project_id = p_project), 0) + 1, 'import', left(btrim(coalesce(p_file,'')), 200),
            left(btrim(coalesce(p_note,'')), 500), p_as_of, p_total, auth.uid(), public.nv_ref_label()) returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_project_ref_add(p_ref uuid, p_start int, p_rows jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs; x jsonb; i int; v_seq int; d jsonb; q text;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or r.status <> 'draft' then raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  perform public.nv_ref_proj(r.project_id, true);
  if r.created_by is distinct from auth.uid() then raise exception 'not allowed' using errcode = '42501'; end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 1000 then raise exception 'invalid rows'; end if;
  if coalesce(p_start, 0) < 1 or p_start + jsonb_array_length(p_rows) - 1 > r.total then raise exception 'invalid row position'; end if;
  for x, i in select e, o from jsonb_array_elements(p_rows) with ordinality t(e, o) loop
    v_seq := p_start + i - 1;
    if jsonb_typeof(x) is distinct from 'object' then raise exception 'السطر %: بيانات غير صالحة', v_seq; end if;
    if not public.nv_proj_has_school(r.project_id, x->>'school_id') then raise exception 'السطر %: المبنى ليس ضمن مباني المشروع', v_seq; end if;
    if length(btrim(coalesce(x->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(x->>'room_number',''))) not between 1 and 100 then raise exception 'السطر %: الدور والغرفة مطلوبان', v_seq; end if;
    if coalesce(x->>'type_id','') <> '' and not exists(select 1 from public.nv_types where id = x->>'type_id') then raise exception 'السطر %: نوع الأصل غير موجود', v_seq; end if;
    if coalesce(x->>'category_id','') <> '' and not exists(select 1 from public.nv_categories where id = x->>'category_id') then raise exception 'السطر %: الفئة غير موجودة', v_seq; end if;
    if coalesce(x->>'room_name_id','') <> '' and not exists(select 1 from public.nv_rooms where id = x->>'room_name_id') then raise exception 'السطر %: اسم الغرفة غير موجود', v_seq; end if;
    if coalesce(x->>'condition_id','') <> '' and not exists(select 1 from public.nv_conditions where id = x->>'condition_id') then raise exception 'السطر %: الحالة غير موجودة', v_seq; end if;
    q := coalesce(nullif(x->>'quantity',''), '1');
    if q !~ '^\d{1,6}$' then raise exception 'السطر %: الكمية غير صالحة', v_seq; end if;
    if coalesce(x->>'no','') <> '' and x->>'no' !~ '^\d{1,15}$' then raise exception 'السطر %: رقم Solvix غير صالح', v_seq; end if;
    -- the same shape as a register snapshot (nv_inventory_asset44); the id is the position in the file
    d := jsonb_build_object('id', 'R' || v_seq, 'no', nullif(x->>'no','')::bigint, 'type_id', nullif(x->>'type_id',''), 'school_id', x->>'school_id',
      'floor', btrim(x->>'floor'), 'room_number', btrim(x->>'room_number'), 'room_name_id', nullif(x->>'room_name_id',''), 'condition_id', nullif(x->>'condition_id',''),
      'quantity', q::int, 'serial', left(btrim(coalesce(x->>'serial','')), 256), 'brand', left(btrim(coalesce(x->>'brand','')), 120), 'model', left(btrim(coalesce(x->>'model','')), 120),
      'category_id', nullif(x->>'category_id',''), 'tag', left(btrim(coalesce(x->>'tag','')), 120), 'desc', left(btrim(coalesce(x->>'desc','')), 300));
    insert into public.nv_project_ref_rows(ref_id, seq, school_id, data) values (p_ref, v_seq, x->>'school_id', d)
      on conflict (ref_id, seq) do update set school_id = excluded.school_id, data = excluded.data;
  end loop;
  return (select count(*) from public.nv_project_ref_rows where ref_id = p_ref);
end $$;
create or replace function public.nv_project_ref_seal(p_ref uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null then raise exception 'reference not found'; end if;
  if r.status = 'sealed' then return to_jsonb(r); end if;
  perform public.nv_ref_proj(r.project_id, true);
  if r.created_by is distinct from auth.uid() then raise exception 'not allowed' using errcode = '42501'; end if;
  if exists(select 1 from public.nv_project_ref_rows a join public.nv_project_ref_rows b on b.ref_id = a.ref_id and b.seq > a.seq
     and public.nv_identity_norm(b.data->>'tag') = public.nv_identity_norm(a.data->>'tag') where a.ref_id = p_ref and public.nv_identity_norm(a.data->>'tag') <> '') then
    raise exception 'REF_DUP_TAG: رقم أصل مكرر في الملف'; end if;
  return to_jsonb(public.nv_ref_seal_i(p_ref));
end $$;
-- the stored hash against the rows now (proof that nothing changed)
create or replace function public.nv_project_ref_verify(p_ref uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.nv_project_refs; h text;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or not public.nv_can_read() or not public.nv_proj_in(r.project_id) then raise exception 'reference not found'; end if;
  h := public.nv_ref_hash(p_ref);
  return jsonb_build_object('ok', r.status = 'sealed' and h = r.sha256, 'sha256', r.sha256, 'now', h, 'n', (select count(*) from public.nv_project_ref_rows where ref_id = p_ref));
end $$;
create or replace function public.nv_project_ref_rows(p_ref uuid, p_offset int default 0, p_limit int default 1000) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or not public.nv_can_read() or not public.nv_proj_in(r.project_id) then raise exception 'reference not found'; end if;
  return coalesce((select jsonb_agg(data order by seq) from (select seq, data from public.nv_project_ref_rows where ref_id = p_ref order by seq
    offset greatest(coalesce(p_offset,0),0) limit least(greatest(coalesce(p_limit,1000),1),2000)) q), '[]');
end $$;
create or replace function public.nv_project_refs_list(p_project text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.nv_ref_proj(p_project, false);
  return coalesce((select jsonb_agg(to_jsonb(r) || jsonb_build_object('used', (select count(*) from public.nv_inventory_plans p where p.ref_id = r.id)
      + (select count(*) from public.nv_inventory_cycles c where c.ref_id = r.id)) order by r.no desc)
    from public.nv_project_refs r where r.project_id = p_project and (r.status = 'sealed' or r.created_by = auth.uid())), '[]');
end $$;
-- a draft goes at any time; a sealed copy only when no plan or session used it (with a reason, kept in the audit log)
create or replace function public.nv_project_ref_drop(p_ref uuid, p_reason text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref for update;
  if r.id is null then raise exception 'reference not found'; end if;
  if r.status = 'draft' then
    perform public.nv_ref_proj(r.project_id, true);
    if r.created_by is distinct from auth.uid() and not public.nv_perm('delete') then raise exception 'not allowed' using errcode = '42501'; end if;
  else
    if not public.nv_perm('delete') or not public.nv_proj_in(r.project_id) then raise exception 'not allowed' using errcode = '42501'; end if;
    if exists(select 1 from public.nv_inventory_plans where ref_id = p_ref) or exists(select 1 from public.nv_inventory_cycles where ref_id = p_ref) then
      raise exception 'REF_USED: استُخدمت هذه النسخة في خطة أو جلسة ولا تُحذف'; end if;
    if length(btrim(coalesce(p_reason,''))) < 3 then raise exception 'DELETE_REASON_REQUIRED: اكتب سبب الحذف'; end if;
  end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, old_data)
    values (auth.uid(), 'nv_project_refs', 'DELETE', p_ref::text, to_jsonb(r) || jsonb_build_object('reason', btrim(coalesce(p_reason,''))));
  perform set_config('solvix.refdrop', 'on', true);
  delete from public.nv_project_refs where id = p_ref;
  perform set_config('solvix.refdrop', '', true);
end $$;

-- ---------- 4) sessions on a project ----------
-- a plan / session of an active project that works on the building is allowed even when the building's writing project is closed
create or replace function public.nv_sch_ref_p86() returns trigger language plpgsql security definer set search_path = public as $$
declare v text; pj text;
begin
  if public.nv_is_sys() then return case when tg_op = 'DELETE' then old else new end; end if;
  v := case when tg_op = 'DELETE' then to_jsonb(old)->>tg_argv[0] else to_jsonb(new)->>tg_argv[0] end;
  pj := case when tg_op = 'DELETE' then to_jsonb(old)->>'project_id' else to_jsonb(new)->>'project_id' end;
  if pj is not null then
    if public.nv_proj_locked(pj) then raise exception 'project closed'; end if;
    if public.nv_proj_has_school(pj, v) then return case when tg_op = 'DELETE' then old else new end; end if;
  end if;
  if public.nv_sch_locked(v) then raise exception 'project closed'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
-- a session of a paused / closed project accepts no new results
create or replace function public.nv_cycle_res_p88() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() and exists(select 1 from public.nv_inventory_cycles c where c.id = new.cycle_id and public.nv_proj_locked(c.project_id)) then
    raise exception 'project closed'; end if;
  return new;
end $$;
drop trigger if exists nv_obs_p88_t on public.nv_inventory_observations;
create trigger nv_obs_p88_t before insert or update on public.nv_inventory_observations for each row execute function public.nv_cycle_res_p88();
drop trigger if exists nv_rent_p88_t on public.nv_recon_entries;
create trigger nv_rent_p88_t before insert or update on public.nv_recon_entries for each row execute function public.nv_cycle_res_p88();
drop trigger if exists nv_rroom_p88_t on public.nv_recon_rooms;
create trigger nv_rroom_p88_t before insert or update on public.nv_recon_rooms for each row execute function public.nv_cycle_res_p88();

-- the session takes its expected list from the reference: that building, category and rooms
create or replace function public.nv_inventory_start44(p_plan uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare p public.nv_inventory_plans;c public.nv_inventory_cycles;prev public.nv_inventory_cycles;expected jsonb;begin
 select * into p from public.nv_inventory_plans where id=p_plan for update;
 if not found or not public.nv_inventory_access44(p.owner_id,true) then raise exception 'not permitted' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where plan_id=p.id and status='open';if found then return to_jsonb(c);end if;
 if p.ref_id is not null then
  if not exists(select 1 from public.nv_project_refs where id=p.ref_id and status='sealed') then raise exception 'REF_NOT_SEALED: النسخة المرجعية غير مختومة';end if;
  select coalesce(jsonb_agg(r.data order by r.seq),'[]') into expected from public.nv_project_ref_rows r where r.ref_id=p.ref_id and r.school_id=p.building_id
   and (p.category_id is null or r.data->>'category_id'=p.category_id or (r.data->>'category_id' is null and exists(select 1 from public.nv_types t where t.id=r.data->>'type_id' and t.cat=p.category_id)))
   and (jsonb_array_length(p.rooms)=0 or exists(select 1 from jsonb_array_elements(p.rooms) m where public.nv_identity_norm(m->>'floor')=public.nv_identity_norm(r.data->>'floor') and public.nv_identity_norm(m->>'room_number')=public.nv_identity_norm(r.data->>'room_number')));
 else
  select coalesce(jsonb_agg(public.nv_inventory_asset44(a) order by a.no),'[]') into expected from public.nv_collections a where public.nv_inventory_scope44(a,p.building_id,p.rooms,p.asset_ids) and (p.category_id is null or a.category_id=p.category_id);
 end if;
 if jsonb_array_length(expected)>5000 then raise exception 'نطاق الدورة أكبر من 5000 سجل؛ قسّم الخطة إلى غرف أو مجموعات أصغر';end if;
 select * into prev from public.nv_inventory_cycles where plan_id=p.id and status='closed' order by closed_at desc,id desc limit 1;
 insert into public.nv_inventory_cycles(plan_id,building_id,owner_id,name,due_date,rooms,asset_ids,expected,previous,previous_id,actor,recon,category_id,project_id,ref_id)
 values(p.id,p.building_id,p.owner_id,p.name,p.due_date,p.rooms,p.asset_ids,expected,coalesce(prev.snapshot,'[]'),prev.id,auth.uid(),coalesce(p.recon,false),p.category_id,p.project_id,p.ref_id) returning * into c;
 insert into public.nv_inventory_events(cycle_id,action,actor) values(c.id,'cycle_opened',auth.uid());return to_jsonb(c);
end $$;

-- an imported reference is matched on its own numbers and serials (the live register is not read)
create or replace function public.nv_recon_scan_ref(c public.nv_inventory_cycles,code text,p_no bigint,actual jsonb,p_serial text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare n int;x jsonb;o public.nv_inventory_observations;e public.nv_recon_entries;sr text:=public.nv_identity_norm(p_serial);other text;
begin
 if p_no is null and public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
 select count(*) into n from jsonb_array_elements(c.expected) z where (p_no is not null and (z->>'no')::bigint=p_no) or (p_no is null and public.nv_identity_norm(z->>'tag')=public.nv_identity_norm(code));
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مكرر في النسخة المرجعية' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 select z into x from jsonb_array_elements(c.expected) z where (p_no is not null and (z->>'no')::bigint=p_no) or (p_no is null and public.nv_identity_norm(z->>'tag')=public.nv_identity_norm(code));
 if sr<>'' then
  select z->>'id' into other from jsonb_array_elements(c.expected) z where z->>'id'<>x->>'id' and public.nv_identity_norm(z->>'serial')=sr limit 1;
  if other is not null or (public.nv_identity_norm(x->>'serial')<>'' and public.nv_identity_norm(x->>'serial')<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=x->>'id' and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),x->>'id',left(btrim(p_serial),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_serial),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=x->>'id';
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),x->>'id',actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,x->>'id',x,actual||jsonb_build_object('quantity',coalesce((x->>'quantity')::int,1)),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',x->>'id',to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;
revoke all on function public.nv_recon_scan_ref(public.nv_inventory_cycles,text,bigint,jsonb,text) from public, anon, authenticated;
-- a session that never writes the register: a validation project, or an imported reference
create or replace function public.nv_cycle_audit_only(c public.nv_inventory_cycles) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_projects p where p.id = c.project_id and p.kind = 'validation')
      or exists(select 1 from public.nv_project_refs r where r.id = c.ref_id and r.source = 'import') $$;

-- ---------- 5) the session functions, now reading the reference ----------
create or replace function public.nv_inventory_plan44(p_id uuid,p_revision int,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare p public.nv_inventory_plans;r jsonb;v_recon boolean:=coalesce((p_data->>'recon')::boolean,false);v_cat text:=nullif(p_data->>'category_id','');ids jsonb:=coalesce(p_data->'asset_ids','[]');rooms jsonb:=coalesce(p_data->'rooms','[]');v_ref uuid:=nullif(p_data->>'ref_id','')::uuid;v_proj text:=null;rf public.nv_project_refs;begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 if length(btrim(coalesce(p_data->>'name',''))) not between 1 and 120 or jsonb_typeof(rooms)<>'array' or jsonb_array_length(rooms)>100 or jsonb_typeof(ids)<>'array' or jsonb_array_length(ids)>5000 then raise exception 'invalid plan';end if;
 if not exists(select 1 from public.nv_schools where id=p_data->>'building_id') or not exists(select 1 from public.nv_employees where id=p_data->>'owner_id') or nullif(p_data->>'due_date','') is null then raise exception 'building, owner and deadline required';end if;
 for r in select * from jsonb_array_elements(rooms) loop
 if jsonb_typeof(r)<>'object' or length(btrim(coalesce(r->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(r->>'room_number',''))) not between 1 and 100 or (coalesce(r->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=r->>'room_name_id')) then raise exception 'invalid target room';end if;
 end loop;
 if exists(select 1 from jsonb_array_elements_text(ids) x where not exists(select 1 from public.nv_collections c where c.id=x and public.nv_inventory_scope44(c,p_data->>'building_id',rooms,'[]'))) then raise exception 'target asset outside building/rooms or not submitted';end if;
 if v_cat is not null and not exists(select 1 from public.nv_categories where id=v_cat) then raise exception 'invalid asset category';end if;
 -- NV88: a plan on a project's sealed reference copy (a matching session of that project)
 if v_ref is not null then
  select * into rf from public.nv_project_refs where id=v_ref;
  if rf.id is null or rf.status<>'sealed' or not public.nv_proj_in(rf.project_id) then raise exception 'REF_NOT_SEALED: النسخة المرجعية غير مختومة';end if;
  if not public.nv_proj_has_school(rf.project_id,p_data->>'building_id') then raise exception 'REF_BUILDING: المبنى ليس ضمن مباني المشروع';end if;
  if not v_recon then raise exception 'REF_RECON: النسخة المرجعية تُستخدم في جلسات المطابقة فقط';end if;
  v_proj:=rf.project_id;ids:='[]';
 end if;
 if p_id is null then
 insert into public.nv_inventory_plans(building_id,owner_id,name,due_date,rooms,asset_ids,actor,recon,category_id,project_id,ref_id) values(p_data->>'building_id',p_data->>'owner_id',btrim(p_data->>'name'),(p_data->>'due_date')::date,rooms,ids,auth.uid(),v_recon,v_cat,v_proj,v_ref) returning * into p;
 else
 select * into p from public.nv_inventory_plans where id=p_id for update;
 if not found or p.revision is distinct from p_revision then raise exception 'PLAN_CONFLICT: حدّث الخطة قبل تعديلها';end if;
 update public.nv_inventory_plans set building_id=p_data->>'building_id',owner_id=p_data->>'owner_id',name=btrim(p_data->>'name'),due_date=(p_data->>'due_date')::date,rooms=rooms,asset_ids=ids,recon=v_recon,category_id=v_cat,project_id=v_proj,ref_id=v_ref,revision=revision+1,updated_at=now(),actor=auth.uid() where id=p_id returning * into p;
 end if;
 insert into public.nv_inventory_events(action,after_data,actor) values('plan_saved',to_jsonb(p),auth.uid());return to_jsonb(p);
end $$;

create or replace function public.nv_recon_scan(p_cycle uuid,p_code text,p_no bigint,p_actual jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;a public.nv_collections;n int;o public.nv_inventory_observations;actual jsonb;code text:=left(btrim(coalesce(p_code,'')),120);e public.nv_recon_entries;sr text;other text;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_actual->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_actual->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p_actual->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p_actual->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p_actual->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_actual->>'room_name_id') then raise exception 'invalid room name';end if;
 actual:=jsonb_build_object('school_id',c.building_id,'floor',btrim(p_actual->>'floor'),'room_number',btrim(p_actual->>'room_number'),'room_name_id',nullif(p_actual->>'room_name_id',''),'condition_id',nullif(p_actual->>'condition_id',''),'note',left(coalesce(p_actual->>'note',''),1000));
 -- NV88: an imported reference copy is matched on its own numbers and serials
 if exists(select 1 from public.nv_project_refs r where r.id=c.ref_id and r.source='import') then return public.nv_recon_scan_ref(c,code,p_no,actual,coalesce(p_actual->>'serial',''));end if;
 -- the unique number first: the Solvix number (QR) or the customer's asset number
 if p_no is not null then select count(*) into n from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else
  if public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
  select count(*) into n from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;
 end if;
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مسجل لأكثر من أصل في السجل' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 if p_no is not null then select * into a from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else select * into a from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;end if;
 -- NV87: the serial read on the nameplate must belong to the unit the QR points to; otherwise review, never an automatic link or move
 sr:=public.nv_identity_norm(p_actual->>'serial');
 if sr<>'' then
  select z.id into other from public.nv_collections z where z.id<>a.id and z.type_id is not null and z.submitted_at is not null and public.nv_identity_norm(z.serial)=sr order by z.no limit 1;
  if other is not null or (public.nv_identity_norm(a.serial)<>'' and public.nv_identity_norm(a.serial)<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=a.id and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),a.id,left(btrim(p_actual->>'serial'),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_actual->>'serial'),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=a.id;
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  -- the same QR in a second place: never merged, goes to review
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),a.id,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,a.id,public.nv_inventory_asset44(a),actual||jsonb_build_object('quantity',a.quantity),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',a.id,to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;

create or replace function public.nv_recon_items(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb:='[]';e jsonb;o public.nv_inventory_observations;en public.nv_recon_entries;a public.nv_collections;
 st text;why text;seen jsonb;cand jsonb;ids jsonb;rm public.nv_recon_rooms;ow public.nv_collections;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 select coalesce(jsonb_agg(x->>'id'),'[]') into ids from jsonb_array_elements(c.expected) x;
 for e in select * from jsonb_array_elements(c.expected) loop
  seen:=null;why:='';
  select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=e->>'id';
  if found then seen:=o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code');
  else
   select * into en from public.nv_recon_entries where cycle_id=c.id and linked_asset=e->>'id' and kind in('manual','qr_serial') order by at limit 1;
   if found then seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,'via','serial','entry',en.id);end if;
  end if;
  -- NV87: a unit whose QR was read with another unit's serial waits for the review item of that conflict
  if seen is null and exists(select 1 from public.nv_recon_entries x where x.cycle_id=c.id and x.kind='qr_serial' and x.asset_id=e->>'id' and x.linked_asset is null) then continue;end if;
  select * into rm from public.nv_recon_rooms r where r.cycle_id=c.id and public.nv_identity_norm(r.floor)=public.nv_identity_norm(e->>'floor') and public.nv_identity_norm(r.room_number)=public.nv_identity_norm(e->>'room_number');
  if seen is not null then st:=case when public.nv_recon_loc(e)=public.nv_recon_loc(seen) then 'matched' else 'moved' end;
  -- NV87: a locked room is «not inspected», never «empty» — not even after the session is closed
  elsif rm.state='locked' then st:='not_checked';why:='الغرفة مقفلة / تعذّر الوصول — لم تُفحص'||coalesce(nullif(': '||rm.reason,': '),'');
  elsif c.status='closed' or rm.state='done' then
   st:='not_found';why:=case when c.status='closed' then 'لم يُعثر عليه حتى إغلاق الجلسة' else 'لم يُعثر عليه بعد اكتمال حصر غرفته' end;
  else st:='not_checked';end if;
  items:=items||jsonb_build_object('key','a:'||(e->>'id'),'status',st,'why',why,'ref',e,'seen',seen,'room_locked',coalesce(rm.state='locked',false));
 end loop;
 -- an asset read by its code but registered outside the session's reference
 for o in select * from public.nv_inventory_observations x where x.cycle_id=c.id and not ids ? x.asset_id loop
  select * into a from public.nv_collections where id=o.asset_id;
  if c.category_id is null or a.category_id=c.category_id then st:='moved';why:='مسجل في السجل بموقع آخر خارج نطاق الجلسة';
  else st:='review';why:='الأصل من فئة أخرى غير فئة الجلسة';end if;
  items:=items||jsonb_build_object('key','o:'||o.asset_id,'status',st,'why',why,'ref',o.snapshot,'seen',o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code'));
 end loop;
 for en in select * from public.nv_recon_entries x where x.cycle_id=c.id order by x.at,x.id loop
  if en.kind in('manual','qr_serial') and en.linked_asset is not null and ids ? en.linked_asset then continue;end if;
  seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,
    'serial',en.serial,'type_id',en.type_id,'brand',en.brand,'model',en.model,'label_state',en.label_state,'plate_state',en.plate_state,'photo',en.photo,'code',en.code);
  cand:='[]';
  if en.kind='qr_serial' then
   select * into ow from public.nv_collections where id=en.serial_owner;
   if en.linked_asset is not null then st:='moved';why:='رُبط بأصل مسجل خارج نطاق الجلسة';
   else st:='review';why:='تعارض: الرمز «'||en.code||'» يشير إلى أصل، والرقم التسلسلي «'||en.serial||'» '||case when en.serial_owner is not null then 'يخص أصلاً آخر في السجل' else 'لا يطابق الرقم المسجل لهذا الأصل' end||' — لا نقل ولا ربط تلقائي';end if;
   select coalesce(jsonb_agg(public.nv_inventory_asset44(z) order by z.no),'[]') into cand from public.nv_collections z where z.id in (en.asset_id,en.serial_owner);
   if jsonb_array_length(cand)=0 then select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x where x->>'id' in (en.asset_id,en.serial_owner);end if;
   items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',coalesce((select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=coalesce(en.linked_asset,en.asset_id)),(select x from jsonb_array_elements(c.expected) x where x->>'id'=coalesce(en.linked_asset,en.asset_id) limit 1)),'seen',seen,'candidates',cand,'kind',en.kind);
   continue;
  elsif en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في '||case when c.ref_id is not null then 'النسخة المرجعية' else 'السجل المعتمد' end;
  elsif en.kind='dup_code' then st:='review';why:=case when en.asset_id is null then 'الرقم «'||en.code||'» مسجل لأكثر من أصل' else 'رمز مكرر: نفس الرمز قُرئ في موقع آخر في هذه الجلسة' end;
  elsif en.linked_asset is not null then st:='unregistered';why:='أضيف للسجل بعد الاعتماد';
  else
   -- a proposed match needs the serial AND a supporting field (type, brand or model); never the name or the place alone
   select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x
    where public.nv_identity_norm(en.serial)<>'' and public.nv_identity_norm(x->>'serial')=public.nv_identity_norm(en.serial)
      and ((en.type_id is not null and x->>'type_id'=en.type_id) or (en.brand<>'' and public.nv_identity_norm(x->>'brand')=public.nv_identity_norm(en.brand)) or (en.model<>'' and public.nv_identity_norm(x->>'model')=public.nv_identity_norm(en.model)));
   if jsonb_array_length(cand)=1 then st:='review';why:='مطابقة مقترحة بالرقم التسلسلي — تحتاج تأكيد المراجع';
   elsif jsonb_array_length(cand)>1 then st:='review';why:='الرقم التسلسلي يطابق أكثر من أصل — لا ربط تلقائي';
   elsif public.nv_identity_norm(en.serial)='' and (en.label_state='unreadable' or en.plate_state='unreadable') then st:='review';why:='الملصق أو لوحة البيانات غير مقروءة';
   else st:='unregistered';why:='موجود ميدانيًا وغير مسجل في السجل';end if;
  end if;
  items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',case when en.asset_id is not null then coalesce((select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=en.asset_id),(select x from jsonb_array_elements(c.expected) x where x->>'id'=en.asset_id limit 1)) end,'seen',seen,'candidates',cand,'kind',en.kind);
 end loop;
 return items;
end $$;

create or replace function public.nv_recon_settle(p_cycle uuid,p_key text,p_action text,p_decision text,p_note text,p_photo text default null,p_target text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare c public.nv_inventory_cycles;it jsonb;prev public.nv_recon_settlements;r public.nv_recon_settlements;a public.nv_collections;before_data jsonb;after_data jsonb;
 en public.nv_recon_entries;st text;target text;emp text;loc jsonb;
begin
 if not public.nv_member() or not public.nv_perm('review') or not public.nv_sub_ok() then raise exception 'review permission required' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where id=p_cycle for update;
 if not found or not c.recon then raise exception 'NOT_RECON: هذه الدورة ليست جلسة مطابقة';end if;
 if p_decision not in('approved','rejected') then raise exception 'invalid decision';end if;
 if length(btrim(coalesce(p_note,''))) not between 3 and 1000 then raise exception 'NOTE_REQUIRED: اكتب ملاحظة التسوية (3 أحرف على الأقل)';end if;
 select x into it from jsonb_array_elements(public.nv_recon_items(c.id)) x where x->>'key'=p_key;
 if it is null then raise exception 'item not found';end if;
 st:=it->>'status';
 -- NV88: a validation project (or an imported reference) never changes the register: the decision is recorded only
 if p_decision='approved' and p_action in('update_location','add_asset') and public.nv_cycle_audit_only(c) then
  raise exception 'AUDIT_ONLY: جلسة تدقيق — لا تغيّر السجل؛ سجّل القرار بـ«إبقاء مفتوح» أو «تأكيد عدم الوجود»';end if;
 if not (p_action='keep_open' or (st='moved' and p_action='update_location') or (st='unregistered' and p_action='add_asset' and p_key like 'e:%')
   or (st='not_found' and p_action='confirm_missing') or (st='review' and p_action='confirm_match' and jsonb_array_length(coalesce(it->'candidates','[]'))>0)) then
  raise exception 'INVALID_ACTION: هذا الإجراء لا يناسب حالة «%»',st;end if;
 select * into prev from public.nv_recon_settlements where cycle_id=c.id and item_key=p_key and decision='approved' and action in('confirm_match','update_location','add_asset') order by at desc limit 1;
 if found then raise exception 'ALREADY_SETTLED: سُوّي هذا البند سابقًا';end if;
 if p_decision='approved' then
  if p_action='confirm_match' then
   target:=p_target;
   if target is null or not exists(select 1 from jsonb_array_elements(it->'candidates') x where x->>'id'=target) then raise exception 'اختر الأصل المطابق من المرشحين';end if;
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   before_data:=to_jsonb(en);update public.nv_recon_entries set linked_asset=target where id=en.id returning to_jsonb(nv_recon_entries.*) into after_data;
  elsif p_action='update_location' then
   select * into a from public.nv_collections where id=coalesce(it->'ref'->>'id','') for update;
   if not found or a.submitted_at is null then raise exception 'submitted asset required';end if;
   loc:=it->'seen';before_data:=to_jsonb(a);
   if public.nv_recon_loc(to_jsonb(a))=public.nv_recon_loc(loc) then raise exception 'الموقع في السجل مطابق للموقع الميداني';end if;
   perform set_config('solvix.transfer44','on',true);
   update public.nv_collections set school_id=c.building_id,floor=loc->>'floor',room_number=loc->>'room_number',room_name_id=coalesce(nullif(loc->>'room_name_id',''),room_name_id),
    review_status=null,review_note='',reviewed_by=null,reviewed_at=null where id=a.id returning * into a;
   perform set_config('solvix.transfer44','',true);
   after_data:=to_jsonb(a);
   insert into public.nv_asset_movements(id,asset_id,from_data,to_data,reason,actor) values(gen_random_uuid(),a.id,before_data,after_data,'مطابقة الحصر: '||btrim(p_note),auth.uid());
  elsif p_action='add_asset' then
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   if en.type_id is null then raise exception 'TYPE_REQUIRED: نوع الأصل مطلوب لإضافته للسجل';end if;
   select id into emp from public.nv_employees where user_id=en.actor;if emp is null then emp:=c.owner_id;end if;
   insert into public.nv_collections(id,employee_id,school_id,floor,room_number,room_name_id,category_id,type_id,condition_id,quantity,brand,model,serial,asset_image,notes,submitted_at)
   values(gen_random_uuid()::text,emp,c.building_id,en.floor,en.room_number,en.room_name_id,(select cat from public.nv_types where id=en.type_id),en.type_id,en.condition_id,1,en.brand,en.model,en.serial,en.photo,
     'أضيف من مطابقة الحصر: '||btrim(p_note),now()) returning * into a;
   update public.nv_recon_entries set linked_asset=a.id where id=en.id;
   before_data:=null;after_data:=to_jsonb(a);
  end if;
 end if;
 insert into public.nv_recon_settlements(cycle_id,item_key,action,decision,note,photo,target_asset,before_data,after_data,actor)
 values(c.id,p_key,p_action,p_decision,btrim(p_note),nullif(left(coalesce(p_photo,''),120),''),coalesce(target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,auth.uid()) returning * into r;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,before_data,after_data,reason,actor)
 values(c.id,'recon_'||p_action||'_'||p_decision,coalesce(a.id,target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,btrim(p_note),auth.uid());
 return to_jsonb(r);
end $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','067','items',jsonb_build_array(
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
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs'))));
end $$;

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in(
   'nv_project_ref_take','nv_project_ref_begin','nv_project_ref_add','nv_project_ref_seal','nv_project_ref_verify','nv_project_ref_rows','nv_project_refs_list','nv_project_ref_drop',
   'nv_ref_hash','nv_proj_has_school','nv_ref_proj','nv_ref_label','nv_ref_seal_i','nv_cycle_audit_only','nv_recon_scan_ref','nv_recon_items','nv_recon_scan','nv_recon_settle','nv_inventory_plan44','nv_inventory_start44') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_(project_ref_(take|begin|add|seal|verify|rows|drop)|project_refs_list|recon_(scan|settle)|inventory_(plan44|start44))\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;
notify pgrst, 'reload schema';
commit;


-- ===================== 068_catalog_levels.sql =====================
-- NV90 — classification levels per customer. Run in EVERY client database after 067. Idempotent.
--  The asset catalog may have 1 to 6 levels, named by the customer: settings key «catalog» {levels:[{ar,en}]}.
--  Level 1 = the category (nv_categories), the last level = the asset description (nv_types), the levels between = nv_types.l2 … l5
--  (l4 / l5 are new). No «catalog» key = the approved 4 levels (category → l2 → l3 → asset) as before.
begin;
alter table public.nv_types add column if not exists l4 text not null default '';
alter table public.nv_types add column if not exists l5 text not null default '';
create or replace function public.nv_catalog_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare x jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' or exists(select 1 from jsonb_object_keys(p) k where k <> 'levels') then return false; end if;
  if jsonb_typeof(p->'levels') is distinct from 'array' or jsonb_array_length(p->'levels') not between 1 and 6 then return false; end if;
  for x in select * from jsonb_array_elements(p->'levels') loop
    if jsonb_typeof(x) is distinct from 'object' or exists(select 1 from jsonb_object_keys(x) k where k not in ('ar','en')) then return false; end if;
    if jsonb_typeof(x->'ar') is distinct from 'string' or length(btrim(x->>'ar')) not between 1 and 60 then return false; end if;
    if x ? 'en' and (jsonb_typeof(x->'en') is distinct from 'string' or length(x->>'en') > 60) then return false; end if;
  end loop;
  return true;
end $$;

-- settings: accept and project «catalog» (the rest is the NV81 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos','catalog')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  if p_data ? 'logos' and (jsonb_typeof(p_data->'logos') is distinct from 'object' or not public.nv_logos_ok(p_data->'logos')) then raise exception 'invalid logos'; end if;
  if p_data ? 'catalog' and not public.nv_catalog_ok(p_data->'catalog') then raise exception 'invalid catalog levels'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'logos')='object' then jsonb_build_object('logos',d->'logos') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'catalog')='object' then jsonb_build_object('catalog',d->'catalog') else '{}'::jsonb end;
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
  return jsonb_build_object('latest','068','items',jsonb_build_array(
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
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5'))));
end $$;
notify pgrst, 'reload schema';
commit;


-- ===================== 069_scanned_codes.sql =====================
-- NV91 — the code already stuck on an asset (QR / barcode) becomes its code in the system. Run in EVERY client database after 068. Idempotent.
--  nv_collections.tag (the external code, unique through nv_identity_guard) gains tag_src: 'existing' = a code that was on the asset,
--  'pre' = a label printed in advance and stuck during the survey. A bound code counts as a confirmed label (label_at / label_check 'ok'),
--  so no new label is printed for it. Pre-printed numbers are reserved per prefix (nv_prelabel_reserve) so two batches never repeat.
begin;
alter table public.nv_collections add column if not exists tag_src text;
do $c$ begin alter table public.nv_collections add constraint nv_coll_tag_src_chk check (tag_src is null or tag_src in ('existing','pre')); exception when duplicate_object then null; end $c$;
create index if not exists nv_collections_tag_norm on public.nv_collections(public.nv_identity_norm(tag)) where tag<>'';

-- binding a code = the label is done; removing it undoes only what the binding set (a label photo stays)
create or replace function public.nv_tag_bind_trg() returns trigger language plpgsql security definer set search_path=public as $$
begin
  new.tag := left(btrim(coalesce(new.tag,'')),120);
  if new.tag = '' then new.tag_src := null; end if;
  if new.tag_src is not null and (tg_op='INSERT' or new.tag is distinct from old.tag or old.tag_src is null) then
    new.label_at := now(); new.label_check := 'ok'; new.label_note := null;
    new.label_by := case when public.nv_my_emp() is not null and not public.nv_can_read() then 'emp:'||public.nv_my_emp() else 'admin' end;
  elsif tg_op='UPDATE' and new.tag_src is null and old.tag_src is not null and new.label_photo is null and new.label_check='ok' then
    new.label_at := null; new.label_check := null; new.label_by := null;
  end if;
  return new;
end $$;
drop trigger if exists zz_nv_tag_bind_t on public.nv_collections;
-- named after nv_coll_t / nv_identity_guard so it runs last among the BEFORE triggers
create trigger zz_nv_tag_bind_t before insert or update on public.nv_collections for each row execute function public.nv_tag_bind_trg();

-- reserved numbers of labels printed in advance
create table if not exists public.nv_prelabels(prefix text primary key check (prefix ~ '^[A-Z0-9-]{1,10}$'), next bigint not null default 1 check (next >= 1),
  printed bigint not null default 0, updated_at timestamptz not null default now(), updated_by text);
alter table public.nv_prelabels enable row level security;
revoke all on public.nv_prelabels from anon, authenticated;
create or replace function public.nv_prelabel_reserve(p_prefix text, p_count int) returns jsonb
language plpgsql security definer set search_path=public as $$
declare px text := upper(btrim(coalesce(p_prefix,''))); s bigint;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if px !~ '^[A-Z0-9-]{1,10}$' then raise exception 'invalid prefix'; end if;
  if p_count is null or p_count < 1 or p_count > 2000 then raise exception 'invalid count'; end if;
  insert into public.nv_prelabels(prefix) values (px) on conflict (prefix) do nothing;
  update public.nv_prelabels set next = next + p_count, printed = printed + p_count, updated_at = now(), updated_by = coalesce(auth.uid()::text,'')
    where prefix = px returning next - p_count into s;
  return jsonb_build_object('prefix',px,'start',s,'count',p_count);
end $$;
create or replace function public.nv_prelabel_list() returns jsonb language sql stable security definer set search_path=public as $$
  select case when public.nv_perm('edit') then coalesce(jsonb_agg(jsonb_build_object('prefix',prefix,'next',next,'printed',printed,
    'bound',(select count(*) from public.nv_collections c where c.tag_src='pre' and c.tag like p.prefix||'%')) order by prefix),'[]'::jsonb) else '[]'::jsonb end
  from public.nv_prelabels p $$;
revoke all on function public.nv_prelabel_reserve(text,int), public.nv_prelabel_list() from public, anon;
grant execute on function public.nv_prelabel_reserve(text,int), public.nv_prelabel_list() to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','069','items',jsonb_build_array(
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
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src'))));
end $$;
notify pgrst, 'reload schema';
commit;


-- ===================== 070_support.sql =====================
-- NV92 — help and support. Tickets live in the PLATFORM's own project (the site's SOLVIX_CFG), so the platform team sees the problems of
--  every client database in one place. Run in every database (harmless in a client database: nobody there opens the support page).
--  A user (signed in to any client project, or not) raises a ticket through anon nv_support_new → code SUP-YYYY-#### + a private 64-hex
--  token kept on his device; he follows it and replies with the token (nv_support_mine / nv_support_user_reply). The platform team
--  (nv_plat('support')) lists, answers, changes the status and assigns. No direct table access.
begin;
create table if not exists public.nv_support(
  id uuid primary key default gen_random_uuid(), code text not null unique, token text not null unique,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  category text not null check (category in ('bug','howto','access','billing','feature','other')),
  priority text not null default 'normal' check (priority in ('normal','urgent')),
  status text not null default 'open' check (status in ('open','pending','resolved','closed')),
  subject text not null, body text not null, shot text,
  name text not null, email text not null default '', phone text not null default '', role text not null default '',
  project_host text not null default '', project_name text not null default '', client_id uuid,
  diag jsonb not null default '{}', source text not null default 'app',
  assignee uuid, assignee_name text, first_reply_at timestamptz, resolved_at timestamptz,
  user_seen_at timestamptz, staff_seen_at timestamptz, mail_new_at timestamptz);
create index if not exists nv_support_status on public.nv_support(status, updated_at desc);
create table if not exists public.nv_support_msgs(
  id uuid primary key default gen_random_uuid(), ticket uuid not null references public.nv_support(id) on delete cascade,
  at timestamptz not null default now(), by_kind text not null check (by_kind in ('user','staff','note','system')),
  by_name text not null default '', body text not null, shot text, mailed_at timestamptz);
create index if not exists nv_support_msgs_t on public.nv_support_msgs(ticket, at);
alter table public.nv_support enable row level security;
alter table public.nv_support_msgs enable row level security;
revoke all on public.nv_support, public.nv_support_msgs from anon, authenticated;
create sequence if not exists public.nv_support_seq;

-- the support page is a platform page: allow the key «support» in the platform team's pages
create or replace function public.nv_plat_pages_ok(p jsonb) returns boolean language sql immutable as $$
  select p is null or (jsonb_typeof(p) = 'object' and not exists(select 1 from jsonb_each(p) e where e.key not in ('clients','contracts','billing','leads','support') or e.value not in ('"view"'::jsonb,'"edit"'::jsonb))) $$;

create or replace function public.nv_support_shot_ok(s text) returns boolean language sql immutable as $$
  select s is null or (length(s) <= 600000 and s ~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$') $$;

create or replace function public.nv_support_new(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_name text := left(btrim(coalesce(p->>'name','')),120); v_email text := lower(btrim(coalesce(p->>'email','')));
  v_phone text := left(regexp_replace(coalesce(p->>'phone',''),'[^0-9+]','','g'),20); v_sub text := left(btrim(coalesce(p->>'subject','')),160);
  v_body text := left(btrim(coalesce(p->>'body','')),5000); v_cat text := coalesce(p->>'category','other'); v_pri text := coalesce(p->>'priority','normal');
  v_shot text := nullif(p->>'shot',''); v_host text := lower(left(btrim(coalesce(p->>'project_host','')),200)); v_cl uuid; v_id uuid; v_code text; v_tok text; d jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid request'; end if;
  if coalesce(p->>'website','') <> '' then return jsonb_build_object('ok', true); end if;   -- honeypot
  if length(v_name) < 2 then raise exception 'name required'; end if;
  if v_email = '' and length(regexp_replace(v_phone,'[^0-9]','','g')) < 7 then raise exception 'contact required'; end if;
  if v_email <> '' and (length(v_email) > 160 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'invalid email'; end if;
  if length(v_sub) < 3 then raise exception 'subject required'; end if;
  if length(v_body) < 10 then raise exception 'description required'; end if;
  if v_cat not in ('bug','howto','access','billing','feature','other') then raise exception 'invalid category'; end if;
  if v_pri not in ('normal','urgent') then raise exception 'invalid priority'; end if;
  if not public.nv_support_shot_ok(v_shot) then raise exception 'invalid screenshot'; end if;
  if (select count(*) from public.nv_support where created_at > now() - interval '1 hour'
        and ((v_email <> '' and email = v_email) or (v_phone <> '' and phone = v_phone))) >= 5 then raise exception 'too many requests'; end if;
  if (select count(*) from public.nv_support where created_at > now() - interval '1 hour') >= 120 then raise exception 'busy'; end if;
  -- diagnostics: a flat object of short values only
  select coalesce(jsonb_object_agg(left(key,40), to_jsonb(left(value #>> '{}',300))),'{}'::jsonb) into d
    from (select * from jsonb_each(case when jsonb_typeof(p->'diag') = 'object' then p->'diag' else '{}'::jsonb end) limit 30) x;
  if to_regclass('public.nv_clients') is not null and v_host <> '' then
    execute 'select id from public.nv_clients where lower(project_url) like $1 limit 1' into v_cl using '%'||v_host||'%';
  end if;
  v_code := 'SUP-'||to_char(now(),'YYYY')||'-'||lpad(nextval('public.nv_support_seq')::text,4,'0');
  v_tok := md5(gen_random_uuid()::text)||md5(gen_random_uuid()::text);
  insert into public.nv_support(code,token,category,priority,subject,body,shot,name,email,phone,role,project_host,project_name,client_id,diag,source)
  values (v_code,v_tok,v_cat,v_pri,v_sub,v_body,v_shot,v_name,v_email,v_phone,left(coalesce(p->>'role',''),40),v_host,
          left(btrim(coalesce(p->>'project_name','')),160),v_cl,d,left(coalesce(nullif(p->>'source',''),'app'),20))
  returning id into v_id;
  insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (v_id,'system','','تم استلام طلبك برقم '||v_code||'. سيتواصل معك فريق الدعم.');
  return jsonb_build_object('ok', true, 'id', v_id, 'code', v_code, 'token', v_tok);
end $$;

-- the requester follows his tickets with their tokens (≤ 50)
create or replace function public.nv_support_mine(p_tokens text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if p_tokens is null or cardinality(p_tokens) > 50 then raise exception 'invalid request'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('code',s.code,'token',s.token,'status',s.status,'subject',s.subject,'category',s.category,'priority',s.priority,
      'created_at',s.created_at,'updated_at',s.updated_at,'unread',exists(select 1 from public.nv_support_msgs m where m.ticket = s.id and m.by_kind = 'staff' and m.at > coalesce(s.user_seen_at,'epoch')),
      'msgs',(select coalesce(jsonb_agg(jsonb_build_object('at',m.at,'by',m.by_kind,'name',case when m.by_kind = 'staff' then 'فريق الدعم' else m.by_name end,'body',m.body,'shot',m.shot is not null) order by m.at),'[]'::jsonb)
              from public.nv_support_msgs m where m.ticket = s.id and m.by_kind <> 'note')) order by s.updated_at desc),'[]'::jsonb)
    into r from public.nv_support s where s.token = any(p_tokens) and p_tokens <> '{}';
  return r;
end $$;
create or replace function public.nv_support_seen(p_token text) returns void language sql security definer set search_path = public as $$
  update public.nv_support set user_seen_at = now() where token = p_token and length(p_token) = 64 $$;

create or replace function public.nv_support_user_reply(p_token text, p_body text, p_shot text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.nv_support; v text := left(btrim(coalesce(p_body,'')),5000);
begin
  select * into t from public.nv_support where token = p_token and length(p_token) = 64 for update;
  if t.id is null then raise exception 'ticket not found'; end if;
  if length(v) < 2 then raise exception 'message required'; end if;
  if not public.nv_support_shot_ok(nullif(p_shot,'')) then raise exception 'invalid screenshot'; end if;
  if (select count(*) from public.nv_support_msgs where ticket = t.id and by_kind = 'user' and at > now() - interval '1 hour') >= 20 then raise exception 'too many requests'; end if;
  insert into public.nv_support_msgs(ticket,by_kind,by_name,body,shot) values (t.id,'user',t.name,v,nullif(p_shot,''));
  -- a reply reopens a ticket that was answered or solved
  update public.nv_support set updated_at = now(), user_seen_at = now(), status = case when status in ('pending','resolved','closed') then 'open' else status end,
    resolved_at = case when status in ('resolved','closed') then null else resolved_at end where id = t.id;
  return jsonb_build_object('ok', true);
end $$;

-- the platform team
create or replace function public.nv_support_list(p_status text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(x order by x->>'updated_at' desc) from (
    select to_jsonb(s) - 'token' - 'shot' || jsonb_build_object('has_shot', s.shot is not null,
      'client_name', (case when to_regclass('public.nv_clients') is not null and s.client_id is not null then (select c.name from public.nv_clients c where c.id = s.client_id) end),
      'last_by', (select m.by_kind from public.nv_support_msgs m where m.ticket = s.id and m.by_kind in ('user','staff') order by m.at desc limit 1),
      'unread', exists(select 1 from public.nv_support_msgs m where m.ticket = s.id and m.by_kind = 'user' and m.at > coalesce(s.staff_seen_at,'epoch'))) x
    from public.nv_support s where p_status is null or s.status = p_status order by s.updated_at desc limit 1000) q),'[]'::jsonb);
end $$;
create or replace function public.nv_support_get(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  update public.nv_support set staff_seen_at = now() where id = p_id;
  select to_jsonb(s) - 'token' || jsonb_build_object('msgs',(select coalesce(jsonb_agg(to_jsonb(m) order by m.at),'[]'::jsonb) from public.nv_support_msgs m where m.ticket = s.id))
    into r from public.nv_support s where s.id = p_id;
  if r is null then raise exception 'ticket not found'; end if;
  return r;
end $$;
create or replace function public.nv_support_act(p_id uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.nv_support; v_body text := left(btrim(coalesce(p->>'body','')),5000); v_kind text := coalesce(p->>'kind',''); v_st text := nullif(p->>'status','');
  me text := coalesce((select coalesce(nullif(s.name,''),s.email) from public.nv_staff s where s.user_id = auth.uid()),'');
begin
  if not public.nv_plat('support', true) then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into t from public.nv_support where id = p_id for update;
  if t.id is null then raise exception 'ticket not found'; end if;
  if v_st is not null and v_st not in ('open','pending','resolved','closed') then raise exception 'invalid status'; end if;
  if v_body <> '' then
    if v_kind not in ('staff','note') then raise exception 'invalid message kind'; end if;
    insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (t.id,v_kind,me,v_body);
    if v_kind = 'staff' then
      update public.nv_support set first_reply_at = coalesce(first_reply_at, now()) where id = t.id;
      -- an answer waits for the user unless another status was chosen
      if v_st is null and t.status = 'open' then v_st := 'pending'; end if;
    end if;
  end if;
  if p ? 'assignee' then
    update public.nv_support set assignee = nullif(p->>'assignee','')::uuid,
      assignee_name = (select coalesce(nullif(s.name,''),s.email) from public.nv_staff s where s.user_id = nullif(p->>'assignee','')::uuid) where id = t.id;
  end if;
  if p ? 'priority' and p->>'priority' in ('normal','urgent') then update public.nv_support set priority = p->>'priority' where id = t.id; end if;
  if v_st is not null and v_st <> t.status then
    update public.nv_support set status = v_st, resolved_at = case when v_st in ('resolved','closed') then now() else null end where id = t.id;
    insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (t.id,'system',me,
      case v_st when 'pending' then 'بانتظار ردك' when 'resolved' then 'تم الحل' when 'closed' then 'أُغلق الطلب' else 'أُعيد فتح الطلب' end);
  end if;
  update public.nv_support set updated_at = now(), staff_seen_at = now() where id = t.id;
  return jsonb_build_object('ok', true);
end $$;
create or replace function public.nv_support_shot(p_id uuid, p_msg uuid default null) returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_msg is null then return (select shot from public.nv_support where id = p_id); end if;
  return (select shot from public.nv_support_msgs where id = p_msg and ticket = p_id);
end $$;
create or replace function public.nv_support_team() returns jsonb language sql stable security definer set search_path = public as $$
  select case when public.nv_plat('support', false) then coalesce(jsonb_agg(jsonb_build_object('id',s.user_id,'name',coalesce(nullif(s.name,''),s.email)) order by s.email),'[]'::jsonb) else '[]'::jsonb end
  from public.nv_staff s where s.active and (s.platform or s.plat_pages ? 'support') $$;
-- mails (service role, from solvix-mail): a new ticket once to the platform team, each staff answer once to the requester
create or replace function public.nv_support_mail_new(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  update public.nv_support set mail_new_at = now() where id = p_id and mail_new_at is null and created_at > now() - interval '30 minutes'
    returning to_jsonb(nv_support.*) - 'token' - 'shot' into r;
  if r is null then return null; end if;
  return r || jsonb_build_object('to',(select coalesce(jsonb_agg(distinct s.email),'[]'::jsonb) from public.nv_staff s where s.active and (s.platform or s.plat_pages ? 'support')),
    'client_name',(case when to_regclass('public.nv_clients') is not null and (r->>'client_id') is not null then (select c.name from public.nv_clients c where c.id = (r->>'client_id')::uuid) end));
end $$;
create or replace function public.nv_support_mail_replies(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  with u as (update public.nv_support_msgs set mailed_at = now() where ticket = p_id and by_kind = 'staff' and mailed_at is null and at > now() - interval '1 day' returning body, at)
  select jsonb_build_object('ticket',(select to_jsonb(s) - 'shot' from public.nv_support s where s.id = p_id),'msgs',coalesce((select jsonb_agg(jsonb_build_object('body',body,'at',at) order by at) from u),'[]'::jsonb)) into r;
  return r;
end $$;
revoke all on function public.nv_support_new(jsonb), public.nv_support_mine(text[]), public.nv_support_seen(text), public.nv_support_user_reply(text,text,text),
  public.nv_support_list(text), public.nv_support_get(uuid), public.nv_support_act(uuid,jsonb), public.nv_support_shot(uuid,uuid), public.nv_support_team(),
  public.nv_support_mail_new(uuid), public.nv_support_mail_replies(uuid) from public, anon, authenticated;
grant execute on function public.nv_support_new(jsonb), public.nv_support_mine(text[]), public.nv_support_seen(text), public.nv_support_user_reply(text,text,text) to anon, authenticated;
grant execute on function public.nv_support_list(text), public.nv_support_get(uuid), public.nv_support_act(uuid,jsonb), public.nv_support_shot(uuid,uuid), public.nv_support_team() to authenticated;
grant execute on function public.nv_support_mail_new(uuid), public.nv_support_mail_replies(uuid) to service_role;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','070','items',jsonb_build_array(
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
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support'))));
end $$;
notify pgrst, 'reload schema';
commit;


-- ===================== 071_features.sql =====================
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


-- ===================== 072_owner_template.sql =====================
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

