-- NV77 (migration 059): client representative scoped to his projects, delivery sign-off, platform owner, pages per person.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.as_(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub',u,false) $$;
-- clean re-run
delete from nv_signoffs where ref in ('s77a','s77b','s77c','p77a','p77b');
select set_config('solvix.delete_reason','test cleanup',false);delete from nv_collections where id like 'c77%'; delete from nv_schools where id like 's77%'; delete from nv_projects where id in ('p77a','p77b');
delete from nv_staff where email like '%@x77.test'; delete from auth.users where email like '%@x77.test';
-- fixtures: Admin (platform owner), a second Admin, owner, a client representative of project A only
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000077a1','sys@x77.test'),('00000000-0000-0000-0000-0000000077a2','sys2@x77.test'),
 ('00000000-0000-0000-0000-0000000077a3','own@x77.test'),('00000000-0000-0000-0000-0000000077a4','cli@x77.test'),('00000000-0000-0000-0000-0000000077a5','fe@x77.test');
update nv_staff set platform=false;
insert into nv_staff(user_id,email,name,role,platform) values ('00000000-0000-0000-0000-0000000077a1','sys@x77.test','المالك','sysadmin',true),
 ('00000000-0000-0000-0000-0000000077a2','sys2@x77.test','أدمن ثان','sysadmin',false),('00000000-0000-0000-0000-0000000077a3','own@x77.test','مالك المشروع','owner',false);
insert into nv_employees(id,number,name,email,user_id) values ('fe77','7701','مشرف 77','fe@x77.test','00000000-0000-0000-0000-0000000077a5') on conflict (id) do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
insert into nv_categories(id,ar,en) values ('k77','التكييف','HVAC') on conflict do nothing;
insert into nv_types(id,cat,ar,en) values ('t77','k77','مكيف','AC') on conflict do nothing;
insert into nv_projects(id,code,name) values ('p77a','P77A','مشروع أ'),('p77b','P77B','مشروع ب');
insert into nv_schools(id,ident,name,status,project_id,completed_at) values ('s77a','B77A','مبنى أ1','active','p77a',now()),('s77b','B77B','مبنى أ2','active','p77a',null),('s77c','B77C','مبنى ب1','active','p77b',now());
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,submitted_at,asset_image) values
 ('c77a','fe77','s77a','1','1','t77','k77',1,now(),'ph77a'),('c77c','fe77','s77c','1','1','t77','k77',1,now(),'ph77c');
insert into nv_collections(id,employee_id,school_id,floor,room_number) values ('c77d','fe77','s77a','1','2');
update nv_subscription set max_client=1, signoff=false, ends_at=now()+interval '30 days', modules=null where id=1;

