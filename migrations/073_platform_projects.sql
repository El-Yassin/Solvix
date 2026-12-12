-- NV98 — owners (clients) with a code, and the platform's projects registry. Run in EVERY database after 072. Idempotent.
--  Provider (platform) project: nv_clients.code (the owner's code, CL-0001 … given automatically, editable) and nv_client_projects
--  = every project of every owner, created from the platform page «المشاريع» (group «البيع وإنشاء المشاريع»): owner, code, name, kind,
--  status, dates, notes and the project agreement (six items) — then pushed into the owner's own database by client-manager
--  (action project_push; projects_sync reads back the projects made inside the owner's database). No direct client access.
--  Client databases: nv_projects.agreement (the agreement pushed from the platform, shown to the owner's team).
begin;
-- (1) the owner's code
alter table public.nv_clients add column if not exists code text;
do $$ begin
  if not exists(select 1 from pg_constraint where conname='nv_clients_code_chk') then
    alter table public.nv_clients add constraint nv_clients_code_chk check(code is null or code ~ '^[A-Za-z0-9][A-Za-z0-9_-]{1,19}$');
  end if;
end $$;
create unique index if not exists nv_clients_code_uq on public.nv_clients(lower(code)) where code is not null;
create or replace function public.nv_client_next_code() returns text language sql volatile security definer set search_path=public as $$
  select 'CL-'||lpad((coalesce(max(substring(code from '^CL-([0-9]+)$')::int),0)+1)::text,4,'0') from public.nv_clients $$;
revoke all on function public.nv_client_next_code() from public,anon,authenticated;
create or replace function public.nv_client_code_trg() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if new.code is null or btrim(new.code)='' then
    perform pg_advisory_xact_lock(hashtext('nv_client_code'));
    new.code := public.nv_client_next_code();
  else new.code := btrim(new.code);
  end if;
  return new;
end $$;
drop trigger if exists nv_client_code_t on public.nv_clients;
create trigger nv_client_code_t before insert or update of code on public.nv_clients for each row execute function public.nv_client_code_trg();
do $$ declare r record; begin
  for r in select id from public.nv_clients where code is null order by created_at loop
    update public.nv_clients set code=null where id=r.id;
  end loop;
end $$;
create or replace function public.nv_client_set_code(p_client uuid, p_code text) returns text
language plpgsql security definer set search_path=public as $$
declare v text:=btrim(coalesce(p_code,''));
begin
  if not (public.nv_plat('clients', true) and public.nv_plat_cl(p_client)) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v !~ '^[A-Za-z0-9][A-Za-z0-9_-]{1,19}$' then raise exception 'invalid owner code'; end if;
  if exists(select 1 from public.nv_clients where lower(code)=lower(v) and id<>p_client) then raise exception 'owner code in use'; end if;
  update public.nv_clients set code=v, updated_at=now() where id=p_client;
  if not found then raise exception 'invalid client'; end if;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_clients','CODE',p_client::text,jsonb_build_object('code',v));
  return v;
end $$;
revoke all on function public.nv_client_set_code(uuid,text) from public,anon;
grant execute on function public.nv_client_set_code(uuid,text) to authenticated;

-- (2) the projects registry
create table if not exists public.nv_client_projects(
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.nv_clients(id) on delete restrict,
  code text not null check(code ~ '^[A-Za-z0-9][A-Za-z0-9_.-]{0,39}$'),
  name text not null check(length(btrim(name)) between 1 and 160),
  kind text not null default 'baseline' check(kind in ('baseline','validation','reconciliation')),
  status text not null default 'active' check(status in ('active','paused','closed')),
  starts_on date, ends_on date,
  notes text not null default '' check(length(notes)<=4000),
  agreement jsonb not null default '{}'::jsonb,
  remote_id text,
  sync_status text not null default 'pending' check(sync_status in ('pending','ok','error')),
  sync_error text, synced_at timestamptz,
  created_by uuid, created_email text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check(ends_on is null or starts_on is null or ends_on>=starts_on));
create unique index if not exists nv_client_projects_code_uq on public.nv_client_projects(client_id, lower(code));
create unique index if not exists nv_client_projects_remote_uq on public.nv_client_projects(client_id, remote_id) where remote_id is not null;
alter table public.nv_client_projects enable row level security;
revoke all on public.nv_client_projects from public,anon,authenticated;
grant all on public.nv_client_projects to service_role;

-- the agreement: six items, each marked agreed; agreed_at / agreed_by are set only by the server
create or replace function public.nv_cproj_agr_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare k text; s text; o jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' or length(p::text)>30000 then return false; end if;
  for k in select jsonb_object_keys(p) loop
    if k not in ('ok','approver','levels','scope','kind_note','owner','other','agreed_at','agreed_by') then return false; end if;
  end loop;
  if p ? 'ok' then
    if jsonb_typeof(p->'ok') is distinct from 'object' then return false; end if;
    if exists(select 1 from jsonb_each(p->'ok') e where e.key not in ('approver','levels','scope','kind','owner','other') or jsonb_typeof(e.value) is distinct from 'boolean') then return false; end if;
  end if;
  foreach s in array array['approver','levels','scope','owner','other'] loop
    if p ? s then
      o := p->s;
      if jsonb_typeof(o) is distinct from 'object' then return false; end if;
      if exists(select 1 from jsonb_each(o) e where e.key !~ '^[a-z_]{1,20}$' or jsonb_typeof(e.value) not in ('string','number','null') or length(e.value#>>'{}')>3000) then return false; end if;
    end if;
  end loop;
  if p ? 'kind_note' and (jsonb_typeof(p->'kind_note') is distinct from 'string' or length(p->>'kind_note')>3000) then return false; end if;
  return true;
end $$;

create or replace function public.nv_cproj_row(r public.nv_client_projects) returns jsonb language sql stable security definer set search_path=public as $$
  select to_jsonb(r)||jsonb_build_object('client_name',c.name,'client_code',c.code,'client_status',c.status,'client_ready',c.provisioned_at is not null)
  from public.nv_clients c where c.id=r.client_id $$;
revoke all on function public.nv_cproj_row(public.nv_client_projects) from public,anon,authenticated;

create or replace function public.nv_cproj_list() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('clients', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(public.nv_cproj_row(r) order by r.created_at desc) from public.nv_client_projects r where public.nv_plat_cl(r.client_id)),'[]'::jsonb);
end $$;

create or replace function public.nv_cproj_save(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare r public.nv_client_projects; v_id uuid:=nullif(p->>'id','')::uuid; v_client uuid; v_code text:=btrim(coalesce(p->>'code',''));
  v_name text:=btrim(coalesce(p->>'name','')); v_kind text:=coalesce(nullif(p->>'kind',''),'baseline'); v_status text:=coalesce(nullif(p->>'status',''),'active');
  v_s date:=nullif(p->>'starts_on','')::date; v_e date:=nullif(p->>'ends_on','')::date;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid project'; end if;
  if v_id is not null then
    select * into r from public.nv_client_projects where id=v_id for update;
    if r.id is null then raise exception 'project not found'; end if;
    v_client:=r.client_id;
  else v_client:=nullif(p->>'client_id','')::uuid;
  end if;
  if v_client is null or not exists(select 1 from public.nv_clients where id=v_client) then raise exception 'owner required'; end if;
  if not (public.nv_plat('clients', true) and public.nv_plat_cl(v_client)) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_code !~ '^[A-Za-z0-9][A-Za-z0-9_.-]{0,39}$' then raise exception 'invalid project code'; end if;
  if length(v_name) not between 1 and 160 then raise exception 'project name required'; end if;
  if v_kind not in ('baseline','validation','reconciliation') then raise exception 'invalid project kind'; end if;
  if v_status not in ('active','paused','closed') then raise exception 'invalid project status'; end if;
  if v_s is not null and v_e is not null and v_e<v_s then raise exception 'end before start'; end if;
  if exists(select 1 from public.nv_client_projects where client_id=v_client and lower(code)=lower(v_code) and id is distinct from v_id) then raise exception 'project code in use for this owner'; end if;
  if v_id is null then
    insert into public.nv_client_projects(client_id,code,name,kind,status,starts_on,ends_on,notes,created_by,created_email)
    values(v_client,v_code,v_name,v_kind,v_status,v_s,v_e,left(coalesce(p->>'notes',''),4000),auth.uid(),(select email from auth.users where id=auth.uid()))
    returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects','INSERT',r.id::text,jsonb_build_object('client',v_client,'code',v_code,'name',v_name,'kind',v_kind));
  else
    if r.kind<>v_kind and nullif(r.agreement->>'agreed_at','') is not null then raise exception 'agreement approved: kind locked'; end if;
    update public.nv_client_projects set code=v_code,name=v_name,kind=v_kind,status=v_status,starts_on=v_s,ends_on=v_e,
      notes=case when p ? 'notes' then left(coalesce(p->>'notes',''),4000) else notes end,sync_status='pending',updated_at=now()
    where id=v_id returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects','UPDATE',r.id::text,jsonb_build_object('code',v_code,'name',v_name,'kind',v_kind,'status',v_status));
  end if;
  return public.nv_cproj_row(r);
end $$;

create or replace function public.nv_cproj_agreement(p_id uuid, p_agreement jsonb, p_agree boolean default false, p_name text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_client_projects; a jsonb:=coalesce(p_agreement,'{}'::jsonb)-'agreed_at'-'agreed_by'; n int;
begin
  select * into r from public.nv_client_projects where id=p_id for update;
  if r.id is null then raise exception 'project not found'; end if;
  if not (public.nv_plat('clients', true) and public.nv_plat_cl(r.client_id)) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_cproj_agr_ok(a) then raise exception 'invalid agreement'; end if;
  select count(*) into n from jsonb_each(coalesce(a->'ok','{}'::jsonb)) e where e.value='true'::jsonb;
  if coalesce(p_agree,false) then
    if n<6 then raise exception 'agreement incomplete: %', n; end if;
    if length(btrim(coalesce(p_name,'')))<2 then raise exception 'approver name required'; end if;
    a:=a||jsonb_build_object('agreed_at',now(),'agreed_by',left(btrim(p_name),120));
  elsif nullif(r.agreement->>'agreed_at','') is not null and (r.agreement-'agreed_at'-'agreed_by')=a then
    a:=a||jsonb_build_object('agreed_at',r.agreement->'agreed_at','agreed_by',r.agreement->'agreed_by');
  end if;
  update public.nv_client_projects set agreement=a,sync_status='pending',updated_at=now() where id=p_id returning * into r;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects',case when coalesce(p_agree,false) then 'AGREED' else 'AGREEMENT' end,r.id::text,jsonb_build_object('items',n));
  return public.nv_cproj_row(r);
end $$;
revoke all on function public.nv_cproj_list(), public.nv_cproj_save(jsonb), public.nv_cproj_agreement(uuid,jsonb,boolean,text) from public,anon;
grant execute on function public.nv_cproj_list(), public.nv_cproj_save(jsonb), public.nv_cproj_agreement(uuid,jsonb,boolean,text) to authenticated;

-- (3) client databases: the agreement pushed from the platform
alter table public.nv_projects add column if not exists agreement jsonb;
do $$ begin
  if not exists(select 1 from pg_constraint where conname='nv_projects_agreement_chk') then
    alter table public.nv_projects add constraint nv_projects_agreement_chk check(agreement is null or (jsonb_typeof(agreement)='object' and length(agreement::text)<=30000));
  end if;
end $$;
alter table public.nv_projects add column if not exists owner_code text;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','073','items',jsonb_build_array(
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
    jsonb_build_object('m','073','name','المشاريع من المنصة وكود المالك','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='agreement'))));
end $$;
notify pgrst, 'reload schema';
commit;
