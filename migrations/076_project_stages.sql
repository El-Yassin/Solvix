-- NV101 — each project may have its own approval stages (+ add / − remove), built on the general path. Run in EVERY client database after 075. Idempotent.
--  nv_approval_paths.project_id: null = the general path (unchanged page «مسار الاعتماد»), else the project's own versions; one active per project.
--  New assets of a project start on the project's active path, else the general one. Changing the stages keeps every waiting asset
--  where it is: same stage (by id) → same stage; a removed stage → the next stage that still exists, else the new last stage.
begin;
alter table public.nv_approval_paths add column if not exists project_id text;
drop index if exists public.nv_approval_one_active;
create unique index if not exists nv_approval_one_active2 on public.nv_approval_paths(coalesce(project_id,'')) where active;

create or replace function public.nv_appr_path_of(p_project text) returns uuid language sql stable security definer set search_path=public as $$
  select coalesce((select id from public.nv_approval_paths where active and project_id=nullif(p_project,'') limit 1),(select id from public.nv_approval_paths where active and project_id is null limit 1)) $$;
revoke all on function public.nv_appr_path_of(text) from public,anon,authenticated;

-- move the waiting / returned runs of a project from whatever path they are on to p_to, keeping their place (see header)
create or replace function public.nv_appr_migrate(p_project text, p_to uuid, p_first boolean, p_reason text) returns int
language plpgsql security definer set search_path=public as $$
declare c record; r public.nv_approval_runs; old jsonb; nw jsonb; sid text; k int; i int; n int:=0; newi int;
begin
  select stages into nw from public.nv_approval_paths where id=p_to;
  for c in select a.id from public.nv_collections a join public.nv_approval_runs w on w.asset_id=a.id left join public.nv_schools s on s.id=a.school_id
      where w.status<>'approved' and w.path_id<>p_to and coalesce(a.project_id,s.project_id,'')=coalesce(p_project,'') order by a.id loop
    perform 1 from public.nv_collections where id=c.id for update;
    select * into r from public.nv_approval_runs where asset_id=c.id for update;
    select stages into old from public.nv_approval_paths where id=r.path_id;
    newi:=null;
    for k in r.stage_index..jsonb_array_length(old)-1 loop
      sid:=old->k->>'id';
      select (x.o-1)::int into i from jsonb_array_elements(nw) with ordinality x(v,o) where x.v->>'id'=sid;
      if i is not null then newi:=i; exit; end if;
    end loop;
    if newi is null then newi:=case when p_first then 0 else jsonb_array_length(nw)-1 end; end if;
    update public.nv_approval_runs set path_id=p_to,stage_index=newi,revision=revision+1,updated_at=now() where asset_id=c.id returning * into r;
    insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
      values(r.asset_id,auth.uid(),coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin'),'rerouted',p_to,newi,trim(coalesce(p_reason,'')),r.revision);
    n:=n+1;
  end loop;
  return n;
end $$;
revoke all on function public.nv_appr_migrate(text,uuid,boolean,text) from public,anon,authenticated;

-- the project's stages. p_stages: [{id, name, roles[], users[], owner?:{src, users[]}}] (1 to 8). p_base = the path the editor started from.
create or replace function public.nv_project_path_set(p_project text, p_stages jsonb, p_reason text, p_base uuid default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare cur uuid; base public.nv_approval_paths; p public.nv_approval_paths; s jsonb; x text; o jsonb; cfg jsonb:='{}'; oldcfg jsonb; moved int; v_code text; clean jsonb:='[]';
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if coalesce(p_project,'')='' then raise exception 'choose a project'; end if;
  select pj.code into v_code from public.nv_projects pj where pj.id=p_project; if v_code is null then raise exception 'project not found'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if jsonb_typeof(p_stages) is distinct from 'array' or jsonb_array_length(p_stages) not between 1 and 8 then raise exception 'approval path needs 1 to 8 stages'; end if;
  if (select count(distinct value->>'id') from jsonb_array_elements(p_stages))<>jsonb_array_length(p_stages) then raise exception 'duplicate stage identifiers'; end if;
  perform 1 from public.nv_settings where id=1 for update;
  cur:=public.nv_appr_path_of(p_project);
  if p_base is not null and p_base<>cur then raise exception 'APPROVAL_CONFLICT: reload the latest route'; end if;
  select * into base from public.nv_approval_paths where id=cur;
  select stages into oldcfg from public.nv_project_approval where project_id=p_project; oldcfg:=coalesce(oldcfg,'{}');
  for s in select * from jsonb_array_elements(p_stages) loop
    if jsonb_typeof(s) is distinct from 'object' or length(trim(coalesce(s->>'name',''))) not between 1 and 120 or length(coalesce(s->>'id','')) not between 1 and 80 then raise exception 'invalid stage'; end if;
    if jsonb_typeof(coalesce(s->'roles','[]'))<>'array' or jsonb_typeof(coalesce(s->'users','[]'))<>'array' then raise exception 'invalid stage assignees'; end if;
    for x in select jsonb_array_elements_text(coalesce(s->'roles','[]')) loop if x not in('sysadmin','owner','manager','coordinator','reader','supervisor','auditor','leader') then raise exception 'invalid stage role'; end if; end loop;
    for x in select jsonb_array_elements_text(coalesce(s->'users','[]')) loop if not exists(select 1 from public.nv_staff where user_id::text=x and active) then raise exception 'stage user is not active'; end if; end loop;
    o:=case when s ? 'owner' then s->'owner' else oldcfg->(s->>'id') end;
    if o is not null and jsonb_typeof(o)='object' then
      if coalesce(o->>'src','') not in('path','users','leader','supervisor','approver') then raise exception 'invalid source'; end if;
      if o->>'src'='users' then
        if jsonb_typeof(o->'users')<>'array' or jsonb_array_length(o->'users') not between 1 and 20 then raise exception 'choose 1 to 20 people'; end if;
        for x in select jsonb_array_elements_text(o->'users') loop
          if not (exists(select 1 from public.nv_staff t where t.user_id::text=x and t.active) or exists(select 1 from public.nv_employees e where e.user_id::text=x)) then raise exception 'unknown account'; end if;
        end loop;
        o:=jsonb_build_object('src','users','users',o->'users');
      else o:=jsonb_build_object('src',o->>'src'); end if;
      if o->>'src'<>'path' then cfg:=cfg||jsonb_build_object(s->>'id',o); end if;
    end if;
    -- a stage that follows the path needs a role or a person (plan roles fall back to the path, so the last stage too)
    if jsonb_array_length(coalesce(s->'roles','[]'))+jsonb_array_length(coalesce(s->'users','[]'))=0 and (o is null or o->>'src' in('path','leader','supervisor','approver')) then
      raise exception 'stage requires an owner: %', s->>'name'; end if;
    clean:=clean||jsonb_build_object('id',s->>'id','name',trim(s->>'name'),'roles',coalesce(s->'roles','[]'),'users',coalesce(s->'users','[]'));
  end loop;
  update public.nv_approval_paths set active=false where active and project_id=p_project;
  insert into public.nv_approval_paths(name,stages,requirements,active,created_by,project_id)
    values('مسار المشروع '||v_code,clean,coalesce(base.requirements,'{}'),true,auth.uid(),p_project) returning * into p;
  insert into public.nv_project_approval(project_id,stages) values(p_project,cfg)
    on conflict(project_id) do update set stages=excluded.stages,revision=nv_project_approval.revision+1,updated_at=now(),updated_by=auth.uid();
  moved:=public.nv_appr_migrate(p_project,p.id,false,p_reason);
  insert into public.nv_project_approval_log(actor,project_id,action,before_data,after_data,reason)
    values(auth.uid(),p_project,'path',(select jsonb_agg(v->>'name') from jsonb_array_elements(base.stages) v),(select jsonb_agg(v->>'name') from jsonb_array_elements(clean) v),trim(p_reason));
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PROJECT_PATH',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',moved));
  return jsonb_build_object('path_id',p.id,'version',p.version,'moved',moved);
