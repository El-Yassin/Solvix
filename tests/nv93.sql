-- NV93 (migration 071): feature status (launched / trial / coming soon) and extra survey fields (nv_collections.xf).
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000093a1','sys93@x.com'),('00000000-0000-0000-0000-0000000093a2','own93@x.com'),('00000000-0000-0000-0000-0000000093a3','fe93@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000093a1','sys93@x.com','sysadmin'),('00000000-0000-0000-0000-0000000093a2','own93@x.com','owner') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('e93','9301','فني 93','fe93@x.com','00000000-0000-0000-0000-0000000093a3') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_settings set data=data-'features'-'afields' where id=1;
insert into nv_schools(id,ident,name) values ('s93','B93','مبنى 93') on conflict do nothing;
insert into nv_collections(id,employee_id,school_id,floor,room_number,quantity) values ('c93','e93','s93','الأرضي','1',1) on conflict do nothing;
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
  ||case when jsonb_typeof(data->'afields')='object' then jsonb_build_object('afields',data->'afields') else '{}'::jsonb end from nv_settings where id=1 $$;
-- the rules
select pg_temp.ok(public.nv_features_ok('{"ai":"beta","recon":"on","map":"soon"}'),'feature status: on / beta / soon accepted');
select pg_temp.ok(not public.nv_features_ok('{"ai":"maybe"}'),'feature status: an unknown value is refused');
select pg_temp.ok(not public.nv_features_ok('{"A B":"on"}'),'feature status: a bad key is refused');
select pg_temp.ok(public.nv_afields_ok('{"fields":[{"k":"f1","l":"حالة الطلاء","d":"اختر الحالة","t":"select","opts":["جيد","متقشر"],"req":true,"on":true},{"k":"f2","l":"عدد المراوح","t":"number"}]}'),'extra fields: select + number accepted');
select pg_temp.ok(not public.nv_afields_ok('{"fields":[{"k":"f1","l":"قائمة","t":"select"}]}'),'extra fields: a drop list without options is refused');
select pg_temp.ok(not public.nv_afields_ok('{"fields":[{"k":"f1","l":"أ","t":"text"},{"k":"f1","l":"ب","t":"text"}]}'),'extra fields: a repeated key is refused');
select pg_temp.ok(not public.nv_afields_ok('{"fields":[{"k":"f1","l":"أ","t":"photo"}]}'),'extra fields: an unknown type is refused');
select pg_temp.ok(not public.nv_afields_ok('{"fields":[{"k":"f1","l":"","t":"text"}]}'),'extra fields: an empty name is refused');
select pg_temp.ok(not public.nv_afields_ok(jsonb_build_object('fields',(select jsonb_agg(jsonb_build_object('k','f'||i,'l','ح'||i,'t','text')) from generate_series(1,31) i))),'extra fields: more than 30 are refused');
select pg_temp.ok(not public.nv_afields_ok('{"fields":[{"k":"f1","l":"أ","t":"text","x":1}]}'),'extra fields: an unknown key is refused');
-- saving
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000093a1',false);
select public.nv_settings_save(pg_temp.proj(),'{"features":{"ai":"beta","recon":"soon"}}');
reset role;
select pg_temp.ok((select data->'features'->>'ai'='beta' from nv_settings where id=1),'the system Admin saves the feature status');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000093a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"features":{"ai":"on"}}')$q$,'not allowed'),'an owner cannot change the feature status');
select public.nv_settings_save(pg_temp.proj(),'{"features":{"ai":"beta","recon":"soon"},"app_name":"مشروع 93"}');
reset role;
select pg_temp.ok((select data->>'app_name'='مشروع 93' from nv_settings where id=1),'an owner still saves other settings with the status unchanged');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000093a2',false);
select public.nv_settings_save(pg_temp.proj(),'{"afields":{"fields":[{"k":"f1","l":"حالة الطلاء","t":"select","opts":["جيد","متقشر"],"req":true,"on":true}]}}');
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj(),'{"afields":{"fields":[{"k":"f1","l":"x","t":"select"}]}}')$q$,'invalid extra fields'),'a bad field list is refused by the save');
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj()-'afields','{"app_name":"Y"}')$q$,'SOLVIX_CONFLICT'),'the field list is part of the conflict check');
select pg_temp.ok(pg_temp.fails($q$select public.nv_settings_save(pg_temp.proj()-'features','{"app_name":"Y"}')$q$,'SOLVIX_CONFLICT'),'the feature status is part of the conflict check');
reset role;
select pg_temp.ok((select data->'afields'->'fields'->0->>'l'='حالة الطلاء' from nv_settings where id=1),'an owner saves the extra fields');
-- the public front page
set role anon;
select pg_temp.ok((select public.nv_public_settings()->'data'->'features'->>'recon'='soon'),'the front page reads the feature status');
select pg_temp.ok((select (public.nv_public_settings()->'data') ? 'afields' = false),'the front page does not get the field list');
reset role;
-- values on the asset
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000093a3',false);
update nv_collections set xf='{"f1":"متقشر"}' where id='c93';
reset role;
select pg_temp.ok((select xf->>'f1'='متقشر' from nv_collections where id='c93'),'the field supervisor saves a value on his asset');
select pg_temp.ok(pg_temp.fails($q$update nv_collections set xf='["x"]' where id='c93'$q$,'nv_coll_xf_chk'),'values must be an object');
select pg_temp.ok(pg_temp.fails($q$update nv_collections set xf=jsonb_build_object('f1',repeat('x',9000)) where id='c93'$q$,'nv_coll_xf_chk'),'values are limited in size');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000093a1',false);
select pg_temp.ok(public.nv_schema_level()->>'latest'>='071','the database status knows migration 071');
reset role;
-- clean up
delete from nv_collections where id='c93';delete from nv_schools where id='s93';delete from nv_employees where id='e93';
update nv_settings set data=data-'features'-'afields'-'app_name' where id=1;
