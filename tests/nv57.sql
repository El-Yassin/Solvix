-- NV57 (migration 052): «حذف الاشتراك وكل بياناته» — nv_project_reset empties the project and keeps the system Admins and the shared lists.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000057a1','sys57@x.com'),('00000000-0000-0000-0000-0000000057a2','own57@x.com'),
 ('00000000-0000-0000-0000-0000000057a3','fe57@x.com'),('00000000-0000-0000-0000-0000000057a4','sys57b@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000057a1','sys57@x.com','sysadmin'),('00000000-0000-0000-0000-0000000057a2','own57@x.com','owner'),
 ('00000000-0000-0000-0000-0000000057a4','sys57b@x.com','sysadmin') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('e57','5701','فني 57','fe57@x.com','00000000-0000-0000-0000-0000000057a3') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_settings set data='{"app_name":"Land Sterling","admin_email":"boss@land.test","logo":"data:x","ai":{"on":true,"daily":9},"site":{"fields":{},"extra":[]},"label":{"w":6,"h":3,"logo":"data:y","fmt":"LS-{N:4}"}}' where id=1;
update nv_subscription set customer='Land Sterling',plan='quarter',ends_at=now()-interval '1 day',grace_days=0,max_schools=50 where id=1;
insert into nv_schools(id,ident,name) values ('s57','B57','مبنى 57'),('s57b','B57B','مبنى 57 ب') on conflict do nothing;
insert into nv_categories(id,ar,en) values ('k57','فئة','Cat') on conflict do nothing;
insert into nv_types(id,cat,ar,en) values ('t57','k57','نوع','Type') on conflict do nothing;
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,submitted_at) values
 ('c57a','e57','s57','الأرضي','1','t57','k57',1,now()),('c57b','e57','s57b','الأول','2','t57','k57',2,now()) on conflict do nothing;
insert into nv_room_done(id,school_id,floor,room_number,room_name_id,employee_id,done_at,done_by) values ('s57|الأرضي|1|','s57','الأرضي','1','','e57',now(),'emp:e57') on conflict do nothing;
insert into nv_presence(emp_id,user_id) values ('e57','00000000-0000-0000-0000-0000000057a3') on conflict do nothing;
insert into nv_ai_usage(user_id,day,n) values ('00000000-0000-0000-0000-0000000057a3',current_date,3) on conflict do nothing;
insert into nv_sub_log(by,action) values ('x','save');
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000057a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_reset('Land Sterling')$q$,'only the system Admin'),'the owner cannot empty the project');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000057a1',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_reset('حذف')$q$,'confirmation does not match'),'the confirmation must be the customer name');
select pg_temp.ok((public.nv_project_reset(' Land Sterling ',true)->>'assets')::int=2,'reset done, it reports 2 assets');
reset role;
select pg_temp.ok((select count(*) from nv_collections)=0 and (select count(*) from nv_schools)=0 and (select count(*) from nv_employees)=0,'buildings, assets and supervisors deleted');
select pg_temp.ok((select count(*) from nv_asset_trash)=0 and (select count(*) from nv_room_done)=0 and (select count(*) from nv_presence)=0 and (select count(*) from nv_ai_usage)=0,'trash, rooms, presence and AI usage emptied');
select pg_temp.ok((select array_agg(email order by email)::text from nv_staff)='{sys57@x.com,sys57b@x.com}','only the system Admins stay');
select pg_temp.ok(not exists(select 1 from auth.users where id in ('00000000-0000-0000-0000-0000000057a2','00000000-0000-0000-0000-0000000057a3')) and exists(select 1 from auth.users where id='00000000-0000-0000-0000-0000000057a4'),'sign-ins of the owner and the supervisor removed, other Admin kept');
select pg_temp.ok((select customer='' and ends_at is null and max_schools is null and plan='trial' from nv_subscription where id=1),'subscription reset (no end date = not read only)');
select pg_temp.ok((select count(*)=1 and min(action)='reset' from nv_sub_log),'subscription log: one «reset» line');
select pg_temp.ok((select data->>'app_name'='Solvix' and data->>'admin_email'='' and data->'logo'='null'::jsonb and not data ? 'site' and data->'ai'->>'daily'='9' and data->'label'->>'w'='6' and not (data->'label') ? 'logo' and not (data->'label') ? 'fmt' from nv_settings where id=1),'customer settings reset, AI and label size kept');
select pg_temp.ok(exists(select 1 from nv_types where id='t57') and exists(select 1 from nv_categories where id='k57'),'the asset catalog is kept');
select pg_temp.ok(exists(select 1 from nv_audit where table_name='project' and operation='RESET'),'audit line written');
insert into nv_schools(id,ident,name) values ('s57n','B57N','مبنى جديد');
insert into nv_employees(id,number,name) values ('e57n','5799','فني جديد');
insert into nv_collections(id,employee_id,school_id,type_id,category_id,quantity) values ('c57n','e57n','s57n','t57','k57',1);
select pg_temp.ok((select no from nv_collections where id='c57n')=1,'asset numbers start again at 1');
