-- NV65 (migration 054): upload errors in the heartbeat, the customer-request mail claim, the weekly report (due / claim / recipients).
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000065a1','sys65@x.com'),('00000000-0000-0000-0000-0000000065a2','own65@x.com'),
 ('00000000-0000-0000-0000-0000000065a3','fe65@x.com'),('00000000-0000-0000-0000-0000000065a4','mgr65@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000065a1','sys65@x.com','sysadmin'),('00000000-0000-0000-0000-0000000065a2','own65@x.com','owner'),
 ('00000000-0000-0000-0000-0000000065a4','mgr65@x.com','manager') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('e65','6501','فني 65','fe65@x.com','00000000-0000-0000-0000-0000000065a3') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_settings set data='{"app_name":"Solvix","admin_email":"boss@x.test","contact":{"email":"Sales@Solvix.test"}}' where id=1;
insert into nv_schools(id,ident,name) values ('s65','B65','مبنى 65'),('s65b','B65B','مبنى 65 ب') on conflict do nothing;
update nv_schools set completed_at=now()-interval '2 days' where id='s65b';
insert into nv_categories(id,ar,en) values ('k65','فئة','Cat') on conflict do nothing;
insert into nv_types(id,cat,ar,en) values ('t65','k65','نوع','Type') on conflict do nothing;
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,submitted_at) values
 ('c65a','e65','s65','الأرضي','1','t65','k65',1,now()),('c65b','e65','s65','الأول','2','t65','k65',2,now()-interval '1 day'),
 ('c65c','e65','s65b','الأول','3','t65','k65',1,now()-interval '10 days') on conflict do nothing;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
-- (1) heartbeat with an upload error
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000065a3',false);
select public.nv_presence_ping('{"page":"success","pending":1,"err":"submitted inventory cannot be reverted to a draft"}');
reset role;
update nv_presence set err_since=now()-interval '2 hours' where emp_id='e65';
set role authenticated;
select public.nv_presence_ping('{"page":"success","pending":1,"err":"submitted inventory cannot be reverted to a draft"}');
reset role;
select pg_temp.ok((select err like 'submitted inventory%' and err_since<now()-interval '1 hour' from nv_presence where emp_id='e65'),'the error is kept with the time it started');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000065a1',false);
select pg_temp.ok((select x->>'err' like 'submitted inventory%' and x->>'err_since' is not null from jsonb_array_elements(public.nv_presence_list()->'items') x where x->>'emp'='e65'),'«المتابعة المباشرة» lists the error');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000065a3',false);
select public.nv_presence_ping('{"page":"home","pending":0}');
reset role;
select pg_temp.ok((select err is null and err_since is null from nv_presence where emp_id='e65'),'an upload that works again clears the error');
-- (2) one mail per new customer request
set role anon;
select public.nv_lead_new('{"name":"سالم","phone":"0501234567","company":"جهة"}');
select pg_temp.ok(pg_temp.fails($q$select public.nv_lead_mail_claim(gen_random_uuid())$q$,'permission denied'),'visitors cannot claim the mail');
reset role;
select id as lid from nv_leads where name='سالم' \gset
set role service_role;
select pg_temp.ok((select (r->>'name')='سالم' and r->'to' ? 'sys65@x.com' and r->'to' ? 'sales@solvix.test' from (select public.nv_lead_mail_claim(:'lid') r) q),'the function gets the request and the recipients (Admins + contact e-mail)');
select pg_temp.ok(public.nv_lead_mail_claim(:'lid') is null,'a request is mailed only once');
reset role;
insert into nv_leads(name,phone,created_at) values ('قديم','0509999999',now()-interval '2 hours');
select id as oid from nv_leads where name='قديم' \gset
set role service_role;
select pg_temp.ok(public.nv_lead_mail_claim(:'oid') is null,'an old request is never mailed');
reset role;
-- (3) the weekly report
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000065a3',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_weekly_report()$q$,'permission denied'),'members cannot call the report functions directly');
reset role;
set role service_role;
select pg_temp.ok(public.nv_weekly_due() is null,'not due while the weekly report is off');
reset role;
update nv_settings set data=data||jsonb_build_object('report',jsonb_build_object('weekly',true,'day',extract(dow from now() at time zone 'Asia/Riyadh')::int,'to','extra@x.test')) where id=1;
set role service_role;
select pg_temp.ok((select (d->'report'->>'week')::int=2 and (d->'report'->>'prev')::int=1 and (d->'report'->>'assets')::int=3 and (d->'report'->>'done')::int=1 and (d->'report'->>'started')::int=1
  and (d->'report'->'supervisors'->0->>'n')::int=2 from (select public.nv_weekly_due() d) q),'the report numbers (this week 2, previous week 1, total 3, done 1, in progress 1, by supervisor)');
select pg_temp.ok((select d->'to' ? 'own65@x.com' and d->'to' ? 'mgr65@x.com' and d->'to' ? 'extra@x.test' and not d->'to' ? 'sys65@x.com' from (select public.nv_weekly_due() d) q),'recipients: owners, managers and the extra address');
select pg_temp.ok(public.nv_report_claim((public.nv_weekly_due())->>'key'),'the first sender claims the week');
select pg_temp.ok(not public.nv_report_claim((public.nv_weekly_due())->>'key'),'a second sender is refused');
select public.nv_report_mark((public.nv_weekly_due())->>'key','["own65@x.com"]');
select pg_temp.ok(public.nv_weekly_due() is null,'once sent, the week is not due again');
reset role;
update nv_settings set data=data||jsonb_build_object('report',jsonb_build_object('weekly',true,'day',(extract(dow from now() at time zone 'Asia/Riyadh')::int+1)%7)) where id=1;
delete from nv_report_sent;
set role service_role;
select pg_temp.ok(public.nv_weekly_due() is null,'not due on another day');
reset role;
-- settings key «report»
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000065a1',false);
select public.nv_settings_save((select jsonb_build_object('app_name',coalesce(nullif(data->>'app_name',''),'Solvix'),'admin_email',coalesce(data->>'admin_email',''),'logo',data->'logo','label',data->'label','geo',data->'geo','room_tpl',data->'room_tpl')
  ||case when jsonb_typeof(data->'contact')='object' then jsonb_build_object('contact',data->'contact') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'report')='object' then jsonb_build_object('report',data->'report') else '{}'::jsonb end from nv_settings where id=1),'{"report":{"weekly":false,"day":4,"to":""}}');
reset role;
select pg_temp.ok((select data->'report'->>'day'='4' from nv_settings where id=1),'«report» is saved through nv_settings_save');
