-- NV91 (migration 069): the code already on an asset / a pre-printed label becomes its code; it counts as a confirmed label.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000091a1','own91@x.com'),('00000000-0000-0000-0000-0000000091a2','rd91@x.com'),('00000000-0000-0000-0000-0000000091a3','fe91@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000091a1','own91@x.com','owner'),('00000000-0000-0000-0000-0000000091a2','rd91@x.com','reader') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('e91','9101','فني 91','fe91@x.com','00000000-0000-0000-0000-0000000091a3') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
insert into nv_schools(id,ident,name) values ('s91','B91','مبنى 91') on conflict do nothing;
insert into nv_categories(id,ar,en) values ('k91','فئة','Cat') on conflict do nothing;
insert into nv_types(id,cat,ar,en) values ('t91','k91','نوع','Type') on conflict do nothing;
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,submitted_at,asset_image)
 values ('c91a','e91','s91','الأرضي','1','t91','k91',1,now(),'p91a'),('c91b','e91','s91','الأرضي','1','t91','k91',1,now(),'p91b') on conflict do nothing;
create or replace function pg_temp.as_user(u text) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub',u,false); end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'unexpected: %',sqlerrm; return false; end $$;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
select pg_temp.ok(exists(select 1 from information_schema.columns where table_name='nv_collections' and column_name='tag_src'),'tag_src column');
select pg_temp.ok(pg_temp.fails($q$update nv_collections set tag='X1',tag_src='other' where id='c91a'$q$,'nv_coll_tag_src_chk'),'tag_src limited to existing / pre');
-- the supervisor binds the code he read on the asset (normal sync path)
set role authenticated;
select pg_temp.as_user('00000000-0000-0000-0000-0000000091a3');
select pg_temp.ok((public.nv_sync_mutate('nv_collections','c91a',jsonb_build_object('id','c91a','tag',''),'{"tag":" MOE-AC-0045 ","tag_src":"existing"}'::jsonb))->>'ok'='true','supervisor binds an existing code');
reset role;
select pg_temp.ok((select tag='MOE-AC-0045' and tag_src='existing' and label_check='ok' and label_at is not null and label_by='emp:e91' from nv_collections where id='c91a'),'bound code = confirmed label, trimmed, by the supervisor');
select pg_temp.ok(exists(select 1 from nv_log where coll='c91a' and changes ? 'tag'),'the change log records the code');
-- the same code on another asset is refused (also written differently)
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000091a3');
select pg_temp.ok(pg_temp.fails($q$select public.nv_sync_mutate('nv_collections','c91b',jsonb_build_object('id','c91b','tag',''),'{"tag":"moe ac 0045","tag_src":"existing"}'::jsonb)$q$,'DUPLICATE_ASSET_NUMBER'),'the same code on a second asset is refused');
-- a pre-printed label
select pg_temp.ok((public.nv_sync_mutate('nv_collections','c91b',jsonb_build_object('id','c91b','tag',''),'{"tag":"SX-000001","tag_src":"pre"}'::jsonb))->>'ok'='true','supervisor binds a pre-printed label');
reset role;
select pg_temp.ok((select label_check='ok' and tag_src='pre' from nv_collections where id='c91b'),'pre-printed label confirmed');
-- removing the code undoes the label mark it made
update nv_collections set tag='',tag_src='existing' where id='c91b';
select pg_temp.ok((select tag_src is null and label_at is null and label_check is null from nv_collections where id='c91b'),'clearing the code clears its label mark');
-- a label confirmed by photo is not undone
update nv_collections set label_photo='lp',label_at=now(),label_check='ok' where id='c91b';
update nv_collections set tag='SX-000009',tag_src='pre' where id='c91b';update nv_collections set tag='' where id='c91b';
select pg_temp.ok((select label_check='ok' and label_photo='lp' from nv_collections where id='c91b'),'a photo-confirmed label stays');
-- reserved numbers for pre-printed labels
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000091a1');
select pg_temp.ok((public.nv_prelabel_reserve('sx',50))->>'start'='1','first batch starts at 1 (prefix upper-cased)');
select pg_temp.ok((public.nv_prelabel_reserve('SX',20))->>'start'='51','next batch continues (no repeat)');
select pg_temp.ok((select (x->>'next')::int=71 and (x->>'bound')::int=0 from jsonb_array_elements(public.nv_prelabel_list()) x where x->>'prefix'='SX'),'list: next and bound');
select pg_temp.ok(pg_temp.fails($q$select public.nv_prelabel_reserve('a b',5)$q$,'invalid prefix'),'bad prefix refused');
select pg_temp.ok(pg_temp.fails($q$select public.nv_prelabel_reserve('SX',2001)$q$,'invalid count'),'more than 2000 refused');
select pg_temp.as_user('00000000-0000-0000-0000-0000000091a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_prelabel_reserve('SX',5)$q$,'not allowed'),'a reader cannot reserve');
select pg_temp.ok(jsonb_array_length(public.nv_prelabel_list())=0,'a reader sees no batches');
select pg_temp.as_user('00000000-0000-0000-0000-0000000091a3');
select pg_temp.ok(pg_temp.fails($q$select public.nv_prelabel_reserve('SX',5)$q$,'not allowed'),'a supervisor cannot reserve');
select pg_temp.ok(pg_temp.fails($q$select * from nv_prelabels$q$,'permission denied'),'no direct access to the batches');
reset role;
-- the reconciliation scan matches the bound code
select pg_temp.ok((select count(*)=1 from nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm('MOE AC 0045')),'the bound code is found by its normalised form');
