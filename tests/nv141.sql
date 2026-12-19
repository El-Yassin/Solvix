-- NV141 (migration 099): a read-only public link per quotation.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
insert into public.nv_requests(id,code,token,owner_code,name,email,phone,mode,kind,input,typed,quote)
 values('00000000-0000-0000-0000-000000141a01','RQ-2099-0141',repeat('a',64),'CL-0141','عميل','c141@x.com','0551112233','service','baseline','{"mode":"service","assets":10}','{"mode":"service","assets":10}','{"total":100}');
insert into public.nv_quotes(no,request_id,ver,valid_until,input,quote,buyer,seller,hash)
 values('QT-2099-0141','00000000-0000-0000-0000-000000141a01',1,current_date+30,'{"mode":"service","assets":10}','{"total":5750,"lines":[]}',
  '{"name":"عميل","company":"جهة","email":"c141@x.com","phone":"0551112233"}','{"name":"Solvix"}',repeat('b',64));
select pg_temp.ok((select view_token ~ '^[0-9a-f]{64}$' from nv_quotes where no='QT-2099-0141'),'a new quotation gets its own 64-hex read-only token');
select pg_temp.ok((select view_token<>(select token from nv_requests where code='RQ-2099-0141') from nv_quotes where no='QT-2099-0141'),'the read-only token is not the request token (which allows editing)');
select pg_temp.ok((select nv_req_quote_view(q)->>'vt'=q.view_token from nv_quotes q where no='QT-2099-0141'),'the request page receives the token to print it in the QR');
create temp table vt as select view_token t from nv_quotes where no='QT-2099-0141';grant select on vt to public;
set role anon;
select pg_temp.ok((select nv_quote_public(t)->>'no' from vt)='QT-2099-0141' and (select (nv_quote_public(t)->>'readonly')::boolean from vt),'a visitor with the link reads the quotation, marked read-only');
select pg_temp.ok((select (nv_quote_public(t)->'quote'->>'total')::numeric from vt)=5750,'the frozen price is shown');
select pg_temp.ok((select not (nv_quote_public(t)->'buyer' ? 'email') and not (nv_quote_public(t)->'buyer' ? 'phone') and nv_quote_public(t)->'buyer'->>'company'='جهة' from vt),'the buyer''s e-mail and phone are not in the public copy');
select pg_temp.ok((select not (nv_quote_public(t) ? 'vt') from vt),'the public copy does not repeat its token');
select pg_temp.ok(pg_temp.fails($q$select nv_quote_public(repeat('c',64))$q$,'invalid link'),'an unknown token is refused');
select pg_temp.ok(pg_temp.fails($q$select nv_quote_public('x')$q$,'invalid link'),'a malformed token is refused');
select pg_temp.ok(pg_temp.fails($q$select * from nv_quotes$q$,'permission denied'),'the quotations table stays closed to visitors');
select pg_temp.ok(pg_temp.fails($q$select nv_req_quote_view(q) from nv_quotes q$q$,'permission denied'),'the internal view function stays closed to visitors');
reset role;
