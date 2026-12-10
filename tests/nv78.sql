-- NV78 (migration 060): tax invoices (VAT, QR, chained fingerprint), credit notes, payments, payment plans, gateway payments, public view.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000078a1','sys78@x.com'),('00000000-0000-0000-0000-0000000078a2','own78@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000078a1','sys78@x.com','sysadmin'),('00000000-0000-0000-0000-0000000078a2','own78@x.com','owner') on conflict do nothing;
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000078a1';
-- clean an earlier run (credit notes first: they point at their invoice)
delete from nv_payments where invoice_id in (select id from nv_invoices where client_id in (select id from nv_clients where project_url like 'https://t78-%'));
delete from nv_pay_plan where client_id in (select id from nv_clients where project_url like 'https://t78-%');
delete from nv_invoices where kind='credit' and client_id in (select id from nv_clients where project_url like 'https://t78-%');
delete from nv_invoices where client_id in (select id from nv_clients where project_url like 'https://t78-%');
delete from nv_clients where project_url like 'https://t78-%';
update nv_billing set seller_ar='',vat_no='',iban='',gateway=false where id=1;
insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,status)
values ('00000000-0000-0000-0000-00000000c078','عميل الفوترة','مدير العميل','boss@client78.test','https://t78-a.supabase.co','sb_publishable_x','{}','https://portal.example/','active');
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
-- field n of a TLV QR (base64)
create or replace function pg_temp.tlv(q text,n int) returns text language plpgsql as $$ declare b bytea:=decode(q,'base64'); i int:=0; t int; l int; begin
  while i<length(b) loop t:=get_byte(b,i); l:=get_byte(b,i+1); if t=n then return convert_from(substring(b from i+3 for l),'UTF8'); end if; i:=i+2+l; end loop; return null; end $$;
create temp table bt(k text primary key, v jsonb); grant all on bt to public;
insert into bt select 'seq', to_jsonb(coalesce((select n from nv_inv_seq where k='INV-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')),0));
insert into bt select 'cseq', to_jsonb(coalesce((select n from nv_inv_seq where k='CRN-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')),0));
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_billing_list()$q$,'only the platform owner'),'a client owner cannot read the invoices');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inv_issue('{}'::jsonb)$q$,'only the platform owner'),'a client owner cannot issue an invoice');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a1',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_inv_issue('{"client_id":"00000000-0000-0000-0000-00000000c078","lines":[{"t":"اشتراك","q":1,"p":100}]}'::jsonb)$q$,'seller VAT number required'),'no invoice before the seller VAT number is set');
select pg_temp.ok(pg_temp.fails($q$select public.nv_billing_set('{"seller_ar":"شركة البائع","vat_no":"123"}'::jsonb)$q$,'invalid VAT number'),'a VAT number must be 15 digits starting and ending with 3');
select pg_temp.ok(pg_temp.fails($q$select public.nv_billing_set('{"seller_ar":"شركة البائع","vat_no":"300000000000003","iban":"DE12"}'::jsonb)$q$,'invalid IBAN'),'a Saudi IBAN is checked');
select pg_temp.ok((public.nv_billing_set('{"seller_ar":"شركة البائع","seller_en":"Seller Co","vat_no":"300 0000 0000 0003","cr_no":"1010101010","iban":"SA03 8000 0000 6080 1016 7519","due_days":10}'::jsonb)->>'vat_no')='300000000000003','seller data saved (spaces removed)');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inv_issue('{"client_id":"00000000-0000-0000-0000-00000000c078","lines":[{"t":"","q":1,"p":100}]}'::jsonb)$q$,'line description required'),'a line needs a description');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inv_issue('{"client_id":"00000000-0000-0000-0000-00000000c078","lines":[{"t":"x","q":-1,"p":100}]}'::jsonb)$q$,'invalid line amount'),'a negative quantity is refused');
insert into bt select 'i1', public.nv_inv_issue('{"client_id":"00000000-0000-0000-0000-00000000c078","lines":[{"t":"اشتراك سنوي","q":1,"p":"10000"},{"t":"تدريب","q":2,"p":"333.335"}],"supply_from":"2027-01-01","supply_to":"2027-12-31"}'::jsonb);
reset role;
select pg_temp.ok((select (v->>'subtotal')::numeric from bt where k='i1')=10666.68 and (select (v->>'vat')::numeric from bt where k='i1')=1600.00 and (select (v->>'total')::numeric from bt where k='i1')=12266.68,'line amounts rounded, VAT 15 % and total');
select pg_temp.ok((select v->>'no' from bt where k='i1')='INV-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-'||lpad(((select v::int from bt where k='seq')+1)::text,5,'0'),'sequential number INV-YYYY-#####');
select pg_temp.ok((select (v->>'simplified')::boolean from bt where k='i1') and (select v->'buyer'->>'name' from bt where k='i1')='عميل الفوترة','a buyer without a VAT number gets a simplified tax invoice');
select pg_temp.ok((select v->>'due_date' from bt where k='i1')=((now() at time zone 'Asia/Riyadh')::date+10)::text,'due date = issue date + the seller''s due days');
select pg_temp.ok(pg_temp.tlv((select v->>'qr' from bt where k='i1'),1)='شركة البائع' and pg_temp.tlv((select v->>'qr' from bt where k='i1'),2)='300000000000003'
  and pg_temp.tlv((select v->>'qr' from bt where k='i1'),4)='12266.68' and pg_temp.tlv((select v->>'qr' from bt where k='i1'),5)='1600.00'
  and pg_temp.tlv((select v->>'qr' from bt where k='i1'),3) ~ '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$','QR (TLV base64): seller, VAT number, time, total, VAT');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a1',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_tax_set('00000000-0000-0000-0000-00000000c078','{"vat_no":"311111111111112"}'::jsonb)$q$,'invalid VAT number'),'the buyer VAT number is checked too');
