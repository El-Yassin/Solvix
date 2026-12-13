-- NV107 (migration 080): e-mail / company code → the client project's public connection (site project).
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
insert into nv_clients(id,name,contact_name,email,cc,project_url,publishable_key,credential_cipher,portal_url,status,provisioned_at,code)
 values ('00000000-0000-0000-0000-00000000e107','شركة الاختبار','مالك','Owner107@X.com',array['Second107@x.com'],'https://abc107.supabase.co','sb_publishable_abc','{}','https://site/','active',now(),'CL-0107'),
        ('00000000-0000-0000-0000-00000000e108','عقد لم يُقبل','مالك','wait107@x.com','{}','https://wait107.supabase.co','sb_publishable_w','{}','https://site/','contract',null,'CL-0108');
set role anon;
select pg_temp.ok(jsonb_array_length(public.nv_login_route(' owner107@x.com '))=1 and public.nv_login_route('owner107@x.com')->0->>'url'='https://abc107.supabase.co','the owner''s e-mail (any case, spaces) gives his project');
select pg_temp.ok(public.nv_login_route('owner107@x.com')->0->>'key'='sb_publishable_abc' and public.nv_login_route('owner107@x.com')->0 ?| array['credential_cipher','secret'] = false,'only the public address and key are returned');
select pg_temp.ok(jsonb_array_length(public.nv_login_route('second107@x.com'))=1,'a cc e-mail also finds the project');
select pg_temp.ok(jsonb_array_length(public.nv_login_route('nobody@x.com'))=0 and jsonb_array_length(public.nv_login_route('not-an-email'))=0,'an unknown or malformed e-mail gives nothing');
select pg_temp.ok(jsonb_array_length(public.nv_login_route('wait107@x.com'))=0 and public.nv_login_code('CL-0108') is null,'a client not provisioned yet (contract) is not returned');
select pg_temp.ok(public.nv_login_code('cl-0107')->>'name'='شركة الاختبار','the company code (any case) gives the project');
select pg_temp.ok(public.nv_login_code('bad code!') is null,'a malformed code gives nothing');
select public.nv_login_route('flood107@x.com') from generate_series(1,10);
select pg_temp.ok(pg_temp.fails($q$select public.nv_login_route('flood107@x.com')$q$,'too many attempts'),'more than 10 lookups an hour for one e-mail are refused');
select pg_temp.ok(pg_temp.fails($q$select * from nv_login_route_log$q$,'permission denied'),'the attempts log is not readable');