set role authenticated;
-- ---- the owner adds a client representative (role client) and gives him project A
select pg_temp.as_('00000000-0000-0000-0000-0000000077a3');
select public.nv_staff_create('cli@x77.test','password77','ممثل العميل','client');
select pg_temp.ok((select role from nv_staff where email='cli@x77.test')='client','the owner adds a client representative');
select public.nv_staff_projects('00000000-0000-0000-0000-0000000077a4',array['p77a']);
select pg_temp.ok((select projects from nv_staff where email='cli@x77.test')=array['p77a'],'his projects are set');
select pg_temp.ok(pg_temp.fails($q$select public.nv_staff_create('cli2@x77.test','password77','ثان','client')$q$,'subscription limit reached: client accounts'),'the contract allows 1 client account: a second is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_staff_projects('00000000-0000-0000-0000-0000000077a1',array['p77a'])$q$,'user not found|own projects'),'no projects for the system Admin (NV84: every other title may have projects)');
-- ---- the client representative sees only project A
select pg_temp.as_('00000000-0000-0000-0000-0000000077a4');
select pg_temp.ok((public.nv_me()->>'role')='client' and (public.nv_me()->'projects')='["p77a"]'::jsonb and not public.nv_can_read(),'nv_me: role client with his projects; not a reader');
select pg_temp.ok((select string_agg(id,',' order by id) from nv_schools where id like 's77%')='s77a,s77b','buildings: only project A');
select pg_temp.ok((select string_agg(id,',' order by id) from nv_collections where id like 'c77%')='c77a','assets: only sent assets of project A (no drafts, nothing of B)');
select pg_temp.ok((select string_agg(id,',' order by id) from nv_projects where id like 'p77%')='p77a','projects: only A');
select pg_temp.ok((select count(*) from nv_employees where id='fe77')=1,'the supervisor who worked in his buildings is visible');
select pg_temp.ok((select count(*) from nv_log)=0 and (select count(*) from nv_audit)=0,'no change log, no audit');
select pg_temp.ok(public.nv_client_photo('ph77a.jpg') and not public.nv_client_photo('ph77c.jpg'),'photos: only those of his assets');
select pg_temp.ok(pg_temp.fails($q$select public.nv_usage_page(30)$q$,'.') ,'reports for management stay closed');
select pg_temp.ok(pg_temp.fails($q$insert into nv_schools(id,ident,name) values('s77x','B77X','x')$q$,'row-level security|permission'),'read only: cannot add a building');
-- ---- sign-off: only when the contract says so
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('building','s77a','approved','')$q$,'sign-off not in contract'),'sign-off refused when the contract does not include it');
reset role; update nv_subscription set signoff=true where id=1; set role authenticated; select pg_temp.as_('00000000-0000-0000-0000-0000000077a4');
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('building','s77b','approved','')$q$,'building not completed'),'a building not completed cannot be signed off');
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('building','s77c','approved','')$q$,'not found'),'a building of another project is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('building','s77a','rejected','')$q$,'reason required'),'a rejection needs a reason');
select pg_temp.ok((public.nv_signoff_act('building','s77a','approved','مطابق')->>'decision')='approved','the representative approves a completed building');
select pg_temp.ok((public.nv_signoff_list()->'rows'->0->'snapshot'->>'assets')::int=1 and (public.nv_signoff_list()->'rows'->0->>'by_name')='ممثل العميل' and (public.nv_signoff_list()->'rows'->0->>'at') is not null,'the record keeps who, when and the asset count');
select pg_temp.ok(pg_temp.fails($q$select * from nv_signoffs$q$,'permission denied'),'the sign-off table has no direct access');
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('project','p77a','approved','')$q$,'project not completed'),'a project with an unfinished building cannot be signed off');
select pg_temp.ok(jsonb_array_length(public.nv_signoff_list()->'rows')=1 and (public.nv_signoff_list()->>'can')='true','he lists his sign-offs');
select pg_temp.as_('00000000-0000-0000-0000-0000000077a3');
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('building','s77a','approved','')$q$,'only the client representative'),'management cannot sign off for the client');
select pg_temp.ok(jsonb_array_length(public.nv_signoff_list()->'rows')>=1,'management sees the sign-offs');
-- ---- platform owner
select pg_temp.as_('00000000-0000-0000-0000-0000000077a2');
select pg_temp.ok(public.nv_is_sys() and not public.nv_platform(),'a second Admin is not a platform owner');
select pg_temp.ok(pg_temp.fails($q$select public.nv_clients_list()$q$,'only the platform owner'),'companies list: refused to an Admin without the platform permission');
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_tpl_list()$q$,'only the platform owner') and pg_temp.fails($q$select public.nv_leads_list()$q$,'only the platform owner'),'contracts and client requests: refused too');
select pg_temp.ok(pg_temp.fails($q$select public.nv_platform_set('00000000-0000-0000-0000-0000000077a2',true)$q$,'only the platform owner'),'he cannot give himself the permission');
select pg_temp.as_('00000000-0000-0000-0000-0000000077a1');
select pg_temp.ok(public.nv_platform() and (public.nv_me()->>'platform')='true','the owner of the platform has it');
select pg_temp.ok(not pg_temp.fails($q$select public.nv_clients_list()$q$,'.'),'he reads the companies');
select pg_temp.ok(pg_temp.fails($q$select public.nv_platform_set('00000000-0000-0000-0000-0000000077a3',true)$q$,'make the account an Admin first'),'delegation only to an Admin');
select public.nv_platform_set('00000000-0000-0000-0000-0000000077a2',true);
select pg_temp.as_('00000000-0000-0000-0000-0000000077a2');
select pg_temp.ok(public.nv_platform(),'he delegates to the second Admin');
select pg_temp.as_('00000000-0000-0000-0000-0000000077a1');
select public.nv_platform_set('00000000-0000-0000-0000-0000000077a2',false);
select pg_temp.ok(not (select platform from nv_staff where email='sys2@x77.test'),'and takes it back');
select pg_temp.ok(pg_temp.fails($q$select public.nv_platform_set('00000000-0000-0000-0000-0000000077a1',false)$q$,'at least one platform owner'),'the last platform owner cannot remove himself');
-- ---- pages per person
select public.nv_staff_hide('00000000-0000-0000-0000-0000000077a3',array['reports','map']);
select pg_temp.as_('00000000-0000-0000-0000-0000000077a3');
select pg_temp.ok((public.nv_me()->'hide')='["reports", "map"]'::jsonb,'the Admin hides pages for a person; nv_me tells the app');
select pg_temp.ok(pg_temp.fails($q$select public.nv_staff_hide('00000000-0000-0000-0000-0000000077a4',array['map'])$q$,'only the system Admin'),'only the Admin sets pages');
select pg_temp.as_('00000000-0000-0000-0000-0000000077a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_staff_hide('00000000-0000-0000-0000-0000000077a3',array['Bad Key'])$q$,'invalid pages'),'page keys are checked');
reset role;
-- ---- losing the Admin role drops the platform flag
update nv_staff set platform=true where email='sys2@x77.test'; update nv_staff set role='owner' where email='sys2@x77.test';
select pg_temp.ok(not (select platform from nv_staff where email='sys2@x77.test'),'an account that stops being Admin loses the platform permission');
select pg_temp.ok((public.nv_schema_level()->>'latest')>='059','database status knows 059');
-- clean
delete from nv_signoffs where ref in ('s77a','s77b','s77c','p77a','p77b');
select set_config('solvix.delete_reason','test cleanup',false);delete from nv_collections where id like 'c77%'; delete from nv_schools where id like 's77%'; delete from nv_projects where id in ('p77a','p77b');
delete from nv_staff where email like '%@x77.test'; update nv_subscription set max_client=null, signoff=false where id=1;
