-- NV87 (migration 066): reconciliation rules — a locked room is «لم تُفحص», never «empty»; a QR / serial conflict goes to review
-- with no automatic move or link. The approved register is never written by the session.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000087a1','sys87@x.com'),('00000000-0000-0000-0000-0000000087a2','fe87@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000087a1','sys87@x.com','sysadmin') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('fe87','8701','مشرف 87','fe87@x.com','00000000-0000-0000-0000-0000000087a2') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_subscription set ends_at=null,stage='work' where id=1;
insert into nv_schools(id,ident,name,status) values ('s87','B87','مبنى 87','active'),('s87b','B87B','مبنى آخر 87','active') on conflict do nothing;
insert into nv_categories(id,ar,en) values ('k87','التكييف 87','HVAC') on conflict do nothing;
insert into nv_types(id,cat,ar,en) values ('t87','k87','مكيف 87','AC') on conflict do nothing;
-- register: G/1 has units 1-3, G/2 has units 4-5; unit 6 is in another building
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,serial,brand,tag,submitted_at)
select 'c87-'||i,'fe87',case when i=6 then 's87b' else 's87' end,'G',case when i<=3 then '1' else '2' end,'t87','k87',1,'SN87-'||i,'LG','AC87-'||i,now() from generate_series(1,6) i on conflict do nothing;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.no(i int) returns bigint language sql as $$ select no from nv_collections where id='c87-'||i $$;
create or replace function pg_temp.it(cy uuid,k text) returns jsonb language sql as $$ select x from jsonb_array_elements(public.nv_recon_result(cy)->'items') x where x->>'key'=k $$;
create or replace function pg_temp.st(cy uuid,k text) returns text language sql as $$ select pg_temp.it(cy,k)->>'status' $$;
create or replace function pg_temp.cnt(cy uuid,k text) returns int language sql as $$ select (public.nv_recon_result(cy)->'counts'->>k)::int $$;
create or replace function pg_temp.as_user(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000087'||u,false) $$;
select md5(string_agg(to_jsonb(c)::text,'' order by id)) as reg_before from nv_collections c where id like 'c87-%' \gset

set role authenticated;
select pg_temp.as_user('a1');
select (public.nv_inventory_plan44(null,null,jsonb_build_object('name','مطابقة 87','building_id','s87','owner_id','fe87','due_date','2026-12-31','recon',true,'category_id','k87','rooms','[]'::jsonb,'asset_ids','[]'::jsonb))->>'id') as plan1 \gset
select pg_temp.as_user('a2');
select (public.nv_inventory_start44(:'plan1')->>'id') as cy \gset

-- ===== (1) the locked room =====
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_room_state('$q$||:'cy'||$q$','G','2','locked','')$q$,'LOCK_REASON_REQUIRED'),'a locked room needs a reason');
select public.nv_recon_room_state(:'cy','G','2','locked','الغرفة مقفلة ولا يوجد مفتاح','rc-lock87');
select pg_temp.ok(pg_temp.st(:'cy','a:c87-4')='not_checked' and pg_temp.st(:'cy','a:c87-5')='not_checked' and (pg_temp.it(:'cy','a:c87-4')->>'room_locked')::boolean
  and pg_temp.it(:'cy','a:c87-4')->>'why' like '%مقفلة%لا يوجد مفتاح%','the assets of the locked room are «لم تُفحص» with the reason');
select pg_temp.ok((select r->>'state'='locked' and r->>'photo'='rc-lock87' from jsonb_array_elements(public.nv_recon_result(:'cy')->'rooms') r where r->>'room_number'='2'),'the room keeps its state, reason and photo');
select public.nv_recon_room_state(:'cy','G','2',null);
select pg_temp.ok(not (pg_temp.it(:'cy','a:c87-4')->>'room_locked')::boolean,'reopening the room removes the lock');
select public.nv_recon_room_state(:'cy','G','2','locked','الغرفة مقفلة ولا يوجد مفتاح');

