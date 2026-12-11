-- NV92 (migration 070): help and support tickets (raised by anyone with the anon key, handled by the platform team).
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000092a1','plat92@x.com'),('00000000-0000-0000-0000-0000000092a2','team92@x.com'),('00000000-0000-0000-0000-0000000092a3','own92@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000092a1','plat92@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000092a2','team92@x.com','فني الدعم','sysadmin'),('00000000-0000-0000-0000-0000000092a3','own92@x.com','مالك','owner') on conflict do nothing;
update nv_staff set platform=(user_id='00000000-0000-0000-0000-0000000092a1') where user_id in ('00000000-0000-0000-0000-0000000092a1','00000000-0000-0000-0000-0000000092a2');
create or replace function pg_temp.as_user(u text) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub',u,false); end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'unexpected: %',sqlerrm; return false; end $$;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create temp table t92(k text primary key, v jsonb);grant all on t92 to anon, authenticated;
-- a user raises a ticket without signing in to this project (anon key)
set role anon;
insert into t92 values('a',public.nv_support_new('{"name":"أحمد","email":"Ahmed@Client.sa","subject":"لا يتم رفع الصور","body":"الصور عالقة في شريط الرفع منذ الصباح","category":"bug","priority":"urgent","project_host":"abcd.supabase.co","project_name":"عميل أ","role":"tech","diag":{"version":"NV92","page":"#asset","err":"network"}}'::jsonb));
select pg_temp.ok((select v->>'code' ~ '^SUP-\d{4}-\d{4}$' and length(v->>'token')=64 from t92 where k='a'),'ticket created: code + 64-hex token');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_new('{"name":"أ","email":"x@y.z","subject":"abc","body":"وصف كافٍ للمشكلة"}')$q$,'name required'),'name required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_new('{"name":"أحمد","subject":"abc","body":"وصف كافٍ للمشكلة"}')$q$,'contact required'),'an e-mail or a phone is required');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_new('{"name":"أحمد","email":"x@y.z","subject":"abc","body":"قصير"}')$q$,'description required'),'description ≥ 10 characters');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_new('{"name":"أحمد","email":"x@y.z","subject":"abc","body":"وصف كافٍ للمشكلة","category":"x"}')$q$,'invalid category'),'category checked');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_new('{"name":"أحمد","email":"x@y.z","subject":"abc","body":"وصف كافٍ للمشكلة","shot":"https://evil.test/a.png"}')$q$,'invalid screenshot'),'screenshot must be an image data URL');
select pg_temp.ok((public.nv_support_new('{"name":"bot","email":"b@b.b","subject":"abc","body":"spam spam spam","website":"x"}'))->>'code' is null,'honeypot: accepted silently, nothing stored');
select pg_temp.ok(pg_temp.fails($q$select * from nv_support$q$,'permission denied'),'no direct table access (anon)');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_list(null)$q$,'permission denied|not allowed'),'anon cannot list');
reset role;
select pg_temp.ok((select count(*)=1 and min(email)='ahmed@client.sa' and min(diag->>'version')='NV92' from nv_support),'one ticket stored (e-mail lower-cased, diagnostics kept)');
-- 5 per hour per contact
set role anon;
select public.nv_support_new(jsonb_build_object('name','أحمد','email','ahmed@client.sa','subject','طلب '||i,'body','وصف كافٍ للمشكلة رقم '||i)) from generate_series(1,4) i;
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_new('{"name":"أحمد","email":"ahmed@client.sa","subject":"سادس","body":"وصف كافٍ للمشكلة"}')$q$,'too many requests'),'more than 5 an hour from one contact refused');
-- the requester follows his ticket with the token
select pg_temp.ok((select jsonb_array_length(public.nv_support_mine(array[(select v->>'token' from t92 where k='a')]))=1),'mine: found by token');
select pg_temp.ok(jsonb_array_length(public.nv_support_mine(array[repeat('a',64)]))=0,'mine: a wrong token finds nothing');
select pg_temp.ok((select (public.nv_support_mine(array[(select v->>'token' from t92 where k='a')]))->0->'msgs'->0->>'by'='system'),'mine: the receipt message');
reset role;
-- the platform team
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000092a3');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_list(null)$q$,'not allowed'),'a client owner cannot read the support tickets');
select pg_temp.as_user('00000000-0000-0000-0000-0000000092a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_list(null)$q$,'not allowed'),'a sysadmin without the support page cannot read');
select pg_temp.as_user('00000000-0000-0000-0000-0000000092a1');
select public.nv_plat_team_set('00000000-0000-0000-0000-0000000092a2','{"support":"edit"}'::jsonb,null);
select pg_temp.ok(jsonb_array_length(public.nv_support_team())=2,'support team = platform owner + member with the support page');
select pg_temp.as_user('00000000-0000-0000-0000-0000000092a2');
select pg_temp.ok((select jsonb_array_length(public.nv_support_list(null))=5 and not ((public.nv_support_list(null))->0 ? 'token')),'team member lists the tickets (no token)');
reset role;insert into t92 values('id',to_jsonb((select id from nv_support where subject='لا يتم رفع الصور')));
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000092a2');
select pg_temp.ok((select (public.nv_support_get((select (v#>>'{}')::uuid from t92 where k='id')))->>'subject'='لا يتم رفع الصور'),'get one ticket');
select public.nv_support_act((select (v#>>'{}')::uuid from t92 where k='id'),'{"body":"أعد فتح التطبيق مع الاتصال","kind":"staff"}');
select public.nv_support_act((select (v#>>'{}')::uuid from t92 where k='id'),'{"body":"ملاحظة داخلية: مشكلة في الشبكة","kind":"note","assignee":"00000000-0000-0000-0000-0000000092a2"}');
reset role;
select pg_temp.ok((select status='pending' and first_reply_at is not null and assignee_name='فني الدعم' from nv_support where subject='لا يتم رفع الصور'),'an answer → pending, first reply time, assignee');
set role anon;
select pg_temp.ok((select (x->>'unread')::boolean and not (x->'msgs')::text like '%ملاحظة داخلية%' and (x->'msgs')::text like '%أعد فتح التطبيق%' and (x->>'status')='pending'
  from jsonb_array_elements(public.nv_support_mine(array[(select v->>'token' from t92 where k='a')])) x),'the requester sees the answer (not the internal note), unread');
select public.nv_support_user_reply((select v->>'token' from t92 where k='a'),'ما زالت المشكلة موجودة');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_user_reply(repeat('b',64),'نص')$q$,'ticket not found'),'reply with a wrong token refused');
reset role;
select pg_temp.ok((select status='open' from nv_support where subject='لا يتم رفع الصور'),'the requester''s reply reopens the ticket');
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000092a2');
select public.nv_support_act((select (v#>>'{}')::uuid from t92 where k='id'),'{"status":"resolved"}');
reset role;
select pg_temp.ok((select status='resolved' and resolved_at is not null from nv_support where subject='لا يتم رفع الصور'),'resolved');
set role authenticated;select pg_temp.as_user('00000000-0000-0000-0000-0000000092a1');
select public.nv_plat_team_set('00000000-0000-0000-0000-0000000092a2','{"support":"view"}'::jsonb,null);
select pg_temp.as_user('00000000-0000-0000-0000-0000000092a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_act((select id from nv_support limit 1),'{"status":"closed"}')$q$,'not allowed|permission denied'),'view-only team member cannot change a ticket');
select pg_temp.ok(pg_temp.fails($q$select public.nv_support_mail_new((select id from nv_support limit 1))$q$,'permission denied'),'mail functions are service-role only');
reset role;
-- the mail claims (service role)
select pg_temp.ok((select (public.nv_support_mail_new((v#>>'{}')::uuid))->>'code' is not null from t92 where k='id') and (select public.nv_support_mail_new((v#>>'{}')::uuid) is null from t92 where k='id'),'new-ticket mail claimed once');
select pg_temp.ok((select jsonb_array_length((public.nv_support_mail_replies((v#>>'{}')::uuid))->'msgs')=1 from t92 where k='id') and (select jsonb_array_length((public.nv_support_mail_replies((v#>>'{}')::uuid))->'msgs')=0 from t92 where k='id'),'each staff answer mailed once (notes never)');
select pg_temp.ok(public.nv_plat_pages_ok('{"support":"edit"}') and not public.nv_plat_pages_ok('{"x":"edit"}'),'«support» is a platform page key');
