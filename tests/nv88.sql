-- NV88 (migration 067): a fixed, dated, sealed reference copy per project; a validation session works on it and never changes the register.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000088a1','sys88@x.com'),('00000000-0000-0000-0000-0000000088a2','mgr88@x.com'),
 ('00000000-0000-0000-0000-0000000088a3','fe88@x.com'),('00000000-0000-0000-0000-0000000088a4','rd88@x.com') on conflict do nothing;
insert into nv_subscription(id) values (1) on conflict do nothing;
update nv_subscription set stage='work',ends_at=now()+interval '30 days',max_projects=null,max_schools=null,max_assets=null,modules=null where id=1;
delete from nv_staff where email like '%88@x.com';
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000088a1','sys88@x.com','Admin 88','sysadmin'),
 ('00000000-0000-0000-0000-0000000088a2','mgr88@x.com','مدير 88','manager'),('00000000-0000-0000-0000-0000000088a4','rd88@x.com','قارئ 88','reader');
insert into nv_employees(id,number,name,user_id) values ('fe88','8801','مشرف 88','00000000-0000-0000-0000-0000000088a3') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
insert into nv_categories(id,ar) values ('k88','فئة 88'),('k88b','فئة أخرى 88') on conflict do nothing;
insert into nv_types(id,cat,ar) values ('t88','k88','نوع 88'),('t88b','k88b','نوع آخر 88') on conflict do nothing;
insert into nv_projects(id,code,name,kind) values ('p88a','P88A','حصر تأسيسي 88','baseline'),('p88v','P88V','تدقيق 88','validation'),('p88x','P88X','حصر آخر 88','baseline') on conflict do nothing;
insert into nv_schools(id,ident,name,project_id) values ('b88','B88','مبنى 88','p88a'),('b88n','B88N','مبنى خارج 88',null) on conflict do nothing;
insert into nv_project_buildings(project_id,school_id,added_by) values ('p88v','b88','test') on conflict do nothing;
-- register: room G/1 units 1-3, G/2 units 4-5 (unit 5 of another category); unit 6 is outside the project
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,serial,tag,submitted_at)
select 'c88-'||i,'fe88',case when i=6 then 'b88n' else 'b88' end,'G',case when i<=3 then '1' else '2' end,case when i=5 then 't88b' else 't88' end,case when i=5 then 'k88b' else 'k88' end,1,'SN88-'||i,'AT88-'||i,now() from generate_series(1,6) i on conflict do nothing;
-- rerunnable: remove what an earlier run left
select set_config('solvix.refdrop','on',false), set_config('solvix.delete_reason','nv88 test',false);
delete from nv_recon_settlements where cycle_id in (select id from nv_inventory_cycles where project_id='p88v');
delete from nv_recon_entries where cycle_id in (select id from nv_inventory_cycles where project_id='p88v');
delete from nv_recon_rooms where cycle_id in (select id from nv_inventory_cycles where project_id='p88v');
delete from nv_inventory_observations where cycle_id in (select id from nv_inventory_cycles where project_id='p88v');
delete from nv_inventory_events where cycle_id in (select id from nv_inventory_cycles where project_id='p88v');
delete from nv_inventory_cycles where project_id='p88v';
delete from nv_inventory_plans where project_id='p88v';
delete from nv_project_refs where project_id='p88v';
delete from nv_collections where id='c88-7';
select set_config('solvix.refdrop','',false);
update nv_projects set status='active' where id in ('p88a','p88v');
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.as_(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000088'||u,false) $$;
create or replace function pg_temp.it(cy uuid,k text) returns jsonb language sql as $$ select x from jsonb_array_elements(public.nv_recon_result(cy)->'items') x where x->>'key'=k $$;
create or replace function pg_temp.st(cy uuid,k text) returns text language sql as $$ select pg_temp.it(cy,k)->>'status' $$;
select md5(string_agg(to_jsonb(c)::text,'' order by id)) as reg_before from nv_collections c where id like 'c88-%' \gset

set role authenticated;
select pg_temp.as_('a2');
-- ===== (1) a reference copy of the register =====
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_take('p88a')$q$,'REF_KIND'),'a baseline project has no reference copy');
select (public.nv_project_ref_take('p88v','نسخة قبل التدقيق')) as ref1 \gset
select (:'ref1'::jsonb->>'id') as r1 \gset
select pg_temp.ok((:'ref1'::jsonb->>'status')='sealed' and (:'ref1'::jsonb->>'n')::int=5 and (:'ref1'::jsonb->>'buildings')::int=1
  and (:'ref1'::jsonb->>'source')='register' and length(:'ref1'::jsonb->>'sha256')=64 and (:'ref1'::jsonb->>'no')::int=1,'the copy holds the project''s 5 submitted assets, sealed with its SHA-256');
