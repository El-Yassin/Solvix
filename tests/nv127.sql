-- NV127 (migration 092): save with reminders, the formal quotation, the order (contract or direct payment), the invoice and the payment.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
delete from nv_quotes;delete from nv_payments;update nv_requests set invoice_id=null,contract_id=null,quote_id=null;
delete from nv_invoices where request_id is not null;delete from nv_contracts where request_id is not null;delete from nv_requests;delete from nv_price_cfg;delete from nv_request_uploads;
update nv_billing set seller_ar='',vat_no='' where id=1;delete from nv_inv_seq where k like 'QT-%';
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000127a1','sys127@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000127a1','sys127@x.com','مالك المنصة','sysadmin') on conflict do nothing;
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000127a1';
create or replace function pg_temp.pl(tpl text, req text, rows jsonb) returns jsonb language sql security definer as $$
  select jsonb_build_object('meta',jsonb_build_object('id',d->>'id','ver',(d->>'ver')::int,'fp',d->>'fp','req',req),'sheet',d->>'sheet',
    'headers',(select jsonb_agg(c->'h' order by n) from jsonb_array_elements(d->'cols') with ordinality x(c,n)),'rows',rows,'file',tpl||'.xlsx') from (select nv_xtpl_def(tpl) d) x $$;
grant execute on function pg_temp.pl(text,text,jsonb) to anon;
set role anon;
-- a rental (baseline): the buildings file is the only required file
create temp table r as select nv_request_new('{"name":"أحمد","company":"شركة المباني","email":"a127@x.com","phone":"0551234567","input":{"mode":"rent","assets":3000,"months":12,"users":3}}') j;grant select on r to public;
create or replace function pg_temp.t() returns text language sql as $$ select j->>'token' from r $$;
create temp table rs as select nv_request_new('{"name":"سالم","company":"خدمة كاملة","email":"s127@x.com","phone":"0561112233","input":{"mode":"service","assets":5,"buildings":{"كبير":2}}}') j;grant select on rs to public;
select pg_temp.ok(pg_temp.fails($q$select nv_request_quote((select j->>'token' from rs))$q$,'files incomplete'),'no quotation before the required files are good (managed service: buildings file)');
select pg_temp.ok((select (nv_request_deal(pg_temp.t())->>'files_ok')::boolean),'NV137: a baseline rental needs no file before its quotation');
select pg_temp.ok((select (j->>'remind')::boolean and jsonb_typeof(j->'quote')='null' and not (j->>'seller_ready')::boolean and (j->>'contract_ok')::boolean from (select nv_request_deal(pg_temp.t()) j) z),'the deal: reminders on, no quotation, a contract template exists');
select nv_request_upload(pg_temp.t(),'buildings',pg_temp.pl('buildings',(select j->>'code' from r),'[["B1","مدرسة 1","","بريدة","","","كبير","نعم"],["B2","مدرسة 2","","بريدة","","","وسط","لا"]]'));
create temp table q1 as select nv_request_quote(pg_temp.t()) j;grant select on q1 to public;
select pg_temp.ok((select j->>'no' ~ '^QT-\d{4}-0001$' and j->>'status'='issued' and (j->>'ver')::int=1 and length(j->>'hash')=64 and not (j->>'reused')::boolean from q1),'a formal quotation QT-YYYY-0001 is issued with its fingerprint');
select pg_temp.ok((select (j->'quote'->>'total')::numeric=(select (nv_request_page(pg_temp.t())->'quote'->>'total')::numeric) and (j->>'valid_until')::date=(now() at time zone 'Asia/Riyadh')::date+30 from q1),'it freezes the stored price; valid 30 days');
select pg_temp.ok((select j->'buyer'->>'company'='شركة المباني' and j->>'owner_code' ~ '^CL-' from q1),'buyer data and owner code are on it');
select pg_temp.ok((select (j->>'reused')::boolean and j->>'no'=(select j->>'no' from q1) from (select nv_request_quote(pg_temp.t()) j) z),'asking again with the same data returns the same quotation');
select nv_request_update(pg_temp.t(),'{"input":{"mode":"rent","assets":3000,"months":24,"users":3}}');
create temp table q2 as select nv_request_quote(pg_temp.t()) j;grant select on q2 to public;
select pg_temp.ok((select j->>'no' ~ '-0002$' and (j->>'ver')::int=2 from q2),'a change makes a new quotation');
select pg_temp.ok((select j->'quotes'->1->>'status'='superseded' and j->'quotes'->0->>'status'='issued' and j->>'status'='quoted' from (select nv_request_deal(pg_temp.t()) j) z),'the old one is superseded; the request is «quoted»');
select pg_temp.ok((select nv_request_quote_get(pg_temp.t(),(select j->>'no' from q1))->>'status')='superseded','an old quotation can still be read for printing');
-- save / reminders
select pg_temp.ok((select not (j->>'remind')::boolean and j->>'saved_at' is not null from (select nv_request_save(pg_temp.t(),false) j) z),'save: the client turns the reminders off');
select nv_request_save(pg_temp.t(),true);
-- order: direct payment
select pg_temp.ok(pg_temp.fails($q$select nv_request_order(pg_temp.t(),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q1),'accept',true,'signer',jsonb_build_object('name','أحمد علي')))$q$,'quote changed'),'an order needs the latest quotation');
select pg_temp.ok(pg_temp.fails($q$select nv_request_order(pg_temp.t(),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q2),'signer',jsonb_build_object('name','أحمد علي')))$q$,'acceptance required'),'an order needs the acceptance box');
select pg_temp.ok(pg_temp.fails($q$select nv_request_order(pg_temp.t(),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q2),'accept',true,'signer',jsonb_build_object('name','أحمد علي'),'buyer',jsonb_build_object('vat_no','123')))$q$,'invalid VAT number'),'a wrong VAT number is refused');
select pg_temp.ok(pg_temp.fails($q$select nv_request_order(pg_temp.t(),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q2),'accept',true,'signer',jsonb_build_object('name','أحمد علي')))$q$,'seller VAT number required'),'no invoice until the seller tax data is set');
reset role;update nv_billing set seller_ar='مزوّد Solvix',vat_no='300000000000003',due_days=7 where id=1;set role anon;
create temp table o1 as select nv_request_order(pg_temp.t(),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q2),'accept',true,
  'signer',jsonb_build_object('name','أحمد علي','capacity','المدير'),'buyer',jsonb_build_object('legal','شركة المباني المحدودة','vat_no','311111111111113','city','بريدة'))) j;grant select on o1 to public;
