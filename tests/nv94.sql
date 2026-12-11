-- NV94 (migration 072): the owner's project agreement — settings key «tpl».
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000094a1','own94@x.com'),('00000000-0000-0000-0000-0000000094a2','rd94@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000094a1','own94@x.com','owner'),('00000000-0000-0000-0000-0000000094a2','rd94@x.com','reader') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_settings set data=data-'tpl' where id=1;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.proj() returns jsonb language sql as $$ select jsonb_build_object('app_name',coalesce(nullif(data->>'app_name',''),'Solvix'),'admin_email',coalesce(data->>'admin_email',''),'logo',data->'logo','label',data->'label','geo',data->'geo','room_tpl',data->'room_tpl')
  ||case when jsonb_typeof(data->'site')='object' then jsonb_build_object('site',data->'site') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'ops')='object' then jsonb_build_object('ops',data->'ops') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'ai')='object' then jsonb_build_object('ai',data->'ai') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'contact')='object' then jsonb_build_object('contact',data->'contact') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'report')='object' then jsonb_build_object('report',data->'report') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'logos')='object' then jsonb_build_object('logos',data->'logos') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'catalog')='object' then jsonb_build_object('catalog',data->'catalog') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'features')='object' then jsonb_build_object('features',data->'features') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'afields')='object' then jsonb_build_object('afields',data->'afields') else '{}'::jsonb end
  ||case when jsonb_typeof(data->'tpl')='object' then jsonb_build_object('tpl',data->'tpl') else '{}'::jsonb end from nv_settings where id=1 $$;
select pg_temp.ok(public.nv_tpl_ok('{"ok":{"approver":true,"levels":false},"owner":{"name":"وزارة التعليم","rep":"م. أحمد","phone":"0500000000"},"scope":{"types":["a1","a2"]},"notes":"ملاحظة","agreed_at":"2026-12-11","agreed_by":"مالك"}'),'a full template is accepted');
select pg_temp.ok(public.nv_tpl_ok('{"scope":null}'),'no scope = every asset type');
select pg_temp.ok(not public.nv_tpl_ok('{"other":1}'),'an unknown key is refused');
select pg_temp.ok(not public.nv_tpl_ok('{"ok":{"approver":"yes"}}'),'a step mark must be true / false');
select pg_temp.ok(not public.nv_tpl_ok('{"owner":{"name":1}}'),'owner values must be text');
select pg_temp.ok(not public.nv_tpl_ok('{"owner":{"x":"a"}}'),'an unknown owner key is refused');
select pg_temp.ok(not public.nv_tpl_ok('{"scope":{"types":"a1"}}'),'scope types must be a list');
select pg_temp.ok(not public.nv_tpl_ok(jsonb_build_object('notes',repeat('x',4001))),'notes are limited');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000094a1',false);
select public.nv_settings_save(pg_temp.proj(),'{"tpl":{"owner":{"name":"وزارة التعليم"},"scope":{"types":["a1"]},"ok":{"owner":true}}}');
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"tpl":{"bad":1}}')$q$,'invalid project template'),'a bad template is refused by the save');
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj()-'tpl','{"app_name":"Y"}')$q$,'SOLVIX_CONFLICT'),'the template is part of the conflict check');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000094a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"tpl":{"notes":"x"}}')$q$,'not allowed'),'a read-only account cannot change the template');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000094a1',false);
select pg_temp.ok(public.nv_schema_level()->>'latest'>='072','the database status knows migration 072');
reset role;
select pg_temp.ok((select data->'tpl'->'owner'->>'name'='وزارة التعليم' and data->'tpl'->'scope'->'types'->>0='a1' from nv_settings where id=1),'the owner saves the template');
update nv_settings set data=data-'tpl' where id=1;
