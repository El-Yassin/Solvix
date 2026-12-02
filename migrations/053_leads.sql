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
