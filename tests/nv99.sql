-- NV99 (migration 074): the survey plan — team per building, categories per assessor, warn / block.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000099a1','own99@x.com'),('00000000-0000-0000-0000-0000000099a2','rd99@x.com'),
 ('00000000-0000-0000-0000-0000000099a3','sv99@x.com'),('00000000-0000-0000-0000-0000000099b1','ea99@x.com'),('00000000-0000-0000-0000-0000000099b2','eb99@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000099a1','own99@x.com','مالك','owner'),('00000000-0000-0000-0000-0000000099a2','rd99@x.com','قارئ','reader'),
 ('00000000-0000-0000-0000-0000000099a3','sv99@x.com','مشرف','manager') on conflict do nothing;
insert into nv_employees(id,number,name,user_id) values ('e99a','9901','مقيم أ','00000000-0000-0000-0000-0000000099b1'),('e99b','9902','مقيم ب','00000000-0000-0000-0000-0000000099b2'),('e99c','9903','مقيم ج',null) on conflict do nothing;
insert into nv_categories(id,ar) values ('c99h','تكييف'),('c99e','كهرباء'),('c99f','أثاث') on conflict do nothing;
insert into nv_types(id,cat,ar) values ('t99h','c99h','مكيف'),('t99e','c99e','لوحة'),('t99f','c99f','مكتب') on conflict do nothing;
insert into nv_projects(id,code,name,kind) values ('p99','P99','مشروع 99','baseline') on conflict do nothing;
insert into nv_schools(id,ident,name,project_id) values ('b99a','B99A','مبنى أ','p99'),('b99b','B99B','مبنى ب','p99'),('b99c','B99C','مبنى ج','p99') on conflict do nothing;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000099a1',false);
select pg_temp.ok(public.nv_schema_level()->>'latest'>='074','the database status knows migration 074');
select pg_temp.ok(jsonb_array_length(public.nv_survey_people()->'emps')>=3,'the people list has the field employees');
select pg_temp.ok((public.nv_survey_save('p99',$j$[
 {"school_id":"b99a","wave":"م1","start_on":"2027-01-03","end_on":"2027-01-05","leader_id":"00000000-0000-0000-0000-0000000099b1","supervisor_id":"00000000-0000-0000-0000-0000000099a3","approver_id":"00000000-0000-0000-0000-0000000099a1",
  "assess":[{"emp":"e99a","cats":["c99h"]},{"emp":"e99b","cats":["c99e","c99f"]}]},
 {"school_id":"b99b","wave":"م1","assess":[{"emp":"e99a","cats":[]}]}]$j$)->>'saved')::int=2,'the owner saves a plan of two buildings');
