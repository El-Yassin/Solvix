-- NV83 (migration 063): end of project — stage work / view (read-only rental) / closed (handed over).
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000083a1','sys83@x.com'),('00000000-0000-0000-0000-0000000083a2','own83@x.com'),
 ('00000000-0000-0000-0000-0000000083a3','fe83@x.com'),('00000000-0000-0000-0000-0000000083a4','cli83@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000083a1','sys83@x.com','sysadmin'),('00000000-0000-0000-0000-0000000083a2','own83@x.com','owner'),
 ('00000000-0000-0000-0000-0000000083a4','cli83@x.com','client') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('e83','8301','فني 83','fe83@x.com','00000000-0000-0000-0000-0000000083a3') on conflict do nothing;
insert into nv_schools(id,ident,name) values ('s83','B83','مبنى 83') on conflict do nothing;
update nv_subscription set stage='work',ends_at=now()+interval '30 days',grace_days=7,closed_at=null,closed_note='',handover_at=null where id=1;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.as_(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub',u,false) $$;
grant execute on function pg_temp.as_(text) to authenticated;
-- (1) work: as before
set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000083a2');
select pg_temp.ok(public.nv_perm('edit') and public.nv_can_read() and (select count(*) from nv_schools where id='s83')=1,'work: the owner reads and edits');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a3');
select pg_temp.ok(public.nv_emp_perm('collect'),'work: the field supervisor collects');
select pg_temp.ok((public.nv_me()->'sub'->>'stage')='work' and (public.nv_me()->'sub'->>'closed')='false','nv_me tells the stage');
-- (2) the system Admin moves the project to «view» (read-only rental)
select pg_temp.as_('00000000-0000-0000-0000-0000000083a1');
select public.nv_sub_save('{"stage":"view","closed_note":""}','stage');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a2');
select pg_temp.ok(not public.nv_perm('edit') and public.nv_perm('view') and public.nv_perm('export') and public.nv_can_read(),'view: the owner reads and exports, cannot edit');
select pg_temp.ok(pg_temp.fails($q$insert into nv_schools(id,ident,name) values('s83x','B83X','جديد')$q$,'row-level security|policy'),'view: no new building');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a3');
select pg_temp.ok(not public.nv_emp_perm('collect') and public.nv_member(),'view: the field supervisor reads, cannot collect');
-- (3) the rental period ends (+ grace): it closes by itself
reset role;update nv_subscription set ends_at=now()-interval '10 days',grace_days=3 where id=1;set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000083a2');
select pg_temp.ok(public.nv_sub_closed() and not public.nv_can_read() and not public.nv_perm('view') and (select count(*) from nv_schools where id='s83')=0,'view after its end: closed, the owner sees nothing');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a1');
select pg_temp.ok(public.nv_can_read() and public.nv_perm('view') and (select count(*) from nv_schools where id='s83')=1,'the system Admin still sees everything');
-- (4) closed after handover
select public.nv_sub_save(jsonb_build_object('stage','closed','closed_note','سُلّمت ملفات الحصر','ends_at',(now()+interval '30 days')::text),'stage');
reset role;select pg_temp.ok((select stage='closed' and closed_at is not null from nv_subscription where id=1),'closing stamps closed_at');set role authenticated;
select pg_temp.as_('00000000-0000-0000-0000-0000000083a2');
select pg_temp.ok(not public.nv_can_read() and not public.nv_perm('export') and (public.nv_me()->'sub'->>'closed')='true' and (public.nv_me()->'sub'->>'closed_note')='سُلّمت ملفات الحصر','closed: the owner sees nothing, nv_me says why');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a3');
select pg_temp.ok(not public.nv_member() and not public.nv_emp_perm('collect'),'closed: the field supervisor sees nothing');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a4');
select pg_temp.ok(not public.nv_client_school('s83'),'closed: the client representative sees nothing');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_sub_save('{"stage":"work"}','stage')$q$,'only the system Admin'),'only the system Admin changes the stage');
-- (5) back to work, the handover mark
select pg_temp.as_('00000000-0000-0000-0000-0000000083a1');
select public.nv_sub_save('{"stage":"work"}','stage');
select pg_temp.as_('00000000-0000-0000-0000-0000000083a2');
select pg_temp.ok(public.nv_perm('edit') and public.nv_can_read(),'reopened for work');
select public.nv_handover_mark('{"assets":12}');
reset role;
select pg_temp.ok((select handover_at is not null and closed_at is null from nv_subscription where id=1) and exists(select 1 from nv_sub_log where action='handover' and by='own83@x.com'),'the handover is recorded in the subscription log');
select pg_temp.ok(pg_temp.fails($q$update nv_subscription set stage='paused' where id=1$q$,'nv_subscription_stage_ok'),'only the three stages exist');
update nv_subscription set stage='work',ends_at=null,closed_at=null,closed_note='',handover_at=null where id=1;
