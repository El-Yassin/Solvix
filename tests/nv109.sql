-- NV109 (migration 082): only the system Admin (platform owner) changes the application logo.
-- Direct updates are revoked from clients (they go through nv_settings_save, which updates this table), so the trigger is tested with the JWT claim only.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-000000109a01','sys109@x.com'),('00000000-0000-0000-0000-000000109a02','own109@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-000000109a01','sys109@x.com','sysadmin'),('00000000-0000-0000-0000-000000109a02','own109@x.com','owner') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_settings set data=jsonb_set(data,'{logo}','"data:image/png;base64,SOLVIX"') where id=1;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
-- the customer's owner
set request.jwt.claim.sub='00000000-0000-0000-0000-000000109a02';
select pg_temp.ok(pg_temp.fails($q$update nv_settings set data=jsonb_set(data,'{logo}','"data:image/png;base64,OTHER"') where id=1$q$,'logo is platform only'),'the customer''s owner cannot replace the logo');
select pg_temp.ok(pg_temp.fails($q$update nv_settings set data=data-'logo' where id=1$q$,'logo is platform only'),'nor remove it');
update nv_settings set data=jsonb_set(data,'{app_name}','"اسم 109"') where id=1;
select pg_temp.ok((select data->>'app_name' from nv_settings where id=1)='اسم 109','other settings still save for him');
-- the system Admin
set request.jwt.claim.sub='00000000-0000-0000-0000-000000109a01';
update nv_settings set data=jsonb_set(data,'{logo}','"data:image/png;base64,NEW"') where id=1;
select pg_temp.ok((select data->>'logo' from nv_settings where id=1)='data:image/png;base64,NEW','the system Admin changes it');
update nv_staff set active=false where user_id='00000000-0000-0000-0000-000000109a01';
select pg_temp.ok(pg_temp.fails($q$update nv_settings set data=data-'logo' where id=1$q$,'logo is platform only'),'an inactive Admin cannot');
-- no signed-in user (service role, SQL editor, provisioning)
set request.jwt.claim.sub='';
update nv_settings set data=data-'logo' where id=1;
select pg_temp.ok(not ((select data from nv_settings where id=1) ? 'logo'),'the service role / SQL editor may change it');
