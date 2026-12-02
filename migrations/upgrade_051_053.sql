-- Solvix — one upgrade file for migrations 051, 052 and 053 (run once in Supabase → SQL Editor → New query → Run).
-- 051: live monitoring of field supervisors («المتابعة المباشرة»)
-- 052: «حذف الاشتراك وكل بياناته»
-- 053: the public front page — customer requests («طلبات العملاء») and the contact details
-- Safe to run again: every statement is idempotent. Each part runs in its own transaction.

-- ============================================================
-- migrations/051_live_presence.sql
-- ============================================================
-- NV56: live monitoring of the field supervisors («المتابعة المباشرة»).
--  The field app sends a short heartbeat (nv_presence_ping) when the page changes and every 2 minutes while open:
--  the building / floor / room it is on, the page, how many changes wait on the phone, the app version.
--  nv_presence_list() (perm view) returns every active supervisor with his last heartbeat, today's assets and his last asset time.
begin;
create table if not exists public.nv_presence(
  emp_id text primary key references public.nv_employees(id) on delete cascade,
  user_id uuid,
  at timestamptz not null default now(),
  school_id text,
  floor text,
  room text,
  page text,
  pending int not null default 0,
  version text,
  updated_at timestamptz not null default now()
);
alter table public.nv_presence enable row level security;
revoke all on public.nv_presence from public,anon,authenticated;

