-- NV86 (migration 065): projects kept apart — a building in several projects, work recorded under its project,
-- closing / pausing one project stops writes only on its own buildings, delivery status per project.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values
 ('00000000-0000-0000-0000-0000000086a1','sys86@x.com'),('00000000-0000-0000-0000-0000000086a2','mgr86@x.com'),
 ('00000000-0000-0000-0000-0000000086a3','fa86@x.com'),('00000000-0000-0000-0000-0000000086a4','fb86@x.com'),
 ('00000000-0000-0000-0000-0000000086a5','aud86@x.com'),('00000000-0000-0000-0000-0000000086a6','rep86@x.com') on conflict do nothing;
insert into nv_subscription(id) values (1) on conflict do nothing;
update nv_subscription set stage='work',ends_at=now()+interval '30 days',max_projects=null,max_schools=null,max_assets=null,modules=null,signoff=true where id=1;
delete from nv_staff where email like '%86@x.com';
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000086a1','sys86@x.com','Admin 86','sysadmin'),
 ('00000000-0000-0000-0000-0000000086a2','mgr86@x.com','مدير 86','manager'),('00000000-0000-0000-0000-0000000086a5','aud86@x.com','مدقق 86','auditor'),
 ('00000000-0000-0000-0000-0000000086a6','rep86@x.com','ممثل 86','owner_rep');
insert into nv_employees(id,number,name,user_id) values ('e86a','8601','مشرف أ','00000000-0000-0000-0000-0000000086a3'),('e86b','8602','مشرف ب','00000000-0000-0000-0000-0000000086a4') on conflict do nothing;
insert into nv_categories(id,ar) values ('c86','فئة 86') on conflict do nothing;
insert into nv_types(id,cat,ar) values ('t86','c86','نوع 86') on conflict do nothing;
insert into nv_projects(id,code,name,kind) values ('p86a','P86A','مشروع أ','baseline'),('p86b','P86B','مشروع ب','baseline'),('p86v','P86V','تدقيق','validation'),('p86c','P86C','مشروع ج','baseline') on conflict do nothing;
insert into nv_schools(id,ident,name,project_id) values ('b86a','B86A','مبنى أ','p86a'),('b86b','B86B','مبنى ب','p86b'),('b86s','B86S','مبنى مشترك','p86a') on conflict do nothing;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.as_(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub',u,false) $$;
grant execute on function pg_temp.as_(text) to authenticated;
-- (1) a building joins its writing project; assets are recorded under the building's project
select pg_temp.ok((select count(*) from nv_project_buildings where school_id in ('b86a','b86b','b86s'))=3,'every building is linked to its writing project');
set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000086a3');
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at,project_id) values ('k86a1','e86a','b86a','c86','t86',now(),'p86b');
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k86s1','e86a','b86s','c86','t86',now());
select pg_temp.as_('00000000-0000-0000-0000-0000000086a4');
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k86b1','e86b','b86b','c86','t86',now());
reset role;
select pg_temp.ok((select project_id from nv_collections where id='k86a1')='p86a','an asset takes its building''s project, whatever the phone sends');
select pg_temp.ok((select project_id from nv_collections where id='k86b1')='p86b','the other project''s asset is recorded under it');
set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
update nv_collections set project_id='p86b', notes='تعديل' where id='k86a1';
reset role;
select pg_temp.ok((select project_id from nv_collections where id='k86a1')='p86a' and (select notes from nv_collections where id='k86a1')='تعديل','the project of an asset cannot be changed by an edit');
set role authenticated;

-- (2) validation projects only read; a building may be in several projects
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
select pg_temp.ok(pg_temp.fails($q$update nv_schools set project_id='p86v' where id='b86b'$q$,'validation project cannot own a building'),'a validation project never owns (writes) a building');
select pg_temp.ok((public.nv_project_link('p86v',array['b86s'],null)->>'added')::int=1,'the shared building joins the validation project');
select pg_temp.ok((select project_id from nv_schools where id='b86s')='p86a' and (select count(*) from nv_project_buildings where school_id='b86s')=2,'the shared building keeps its writing project and has two projects');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_link('p86c',array['b86b'],null)$q$,'building has an open writing project: P86B'),'a second writing project is refused while the first is open');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_save('{"id":"p86v","code":"P86V","name":"تدقيق","kind":"baseline"}')$q$,'kind locked'),'the type is locked once the project has buildings');

