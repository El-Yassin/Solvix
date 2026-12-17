-- NV115 (migration 084): permissions per person by whoever manages the users.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-000000115a01','sys115@x.com'),('00000000-0000-0000-0000-000000115a02','own115@x.com'),
 ('00000000-0000-0000-0000-000000115a03','mgr115@x.com'),('00000000-0000-0000-0000-000000115a04','crd115@x.com'),('00000000-0000-0000-0000-000000115a05','rep115@x.com'),
 ('00000000-0000-0000-0000-000000115a06','own2115@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-000000115a01','sys115@x.com','sysadmin'),('00000000-0000-0000-0000-000000115a02','own115@x.com','owner'),
 ('00000000-0000-0000-0000-000000115a03','mgr115@x.com','manager'),('00000000-0000-0000-0000-000000115a04','crd115@x.com','coordinator'),('00000000-0000-0000-0000-000000115a05','rep115@x.com','owner_rep'),
 ('00000000-0000-0000-0000-000000115a06','own2115@x.com','owner') on conflict do nothing;
insert into nv_employees(id,number,name) values ('e115','11501','مقيم 115') on conflict do nothing;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.has(u text,p text) returns boolean language plpgsql as $$ declare r boolean; begin perform set_config('request.jwt.claim.sub',u,true); r:=public.nv_perm(p); return r; end $$;
-- the owner (not a system Admin) gives the coordinator «الإعدادات» and takes «الحذف» away
set request.jwt.claim.sub='00000000-0000-0000-0000-000000115a02';
select nv_staff_perms('00000000-0000-0000-0000-000000115a04','{"settings":true,"delete":false}');
select pg_temp.ok((select perms from nv_staff where user_id='00000000-0000-0000-0000-000000115a04')='{"settings":true,"delete":false}','the owner saves a coordinator''s own permissions');
begin; select pg_temp.ok(pg_temp.has('00000000-0000-0000-0000-000000115a04','settings'),'the coordinator now has «الإعدادات»'); rollback;
begin; select pg_temp.ok(not pg_temp.has('00000000-0000-0000-0000-000000115a04','delete'),'and no longer deletes'); rollback;
begin; select pg_temp.ok(pg_temp.has('00000000-0000-0000-0000-000000115a04','edit'),'the rest still follows his title'); rollback;
set request.jwt.claim.sub='00000000-0000-0000-0000-000000115a02';
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a02','{"backup":false}')$q$,'own permissions'),'nobody changes his own permissions');
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a01','{"backup":false}')$q$,'user not found'),'a system Admin is out of reach');
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a04','{"fly":true}')$q$,'invalid permission'),'unknown permission refused');
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a04','{"view":false}')$q$,'view is required'),'«العرض» stays on');
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a05','{"edit":true}')$q$,'reads only'),'a representative reads only');
select nv_staff_perms('00000000-0000-0000-0000-000000115a06','{"backup":false}');
select pg_temp.ok((select perms->>'backup' from nv_staff where user_id='00000000-0000-0000-0000-000000115a06')='false','an owner changes another owner');
-- the manager (perm users): may not touch an owner nor give what he lacks
set request.jwt.claim.sub='00000000-0000-0000-0000-000000115a02';
select nv_staff_perms('00000000-0000-0000-0000-000000115a03','{"backup":false}');
set request.jwt.claim.sub='00000000-0000-0000-0000-000000115a03';
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a06','{"backup":false}')$q$,'only an owner'),'a manager cannot change an owner');
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a04','{"backup":true}')$q$,'do not have'),'a manager cannot give «النسخ الاحتياطي» he lacks');
select nv_staff_perms('00000000-0000-0000-0000-000000115a04','{"review":false}');
select pg_temp.ok((select perms from nv_staff where user_id='00000000-0000-0000-0000-000000115a04')='{"review":false}','a manager can take a permission away');
select nv_emp_perms('e115','{"gallery":false}');
select pg_temp.ok((select perms from nv_employees where id='e115')='{"gallery":false}','a manager sets an assessor''s field permissions');
select nv_staff_perms('00000000-0000-0000-0000-000000115a04',null);
select pg_temp.ok((select perms from nv_staff where user_id='00000000-0000-0000-0000-000000115a04') is null,'null = back to the title''s defaults');
-- the coordinator has no «إدارة المستخدمين»
set request.jwt.claim.sub='00000000-0000-0000-0000-000000115a04';
select pg_temp.ok(pg_temp.fails($q$select nv_staff_perms('00000000-0000-0000-0000-000000115a05','{"export":false}')$q$,'not allowed'),'without «إدارة المستخدمين» nothing changes');
select pg_temp.ok(pg_temp.fails($q$select nv_emp_perms('e115',null)$q$,'not allowed'),'nor an assessor''s');
-- the system Admin keeps doing everything
set request.jwt.claim.sub='00000000-0000-0000-0000-000000115a01';
select nv_staff_perms('00000000-0000-0000-0000-000000115a03','{"backup":true}');
select pg_temp.ok((select perms->>'backup' from nv_staff where user_id='00000000-0000-0000-0000-000000115a03')='true','the system Admin still sets anything');
select pg_temp.ok((select count(*) from nv_audit where table_name in ('nv_staff','nv_employees') and operation='PERMS')>=6,'every change is in the audit log');
