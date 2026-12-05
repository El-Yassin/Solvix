-- NV66: project separation. Run on a SECOND database (another customer project) after tests/nv66.sql ran on the first:
-- each project is its own database; project A's users and sessions are unknown here.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000066b1','sysB@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000066b1','sysB@x.com','sysadmin') on conflict do nothing;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
set role authenticated;
-- the system Admin of project A, signed in on project B
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000066a1',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_inventory_list44()$q$,'not permitted'),'project A''s Admin is not a member of project B');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_result('$q$||:'cy'||$q$')$q$,'not permitted'),'project A''s session id cannot be opened in project B');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_settle('$q$||:'cy'||$q$','a:c66-1','keep_open','approved','محاولة')$q$,'review permission required'),'project A''s Admin cannot approve in project B');
-- project B's own Admin sees only project B (no session from A)
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000066b1',false);
select pg_temp.ok(jsonb_array_length(public.nv_inventory_list44()->'cycles')=0,'project B''s Admin sees none of project A''s sessions');
select pg_temp.ok(pg_temp.fails($q$select public.nv_recon_result('$q$||:'cy'||$q$')$q$,'not permitted'),'and cannot open project A''s session by its id');
reset role;