select public.nv_client_tax_set('00000000-0000-0000-0000-00000000c078','{"vat_no":"311111111111113","cr_no":"2020","address":"حي النخيل","city":"بريدة"}'::jsonb);
insert into bt select 'i2', public.nv_inv_issue('{"client_id":"00000000-0000-0000-0000-00000000c078","lines":[{"t":"رسوم إضافية","q":1,"p":"500"}]}'::jsonb);
reset role;
select pg_temp.ok(not (select (v->>'simplified')::boolean from bt where k='i2') and (select v->'buyer'->>'vat_no' from bt where k='i2')='311111111111113','a buyer with a VAT number gets a standard tax invoice with his number');
select pg_temp.ok((select prev_hash from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i2'))=(select hash from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i1')) and length((select hash from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i2')))=64,'each invoice carries the fingerprint of the previous one');
-- public page by the private link
set role anon;
select pg_temp.ok((public.nv_inv_view((select v->>'token' from bt where k='i1'))->>'remaining')::numeric=12266.68 and not (public.nv_inv_view((select v->>'token' from bt where k='i1')) ? 'client_id') and not (public.nv_inv_view((select v->>'token' from bt where k='i1')) ? 'token'),'the link shows the invoice and what is due, without internal ids');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inv_view(repeat('b',64))$q$,'invalid link'),'a wrong link reads nothing');
select pg_temp.ok(pg_temp.fails($q$select * from nv_invoices$q$,'permission denied'),'no direct read of the invoices table');
select pg_temp.ok(pg_temp.fails($q$select public.nv_inv_gateway_paid(gen_random_uuid(),'x',1,'card')$q$,'permission denied'),'the browser cannot record a gateway payment');
reset role;
-- payments
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a1',false);
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_pay_add('{"invoice_id":"%s","amount":"20000","method":"bank"}'::jsonb)$q$,(select v->>'id' from bt where k='i1')),'more than remaining'),'a payment cannot exceed what is due');
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_pay_add('{"invoice_id":"%s","amount":"10","method":"bitcoin"}'::jsonb)$q$,(select v->>'id' from bt where k='i1')),'invalid method'),'an unknown method is refused');
insert into bt select 'p1', public.nv_pay_add(jsonb_build_object('invoice_id',(select v->>'id' from bt where k='i1'),'amount','5000','method','bank','ref','TRX-1','paid_on','2027-01-05'));
reset role;
select pg_temp.ok((select status from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i1'))='partial' and (select paid from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i1'))=5000,'part paid by bank transfer');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a1',false);
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_inv_credit('%s','خطأ في المبلغ')$q$,(select v->>'id' from bt where k='i1')),'void payments first'),'a paid invoice is not credited before its payments are voided');
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_pay_void('%s','')$q$,(select v->>'id' from bt where k='p1')),'reason required'),'voiding a payment needs a reason');
select public.nv_pay_void((select (v->>'id')::uuid from bt where k='p1'),'حوالة مرتدة');
reset role;
select pg_temp.ok((select status from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i1'))='issued' and (select paid from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i1'))=0,'a voided payment no longer counts');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a1',false);
insert into bt select 'c1', public.nv_inv_credit((select (v->>'id')::uuid from bt where k='i1'),'خطأ في المبلغ');
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_inv_credit('%s','مرة ثانية')$q$,(select v->>'id' from bt where k='i1')),'already credited'),'an invoice is credited once');
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_pay_add('{"invoice_id":"%s","amount":"10","method":"cash"}'::jsonb)$q$,(select v->>'id' from bt where k='i1')),'invoice credited'),'no payment on a credited invoice');
reset role;
select pg_temp.ok((select v->>'no' from bt where k='c1')='CRN-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-'||lpad(((select v::int from bt where k='cseq')+1)::text,5,'0') and (select v->>'kind' from bt where k='c1')='credit'
  and (select (v->>'total')::numeric from bt where k='c1')=12266.68 and (select status from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i1'))='credited','credit note CRN-YYYY-##### for the same amount; the invoice is marked credited');
select pg_temp.ok((select count(*) from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i1'))=1,'the original invoice is kept (never deleted)');
-- payment plan
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a1',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_plan_set('00000000-0000-0000-0000-00000000c078',null,'[{"due_date":"","label":"x","amount":1}]'::jsonb)$q$,'due date and label required'),'a plan row needs a date and a label');
select pg_temp.ok(jsonb_array_length(public.nv_plan_set('00000000-0000-0000-0000-00000000c078',null,'[{"due_date":"2027-01-01","label":"الربع الأول","amount":2500},{"due_date":"2027-04-01","label":"الربع الثاني","amount":2500},{"due_date":"2027-07-01","label":"الربع الثالث","amount":2500},{"due_date":"2027-10-01","label":"الربع الرابع","amount":2500}]'::jsonb))=4,'quarterly plan of four payments');
reset role;
insert into bt select 'pl1', to_jsonb((select id::text from nv_pay_plan where client_id='00000000-0000-0000-0000-00000000c078' and label='الربع الأول'));
set role authenticated;
insert into bt select 'i3', public.nv_plan_act((select (v#>>'{}')::uuid from bt where k='pl1'),'invoice');
select pg_temp.ok(pg_temp.fails(format($q$select public.nv_plan_act('%s','invoice')$q$,(select v#>>'{}' from bt where k='pl1')),'plan row not open'),'a plan row is invoiced once');
select pg_temp.ok(jsonb_array_length(public.nv_plan_set('00000000-0000-0000-0000-00000000c078',null,'[{"due_date":"2027-06-01","label":"الدفعة الثانية","amount":7500}]'::jsonb))=2,'replacing the plan keeps the invoiced row');
reset role;
select pg_temp.ok((select (v->>'total')::numeric from bt where k='i3')=2875.00 and (select status from nv_pay_plan where id=(select (v#>>'{}')::uuid from bt where k='pl1'))='invoiced'
  and (select invoice_id from nv_pay_plan where id=(select (v#>>'{}')::uuid from bt where k='pl1'))=(select (v->>'id')::uuid from bt where k='i3'),'the plan row becomes an invoice (2500 + 15 %) and is linked to it');
-- gateway (service role, verified by the function against the gateway API)
set role service_role;
select pg_temp.ok((public.nv_inv_pay_get((select v->>'token' from bt where k='i3'))->>'remaining')::numeric=2875,'the function reads what is due by the link');
select public.nv_inv_pay_link((select (v->>'id')::uuid from bt where k='i3'),'gw-inv-1','https://pay.example/i/1',2875);
select pg_temp.ok((public.nv_inv_by_gid('gw-inv-1')->>'no')=(select v->>'no' from bt where k='i3'),'a gateway notice is matched to its invoice');
select pg_temp.ok((public.nv_inv_gateway_paid((select (v->>'id')::uuid from bt where k='i3'),'pay-abc',2875,'mada')->>'dup')='false','a verified card payment is recorded');
select pg_temp.ok((public.nv_inv_gateway_paid((select (v->>'id')::uuid from bt where k='i3'),'pay-abc',2875,'mada')->>'dup')='true','the same gateway payment twice is recorded once');
reset role;
select pg_temp.ok((select status from nv_invoices where id=(select (v->>'id')::uuid from bt where k='i3'))='paid' and (select method from nv_payments where gateway_id='pay-abc')='mada','paid by mada through the gateway');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000078a1',false);
select pg_temp.ok(jsonb_array_length(public.nv_billing_list()->'invoices')>=4 and (public.nv_billing_list()->'clients'->0) ? 'vat_no','the platform owner reads invoices, payments, plans and clients');
select pg_temp.ok((public.nv_onboard_mark('00000000-0000-0000-0000-00000000c078','training',true)) ? 'training','a manual onboarding step can be marked');
select pg_temp.ok((public.nv_schema_level()->>'latest')>='060','database status knows migration 060');
reset role;
select pg_temp.ok((select (u->>'schema') from (select public.nv_usage_snapshot() u) x)='060','the client database reports level 060 to the onboarding wizard');
select pg_temp.ok((select count(*) from nv_audit where table_name='nv_invoices' and operation='ISSUE' and new_data->>'no'=(select v->>'no' from bt where k='i1'))=1,'every invoice is in the audit log');
