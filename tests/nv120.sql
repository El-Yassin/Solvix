-- NV120 (migration 086): monthly usage history per client on the provider project.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000120a1','sys120@x.com'),('00000000-0000-0000-0000-0000000120a2','own120@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000120a1','sys120@x.com','sysadmin'),('00000000-0000-0000-0000-0000000120a2','own120@x.com','owner') on conflict do nothing;
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000120a1';
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
insert into nv_clients(id,name,contact_name,email,plan,project_url,publishable_key,credential_cipher,portal_url)
 values ('12012012-0120-0120-0120-012012012012','شركة الاستخدام','منى','u@t120.test','yearly','https://t120.supabase.co','sb_publishable_x','{}','https://p.example/');
select pg_temp.ok((select count(*) from nv_client_usage_hist where client_id='12012012-0120-0120-0120-012012012012')=0,'no history before a usage snapshot');
update nv_clients set usage='{"schools":10,"assets":100,"assets_30":40}', usage_at=now() where id='12012012-0120-0120-0120-012012012012';
select pg_temp.ok((select (usage->>'assets')::int from nv_client_usage_hist where client_id='12012012-0120-0120-0120-012012012012')=100,'a usage refresh keeps the month');
update nv_clients set usage='{"schools":12,"assets":150,"assets_30":60}', usage_at=now() where id='12012012-0120-0120-0120-012012012012';
select pg_temp.ok((select count(*) from nv_client_usage_hist where client_id='12012012-0120-0120-0120-012012012012')=1 and (select (usage->>'assets')::int from nv_client_usage_hist where client_id='12012012-0120-0120-0120-012012012012')=150,'a second refresh in the same month replaces it');
update nv_clients set usage='{"schools":5,"assets":20}', usage_at=now()-interval '62 days' where id='12012012-0120-0120-0120-012012012012';
select pg_temp.ok((select count(*) from nv_client_usage_hist where client_id='12012012-0120-0120-0120-012012012012')=2,'a snapshot dated in another month adds a row');
update nv_clients set usage_error='x' where id='12012012-0120-0120-0120-012012012012';
select pg_temp.ok((select count(*) from nv_client_usage_hist where client_id='12012012-0120-0120-0120-012012012012')=2,'an update without a usage change adds nothing');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000120a1',false);
select pg_temp.ok(jsonb_array_length(public.nv_client_usage_hist('12012012-0120-0120-0120-012012012012',12))=2,'the platform owner reads the months');
select pg_temp.ok(public.nv_client_usage_hist('12012012-0120-0120-0120-012012012012',12)->0->>'month'=to_char(now() at time zone 'Asia/Riyadh','YYYY-MM') and (public.nv_client_usage_hist('12012012-0120-0120-0120-012012012012',12)->0->>'assets')::int=150,'newest month first with its numbers');
select pg_temp.ok(jsonb_array_length(public.nv_client_usage_hist('12012012-0120-0120-0120-012012012012',1))=1,'the month limit is applied');
select pg_temp.ok(jsonb_array_length(public.nv_client_usage_hist(null,12))>=2,'all clients at once');
select pg_temp.ok(pg_temp.fails($q$select * from nv_client_usage_hist$q$,'permission denied'),'the table is not readable directly');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000120a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_usage_hist(null,12)$q$,'not allowed'),'a client project owner (not the platform team) is refused');
reset role;
delete from nv_clients where id='12012012-0120-0120-0120-012012012012';
select pg_temp.ok((select count(*) from nv_client_usage_hist where client_id='12012012-0120-0120-0120-012012012012')=0,'deleting a client deletes its history');
