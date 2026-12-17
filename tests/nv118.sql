-- NV118 (migration 085): a client rejection reaches the management and that building's team, by push (named) and by e-mail (once).
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-000000118a01','own118@x.com'),('00000000-0000-0000-0000-000000118a02','mgr118@x.com'),
 ('00000000-0000-0000-0000-000000118a03','lead118@x.com'),('00000000-0000-0000-0000-000000118a04','apr118@x.com'),('00000000-0000-0000-0000-000000118a05','cli118@x.com'),
 ('00000000-0000-0000-0000-000000118a06','crd118@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-000000118a01','own118@x.com','مالك','owner'),('00000000-0000-0000-0000-000000118a02','mgr118@x.com','مدير','manager'),
 ('00000000-0000-0000-0000-000000118a03','lead118@x.com','قائد','leader'),('00000000-0000-0000-0000-000000118a04','apr118@x.com','معتمد','supervisor'),
 ('00000000-0000-0000-0000-000000118a05','cli118@x.com','ممثل العميل','client'),('00000000-0000-0000-0000-000000118a06','crd118@x.com','منسق','coordinator') on conflict do nothing;
insert into nv_projects(id,code,name) values ('p118','P118','مشروع 118') on conflict do nothing;
insert into nv_schools(id,ident,name,project_id) values ('s118','S118','مدرسة النور 118','p118') on conflict do nothing;
insert into nv_survey_plan(project_id,school_id,leader_id,supervisor_id,approver_id) values ('p118','s118','00000000-0000-0000-0000-000000118a03',null,'00000000-0000-0000-0000-000000118a04');
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.got(u text) returns text language sql as $$ select string_agg(title,' | ') from nv_push_queue where user_id=u::uuid and kind='signoff' $$;
insert into nv_signoffs(kind,ref,decision,note,by_id,by_name) values ('building','s118','rejected','ملصقات غير واضحة في الدور الثاني','00000000-0000-0000-0000-000000118a05','ممثل العميل');
select pg_temp.ok(pg_temp.got('00000000-0000-0000-0000-000000118a03') like '%رفض العميل المبنى: مدرسة النور 118%','the team leader of that building gets a push naming the building');
select pg_temp.ok(pg_temp.got('00000000-0000-0000-0000-000000118a04') is not null,'its approver too');
select pg_temp.ok(pg_temp.got('00000000-0000-0000-0000-000000118a01') is not null and pg_temp.got('00000000-0000-0000-0000-000000118a02') is not null,'owner and manager too');
select pg_temp.ok(pg_temp.got('00000000-0000-0000-0000-000000118a06') is null,'a coordinator outside the building does not');
select pg_temp.ok((select url from nv_push_queue where kind='signoff' limit 1)='#admin/collections/building/s118','the push opens the building');
select pg_temp.ok((select body from nv_push_queue where kind='signoff' limit 1) like '%ملصقات غير واضحة%','the reason is in the push');
select pg_temp.ok(pg_temp.got('00000000-0000-0000-0000-000000118a05') is null,'the client himself is not notified');
-- e-mail claim
select pg_temp.ok((select (x->'to') ? 'lead118@x.com' and (x->'to') ? 'own118@x.com' and not (x->'to') ? 'crd118@x.com' from (select nv_signoff_mail_claim((select id from nv_signoffs where ref='s118')) x) q),'the e-mail goes to the management and the building team');
select pg_temp.ok(nv_signoff_mail_claim((select id from nv_signoffs where ref='s118')) is null,'only once');
insert into nv_signoffs(kind,ref,decision,note,by_name) values ('project','p118','approved','','ممثل العميل');
select pg_temp.ok(nv_signoff_mail_claim((select id from nv_signoffs where ref='p118')) is null,'an approval sends no e-mail');
select pg_temp.ok((select count(*) from nv_push_queue where kind='signoff' and title like '%اعتمد العميل المشروع: مشروع 118%')>=1,'an approval push names the project');
set role authenticated;
select pg_temp.ok((select count(*) from pg_proc where proname='nv_signoff_mail_claim' and has_function_privilege('authenticated',oid,'execute'))=0,'the mail claim is not callable by users');
reset role;
