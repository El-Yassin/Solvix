-- NV76 (migration 058): contracts — create (system Admin), public view by link, e-mail code, acceptance with the text fingerprint, void, list.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000076a1','sys76@x.com'),('00000000-0000-0000-0000-0000000076a2','own76@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000076a1','sys76@x.com','sysadmin'),('00000000-0000-0000-0000-0000000076a2','own76@x.com','owner') on conflict do nothing;
-- NV77: companies, contracts and client requests belong to the platform owner (an Admin with the platform flag)
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000076a1';
delete from nv_contracts where client_id in (select id from nv_clients where project_url like 'https://t76-%');
delete from nv_clients where project_url like 'https://t76-%';
delete from nv_contracts where client_id is null;delete from nv_contract_templates where code='licence' and version>1;update nv_contract_templates set active=true where code='licence' and version=1;
insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,status)
values ('00000000-0000-0000-0000-00000000c076','عميل العقد','مدير العميل','boss@client76.test','https://t76-a.supabase.co','sb_publishable_x','{}','https://portal.example/','contract');
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create temp table ct(k text primary key, v jsonb); grant all on ct to public;
select pg_temp.ok((select count(distinct code) from nv_contract_templates where code in('licence','service'))=2,'two starter templates (licence, managed service)');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000076a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_tpl_list()$q$,'only the platform owner'),'a client owner cannot read the templates');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000076a1',false);
select pg_temp.ok((public.nv_contract_tpl_save('{"code":"licence","kind":"licence","title":"ترخيص v2","body_ar":"عقد {{no}} مع {{customer}} الإجمالي {{total}}","body_en":"Agreement {{no}} with {{customer}}, total {{total}}"}')->>'version')='2','saving a template makes a new version');
reset role;
select pg_temp.ok((select count(*) from nv_contract_templates where code='licence' and active)=1,'only the latest version is active');
insert into ct select 'tl', to_jsonb(id::text) from nv_contract_templates where code='licence' and active;
insert into ct select 'ts', to_jsonb(id::text) from nv_contract_templates where code='service' and active;
update ct set v=jsonb_build_object('id',v#>>'{}') where k in('tl','ts');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000076a1',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_create(jsonb_build_object('client_id','00000000-0000-0000-0000-00000000c076','template_id',(select v->>'id' from ct where k='tl'),'signer','{"name":"س","email":"x"}'::jsonb,'terms','{"plan":"yearly","ends_at":"2027-12-31"}'::jsonb))$q$,'signer e-mail required'),'the signatory e-mail is required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_create(jsonb_build_object('client_id','00000000-0000-0000-0000-00000000c076','template_id',(select v->>'id' from ct where k='tl'),'signer','{"name":"سعد","email":"s@client76.test"}'::jsonb,'terms','{"plan":"weekly","ends_at":"2027-12-31"}'::jsonb))$q$,'invalid plan'),'an unknown plan is refused');
insert into ct select 'c1', public.nv_contract_create(jsonb_build_object('client_id','00000000-0000-0000-0000-00000000c076','template_id',(select v->>'id' from ct where k='tl'),
  'signer','{"name":"سعد المدير","capacity":"المدير العام","email":"Saad@Client76.test","mobile":"0500000000"}'::jsonb,
  'terms','{"plan":"yearly","starts_at":"2027-01-01","ends_at":"2027-12-31","max_schools":"200","max_projects":3,"modules":{"ai":true,"recon":false},"fee":"10000","payment_schedule":"سنوي مقدماً"}'::jsonb));
select pg_temp.ok((select v->>'no' from ct where k='c1') ~ '^CT-\d{4}-0001$' and length(select_token)=64,'contract created with a number and a 64-hex private link') from (select v->>'token' select_token from ct where k='c1') x;
reset role;
select pg_temp.ok((select terms->>'vat' from nv_contracts where id=(select (v->>'id')::uuid from ct where k='c1'))='1500.00' and (select terms->>'total' from nv_contracts where id=(select (v->>'id')::uuid from ct where k='c1'))='11500.00','VAT 15 % and the total are computed on the server');
select pg_temp.ok((select text_ar from nv_contracts where id=(select (v->>'id')::uuid from ct where k='c1')) like '%عميل العقد%11,500.00%','the text is filled with the client and the total');
-- public page: anyone with the link reads it, nobody without it
set role anon;
select pg_temp.ok((public.nv_contract_view((select v->>'token' from ct where k='c1'))->>'status')='sent' and (public.nv_contract_view((select v->>'token' from ct where k='c1'))->>'signer_email')='s***@client76.test','the link shows the contract; the e-mail is masked');
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_view(repeat('a',64))$q$,'invalid link'),'a wrong link reads nothing');
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_otp((select v->>'token' from ct where k='c1'))$q$,'permission denied'),'the browser cannot ask for the code directly (only the Edge Function)');
select pg_temp.ok(pg_temp.fails($q$select * from nv_contracts$q$,'permission denied'),'no direct read of the contracts table');
reset role;
-- the Edge Function (service role) sends the code and records the acceptance
set role service_role;
insert into ct select 'otp', public.nv_contract_otp((select v->>'token' from ct where k='c1'));
select pg_temp.ok((select v->>'email' from ct where k='otp')='saad@client76.test' and (select v->>'code' from ct where k='otp') ~ '^\d{6}$','a 6-digit code for the signatory e-mail (stored hashed)');
select pg_temp.ok((public.nv_contract_accept((select v->>'token' from ct where k='c1'),'000000x','سعد المدير','المدير العام',(select v->>'text_hash' from ct where k='c1'),'1.2.3.4','test'))->>'error'='invalid code','a wrong code is refused and counted');
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_contract_accept(%L,%L,'سعد المدير','',repeat('0',64),'','')$q$,(select v->>'token' from ct where k='c1'),(select v->>'code' from ct where k='otp')),'text changed'),'acceptance must carry the fingerprint of the text shown');
insert into ct select 'acc', public.nv_contract_accept((select v->>'token' from ct where k='c1'),(select v->>'code' from ct where k='otp'),'سعد المدير','المدير العام',(select v->>'text_hash' from ct where k='c1'),'1.2.3.4','Mozilla/5.0 test');
select pg_temp.ok((select (v->>'ok')::boolean and v->>'status'='accepted' and v->>'accepted_ip'='1.2.3.4' and v->>'accepted_hash'=(select v->>'text_hash' from ct where k='c1') from ct where k='acc'),'the right code accepts: name, IP, browser and fingerprint recorded');
select pg_temp.ok((select contract_id from nv_clients where id='00000000-0000-0000-0000-00000000c076')=(select (v->>'id')::uuid from ct where k='c1'),'the client is linked to its accepted contract');
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_otp((select v->>'token' from ct where k='c1'))$q$,'contract not open'),'no new code once accepted');
select public.nv_contract_activated((select (v->>'id')::uuid from ct where k='c1'), null);
select pg_temp.ok((select activated_at is not null from nv_contracts where id=(select (v->>'id')::uuid from ct where k='c1')),'the activation is recorded');
reset role;
set role anon;
select pg_temp.ok((public.nv_contract_view((select v->>'token' from ct where k='c1'))->'accepted'->>'name')='سعد المدير' and (public.nv_contract_view((select v->>'token' from ct where k='c1'))->'accepted'->>'activated')='true','the page shows the acceptance record afterwards');
reset role;
-- a second contract: void, expiry, too many codes
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000076a1',false);
insert into ct select 'c2', public.nv_contract_create(jsonb_build_object('client_id','00000000-0000-0000-0000-00000000c076','template_id',(select v->>'id' from ct where k='ts'),'days',3,
  'signer','{"name":"سعد","email":"s@client76.test"}'::jsonb,'terms','{"plan":"half","ends_at":"2027-06-30","fee":0}'::jsonb));
