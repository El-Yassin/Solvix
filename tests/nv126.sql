-- NV126 (migration 091): the client's request page — project data, protected templates uploaded and checked, the price driven by the files.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
delete from nv_requests;delete from nv_price_cfg;delete from nv_request_uploads;
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000126a1','sys126@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000126a1','sys126@x.com','مالك المنصة','sysadmin') on conflict do nothing;
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000126a1';
-- payload helper: a filled template as the page sends it
create or replace function pg_temp.pl(tpl text, req text, rows jsonb) returns jsonb language sql security definer as $$
  select jsonb_build_object('meta',jsonb_build_object('id',d->>'id','ver',(d->>'ver')::int,'fp',d->>'fp','req',req),'sheet',d->>'sheet',
    'headers',(select jsonb_agg(c->'h' order by n) from jsonb_array_elements(d->'cols') with ordinality x(c,n)),'rows',rows,'file',tpl||'.xlsx') from (select nv_xtpl_def(tpl) d) x $$;
grant execute on function pg_temp.pl(text,text,jsonb) to anon;
set role anon;
create temp table r as select nv_request_new('{"name":"أحمد","email":"a126@x.com","phone":"0551234567","input":{"mode":"service","kind":"validation","assets":50,"buildings":{"وسط":2}}}') j;
grant select on r to public;
create temp table pg1 as select nv_request_page((select j->>'token' from r)) j;grant select on pg1 to public;
select pg_temp.ok((select j->'templates' @> '[{"id":"buildings","need":"req"},{"id":"assets","need":"req"}]' and not j->'templates' @> '[{"id":"users"}]' from pg1),'a validation project (full service) needs the buildings file and the asset register, not users');
select pg_temp.ok((select (j->>'need')::int=2 and (j->>'good')::int=0 and not (j->>'ready')::boolean and (j->>'editable')::boolean from pg1),'nothing uploaded yet: not ready, editable');
select pg_temp.ok((select j->'templates'->0->'cols'->6->'opts'='["كبير","وسط","صغير"]' from pg1),'templates come with their resolved lists (sizes from the price table)');
select pg_temp.ok(pg_temp.fails($q$select nv_req_apply(gen_random_uuid(),'{}')$q$,'permission denied'),'the internal functions are not callable by visitors');
select pg_temp.ok(pg_temp.fails($q$select nv_request_page(repeat('b',64))$q$,'invalid link'),'a wrong link is refused');
-- edit the project data
create temp table u1 as select nv_request_update((select j->>'token' from r),'{"input":{"mode":"service","kind":"validation","levels":5,"assets":2000,"buildings":{"كبير":1,"وسط":2}},"project":{"name":"مدارس الشمال","city":"بريدة","start":"2027-01-15","notes":"عاجل","x":"y"}}') j;grant select on u1 to public;
select pg_temp.ok((select j->'project'='{"name":"مدارس الشمال","city":"بريدة","start":"2027-01-15","notes":"عاجل"}' and (j->'input'->>'levels')::int=5 from u1),'the client edits the project data (unknown keys dropped)');
select pg_temp.ok((select (j->'quote'->>'total')::numeric > (select (j->'quote'->>'total')::numeric from r) from u1),'the stored price follows the new data');
select pg_temp.ok(pg_temp.fails($q$select nv_request_update((select j->>'token' from r),'{"input":{"mode":"service","assets":0}}')$q$,'positive asset count required'),'an input that cannot be priced is refused');
-- upload the buildings file
create temp table b1 as select nv_request_upload((select j->>'token' from r),'buildings',pg_temp.pl('buildings',(select j->>'code' from r),'[["B1","مدرسة 1","","بريدة","","","كبير","نعم"],["B2","مدرسة 2","","بريدة","","","وسط","لا"],["B3","مدرسة 3","","عنيزة","","","وسط",""],["B4","مدرسة 4","","عنيزة","","","صغير","نعم"]]')) j;grant select on b1 to public;
select pg_temp.ok((select (j->'files'->'buildings'->>'ok')::boolean and (j->'files'->'buildings'->>'rows')::int=4 from b1),'a good buildings file is accepted and stored');
select pg_temp.ok((select j->'input'->'buildings'='{"كبير":1,"وسط":2,"صغير":1}' and (j->'input'->>'far')::int=2 and j->'input'->'from_file'->>'buildings'='4' from b1),'the buildings and the far ones now come from the file');
select pg_temp.ok((select j->'typed'->'buildings'='{"كبير":1,"وسط":2}' from b1),'what the client typed is kept apart');
create temp table a1 as select nv_request_upload((select j->>'token' from r),'assets',pg_temp.pl('assets',(select j->>'code' from r),'[["B1","1","101","","تكييف","مكيف","","T1","","","","","3"],["B9","1","102","","تكييف","مكيف","","T2","","","","",""]]')) j;grant select on a1 to public;
select pg_temp.ok((select not (j->'files'->'assets'->>'ok')::boolean and j->'files'->'assets'->'errors'->0->>'m'='المبنى غير موجود في ملف المباني' from a1),'an asset in a building missing from the uploaded buildings file is reported');
select pg_temp.ok((select (j->'input'->>'assets')::int=2000 from a1),'a bad asset file does not change the price');
create temp table a2 as select nv_request_upload((select j->>'token' from r),'assets',pg_temp.pl('assets',(select j->>'code' from r),'[["B1","1","101","","تكييف","مكيف","","T1","","","","","3"],["B2","1","102","","تكييف","مكيف","","T2","","","","",""]]')) j;grant select on a2 to public;
select pg_temp.ok((select (j->'files'->'assets'->>'ok')::boolean and (j->'input'->>'assets')::int=4 and (j->>'ready')::boolean from a2),'a good asset register sets the asset count (sum of quantities) and the request is ready');
select pg_temp.ok((select (j->'quote'->>'total')::numeric=(select (nv_price_quote(jsonb_build_object('mode','service','kind','validation','levels',5,'assets',4,'buildings','{"كبير":1,"وسط":2,"صغير":1}'::jsonb,'far',2))->>'total')::numeric) from a2),'the price is the server price of the file counts');
create temp table x1 as select nv_request_upload((select j->>'token' from r),'buildings',(select jsonb_set(pg_temp.pl('buildings',(select j->>'code' from r),'[]'),'{headers,1}','"الاسم"'))) j;grant select on x1 to public;
select pg_temp.ok((select j->'check'->>'structure'='modified' and not (j->'files'->'buildings'->>'ok')::boolean and not (j->>'ready')::boolean from x1),'a modified template is refused and the request is no longer ready');
select pg_temp.ok((select j->'input'->'buildings'='{"كبير":1,"وسط":2}' from x1),'without a good buildings file the typed buildings count again');
create temp table b2 as select nv_request_upload((select j->>'token' from r),'buildings',pg_temp.pl('buildings',(select j->>'code' from r),'[["B1","مدرسة 1","","بريدة","","","كبير","نعم"]]')) j;grant select on b2 to public;
select pg_temp.ok((select (j->'files'->'buildings'->>'ok')::boolean and not (j->'files'->'assets'->>'ok')::boolean and j->'files'->'assets'->>'msg' like 'أُعيد فحص السجل%' from b2),'a new buildings file re-checks the stored asset register (B2 is gone)');
select pg_temp.ok(pg_temp.fails($q$select nv_request_upload((select j->>'token' from r),'users','{}')$q$,'template not needed'),'a template the project does not need is refused');
select pg_temp.ok((select nv_request_upload((select j->>'token' from r),'assets',pg_temp.pl('assets','RQ-OTHER','[["B1","1","1","","ت","م"]]'))->'check'->>'structure')='other_request','a file downloaded for another request is refused');
create temp table d1 as select nv_request_file_del((select j->>'token' from r),'assets') j;grant select on d1 to public;
select pg_temp.ok((select not j->'files' ? 'assets' and (j->'input'->>'assets')::int=2000 from d1),'deleting a file brings back the typed count');
reset role;
select pg_temp.ok((select count(*)=6 from nv_request_uploads),'every upload is counted (limit per day)');
select pg_temp.ok((select ready_at is null from nv_requests where code=(select j->>'code' from r)),'ready_at follows the files');
-- the platform team
set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000126a1',false);
select pg_temp.ok((select x->'project'->>'name'='مدارس الشمال' and jsonb_array_length(x->'files')=1 from jsonb_array_elements(nv_requests_list(30)) x),'the team list shows the project and the files');
select pg_temp.ok((select jsonb_array_length(nv_request_file_get(id,'buildings')->'rows')=1 and nv_request_file_get(id,'buildings')->'headers'->>0='معرّف المبنى' from (select (j->>'id')::uuid id from r) z),'the team reads a stored file back');
select nv_request_set((select (j->>'id')::uuid from r),'won');
reset role;set role anon;
select pg_temp.ok(pg_temp.fails($q$select nv_request_update((select j->>'token' from r),'{"project":{"name":"x"}}')$q$,'request closed'),'a closed request cannot be edited');
select pg_temp.ok(not (nv_request_page((select j->>'token' from r))->>'editable')::boolean,'the page says it is closed');
-- rent: users template, optional
create temp table r2 as select nv_request_new('{"name":"سارة","email":"s126@x.com","phone":"0561234567","input":{"mode":"rent","assets":100}}') j;grant select on r2 to public;
select pg_temp.ok((select nv_request_page(j->>'token')->'templates' @> '[{"id":"users","need":"opt"},{"id":"buildings","need":"opt"}]' and not nv_request_page(j->>'token')->'templates' @> '[{"id":"assets"}]' from r2),'NV137: a baseline rental quotes from the typed quantities — buildings and users files optional, no asset register');
reset role;
delete from nv_requests; delete from nv_request_uploads; delete from nv_staff where user_id='00000000-0000-0000-0000-0000000126a1'; delete from auth.users where id='00000000-0000-0000-0000-0000000126a1';