select pg_temp.ok(not exists(select 1 from jsonb_array_elements(public.nv_project_ref_rows(:'r1')) x where x->>'id'='c88-6'),'an asset outside the project''s buildings is not in the copy');
select pg_temp.ok((public.nv_project_ref_verify(:'r1')->>'ok')::boolean,'the stored hash matches the rows');
-- the copy does not follow later register edits
reset role;
update nv_collections set brand='تعديل لاحق' where id='c88-1';
set role authenticated;select pg_temp.as_('a2');
select pg_temp.ok((select x->>'brand' from jsonb_array_elements(public.nv_project_ref_rows(:'r1')) x where x->>'id'='c88-1')='','a later register edit does not change the copy (dated)');
reset role;
update nv_collections set brand='' where id='c88-1';
-- sealed = frozen, even for the database owner without the server flag
select pg_temp.ok(pg_temp.fails($q$update nv_project_ref_rows set data=data||'{"floor":"X"}' where ref_id='$q$||:'r1'||$q$'$q$,'REF_SEALED'),'a sealed row cannot be changed');
select pg_temp.ok(pg_temp.fails($q$delete from nv_project_ref_rows where ref_id='$q$||:'r1'||$q$'$q$,'REF_SEALED'),'a sealed row cannot be deleted');
select pg_temp.ok(pg_temp.fails($q$insert into nv_project_ref_rows(ref_id,seq,school_id,data) values('$q$||:'r1'||$q$',99,'b88','{}')$q$,'REF_SEALED'),'nothing is added to a sealed copy');
select pg_temp.ok(pg_temp.fails($q$update nv_project_refs set as_of=current_date-1 where id='$q$||:'r1'||$q$'$q$,'REF_SEALED'),'the header of a sealed copy does not change');
select pg_temp.ok(pg_temp.fails($q$update nv_project_refs set note='x' where id='$q$||:'r1'||$q$'$q$,'REF_SEALED'),'not even its note');

-- ===== (2) the customer's own register imported from Excel =====
set role authenticated;select pg_temp.as_('a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_begin('p88v','reg.xlsx',2,current_date+30)$q$,'REF_DATE'),'the register date cannot be in the future');
select (public.nv_project_ref_begin('p88v','سجل العميل.xlsx',3,'2026-11-30','سجل الجهة المالكة')->>'id') as r2 \gset
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_add('$q$||:'r2'||$q$',1,'[{"school_id":"b88n","floor":"G","room_number":"1"}]')$q$,'ليس ضمن مباني المشروع'),'a row of a building outside the project is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_add('$q$||:'r2'||$q$',1,'[{"school_id":"b88","floor":"","room_number":"1"}]')$q$,'الدور والغرفة'),'floor and room are required');
select public.nv_project_ref_add(:'r2',1,'[{"school_id":"b88","floor":"G","room_number":"1","type_id":"t88","category_id":"k88","serial":"X-1","tag":"OWN-1"},{"school_id":"b88","floor":"G","room_number":"1","type_id":"t88","category_id":"k88","serial":"X-2","tag":"OWN-2"}]');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_seal('$q$||:'r2'||$q$')$q$,'REF_INCOMPLETE'),'a copy with a missing chunk cannot be sealed');
-- a retried chunk replaces its own rows, never doubles them
select pg_temp.ok(public.nv_project_ref_add(:'r2',2,'[{"school_id":"b88","floor":"G","room_number":"2","type_id":"t88","category_id":"k88","serial":"X-2","tag":"OWN-2"},{"school_id":"b88","floor":"G","room_number":"2","type_id":"t88","category_id":"k88","serial":"X-3","tag":"OWN-3"}]')=3,'a resent chunk replaces its rows (3, not 4)');
select (public.nv_project_ref_seal(:'r2')) as ref2 \gset
select pg_temp.ok((:'ref2'::jsonb->>'status')='sealed' and (:'ref2'::jsonb->>'n')::int=3 and (:'ref2'::jsonb->>'as_of')='2026-11-30' and (:'ref2'::jsonb->>'no')::int=2,'the imported copy is sealed with the customer''s date');
select pg_temp.ok((select string_agg(x->>'id',',' order by x->>'id') from jsonb_array_elements(public.nv_project_ref_rows(:'r2')) x)='R1,R2,R3','imported rows are numbered by their place in the file');
select pg_temp.ok(jsonb_array_length(public.nv_project_refs_list('p88v'))=2,'the project lists both copies');
reset role;
select pg_temp.ok(not exists(select 1 from nv_collections where id like 'R%' or serial like 'X-%'),'importing a reference copy writes nothing to the register');

