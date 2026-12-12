-- NV100 — the approval route of each project. Run in EVERY client database after 074. Idempotent.
--  The stages stay those of the active approval path («مسار الاعتماد»). Per project, each stage gets its owner:
--   path       = the stage's own roles / people (as before)
--   users      = chosen accounts for the whole project
--   leader / supervisor / approver = the person the survey plan (NV99) names for the asset's building
--  With no setting the LAST stage is owned by the plan's approver (falls back to the path when the building has none).
--  The system Admin may always act. Changing an owner takes effect at once for every pending asset (nothing is re-routed).
begin;
create table if not exists public.nv_project_approval(
  project_id text primary key,           -- '' = buildings without a project
  stages jsonb not null default '{}' check(jsonb_typeof(stages)='object'),
  revision int not null default 1, updated_at timestamptz not null default now(), updated_by uuid);
create table if not exists public.nv_project_approval_log(id bigint generated always as identity primary key, at timestamptz not null default now(),
  actor uuid, project_id text not null, stage_id text, action text not null, before_data jsonb, after_data jsonb, reason text not null default '');
do $$declare t text;begin
  foreach t in array array['nv_project_approval','nv_project_approval_log'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on public.%I from public,anon,authenticated',t);
  end loop;
end $$;

create or replace function public.nv_appr_project(p_asset text) returns text language sql stable security definer set search_path=public as $$
  select coalesce(c.project_id,s.project_id,'') from public.nv_collections c left join public.nv_schools s on s.id=c.school_id where c.id=p_asset $$;

-- who owns stage p_idx of p_stages for this asset: {src, users[], from_plan, fallback}
create or replace function public.nv_appr_owner(p_asset text, p_stages jsonb, p_idx int) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare pr text; st jsonb:=p_stages->p_idx; cfg jsonb; src text; u uuid; sch text; L jsonb;
begin
  if st is null then return jsonb_build_object('src','path','users','[]'::jsonb); end if;
  pr:=coalesce(public.nv_appr_project(p_asset),'');
  select stages->(st->>'id') into cfg from public.nv_project_approval where project_id=pr;
  src:=coalesce(cfg->>'src',case when p_idx=jsonb_array_length(p_stages)-1 then 'approver' else 'path' end);
  if src='users' then
    L:=coalesce(cfg->'users','[]');
    if jsonb_array_length(L)>0 then return jsonb_build_object('src','users','users',L); end if;
    return jsonb_build_object('src','path','users','[]'::jsonb,'fallback',true,'want','users');
  end if;
  if src in('leader','supervisor','approver') then
    select school_id into sch from public.nv_collections where id=p_asset;
    select case src when 'leader' then p.leader_id when 'supervisor' then p.supervisor_id else p.approver_id end into u
      from public.nv_survey_plan p where p.school_id=sch and coalesce(p.project_id,'')=pr;
    if u is not null then return jsonb_build_object('src',src,'users',jsonb_build_array(u)); end if;
    return jsonb_build_object('src','path','users','[]'::jsonb,'fallback',true,'want',src);
  end if;
  return jsonb_build_object('src','path','users','[]'::jsonb);
end $$;

create or replace function public.nv_approval_allowed(p_asset text, p_stages jsonb, p_idx int) returns boolean
language plpgsql stable security definer set search_path=public as $$
declare w jsonb;
begin
  if auth.uid() is null then return false; end if;
  if public.nv_is_sys() then return true; end if;
  w:=public.nv_appr_owner(p_asset,p_stages,p_idx);
  if w->>'src'='path' then return coalesce(public.nv_approval_stage_allowed(p_stages->p_idx),false); end if;
  return (w->'users') ? auth.uid()::text and public.nv_sub_ok() and not public.nv_sub_closed()
    and (exists(select 1 from public.nv_staff s where s.user_id=auth.uid() and s.active) or exists(select 1 from public.nv_employees e where e.user_id=auth.uid()));
end $$;
revoke all on function public.nv_appr_project(text), public.nv_appr_owner(text,jsonb,int), public.nv_approval_allowed(text,jsonb,int) from public,anon;
grant execute on function public.nv_approval_allowed(text,jsonb,int) to authenticated;

-- the route of a project, for the page: stages of the active path, each with its owner setting, names, and pending counts
create or replace function public.nv_appr_route_get(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); p public.nv_approval_paths; cfg public.nv_project_approval; out jsonb:='[]'; st jsonb; i int:=0; n int; s jsonb; src text;
  pend int; nofb int; nb int;
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  select * into p from public.nv_approval_paths where active limit 1;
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
  return jsonb_build_object('path',jsonb_build_object('id',p.id,'name',p.name,'version',p.version),'stages',out,'buildings',nb,
    'revision',coalesce(cfg.revision,0),'can',public.nv_perm('settings'),
    'log',coalesce((select jsonb_agg(x) from (select l.at,l.stage_id,l.action,l.before_data,l.after_data,l.reason,coalesce((select s2.name from public.nv_staff s2 where s2.user_id=l.actor),'') actor
      from public.nv_project_approval_log l where l.project_id=pr order by l.id desc limit 50) x),'[]'));
end $$;

-- change one stage's owner for the whole project. p_set: {src, users[]} or null = back to the default
create or replace function public.nv_appr_route_set(p_project text, p_stage text, p_set jsonb, p_revision int, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); cfg public.nv_project_approval; src text; u text; before jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if pr<>'' and not exists(select 1 from public.nv_projects where id=pr) then raise exception 'project not found'; end if;
  if not exists(select 1 from public.nv_approval_paths p, jsonb_array_elements(p.stages) s where p.active and s->>'id'=p_stage) then raise exception 'stage not found'; end if;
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

-- replace one person by another in a plan role across every building of the project (leader / supervisor / approver)
create or replace function public.nv_survey_role_swap(p_project text, p_role text, p_from uuid, p_to uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=nullif(p_project,''); n int;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if p_role not in('leader','supervisor','approver') then raise exception 'invalid role'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if p_to is null or p_to=p_from or not public.nv_survey_user_ok(p_to) then raise exception 'unknown account'; end if;
  execute format('update public.nv_survey_plan set %I=$1,revision=revision+1,updated_at=now(),updated_by=auth.uid() where project_id is not distinct from $2 and (%I=$3 or ($3 is null and %I is null)) and public.nv_sch_in(school_id)',p_role||'_id',p_role||'_id',p_role||'_id')
    using p_to,pr,p_from;
  get diagnostics n=row_count;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),'role_swap',pr,jsonb_build_object('role',p_role,'from',p_from,'to',p_to,'n',n,'reason',p_reason));
  return jsonb_build_object('changed',n);