create or replace function public.nv_presence_ping(p jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare e text:=public.nv_my_emp();
begin
  if e is null then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid presence'; end if;
  insert into public.nv_presence(emp_id,user_id,at,school_id,floor,room,page,pending,version,updated_at)
  values(e,auth.uid(),now(),left(nullif(p->>'school',''),80),left(nullif(p->>'floor',''),60),left(nullif(p->>'room',''),80),left(nullif(p->>'page',''),40),
    greatest(0,least(100000,coalesce(nullif(p->>'pending','')::int,0))),left(nullif(p->>'version',''),20),now())
  on conflict(emp_id) do update set user_id=excluded.user_id,at=now(),school_id=excluded.school_id,floor=excluded.floor,room=excluded.room,page=excluded.page,
    pending=excluded.pending,version=excluded.version,updated_at=now();
end $$;
revoke all on function public.nv_presence_ping(jsonb) from public,anon;
grant execute on function public.nv_presence_ping(jsonb) to authenticated;

create or replace function public.nv_presence_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare today date:=(now() at time zone 'Asia/Riyadh')::date;
begin
  if not public.nv_perm('view') then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('now',now(),'items',coalesce((select jsonb_agg(jsonb_build_object(
      'emp',e.id,'name',e.name,'number',e.number,'login',e.user_id is not null,
      'at',p.at,'school_id',p.school_id,'school',s.name,'floor',p.floor,'room',p.room,'page',p.page,'pending',coalesce(p.pending,0),'version',p.version,
      'today',coalesce(t.n,0),'last_asset',t.last,'last_school',ls.name) order by p.at desc nulls last,e.name)
    from public.nv_employees e
    left join public.nv_presence p on p.emp_id=e.id
    left join public.nv_schools s on s.id=p.school_id
    left join lateral (select count(*) filter (where (c.submitted_at at time zone 'Asia/Riyadh')::date=today and c.type_id is not null) n,max(c.submitted_at) last
      from public.nv_collections c where c.employee_id=e.id) t on true
    left join lateral (select s2.name from public.nv_collections c2 join public.nv_schools s2 on s2.id=c2.school_id where c2.employee_id=e.id and c2.submitted_at is not null order by c2.submitted_at desc limit 1) ls on true
    where coalesce(e.archived,false)=false and (e.user_id is not null or p.emp_id is not null)),'[]'::jsonb));
end $$;
revoke all on function public.nv_presence_list() from public,anon;
grant execute on function public.nv_presence_list() to authenticated;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','051','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/052_project_reset.sql
-- ============================================================
-- NV57: «حذف الاشتراك وكل بياناته» — the system Admin empties this project for a new customer.
-- Deletes every building, asset (with its history, trash, approvals, inventory cycles, rooms, labels), field supervisor and
-- management account (except the system Admins) with their sign-ins, AI usage and login history; resets the subscription
-- (customer, dates, limits, log) and, when p_settings, the customer's own settings (name, logo, e-mail, building form, room templates,
-- label texts and logo). Kept: the asset catalog, room names, conditions, approval paths, platform settings (AI, photo distance), the audit log.
-- The photos in storage are removed by the page afterwards (Supabase refuses SQL deletes in storage), all of them now unreferenced.
-- One transaction: anything that fails rolls everything back.
begin;
create or replace function public.nv_project_reset(p_confirm text,p_settings boolean default true) returns jsonb
language plpgsql security definer set search_path=public,auth as $$
declare s public.nv_subscription; uids uuid[]; n jsonb; seq text; d jsonb;
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
  select * into s from public.nv_subscription where id=1 for update;
  if coalesce(btrim(p_confirm),'')<>coalesce(nullif(btrim(s.customer),''),'حذف') then raise exception 'confirmation does not match'; end if;
  n:=jsonb_build_object('customer',s.customer,
    'schools',(select count(*) from public.nv_schools),
    'assets',(select count(*) from public.nv_collections where type_id is not null),
    'field',(select count(*) from public.nv_employees where not archived),
    'staff',(select count(*) from public.nv_staff where role<>'sysadmin'));
  -- sign-ins to remove: field supervisors and management accounts, never a system Admin (nor the caller)
  select coalesce(array_agg(distinct u),'{}') into uids from (
    select user_id u from public.nv_employees where user_id is not null
    union select user_id from public.nv_staff where role<>'sysadmin') x
  where u is not null and u<>auth.uid() and not exists(select 1 from public.nv_staff a where a.user_id=x.u and a.role='sysadmin');
  perform set_config('solvix.delete_reason','حذف الاشتراك وكل بياناته (مدير النظام)',true);
  -- asset history first, then the assets, then what the delete trigger wrote
  delete from public.nv_approval_events; delete from public.nv_approval_runs;
  delete from public.nv_inventory_observations; delete from public.nv_inventory_events; delete from public.nv_inventory_cycles; delete from public.nv_inventory_plans;
  delete from public.nv_asset_movements; delete from public.nv_asset_splits; delete from public.nv_piece_identity;
  delete from public.nv_collections;
  delete from public.nv_asset_trash; delete from public.nv_log; delete from public.nv_room_done; delete from public.nv_presence;
  delete from public.nv_schools;
  delete from public.nv_employees;
  delete from public.nv_staff where role<>'sysadmin';
  delete from public.nv_login_history where actor=any(uids);
  delete from public.nv_mail_rate; delete from public.nv_reminder_claims;
  delete from public.nv_ai_usage;
  delete from auth.users where id=any(uids);
  -- asset numbers start again at 1
  seq:=pg_get_serial_sequence('public.nv_collections','no');
  if seq is not null then execute format('alter sequence %s restart with 1',seq); end if;
  update public.nv_subscription set customer='',plan='trial',starts_at=null,ends_at=null,grace_days=7,max_schools=null,max_field=null,max_staff=null,max_assets=null,notes='',updated_at=now(),updated_by=auth.uid()::text where id=1;
  delete from public.nv_sub_log;
  insert into public.nv_sub_log(by,action,data) values(auth.uid()::text,'reset',n);
  if coalesce(p_settings,true) then
    select data into d from public.nv_settings where id=1 for update;
    d:=coalesce(d,'{}'::jsonb);
    d:=jsonb_build_object('app_name','Solvix','admin_email','','logo',null,'room_tpl',null)
       ||case when jsonb_typeof(d->'geo')='object' then jsonb_build_object('geo',d->'geo') else '{}'::jsonb end
       ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
       ||case when jsonb_typeof(d->'label')='object' then jsonb_build_object('label',(d->'label')-'logo'-'ar'-'en'-'fmt') else '{}'::jsonb end;
    update public.nv_settings set data=d,updated_at=now() where id=1;
  end if;
  insert into public.nv_audit(actor,table_name,operation,row_id,old_data,new_data) values(auth.uid(),'project','RESET','1',n,jsonb_build_object('settings',coalesce(p_settings,true)));
  return n||jsonb_build_object('ok',true,'logins',coalesce(array_length(uids,1),0));
