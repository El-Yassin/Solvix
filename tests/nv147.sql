-- NV147 (migration 101): the project code comes from the owner's code, is given by the server and never changes.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000147a1','plat147@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000147a1','plat147@x.com','مالك المنصة','sysadmin') on conflict do nothing;
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000147a1';
create or replace function pg_temp.as_user(u text) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub',u,false); end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'unexpected: %',sqlerrm; return false; end $$;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create temp table t147(k text primary key, v jsonb);grant all on t147 to anon, authenticated;
insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,created_at) values
 ('14700000-0000-0000-0000-000000000001','شركة الرواد','سعد','a147@a.sa','https://a147.supabase.co','sb_publishable_a','{}','https://x/index.html',now()-interval '2 day'),
 ('14700000-0000-0000-0000-000000000002','مؤسسة النخبة','ماجد','b147@b.sa','https://b147.supabase.co','sb_publishable_b','{}','https://x/index.html',now()-interval '1 day');
create temp table oc as select id,code from nv_clients where id::text like '14700000%';grant all on oc to authenticated;
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000147a1');
select pg_temp.ok(public.nv_cproj_code_preview('14700000-0000-0000-0000-000000000001')=(select code from oc where id='14700000-0000-0000-0000-000000000001')||'-P01','the window shows the next code before saving');
insert into t147 values('p1',public.nv_cproj_save('{"client_id":"14700000-0000-0000-0000-000000000001","code":"RYD-01","name":"حصر الرياض"}'));
insert into t147 values('p2',public.nv_cproj_save('{"client_id":"14700000-0000-0000-0000-000000000001","name":"تدقيق الرياض","kind":"validation"}'));
insert into t147 values('q1',public.nv_cproj_save('{"client_id":"14700000-0000-0000-0000-000000000002","name":"حصر النخبة"}'));
select pg_temp.ok((select v->>'code' from t147 where k='p1')=(select code from oc where id='14700000-0000-0000-0000-000000000001')||'-P01','a code typed by the page is ignored: <owner code>-P01');
select pg_temp.ok((select v->>'code' from t147 where k='p2')=(select code from oc where id='14700000-0000-0000-0000-000000000001')||'-P02','the next project of the same owner gets -P02');
select pg_temp.ok((select v->>'code' from t147 where k='q1')=(select code from oc where id='14700000-0000-0000-0000-000000000002')||'-P01','another owner starts again at -P01');
insert into t147 values('p1b',public.nv_cproj_save(jsonb_build_object('id',(select v->>'id' from t147 where k='p1'),'code','NEW-CODE','name','حصر الرياض — معدل')));
select pg_temp.ok((select v->>'code' from t147 where k='p1b')=(select v->>'code' from t147 where k='p1') and (select v->>'name' from t147 where k='p1b')='حصر الرياض — معدل','editing changes the name, never the code');
select pg_temp.ok(pg_temp.fails($q$update nv_client_projects set code='X-1' where id=(select (v->>'id')::uuid from t147 where k='p1')$q$,'project code is fixed|permission denied'),'a direct change of the code is refused');
reset role;select pg_temp.as_user('');
select pg_temp.ok(pg_temp.fails($q$update nv_client_projects set code='X-1' where id=(select (v->>'id')::uuid from t147 where k='p1')$q$,'project code is fixed'),'even the service role cannot change a saved code');
-- the service role keeps the code of a project that already exists in the owner's database (projects_sync)
insert into nv_client_projects(client_id,code,name) values ('14700000-0000-0000-0000-000000000001','OLD-QSM','مشروع قديم');
select pg_temp.ok(exists(select 1 from nv_client_projects where code='OLD-QSM'),'sync keeps the code of an existing project');
-- changing the owner code leaves the existing project codes and starts new ones from the new code
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000147a1');
select public.nv_client_set_code('14700000-0000-0000-0000-000000000001','RWD');
insert into t147 values('p3',public.nv_cproj_save('{"client_id":"14700000-0000-0000-0000-000000000001","name":"مشروع ثالث"}'));
select pg_temp.ok((select v->>'code' from t147 where k='p3')='RWD-P03' and (select x->>'code' from jsonb_array_elements(public.nv_cproj_list()) x where x->>'id'=(select v->>'id' from t147 where k='p1'))=(select code from oc where id='14700000-0000-0000-0000-000000000001')||'-P01','a new owner code is used for new projects only; old codes stay');
reset role;select pg_temp.as_user('');
-- client database: a project that came from the platform keeps its code
insert into nv_projects(id,code,name,owner_code) values ('p147','CL-0009-P01','من المنصة','CL-0009'),('p147b','LOCAL-1','محلي',null);
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000147b1','own147@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000147b1','own147@x.com','مالك','owner') on conflict do nothing;
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000147b1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_save('{"id":"p147","code":"CHANGED","name":"من المنصة"}')$q$,'project code is fixed'),'the owner cannot change the code of a platform project');
select public.nv_project_save('{"id":"p147b","code":"LOCAL-2","name":"محلي"}');
select pg_temp.ok((select code from nv_projects where id='p147b')='LOCAL-2','a project made inside the owner database stays editable');
reset role;select pg_temp.as_user('');
update nv_projects set code='CL-0009-P01X' where id='p147';
select pg_temp.ok((select code from nv_projects where id='p147')='CL-0009-P01X','client-manager (service role) may still write it');
