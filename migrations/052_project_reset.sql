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
