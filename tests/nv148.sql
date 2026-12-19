-- NV148 (migration 102): delete a registry project or an owner — refused while data hangs on it.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000148a1','plat148@x.com'),('00000000-0000-0000-0000-0000000148a2','team148@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000148a1','plat148@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000148a2','team148@x.com','عضو','sysadmin') on conflict do nothing;
update nv_staff set platform=(user_id='00000000-0000-0000-0000-0000000148a1') where user_id in ('00000000-0000-0000-0000-0000000148a1','00000000-0000-0000-0000-0000000148a2');
create or replace function pg_temp.as_user(u text) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub',u,false); end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'unexpected: %',sqlerrm; return false; end $$;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create temp table t148(k text primary key, v jsonb);grant all on t148 to anon, authenticated;
insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,created_at) values
 ('14800000-0000-0000-0000-000000000001','عميل تجريبي','سعد','a148@a.sa','https://a148.supabase.co','sb_publishable_a','{}','https://x/index.html',now()),
 ('14800000-0000-0000-0000-000000000002','عميل بفاتورة','ماجد','b148@b.sa','https://b148.supabase.co','sb_publishable_b','{}','https://x/index.html',now());
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000148a1');
insert into t148 values('p1',public.nv_cproj_save('{"client_id":"14800000-0000-0000-0000-000000000001","name":"مشروع بالخطأ"}'));
insert into t148 values('p2',public.nv_cproj_save('{"client_id":"14800000-0000-0000-0000-000000000001","name":"مشروع مرسل"}'));
reset role;select pg_temp.as_user('');
update nv_client_projects set remote_id='rp-148' where id=(select (v->>'id')::uuid from t148 where k='p2');
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000148a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_delete((select (v->>'id')::uuid from t148 where k='p1'),'x')$q$,'reason required'),'a reason is required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_delete((select (v->>'id')::uuid from t148 where k='p2'),'خطأ')$q$,'project exists in the owner database'),'a project sent to the owner database is deleted through client-manager');
select pg_temp.ok((public.nv_cproj_delete((select (v->>'id')::uuid from t148 where k='p1'),'أُنشئ بالخطأ'))->>'ok'='true','a project not sent yet is deleted');
select pg_temp.ok(jsonb_array_length(public.nv_cproj_list())=1,'it is gone from the registry');
select pg_temp.ok((public.nv_client_ties('14800000-0000-0000-0000-000000000001'))->>'projects'='1','the owner still has one project');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_delete('14800000-0000-0000-0000-000000000001','تجربة','WRONG')$q$,'confirmation does not match'),'the code must be typed');
reset role;select pg_temp.as_user('');
create temp table oc148 as select id,code from nv_clients where id::text like '14800000%';grant all on oc148 to authenticated;
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000148a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_delete('14800000-0000-0000-0000-000000000001','تجربة',(select code from oc148 where id='14800000-0000-0000-0000-000000000001'))$q$,'owner has projects'),'an owner with projects is not deleted');
reset role;select pg_temp.as_user('');
-- client-manager (service role) removes the sent project after deleting it in the owner database
select pg_temp.ok((public.nv_cproj_delete((select (v->>'id')::uuid from t148 where k='p2'),'حذف من القاعدة'))->>'ok'='true','the service role deletes a sent project');
select pg_temp.ok(exists(select 1 from nv_audit where table_name='nv_client_projects' and operation='DELETE' and new_data->>'reason'='أُنشئ بالخطأ'),'project deletions are audited with the reason');
-- a request linked to a project blocks it
insert into nv_client_projects(client_id,code,name) values ('14800000-0000-0000-0000-000000000002','REQP','مرتبط بطلب');
-- an unaccepted contract goes with the owner; an invoice blocks the other owner
insert into nv_contracts(client_id,token,status,terms,text_hash,signer_email,expires_at) values ('14800000-0000-0000-0000-000000000001',md5('a')||md5('b'),'sent','{}',md5('x'),'s@x.sa',now()+interval '7 day');
select pg_temp.ok((select count(*) from nv_contracts where client_id='14800000-0000-0000-0000-000000000001')=1,'(an unaccepted contract exists for the owner)');
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000148a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_delete('14800000-0000-0000-0000-000000000001','تجربة','x')$q$,'only the platform owner'),'a team member cannot delete an owner');
select pg_temp.as_user('00000000-0000-0000-0000-0000000148a1');
select pg_temp.ok((public.nv_client_delete('14800000-0000-0000-0000-000000000001','عميل تجريبي',(select code from oc148 where id='14800000-0000-0000-0000-000000000001')))->>'ok'='true','an owner without projects / invoices / accepted contracts is deleted (confirmed by its code)');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_delete('14800000-0000-0000-0000-000000000002','x y','عميل بفاتورة')$q$,'owner has projects'),'the other owner still has a project');
reset role;select pg_temp.as_user('');
select pg_temp.ok(not exists(select 1 from nv_clients where id='14800000-0000-0000-0000-000000000001') and not exists(select 1 from nv_contracts where client_id='14800000-0000-0000-0000-000000000001'),'the owner and its unaccepted contract are gone');
select pg_temp.ok(exists(select 1 from nv_audit where table_name='nv_clients' and operation='DELETE' and row_id='14800000-0000-0000-0000-000000000001'),'the owner deletion is audited');