select pg_temp.ok((select j->>'go' ~ '^#invoice/[0-9a-f]{64}$' and j->>'status'='ordered' and j->>'pay_mode'='direct' and j->'invoice'->>'no' ~ '^INV-' from o1),'direct payment: the invoice is issued at once and the page goes to it');
select pg_temp.ok((select (j->'invoice'->>'total')::numeric=(select (j->'quote'->>'total')::numeric from q2) from o1),'the invoice total is the quotation total');
select pg_temp.ok((select (nv_inv_view(substr(j->>'go',10))->'buyer'->>'name')='شركة المباني المحدودة' and not (nv_inv_view(substr(j->>'go',10))->>'simplified')::boolean from o1),'the invoice page shows the legal buyer (a standard tax invoice with his VAT number)');
select pg_temp.ok((select j->>'go'=(select j->>'go' from o1) from (select nv_request_order(pg_temp.t(),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q2),'accept',true,'signer',jsonb_build_object('name','أحمد علي'))) j) z),'ordering again returns the same invoice');
select pg_temp.ok(pg_temp.fails($q$select nv_request_update(pg_temp.t(),'{"project":{"name":"x"}}')$q$,'request closed'),'an ordered request cannot be edited');
select pg_temp.ok(pg_temp.fails($q$select nv_request_unorder(pg_temp.t())$q$,'already invoiced'),'no going back once invoiced');
select pg_temp.ok(pg_temp.fails($q$select nv_request_contract_done(gen_random_uuid())$q$,'permission denied'),'internal steps are not open to visitors');
reset role;
select pg_temp.ok((select accept->>'name'='أحمد علي' and accept->>'quote'=(select j->>'no' from q2) from nv_requests where code=(select j->>'code' from r)),'the acceptance record keeps the name and the quotation');
select nv_inv_gateway_paid((select invoice_id from nv_requests where code=(select j->>'code' from r)),'pay127',(select total from nv_invoices where id=(select invoice_id from nv_requests where code=(select j->>'code' from r))),'mada');
select pg_temp.ok((select status='paid' and paid_at is not null from nv_requests where code=(select j->>'code' from r)),'a paid invoice makes the request «paid»');
-- order: contract
set role anon;
create temp table r2 as select nv_request_new('{"name":"سارة","company":"جهة ب","email":"s127@x.com","phone":"0561234567","input":{"mode":"rent","assets":1000,"months":6}}') j;grant select on r2 to public;
create or replace function pg_temp.t2() returns text language sql as $$ select j->>'token' from r2 $$;
select nv_request_upload(pg_temp.t2(),'buildings',pg_temp.pl('buildings',(select j->>'code' from r2),'[["B1","مدرسة 1","","بريدة","","","كبير","نعم"]]'));
create temp table q3 as select nv_request_quote(pg_temp.t2()) j;grant select on q3 to public;
create temp table o2 as select nv_request_order(pg_temp.t2(),jsonb_build_object('mode','contract','quote_no',(select j->>'no' from q3),'accept',true,'signer',jsonb_build_object('name','سارة محمد','capacity','مديرة'))) j;grant select on o2 to public;
select pg_temp.ok((select j->>'go' ~ '^#contract/[0-9a-f]{64}$' and j->>'pay_mode'='contract' and j->'contract'->>'status'='sent' and jsonb_typeof(j->'invoice')='null' from o2),'contract: a contract is issued first, no invoice yet');
select pg_temp.ok((select (v->>'customer')='جهة ب' and v->'pay'->>'request'=(select j->>'code' from r2) and (v->'terms'->>'total')::numeric=(select (j->'quote'->>'total')::numeric from q3) and v->>'kind'='licence'
  from (select nv_contract_view(substr(j->>'go',11)) v from o2) z),'the contract page names the customer, the request and the quotation total (licence for a rental)');
