-- NV98 (migration 073): the owner's code and the platform's projects registry with the per-project agreement.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000098a1','plat98@x.com'),('00000000-0000-0000-0000-0000000098a2','team98@x.com'),('00000000-0000-0000-0000-0000000098a3','view98@x.com'),('00000000-0000-0000-0000-0000000098a4','own98@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000098a1','plat98@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000098a2','team98@x.com','عضو الفريق','sysadmin'),('00000000-0000-0000-0000-0000000098a3','view98@x.com','مشاهد','sysadmin'),('00000000-0000-0000-0000-0000000098a4','own98@x.com','مالك مشروع','owner') on conflict do nothing;
update nv_staff set platform=(user_id='00000000-0000-0000-0000-0000000098a1') where user_id in ('00000000-0000-0000-0000-0000000098a1','00000000-0000-0000-0000-0000000098a2','00000000-0000-0000-0000-0000000098a3');
create or replace function pg_temp.as_user(u text) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub',u,false); end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'unexpected: %',sqlerrm; return false; end $$;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create temp table t98(k text primary key, v jsonb);grant all on t98 to anon, authenticated;
-- owners: the code is given automatically in order
insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,created_at) values
 ('98000000-0000-0000-0000-000000000001','شركة الرواد','سعد','a@a.sa','https://a98.supabase.co','sb_publishable_a','{}','https://x/index.html',now()-interval '2 day'),
 ('98000000-0000-0000-0000-000000000002','مؤسسة النخبة','ماجد','b@b.sa','https://b98.supabase.co','sb_publishable_b','{}','https://x/index.html',now()-interval '1 day');