-- (3) acceptance test (c): closing project A does not touch project B of the same client
select public.nv_project_save('{"id":"p86a","code":"P86A","name":"مشروع أ","status":"closed"}');
select pg_temp.ok((select closed_at from nv_projects where id='p86a') is not null,'closing records the date');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a3');
select pg_temp.ok(pg_temp.fails($q$insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k86a2','e86a','b86a','c86','t86',now())$q$,'project closed'),'the supervisor of A cannot add an asset in A');
select pg_temp.ok(pg_temp.fails($q$update nv_collections set notes='بعد الإغلاق' where id='k86a1'$q$,'project closed'),'nor change one');
select pg_temp.ok(pg_temp.fails($q$select public.nv_room_mark('b86a','1','101','',true)$q$,'project closed'),'nor mark a room done in A');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a4');
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k86b2','e86b','b86b','c86','t86',now());
update nv_collections set notes='يعمل' where id='k86b1';
select pg_temp.ok((select count(*) from nv_collections where school_id='b86b')=2 and (select notes from nv_collections where id='k86b1')='يعمل','the supervisor of B keeps working in B');
select public.nv_room_mark('b86b','1','101','',true);
select pg_temp.ok(exists(select 1 from nv_room_done where school_id='b86b'),'and marks rooms in B');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
select pg_temp.ok(pg_temp.fails($q$update nv_schools set name='تغيير' where id='b86a'$q$,'project closed'),'the manager cannot change a building of the closed project');
select pg_temp.ok(pg_temp.fails($q$delete from nv_collections where id='k86a1'$q$,'project closed'),'nor delete its assets');
select pg_temp.ok((select count(*) from nv_collections where project_id='p86a')=2 and not exists(select 1 from nv_collections where project_id='p86a' and school_id='b86b'),'A''s delivery data hold only A''s assets');
select pg_temp.ok((select count(*) from nv_collections where project_id='p86b')=2,'B''s delivery data hold only B''s assets');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a5');
reset role;
update nv_staff set projects=array['p86v'] where email='aud86@x.com';
set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000086a5');
select pg_temp.ok((select array_agg(id order by id) from nv_schools where id like 'b86%')=array['b86s'],'an auditor on the validation project sees only its shared building');
select pg_temp.ok((select count(*) from nv_collections where school_id='b86s')=1,'and reads its register after A is closed');

-- (4) a new writing project takes over a building of the closed project; A keeps its history
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
select pg_temp.ok((public.nv_project_link('p86c',array['b86a'],null)->>'added')::int=1,'a new project takes a building whose project is closed');
select pg_temp.ok((select project_id from nv_schools where id='b86a')='p86c' and exists(select 1 from nv_project_buildings where project_id='p86a' and school_id='b86a'),'the building writes under the new project, the closed one keeps its link');
select pg_temp.ok((select project_id from nv_collections where id='k86a1')='p86a','assets recorded under A stay A''s');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a3');
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k86a3','e86a','b86a','c86','t86',now());
reset role;
select pg_temp.ok((select project_id from nv_collections where id='k86a3')='p86c','new work in that building belongs to the new project');
set role authenticated;

-- (5) moving a building between two OPEN projects moves its assets, without restarting their approval
reset role;
insert into nv_projects(id,code,name) values ('p86d','P86D','مشروع د') on conflict do nothing;
set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
create temp table r86 as select asset_id, revision from nv_approval_runs where asset_id in ('k86b1','k86b2');
update nv_schools set project_id='p86d' where id='b86b';
select pg_temp.ok((select count(*) from nv_collections where school_id='b86b' and project_id='p86d')=2 and not exists(select 1 from nv_project_buildings where project_id='p86b' and school_id='b86b'),'moving from an open project moves the assets and the link');
select pg_temp.ok(not exists(select 1 from r86 r join nv_approval_runs a using(asset_id) where a.revision<>r.revision),'the approval of the moved assets is not restarted');

-- (6) paused also stops writes; reopening allows them again
select public.nv_project_save('{"id":"p86d","code":"P86D","name":"مشروع د","status":"paused"}');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a4');
select pg_temp.ok(pg_temp.fails($q$update nv_collections set notes='موقوف' where id='k86b1'$q$,'project closed'),'a paused project accepts no field work');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
select public.nv_project_save('{"id":"p86d","code":"P86D","name":"مشروع د","status":"active"}');
select pg_temp.as_('00000000-0000-0000-0000-0000000086a4');
update nv_collections set notes='استؤنف' where id='k86b1';
reset role;
select pg_temp.ok((select notes from nv_collections where id='k86b1')='استؤنف','work resumes when the project is active again');
set role authenticated;

-- (7) delivery status per project: the team marks ready / submitted, only the client's sign-off accepts
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
select pg_temp.ok((public.nv_project_delivery('p86a','submitted','حزمة أ')->>'delivery_status')='submitted','the team submits the delivery of A');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_delivery('p86a','accepted','')$q$,'invalid delivery status'),'the team cannot mark its own delivery accepted');
reset role;
insert into nv_signoffs(kind,ref,decision,note) values ('project','p86a','approved','تم');
set role authenticated;
select pg_temp.ok((select delivery_status from nv_projects where id='p86a')='accepted' and (select delivery_status from nv_projects where id='p86d')='not_started','the client''s sign-off accepts A only');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_delivery('p86a','ready','')$q$,'delivery already accepted'),'an accepted delivery is not reopened by the team');

-- (8) a project with buildings or recorded assets is not deleted; the system Admin can still correct a closed project
select pg_temp.as_('00000000-0000-0000-0000-0000000086a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_delete('p86a')$q$,'project has buildings'),'a project with recorded assets cannot be deleted');
update nv_collections set notes='تصحيح المدير' where id='k86a1';
reset role;
select pg_temp.ok((select notes from nv_collections where id='k86a1')='تصحيح المدير','the system Admin may correct a closed project');
set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000086a2');
select pg_temp.ok(exists(select 1 from jsonb_array_elements(public.nv_schema_level()->'items') x where x->>'m'='065' and (x->>'ok')::boolean),'the database status card knows 065');
reset role;
-- clean up
delete from nv_room_done where school_id like 'b86%';
delete from nv_signoffs where ref like 'p86%';
update nv_projects set status='active' where id like 'p86%';
select set_config('solvix.delete_reason','test cleanup',false);delete from nv_collections where id like 'k86%';
delete from nv_schools where id like 'b86%';
delete from nv_projects where id like 'p86%';
delete from nv_staff where email like '%86@x.com';
