-- NV143 (migration 100): logos and the client's handover sign-off per project.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.as_(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub',u,false) $$;
-- fixtures: client representative of both projects; project A follows the contract, project B is set on its own
delete from nv_signoffs where ref like '%143%';
select set_config('solvix.delete_reason','test cleanup',false);
delete from nv_schools where id like 's143%'; delete from nv_projects where id like 'p143%';
delete from nv_client_projects where client_id='14300000-0000-0000-0000-000000000001'; delete from nv_clients where id='14300000-0000-0000-0000-000000000001';
delete from nv_staff where email like '%@x143.test'; delete from auth.users where email like '%@x143.test';
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000143a1','plat@x143.test'),('00000000-0000-0000-0000-0000000143a2','cli@x143.test');
update nv_staff set platform=false;
insert into nv_staff(user_id,email,name,role,platform) values ('00000000-0000-0000-0000-0000000143a1','plat@x143.test','مالك المنصة','sysadmin',true);
insert into nv_staff(user_id,email,name,role,projects) values ('00000000-0000-0000-0000-0000000143a2','cli@x143.test','ممثل العميل','client',array['p143a','p143b']);
insert into nv_projects(id,code,name) values ('p143a','P143A','مشروع أ'),('p143b','P143B','مشروع ب');
insert into nv_schools(id,ident,name,status,project_id,completed_at) values ('s143a','B143A','مبنى أ','active','p143a',now()),('s143b','B143B','مبنى ب','active','p143b',now());
update nv_subscription set signoff=false, ends_at=now()+interval '30 days', modules=null, stage='work' where id=1;

-- ---- client database: the project setting wins over the contract
select pg_temp.ok(pg_temp.fails($q$update nv_projects set logos='{"owner":"not an image"}' where id='p143a'$q$,'nv_projects_logos_ok'),'project logos are checked like the report logos');
update nv_projects set logos='{"owner":"data:image/png;base64,AAAA","names":{"owner":"أمانة القصيم"}}', signoff=true where id='p143b';
set role authenticated; select pg_temp.as_('00000000-0000-0000-0000-0000000143a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('building','s143a','approved','')$q$,'sign-off not in contract'),'project A follows the contract (off): refused');
select pg_temp.ok((public.nv_signoff_act('building','s143b','approved','مطابق')->>'decision')='approved','project B has sign-off on: its building is approved');
select pg_temp.ok((public.nv_signoff_act('project','p143b','approved','')->>'decision')='approved','project B itself is approved');
select pg_temp.ok(public.nv_signoff_list()->'projects'='{"p143a":false,"p143b":true}'::jsonb and (public.nv_signoff_list()->>'default')='false' and (public.nv_signoff_list()->>'enabled')='true',
  'the list gives the contract default, the value of each project and «enabled» when any project allows it');
reset role;
update nv_subscription set signoff=true where id=1; update nv_projects set signoff=false where id='p143b';
set role authenticated; select pg_temp.as_('00000000-0000-0000-0000-0000000143a2');
select pg_temp.ok((public.nv_signoff_act('building','s143a','approved','')->>'decision')='approved','contract on: project A (no own value) follows it');
select pg_temp.ok(pg_temp.fails($q$select public.nv_signoff_act('building','s143b','rejected','سبب')$q$,'sign-off not in contract'),'project B turned off on its own: refused even with the contract on');
reset role;

-- ---- provider database: the registry keeps logos / sign-off per project
insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url) values
 ('14300000-0000-0000-0000-000000000001','شركة 143','سعد','a@x143.test','https://a143.supabase.co','sb_publishable_a','{}','https://x/index.html') on conflict (id) do nothing;
set role authenticated; select pg_temp.as_('00000000-0000-0000-0000-0000000143a1');
create temp table t143(v jsonb); grant all on t143 to authenticated;
insert into t143 select public.nv_cproj_save('{"client_id":"14300000-0000-0000-0000-000000000001","code":"BR-1","name":"مشروع الشعارات"}');
select pg_temp.ok((public.nv_cproj_brand((select (v->>'id')::uuid from t143),'{"consultant":"data:image/png;base64,BBBB","names":{"consultant":"الاستشاري"}}','on')->>'signoff')='true','the platform owner saves the project logos and turns its sign-off on');
reset role;
select pg_temp.ok((select logos->>'consultant' from nv_client_projects where id=(select (v->>'id')::uuid from t143))='data:image/png;base64,BBBB'
  and (select sync_status from nv_client_projects where id=(select (v->>'id')::uuid from t143))='pending','stored and marked to be sent to the owner''s database');
set role authenticated; select pg_temp.as_('00000000-0000-0000-0000-0000000143a1');
select pg_temp.ok((public.nv_cproj_brand((select (v->>'id')::uuid from t143),'{"names":{"owner":"اسم بلا شعار"}}','default')->'logos')='null'::jsonb,'names without any logo = no project logos; «default» = follow the contract');
reset role;
select pg_temp.ok((select signoff from nv_client_projects where id=(select (v->>'id')::uuid from t143)) is null,'«default» stores null');
set role authenticated; select pg_temp.as_('00000000-0000-0000-0000-0000000143a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_brand((select (v->>'id')::uuid from t143),'{"owner":"x"}','on')$q$,'invalid logos'),'bad logos refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_brand((select (v->>'id')::uuid from t143),null,'maybe')$q$,'invalid sign-off'),'bad sign-off value refused');
select pg_temp.as_('00000000-0000-0000-0000-0000000143a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_cproj_brand((select (v->>'id')::uuid from t143),null,'on')$q$,'only the platform owner'),'another account cannot change it');
reset role;
-- cleanup
delete from nv_signoffs where ref like '%143%';
delete from nv_client_projects where client_id='14300000-0000-0000-0000-000000000001'; delete from nv_clients where id='14300000-0000-0000-0000-000000000001';
delete from nv_schools where id like 's143%'; delete from nv_projects where id like 'p143%';
delete from nv_staff where email like '%@x143.test'; delete from auth.users where email like '%@x143.test'; update nv_subscription set signoff=false where id=1;
