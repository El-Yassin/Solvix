-- NV124 (migration 089): protected Excel templates — definitions and the server check.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000124a1','sys124@x.com'),('00000000-0000-0000-0000-0000000124a2','adm124@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000124a1','sys124@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000124a2','adm124@x.com','','sysadmin') on conflict do nothing;
update nv_staff set platform=(user_id='00000000-0000-0000-0000-0000000124a1') where user_id in ('00000000-0000-0000-0000-0000000124a1','00000000-0000-0000-0000-0000000124a2');
create temp table d as select nv_xtpl_def('buildings') j;
create temp table h as select jsonb_agg(c->'h' order by i) hs from d, jsonb_array_elements(j->'cols') with ordinality x(c,i);
select pg_temp.ok((select count(*) from nv_xtpl where builtin)=3,'three built-in templates: buildings, assets, users');
select pg_temp.ok((select j->'cols'->6->'opts' from d)='["كبير","وسط","صغير"]','the size column takes its values from the price table');
select pg_temp.ok((select j->>'fp' from d)=nv_xtpl_fp('buildings',1,'المباني',(select cols from nv_xtpl where id='buildings')),'the fingerprint follows id, version, sheet and columns');
-- a correct file
create temp table good as select nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp',(select j->>'fp' from d)),'sheet','المباني','headers',(select hs from h),
 'rows','[["B1","مدرسة 1","","بريدة","","","كبير","نعم","26.3","43.9","2","1200","أحمد","0551234567",""],["B2","مدرسة 2","","عنيزة","","","صغير","لا","","","","","","",""],["","","","","","","","","","","","","","",""]]'::jsonb)) j;
