-- NV122 (migration 087): «خريطة المنصة» — flowcharts readable / editable only by the platform owner.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000122a1','sys122@x.com'),('00000000-0000-0000-0000-0000000122a2','adm122@x.com'),('00000000-0000-0000-0000-0000000122a3','own122@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000122a1','sys122@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000122a2','adm122@x.com','','sysadmin'),('00000000-0000-0000-0000-0000000122a3','own122@x.com','','owner') on conflict do nothing;
update nv_staff set platform=(user_id='00000000-0000-0000-0000-0000000122a1') where user_id in ('00000000-0000-0000-0000-0000000122a1','00000000-0000-0000-0000-0000000122a2');
select pg_temp.ok((select count(*) from nv_plat_maps)=0,'a database without clients gets the table but no built-in charts');
insert into nv_clients(id,name,contact_name,email,plan,project_url,publishable_key,credential_cipher,portal_url)
 values ('12212212-0122-0122-0122-012212212212','شركة الخريطة','منى','m@t122.test','yearly','https://t122.supabase.co','sb_publishable_x','{}','https://p.example/');
\i migrations/087_platform_map.sql
select pg_temp.ok((select count(*) from nv_plat_maps where builtin)=9,'the platform project gets the 9 built-in charts');
select pg_temp.ok((select count(*) from nv_plat_map_vers)=9,'each built-in chart has its first version');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000122a1',false);
select pg_temp.ok(jsonb_array_length(public.nv_pmap_list())=9 and public.nv_pmap_list()->0->>'id'='journey','the platform owner reads every chart, the journey first');
select pg_temp.ok(pg_temp.fails($q$select * from nv_plat_maps$q$,'permission denied'),'the table is not readable directly');
select pg_temp.ok(pg_temp.fails($q$select public.nv_pmap_save('{"id":"sales","title":"","body":"x"}')$q$,'title required'),'a title is required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_pmap_save('{"id":"sales","title":"t","body":"  "}')$q$,'chart text required'),'the chart text is required');
select pg_temp.ok((public.nv_pmap_save('{"id":"sales","title":"البيع","body":"flowchart TD\n A-->B","base":1,"grp":"sales","ord":20}')->>'ver')::int=2,'an edit makes version 2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_pmap_save('{"id":"sales","title":"قديم","body":"flowchart TD\n A-->C","base":1}')$q$,'version conflict'),'saving from a stale version is refused');
select pg_temp.ok(jsonb_array_length(public.nv_pmap_versions('sales'))=2 and public.nv_pmap_versions('sales')->0->>'by_name'='مالك المنصة','versions newest first with the editor name');
select pg_temp.ok((public.nv_pmap_restore('sales',1)->>'ver')::int=3,'restoring version 1 makes version 3');
select pg_temp.ok((select e->>'title' from jsonb_array_elements(public.nv_pmap_list()) e where e->>'id'='sales')='البيع وإنشاء المشاريع','the restored text is current again');
select pg_temp.ok(length(public.nv_pmap_save('{"title":"مخططي","body":"flowchart LR\n X-->Y","grp":"mine"}')->>'id')=11,'a new chart of the owner');
select public.nv_pmap_archive('journey',true);
select pg_temp.ok((select (e->>'archived')::boolean from jsonb_array_elements(public.nv_pmap_list()) e where e->>'id'='journey'),'a chart can be archived (kept, hidden)');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000122a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_pmap_list()$q$,'only the platform owner'),'another Admin (not the platform owner) is refused');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000122a3',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_pmap_save('{"title":"x","body":"y"}')$q$,'only the platform owner'),'a client project owner is refused');
reset role;
select pg_temp.ok(pg_temp.fails($q$set role anon; select public.nv_pmap_list()$q$,'permission denied'),'anon cannot call it');
reset role;
\i migrations/087_platform_map.sql
select pg_temp.ok((select ver from nv_plat_maps where id='sales')=3 and (select edited from nv_plat_maps where id='sales'),'a re-run keeps a chart the owner edited');
select pg_temp.ok((select count(*) from nv_plat_maps)=10,'a re-run adds nothing twice');
delete from nv_clients where id='12212212-0122-0122-0122-012212212212';
