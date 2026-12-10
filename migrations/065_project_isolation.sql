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
