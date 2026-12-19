-- NV125 (migration 090): the public price calculator and price requests with a fixed owner code.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
delete from nv_requests;
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000125a1','sys125@x.com'),('00000000-0000-0000-0000-0000000125a2','adm125@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000125a1','sys125@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000125a2','adm125@x.com','','sysadmin') on conflict do nothing;
update nv_staff set platform=(user_id='00000000-0000-0000-0000-0000000125a1') where user_id in ('00000000-0000-0000-0000-0000000125a1','00000000-0000-0000-0000-0000000125a2');
create temp table base as select coalesce(max(substring(code from '^CL-([0-9]+)$')::int),0) n from nv_clients;
grant select on base to anon, authenticated;
create temp table expq as select nv_price_calc(nv_price_cur(),'{"mode":"service","kind":"baseline","levels":4,"assets":2000,"labels":0,"buildings":{"كبير":4,"وسط":10},"far":2,"reports":"","view_months":0}') j;
grant select on expq to anon;
create temp table expr as select nv_price_calc(nv_price_cur(),nv_req_input('{"mode":"rent","assets":3000,"users":8,"modules":["ai"],"months":12,"billing":"year","labels":100}')) j;
grant select on expr to anon;
set role anon;
select pg_temp.ok(pg_temp.fails($q$select * from nv_requests$q$,'permission denied'),'visitors cannot read the requests table');
select pg_temp.ok((nv_price_public()->'sizes')='["كبير","وسط","صغير"]' and nv_price_public()->'kinds' ? 'validation' and (nv_price_public()::text ~ '"price"' or to_regproc('public.nv_price_fill') is not null),'the public form data lists the choices (since NV130 also every unit price: the owner chose open prices)');
select pg_temp.ok(nv_price_quote('{"mode":"service","assets":2000,"buildings":{"كبير":4,"وسط":10},"far":2,"x":"y"}')=(select j from expq),'the live price is nv_price_calc of the current table (unknown keys dropped)');
select pg_temp.ok((nv_price_quote('{"mode":"rent","assets":3000,"users":8,"modules":["ai"],"months":12,"billing":"year","labels":100}')->>'total')::numeric=(select (j->>'total')::numeric from expr),'a rent quote = the price function on the current (example) table');
select pg_temp.ok((nv_price_quote('{"mode":"rent","months":999,"levels":40}')->>'months')::int=60,'inputs are clamped');
select pg_temp.ok(pg_temp.fails($q$select nv_price_quote('{"mode":"service"}')$q$,'positive asset count required'),'a service quote needs a positive asset count (NV139)');
-- requests
create temp table r1 as select nv_request_new('{"name":"أحمد علي","company":"شركة أ","email":"Ahmad@X.com","phone":"٠٥٥١٢٣٤٥٦٧","input":{"mode":"service","kind":"validation","levels":5,"assets":500,"buildings":{"وسط":3}}}') j;
select pg_temp.ok((select j->>'code' ~ '^RQ-\d{4}-0001$' and j->>'token' ~ '^[0-9a-f]{64}$' from r1),'a request gets RQ-YYYY-0001 and a private 64-hex link');
select pg_temp.ok((select j->>'owner_code'='CL-'||lpad((n+1)::text,4,'0') and not (j->>'owner_known')::boolean from r1, base),'a new e-mail gets the next owner code of the CL series');
select pg_temp.ok((select (j->'quote'->>'total')=(nv_price_quote('{"mode":"service","kind":"validation","levels":5,"assets":500,"buildings":{"وسط":3}}')->>'total') from r1),'the stored price is the server price');
create temp table r2 as select nv_request_new('{"name":"أحمد","email":"ahmad@x.com","phone":"966551234567","input":{"mode":"rent","assets":100}}') j;
select pg_temp.ok((select r2.j->>'owner_code'=r1.j->>'owner_code' and (r2.j->>'owner_known')::boolean and r2.j->>'code' like '%-0002' from r1,r2),'the same e-mail keeps the same owner code (any case)');
create temp table r3 as select nv_request_new('{"name":"سارة","email":"sara@y.com","phone":"0561112223","input":{"mode":"service","assets":10}}') j;
select pg_temp.ok((select substring(j->>'owner_code' from 4)::int=n+2 from r3, base),'another e-mail gets the following code');
select pg_temp.ok((select j->'ok'='true'::jsonb and not j ? 'code' from (select nv_request_new('{"name":"bot","email":"b@b.com","phone":"0500000000","website":"x","input":{"mode":"service","assets":1}}') j) x),'a bot (filled hidden field) is accepted silently and nothing is stored');
select pg_temp.ok(pg_temp.fails($q$select nv_request_new('{"name":"ع","email":"a@b.com","phone":"0500000000","input":{"assets":1}}')$q$,'name required'),'a name is required');
select pg_temp.ok(pg_temp.fails($q$select nv_request_new('{"name":"علي","email":"ab.com","phone":"0500000000","input":{"assets":1}}')$q$,'invalid email'),'a valid e-mail is required (the owner code is tied to it)');
select pg_temp.ok(pg_temp.fails($q$select nv_request_new('{"name":"علي","email":"a@b.com","phone":"12345","input":{"assets":1}}')$q$,'invalid phone'),'a Saudi mobile is required');
select pg_temp.ok(pg_temp.fails($q$select nv_request_new('{"name":"علي","email":"a@b.com","phone":"0500000000","input":{"mode":"service"}}')$q$,'positive asset count required'),'a request without a price is refused');
select nv_request_new('{"name":"أحمد","email":"ahmad@x.com","phone":"0551234567","input":{"assets":1}}');select nv_request_new('{"name":"أحمد","email":"ahmad@x.com","phone":"0551234567","input":{"assets":1}}');select nv_request_new('{"name":"أحمد","email":"ahmad@x.com","phone":"0551234567","input":{"assets":1}}');
select pg_temp.ok(pg_temp.fails($q$select nv_request_new('{"name":"أحمد","email":"ahmad@x.com","phone":"0551234567","input":{"assets":1}}')$q$,'too many requests'),'at most 5 requests a day per e-mail / phone');
-- the private link
select pg_temp.ok((select nv_request_view(j->>'token')->>'code'=j->>'code' and nv_request_view(j->>'token')->>'phone'='0551234567' from r1),'the private link shows the request (phone normalised to 05…)');
select pg_temp.ok(pg_temp.fails($q$select nv_request_view(repeat('a',64))$q$,'invalid link'),'a wrong link is refused');
select pg_temp.ok(pg_temp.fails($q$select nv_request_mail_claim(gen_random_uuid())$q$,'permission denied'),'visitors cannot claim the welcome mail');
grant select on r1, r2, r3 to public;
reset role;
select pg_temp.ok((select seen_at is not null from nv_requests where code=(select j->>'code' from r1)),'opening the link marks it seen');
-- the welcome mail: service role, once
set role service_role;
select pg_temp.ok((select nv_request_mail_claim((j->>'id')::uuid)->>'to'='ahmad@x.com' from r1),'the mail goes to the request e-mail (lower case)');
select pg_temp.ok((select nv_request_mail_claim((j->>'id')::uuid) is null from r1),'the mail is claimed once');
reset role;
-- a platform client with that e-mail: his own code + id
insert into nv_clients(name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url) values ('عميل قائم','م','client@z.com','https://z125.supabase.co','sb_publishable_x','{}','https://z125.example');
set role anon;
create temp table r4 as select nv_request_new('{"name":"عميل","email":"Client@z.com","phone":"0571112223","input":{"assets":10}}') j;
grant select on r4 to public;
reset role;
select pg_temp.ok((select j->>'owner_code'=(select code from nv_clients where email='client@z.com') and (j->>'owner_known')::boolean from r4) and (select client_id is not null from nv_requests where email='client@z.com'),'an e-mail of an existing platform client gets his own code and is linked to him');
select pg_temp.ok((select count(*)=0 from nv_clients where code is not null and lower(code) in (select lower(owner_code) from nv_requests) and lower(email)<>all(select lower(email) from nv_requests)),'a new platform client never takes a code already given to a request');
-- the platform team
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000125a1',false);
select pg_temp.ok(jsonb_array_length(nv_requests_list(30))=7,'the platform owner lists the requests');
select pg_temp.ok((nv_request_set((select (j->>'id')::uuid from r1),'contacted','اتصلت به')->>'ok')::boolean,'the platform owner follows a request');
select pg_temp.ok(pg_temp.fails($q$select nv_request_set(gen_random_uuid(),'weird')$q$,'invalid status'),'an unknown status is refused');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000125a2',false);
select pg_temp.ok(pg_temp.fails($q$select nv_requests_list(30)$q$,'only the platform owner'),'another system Admin (not the platform team) is refused');
reset role;
select pg_temp.ok((select status='contacted' and note='اتصلت به' and handled_by is not null from nv_requests where id=(select (j->>'id')::uuid from r1)),'the follow-up is stored with who did it');
-- a kind turned off cannot be requested
update nv_price_cfg set cfg=jsonb_set(cfg,'{kinds,reconciliation,on}','false');
insert into nv_price_cfg(cfg,ver) select jsonb_set(nv_price_default(),'{kinds,reconciliation,on}','false'),1 where not exists(select 1 from nv_price_cfg);
set role anon;
select pg_temp.ok(not (nv_price_public()->'kinds' ? 'reconciliation'),'a kind turned off disappears from the public form');
select pg_temp.ok(pg_temp.fails($q$select nv_price_quote('{"kind":"reconciliation","assets":10}')$q$,'kind not offered'),'and cannot be priced');
reset role;
-- clean up
delete from nv_price_cfg; delete from nv_requests;
delete from nv_clients where email='client@z.com';
delete from nv_staff where user_id in ('00000000-0000-0000-0000-0000000125a1','00000000-0000-0000-0000-0000000125a2');
delete from auth.users where id in ('00000000-0000-0000-0000-0000000125a1','00000000-0000-0000-0000-0000000125a2');