select pg_temp.ok((select (j->>'ok')::boolean and j->>'structure'='ok' and (j->>'rows')::int=2 from good),'a correct file passes; an empty row is ignored');
select pg_temp.ok((select j->'tally'->'size'='{"كبير":1,"صغير":1}' and j->'tally'->'far'->>'نعم'='1' from good),'sizes and far buildings are counted for the price');
select pg_temp.ok((select j->'ids'='["B1","B2"]' from good),'the building ids are returned for the asset file');
-- structure refusals
select pg_temp.ok(nv_xtpl_check('{"meta":{},"headers":[],"rows":[]}')->>'structure'='not_template','a file without the hidden template sheet is not a template');
select pg_temp.ok(nv_xtpl_check('{"meta":{"id":"nope","ver":1}}')->>'structure'='unknown','an unknown template id');
select pg_temp.ok(nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',0,'fp','x')))->>'structure'='old_version','an older version is refused');
select pg_temp.ok(nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp',(select j->>'fp' from d)),'sheet','المباني','headers',(select hs - 3 from h),'rows','[]'::jsonb))->>'structure'='modified','a deleted column = modified');
select pg_temp.ok(nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp',(select j->>'fp' from d)),'sheet','المباني','headers',(select jsonb_set(hs,'{1}','"الاسم"') from h),'rows','[]'::jsonb))->>'msg' like '%العمود 2 «الاسم»%','a renamed header = modified, naming the column');
select pg_temp.ok(nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp',(select j->>'fp' from d)),'sheet','Sheet1','headers',(select hs from h),'rows','[]'::jsonb))->>'structure'='modified','a renamed sheet = modified');
select pg_temp.ok(nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp','forged'),'sheet','المباني','headers',(select hs from h),'rows','[]'::jsonb))->>'structure'='modified','a wrong fingerprint = modified');
select pg_temp.ok(nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp',(select j->>'fp' from d),'req','RQ-1'),'sheet','المباني','headers',(select hs from h),'rows','[]'::jsonb,'ctx','{"req":"RQ-2"}'::jsonb))->>'structure'='other_request','a file of another request is refused');
-- row errors
create temp table bad as select nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp',(select j->>'fp' from d)),'sheet','المباني','headers',(select hs from h),
 'rows','[["B1","","","بريدة","","","ضخم","ربما","99","43","2.5","-1","","123",""],["B1","م","","بريدة","","","وسط","","","","","","","",""]]'::jsonb)) j;
select pg_temp.ok((select not (j->>'ok')::boolean and (j->>'bad_rows')::int=2 from bad),'rows with errors are counted');
select pg_temp.ok((select count(*) from bad, jsonb_array_elements(j->'errors') e where e->>'r'='2' and e->>'h'='اسم المبنى' and e->>'m'='مطلوب')=1,'a required cell left empty');
select pg_temp.ok((select count(*) from bad, jsonb_array_elements(j->'errors') e where e->>'h'='حجم المبنى' and e->>'m' like 'قيمة غير مسموحة%')=1,'a value outside the list');
select pg_temp.ok((select count(*) from bad, jsonb_array_elements(j->'errors') e where e->>'h'='مدينة بعيدة')=1,'yes / no only');
select pg_temp.ok((select count(*) from bad, jsonb_array_elements(j->'errors') e where e->>'h'='خط العرض' and e->>'m'='أكبر من 33')=1,'a number above its maximum');
select pg_temp.ok((select count(*) from bad, jsonb_array_elements(j->'errors') e where e->>'h'='عدد الأدوار' and e->>'m' like '%صحيحاً')=1,'a whole number');
select pg_temp.ok((select count(*) from bad, jsonb_array_elements(j->'errors') e where e->>'h'='جوال ممثل المبنى')=1,'a Saudi mobile number');
select pg_temp.ok((select count(*) from bad, jsonb_array_elements(j->'errors') e where e->>'r'='3' and e->>'m' like 'مكرر (سبق في السطر 2)')=1,'a repeated building id');
-- assets refer to the buildings file
create temp table da as select nv_xtpl_def('assets') j;
select pg_temp.ok((nv_xtpl_check(jsonb_build_object('meta',jsonb_build_object('id','assets','ver',1,'fp',(select j->>'fp' from da)),'sheet','سجل الأصول',
 'headers',(select jsonb_agg(c->'h' order by i) from da, jsonb_array_elements(j->'cols') with ordinality x(c,i)),
 'rows','[["B9","1","101","","تكييف","مكيف","","T1","","","","","1"]]'::jsonb,'ctx','{"buildings":["B1","B2"]}'::jsonb))->'errors'->0->>'m')='المبنى غير موجود في ملف المباني','an asset in a building not in the buildings file');
-- the owner's RPCs
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000124a1',false);
select pg_temp.ok(pg_temp.fails($q$select * from nv_xtpl$q$,'permission denied'),'the table is not readable directly');
select pg_temp.ok(pg_temp.fails($q$select nv_xtpl_check('{}')$q$,'permission denied'),'the internal check is not callable');
select pg_temp.ok(jsonb_array_length(nv_xtpl_list())=3,'the owner lists the templates');
select pg_temp.ok(pg_temp.fails($q$select nv_xtpl_save('{"id":"buildings","title":"x","sheet":"المباني","cols":[{"k":"a","h":"أ","t":"weird"}]}')$q$,'invalid template: cols.1.t'),'an unknown column type is refused');
select pg_temp.ok(pg_temp.fails($q$select nv_xtpl_save('{"id":"buildings","title":"x","sheet":"المباني","cols":[{"k":"a","h":"أ","t":"text"},{"k":"a","h":"ب","t":"text"}]}')$q$,'cols.2.k'),'a repeated key is refused');
select pg_temp.ok(pg_temp.fails($q$select nv_xtpl_save('{"id":"buildings","title":"x","sheet":"_solvix","cols":[{"k":"a","h":"أ","t":"text"}]}')$q$,'invalid template: sheet'),'the hidden sheet name is reserved');
reset role;
create temp table cur as select * from nv_xtpl where id='buildings';
grant select on cur to authenticated;
set role authenticated;
select pg_temp.ok((nv_xtpl_save((select jsonb_build_object('id',id,'title','المباني (معدّل)','sheet',sheet,'cols',cols,'note',note,'use',use,'modes',to_jsonb(modes),'base',1) from cur))->>'ver')::int=1,'a title change keeps the version (old files still valid)');
select pg_temp.ok((nv_xtpl_save((select jsonb_build_object('id',id,'title',title,'sheet',sheet,'cols',cols || '[{"k":"x","h":"ملاحظة","t":"text"}]','base',1) from cur))->>'ver')::int=2,'adding a column makes version 2');
select pg_temp.ok(pg_temp.fails($q$select nv_xtpl_save('{"id":"buildings","title":"x","sheet":"المباني","cols":[{"k":"a","h":"أ","t":"text"}],"base":1}')$q$,'version conflict'),'saving from an old version is refused');
select pg_temp.ok((nv_xtpl_try(jsonb_build_object('meta',jsonb_build_object('id','buildings','ver',1,'fp',(select fp from cur)))))->>'structure'='old_version','a file of version 1 is now refused');
select pg_temp.ok(jsonb_array_length(nv_xtpl_versions('buildings'))=2,'both versions are kept');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000124a2',false);
select pg_temp.ok(pg_temp.fails($q$select nv_xtpl_list()$q$,'only the platform owner'),'another system Admin (not the platform owner) is refused');
reset role;
-- a re-run does not touch an edited template
\i migrations/089_protected_templates.sql
select pg_temp.ok((select ver=2 and edited and cols @> '[{"k":"x"}]' from nv_xtpl where id='buildings'),'a re-run keeps the owner''s edits');
-- clean up
delete from nv_xtpl_vers where tpl_id='buildings' and ver=2;
update nv_xtpl set title='المباني', ver=1, cols=(select cols from cur), edited=false, fp=(select fp from cur) where id='buildings';
delete from nv_staff where user_id in ('00000000-0000-0000-0000-0000000124a1','00000000-0000-0000-0000-0000000124a2');
delete from auth.users where id in ('00000000-0000-0000-0000-0000000124a1','00000000-0000-0000-0000-0000000124a2');