-- ===== (2) QR of one unit, serial of another =====
select (public.nv_recon_scan(:'cy',null,pg_temp.no(1),'{"floor":"G","room_number":"1","serial":"sn87-2"}')) as r1 \gset
select pg_temp.ok((:'r1'::jsonb)->>'result'='conflict' and (:'r1'::jsonb)->>'owner'='c87-2','the QR of unit 1 with the serial of unit 2 is a conflict');
reset role;
select pg_temp.ok(not exists(select 1 from nv_inventory_observations where cycle_id=:'cy' and asset_id in ('c87-1','c87-2')),'no unit is marked seen');
set role authenticated;select pg_temp.as_user('a2');
select ((:'r1'::jsonb)->'entry'->>'id') as e1 \gset
select pg_temp.ok(pg_temp.st(:'cy','e:'||:'e1')='review' and jsonb_array_length(pg_temp.it(:'cy','e:'||:'e1')->'candidates')=2
  and pg_temp.it(:'cy','e:'||:'e1')->>'why' like '%يخص أصلاً آخر%','one review item «تحتاج مراجعة» with both units as candidates');
select pg_temp.ok(pg_temp.it(:'cy','a:c87-1') is null,'the QR unit waits inside the review item (not counted twice)');
select pg_temp.ok((public.nv_recon_scan(:'cy',null,pg_temp.no(1),'{"floor":"G","room_number":"1","serial":"SN87-2"}')->'entry'->>'id')=:'e1','scanning the same conflict again does not add a second item');
select (public.nv_recon_scan(:'cy',null,pg_temp.no(3),'{"floor":"G","room_number":"1","serial":"ZZ-999"}')) as r3 \gset
select pg_temp.ok((:'r3'::jsonb)->>'result'='conflict' and pg_temp.it(:'cy','e:'||((:'r3'::jsonb)->'entry'->>'id'))->>'why' like '%لا يطابق الرقم المسجل%','a serial that differs from the unit''s registered serial is a conflict too');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_scan('$q$||:'cy'||$q$',null,null,'{"floor":"G","room_number":"1"}')$q$,'CODE_REQUIRED'),'a scan still needs the code');
-- the matching serial is a normal reading
select pg_temp.ok(public.nv_recon_scan(:'cy',null,pg_temp.no(2),'{"floor":"G","room_number":"1","serial":" SN87-2 "}')->>'result'='seen','QR and serial of the same unit: seen');
reset role;
select pg_temp.ok((select actual->>'serial' from nv_inventory_observations where cycle_id=:'cy' and asset_id='c87-2')='SN87-2','the serial read is kept with the reading');
set role authenticated;

-- the reviewer decides which unit is really there (no automatic link before that)
select pg_temp.as_user('a1');
select public.nv_recon_settle(:'cy','e:'||:'e1','confirm_match','approved','الوحدة الموجودة هي 1 والملصق صحيح','',  'c87-1');
select pg_temp.ok(pg_temp.st(:'cy','a:c87-1')='matched' and pg_temp.it(:'cy','e:'||:'e1') is null,'after the reviewer''s decision unit 1 is matched and the conflict item is resolved');

-- ===== (3) finish the open room, close the session: the locked room stays «لم تُفحص» =====
select pg_temp.as_user('a2');
select public.nv_recon_room_state(:'cy','G','1','done');
select pg_temp.as_user('a1');
select public.nv_inventory_close44(:'cy','نهاية الجلسة');
select pg_temp.ok(pg_temp.st(:'cy','a:c87-4')='not_checked' and pg_temp.st(:'cy','a:c87-5')='not_checked' and pg_temp.cnt(:'cy','locked')=2,'after closing, the locked room''s assets are still «لم تُفحص» (not «لم يُعثر عليه»)');
select pg_temp.ok(pg_temp.cnt(:'cy','not_found')=0 and pg_temp.st(:'cy','e:'||((:'r3'::jsonb)->'entry'->>'id'))='review','unit 3 (QR read with another serial) stays in review, not «not found»');
reset role;
select pg_temp.ok(exists(select 1 from nv_inventory_events where cycle_id=:'cy' and action='recon_room_locked' and reason like '%مفتاح%'),'locking a room is in the session log with its reason');
select pg_temp.ok((select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c where id like 'c87-%')=:'reg_before','the approved register did not change');
set role authenticated;select pg_temp.as_user('a1');
select pg_temp.ok(exists(select 1 from jsonb_array_elements(public.nv_schema_level()->'items') x where x->>'m'='066' and (x->>'ok')::boolean),'the database status card knows 066');
reset role;