end $$;

-- for the approvals page: every project's stage owners + the plan roles per building (to decide «المسند إليّ» on the device)
create or replace function public.nv_appr_routes() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_member()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('cfg',coalesce((select jsonb_object_agg(project_id,stages) from public.nv_project_approval),'{}'),
    'plan',coalesce((select jsonb_agg(jsonb_build_object('p',coalesce(project_id,''),'s',school_id,'leader',leader_id,'supervisor',supervisor_id,'approver',approver_id)) from public.nv_survey_plan),'[]'),
    'names',coalesce((select jsonb_object_agg(id,name) from (select s.user_id::text id,s.name from public.nv_staff s union select e.user_id::text,e.name from public.nv_employees e where e.user_id is not null) x),'{}'));
end $$;
revoke all on function public.nv_appr_route_get(text), public.nv_appr_route_set(text,text,jsonb,int,text), public.nv_survey_role_swap(text,text,uuid,uuid,text), public.nv_appr_routes() from public,anon;
grant execute on function public.nv_appr_route_get(text), public.nv_appr_route_set(text,text,jsonb,int,text), public.nv_survey_role_swap(text,text,uuid,uuid,text), public.nv_appr_routes() to authenticated;

-- the decision and «مهامي» follow the project's stage owner
create or replace function public.nv_approval_act(p_asset text,p_revision bigint,p_action text,p_note text default '',p_request uuid default gen_random_uuid())
returns jsonb language plpgsql security definer set search_path=public as $$
declare c public.nv_collections; r public.nv_approval_runs; p public.nv_approval_paths; who text; final_stage boolean;
begin
  select * into c from public.nv_collections where id=p_asset for update;
 if c.id is null then raise exception 'asset not found';end if;
 select * into r from public.nv_approval_runs where asset_id=p_asset for update;
 if r.asset_id is null then raise exception 'inventory has not been submitted';end if;
 if exists(select 1 from public.nv_approval_events where request_id=p_request and asset_id=p_asset and actor=auth.uid()) then return to_jsonb(r);end if;
 if r.revision is distinct from p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest approval state';end if;
 select * into p from public.nv_approval_paths where id=r.path_id;
 if r.status<>'pending' then raise exception 'inventory is not waiting for approval';end if;
 if not coalesce(public.nv_approval_allowed(p_asset,p.stages,r.stage_index),false) then raise exception 'this stage is assigned to another approver' using errcode='42501';end if;
 if p_action not in('approve','return') or p_action is null then raise exception 'invalid approval action';end if;
 if length(coalesce(p_note,''))>2000 or (p_action='return' and length(trim(coalesce(p_note,'')))=0) then raise exception 'return reason is required (maximum 2000 characters)';end if;
 final_stage:=r.stage_index+1>=jsonb_array_length(p.stages);
 if p_action='approve' and final_stage then
  if coalesce((p.requirements->>'photos')::boolean,false) and (not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=case when c.exc_kind='access' then c.exc_photo else c.asset_image end||'.jpg')) then raise exception 'required asset photos are missing';end if;
  if coalesce((p.requirements->>'serial')::boolean,false) and lower(trim(coalesce(c.serial,''))) in('','n/a','na','none','unknown','غير متوفر','لا يوجد','بدون') then raise exception 'serial number required';end if;
  if coalesce((p.requirements->>'review')::boolean,false) and c.review_status is distinct from 'ok' then raise exception 'photo review must be completed';end if;
 end if;
 who:=coalesce((select email from public.nv_staff where user_id=auth.uid()),(select coalesce(nullif(email,''),name) from public.nv_employees where user_id=auth.uid()),'admin');
 insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision,request_id)
 values(p_asset,auth.uid(),who,p_action,r.path_id,r.stage_index,trim(coalesce(p_note,'')),r.revision+1,p_request);
 update public.nv_approval_runs set
  status=case when p_action='return' then 'returned' when final_stage then 'approved' else 'pending' end,
  stage_index=case when p_action='approve' and not final_stage then stage_index+1 else stage_index end,
  last_note=trim(coalesce(p_note,'')),revision=revision+1,updated_at=now() where asset_id=p_asset returning * into r;
 return to_jsonb(r);
