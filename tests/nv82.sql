-- NV82 (migration 062): the client profile archive — files listed per client, never deleted (archive with a reason), platform owner only.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000082a1','sys82@x.com'),('00000000-0000-0000-0000-0000000082a2','own82@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000082a1','sys82@x.com','sysadmin'),('00000000-0000-0000-0000-0000000082a2','own82@x.com','owner') on conflict do nothing;
update nv_staff set platform=true where user_id='00000000-0000-0000-0000-0000000082a1';
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
delete from nv_client_files where client_id in (select id from nv_clients where project_url='https://t82.supabase.co');
delete from storage.objects where bucket_id='nv-client-docs' and name like '82828282-%';
delete from nv_clients where project_url='https://t82.supabase.co';
insert into nv_clients(id,name,contact_name,email,plan,project_url,publishable_key,credential_cipher,portal_url)
 values ('82828282-8282-8282-8282-828282828282','شركة الملفات','منى','mona@t82.test','yearly','https://t82.supabase.co','sb_publishable_x','{}','https://p.example/');
insert into storage.objects(bucket_id,name) values ('nv-client-docs','82828282-8282-8282-8282-828282828282/1-contract.pdf');
select pg_temp.ok(exists(select 1 from storage.buckets where id='nv-client-docs' and not public),'private bucket nv-client-docs');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000082a1',false);
select pg_temp.ok((public.nv_client_file_add('82828282-8282-8282-8282-828282828282','{"path":"82828282-8282-8282-8282-828282828282/1-contract.pdf","name":"عقد.pdf","mime":"application/pdf","size":1200,"kind":"contract","title":"العقد الموقّع"}')->>'kind')='contract','the platform owner adds an uploaded file');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_file_add('82828282-8282-8282-8282-828282828282','{"path":"82828282-8282-8282-8282-828282828282/missing.pdf","name":"x"}')$q$,'file not uploaded'),'a file that is not in the bucket is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_file_add('82828282-8282-8282-8282-828282828282','{"path":"other-client/1-contract.pdf","name":"x"}')$q$,'invalid path'),'a path outside the client folder is refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_file_add('82828282-8282-8282-8282-828282828282','{"path":"82828282-8282-8282-8282-828282828282/../x","name":"x"}')$q$,'invalid path'),'a path with .. is refused');
select pg_temp.ok(jsonb_array_length(public.nv_client_files_list('82828282-8282-8282-8282-828282828282'))=1,'listed in the client profile');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_file_archive((select (public.nv_client_files_list('82828282-8282-8282-8282-828282828282')->0->>'id')::uuid),'x')$q$,'reason required'),'archiving needs a reason');
select public.nv_client_file_archive((public.nv_client_files_list('82828282-8282-8282-8282-828282828282')->0->>'id')::uuid,'نسخة قديمة');
select pg_temp.ok((public.nv_client_files_list('82828282-8282-8282-8282-828282828282')->0->>'delete_reason')='نسخة قديمة','archived with its reason, still listed (never deleted)');
select public.nv_client_file_restore((public.nv_client_files_list('82828282-8282-8282-8282-828282828282')->0->>'id')::uuid);
select pg_temp.ok((public.nv_client_files_list('82828282-8282-8282-8282-828282828282')->0->>'deleted_at') is null,'restore');
select pg_temp.ok((select count(*) from jsonb_array_elements(public.nv_client_history('82828282-8282-8282-8282-828282828282')) x where x->>'op' in ('FILE_ADDED','FILE_ARCHIVED','FILE_RESTORED'))=3,'history records add / archive / restore');
select pg_temp.ok(pg_temp.fails('select * from public.nv_client_files','permission denied'),'no direct table access');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000082a2',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_files_list('82828282-8282-8282-8282-828282828282')$q$,'not allowed'),'a project owner (not the platform owner) cannot read the archive');
select pg_temp.ok(pg_temp.fails($q$select public.nv_client_file_add('82828282-8282-8282-8282-828282828282','{"path":"82828282-8282-8282-8282-828282828282/1-contract.pdf","name":"x"}')$q$,'not allowed'),'nor add to it');
reset role;
