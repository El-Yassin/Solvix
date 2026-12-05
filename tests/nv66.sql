-- NV66 (migration 055): «مطابقة الحصر الميداني مع سجل الأصول» — the owner's acceptance tests on a real PostgreSQL.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000066a1','sys66@x.com'),('00000000-0000-0000-0000-0000000066a2','fe66@x.com'),
 ('00000000-0000-0000-0000-0000000066a3','fe66b@x.com'),('00000000-0000-0000-0000-0000000066a4','reader66@x.com'),('00000000-0000-0000-0000-0000000066a5','stranger66@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000066a1','sys66@x.com','sysadmin'),('00000000-0000-0000-0000-0000000066a4','reader66@x.com','reader') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('fe66','6601','مشرف 66','fe66@x.com','00000000-0000-0000-0000-0000000066a2'),('fe66b','6602','مشرف آخر','fe66b@x.com','00000000-0000-0000-0000-0000000066a3') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_subscription set customer='مشروع الاختبار',ends_at=null where id=1;
insert into nv_schools(id,ident,name,status) values ('s66','B66','مبنى 66','active') on conflict do nothing;
insert into nv_categories(id,ar,en) values ('k66','التكييف','HVAC'),('k66b','الأثاث','Furniture') on conflict do nothing;
insert into nv_types(id,cat,ar,en) values ('t66','k66','مكيف سبليت','Split AC'),('t66b','k66b','كرسي','Chair') on conflict do nothing;
insert into nv_rooms(id,ar,en) values ('r66','فصل','Class') on conflict do nothing;
-- the approved register: 10 air conditioners (room «الأرضي / 1» ×5, «الأول / 2» ×5) + 1 chair outside the category
insert into nv_collections(id,employee_id,school_id,floor,room_number,room_name_id,type_id,category_id,quantity,serial,brand,tag,submitted_at)
select 'c66-'||i,'fe66','s66',case when i<=5 then 'الأرضي' else 'الأول' end,case when i<=5 then '1' else '2' end,'r66','t66','k66',1,
  case when i in(9,10) then 'SN-DUP' else 'SN-'||i end,'LG','AC-'||i,now() from generate_series(1,10) i on conflict do nothing;
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,submitted_at) values ('c66-chair','fe66','s66','الأرضي','1','t66b','k66b',1,now()) on conflict do nothing;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.no(i int) returns bigint language sql as $$ select no from nv_collections where id='c66-'||i $$;
create or replace function pg_temp.st(cy uuid,k text) returns text language sql as $$ select x->>'status' from jsonb_array_elements(public.nv_recon_result(cy)->'items') x where x->>'key'=k $$;
create or replace function pg_temp.cnt(cy uuid,k text) returns int language sql as $$ select (public.nv_recon_result(cy)->'counts'->>k)::int $$;
create or replace function pg_temp.as_user(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000066'||u,false) $$;
select md5(string_agg(to_jsonb(c)::text,'' order by id)) as reg_before from nv_collections c where id like 'c66-%' \gset

set role authenticated;
-- a session for the building + the air-conditioning category (the manager plans it, the field supervisor runs it)
select pg_temp.as_user('a1');
select (public.nv_inventory_plan44(null,null,jsonb_build_object('name','مطابقة التكييف','building_id','s66','owner_id','fe66','due_date','2026-12-31','recon',true,'category_id','k66','rooms','[]'::jsonb,'asset_ids','[]'::jsonb))->>'id') as plan1 \gset
select pg_temp.as_user('a2');
select (public.nv_inventory_start44(:'plan1')->>'id') as cy1 \gset
reset role;
select pg_temp.ok((select jsonb_array_length(expected)=10 and recon and category_id='k66' from nv_inventory_cycles where id=:'cy1'),'the session snapshots the 10 air conditioners of the building (the chair is outside the category)');
set role authenticated;
select pg_temp.as_user('a2');
-- ===== acceptance 1: register 10, field 9 = 8 matched + 1 found and not registered; 2 not found =====
select public.nv_recon_scan(:'cy1',null,pg_temp.no(i),jsonb_build_object('floor',case when i<=5 then 'الأرضي' else 'الأول' end,'room_number',case when i<=5 then '1' else '2' end)) from generate_series(1,8) i;
select public.nv_recon_entry(:'cy1','{"serial":"NEW-77","type_id":"t66","brand":"Carrier","floor":"الأرضي","room_number":"1","label_state":"none","note":"مكيف بلا ملصق"}');
select pg_temp.ok(pg_temp.cnt(:'cy1','matched')=8 and pg_temp.cnt(:'cy1','unregistered')=1 and pg_temp.cnt(:'cy1','not_checked')=2 and pg_temp.cnt(:'cy1','not_found')=0,'before the room is finished: 8 matched, 1 not registered, 2 «لم يُفحص» (not «مفقود»)');
select public.nv_recon_room(:'cy1','الأول','2',true);
select pg_temp.ok(pg_temp.cnt(:'cy1','matched')=8 and pg_temp.cnt(:'cy1','unregistered')=1 and pg_temp.cnt(:'cy1','not_found')=2 and pg_temp.cnt(:'cy1','exceptions')=3,'after the room is finished: 3 exceptions (1 not registered + 2 not found), not one total difference');
select pg_temp.ok(pg_temp.st(:'cy1','a:c66-9')='not_found' and pg_temp.st(:'cy1','a:c66-10')='not_found','the two missing air conditioners are listed by name');
reset role;
select pg_temp.ok((select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c where id like 'c66-%')=:'reg_before','recording field results never changes the approved register');
set role authenticated;

-- ===== acceptance 2: the same QR in another room = «موقع مختلف», not a new asset =====
select pg_temp.as_user('a1');
select (public.nv_inventory_plan44(null,null,jsonb_build_object('name','مطابقة 2','building_id','s66','owner_id','fe66','due_date','2026-12-31','recon',true,'category_id','k66','rooms','[]'::jsonb,'asset_ids','[]'::jsonb))->>'id') as plan2 \gset
select pg_temp.as_user('a2');
select (public.nv_inventory_start44(:'plan2')->>'id') as cy2 \gset
select public.nv_recon_scan(:'cy2',null,pg_temp.no(1),'{"floor":"الأول","room_number":"9"}');
select pg_temp.ok(pg_temp.st(:'cy2','a:c66-1')='moved' and pg_temp.cnt(:'cy2','unregistered')=0,'a QR read in another room is «موقع مختلف» and is not counted as a new asset');
-- the customer asset number works like the QR
select pg_temp.ok((public.nv_recon_scan(:'cy2','ac 4',null,'{"floor":"الأرضي","room_number":"1"}')->>'result')='seen' and pg_temp.st(:'cy2','a:c66-4')='matched','the customer asset number (AC-4) matches like the QR');

-- ===== acceptance 3: a duplicate QR or several possible matches go to review, never merged =====
select public.nv_recon_scan(:'cy2',null,pg_temp.no(2),'{"floor":"الأرضي","room_number":"1"}');
select pg_temp.ok((public.nv_recon_scan(:'cy2',null,pg_temp.no(2),'{"floor":"الأرضي","room_number":"3"}')->>'result')='dup_code','the same QR in a second place is not merged');
select pg_temp.ok((select count(*)=1 from jsonb_array_elements(public.nv_recon_result(:'cy2')->'items') x where x->>'status'='review' and x->>'why' like 'رمز مكرر%'),'the duplicate QR is listed «يحتاج مراجعة»');
select public.nv_recon_entry(:'cy2','{"serial":"sn dup","brand":"lg","floor":"الأول","room_number":"2","label_state":"none"}');
select pg_temp.ok((select jsonb_array_length(x->'candidates')=2 and x->>'status'='review' from jsonb_array_elements(public.nv_recon_result(:'cy2')->'items') x where x->'seen'->>'serial'='sn dup'),'a serial that fits 2 assets → review with 2 candidates, no automatic link');
select public.nv_recon_entry(:'cy2','{"serial":"SN-3","type_id":"t66","floor":"الأرضي","room_number":"1","label_state":"unreadable"}');
select (select x->>'key' from jsonb_array_elements(public.nv_recon_result(:'cy2')->'items') x where x->'seen'->>'serial'='SN-3') as k3 \gset
select pg_temp.ok(pg_temp.st(:'cy2',:'k3')='review' and pg_temp.st(:'cy2','a:c66-3')='not_checked','one serial candidate is only PROPOSED: the asset stays «لم يُفحص» until the reviewer confirms');
select public.nv_recon_entry(:'cy2','{"serial":"SN-5","floor":"الأرضي","room_number":"1"}');
select pg_temp.ok((select x->>'status'='unregistered' from jsonb_array_elements(public.nv_recon_result(:'cy2')->'items') x where x->'seen'->>'serial'='SN-5'),'a serial alone (no type / brand / model) is not enough for a proposed match');
select public.nv_recon_scan(:'cy2','XX-404',null,'{"floor":"الأرضي","room_number":"1"}');
select pg_temp.ok((select x->>'status'='review' from jsonb_array_elements(public.nv_recon_result(:'cy2')->'items') x where x->'seen'->>'code'='XX-404'),'a code that is not in the register → review');

-- ===== permissions =====
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_settle('$q$||:'cy2'||$q$','a:c66-1','update_location','approved','نقل معتمد')$q$,'review permission required'),'the field supervisor records results but cannot approve');
select pg_temp.as_user('a3');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_result('$q$||:'cy2'||$q$')$q$,'not permitted'),'another field supervisor cannot see this session');
select pg_temp.as_user('a5');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_result('$q$||:'cy2'||$q$')$q$,'not permitted'),'a user outside the project cannot see the session');
select pg_temp.as_user('a4');
select pg_temp.ok((public.nv_recon_result(:'cy2')->'counts'->>'reference')::int=10 and not (public.nv_recon_result(:'cy2')->>'can_settle')::boolean,'a read-only account sees the results, without approval');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_settle('$q$||:'cy2'||$q$','a:c66-1','update_location','approved','نقل معتمد')$q$,'review permission required'),'a read-only account cannot approve');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_scan('$q$||:'cy2'||$q$',null,1,'{"floor":"x","room_number":"1"}')$q$,'not permitted'),'a read-only account cannot record field results');