reset role;
select pg_temp.ok((select kind from nv_contracts where id=(select (v->>'id')::uuid from ct where k='c2'))='service','the model follows the template (managed service)');
set role authenticated;
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_contract_void(%L,'x')$q$,(select v->>'id' from ct where k='c2')),'reason required'),'cancelling needs a reason');
select public.nv_contract_void((select (v->>'id')::uuid from ct where k='c2'),'تعديل الأسعار');
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_contract_void(%L,'مرة أخرى')$q$,(select v->>'id' from ct where k='c1')),'only a contract waiting'),'an accepted contract cannot be cancelled');
select pg_temp.ok(jsonb_array_length(public.nv_contracts_list('00000000-0000-0000-0000-00000000c076'))=2 and not (public.nv_contracts_list('00000000-0000-0000-0000-00000000c076')->0 ? 'otp_hash'),'list of the client contracts without the code');
select pg_temp.ok(((select x from public.nv_clients_list() x where x->>'id'='00000000-0000-0000-0000-00000000c076')->'contract'->>'status')='void','the clients list shows the latest contract state');
insert into ct select 'c3', public.nv_contract_create(jsonb_build_object('client_id','00000000-0000-0000-0000-00000000c076','template_id',(select v->>'id' from ct where k='tl'),
  'signer','{"name":"سعد","email":"s@client76.test"}'::jsonb,'terms','{"plan":"trial","ends_at":"2027-01-31"}'::jsonb));
reset role;
set role service_role;
select public.nv_contract_otp((select v->>'token' from ct where k='c3')) from generate_series(1,5);
select pg_temp.ok(pg_temp.fails($q$select public.nv_contract_otp((select v->>'token' from ct where k='c3'))$q$,'too many codes'),'at most 5 codes an hour');
reset role;
update nv_contracts set expires_at=now()-interval '1 minute' where id=(select (v->>'id')::uuid from ct where k='c3');
set role anon;
select pg_temp.ok((public.nv_contract_view((select v->>'token' from ct where k='c3'))->>'status')='expired','an expired link shows «expired»');
reset role;
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000076a1',false);
select pg_temp.ok((public.nv_schema_level()->>'latest')>='058','the database status card knows 058');
reset role;
delete from nv_contracts where client_id='00000000-0000-0000-0000-00000000c076';delete from nv_clients where id='00000000-0000-0000-0000-00000000c076';
delete from nv_contract_templates where code='licence' and version>1;update nv_contract_templates set active=true where code='licence' and version=1;