select pg_temp.ok((select j->>'status'='quoted' and jsonb_typeof(j->'contract')='null' from (select nv_request_unorder(pg_temp.t2()) j) z),'before acceptance the client can go back to editing (the contract is cancelled)');
select pg_temp.ok(pg_temp.fails($q$select nv_request_order(pg_temp.t2(),jsonb_build_object('mode','contract','quote_no',(select j->>'no' from q3),'accept',true,'signer',jsonb_build_object('name','سارة محمد')))$q$,'quote changed'),'after going back, the quotation must be issued again');
create temp table q4 as select nv_request_quote(pg_temp.t2()) j;grant select on q4 to public;
create temp table o3 as select nv_request_order(pg_temp.t2(),jsonb_build_object('mode','contract','quote_no',(select j->>'no' from q4),'accept',true,'signer',jsonb_build_object('name','سارة محمد'))) j;grant select on o3 to public;
reset role;
select pg_temp.ok((select status from nv_contracts where token=substr((select j->>'go' from o2),11))='void','the first contract was cancelled when the client went back');
create temp table k3 as select id,token from nv_contracts where token=substr((select j->>'go' from o3),11);
select nv_contract_accept((select token from k3),(select nv_contract_otp((select token from k3))->>'code'),'سارة محمد','مديرة',(select text_hash from nv_contracts where id=(select id from k3)),'1.2.3.4','test');
create temp table d3 as select nv_request_contract_done((select id from k3)) j;
select pg_temp.ok((select j->>'no' ~ '^INV-' and length(j->>'invoice')=64 from d3),'after acceptance the invoice is issued');
select pg_temp.ok((select (nv_request_contract_done((select id from k3)))->>'no'=(select j->>'no' from d3)),'once only');
select pg_temp.ok((select nv_contract_view((select token from k3))->'pay'->>'invoice'=(select j->>'invoice' from d3)),'the contract page links to the invoice');
-- a credit note brings the request back
create temp table iv2 as select invoice_id from nv_requests where code=(select j->>'code' from r2);grant select on iv2 to public;
set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000127a1',false);
select nv_inv_credit((select invoice_id from iv2),'خطأ في البيانات');
select pg_temp.ok((select x->'qt'->>'no' is not null and x->>'status'='quoted' and jsonb_typeof(x->'inv')='null' from jsonb_array_elements(nv_requests_list(30)) x where x->>'code'=(select j->>'code' from r2)),'a credit note (allowed without a client account) returns the request to «quoted»');
select pg_temp.ok((select x->>'status'='paid' and x->'inv'->>'status'='paid' and x->>'pay_mode'='direct' from jsonb_array_elements(nv_requests_list(30)) x where x->>'code'=(select j->>'code' from r)),'the team list shows the quotation, the order and the payment');
reset role;
-- reminders
update nv_requests set updated_at=now()-interval '3 days',remind=true,remind_n=0 where code=(select j->>'code' from r2);
create temp table m1 as select nv_request_remind_claim(20) j;
select pg_temp.ok((select jsonb_array_length(j)=1 and j->0->>'code'=(select j->>'code' from r2) and (j->0->>'n')::int=1 and j->0->>'quote_no' is not null from m1),'an idle request gets its first reminder (the paid one does not)');
select pg_temp.ok((select jsonb_array_length(nv_request_remind_claim(20))=0),'a reminder is claimed once');
update nv_requests set remind_at=now()-interval '6 days',updated_at=now()-interval '6 days' where code=(select j->>'code' from r2);
select pg_temp.ok((select (nv_request_remind_claim(20)->0->>'n')::int=2),'the second one after 5 more days');
update nv_requests set remind=false,remind_at=now()-interval '30 days',updated_at=now()-interval '30 days' where code=(select j->>'code' from r2);
select pg_temp.ok((select jsonb_array_length(nv_request_remind_claim(20))=0),'reminders turned off are not sent');
-- an expired quotation cannot be ordered
set role anon;create temp table q5 as select nv_request_quote(pg_temp.t2()) j;grant select on q5 to public;reset role;
update nv_quotes set valid_until=current_date-1 where no=(select j->>'no' from q5);
set role anon;
select pg_temp.ok(pg_temp.fails($q$select nv_request_order(pg_temp.t2(),jsonb_build_object('mode','direct','quote_no',(select j->>'no' from q5),'accept',true,'signer',jsonb_build_object('name','سارة محمد')))$q$,'quote expired'),'an expired quotation cannot be ordered');
select pg_temp.ok((select nv_request_deal(pg_temp.t2())->'quote'->>'status')='expired','and it shows as expired');
reset role;
update nv_requests set invoice_id=null,contract_id=null,quote_id=null;delete from nv_payments;delete from nv_invoices where request_id is not null or ref_id in (select id from nv_invoices where request_id is not null);
delete from nv_contracts where request_id is not null;delete from nv_quotes;delete from nv_request_files;delete from nv_requests;delete from nv_request_uploads;
delete from nv_staff where user_id='00000000-0000-0000-0000-0000000127a1';delete from auth.users where id='00000000-0000-0000-0000-0000000127a1';
