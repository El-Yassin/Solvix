-- NV100 (migration 075): the approval route of each project — stage owners from the path, chosen people, or the survey plan.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-00000000a001','own100@x.com'),('00000000-0000-0000-0000-00000000a002','mgr100@x.com'),
 ('00000000-0000-0000-0000-00000000a003','apv100@x.com'),('00000000-0000-0000-0000-00000000a004','tl100@x.com'),('00000000-0000-0000-0000-00000000a005','new100@x.com'),
 ('00000000-0000-0000-0000-00000000a006','rd100@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-00000000a001','own100@x.com','مالك','owner'),('00000000-0000-0000-0000-00000000a002','mgr100@x.com','مدير','manager'),
 ('00000000-0000-0000-0000-00000000a003','apv100@x.com','معتمد المبنى','reader'),('00000000-0000-0000-0000-00000000a005','new100@x.com','معتمد بديل','reader'),
 ('00000000-0000-0000-0000-00000000a006','rd100@x.com','قارئ','reader') on conflict do nothing;
insert into nv_employees(id,number,name,user_id) values ('e100','10001','مقيم 100',null),('e100t','10002','قائد ميداني','00000000-0000-0000-0000-00000000a004') on conflict do nothing;
insert into nv_categories(id,ar) values ('c100','فئة 100') on conflict do nothing;
insert into nv_types(id,cat,ar) values ('t100','c100','نوع 100') on conflict do nothing;
insert into nv_projects(id,code,name,kind) values ('p100','P100','مشروع 100','baseline'),('p100b','P100B','مشروع آخر','baseline') on conflict do nothing;
insert into nv_schools(id,ident,name,project_id) values ('b100','B100','مبنى 100','p100'),('b100n','B100N','مبنى بلا خطة','p100'),('b100b','B100B','مبنى مشروع آخر','p100b') on conflict do nothing;
-- a two-stage path: leader review, then the final approval
update nv_approval_paths set active=false where active;
insert into nv_approval_paths(name,stages,active) values('مسار 100','[{"id":"tl","name":"مراجعة القائد","roles":["owner"],"users":[]},{"id":"final","name":"الاعتماد النهائي","roles":["owner","manager"],"users":[]}]',true);
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.run(a text) returns bigint language sql security definer as $$ select revision from nv_approval_runs where asset_id=a $$;
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a001',false);
select public.nv_survey_save('p100','[{"school_id":"b100","leader_id":"00000000-0000-0000-0000-00000000a004","approver_id":"00000000-0000-0000-0000-00000000a003","assess":[{"emp":"e100","cats":[]}]}]');
reset role;
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k100a','e100','b100','c100','t100',now()),('k100n','e100','b100n','c100','t100',now()),('k100b','e100','b100b','c100','t100',now());
select pg_temp.ok((select count(*) from nv_approval_runs where asset_id like 'k100%' and status='pending' and stage_index=0)=3,'three assets wait at stage 1');
set role authenticated;
-- stage 1 has no setting: the path's roles (owner)
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a004',false);
select pg_temp.ok(not public.nv_approval_allowed('k100a',(select stages from nv_approval_paths where active),0),'without a setting the leader cannot act on stage 1');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a001',false);
select public.nv_approval_act('k100a',pg_temp.run('k100a'),'approve','ok');
select public.nv_approval_act('k100n',pg_temp.run('k100n'),'approve','ok');
select public.nv_approval_act('k100b',pg_temp.run('k100b'),'approve','ok');
-- last stage: by default the plan's approver of the building
select pg_temp.ok(pg_temp.fails($q$select public.nv_approval_act('k100a',pg_temp.run('k100a'),'approve','x')$q$,'another approver'),'the owner may not take the final stage of a planned building');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a003',false);
select pg_temp.ok((public.nv_my_tasks(0)->>'approval')::int=1,'the building approver sees exactly his asset in «مهامي»');
select pg_temp.ok(pg_temp.fails($q$select public.nv_approval_act('k100n',pg_temp.run('k100n'),'approve','x')$q$,'another approver'),'he cannot approve a building that is not his');
select public.nv_approval_act('k100a',pg_temp.run('k100a'),'approve','معتمد');
reset role;select pg_temp.ok((select status from nv_approval_runs where asset_id='k100a')='approved','the plan approver (read-only title) approves his building');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a002',false);
select public.nv_approval_act('k100n',pg_temp.run('k100n'),'approve','ok');
reset role;select pg_temp.ok((select status from nv_approval_runs where asset_id='k100n')='approved','a building without a plan approver falls back to the path (manager)');
set role authenticated;
-- route page
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a001',false);
select pg_temp.ok((select jsonb_array_length(public.nv_appr_route_get('p100')->'stages')=2 and public.nv_appr_route_get('p100')->'stages'->1->>'src'='approver' and (public.nv_appr_route_get('p100')->'stages'->1->>'missing')::int=1),'the route shows 2 stages, the plan approver on the last, 1 building without one');
-- stage 1 → the plan's team leader, for the whole project
select pg_temp.ok(pg_temp.fails($q$select public.nv_appr_route_set('p100','tl','{"src":"leader"}',0,'')$q$,'reason required'),'a route change needs a reason');
select pg_temp.ok(pg_temp.fails($q$select public.nv_appr_route_set('p100','nope','{"src":"leader"}',0,'سبب')$q$,'stage not found'),'an unknown stage is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_appr_route_set('p100','tl','{"src":"users","users":[]}',0,'سبب')$q$,'choose 1 to 20'),'chosen people cannot be empty');
select public.nv_appr_route_set('p100','tl','{"src":"leader"}',0,'القائد يراجع أولاً');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a006',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_appr_route_set('p100','tl',null,0,'سبب')$q$,'not allowed'),'a reader cannot change the route');
reset role;
update nv_collections set brand='x' where id='k100a';
select pg_temp.ok((select stage_index=0 and status='pending' from nv_approval_runs where asset_id='k100a'),'an edited asset starts again at stage 1');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a004',false);
select public.nv_approval_act('k100a',pg_temp.run('k100a'),'approve','مراجعة القائد');
reset role;select pg_temp.ok((select stage_index from nv_approval_runs where asset_id='k100a')=1,'the plan''s team leader (field account) passes stage 1 at once');
-- the whole final stage to chosen people
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a001',false);
select public.nv_appr_route_set('p100','final','{"src":"users","users":["00000000-0000-0000-0000-00000000a005"]}',0,'تغيير المعتمد للمشروع كله');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a003',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_approval_act('k100a',pg_temp.run('k100a'),'approve','x')$q$,'another approver'),'the old approver loses the pending asset at once');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a005',false);
select public.nv_approval_act('k100a',pg_temp.run('k100a'),'approve','المعتمد الجديد');
reset role;select pg_temp.ok((select status from nv_approval_runs where asset_id='k100a')='approved','the new person approves the pending asset without re-routing');
set role authenticated;
select pg_temp.ok(pg_temp.fails($q$select public.nv_approval_act('k100b',pg_temp.run('k100b'),'approve','x')$q$,'another approver'),'the setting of one project does not reach another project');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000a001',false);
select pg_temp.ok(jsonb_array_length(public.nv_appr_route_get('p100')->'log')=2,'every route change is in the log with its reason');
-- reset to default and swap a plan role
select public.nv_appr_route_set('p100','final',null,0,'رجوع للافتراضي');
select pg_temp.ok(public.nv_appr_route_get('p100')->'stages'->1->>'src'='approver','reset gives the last stage back to the plan approver');
select pg_temp.ok((public.nv_survey_role_swap('p100','approver','00000000-0000-0000-0000-00000000a003','00000000-0000-0000-0000-00000000a005','إجازة')->>'changed')::int=1,'one person is replaced by another as approver in every building of the project');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_role_swap('p100','approver',null,'00000000-0000-0000-0000-00000000a005','')$q$,'reason required'),'a swap needs a reason');
select pg_temp.ok(jsonb_array_length(public.nv_appr_routes()->'plan')>=1 and public.nv_appr_routes()->'cfg' ? 'p100','the approvals page gets the routes and plan roles');
select pg_temp.ok(public.nv_schema_level()->>'latest'>='075','the database status knows migration 075');
reset role;
