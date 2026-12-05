-- Solvix — one upgrade file for migrations 054 and 055, in this order (Supabase → SQL Editor → New query → Run).
-- 054: upload-error alerts, customer-request e-mail, weekly report.
-- 055: «مطابقة الحصر الميداني مع سجل الأصول» (run again after 054 so the database status card knows both).
-- Safe to run again: every statement is idempotent. Each part runs in its own transaction.

-- ============================================================
-- migrations/054_alerts_reports.sql
-- ============================================================
-- NV65: alerts and reports.
--  1) upload errors in live monitoring: the field app sends the last upload error with its heartbeat (nv_presence.err / err_since),
--     «المتابعة المباشرة» lists every supervisor whose phone cannot upload and why;
--  2) a mail for every new customer request: nv_lead_mail_claim(id) (service role only, used by the solvix-mail function) hands out
--     a request at most once, within 30 minutes of its creation, with the recipients (system Admins + the contact e-mail of the settings);
--  3) the weekly progress report by e-mail: settings key «report» {weekly, day 0–6 (0 = Sunday), to}; nv_weekly_report() builds the
--     numbers, nv_weekly_due() says whether this week's report is due, nv_report_claim / nv_report_mark send it once (service role only).
begin;
-- (1)
alter table public.nv_presence add column if not exists err text;
alter table public.nv_presence add column if not exists err_since timestamptz;
create or replace function public.nv_presence_ping(p jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare e text:=public.nv_my_emp(); v_err text;
begin
  if e is null then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid presence'; end if;
  v_err:=left(nullif(btrim(coalesce(p->>'err','')),''),300);
  insert into public.nv_presence(emp_id,user_id,at,school_id,floor,room,page,pending,version,err,err_since,updated_at)
  values(e,auth.uid(),now(),left(nullif(p->>'school',''),80),left(nullif(p->>'floor',''),60),left(nullif(p->>'room',''),80),left(nullif(p->>'page',''),40),
    greatest(0,least(100000,coalesce(nullif(p->>'pending','')::int,0))),left(nullif(p->>'version',''),20),v_err,case when v_err is null then null else now() end,now())
  on conflict(emp_id) do update set user_id=excluded.user_id,at=now(),school_id=excluded.school_id,floor=excluded.floor,room=excluded.room,page=excluded.page,
    pending=excluded.pending,version=excluded.version,err=excluded.err,
    err_since=case when excluded.err is null then null when nv_presence.err is null then now() else coalesce(nv_presence.err_since,now()) end,updated_at=now();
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
      'err',p.err,'err_since',p.err_since,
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

-- (2)
alter table public.nv_leads add column if not exists mailed_at timestamptz;
create or replace function public.nv_lead_mail_claim(p_id uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_leads; d jsonb; rc jsonb;
begin
  update public.nv_leads set mailed_at=now() where id=p_id and mailed_at is null and created_at>now()-interval '30 minutes' returning * into r;
  if r.id is null then return null; end if;
  select data into d from public.nv_settings where id=1;
  select coalesce(jsonb_agg(distinct x),'[]'::jsonb) into rc from (
    select lower(email) x from public.nv_staff where active and role='sysadmin' and coalesce(email,'')<>''
    union select lower(btrim(d->'contact'->>'email')) where coalesce(btrim(d->'contact'->>'email'),'')<>'') q;
  return to_jsonb(r)||jsonb_build_object('to',rc,'app',coalesce(nullif(d->>'app_name',''),'Solvix'));
end $$;
revoke all on function public.nv_lead_mail_claim(uuid) from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_lead_mail_claim(uuid) to service_role'; exception when undefined_object then null; end $g$;

-- (3)
create table if not exists public.nv_report_sent(key text primary key, status text not null default 'sending', at timestamptz not null default now(), recipients jsonb);
alter table public.nv_report_sent enable row level security;
revoke all on public.nv_report_sent from public,anon,authenticated;

create or replace function public.nv_weekly_report() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare t0 timestamptz:=now()-interval '7 days'; t1 timestamptz:=now()-interval '14 days'; d jsonb;
begin
  select data into d from public.nv_settings where id=1;
  return jsonb_build_object(
    'app',coalesce(nullif(d->>'app_name',''),'Solvix'),'from',t0,'to',now(),
    'buildings',(select count(*) from public.nv_schools),
    'done',(select count(*) from public.nv_schools where completed_at is not null),
    'done_week',(select count(*) from public.nv_schools where completed_at>=t0),
    'started',(select count(*) from public.nv_schools s where s.completed_at is null and exists(select 1 from public.nv_collections c where c.school_id=s.id and c.submitted_at is not null)),
    'assets',(select count(*) from public.nv_collections where submitted_at is not null and type_id is not null),
    'week',(select count(*) from public.nv_collections where submitted_at>=t0 and type_id is not null),
    'prev',(select count(*) from public.nv_collections where submitted_at>=t1 and submitted_at<t0 and type_id is not null),
    'exceptions',(select count(*) from public.nv_collections where submitted_at>=t0 and (exc_kind is not null or label_check='fail')),
    'pending_review',(select count(*) from public.nv_collections where submitted_at is not null and type_id is not null and review_status is null),
    'returned',(select count(*) from public.nv_collections where review_status='returned'),
    'labels',(select count(*) from public.nv_collections where type_id is not null and label_check in ('ok','unread')),
    'supervisors',coalesce((select jsonb_agg(x order by (x->>'n')::int desc) from (
       select jsonb_build_object('name',e.name,'n',count(*),'buildings',count(distinct c.school_id)) x
       from public.nv_collections c join public.nv_employees e on e.id=c.employee_id
       where c.submitted_at>=t0 and c.type_id is not null group by e.id,e.name order by count(*) desc limit 10) q),'[]'::jsonb));
end $$;
revoke all on function public.nv_weekly_report() from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_weekly_report() to service_role'; exception when undefined_object then null; end $g$;

-- who receives the report: owners and project managers with an e-mail, plus «report.to»; else «بريد المستلمين»
create or replace function public.nv_weekly_recipients() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare d jsonb; r jsonb;
begin
  select data into d from public.nv_settings where id=1;
  select coalesce(jsonb_agg(distinct x),'[]'::jsonb) into r from (
    select lower(email) x from public.nv_staff where active and role in ('owner','manager','admin') and coalesce(email,'')<>'' and email not like '%@novaro.local'
    union select lower(btrim(t)) from regexp_split_to_table(coalesce(d->'report'->>'to',''),'[,;[:space:]]+') t where btrim(t)<>'') q;
  if jsonb_array_length(r)=0 then
    select coalesce(jsonb_agg(distinct lower(btrim(t))),'[]'::jsonb) into r from regexp_split_to_table(coalesce(d->>'admin_email',''),'[,;[:space:]]+') t where btrim(t)<>'';
  end if;
  return r;
end $$;
revoke all on function public.nv_weekly_recipients() from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_weekly_recipients() to service_role'; exception when undefined_object then null; end $g$;

-- this week's report is due when it is switched on, today is the chosen day (Riyadh time) and it was not sent this week
create or replace function public.nv_weekly_due() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare d jsonb; k text:='week:'||to_char(now() at time zone 'Asia/Riyadh','IYYY-IW');
begin
  select data into d from public.nv_settings where id=1;
  if coalesce((d->'report'->>'weekly')::boolean,false) is not true then return null; end if;
  if extract(dow from now() at time zone 'Asia/Riyadh')::int<>coalesce(nullif(d->'report'->>'day','')::int,0) then return null; end if;
  if exists(select 1 from public.nv_report_sent where key=k and status='sent') then return null; end if;
  return jsonb_build_object('key',k,'report',public.nv_weekly_report(),'to',public.nv_weekly_recipients());
end $$;
revoke all on function public.nv_weekly_due() from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_weekly_due() to service_role'; exception when undefined_object then null; end $g$;

-- one sender at a time per key (a claim is released after 10 minutes if the send did not finish)
create or replace function public.nv_report_claim(p_key text) returns boolean
language plpgsql security definer set search_path=public as $$
declare n int;
begin
  insert into public.nv_report_sent(key,status,at) values(left(p_key,80),'sending',now())
  on conflict(key) do update set status='sending',at=now() where nv_report_sent.status='sending' and nv_report_sent.at<now()-interval '10 minutes';
  get diagnostics n=row_count;return n=1;
end $$;
create or replace function public.nv_report_mark(p_key text,p_to jsonb) returns void
language sql security definer set search_path=public as $$
  update public.nv_report_sent set status='sent',at=now(),recipients=p_to where key=left(p_key,80) $$;
revoke all on function public.nv_report_claim(text),public.nv_report_mark(text,jsonb) from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_report_claim(text),public.nv_report_mark(text,jsonb) to service_role'; exception when undefined_object then null; end $g$;

-- settings key «report» (sent only once set)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  -- NV65 «report»: {weekly, day, to}
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end;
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
  return jsonb_build_object('latest','054','items',jsonb_build_array(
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
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/055_reconcile.sql
-- ============================================================
-- NV66: «مطابقة الحصر الميداني مع سجل الأصول» — built on the NV44 inventory plans / cycles (needs 044 and 054).
--  A plan marked «جلسة مطابقة» (recon) with an optional asset category: starting it snapshots the approved register of that building +
--  category (nv_inventory_cycles.expected). Field results stay inside the session: codes read through nv_recon_scan (the Solvix QR number
--  or the customer's asset number; never the name or the place alone), entries without a readable code through nv_recon_entry (serial +
--  supporting data → a PROPOSED match), rooms marked finished through nv_recon_room. nv_recon_result classifies every item:
--  matched / moved / unregistered / not_found (only after its room is finished or the session is closed) / review / not_checked.
--  nv_recon_settle (permission «review»): the reviewer approves or rejects a settlement — confirm_match, update_location, add_asset,
--  keep_open, confirm_missing — with a note (and a photo). Only an approval changes the register (a documented move in
--  nv_asset_movements, or a new asset); nothing is ever deleted; every decision is kept with who, when, before and after.
begin;
-- ---------- session data (inside the session only; the approved register is never written here) ----------
alter table public.nv_inventory_plans add column if not exists recon boolean not null default false;
alter table public.nv_inventory_plans add column if not exists category_id text;
alter table public.nv_inventory_cycles add column if not exists recon boolean not null default false;
alter table public.nv_inventory_cycles add column if not exists category_id text;
create table if not exists public.nv_recon_entries(
 id uuid primary key default gen_random_uuid(),cycle_id uuid not null references public.nv_inventory_cycles(id),
 kind text not null check(kind in('manual','unknown_code','dup_code')),code text not null default '',asset_id text,
 serial text not null default '',type_id text,brand text not null default '',model text not null default '',
 floor text not null,room_number text not null,room_name_id text,condition_id text,
 label_state text not null default 'none' check(label_state in('ok','none','unreadable')),
 plate_state text not null default 'ok' check(plate_state in('ok','none','unreadable')),
 note text not null default '',photo text,linked_asset text,at timestamptz not null default now(),actor uuid,actor_label text);
create index if not exists nv_recon_entries_cycle on public.nv_recon_entries(cycle_id);
create table if not exists public.nv_recon_rooms(cycle_id uuid not null references public.nv_inventory_cycles(id),floor text not null,room_number text not null,
 done_at timestamptz not null default now(),actor uuid,actor_label text,primary key(cycle_id,floor,room_number));
create table if not exists public.nv_recon_settlements(
 id uuid primary key default gen_random_uuid(),cycle_id uuid not null references public.nv_inventory_cycles(id),item_key text not null,
 action text not null check(action in('confirm_match','update_location','add_asset','keep_open','confirm_missing')),
 decision text not null check(decision in('approved','rejected')),note text not null default '',photo text,target_asset text,
 before_data jsonb,after_data jsonb,at timestamptz not null default now(),actor uuid,actor_label text);
create index if not exists nv_recon_settlements_cycle on public.nv_recon_settlements(cycle_id,item_key,at);
do $$declare t text;begin
 foreach t in array array['nv_recon_entries','nv_recon_rooms','nv_recon_settlements'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('revoke all on public.%I from public,anon,authenticated',t);
  execute format('drop trigger if exists nv_stamp_actor44 on public.%I',t);
  execute format('create trigger nv_stamp_actor44 before insert or update on public.%I for each row execute function public.nv_inventory_stamp_actor44()',t);
 end loop;
end $$;

-- the place of an asset, compared without spaces / dashes / case
create or replace function public.nv_recon_loc(j jsonb) returns text language sql immutable as $$
 select coalesce(j->>'school_id','')||'|'||public.nv_identity_norm(j->>'floor')||'|'||public.nv_identity_norm(j->>'room_number') $$;

create or replace function public.nv_recon_cycle(p_cycle uuid,p_write boolean) returns public.nv_inventory_cycles
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 if not found or not public.nv_inventory_access44(c.owner_id,p_write) then raise exception 'not permitted' using errcode='42501';end if;
 if not c.recon then raise exception 'NOT_RECON: هذه الدورة ليست جلسة مطابقة';end if;
 if p_write and c.status<>'open' then raise exception 'CYCLE_CLOSED: الجلسة مغلقة ولا تقبل نتائج جديدة';end if;
 return c;
end $$;

-- (1) a field result read from a QR / the asset's unique number. Never writes the register.
create or replace function public.nv_recon_scan(p_cycle uuid,p_code text,p_no bigint,p_actual jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;a public.nv_collections;n int;o public.nv_inventory_observations;actual jsonb;code text:=left(btrim(coalesce(p_code,'')),120);e public.nv_recon_entries;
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

-- (1) a field result without a readable code (no QR, damaged QR): serial and supporting data, for a proposed match or a new asset
create or replace function public.nv_recon_entry(p_cycle uuid,p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;e public.nv_recon_entries;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid entry';end if;
 if length(btrim(coalesce(p->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p->>'type_id','')<>'' and not exists(select 1 from public.nv_types where id=p->>'type_id') then raise exception 'invalid asset type';end if;
 if c.category_id is not null and coalesce(p->>'type_id','')<>'' and not exists(select 1 from public.nv_types where id=p->>'type_id' and cat=c.category_id) then raise exception 'نوع الأصل من خارج فئة الجلسة';end if;
 if coalesce(p->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p->>'room_name_id') then raise exception 'invalid room name';end if;
 if coalesce(p->>'label_state','none') not in('ok','none','unreadable') or coalesce(p->>'plate_state','ok') not in('ok','none','unreadable') then raise exception 'invalid label state';end if;
 if btrim(coalesce(p->>'serial',''))='' and coalesce(p->>'type_id','')='' then raise exception 'SERIAL_OR_TYPE_REQUIRED: اكتب الرقم التسلسلي أو اختر نوع الأصل';end if;
 insert into public.nv_recon_entries(cycle_id,kind,serial,type_id,brand,model,floor,room_number,room_name_id,condition_id,label_state,plate_state,note,photo,actor)
 values(c.id,'manual',left(btrim(coalesce(p->>'serial','')),256),nullif(p->>'type_id',''),left(btrim(coalesce(p->>'brand','')),120),left(btrim(coalesce(p->>'model','')),120),
  btrim(p->>'floor'),btrim(p->>'room_number'),nullif(p->>'room_name_id',''),nullif(p->>'condition_id',''),coalesce(p->>'label_state','none'),coalesce(p->>'plate_state','ok'),
  left(coalesce(p->>'note',''),1000),nullif(left(coalesce(p->>'photo',''),120),''),auth.uid()) returning * into e;
 return to_jsonb(e);
end $$;

-- (1) «اكتمل حصر الغرفة»: an asset of a finished room that was not seen becomes «لم يُعثر عليه»; before that it is «لم يُفحص»
create or replace function public.nv_recon_room(p_cycle uuid,p_floor text,p_room text,p_done boolean) returns void
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_done then insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor) values(c.id,btrim(p_floor),btrim(p_room),auth.uid()) on conflict do nothing;
 else delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,actor) values(c.id,case when p_done then 'recon_room_done' else 'recon_room_reopened' end,jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room)),auth.uid());
end $$;

-- (2) the results: one item per reference asset, per asset seen outside the reference and per field entry
create or replace function public.nv_recon_items(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb:='[]';e jsonb;o public.nv_inventory_observations;en public.nv_recon_entries;a public.nv_collections;
 st text;why text;seen jsonb;cand jsonb;ids jsonb;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 select coalesce(jsonb_agg(x->>'id'),'[]') into ids from jsonb_array_elements(c.expected) x;
 for e in select * from jsonb_array_elements(c.expected) loop
  seen:=null;why:='';
  select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=e->>'id';
  if found then seen:=o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code');
  else
   select * into en from public.nv_recon_entries where cycle_id=c.id and linked_asset=e->>'id' and kind='manual' order by at limit 1;
   if found then seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,'via','serial','entry',en.id);end if;
  end if;
  if seen is not null then st:=case when public.nv_recon_loc(e)=public.nv_recon_loc(seen) then 'matched' else 'moved' end;
  elsif c.status='closed' or exists(select 1 from public.nv_recon_rooms r where r.cycle_id=c.id and public.nv_identity_norm(r.floor)=public.nv_identity_norm(e->>'floor') and public.nv_identity_norm(r.room_number)=public.nv_identity_norm(e->>'room_number')) then
   st:='not_found';why:=case when c.status='closed' then 'لم يُعثر عليه حتى إغلاق الجلسة' else 'لم يُعثر عليه بعد اكتمال حصر غرفته' end;
  else st:='not_checked';end if;
  items:=items||jsonb_build_object('key','a:'||(e->>'id'),'status',st,'why',why,'ref',e,'seen',seen);
 end loop;
 -- an asset read by its code but registered outside the session's reference
 for o in select * from public.nv_inventory_observations x where x.cycle_id=c.id and not ids ? x.asset_id loop
  select * into a from public.nv_collections where id=o.asset_id;
  if c.category_id is null or a.category_id=c.category_id then st:='moved';why:='مسجل في السجل بموقع آخر خارج نطاق الجلسة';
  else st:='review';why:='الأصل من فئة أخرى غير فئة الجلسة';end if;
  items:=items||jsonb_build_object('key','o:'||o.asset_id,'status',st,'why',why,'ref',o.snapshot,'seen',o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code'));
 end loop;
 for en in select * from public.nv_recon_entries x where x.cycle_id=c.id order by x.at,x.id loop
  if en.kind='manual' and en.linked_asset is not null and ids ? en.linked_asset then continue;end if;
  seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,
    'serial',en.serial,'type_id',en.type_id,'brand',en.brand,'model',en.model,'label_state',en.label_state,'plate_state',en.plate_state,'photo',en.photo,'code',en.code);
  cand:='[]';
  if en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في السجل المعتمد';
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
  'not_found',count(*) filter(where x->>'status'='not_found'),'review',count(*) filter(where x->>'status'='review'),'not_checked',count(*) filter(where x->>'status'='not_checked'),
  'exceptions',count(*) filter(where (x->>'exception')::boolean),'open',count(*) filter(where (x->>'open')::boolean),'reference',jsonb_array_length(c.expected)) into cnt from jsonb_array_elements(out) x;
 return jsonb_build_object('cycle',to_jsonb(c)-'previous','items',out,'counts',cnt,
  'project',(select coalesce(nullif(s.customer,''),(select data->>'app_name' from public.nv_settings where id=1),'') from public.nv_subscription s where s.id=1),
  'rooms',coalesce((select jsonb_agg(jsonb_build_object('floor',f,'room_number',r,'assets',n,'done',d) order by f,r) from (
     select g.f,g.r,g.n,exists(select 1 from public.nv_recon_rooms z where z.cycle_id=c.id and public.nv_identity_norm(z.floor)=public.nv_identity_norm(g.f) and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(g.r)) d
     from (select x->>'floor' f,x->>'room_number' r,count(*) n from jsonb_array_elements(c.expected) x group by 1,2) g
     union all select z.floor,z.room_number,0,true from public.nv_recon_rooms z where z.cycle_id=c.id and not exists(select 1 from jsonb_array_elements(c.expected) x where public.nv_identity_norm(z.floor)=public.nv_identity_norm(x->>'floor') and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(x->>'room_number'))) q),'[]'),
  'history',coalesce((select jsonb_agg(to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) order by s.at desc) from public.nv_recon_settlements s where s.cycle_id=c.id),'[]'),
  'can_settle',public.nv_perm('review') and public.nv_sub_ok());
end $$;

-- (2) the reviewer accepts or rejects a settlement. Only an approval changes the register; a rejection leaves it as it was.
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

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in('nv_recon_cycle','nv_recon_items','nv_recon_scan','nv_recon_entry','nv_recon_room','nv_recon_result','nv_recon_settle') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_recon_(scan|entry|room|result|settle)\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;

-- the plan keeps «recon» and the category; starting it snapshots only that category
create or replace function public.nv_inventory_plan44(p_id uuid,p_revision int,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare p public.nv_inventory_plans;r jsonb;v_recon boolean:=coalesce((p_data->>'recon')::boolean,false);v_cat text:=nullif(p_data->>'category_id','');ids jsonb:=coalesce(p_data->'asset_ids','[]');rooms jsonb:=coalesce(p_data->'rooms','[]');begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 if length(btrim(coalesce(p_data->>'name',''))) not between 1 and 120 or jsonb_typeof(rooms)<>'array' or jsonb_array_length(rooms)>100 or jsonb_typeof(ids)<>'array' or jsonb_array_length(ids)>5000 then raise exception 'invalid plan';end if;
 if not exists(select 1 from public.nv_schools where id=p_data->>'building_id') or not exists(select 1 from public.nv_employees where id=p_data->>'owner_id') or nullif(p_data->>'due_date','') is null then raise exception 'building, owner and deadline required';end if;
 for r in select * from jsonb_array_elements(rooms) loop
 if jsonb_typeof(r)<>'object' or length(btrim(coalesce(r->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(r->>'room_number',''))) not between 1 and 100 or (coalesce(r->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=r->>'room_name_id')) then raise exception 'invalid target room';end if;
 end loop;
 if exists(select 1 from jsonb_array_elements_text(ids) x where not exists(select 1 from public.nv_collections c where c.id=x and public.nv_inventory_scope44(c,p_data->>'building_id',rooms,'[]'))) then raise exception 'target asset outside building/rooms or not submitted';end if;
 if v_cat is not null and not exists(select 1 from public.nv_categories where id=v_cat) then raise exception 'invalid asset category';end if;
 if p_id is null then
 insert into public.nv_inventory_plans(building_id,owner_id,name,due_date,rooms,asset_ids,actor,recon,category_id) values(p_data->>'building_id',p_data->>'owner_id',btrim(p_data->>'name'),(p_data->>'due_date')::date,rooms,ids,auth.uid(),v_recon,v_cat) returning * into p;
 else
 select * into p from public.nv_inventory_plans where id=p_id for update;
 if not found or p.revision is distinct from p_revision then raise exception 'PLAN_CONFLICT: حدّث الخطة قبل تعديلها';end if;
 update public.nv_inventory_plans set building_id=p_data->>'building_id',owner_id=p_data->>'owner_id',name=btrim(p_data->>'name'),due_date=(p_data->>'due_date')::date,rooms=rooms,asset_ids=ids,recon=v_recon,category_id=v_cat,revision=revision+1,updated_at=now(),actor=auth.uid() where id=p_id returning * into p;
 end if;
 insert into public.nv_inventory_events(action,after_data,actor) values('plan_saved',to_jsonb(p),auth.uid());return to_jsonb(p);
end $$;

create or replace function public.nv_inventory_start44(p_plan uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare p public.nv_inventory_plans;c public.nv_inventory_cycles;prev public.nv_inventory_cycles;expected jsonb;begin
 select * into p from public.nv_inventory_plans where id=p_plan for update;
 if not found or not public.nv_inventory_access44(p.owner_id,true) then raise exception 'not permitted' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where plan_id=p.id and status='open';if found then return to_jsonb(c);end if;
 select coalesce(jsonb_agg(public.nv_inventory_asset44(a) order by a.no),'[]') into expected from public.nv_collections a where public.nv_inventory_scope44(a,p.building_id,p.rooms,p.asset_ids) and (p.category_id is null or a.category_id=p.category_id);
 if jsonb_array_length(expected)>5000 then raise exception 'نطاق الدورة أكبر من 5000 سجل؛ قسّم الخطة إلى غرف أو مجموعات أصغر';end if;
 select * into prev from public.nv_inventory_cycles where plan_id=p.id and status='closed' order by closed_at desc,id desc limit 1;
 insert into public.nv_inventory_cycles(plan_id,building_id,owner_id,name,due_date,rooms,asset_ids,expected,previous,previous_id,actor,recon,category_id)
 values(p.id,p.building_id,p.owner_id,p.name,p.due_date,p.rooms,p.asset_ids,expected,coalesce(prev.snapshot,'[]'),prev.id,auth.uid(),coalesce(p.recon,false),p.category_id) returning * into c;
 insert into public.nv_inventory_events(cycle_id,action,actor) values(c.id,'cycle_opened',auth.uid());return to_jsonb(c);
end $$;

-- the snapshot carries the category and the customer asset number
create or replace function public.nv_inventory_asset44(c public.nv_collections) returns jsonb
language sql stable set search_path=public as $$
 select jsonb_build_object('id',c.id,'no',c.no,'type_id',c.type_id,'school_id',c.school_id,
 'floor',c.floor,'room_number',c.room_number,'room_name_id',c.room_name_id,'condition_id',c.condition_id,
 'quantity',c.quantity,'serial',c.serial,'brand',c.brand,'model',c.model,'category_id',c.category_id,'tag',c.tag)
$$;

-- photos of field entries and settlements are readable by whoever can open the session, and never cleaned up as unreferenced
create or replace function public.nv_photo_read(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select public.nv_member() and exists(select 1 from public.nv_collections c where
   (public.nv_can_read() or c.employee_id=public.nv_my_emp()) and
   p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg',c.exc_photo||'.jpg']||
     array(select x||'.jpg' from unnest(c.extra_images) x)))
 or (public.nv_member() and exists(select 1 from public.nv_recon_entries r join public.nv_inventory_cycles c on c.id=r.cycle_id where r.photo||'.jpg'=p_name and public.nv_inventory_access44(c.owner_id)))
 or (public.nv_member() and exists(select 1 from public.nv_recon_settlements r join public.nv_inventory_cycles c on c.id=r.cycle_id where r.photo||'.jpg'=p_name and public.nv_inventory_access44(c.owner_id)))
$$;

create or replace function public.nv_photo_unreferenced(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select not exists(select 1 from public.nv_collections c where p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg',c.exc_photo||'.jpg']||array(select x||'.jpg' from unnest(c.extra_images) x)))
 and not exists(select 1 from public.nv_asset_trash t where t.restored_at is null and t.expires_at>now() and p_name=any(array[(t.snapshot->>'school_image')||'.jpg',(t.snapshot->>'asset_image')||'.jpg',(t.snapshot->>'asset_image2')||'.jpg',(t.snapshot->>'label_photo')||'.jpg',(t.snapshot->>'exc_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(t.snapshot->'extra_images','[]')) x)))
 and not exists(select 1 from (select from_data snapshot from public.nv_asset_movements union all select before_data from public.nv_asset_splits) h
 where p_name=any(array[(h.snapshot->>'school_image')||'.jpg',(h.snapshot->>'asset_image')||'.jpg',(h.snapshot->>'asset_image2')||'.jpg',(h.snapshot->>'label_photo')||'.jpg',(h.snapshot->>'exc_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(h.snapshot->'extra_images','[]')) x)))
 and not exists(select 1 from public.nv_recon_entries r where r.photo||'.jpg'=p_name)
 and not exists(select 1 from public.nv_recon_settlements r where r.photo||'.jpg'=p_name)
$$;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','055','items',jsonb_build_array(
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
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;
