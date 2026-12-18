-- NV128 (migration 093): a paid request is approved by the platform owner, linked to its client (owner code, tax data, contract,
-- invoice) and its buildings file is ready for the client database.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
update nv_requests set invoice_id=null,contract_id=null,quote_id=null;delete from nv_payments;delete from nv_invoices where request_id is not null;
delete from nv_contracts where request_id is not null;delete from nv_quotes;delete from nv_request_files;delete from nv_requests;delete from nv_request_uploads;delete from nv_price_cfg;
delete from nv_clients where email like '%@n128.test';
update nv_billing set seller_ar='مزوّد Solvix',vat_no='300000000000003',due_days=7 where id=1;
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000128a1','sys128@x.com'),('00000000-0000-0000-0000-0000000128a2','team128@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000128a1','sys128@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000128a2','team128@x.com','عضو','sysadmin') on conflict do nothing;
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000128a1';
update nv_staff set platform=false,plat_pages='{"leads":"view"}' where user_id='00000000-0000-0000-0000-0000000128a2';
create or replace function pg_temp.pl(tpl text, req text, rows jsonb) returns jsonb language sql security definer as $$
  select jsonb_build_object('meta',jsonb_build_object('id',d->>'id','ver',(d->>'ver')::int,'fp',d->>'fp','req',req),'sheet',d->>'sheet',
    'headers',(select jsonb_agg(c->'h' order by n) from jsonb_array_elements(d->'cols') with ordinality x(c,n)),'rows',rows,'file',tpl||'.xlsx') from (select nv_xtpl_def(tpl) d) x $$;
grant execute on function pg_temp.pl(text,text,jsonb) to anon;
-- a paid rental request (direct payment)
set role anon;
create temp table r as select nv_request_new('{"name":"خالد","company":"شركة خالد","email":"k@n128.test","phone":"0551234567","input":{"mode":"rent","assets":3000,"months":12,"users":4,"modules":["ai"]}}') j;grant select on r to public;
select nv_request_upload(j->>'token','buildings',pg_temp.pl('buildings',j->>'code','[["B1","مدرسة 1","1001","بريدة","الحي 1","","كبير","نعم","26.1","43.9","2","1500","أحمد","0551111111",""],["B2","مدرسة 2","","عنيزة","","","وسط","لا","","","","","","",""]]')) from r;
create temp table q1 as select nv_request_quote(j->>'token') j from r;grant select on q1 to public;
select nv_request_order((select j->>'token' from r),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q1),'accept',true,'signer',jsonb_build_object('name','خالد علي'),'buyer',jsonb_build_object('legal','شركة خالد المحدودة','vat_no','311111111111113','city','بريدة')));
reset role;
create temp table rid as select id,token,code,owner_code,invoice_id from nv_requests where code=(select j->>'code' from r);grant select on rid to public;
set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000128a1',false);
select pg_temp.ok(pg_temp.fails($q$select nv_request_approve((select id from rid))$q$,'request not paid'),'an unpaid request cannot be approved');
reset role;select nv_inv_gateway_paid((select invoice_id from rid),'p128',(select total from nv_invoices where id=(select invoice_id from rid)),'card');
set role anon;
select pg_temp.ok((select (nv_request_space(token)->>'ready')::boolean=false and (nv_request_space(token)->>'approved')::boolean=false from rid),'the client page: not approved yet, no space');
set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000128a2',false);
select pg_temp.ok(pg_temp.fails($q$select nv_request_approve((select id from rid))$q$,'only the platform owner'),'a team member cannot approve (platform owner only)');
select pg_temp.ok((select nv_request_draft(id)->>'code' from rid)=(select code from rid),'a team member with requests can read the draft');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000128a1',false);
create temp table d1 as select nv_request_approve((select id from rid),'موافق') j;grant select on d1 to public;
select pg_temp.ok((select j->>'approved_at' is not null and j->>'approved_name'='مالك المنصة' from d1),'the platform owner approves the paid request');
select pg_temp.ok((select j->'client'->>'name'='شركة خالد المحدودة' and j->'client'->>'email'='k@n128.test' and j->'client'->>'plan'='custom' and j->'client'->>'vat_no'='311111111111113' from d1),'the draft client: legal name, e-mail, tax data');
select pg_temp.ok((select (j->'client'->>'max_assets')::int=3000 and (j->'client'->>'max_schools')::int=2 and (j->'client'->>'max_staff')::int=4 and j->'client'->'modules'='{"ai":true}' from d1),'rental limits from the quotation and the file (assets, buildings, users, parts)');
select pg_temp.ok((select (j->'client'->>'ends_at')::date=(j->'client'->>'starts_at')::date+interval '12 months' and j->'project'->>'code'=(select code from rid) and j->'project'->>'kind'='baseline' and (j->>'buildings_rows')::int=2 from d1),'dates (12 months), the project and the file rows');
select pg_temp.ok((select jsonb_typeof(j->'existing')='null' from d1),'no existing client for this owner');
create temp table b1 as select nv_request_buildings((select id from rid)) j;grant select on b1 to public;
select pg_temp.ok((select jsonb_array_length(j)=2 and j->0->>'ident'='B1' and j->0->>'moe'='1001' and j->0->>'city'='بريدة' and j->0->>'district'='الحي 1' and j->0->>'lat'='26.1'
  and j->0->>'description' like '%الحجم: كبير%' and j->0->>'description' like '%ممثل المبنى: أحمد 0551111111%' and (j->0->>'row')::int=2 from b1),'the buildings of the file in the import shape (size / floors / area / representative in the description)');
