-- NV102 — a building may have its own person for an approval block (stage). Run in EVERY client database after 076. Idempotent.
--  nv_building_approval (project × building × stage id → accounts) wins over the project's rule for that building only.
begin;
create table if not exists public.nv_building_approval(project_id text not null default '', school_id text not null references public.nv_schools(id) on delete cascade,
  stage_id text not null, users uuid[] not null check(cardinality(users) between 1 and 20), updated_at timestamptz not null default now(), updated_by uuid,
  primary key(project_id,school_id,stage_id));
alter table public.nv_building_approval enable row level security;
revoke all on public.nv_building_approval from public,anon,authenticated;

-- set / clear the person of one block for one building (perm edit, like the survey plan). p_users empty or null = back to the project rule
create or replace function public.nv_bld_appr_set(p_project text, p_school text, p_stage text, p_users uuid[], p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); u uuid; before uuid[];
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if not exists(select 1 from public.nv_schools where id=p_school) or not public.nv_sch_in(p_school) then raise exception 'building not found'; end if;
  if not exists(select 1 from public.nv_approval_paths p, jsonb_array_elements(p.stages) s where p.id=public.nv_appr_path_of(pr) and s->>'id'=p_stage) then raise exception 'stage not found'; end if;
  if cardinality(coalesce(p_users,'{}'))>20 then raise exception 'choose 1 to 20 people'; end if;
  foreach u in array coalesce(p_users,'{}') loop
    if not (exists(select 1 from public.nv_staff t where t.user_id=u and t.active) or exists(select 1 from public.nv_employees e where e.user_id=u)) then raise exception 'unknown account'; end if;
  end loop;
  select users into before from public.nv_building_approval where project_id=pr and school_id=p_school and stage_id=p_stage;
  if cardinality(coalesce(p_users,'{}'))=0 then delete from public.nv_building_approval where project_id=pr and school_id=p_school and stage_id=p_stage;
  else insert into public.nv_building_approval(project_id,school_id,stage_id,users,updated_by) values(pr,p_school,p_stage,p_users,auth.uid())
    on conflict(project_id,school_id,stage_id) do update set users=excluded.users,updated_at=now(),updated_by=auth.uid(); end if;
  insert into public.nv_project_approval_log(actor,project_id,stage_id,action,before_data,after_data,reason)
    values(auth.uid(),pr,p_stage,'building',jsonb_build_object('school',p_school,'users',to_jsonb(before)),jsonb_build_object('school',p_school,'users',to_jsonb(nullif(p_users,'{}'))),trim(p_reason));
  return jsonb_build_object('ok',true);
end $$;
create or replace function public.nv_bld_appr_list(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('school',b.school_id,'stage',b.stage_id,'users',to_jsonb(b.users))) from public.nv_building_approval b
    where b.project_id=coalesce(p_project,'') and public.nv_sch_in(b.school_id)),'[]');
end $$;
revoke all on function public.nv_bld_appr_set(text,text,text,uuid[],text), public.nv_bld_appr_list(text) from public,anon;
grant execute on function public.nv_bld_appr_set(text,text,text,uuid[],text), public.nv_bld_appr_list(text) to authenticated;

create or replace function public.nv_appr_owner(p_asset text, p_stages jsonb, p_idx int) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare pr text; st jsonb:=p_stages->p_idx; cfg jsonb; src text; u uuid; sch text; L jsonb; bu uuid[];
begin
  if st is null then return jsonb_build_object('src','path','users','[]'::jsonb); end if;
  pr:=coalesce(public.nv_appr_project(p_asset),'');
  select stages->(st->>'id') into cfg from public.nv_project_approval where project_id=pr;
  select b.users into bu from public.nv_building_approval b join public.nv_collections c on c.school_id=b.school_id where c.id=p_asset and b.project_id=pr and b.stage_id=st->>'id';
  if bu is not null then return jsonb_build_object('src','building','users',to_jsonb(bu)); end if;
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
create or replace function public.nv_appr_routes() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_member()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('cfg',coalesce((select jsonb_object_agg(project_id,stages) from public.nv_project_approval),'{}'),
    'plan',coalesce((select jsonb_agg(jsonb_build_object('p',coalesce(project_id,''),'s',school_id,'leader',leader_id,'supervisor',supervisor_id,'approver',approver_id)) from public.nv_survey_plan),'[]'),
    'bld',coalesce((select jsonb_agg(jsonb_build_object('p',project_id,'s',school_id,'st',stage_id,'users',to_jsonb(users))) from public.nv_building_approval),'[]'),
    'names',coalesce((select jsonb_object_agg(id,name) from (select s.user_id::text id,s.name from public.nv_staff s union select e.user_id::text,e.name from public.nv_employees e where e.user_id is not null) x),'{}'));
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
      'src',src,'set',coalesce(cfg.stages ? (st->>'id'),false),'users',coalesce(s->'users','[]'),'pending',pend,'missing',nofb,'bld',(select count(*) from public.nv_building_approval b where b.project_id=pr and b.stage_id=st->>'id'),
      'people',case when src in('leader','supervisor','approver') then coalesce((select jsonb_agg(distinct x.u) from (select case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end u
        from public.nv_survey_plan q where coalesce(q.project_id,'')=pr) x where x.u is not null),'[]') else '[]' end);
    i:=i+1;
  end loop;
  return jsonb_build_object('own',p.project_id is not null,'path',jsonb_build_object('id',p.id,'name',p.name,'version',p.version),'stages',out,'buildings',nb,
    'revision',coalesce(cfg.revision,0),'can',public.nv_perm('settings'),'general',(select jsonb_build_object('id',g.id,'name',g.name,'stages',g.stages) from public.nv_approval_paths g where g.active and g.project_id is null),
    'log',coalesce((select jsonb_agg(x) from (select l.at,l.stage_id,l.action,l.before_data,l.after_data,l.reason,coalesce((select s2.name from public.nv_staff s2 where s2.user_id=l.actor),'') actor
      from public.nv_project_approval_log l where l.project_id=pr order by l.id desc limit 50) x),'[]'));
end $$;
-- a project leaving the general path: waiting assets whose stage is not in the new blocks start at the first block (not the last)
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
  moved:=public.nv_appr_migrate(p_project,p.id,base.project_id is null,p_reason);  -- from the general path: no matching stage → first block
  insert into public.nv_project_approval_log(actor,project_id,action,before_data,after_data,reason)
    values(auth.uid(),p_project,'path',(select jsonb_agg(v->>'name') from jsonb_array_elements(base.stages) v),(select jsonb_agg(v->>'name') from jsonb_array_elements(clean) v),trim(p_reason));
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PROJECT_PATH',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',moved));
  return jsonb_build_object('path_id',p.id,'version',p.version,'moved',moved);
end $$;
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','077','items',jsonb_build_array(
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
    jsonb_build_object('m','076','name','مراحل اعتماد خاصة بكل مشروع','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_approval_paths' and column_name='project_id')),
    jsonb_build_object('m','077','name','مسؤول خاص لكل مبنى في مراحل الاعتماد','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_building_approval'))));
end $$;
notify pgrst, 'reload schema';
commit;
