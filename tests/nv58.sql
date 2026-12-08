-- NV58 (migration 053): visitor requests, rate limit, Admin follow-up, contact in the public settings.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000058a1','sys58@x.com'),('00000000-0000-0000-0000-0000000058a2','own58@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000058a1','sys58@x.com','sysadmin'),('00000000-0000-0000-0000-0000000058a2','own58@x.com','owner') on conflict do nothing;
-- NV77: companies, contracts and client requests belong to the platform owner (an Admin with the platform flag)
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000058a1';
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
delete from nv_leads;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
set role anon;
select pg_temp.ok((public.nv_lead_new('{"name":"سالم","company":"شركة الاختبار","phone":"+966 50 123 4567","email":"Salem@Test.com","city":"الرياض","buildings":"12","assets":"3000","message":"نحتاج عرضاً"}')->>'ok')='true','a visitor sends a request with the public key');
select pg_temp.ok(pg_temp.fails($q$select public.nv_lead_new('{"name":"س","phone":"0501234567"}')$q$,'name required'),'name required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_lead_new('{"name":"سالم","phone":"12"}')$q$,'phone required'),'phone required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_lead_new('{"name":"سالم","phone":"0501234567","email":"bad"}')$q$,'invalid email'),'e-mail checked');
select public.nv_lead_new('{"name":"سالم","phone":"+966501234567"}');select public.nv_lead_new('{"name":"سالم","phone":"+966501234567"}');
select pg_temp.ok(pg_temp.fails($q$select public.nv_lead_new('{"name":"سالم","phone":"+966501234567"}')$q$,'too many requests'),'at most 3 requests per phone per day');
select pg_temp.ok((public.nv_lead_new('{"name":"bot","phone":"0509999999","website":"spam"}')->>'ok')='true','honeypot: accepted silently');
select pg_temp.ok(pg_temp.fails($q$select * from nv_leads$q$,'permission denied'),'visitors cannot read the requests');
select pg_temp.ok(pg_temp.fails($q$select public.nv_leads_list()$q$,'only the system Admin|permission denied'),'visitors cannot list the requests');
reset role;
select pg_temp.ok((select count(*) from nv_leads)=3 and not exists(select 1 from nv_leads where name='bot'),'3 requests stored, the bot request not stored');
select pg_temp.ok((select email='salem@test.com' and phone='+966501234567' and buildings=12 and assets=3000 from nv_leads where company='شركة الاختبار'),'e-mail lower case, phone cleaned, numbers kept');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000058a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_leads_list()$q$,'only the platform owner'),'the owner cannot read the requests');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000058a1',false);
select pg_temp.ok(jsonb_array_length(public.nv_leads_list())=3,'the system Admin lists the requests');
select public.nv_lead_set((select (x->>'id')::uuid from jsonb_array_elements(public.nv_leads_list()) x where x->>'company'='شركة الاختبار'),'contacted','اتصلنا به');
reset role;
select pg_temp.ok((select status='contacted' and note='اتصلنا به' and handled_by is not null from nv_leads where company='شركة الاختبار'),'status and note saved');
set role authenticated;
select public.nv_settings_save((select jsonb_build_object('app_name',coalesce(nullif(data->>'app_name',''),'Solvix'),'admin_email',coalesce(data->>'admin_email',''),'logo',data->'logo','label',data->'label','geo',data->'geo','room_tpl',data->'room_tpl')
  ||case when jsonb_typeof(data->'site')='object' then jsonb_build_object('site',data->'site') else '{}'::jsonb end||case when jsonb_typeof(data->'ops')='object' then jsonb_build_object('ops',data->'ops') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'ai')='object' then jsonb_build_object('ai',data->'ai') else '{}'::jsonb end from nv_settings where id=1),'{"contact":{"company":"Solvix","whatsapp":"966500000000","email":"sales@solvix.test"}}');
reset role;
set role anon;
select pg_temp.ok((public.nv_public_settings()->'data'->'contact'->>'whatsapp')='966500000000' and (public.nv_public_settings()->>'schema_version')='38','contact visible to visitors, schema version unchanged');
reset role;