select pg_temp.ok(jsonb_array_length(public.nv_survey_list('p99')->'rows')=2,'the plan lists two buildings');
select pg_temp.ok((select jsonb_array_length(r->'assess')=2 from jsonb_array_elements(public.nv_survey_list('p99')->'rows') r where r->>'school_id'='b99a'),'building A has two assessors');
select pg_temp.ok(public.nv_survey_list('p99')->>'mode'='warn','the default mode is warn');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_save('p99','[{"school_id":"b99c","assess":[{"emp":"e99a","cats":["c99h"]},{"emp":"e99b","cats":["c99h"]}]}]')$q$,'category given twice'),'one category for two assessors in a building is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_save('p99','[{"school_id":"nope"}]')$q$,'building not found'),'an unknown building is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_save('p99','[{"school_id":"b99c"},{"school_id":"b99c"}]')$q$,'repeated'),'a building twice in one file is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_save('p99','[{"school_id":"b99c","assess":[{"emp":"zz"}]}]')$q$,'unknown assessor'),'an unknown assessor is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_save('p99','[{"school_id":"b99c","leader_id":"00000000-0000-0000-0000-000000000999"}]')$q$,'unknown account'),'an unknown account is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_save('p99','[{"school_id":"b99c","start_on":"2027-02-01","end_on":"2027-01-01"}]')$q$,'check'),'an end before the start is refused');
select pg_temp.ok(jsonb_array_length(public.nv_survey_list('p99')->'rows')=2,'a refused file saves nothing');
-- field employee sees his own plan
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000099b2',false);
select pg_temp.ok(jsonb_array_length(public.nv_survey_my()->'rows')=1 and (public.nv_survey_my()->'rows'->0->>'approver')='مالك','the assessor sees his building and the approver');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_list('p99')$q$,'not allowed'),'a field employee cannot read the whole plan');
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_save('p99','[]')$q$,'not allowed'),'a field employee cannot save the plan');
reset role;
-- warn mode: any category goes
insert into nv_collections(id,employee_id,school_id,category_id,type_id) values ('k99w','e99b','b99a','c99h','t99h');
select pg_temp.ok(true,'warn mode lets an assessor record another category');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000099a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_mode('block')$q$,'not allowed'),'a reader cannot change the mode');
select pg_temp.ok(jsonb_array_length(public.nv_survey_list('p99')->'rows')=2 and not (public.nv_survey_list('p99')->>'can')::boolean,'a reader reads the plan, cannot edit');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000099a1',false);
select public.nv_survey_mode('block');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000099b2',false);
reset role;
select pg_temp.ok(pg_temp.fails($q$insert into nv_collections(id,employee_id,school_id,category_id,type_id) values ('k99x','e99b','b99a','c99h','t99h')$q$,'category not assigned'),'block mode refuses a category not given to the assessor');
insert into nv_collections(id,employee_id,school_id,category_id,type_id) values ('k99y','e99b','b99a','c99e','t99e');
select pg_temp.ok(true,'block mode accepts his own category');
insert into nv_collections(id,employee_id,school_id,category_id,type_id) values ('k99z','e99a','b99b','c99f','t99f');
select pg_temp.ok(true,'an assessor with every category is not limited');
insert into nv_collections(id,employee_id,school_id,category_id,type_id) values ('k99c','e99c','b99c','c99f','t99f');
select pg_temp.ok(true,'an assessor outside the plan is not limited');
update nv_collections set notes='x' where id='k99w';
select pg_temp.ok(true,'an older record outside his categories can still be edited without changing its category');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000099a1',false);
insert into nv_collections(id,employee_id,school_id,category_id,type_id) values ('k99o','e99b','b99a','c99f','t99f');
update nv_collections set category_id='c99h' where id='k99o';
select pg_temp.ok(true,'a manager with edit permission may set any category');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000099a1',false);
-- reassign
select pg_temp.ok(pg_temp.fails($q$select public.nv_survey_reassign('p99','e99a','e99c',null,'')$q$,'reason required'),'a reassignment needs a reason');
select pg_temp.ok((public.nv_survey_reassign('p99','e99a','e99c',null,'إجازة')->>'moved')::int=2,'an assessor''s two buildings move to another');
select pg_temp.ok((select bool_and(not (a->>'emp'='e99a')) from jsonb_array_elements(public.nv_survey_list('p99')->'rows') r, jsonb_array_elements(r->'assess') a),'the absent assessor has no building left');
select pg_temp.ok(jsonb_array_length(public.nv_survey_log('p99',10))>=3,'every change is in the log');
-- replace
select public.nv_survey_save('p99','[{"school_id":"b99c","assess":[{"emp":"e99b","cats":[]}]}]',true);
select pg_temp.ok(jsonb_array_length(public.nv_survey_list('p99')->'rows')=1,'replace keeps only the uploaded buildings');
select pg_temp.ok((public.nv_survey_delete('p99',array['b99c'])->>'deleted')::int=1,'a building leaves the plan');
select public.nv_survey_mode('warn');
reset role;
delete from nv_collections where id like 'k99%';