-- ===== settlements: rejection keeps the register, approval applies and is logged =====
select pg_temp.as_user('a1');
select public.nv_recon_settle(:'cy2','a:c66-1','update_location','rejected','الموقع المسجل صحيح');
reset role;
select pg_temp.ok((select floor='الأرضي' and room_number='1' from nv_collections where id='c66-1'),'a rejected settlement leaves the register as it was');
set role authenticated;
select pg_temp.as_user('a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_settle('$q$||:'cy2'||$q$','a:c66-1','add_asset','approved','خطأ')$q$,'INVALID_ACTION'),'an action that does not fit the status is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_settle('$q$||:'cy2'||$q$','a:c66-1','update_location','approved','')$q$,'NOTE_REQUIRED'),'a note is required');
select public.nv_recon_settle(:'cy2','a:c66-1','update_location','approved','نُقل المكيف إلى الغرفة 9','rc-photo-1');
reset role;
select pg_temp.ok((select floor='الأول' and room_number='9' from nv_collections where id='c66-1'),'an approved settlement updates the location');
select pg_temp.ok((select count(*)=1 from nv_asset_movements where asset_id='c66-1' and reason like 'مطابقة الحصر:%' and actor='00000000-0000-0000-0000-0000000066a1' and from_data->>'room_number'='1' and to_data->>'room_number'='9'),'the move is logged: who, when, before and after');
set role authenticated;
select pg_temp.as_user('a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_settle('$q$||:'cy2'||$q$','a:c66-1','update_location','approved','مرة ثانية')$q$,'ALREADY_SETTLED'),'a settlement is applied only once');
select (select x->'candidates'->0->>'id' from jsonb_array_elements(public.nv_recon_result(:'cy2')->'items') x where x->>'key'=:'k3') as cand3 \gset
select public.nv_recon_settle(:'cy2',:'k3','confirm_match','approved','تأكيد بالرقم التسلسلي والنوع',null,:'cand3');
select pg_temp.ok(pg_temp.st(:'cy2','a:c66-3')='matched' and (select count(*)=0 from jsonb_array_elements(public.nv_recon_result(:'cy2')->'items') x where x->>'key'=:'k3'),'after the reviewer confirms, the serial entry becomes the asset «مطابق»');
select (select x->>'key' from jsonb_array_elements(public.nv_recon_result(:'cy1')->'items') x where x->>'status'='unregistered') as knew \gset
select (select count(*) from nv_collections) as n_before \gset
select public.nv_recon_settle(:'cy1',:'knew','add_asset','approved','أصل جديد معتمد بعد المعاينة');
reset role;
select pg_temp.ok((select count(*) from nv_collections)=:n_before+1 and exists(select 1 from nv_collections where serial='NEW-77' and type_id='t66' and submitted_at is not null and no is not null),'an approved «إضافة أصل» adds it to the register with a new number');
set role authenticated;
select pg_temp.as_user('a1');
select public.nv_recon_settle(:'cy1','a:c66-9','confirm_missing','approved','تأكيد عدم العثور بعد البحث');
reset role;
select pg_temp.ok(exists(select 1 from nv_collections where id='c66-9'),'«تأكيد عدم العثور» never deletes the asset');
select pg_temp.ok((select count(*)>=4 from nv_recon_settlements s where s.actor is not null and s.actor_label is not null and s.at is not null),'every decision keeps who and when');
set role authenticated;
select pg_temp.as_user('a1');
select pg_temp.ok((select (x->>'open')::boolean=false from jsonb_array_elements(public.nv_recon_result(:'cy1')->'items') x where x->>'key'='a:c66-9') and pg_temp.cnt(:'cy1','open')=1,'settled items are no longer open (1 open exception left in session 1)');
reset role;