-- ===== (3) a validation session on the register copy =====
set role authenticated;select pg_temp.as_('a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inventory_plan44(null,null,jsonb_build_object('name','x','building_id','b88n','owner_id','fe88','due_date','2026-12-31','recon',true,'ref_id','$q$||:'r1'||$q$'))$q$,'REF_BUILDING'),'a plan on a building outside the project is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inventory_plan44(null,null,jsonb_build_object('name','x','building_id','b88','owner_id','fe88','due_date','2026-12-31','ref_id','$q$||:'r1'||$q$'))$q$,'REF_RECON'),'a reference copy is used by matching sessions');
select (public.nv_inventory_plan44(null,null,jsonb_build_object('name','تدقيق 88','building_id','b88','owner_id','fe88','due_date','2026-12-31','recon',true,'category_id','k88','ref_id',:'r1'))) as plan \gset
select pg_temp.ok((:'plan'::jsonb->>'project_id')='p88v' and (:'plan'::jsonb->>'ref_id')=:'r1','the plan carries the project and the copy');
-- the register changes after the copy: a new asset in G/1 is NOT expected by the session
reset role;
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,serial,tag,submitted_at) values ('c88-7','fe88','b88','G','1','t88','k88',1,'SN88-7','AT88-7',now());
select md5(string_agg(to_jsonb(c)::text,'' order by id)) as reg_before from nv_collections c where id like 'c88-%' \gset
set role authenticated;select pg_temp.as_('a3');
select (public.nv_inventory_start44((:'plan'::jsonb->>'id')::uuid)) as cy1 \gset
select (:'cy1'::jsonb->>'id') as cy \gset
select pg_temp.ok((:'cy1'::jsonb->>'ref_id')=:'r1' and (select string_agg(x->>'id',',' order by x->>'id') from jsonb_array_elements(:'cy1'::jsonb->'expected') x)='c88-1,c88-2,c88-3,c88-4',
  'the session expects the copy (this category), not the register now');