select pg_temp.ok((select string_agg(code,',' order by created_at) from nv_clients where id::text like '98000000%')='CL-0001,CL-0002','owner codes given automatically: CL-0001, CL-0002');
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000098a1');
select pg_temp.ok(public.nv_client_set_code('98000000-0000-0000-0000-000000000002','NKB')='NKB','the platform owner changes an owner code');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_set_code('98000000-0000-0000-0000-000000000001','nkb')$q$,'owner code in use'),'owner codes are unique (any case)');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_set_code('98000000-0000-0000-0000-000000000001','ك ود')$q$,'invalid owner code'),'owner code format checked');
-- projects: an owner is required
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_save('{"code":"P1","name":"حصر"}')$q$,'owner required'),'a project needs a registered owner');
insert into t98 values('p1',public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000001","code":"RYD-01","name":"حصر مدارس الرياض","kind":"baseline","starts_on":"2027-01-01","ends_on":"2027-06-30"}'));
insert into t98 values('p2',public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000001","code":"RYD-02","name":"تدقيق الرياض","kind":"validation"}'));
insert into t98 values('p3',public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000002","code":"RYD-01","name":"حصر النخبة"}'));
select pg_temp.ok((select v->>'client_code'='CL-0001' and v->>'client_name'='شركة الرواد' and v->>'sync_status'='pending' from t98 where k='p1'),'a project carries its owner name and code');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000001","code":"ryd-01","name":"مكرر"}')$q$,'project code in use'),'project codes are unique per owner');
select pg_temp.ok((select v->>'code'='RYD-01' from t98 where k='p3'),'the same code is allowed for another owner');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000001","code":"X1","name":"م","kind":"other"}')$q$,'invalid project kind'),'kind checked');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000001","code":"X1","name":"م","starts_on":"2027-02-01","ends_on":"2027-01-01"}')$q$,'end before start'),'dates checked');
select pg_temp.ok(jsonb_array_length(public.nv_cproj_list())=3,'the platform owner lists every project of every owner');
select pg_temp.ok((select count(*)=2 from jsonb_array_elements(public.nv_cproj_list()) x where x->>'client_code'='CL-0001'),'filter by owner code: 2 projects of CL-0001');
-- edit: the owner cannot change
select pg_temp.ok((public.nv_cproj_save(jsonb_build_object('id',(select v->>'id' from t98 where k='p1'),'client_id','98000000-0000-0000-0000-000000000002','code','RYD-01','name','حصر مدارس الرياض — المرحلة 1','kind','baseline')))->>'client_id'='98000000-0000-0000-0000-000000000001','editing keeps the owner');
-- the agreement
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),'{"bad":1}')$q$,'invalid agreement'),'unknown agreement keys refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),'{"ok":{"approver":true}}',true,'سعد')$q$,'agreement incomplete'),'approval needs all six items');
select public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),'{"ok":{"approver":true,"levels":true,"scope":true,"kind":true,"owner":true,"other":true},"approver":{"name":"م. خالد","title":"مدير الصيانة"},"levels":{"n":4},"scope":{"incl":"التكييف\nالكهرباء"},"kind_note":"حصر أولي لكل المدارس","owner":{"rep":"سعد"},"other":{"notes":"تسليم أسبوعي"}}');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),(select v->'agreement' from t98 where k='p1')||'{"ok":{"approver":true,"levels":true,"scope":true,"kind":true,"owner":true,"other":true}}',true,'')$q$,'approver name required'),'approval needs a name');
insert into t98 values('a1',public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),'{"ok":{"approver":true,"levels":true,"scope":true,"kind":true,"owner":true,"other":true},"approver":{"name":"م. خالد","title":"مدير الصيانة"},"levels":{"n":4},"scope":{"incl":"التكييف\nالكهرباء"},"kind_note":"حصر أولي لكل المدارس","owner":{"rep":"سعد"},"other":{"notes":"تسليم أسبوعي"}}',true,'سعد العتيبي'));
select pg_temp.ok((select v->'agreement'->>'agreed_by'='سعد العتيبي' and v->'agreement'->>'agreed_at' is not null from t98 where k='a1'),'agreement approved with name and time (set by the server)');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_save(jsonb_build_object('id',(select v->>'id' from t98 where k='p1'),'code','RYD-01','name','حصر','kind','validation'))$q$,'kind locked'),'after approval the kind is locked');
select pg_temp.ok((public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),(select v->'agreement' from t98 where k='a1')))->'agreement'->>'agreed_at' is not null,'saving the same agreement keeps the approval');
select pg_temp.ok((public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),((select v->'agreement' from t98 where k='a1')-'agreed_at'-'agreed_by')||'{"kind_note":"تغيّر"}'))->'agreement'->>'agreed_at' is null,'changing an approved agreement reopens it');
select pg_temp.ok((public.nv_cproj_agreement((select (v->>'id')::uuid from t98 where k='p1'),'{"agreed_at":"2020-01-01","agreed_by":"x"}'))->'agreement'->>'agreed_by' is null,'the client cannot write agreed_at / agreed_by');
-- platform team: a member limited to one owner; a viewer cannot write
select public.nv_plat_team_set('00000000-0000-0000-0000-0000000098a2','{"clients":"edit"}'::jsonb,array['98000000-0000-0000-0000-000000000002'::uuid]);
select public.nv_plat_team_set('00000000-0000-0000-0000-0000000098a3','{"clients":"view"}'::jsonb,null);
select pg_temp.as_user('00000000-0000-0000-0000-0000000098a2');
select pg_temp.ok(jsonb_array_length(public.nv_cproj_list())=1,'a team member sees only the projects of his owners');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000001","code":"T1","name":"ممنوع"}')$q$,'only the platform owner'),'a team member cannot create for another owner');
select pg_temp.ok((public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000002","code":"T2","name":"مسموح"}'))->>'code'='T2','a team member creates for his owner');
select pg_temp.as_user('00000000-0000-0000-0000-0000000098a3');
select pg_temp.ok(jsonb_array_length(public.nv_cproj_list())=4,'a viewer lists');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_save('{"client_id":"98000000-0000-0000-0000-000000000002","code":"T3","name":"لا"}')$q$,'only the platform owner'),'a viewer cannot write');
select pg_temp.as_user('00000000-0000-0000-0000-0000000098a4');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_list()$q$,'only the platform owner'),'a client account cannot read the registry');
select pg_temp.ok(pg_temp.fails($q$select * from nv_client_projects$q$,'permission denied'),'no direct table access');
reset role;
-- client database side: the agreement column on nv_projects
insert into nv_projects(code,name,agreement,owner_code) values ('C98','مشروع العميل','{"agreed_by":"سعد"}','CL-0001');
select pg_temp.ok((select agreement->>'agreed_by'='سعد' and owner_code='CL-0001' from nv_projects where code='C98'),'client database: nv_projects keeps the pushed agreement and owner code');
select pg_temp.ok(pg_temp.fails($q$insert into nv_projects(code,name,agreement) values ('C99','x','[1]')$q$,'agreement_chk'),'client database: agreement must be an object');
