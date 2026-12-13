-- NV106 (migration 079): push notifications — queue, recipients, inbox, devices, Edge Function RPCs, admin setup.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000d1001','sys106@x.com'),('00000000-0000-0000-0000-0000000d1002','own106@x.com'),
 ('00000000-0000-0000-0000-0000000d1003','mgr106@x.com'),('00000000-0000-0000-0000-0000000d1004','emp106@x.com'),('00000000-0000-0000-0000-0000000d1005','rd106@x.com'),
 ('00000000-0000-0000-0000-0000000d1006','out106@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000d1001','sys106@x.com','أدمن','sysadmin'),('00000000-0000-0000-0000-0000000d1002','own106@x.com','مالك','owner'),
 ('00000000-0000-0000-0000-0000000d1003','mgr106@x.com','مدير','manager'),('00000000-0000-0000-0000-0000000d1005','rd106@x.com','قارئ','reader') on conflict do nothing;
insert into nv_employees(id,number,name,user_id) values ('e106','10601','مشرف ميدان','00000000-0000-0000-0000-0000000d1004') on conflict do nothing;
insert into nv_categories(id,ar) values ('c106','فئة') on conflict do nothing;
insert into nv_types(id,cat,ar) values ('t106','c106','مكيف') on conflict do nothing;
insert into nv_schools(id,ident,name) values ('b106','B106','مدرسة النور') on conflict do nothing;
update nv_approval_paths set active=false where active;
insert into nv_approval_paths(name,stages,active) values('عام','[{"id":"final","name":"اعتماد نهائي","roles":["owner"],"users":[]}]',true);
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.q(u text,k text) returns int language sql security definer as $$ select coalesce(sum(n),0)::int from nv_push_queue where user_id=u::uuid and kind=k $$;
create or replace function pg_temp.rows(u text) returns int language sql security definer as $$ select count(*)::int from nv_push_queue where user_id=u::uuid $$;
create or replace function pg_temp.rev(a text) returns bigint language sql security definer as $$ select revision from nv_approval_runs where asset_id=a $$;
-- 1) a submitted asset waits for the stage's people
insert into nv_collections(id,employee_id,school_id,category_id,type_id,room_number,submitted_at) values ('k106a','e106','b106','c106','t106','12',now());
select pg_temp.ok(pg_temp.q('00000000-0000-0000-0000-0000000d1002','appr')=1,'the owner (stage role) is told an asset waits for his approval');
select pg_temp.ok(pg_temp.q('00000000-0000-0000-0000-0000000d1003','appr')=0 and pg_temp.q('00000000-0000-0000-0000-0000000d1004','appr')=0,'people outside the stage are not told');
select pg_temp.ok((select body from nv_push_queue where kind='appr' limit 1) like '%مكيف — مدرسة النور / 12%','the message names the asset, building and room');
insert into nv_collections(id,employee_id,school_id,category_id,type_id,submitted_at) values ('k106b','e106','b106','c106','t106',now());
select pg_temp.ok(pg_temp.rows('00000000-0000-0000-0000-0000000d1002')=1 and pg_temp.q('00000000-0000-0000-0000-0000000d1002','appr')=2,'a second asset within 10 minutes joins the same notification (count 2)');
-- 2) returned by the approver → the field supervisor; the actor is not told about his own action
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000d1002',false);
select public.nv_approval_act('k106a',pg_temp.rev('k106a'),'return','الصورة غير واضحة');
reset role; select set_config('request.jwt.claim.sub','',false);
select pg_temp.ok(pg_temp.q('00000000-0000-0000-0000-0000000d1004','appr_ret')=1,'the field supervisor is told his asset was returned');
select pg_temp.ok((select body from nv_push_queue where kind='appr_ret') like '%الصورة غير واضحة%','the return note is in the message');
-- 3) photo review returned → same «ret» notification (count)
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000d1002',false);
update nv_collections set review_status='returned',review_note='صورة اللوحة' where id='k106b';
select set_config('request.jwt.claim.sub','',false);
select pg_temp.ok((select n from nv_push_queue where user_id='00000000-0000-0000-0000-0000000d1004' and tag='ret')=2,'a returned photo review joins the returned notification');
-- 4) building finished → owner / manager
update nv_schools set completed_at=now(), completed_by='e106' where id='b106';
select pg_temp.ok(pg_temp.q('00000000-0000-0000-0000-0000000d1002','done')=1 and pg_temp.q('00000000-0000-0000-0000-0000000d1003','done')=1,'owner and manager are told a building was finished');
select pg_temp.ok(pg_temp.q('00000000-0000-0000-0000-0000000d1005','done')=0 and pg_temp.q('00000000-0000-0000-0000-0000000d1001','done')=0,'a reader / the system Admin are not');
-- 5) survey plan assignment
insert into nv_survey_plan(id,school_id,leader_id) values ('00000000-0000-0000-0000-0000000d10aa','b106','00000000-0000-0000-0000-0000000d1003');
insert into nv_survey_assign(plan_id,emp_id) values ('00000000-0000-0000-0000-0000000d10aa','e106');
select pg_temp.ok(pg_temp.q('00000000-0000-0000-0000-0000000d1004','assign')=1 and pg_temp.q('00000000-0000-0000-0000-0000000d1003','assign')=1,'the assessor and the team leader are told about their building');
-- 6) a new lead → the system Admin
insert into nv_leads(name,phone,company) values ('عميل','0550000000','شركة');
select pg_temp.ok(pg_temp.q('00000000-0000-0000-0000-0000000d1001','lead')=1 and pg_temp.q('00000000-0000-0000-0000-0000000d1002','lead')=0,'a new lead reaches only the system Admin');
-- 7) a person who is not a member gets nothing
select public.nv_push_add('00000000-0000-0000-0000-0000000d1006','msg','x','y','#','');
select pg_temp.ok(pg_temp.rows('00000000-0000-0000-0000-0000000d1006')=0,'an account without staff / employee row gets nothing');
-- 8) the person's device and inbox
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000d1004',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_push_subscribe('http://x','k','a')$q$,'invalid subscription'),'a non-https endpoint is refused');
select public.nv_push_subscribe('https://push.example/e'||g,'pk'||g,'au'||g,'test','field') from generate_series(1,11) g;
select pg_temp.ok((public.nv_push_me()->>'devices')::int=10,'a person keeps at most 10 devices');
select pg_temp.ok((public.nv_push_me()->>'unread')::int=2 and jsonb_array_length(public.nv_push_inbox(40))=2,'his bell lists his own notifications only (2 unread)');
select pg_temp.ok(pg_temp.fails($q$select * from nv_push_queue$q$,'permission denied'),'the queue table is not readable directly');
select pg_temp.ok(pg_temp.fails($q$select public.nv_push_secrets()$q$,'permission denied'),'the secrets are not readable by a signed-in person');
select public.nv_push_read(null);
select pg_temp.ok((public.nv_push_me()->>'unread')::int=0,'«mark all read» clears his count');
select public.nv_push_test();
select pg_temp.ok(jsonb_array_length(public.nv_push_inbox(40))=3,'the test notification reaches himself');
select pg_temp.ok(pg_temp.fails($q$select public.nv_push_send('{"title":"تنبيه","body":"x"}')$q$,'not allowed'),'a field supervisor cannot broadcast');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000d1002',false);
select pg_temp.ok((public.nv_push_send('{"to":"field","title":"اجتماع غداً","body":"الساعة 8 صباحاً"}')->>'sent')::int=1,'the owner sends a message to the field supervisors');
select pg_temp.ok(pg_temp.fails($q$select public.nv_push_autoset('{}')$q$,'not allowed'),'only the system Admin sets the keys');
select pg_temp.ok(pg_temp.fails($q$select public.nv_push_status()$q$,'not allowed'),'only the system Admin reads the status');
-- 9) setup by the system Admin
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000d1001',false);
select pg_temp.ok(pg_temp.fails($q$select public.nv_push_autoset('{"vapid_public":"x"}')$q$,'invalid push setup'),'bad keys are refused');
select pg_temp.ok((public.nv_push_status()->>'devices')::int=10,'the status counts the devices');
reset role; select set_config('request.jwt.claim.sub','',false);
-- 10) the Edge Function's side (service role)
select pg_temp.ok(jsonb_array_length(public.nv_push_claim(100))=4,'claim returns only the waiting rows of people with a device (4 of 9)');
select pg_temp.ok(jsonb_array_length(public.nv_push_claim(100))=0,'a claimed row is not claimed again at once');
select public.nv_push_result(jsonb_build_array(jsonb_build_object('id',(select min(id) from nv_push_queue where user_id='00000000-0000-0000-0000-0000000d1004' and kind='msg'),'ok',true,'gone',jsonb_build_array('https://push.example/e2'))));
select pg_temp.ok((select sent_at is not null from nv_push_queue where kind='msg' and user_id='00000000-0000-0000-0000-0000000d1004'),'a delivered row is marked sent');
select pg_temp.ok(not exists(select 1 from nv_push_subs where endpoint='https://push.example/e2'),'a device the push service says is gone is removed');
select public.nv_push_result(jsonb_build_array(jsonb_build_object('id',(select id from nv_push_queue where kind='test'),'ok',false,'err','500 x')));
select pg_temp.ok((select tries=1 and claimed_at is null and err='500 x' from nv_push_queue where kind='test'),'a failed row is retried later with its error');
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000d1001',false);
select public.nv_push_autoset('{"vapid_public":"BAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA","vapid_private":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA","hook":"0123456789abcdef0123456789abcdef0123456789abcdef","fn_url":"https://x.supabase.co/functions/v1/solvix-push","anon_key":"sb_publishable_x"}');
select pg_temp.ok((public.nv_push_status()->>'enabled')::boolean and (public.nv_push_status()->>'has_vapid')::boolean and public.nv_push_status()->>'vapid_private' is null,'the keys are saved; the status never returns the private key');
select pg_temp.ok((public.nv_push_status()->>'devices')::int=0,'new keys drop the old device subscriptions (they must subscribe again)');
select pg_temp.ok(public.nv_push_me()->>'vapid_public' like 'BAAA%','every person reads the public key to subscribe');
reset role; select set_config('request.jwt.claim.sub','',false);
select pg_temp.ok((public.nv_push_secrets()->>'hook')='0123456789abcdef0123456789abcdef0123456789abcdef','the function reads the hook and the private key (service role)');
