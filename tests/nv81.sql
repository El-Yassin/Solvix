-- NV81 (migration 061): logos of the client, the consultant and the project owner in the settings and on the provider's client row.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000081a1','sys81@x.com'),('00000000-0000-0000-0000-0000000081a2','coord81@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000081a1','sys81@x.com','sysadmin'),('00000000-0000-0000-0000-0000000081a2','coord81@x.com','coordinator') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_settings set data=data-'logos' where id=1;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.proj() returns jsonb language sql as $$ select jsonb_build_object('app_name',coalesce(nullif(data->>'app_name',''),'Solvix'),'admin_email',coalesce(data->>'admin_email',''),'logo',data->'logo','label',data->'label','geo',data->'geo','room_tpl',data->'room_tpl')
  ||case when jsonb_typeof(data->'site')='object' then jsonb_build_object('site',data->'site') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'ops')='object' then jsonb_build_object('ops',data->'ops') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'ai')='object' then jsonb_build_object('ai',data->'ai') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'contact')='object' then jsonb_build_object('contact',data->'contact') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'report')='object' then jsonb_build_object('report',data->'report') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'logos')='object' then jsonb_build_object('logos',data->'logos') else '{}'::jsonb end from nv_settings where id=1 $$;
\set P '''data:image/png;base64,iVBORw0KGgo='''
select pg_temp.ok(public.nv_logos_ok(jsonb_build_object('owner',:P,'client',null,'names',jsonb_build_object('owner','وزارة التعليم'))),'a PNG data URL and a name are accepted');
select pg_temp.ok(public.nv_logos_ok(null) and public.nv_logos_ok('{}'),'no logos is fine');
select pg_temp.ok(not public.nv_logos_ok('{"owner":"https://evil.test/x.png"}'),'a web address is refused (data URL only)');
select pg_temp.ok(not public.nv_logos_ok('{"owner":"data:image/svg+xml;base64,PHN2Zz4="}'),'SVG is refused');
select pg_temp.ok(not public.nv_logos_ok('{"brand":null}'),'an unknown key is refused');
select pg_temp.ok(not public.nv_logos_ok(jsonb_build_object('names',jsonb_build_object('owner',repeat('x',121)))),'a name over 120 characters is refused');
select pg_temp.ok(not public.nv_logos_ok(jsonb_build_object('client','data:image/png;base64,'||repeat('A',200001))),'a logo over 200 000 characters is refused');
-- saved through nv_settings_save by an account with the settings permission
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000081a1',false);
select public.nv_settings_save(pg_temp.proj(),jsonb_build_object('logos',jsonb_build_object('owner',:P,'consultant',null,'client',:P,'names',jsonb_build_object('owner','وزارة التعليم'))));
reset role;
select pg_temp.ok((select data->'logos'->'names'->>'owner'='وزارة التعليم' and data->'logos'->>'client' like 'data:image/png%' from nv_settings where id=1),'logos saved in the settings');
set role authenticated;
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"logos":{"owner":"javascript:alert(1)"}}')$q$,'invalid logos'),'a bad logo is refused by the save');
-- the projection now holds the logos: a stale copy without them is a conflict
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj()-'logos','{"app_name":"X"}')$q$,'SOLVIX_CONFLICT'),'the logos are part of the conflict check');
-- an account without the settings permission cannot change them
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000081a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"logos":{}}')$q$,'not allowed'),'a coordinator cannot change the logos');
reset role;
-- the provider row keeps the same shape (constraint)
select pg_temp.ok(to_regclass('public.nv_clients') is null or exists(select 1 from pg_constraint where conname='nv_clients_logos_ok' and pg_get_constraintdef(oid) like '%nv_logos_ok(logos)%'),'nv_clients.logos is checked by the same rule');
update nv_settings set data=data-'logos' where id=1;