reset role;
-- client-manager makes the client and links it (service role)
insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,plan) values ('00000000-0000-0000-0000-00000012c001','شركة خالد المحدودة','خالد','k@n128.test','https://k128.supabase.co','sb_publishable_x','{}','https://x/','custom');
select pg_temp.ok((select code from nv_clients where id='00000000-0000-0000-0000-00000012c001')<>(select owner_code from rid),'a new client row first gets the next code');
set role service_role;
select nv_request_client_link_svc((select id from rid),'00000000-0000-0000-0000-00000012c001');
reset role;
select pg_temp.ok((select code from nv_clients where id='00000000-0000-0000-0000-00000012c001')=(select owner_code from rid),'the client keeps the owner code of his first request');
select pg_temp.ok((select vat_no='311111111111113' and city='بريدة' from nv_clients where id='00000000-0000-0000-0000-00000012c001'),'his tax data comes from the order');
select pg_temp.ok((select client_id='00000000-0000-0000-0000-00000012c001' from nv_invoices where id=(select invoice_id from rid)),'the invoice now belongs to the client');
select pg_temp.ok((select status='won' and linked_at is not null from nv_requests where id=(select id from rid)),'the request is «won» and linked');
set role anon;select pg_temp.ok(pg_temp.fails($q$select nv_request_client_link_svc((select id from rid),'00000000-0000-0000-0000-00000012c001')$q$,'permission denied'),'visitors cannot link');
set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000128a1',false);
select pg_temp.ok(pg_temp.fails($q$select nv_request_client_link((select id from rid),'00000000-0000-0000-0000-00000012c002')$q$,'client not found|another client'),'a linked request cannot move to another client');
select pg_temp.ok(pg_temp.fails($q$select nv_request_done((select id from rid),gen_random_uuid())$q$,'project not found'),'done needs a project of that client');
reset role;insert into nv_client_projects(id,client_id,code,name,kind) values ('00000000-0000-0000-0000-00000012c0f1','00000000-0000-0000-0000-00000012c001',(select code from rid),'مشروع','baseline');
set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000128a1',false);
select pg_temp.ok((select nv_request_done((select id from rid),'00000000-0000-0000-0000-00000012c0f1')->>'provisioned_at') is not null,'the preparation is recorded with its project');
select pg_temp.ok((select x->'client'->>'code'=(select owner_code from rid) and x->>'provisioned_at' is not null from jsonb_array_elements(nv_requests_list(30)) x where x->>'code'=(select code from rid)),'the team list shows the client and the preparation');
reset role;update nv_clients set status='active' where id='00000000-0000-0000-0000-00000012c001';
set role anon;
select pg_temp.ok((select (nv_request_space(token)->>'ready')::boolean and nv_request_space(token)->>'project_url'='https://k128.supabase.co' and nv_request_space(token)->>'email'='k***@n128.test' from rid),'the client page shows where his space is (masked e-mail)');
-- a second paid request of the same owner goes to the existing client
create temp table r2 as select nv_request_new('{"name":"خالد","email":"k@n128.test","phone":"0551234567","input":{"mode":"rent","assets":1000,"months":6}}') j;grant select on r2 to public;
reset role;
select pg_temp.ok((select j->>'owner_code' from r2)=(select owner_code from rid),'the same e-mail keeps the same owner code');
update nv_requests set status='paid' where code=(select j->>'code' from r2);
set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000128a1',false);
create temp table d2 as select nv_request_approve((select (j->>'id')::uuid from r2)) j;
select pg_temp.ok((select j->'existing'->>'id'='00000000-0000-0000-0000-00000012c001' and (j->'existing'->>'provisioned')::boolean=false from d2),'the draft finds the existing client of this owner');
select nv_request_client_link((select (j->>'id')::uuid from r2),'00000000-0000-0000-0000-00000012c001');
reset role;
select pg_temp.ok((select status='won' and client_id='00000000-0000-0000-0000-00000012c001' from nv_requests where code=(select j->>'code' from r2)),'it is linked to the existing client (no new database)');
update nv_requests set invoice_id=null,contract_id=null,quote_id=null;delete from nv_payments;delete from nv_invoices where request_id is not null;
delete from nv_contracts where request_id is not null;delete from nv_quotes;delete from nv_request_files;delete from nv_requests;delete from nv_request_uploads;
delete from nv_client_projects where client_id='00000000-0000-0000-0000-00000012c001';delete from nv_clients where email like '%@n128.test';
delete from nv_staff where user_id in ('00000000-0000-0000-0000-0000000128a1','00000000-0000-0000-0000-0000000128a2');delete from auth.users where id in ('00000000-0000-0000-0000-0000000128a1','00000000-0000-0000-0000-0000000128a2');