end $$;
revoke all on function public.nv_approval_act(text,bigint,text,text,uuid) from public,anon;
grant execute on function public.nv_approval_act(text,bigint,text,text,uuid) to authenticated;
create or replace function public.nv_my_tasks(p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare result jsonb;begin
 if not public.nv_member() then raise exception 'not permitted' using errcode='42501';end if;
 if p_offset<0 or p_offset is null then raise exception 'invalid offset';end if;
 with tasks as (
 select 'approval:'||c.id as id,'approval'::text as kind,c.id as asset_id,c.no,c.serial,c.school_id,r.updated_at as at,
 coalesce(p.stages->r.stage_index->>'name','') as note
 from public.nv_approval_runs r join public.nv_approval_paths p on p.id=r.path_id join public.nv_collections c on c.id=r.asset_id
 where r.status='pending' and public.nv_approval_allowed(c.id,p.stages,r.stage_index)
 union all
 select 'returned:'||c.id,'returned',c.id,c.no,c.serial,c.school_id,r.updated_at,r.last_note
 from public.nv_approval_runs r join public.nv_approval_paths p on p.id=r.path_id join public.nv_collections c on c.id=r.asset_id
 where r.status='returned' and (c.employee_id=public.nv_my_emp() or public.nv_approval_allowed(c.id,p.stages,r.stage_index))
 union all
 select 'photo:'||c.id,'photo',c.id,c.no,c.serial,c.school_id,coalesce(c.reviewed_at,c.updated_at,c.created_at),c.review_note
 from public.nv_collections c where c.review_status='returned' and (c.employee_id=public.nv_my_emp() or public.nv_perm('review'))
 ), page as (select * from tasks order by at desc nulls last,id offset p_offset limit 50)
 select jsonb_build_object('total',(select count(*) from tasks),'approval',(select count(*) from tasks where kind='approval'),
 'returned',(select count(*) from tasks where kind in('returned','photo')),
 'items',coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc nulls last,x.id) from page x),'[]'::jsonb)) into result;
 return result;
end $$;
revoke all on function public.nv_my_tasks(int) from public,anon;
grant execute on function public.nv_my_tasks(int) to authenticated;
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','075','items',jsonb_build_array(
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
    jsonb_build_object('m','075','name','مسار الاعتماد لكل مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_approval'))));
end $$;
notify pgrst, 'reload schema';
commit;
