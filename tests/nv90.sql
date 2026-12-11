-- NV90 (migration 068): classification levels per customer (1 to 6), types gain l4 / l5.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000090a1','sys90@x.com'),('00000000-0000-0000-0000-0000000090a2','coord90@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000090a1','sys90@x.com','sysadmin'),('00000000-0000-0000-0000-0000000090a2','coord90@x.com','coordinator') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_settings set data=data-'catalog' where id=1;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.proj() returns jsonb language sql as $$ select jsonb_build_object('app_name',coalesce(nullif(data->>'app_name',''),'Solvix'),'admin_email',coalesce(data->>'admin_email',''),'logo',data->'logo','label',data->'label','geo',data->'geo','room_tpl',data->'room_tpl')
  ||case when jsonb_typeof(data->'site')='object' then jsonb_build_object('site',data->'site') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'ops')='object' then jsonb_build_object('ops',data->'ops') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'ai')='object' then jsonb_build_object('ai',data->'ai') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'contact')='object' then jsonb_build_object('contact',data->'contact') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'report')='object' then jsonb_build_object('report',data->'report') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'logos')='object' then jsonb_build_object('logos',data->'logos') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'catalog')='object' then jsonb_build_object('catalog',data->'catalog') else '{}'::jsonb end from nv_settings where id=1 $$;
-- the rule
select pg_temp.ok(public.nv_catalog_ok('{"levels":[{"ar":"الأصل"}]}'),'one level is accepted');
select pg_temp.ok(public.nv_catalog_ok('{"levels":[{"ar":"النظام","en":"System"},{"ar":"الأصل","en":"Asset"}]}'),'two levels with English names');
select pg_temp.ok(public.nv_catalog_ok(jsonb_build_object('levels',(select jsonb_agg(jsonb_build_object('ar','م'||i)) from generate_series(1,6) i))),'six levels are accepted');
select pg_temp.ok(not public.nv_catalog_ok(jsonb_build_object('levels',(select jsonb_agg(jsonb_build_object('ar','م'||i)) from generate_series(1,7) i))),'seven levels are refused');
select pg_temp.ok(not public.nv_catalog_ok('{"levels":[]}'),'zero levels are refused');
select pg_temp.ok(not public.nv_catalog_ok('{"levels":[{"ar":""}]}'),'an empty Arabic name is refused');
select pg_temp.ok(not public.nv_catalog_ok(jsonb_build_object('levels',jsonb_build_array(jsonb_build_object('ar',repeat('x',61))))),'a name over 60 characters is refused');
select pg_temp.ok(not public.nv_catalog_ok('{"levels":[{"ar":"أ","x":1}]}'),'an unknown key in a level is refused');
select pg_temp.ok(not public.nv_catalog_ok('{"levels":[{"ar":"أ"}],"more":1}'),'an unknown top key is refused');
-- columns
select pg_temp.ok((select count(*)=2 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name in ('l4','l5')),'nv_types has l4 and l5');
insert into nv_categories(id,ar,en) values ('g90','تكييف','HVAC') on conflict do nothing;
insert into nv_types(id,cat,ar,en,l2,l3,l4,l5,code) values ('a900000000001','g90','وحدة سبليت','','أنظمة','تبريد','وحدات','جدارية','900000000001') on conflict do nothing;
select pg_temp.ok((select l4='وحدات' and l5='جدارية' from nv_types where id='a900000000001'),'a type keeps levels 4 and 5');
-- saving through nv_settings_save
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000090a1',false);
select public.nv_settings_save(pg_temp.proj(),'{"catalog":{"levels":[{"ar":"النظام","en":"System"},{"ar":"المجموعة"},{"ar":"الفرع"},{"ar":"النوع"},{"ar":"الفئة الدقيقة"},{"ar":"الأصل","en":"Asset"}]}}');
reset role;
select pg_temp.ok((select jsonb_array_length(data->'catalog'->'levels')=6 from nv_settings where id=1),'six levels saved');
set role authenticated;
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"catalog":{"levels":[]}}')$q$,'invalid catalog levels'),'a bad catalog is refused by the save');
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj()-'catalog','{"app_name":"X"}')$q$,'SOLVIX_CONFLICT'),'the catalog is part of the conflict check');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000090a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"catalog":{"levels":[{"ar":"أ"}]}}')$q$,'not allowed'),'a coordinator cannot change the levels');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000090a1',false);
select pg_temp.ok(public.nv_schema_level()::text like '%068%','the database status knows migration 068');
reset role;
-- clean up
delete from nv_types where id='a900000000001';delete from nv_categories where id='g90';
update nv_settings set data=data-'catalog' where id=1;
