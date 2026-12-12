-- NV101 (migration 076): approval stages per project — add / remove stages, waiting assets keep their place.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-00000000b001','own101@x.com'),('00000000-0000-0000-0000-00000000b002','mgr101@x.com'),('00000000-0000-0000-0000-00000000b003','rd101@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-00000000b001','own101@x.com','مالك','owner'),('00000000-0000-0000-0000-00000000b002','mgr101@x.com','مدير','manager'),('00000000-0000-0000-0000-00000000b003','rd101@x.com','قارئ','reader') on conflict do nothing;
insert into nv_employees(id,number,name) values ('e101','10101','مقيم 101') on conflict do nothing;
insert into nv_categories(id,ar) values ('c101','فئة 101') on conflict do nothing;
insert into nv_types(id,cat,ar) values ('t101','c101','نوع 101') on conflict do nothing;
insert into nv_projects(id,code,name,kind) values ('p101','P101','مشروع 101','baseline'),('p101b','P101B','مشروع آخر','baseline') on conflict do nothing;
insert into nv_schools(id,ident,name,project_id) values ('b101','B101','مبنى 101','p101'),('b101b','B101B','مبنى آخر','p101b') on conflict do nothing;
update nv_approval_paths set active=false where active;
insert into nv_approval_paths(name,stages,active) values('العام','[{"id":"a","name":"مراجعة","roles":["owner"],"users":[]},{"id":"z","name":"نهائي","roles":["owner","manager"],"users":[]}]',true);
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.st(a text) returns text language sql security definer as $$ select (select v->>'id' from jsonb_array_elements(p.stages) with ordinality x(v,o) where o-1=r.stage_index) from nv_approval_runs r join nv_approval_paths p on p.id=r.path_id where r.asset_id=a $$;
create or replace function pg_temp.rev(a text) returns bigint language sql security definer as $$ select revision from nv_approval_runs where asset_id=a $$;
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k101a','e101','b101','c101','t101',now()),('k101z','e101','b101','c101','t101',now()),('k101b','e101','b101b','c101','t101',now());
update nv_approval_runs set stage_index=1 where asset_id='k101z';
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000b001',false);
select pg_temp.ok(public.nv_appr_route_get('p101')->>'own'='false','a project starts on the general path');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_path_set('p101','[{"id":"a","name":"x","roles":["owner"],"users":[]}]','')$q$,'reason required'),'a reason is required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_path_set('','[{"id":"a","name":"x","roles":["owner"],"users":[]}]','سبب')$q$,'choose a project'),'buildings without a project keep the general path');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_path_set('p101','[{"id":"a","name":"x","roles":[],"users":[]}]','سبب')$q$,'requires an owner'),'a stage with nobody responsible is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_path_set('p101','[{"id":"a","name":"x","roles":["owner"],"users":[]},{"id":"a","name":"y","roles":["owner"],"users":[]}]','سبب')$q$,'duplicate'),'two stages with one id are refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_path_set('p101','[]','سبب')$q$,'1 to 8'),'at least one stage');
-- + a quality stage in the middle
select pg_temp.ok((public.nv_project_path_set('p101','[{"id":"a","name":"مراجعة","roles":["owner"],"users":[]},{"id":"q","name":"الجودة","roles":[],"users":[],"owner":{"src":"users","users":["00000000-0000-0000-0000-00000000b002"]}},{"id":"z","name":"نهائي","roles":["owner","manager"],"users":[]}]','إضافة مرحلة الجودة')->>'moved')::int=2,'adding a stage moves the project''s 2 waiting assets to its own path');
select pg_temp.ok(pg_temp.st('k101a')='a' and pg_temp.st('k101z')='z','each waiting asset keeps its stage');
select pg_temp.ok(pg_temp.st('k101b')='a' and public.nv_appr_route_get('p101b')->>'own'='false','another project is not touched');
select pg_temp.ok(jsonb_array_length(public.nv_appr_route_get('p101')->'stages')=3 and public.nv_appr_route_get('p101')->'stages'->1->>'src'='users','the project route shows 3 stages, the new one owned by the chosen person');
select public.nv_approval_act('k101a',pg_temp.rev('k101a'),'approve','ok');
select pg_temp.ok(pg_temp.st('k101a')='q','approving stage 1 leads to the added stage');
select pg_temp.ok(pg_temp.fails($q$select public.nv_approval_act('k101a',pg_temp.rev('k101a'),'approve','x')$q$,'another approver'),'only the chosen person passes the added stage');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000b002',false);
select public.nv_approval_act('k101a',pg_temp.rev('k101a'),'approve','الجودة');
select pg_temp.ok(pg_temp.st('k101a')='z','the chosen person approves the added stage');
-- − remove the last stage: waiting assets at it go to the new last stage
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000b001',false);
select public.nv_project_path_set('p101','[{"id":"a","name":"مراجعة","roles":["owner"],"users":[]},{"id":"q","name":"الجودة","roles":[],"users":[]}]','حذف المرحلة النهائية',(select (public.nv_appr_route_get('p101')->'path'->>'id')::uuid));
select pg_temp.ok(pg_temp.st('k101a')='q' and pg_temp.st('k101z')='q','assets at a removed stage go to the stage that is now last');
select pg_temp.ok(public.nv_appr_route_get('p101')->'stages'->1->>'src'='users','the kept stage keeps its owner');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_path_set('p101','[{"id":"a","name":"x","roles":["owner"],"users":[]}]','سبب','00000000-0000-0000-0000-000000000000')$q$,'CONFLICT'),'an edit from an old copy is refused');
-- new asset of the project starts on its path
reset role;
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k101n','e101','b101','c101','t101',now());
select pg_temp.ok((select p.project_id='p101' from nv_approval_runs r join nv_approval_paths p on p.id=r.path_id where r.asset_id='k101n'),'a new asset of the project starts on the project''s path');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000b001',false);
-- the general editor does not deactivate project paths
select public.nv_approval_path_save('العام 2','[{"id":"a","name":"مراجعة","roles":["owner"],"users":[]}]','{}',false,'');
select pg_temp.ok((select count(*) from nv_approval_paths where active and project_id='p101')=1,'saving the general path keeps the project''s own path');
select pg_temp.ok((select (x->'p101'->>'own')::boolean and jsonb_array_length(x->'p101'->'stages')=2 and not (x->''->>'own')::boolean from public.nv_appr_route_summary() x),'the summary gives each project its stages');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000b003',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_path_set('p101','[{"id":"a","name":"x","roles":["owner"],"users":[]}]','سبب')$q$,'not allowed'),'a reader cannot change the stages');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000b001',false);
-- back to the general path
select public.nv_project_path_reset('p101','رجوع للعام');
select pg_temp.ok(public.nv_appr_route_get('p101')->>'own'='false' and pg_temp.st('k101a')='a' and pg_temp.st('k101z')='a','reset: back to the general path, waiting assets at the matching stage (or its first)');
select pg_temp.ok(jsonb_array_length(public.nv_appr_route_get('p101')->'log')>=3,'every stage change is in the project log');
select pg_temp.ok(public.nv_schema_level()->>'latest'>='076','the database status knows migration 076');
reset role;