end $$;

-- back to the general path: waiting assets start at its first stage unless the same stage id exists there
create or replace function public.nv_project_path_reset(p_project text, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare g uuid; moved int; had public.nv_approval_paths;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  select * into had from public.nv_approval_paths where active and project_id=p_project;
  if had.id is null then return jsonb_build_object('moved',0); end if;
  perform 1 from public.nv_settings where id=1 for update;
  update public.nv_approval_paths set active=false where id=had.id;
  select id into g from public.nv_approval_paths where active and project_id is null;
  moved:=public.nv_appr_migrate(p_project,g,true,p_reason);
  insert into public.nv_project_approval_log(actor,project_id,action,before_data,after_data,reason)
    values(auth.uid(),p_project,'path_reset',(select jsonb_agg(v->>'name') from jsonb_array_elements(had.stages) v),null,trim(p_reason));
  return jsonb_build_object('moved',moved);
end $$;

-- every project's stages in one call (projects page, survey page strip)
create or replace function public.nv_appr_route_summary() returns jsonb language plpgsql stable security definer set search_path=public as $$
declare out jsonb:='{}'; pr record; pid uuid; st jsonb; cfg jsonb; n int; i int; arr jsonb;
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  for pr in select id from public.nv_projects union all select '' loop
    pid:=public.nv_appr_path_of(pr.id); select stages into st from public.nv_approval_paths where id=pid;
    select stages into cfg from public.nv_project_approval where project_id=pr.id; cfg:=coalesce(cfg,'{}');
    n:=jsonb_array_length(coalesce(st,'[]')); arr:='[]';
    for i in 0..n-1 loop arr:=arr||jsonb_build_object('name',st->i->>'name','src',coalesce(cfg->(st->i->>'id')->>'src',case when i=n-1 then 'approver' else 'path' end)); end loop;
    out:=out||jsonb_build_object(pr.id,jsonb_build_object('own',exists(select 1 from public.nv_approval_paths where active and project_id=nullif(pr.id,'')),'stages',arr));
  end loop;
  return out;
end $$;
revoke all on function public.nv_project_path_set(text,jsonb,text,uuid), public.nv_project_path_reset(text,text), public.nv_appr_route_summary() from public,anon;
grant execute on function public.nv_project_path_set(text,jsonb,text,uuid), public.nv_project_path_reset(text,text), public.nv_appr_route_summary() to authenticated;
-- the general path editor leaves project paths alone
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
 update public.nv_approval_paths set active=false where active and project_id is null;
 insert into public.nv_approval_paths(name,stages,requirements,active,created_by)
 values(trim(p_name),p_stages,p_requirements,true,auth.uid()) returning * into p;
 if p_migrate then
  -- Use the same asset -> run lock order as edit and decision operations.
  for c in select a.id from public.nv_collections a join public.nv_approval_runs w on w.asset_id=a.id join public.nv_approval_paths q on q.id=w.path_id where w.status<>'approved' and q.project_id is null order by a.id loop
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
-- a new asset starts on its project's path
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
  pid:=public.nv_appr_path_of(coalesce(new.project_id,(select s.project_id from public.nv_schools s where s.id=new.school_id),''));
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
create or replace function public.nv_appr_route_get(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); p public.nv_approval_paths; cfg public.nv_project_approval; out jsonb:='[]'; st jsonb; i int:=0; n int; s jsonb; src text;
  pend int; nofb int; nb int;
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  select * into p from public.nv_approval_paths where id=public.nv_appr_path_of(pr);
  select * into cfg from public.nv_project_approval where project_id=pr;
  if p.id is null then return jsonb_build_object('stages','[]'::jsonb); end if;
  n:=jsonb_array_length(p.stages);
  select count(*) into nb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) or exists(select 1 from public.nv_project_buildings l where l.school_id=b.id and l.project_id=nullif(pr,''));
  for st in select * from jsonb_array_elements(p.stages) loop
    s:=coalesce(cfg.stages->(st->>'id'),'{}');
    src:=coalesce(s->>'src',case when i=n-1 then 'approver' else 'path' end);
    select count(*) into pend from public.nv_approval_runs r join public.nv_collections c on c.id=r.asset_id
      where r.status='pending' and r.path_id=p.id and r.stage_index=i and coalesce(c.project_id,(select project_id from public.nv_schools where id=c.school_id),'')=pr;
    nofb:=null;
    if src in('leader','supervisor','approver') then
      select count(*) into nofb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) and not exists(select 1 from public.nv_survey_plan q
        where q.school_id=b.id and coalesce(q.project_id,'')=pr and case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end is not null);
    end if;
    out:=out||jsonb_build_object('idx',i,'id',st->>'id','name',st->>'name','roles',coalesce(st->'roles','[]'),'path_users',coalesce(st->'users','[]'),
      'src',src,'set',coalesce(cfg.stages ? (st->>'id'),false),'users',coalesce(s->'users','[]'),'pending',pend,'missing',nofb,
      'people',case when src in('leader','supervisor','approver') then coalesce((select jsonb_agg(distinct x.u) from (select case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end u
        from public.nv_survey_plan q where coalesce(q.project_id,'')=pr) x where x.u is not null),'[]') else '[]' end);
    i:=i+1;
  end loop;
  return jsonb_build_object('own',p.project_id is not null,'path',jsonb_build_object('id',p.id,'name',p.name,'version',p.version),'stages',out,'buildings',nb,
    'revision',coalesce(cfg.revision,0),'can',public.nv_perm('settings'),'general',(select jsonb_build_object('id',g.id,'name',g.name,'stages',g.stages) from public.nv_approval_paths g where g.active and g.project_id is null),
    'log',coalesce((select jsonb_agg(x) from (select l.at,l.stage_id,l.action,l.before_data,l.after_data,l.reason,coalesce((select s2.name from public.nv_staff s2 where s2.user_id=l.actor),'') actor
      from public.nv_project_approval_log l where l.project_id=pr order by l.id desc limit 50) x),'[]'));