-- unit 4 found in room 1 (moved), unit 1 in place, unit 2 not seen, room 1 finished
select pg_temp.ok(public.nv_recon_scan(:'cy',null,(select no from nv_collections where id='c88-1'),'{"floor":"G","room_number":"1"}')->>'result'='seen','reading a unit of the copy');
select pg_temp.ok(public.nv_recon_scan(:'cy',null,(select no from nv_collections where id='c88-4'),'{"floor":"G","room_number":"1"}')->>'result'='seen','a unit of room 2 read in room 1');
select public.nv_recon_room(:'cy','G','1',true);
select pg_temp.ok(pg_temp.st(:'cy','a:c88-1')='matched' and pg_temp.st(:'cy','a:c88-4')='moved' and pg_temp.st(:'cy','a:c88-2')='not_found' and pg_temp.st(:'cy','a:c88-3')='not_found','matched / moved / not found against the copy');
select pg_temp.as_('a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_settle('$q$||:'cy'||$q$','a:c88-4','update_location','approved','نقل فعلي')$q$,'AUDIT_ONLY'),'a validation session cannot move an asset in the register');
reset role;
set role authenticated;select pg_temp.as_('a2');
select pg_temp.ok(public.nv_recon_settle(:'cy','a:c88-4','keep_open','approved','يُرفع للمالك')->>'decision'='approved','the decision is recorded (keep open)');
select pg_temp.ok(public.nv_recon_settle(:'cy','a:c88-2','confirm_missing','approved','لم يوجد')->>'action'='confirm_missing','«confirm missing» is a decision, not a deletion');
reset role;
select pg_temp.ok((select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c where id like 'c88-%')=:'reg_before','ACCEPTANCE (a): the validation session did not change the register');
select pg_temp.ok(exists(select 1 from nv_collections where id='c88-2'),'the «missing» asset is still in the register');

-- ===== (4) a session on the imported copy is matched on the customer's numbers =====
set role authenticated;select pg_temp.as_('a2');
select (public.nv_inventory_plan44(null,null,jsonb_build_object('name','تدقيق سجل العميل','building_id','b88','owner_id','fe88','due_date','2026-12-31','recon',true,'ref_id',:'r2'))->>'id') as plan2 \gset
select pg_temp.as_('a3');
select (public.nv_inventory_start44(:'plan2'::uuid)->>'id') as cy2 \gset
select pg_temp.ok(public.nv_recon_scan(:'cy2','own-1',null,'{"floor":"G","room_number":"1"}')->>'result'='seen','the customer''s asset number is found in the copy');
select pg_temp.ok(public.nv_recon_scan(:'cy2','AT88-2',null,'{"floor":"G","room_number":"1"}')->>'result'='unknown','a Solvix number that is not in the customer''s copy is unknown');
select (public.nv_recon_scan(:'cy2','OWN-2',null,'{"floor":"G","room_number":"1","serial":"X-3"}')) as cf \gset
select pg_temp.ok((:'cf'::jsonb->>'result')='conflict' and (:'cf'::jsonb->>'owner')='R3','number of one row, serial of another: conflict');
select pg_temp.ok(jsonb_array_length(pg_temp.it(:'cy2','e:'||(:'cf'::jsonb->'entry'->>'id'))->'candidates')=2,'the review item lists both rows of the copy');
select pg_temp.ok(pg_temp.it(:'cy2','e:'||(:'cf'::jsonb->'entry'->>'id'))->>'why' like '%يخص أصلاً آخر%','the reason names the other unit');
select pg_temp.as_('a2');
select pg_temp.ok(public.nv_recon_settle(:'cy2','e:'||(:'cf'::jsonb->'entry'->>'id'),'confirm_match','approved','الرقم التسلسلي هو الصحيح',null,'R3')->>'target_asset'='R3','the reviewer picks the real row');
select pg_temp.ok(pg_temp.st(:'cy2','a:R3') in ('moved','matched'),'the chosen row is now seen');
reset role;
select pg_temp.ok((select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c where id like 'c88-%')=:'reg_before','the imported-copy session did not touch the register');

-- ===== (5) drop rules and the closed project =====
set role authenticated;select pg_temp.as_('a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_drop('$q$||:'r1'||$q$','لم تعد لازمة')$q$,'REF_USED'),'a copy used by a session cannot be deleted');
select (public.nv_project_ref_take('p88v')->>'id') as r3 \gset
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_drop('$q$||:'r3'||$q$','')$q$,'DELETE_REASON'),'deleting an unused copy needs a reason');
select public.nv_project_ref_drop(:'r3','أُخذت بالخطأ');
reset role;
select pg_temp.ok(not exists(select 1 from nv_project_refs where id=:'r3') and exists(select 1 from nv_audit where table_name='nv_project_refs' and operation='DELETE' and row_id=:'r3'),'the unused copy is gone and the deletion is in the audit log');
select pg_temp.ok(exists(select 1 from nv_audit where table_name='nv_project_refs' and operation='SEAL' and row_id=:'r1'),'sealing is in the audit log');
set role authenticated;select pg_temp.as_('a4');
select pg_temp.ok(pg_temp.fails($q$select public.nv_project_ref_take('p88v')$q$,'not allowed'),'a reader cannot take a copy');
select pg_temp.ok(jsonb_array_length(public.nv_project_refs_list('p88v'))=2,'a reader sees the sealed copies');
-- the writing project of the building closes: the validation project keeps working on it
reset role;
update nv_projects set status='closed' where id='p88a';
set role authenticated;select pg_temp.as_('a2');
select (public.nv_inventory_plan44(null,null,jsonb_build_object('name','تدقيق بعد الإغلاق','building_id','b88','owner_id','fe88','due_date','2026-12-31','recon',true,'ref_id',:'r1'))->>'id') as plan3 \gset
select pg_temp.ok(:'plan3' is not null,'a validation plan works on a building whose writing project is closed');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inventory_plan44(null,null,jsonb_build_object('name','x','building_id','b88','owner_id','fe88','due_date','2026-12-31','recon',true))$q$,'project closed'),'a plan outside the project is still locked there');
-- the validation project itself is paused: its session takes no new readings
reset role;
update nv_projects set status='paused' where id='p88v';
set role authenticated;select pg_temp.as_('a3');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_scan('$q$||:'cy'||$q$',null,(select no from nv_collections where id='c88-3'),'{"floor":"G","room_number":"1"}')$q$,'project closed'),'a paused project''s session accepts no new readings');
reset role;
update nv_projects set status='active' where id in ('p88a','p88v');
select pg_temp.as_('a1');
set role authenticated;
select pg_temp.ok((public.nv_schema_level()->>'latest')>='067' and (select (x->>'ok')::boolean from jsonb_array_elements(public.nv_schema_level()->'items') x where x->>'m'='067'),'the database status card knows 067');
reset role;
