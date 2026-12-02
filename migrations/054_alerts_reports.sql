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