end $$;
create or replace function public.nv_appr_route_set(p_project text, p_stage text, p_set jsonb, p_revision int, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); cfg public.nv_project_approval; src text; u text; before jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if pr<>'' and not exists(select 1 from public.nv_projects where id=pr) then raise exception 'project not found'; end if;
  if not exists(select 1 from public.nv_approval_paths p, jsonb_array_elements(p.stages) s where p.id=public.nv_appr_path_of(pr) and s->>'id'=p_stage) then raise exception 'stage not found'; end if;
  if p_set is not null then
    src:=p_set->>'src';
    if src is null or src not in('path','users','leader','supervisor','approver') then raise exception 'invalid source'; end if;
    if src='users' then
      if jsonb_typeof(p_set->'users')<>'array' or jsonb_array_length(p_set->'users')=0 or jsonb_array_length(p_set->'users')>20 then raise exception 'choose 1 to 20 people'; end if;
      for u in select jsonb_array_elements_text(p_set->'users') loop
        if not (exists(select 1 from public.nv_staff s where s.user_id::text=u and s.active) or exists(select 1 from public.nv_employees e where e.user_id::text=u)) then raise exception 'unknown account'; end if;
      end loop;
      p_set:=jsonb_build_object('src','users','users',p_set->'users');
    else p_set:=jsonb_build_object('src',src); end if;
  end if;
  insert into public.nv_project_approval(project_id) values(pr) on conflict do nothing;
  select * into cfg from public.nv_project_approval where project_id=pr for update;
  if p_revision is not null and p_revision<>0 and cfg.revision<>p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest route'; end if;
  before:=cfg.stages->p_stage;
  update public.nv_project_approval set stages=case when p_set is null then stages-p_stage else jsonb_set(stages,array[p_stage],p_set) end,
    revision=revision+1,updated_at=now(),updated_by=auth.uid() where project_id=pr returning * into cfg;
  insert into public.nv_project_approval_log(actor,project_id,stage_id,action,before_data,after_data,reason) values(auth.uid(),pr,p_stage,case when p_set is null then 'reset' else 'set' end,before,p_set,trim(p_reason));
  return jsonb_build_object('revision',cfg.revision);
end $$;
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','076','items',jsonb_build_array(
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
    jsonb_build_object('m','074','name','خطة الحصر وفرق المباني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_survey_plan')),
    jsonb_build_object('m','075','name','مسار الاعتماد لكل مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_approval')),
    jsonb_build_object('m','076','name','مراحل اعتماد خاصة بكل مشروع','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_approval_paths' and column_name='project_id'))));
end $$;
notify pgrst, 'reload schema';
commit;