end $$;
revoke all on function public.nv_project_reset(text,boolean) from public,anon;
grant execute on function public.nv_project_reset(text,boolean) to authenticated;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','052','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/053_leads.sql
-- ============================================================
-- NV58: the public front page of Solvix (for visitors who are not signed in).
--  1) nv_leads + nv_lead_new(p): a visitor's «اطلب عرضاً / تجربة» request, sent with the site's public key (anon), checked and rate limited;
--  2) nv_leads_list / nv_lead_set: the system Admin follows the requests («طلبات العملاء»);
--  3) settings key «contact» {company, phone, whatsapp, email} (nv_settings_save) shown on the front page through nv_public_settings.
begin;
create table if not exists public.nv_leads(
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  name text not null, company text not null default '', phone text not null, email text not null default '', city text not null default '',
  buildings int, assets int, message text not null default '', source text not null default 'site',
  status text not null default 'new' check(status in('new','contacted','won','lost')),
  note text not null default '', handled_by uuid, handled_at timestamptz
);
create index if not exists nv_leads_created on public.nv_leads(created_at desc);
alter table public.nv_leads enable row level security;
revoke all on public.nv_leads from public,anon,authenticated;

create or replace function public.nv_lead_new(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_name text:=btrim(coalesce(p->>'name','')); v_phone text:=regexp_replace(coalesce(p->>'phone',''),'[^0-9+]','','g');
  v_email text:=lower(btrim(coalesce(p->>'email',''))); v_id uuid; b int; a int;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid request'; end if;
  -- a filled honeypot field means a bot: accept silently, store nothing
  if coalesce(p->>'website','')<>'' then return jsonb_build_object('ok',true); end if;
  if length(v_name)<2 or length(v_name)>120 then raise exception 'name required'; end if;
  if length(regexp_replace(v_phone,'[^0-9]','','g')) not between 7 and 16 then raise exception 'phone required'; end if;
  if v_email<>'' and (length(v_email)>160 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'invalid email'; end if;
  if (select count(*) from public.nv_leads where created_at>now()-interval '1 day' and (phone=v_phone or (v_email<>'' and email=v_email)))>=3 then raise exception 'too many requests'; end if;
  if (select count(*) from public.nv_leads where created_at>now()-interval '1 hour')>=60 then raise exception 'busy'; end if;
  b:=case when coalesce(p->>'buildings','') ~ '^\d{1,6}$' then (p->>'buildings')::int end;
  a:=case when coalesce(p->>'assets','') ~ '^\d{1,8}$' then (p->>'assets')::int end;
  insert into public.nv_leads(name,company,phone,email,city,buildings,assets,message,source)
  values(v_name,left(btrim(coalesce(p->>'company','')),160),v_phone,v_email,left(btrim(coalesce(p->>'city','')),80),b,a,left(btrim(coalesce(p->>'message','')),2000),left(coalesce(nullif(p->>'source',''),'site'),40))
  returning id into v_id;
  return jsonb_build_object('ok',true,'id',v_id);
end $$;
revoke all on function public.nv_lead_new(jsonb) from public;
grant execute on function public.nv_lead_new(jsonb) to anon,authenticated;

create or replace function public.nv_leads_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(l) order by l.created_at desc) from (select * from public.nv_leads order by created_at desc limit 1000) l),'[]'::jsonb);
end $$;
revoke all on function public.nv_leads_list() from public,anon;
grant execute on function public.nv_leads_list() to authenticated;

create or replace function public.nv_lead_set(p_id uuid,p_status text,p_note text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
  if p_status not in('new','contacted','won','lost') then raise exception 'invalid status'; end if;
  update public.nv_leads set status=p_status,note=left(coalesce(p_note,''),2000),handled_by=auth.uid(),handled_at=now() where id=p_id;
  if not found then raise exception 'request not found'; end if;
end $$;
revoke all on function public.nv_lead_set(uuid,text,text) from public,anon;
grant execute on function public.nv_lead_set(uuid,text,text) to authenticated;

-- the front page reads the contact details with the public key
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',38,'lifecycle_version',44,'leads',true,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo',
   'contact',case when jsonb_typeof(data->'contact')='object' then data->'contact' else null end)) from public.nv_settings where id=1
$$;
revoke all on function public.nv_public_settings() from public;
grant execute on function public.nv_public_settings() to anon,authenticated;

-- settings key «contact» (sent only once set)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  -- NV58 «contact»: {company, phone, whatsapp, email}
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','053','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;
