-- Solvix upgrade for the MAIN (site / provider) project: NV106 push, NV107 login routing, NV108 password codes, NV109 logo lock, NV111 stage deadlines.
-- Generated from migrations/079_push.sql, 080_login_route.sql, 081_pw_codes.sql, 082_logo_lock.sql, 083_appr_days.sql (in this order). Re-run safe: every part is idempotent.

-- ===================== 079_push.sql =====================
-- NV106: push notifications (Web Push) + in-app inbox, in EVERY client database (and the platform project).
-- Every signed-in person gets each new action / message on his phone or computer (notification bar) and in the app's bell.
-- Sending: Edge Function «solvix-push» (VAPID + aes128gcm, no libraries). The keys are made in the browser by the system Admin
-- («إدارة النظام» ← «🔔 الإشعارات») and saved here (nv_push_cfg, no client access). Re-run safe.
create table if not exists public.nv_push_subs(
  endpoint text primary key, user_id uuid not null, p256dh text not null, auth text not null,
  ua text not null default '', app text not null default '', created_at timestamptz not null default now(), seen_at timestamptz not null default now());
create index if not exists nv_push_subs_u on public.nv_push_subs(user_id);
create table if not exists public.nv_push_queue(
  id bigint generated always as identity primary key, user_id uuid not null, kind text not null,
  title text not null, body text not null default '', url text not null default '', tag text not null default '', n int not null default 1,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), read_at timestamptz,
  sent_at timestamptz, claimed_at timestamptz, tries int not null default 0, err text);
create index if not exists nv_push_queue_u on public.nv_push_queue(user_id, created_at desc);
create index if not exists nv_push_queue_wait on public.nv_push_queue(created_at) where sent_at is null;
create table if not exists public.nv_push_cfg(
  id boolean primary key default true check (id), enabled boolean not null default false,
  vapid_public text, vapid_private text, subject text, hook text, fn_url text, anon_key text,
  kicked_at timestamptz, last_req bigint, last_run timestamptz, last_res jsonb);
insert into public.nv_push_cfg(id) values (true) on conflict do nothing;
alter table public.nv_push_subs enable row level security;
alter table public.nv_push_queue enable row level security;
alter table public.nv_push_cfg enable row level security;
revoke all on public.nv_push_subs, public.nv_push_queue, public.nv_push_cfg from public, anon, authenticated;

-- a signed-in person of this database (management account or field employee with a sign-in)
create or replace function public.nv_push_member(u uuid) returns boolean language sql stable security definer set search_path = public as $$
  select u is not null and (exists(select 1 from public.nv_staff s where s.user_id = u and s.active)
    or exists(select 1 from public.nv_employees e where e.user_id = u)) $$;

-- wake the function (pg_net, when installed); at most every 3 s unless forced
create or replace function public.nv_push_kick(p_force boolean default false) returns bigint language plpgsql security definer set search_path = public as $$
declare c public.nv_push_cfg; rid bigint;
begin
  select * into c from public.nv_push_cfg where id;
  if c.id is null or not c.enabled or coalesce(c.fn_url, '') = '' or coalesce(c.hook, '') = '' then return null; end if;
  if not p_force and c.kicked_at is not null and c.kicked_at > now() - interval '3 seconds' then return null; end if;
  if to_regproc('net.http_post') is null then return null; end if;
  update public.nv_push_cfg set kicked_at = now() where id;
  begin
    execute 'select net.http_post(url := $1, headers := $2, body := $3, timeout_milliseconds := 60000)' into rid
      using c.fn_url, jsonb_build_object('Content-Type', 'application/json', 'x-nv-hook', c.hook, 'apikey', coalesce(c.anon_key, ''),
        'Authorization', 'Bearer ' || coalesce(c.anon_key, '')), '{}'::jsonb;
    update public.nv_push_cfg set last_req = rid where id;
  exception when others then return null; end;
  return rid;
end $$;

-- queue one notification. Same person + tag within 10 minutes and not read yet → one row with a count (no new alert once sent).
create or replace function public.nv_push_add(p_user uuid, p_kind text, p_title text, p_body text, p_url text, p_tag text, p_self boolean default false)
returns void language plpgsql security definer set search_path = public as $$
declare r public.nv_push_queue;
begin
  if p_user is null or (not p_self and p_user = auth.uid()) then return; end if;
  if not public.nv_push_member(p_user) then return; end if;
  if coalesce(p_tag, '') <> '' then
    select * into r from public.nv_push_queue where user_id = p_user and tag = p_tag and read_at is null
      and created_at > now() - interval '10 minutes' order by id desc limit 1;
    if r.id is not null then
      update public.nv_push_queue set n = n + 1, body = left(coalesce(p_body, ''), 500), updated_at = now() where id = r.id;
      return;
    end if;
  end if;
  insert into public.nv_push_queue(user_id, kind, title, body, url, tag)
    values (p_user, p_kind, left(coalesce(p_title, ''), 120), left(coalesce(p_body, ''), 500), left(coalesce(p_url, ''), 300), coalesce(p_tag, ''));
end $$;
create or replace function public.nv_push_add_many(p_users uuid[], p_kind text, p_title text, p_body text, p_url text, p_tag text)
returns void language plpgsql security definer set search_path = public as $$
declare u uuid;
begin
  foreach u in array coalesce((select array_agg(distinct x) from unnest(p_users) x where x is not null), '{}') loop
    perform public.nv_push_add(u, p_kind, p_title, p_body, p_url, p_tag);
  end loop;
end $$;
create or replace function public.nv_push_kick_trg() returns trigger language plpgsql security definer set search_path = public as $$
begin perform public.nv_push_kick(false); return null; exception when others then return null; end $$;
drop trigger if exists nv_push_kick_t on public.nv_push_queue;
create trigger nv_push_kick_t after insert on public.nv_push_queue for each statement execute function public.nv_push_kick_trg();

-- recipients
create or replace function public.nv_push_roles(p_roles text[]) returns uuid[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(user_id), '{}') from public.nv_staff
   where active and (role = any(p_roles) or (role = 'admin' and 'owner' = any(p_roles))) $$;
create or replace function public.nv_push_emp(p_emp text) returns uuid language sql stable security definer set search_path = public as $$
  select user_id from public.nv_employees where id = p_emp $$;
create or replace function public.nv_push_asset_label(p_asset text) returns text language sql stable security definer set search_path = public as $$
  select coalesce(t.ar, 'أصل') || ' — ' || coalesce(s.name, '') || coalesce(' / ' || nullif(c.room_number, ''), '')
    from public.nv_collections c left join public.nv_types t on t.id = c.type_id left join public.nv_schools s on s.id = c.school_id where c.id = p_asset $$;
-- who approves this stage of this asset: its owner (project route / building / plan) else the path stage's people and roles
create or replace function public.nv_push_stage_users(p_asset text, p_path uuid, p_idx int) returns uuid[] language plpgsql stable security definer set search_path = public as $$
declare st jsonb; o jsonb; out uuid[] := '{}';
begin
  select stages into st from public.nv_approval_paths where id = p_path;
  if st is null or st->p_idx is null then return out; end if;
  begin
    if to_regproc('public.nv_appr_owner') is not null then
      execute 'select public.nv_appr_owner($1, $2, $3)' into o using p_asset, st, p_idx;
    end if;
  exception when others then o := null; end;
  if o is not null and jsonb_array_length(coalesce(o->'users', '[]')) > 0 then
    select array_agg(x::uuid) into out from jsonb_array_elements_text(o->'users') x;
    return coalesce(out, '{}');
  end if;
  select array_agg(x::uuid) into out from jsonb_array_elements_text(coalesce(st->p_idx->'users', '[]')) x;
  out := coalesce(out, '{}') || public.nv_push_roles(array(select jsonb_array_elements_text(coalesce(st->p_idx->'roles', '[]'))));
  return out;
end $$;

-- triggers: never block the work
create or replace function public.nv_push_appr_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare st jsonb; nm text; c record;
begin
  if new.status = 'pending' and (tg_op = 'INSERT' or old.stage_index is distinct from new.stage_index or old.status <> 'pending') then
    select stages->new.stage_index->>'name' into nm from public.nv_approval_paths where id = new.path_id;
    perform public.nv_push_add_many(public.nv_push_stage_users(new.asset_id, new.path_id, new.stage_index), 'appr',
      '✅ أصول بانتظار اعتمادك', 'مرحلة «' || coalesce(nm, 'الاعتماد') || '»: ' || coalesce(public.nv_push_asset_label(new.asset_id), ''),
      '#admin/approvals', 'appr:' || new.path_id || ':' || new.stage_index);
  elsif tg_op = 'UPDATE' and new.status = 'returned' and old.status <> 'returned' then
    select employee_id into c from public.nv_collections where id = new.asset_id;
    perform public.nv_push_add(public.nv_push_emp(c.employee_id), 'appr_ret', '↩️ أُعيد أصل إليك للتعديل',
      coalesce(public.nv_push_asset_label(new.asset_id), '') || coalesce(' — ' || nullif(new.last_note, ''), ''), '#todo', 'ret');
  end if;
  return null;
exception when others then return null; end $$;
drop trigger if exists nv_push_appr_t on public.nv_approval_runs;
create trigger nv_push_appr_t after insert or update of stage_index, status on public.nv_approval_runs for each row execute function public.nv_push_appr_trg();

create or replace function public.nv_push_review_trg() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.review_status = 'returned' and old.review_status is distinct from 'returned' then
    perform public.nv_push_add(public.nv_push_emp(new.employee_id), 'review_ret', '📷 أعادت الإدارة صورة أصل',
      coalesce(public.nv_push_asset_label(new.id), '') || coalesce(' — ' || nullif(new.review_note, ''), ''), '#todo', 'ret');
  end if;
  return null;
exception when others then return null; end $$;
do $do$ begin
  if exists(select 1 from information_schema.columns where table_schema = 'public' and table_name = 'nv_collections' and column_name = 'review_status') then
    drop trigger if exists nv_push_review_t on public.nv_collections;
    create trigger nv_push_review_t after update of review_status on public.nv_collections for each row execute function public.nv_push_review_trg();
  end if;
end $do$;

create or replace function public.nv_push_done_trg() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.completed_at is not null and old.completed_at is null then
    perform public.nv_push_add_many(public.nv_push_roles(array['owner', 'manager', 'coordinator']), 'done',
      '🏁 اكتمل حصر مبنى', coalesce(new.name, '') || coalesce(' — ' || (select name from public.nv_employees where id = new.completed_by), ''),
      '#admin/schools', 'done');
  end if;
  return null;
exception when others then return null; end $$;
drop trigger if exists nv_push_done_t on public.nv_schools;
create trigger nv_push_done_t after update of completed_at on public.nv_schools for each row execute function public.nv_push_done_trg();

do $do$ begin
  if to_regclass('public.nv_survey_assign') is not null then
    create or replace function public.nv_push_assign_trg() returns trigger language plpgsql security definer set search_path = public as $f$
    begin
      perform public.nv_push_add(public.nv_push_emp(new.emp_id), 'assign', '🏢 أُسند إليك مبنى للحصر',
        coalesce((select s.name from public.nv_survey_plan p join public.nv_schools s on s.id = p.school_id where p.id = new.plan_id), ''), '#buildings', 'assign');
      return null;
    exception when others then return null; end $f$;
    drop trigger if exists nv_push_assign_t on public.nv_survey_assign;
    create trigger nv_push_assign_t after insert on public.nv_survey_assign for each row execute function public.nv_push_assign_trg();
    create or replace function public.nv_push_plan_trg() returns trigger language plpgsql security definer set search_path = public as $f$
    declare nm text := coalesce((select name from public.nv_schools where id = new.school_id), '');
    begin
      if new.leader_id is not null and (tg_op = 'INSERT' or new.leader_id is distinct from old.leader_id) then
        perform public.nv_push_add(new.leader_id, 'assign', '🧭 أنت قائد فريق مبنى', nm, '#admin/survey', 'assign'); end if;
      if new.supervisor_id is not null and (tg_op = 'INSERT' or new.supervisor_id is distinct from old.supervisor_id) then
        perform public.nv_push_add(new.supervisor_id, 'assign', '👷 أنت مشرف مبنى', nm, '#admin/survey', 'assign'); end if;
      if new.approver_id is not null and (tg_op = 'INSERT' or new.approver_id is distinct from old.approver_id) then
        perform public.nv_push_add(new.approver_id, 'assign', '✅ أنت معتمد مبنى', nm, '#admin/approvals', 'assign'); end if;
      return null;
    exception when others then return null; end $f$;
    drop trigger if exists nv_push_plan_t on public.nv_survey_plan;
    create trigger nv_push_plan_t after insert or update of leader_id, supervisor_id, approver_id on public.nv_survey_plan for each row execute function public.nv_push_plan_trg();
  end if;
  if to_regclass('public.nv_signoffs') is not null then
    create or replace function public.nv_push_sign_trg() returns trigger language plpgsql security definer set search_path = public as $f$
    begin
      perform public.nv_push_add_many(public.nv_push_roles(array['sysadmin', 'owner', 'manager']), 'signoff',
        case when new.decision = 'approved' then '🖊️ اعتمد العميل التسليم' else '⛔ رفض العميل التسليم' end,
        coalesce(new.by_name, '') || coalesce(' — ' || nullif(new.note, ''), ''), '#admin/portal', 'signoff');
      return null;
    exception when others then return null; end $f$;
    drop trigger if exists nv_push_sign_t on public.nv_signoffs;
    create trigger nv_push_sign_t after insert on public.nv_signoffs for each row execute function public.nv_push_sign_trg();
  end if;
  if to_regclass('public.nv_leads') is not null then
    create or replace function public.nv_push_lead_trg() returns trigger language plpgsql security definer set search_path = public as $f$
    begin
      perform public.nv_push_add_many(public.nv_push_roles(array['sysadmin']), 'lead', '📥 طلب عميل جديد',
        coalesce(new.name, '') || coalesce(' — ' || nullif(new.company, ''), ''), '#admin/leads', 'lead');
      return null;
    exception when others then return null; end $f$;
    drop trigger if exists nv_push_lead_t on public.nv_leads;
    create trigger nv_push_lead_t after insert on public.nv_leads for each row execute function public.nv_push_lead_trg();
  end if;
  if to_regclass('public.nv_support') is not null then
    create or replace function public.nv_push_sup_team() returns uuid[] language plpgsql stable security definer set search_path = public as $f$
    declare out uuid[];
    begin
      select array_agg(user_id) into out from public.nv_staff where active and (role = 'sysadmin'
        or (to_jsonb(nv_staff)->'plat_pages'->>'support') is not null);
      return coalesce(out, '{}');
    end $f$;
    create or replace function public.nv_push_sup_trg() returns trigger language plpgsql security definer set search_path = public as $f$
    begin
      perform public.nv_push_add_many(public.nv_push_sup_team(), 'support', '🛟 تذكرة دعم جديدة ' || new.code,
        coalesce(new.subject, '') || coalesce(' — ' || nullif(new.project_name, ''), ''), '#admin/support', 'support:' || new.id);
      return null;
    exception when others then return null; end $f$;
    drop trigger if exists nv_push_sup_t on public.nv_support;
    create trigger nv_push_sup_t after insert on public.nv_support for each row execute function public.nv_push_sup_trg();
    create or replace function public.nv_push_supmsg_trg() returns trigger language plpgsql security definer set search_path = public as $f$
    declare t public.nv_support;
    begin
      if new.by_kind <> 'user' then return null; end if;
      select * into t from public.nv_support where id = new.ticket;
      perform public.nv_push_add_many(case when t.assignee is not null then array[t.assignee] else public.nv_push_sup_team() end,
        'support', '💬 رد جديد على ' || coalesce(t.code, 'تذكرة'), left(coalesce(new.body, ''), 200), '#admin/support', 'support:' || new.ticket);
      return null;
    exception when others then return null; end $f$;
    drop trigger if exists nv_push_supmsg_t on public.nv_support_msgs;
    create trigger nv_push_supmsg_t after insert on public.nv_support_msgs for each row execute function public.nv_push_supmsg_trg();
  end if;
end $do$;

-- the person's own RPCs
create or replace function public.nv_push_subscribe(p_endpoint text, p_p256dh text, p_auth text, p_ua text default '', p_app text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if not public.nv_push_member(me) then raise exception 'not allowed' using errcode = '42501'; end if;
  if coalesce(p_endpoint, '') !~ '^https://' or length(p_endpoint) > 1000 or coalesce(p_p256dh, '') = '' or coalesce(p_auth, '') = ''
    or length(p_p256dh) > 200 or length(p_auth) > 100 then raise exception 'invalid subscription'; end if;
  insert into public.nv_push_subs(endpoint, user_id, p256dh, auth, ua, app) values (p_endpoint, me, p_p256dh, p_auth, left(coalesce(p_ua, ''), 200), left(coalesce(p_app, ''), 20))
    on conflict (endpoint) do update set user_id = me, p256dh = excluded.p256dh, auth = excluded.auth, ua = excluded.ua, app = excluded.app, seen_at = now();
  delete from public.nv_push_subs where user_id = me and endpoint not in (select endpoint from public.nv_push_subs where user_id = me order by seen_at desc limit 10);
  return jsonb_build_object('ok', true, 'devices', (select count(*) from public.nv_push_subs where user_id = me));
end $$;
create or replace function public.nv_push_unsubscribe(p_endpoint text) returns void language sql security definer set search_path = public as $$
  delete from public.nv_push_subs where endpoint = p_endpoint and user_id = auth.uid() $$;
create or replace function public.nv_push_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('enabled', c.enabled and coalesce(c.vapid_public, '') <> '', 'vapid_public', c.vapid_public,
    'devices', (select count(*) from public.nv_push_subs where user_id = auth.uid()),
    'unread', (select count(*) from public.nv_push_queue where user_id = auth.uid() and read_at is null and created_at > now() - interval '60 days'),
    'sys', public.nv_is_sys())
  from public.nv_push_cfg c where c.id $$;
create or replace function public.nv_push_inbox(p_limit int default 40) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(to_jsonb(x) order by x.updated_at desc), '[]') from (
    select id, kind, title, body, url, n, created_at, updated_at, read_at from public.nv_push_queue
     where user_id = auth.uid() and created_at > now() - interval '60 days' order by updated_at desc limit least(greatest(coalesce(p_limit, 40), 1), 100)) x $$;
create or replace function public.nv_push_read(p_ids bigint[] default null) returns int language plpgsql security definer set search_path = public as $$
declare k int;
begin
  update public.nv_push_queue set read_at = now() where user_id = auth.uid() and read_at is null and (p_ids is null or id = any(p_ids));
  get diagnostics k = row_count; return k;
end $$;
create or replace function public.nv_push_test() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_push_member(auth.uid()) then raise exception 'not allowed' using errcode = '42501'; end if;
  perform public.nv_push_add(auth.uid(), 'test', '🔔 تجربة الإشعارات', 'إذا ظهرت هذه الرسالة فالإشعارات تعمل على هذا الجهاز.', '#', '', true);
  return jsonb_build_object('devices', (select count(*) from public.nv_push_subs where user_id = auth.uid()));
end $$;
-- a message from management: to everyone, the management accounts, the field supervisors, or chosen people
create or replace function public.nv_push_send(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare to_ text := coalesce(p->>'to', 'all'); t text := btrim(coalesce(p->>'title', '')); b text := btrim(coalesce(p->>'body', '')); us uuid[]; k int;
begin
  if not (public.nv_is_sys() or public.nv_can_users()) then raise exception 'not allowed' using errcode = '42501'; end if;
  if length(t) < 2 or length(t) > 80 or length(b) > 400 then raise exception 'invalid message'; end if;
  us := case to_
    when 'staff' then (select array_agg(user_id) from public.nv_staff where active)
    when 'field' then (select array_agg(user_id) from public.nv_employees where user_id is not null)
    when 'users' then (select array_agg(x::uuid) from jsonb_array_elements_text(coalesce(p->'users', '[]')) x)
    else (select array_agg(u) from (select user_id u from public.nv_staff where active union select user_id from public.nv_employees where user_id is not null) z) end;
  us := coalesce((select array_agg(distinct x) from unnest(us) x where x is not null and x <> auth.uid() and public.nv_push_member(x)), '{}');
  if cardinality(us) > 2000 then raise exception 'too many recipients'; end if;
  perform public.nv_push_add_many(us, 'msg', '📢 ' || t, b, '#', '');
  get diagnostics k = row_count;
  return jsonb_build_object('sent', cardinality(us));
end $$;

-- system Admin: setup and status
create or replace function public.nv_push_autoset(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'not allowed' using errcode = '42501'; end if;
  if coalesce(p->>'vapid_public', '') !~ '^[A-Za-z0-9_-]{80,100}$' or coalesce(p->>'vapid_private', '') !~ '^[A-Za-z0-9_-]{40,50}$'
    or coalesce(p->>'hook', '') !~ '^[0-9a-f]{32,96}$' or coalesce(p->>'fn_url', '') !~ '^https://' then raise exception 'invalid push setup'; end if;
  update public.nv_push_cfg set enabled = true, vapid_public = p->>'vapid_public', vapid_private = p->>'vapid_private', hook = p->>'hook',
    fn_url = p->>'fn_url', anon_key = nullif(p->>'anon_key', ''), subject = coalesce(nullif(p->>'subject', ''), 'mailto:support@solvix.app') where id;
  -- the keys changed: the old device subscriptions no longer work
  delete from public.nv_push_subs;
  return jsonb_build_object('ok', true);
end $$;
create or replace function public.nv_push_onoff(p_on boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'not allowed' using errcode = '42501'; end if;
  update public.nv_push_cfg set enabled = coalesce(p_on, false) and coalesce(vapid_public, '') <> '' where id;
end $$;
create or replace function public.nv_push_check() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'not allowed' using errcode = '42501'; end if;
  return jsonb_build_object('req', public.nv_push_kick(true), 'net', to_regproc('net.http_post') is not null);
end $$;
create or replace function public.nv_push_status() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c public.nv_push_cfg; http jsonb;
begin
  if not public.nv_is_sys() then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into c from public.nv_push_cfg where id;
  begin
    if c.last_req is not null and to_regclass('net._http_response') is not null then
      execute 'select jsonb_build_object(''status'', status_code, ''body'', left(content, 300), ''error'', error_msg, ''at'', created) from net._http_response where id = $1' into http using c.last_req;
    end if;
  exception when others then http := null; end;
  return jsonb_build_object('enabled', c.enabled, 'vapid_public', c.vapid_public, 'has_vapid', coalesce(c.vapid_private, '') <> '',
    'fn_url', c.fn_url, 'subject', c.subject, 'net', to_regproc('net.http_post') is not null,
    'cron', exists(select 1 from pg_namespace where nspname = 'cron'),
    'devices', (select count(*) from public.nv_push_subs), 'people', (select count(distinct user_id) from public.nv_push_subs),
    'waiting', (select count(*) from public.nv_push_queue q where sent_at is null and created_at > now() - interval '2 days'
       and exists(select 1 from public.nv_push_subs s where s.user_id = q.user_id)),
    'sent24', (select count(*) from public.nv_push_queue where sent_at > now() - interval '1 day'),
    'failed', (select count(*) from public.nv_push_queue where sent_at is null and tries >= 5 and created_at > now() - interval '2 days'),
    'last_err', (select err from public.nv_push_queue where err is not null order by id desc limit 1),
    'last_run', c.last_run, 'last_res', c.last_res, 'kicked_at', c.kicked_at, 'http', http);
end $$;

-- service role (the Edge Function)
create or replace function public.nv_push_secrets() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('hook', hook, 'vapid', vapid_private, 'pub', vapid_public, 'subject', subject, 'enabled', enabled) from public.nv_push_cfg where id $$;
create or replace function public.nv_push_claim(p_n int default 100) returns jsonb language plpgsql security definer set search_path = public as $$
declare ids bigint[]; out jsonb;
begin
  select array_agg(id) into ids from (select q.id from public.nv_push_queue q
    where q.sent_at is null and q.tries < 5 and q.created_at > now() - interval '2 days'
      and (q.claimed_at is null or q.claimed_at < now() - interval '5 minutes')
      and exists(select 1 from public.nv_push_subs s where s.user_id = q.user_id)
    order by q.id limit least(greatest(coalesce(p_n, 100), 1), 500) for update skip locked) z;
  if ids is null then return '[]'; end if;
  update public.nv_push_queue set claimed_at = now() where id = any(ids);
  select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'kind', q.kind, 'title', q.title,
      'body', case when q.n > 1 then q.body || ' (+' || (q.n - 1) || ')' else q.body end, 'url', q.url, 'tag', q.tag, 'n', q.n,
      'subs', (select coalesce(jsonb_agg(jsonb_build_object('endpoint', s.endpoint, 'p256dh', s.p256dh, 'auth', s.auth)), '[]') from public.nv_push_subs s where s.user_id = q.user_id))), '[]')
    into out from public.nv_push_queue q where q.id = any(ids);
  return out;
end $$;
create or replace function public.nv_push_result(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb; e text; ok int := 0; bad int := 0;
begin
  for r in select * from jsonb_array_elements(coalesce(p, '[]')) loop
    for e in select * from jsonb_array_elements_text(coalesce(r->'gone', '[]')) loop delete from public.nv_push_subs where endpoint = e; end loop;
    if coalesce((r->>'ok')::boolean, false) then
      update public.nv_push_queue set sent_at = now(), claimed_at = null, err = null where id = (r->>'id')::bigint; ok := ok + 1;
    else
      update public.nv_push_queue set tries = tries + 1, claimed_at = null, err = left(coalesce(r->>'err', 'failed'), 300) where id = (r->>'id')::bigint; bad := bad + 1;
    end if;
  end loop;
  update public.nv_push_cfg set last_run = now(), last_res = jsonb_build_object('ok', ok, 'failed', bad) where id;
  return jsonb_build_object('ok', ok, 'failed', bad);
end $$;

revoke all on function public.nv_push_member(uuid), public.nv_push_kick(boolean), public.nv_push_add(uuid, text, text, text, text, text, boolean),
  public.nv_push_add_many(uuid[], text, text, text, text, text), public.nv_push_roles(text[]), public.nv_push_emp(text), public.nv_push_asset_label(text),
  public.nv_push_stage_users(text, uuid, int), public.nv_push_secrets(), public.nv_push_claim(int), public.nv_push_result(jsonb) from public, anon, authenticated;
grant execute on function public.nv_push_secrets(), public.nv_push_claim(int), public.nv_push_result(jsonb) to service_role;
revoke all on function public.nv_push_subscribe(text, text, text, text, text), public.nv_push_unsubscribe(text), public.nv_push_me(),
  public.nv_push_inbox(int), public.nv_push_read(bigint[]), public.nv_push_test(), public.nv_push_send(jsonb), public.nv_push_autoset(jsonb),
  public.nv_push_onoff(boolean), public.nv_push_check(), public.nv_push_status() from public, anon;
grant execute on function public.nv_push_subscribe(text, text, text, text, text), public.nv_push_unsubscribe(text), public.nv_push_me(),
  public.nv_push_inbox(int), public.nv_push_read(bigint[]), public.nv_push_test(), public.nv_push_send(jsonb), public.nv_push_autoset(jsonb),
  public.nv_push_onoff(boolean), public.nv_push_check(), public.nv_push_status() to authenticated;
do $do$ begin
  if to_regprocedure('public.nv_push_sup_team()') is not null then
    revoke all on function public.nv_push_sup_team() from public, anon, authenticated;
  end if;
end $do$;

-- pg_net (call the function at once) and pg_cron (every minute, in case a call was missed); both optional
do $do$ begin
  begin create extension if not exists pg_net; exception when others then null; end;
  begin create extension if not exists pg_cron; exception when others then null; end;
  if exists(select 1 from pg_namespace where nspname = 'cron') then
    begin
      execute $c$select cron.unschedule(jobid) from cron.job where jobname = 'nv-push-flush'$c$;
      execute $c$select cron.schedule('nv-push-flush', '* * * * *', $j$select public.nv_push_kick(true) where exists(select 1 from public.nv_push_queue q where q.sent_at is null and q.tries < 5 and q.created_at > now() - interval '2 days' and exists(select 1 from public.nv_push_subs s where s.user_id = q.user_id))$j$)$c$;
    exception when others then null; end;
  end if;
end $do$;
-- old queue rows: kept 60 days (the bell shows the last 60 days)
create or replace function public.nv_push_cleanup() returns int language plpgsql security definer set search_path = public as $$
declare k int; begin delete from public.nv_push_queue where created_at < now() - interval '60 days'; get diagnostics k = row_count; return k; end $$;
revoke all on function public.nv_push_cleanup() from public, anon, authenticated;
do $do$ begin
  if exists(select 1 from pg_namespace where nspname = 'cron') then
    begin
      execute $c$select cron.unschedule(jobid) from cron.job where jobname = 'nv-push-clean'$c$;
      execute $c$select cron.schedule('nv-push-clean', '17 2 * * *', 'select public.nv_push_cleanup()')$c$;
    exception when others then null; end;
  end if;
end $do$;
notify pgrst, 'reload schema';

-- ===================== 080_login_route.sql =====================
-- NV107: sign in from the main Solvix app with an account of a client project.
-- The main app is connected to the site's own project; a client owner's account lives only in his company's project,
-- so «wrong e-mail or password». These two anon RPCs (in the SITE / provider project; a no-op elsewhere) return the
-- PUBLIC connection (project address + publishable key) of the client project an e-mail or a company code belongs to.
-- The app then signs in there and remembers that project on the device. No secret is returned. Re-run safe.
create table if not exists public.nv_login_route_log(id bigint generated always as identity primary key, k text not null, at timestamptz not null default now());
create index if not exists nv_login_route_log_k on public.nv_login_route_log(k, at desc);
alter table public.nv_login_route_log enable row level security;
revoke all on public.nv_login_route_log from public, anon, authenticated;

create or replace function public.nv_login_route_rate(p_k text) returns void language plpgsql security definer set search_path = public as $$
begin
  delete from public.nv_login_route_log where at < now() - interval '1 day';
  if (select count(*) from public.nv_login_route_log where k = p_k and at > now() - interval '1 hour') >= 10
    or (select count(*) from public.nv_login_route_log where at > now() - interval '1 hour') >= 600 then
    raise exception 'too many attempts, try later';
  end if;
  insert into public.nv_login_route_log(k) values (p_k);
end $$;

-- e-mail → the client projects whose contact (or cc) is that e-mail
create or replace function public.nv_login_route(p_email text) returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare e text := lower(btrim(coalesce(p_email, ''))); out jsonb := '[]';
begin
  if to_regclass('public.nv_clients') is null then return out; end if;
  if e !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' or length(e) > 200 then return out; end if;
  perform public.nv_login_route_rate('e:' || md5(e));
  execute $q$select coalesce(jsonb_agg(jsonb_build_object('name', name, 'code', to_jsonb(c)->>'code', 'url', project_url, 'key', publishable_key) order by created_at), '[]')
    from public.nv_clients c where provisioned_at is not null and status <> 'contract' and coalesce(project_url, '') like 'https://%' and coalesce(publishable_key, '') <> ''
     and (lower(email) = $1 or $1 = any(select lower(x) from unnest(coalesce(cc, '{}')) x))$q$ into out using e;
  return out;
end $$;

-- company code (CL-####, NV98) → that client project
create or replace function public.nv_login_code(p_code text) returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare k text := upper(btrim(coalesce(p_code, ''))); out jsonb;
begin
  if to_regclass('public.nv_clients') is null or k !~ '^[A-Z0-9][A-Z0-9_-]{1,39}$' then return null; end if;
  if not exists(select 1 from information_schema.columns where table_schema = 'public' and table_name = 'nv_clients' and column_name = 'code') then return null; end if;
  perform public.nv_login_route_rate('c:' || k);
  execute $q$select jsonb_build_object('name', name, 'code', code, 'url', project_url, 'key', publishable_key) from public.nv_clients
    where upper(code) = $1 and provisioned_at is not null and status <> 'contract' and coalesce(project_url, '') like 'https://%' and coalesce(publishable_key, '') <> '' limit 1$q$ into out using k;
  return out;
end $$;
revoke all on function public.nv_login_route_rate(text) from public, anon, authenticated;
revoke all on function public.nv_login_route(text), public.nv_login_code(text) from public;
grant execute on function public.nv_login_route(text), public.nv_login_code(text) to anon, authenticated;
notify pgrst, 'reload schema';

-- ===================== 081_pw_codes.sql =====================
-- NV108: password reset by a 6-digit code + a clear sign-in message, in the SITE / provider project (where «client-manager» runs).
-- client-manager (public actions login_check / pw_send / pw_reset) keeps the codes and the attempt log here, finds the account in the
-- site project or in a client project (with that client's stored service key) and sets the new password itself — no reset link,
-- so no «Redirect URLs» setting is needed in each new project. Codes are stored hashed (SHA-256 with a random salt). Re-run safe.
create table if not exists public.nv_pw_codes(
  id uuid primary key default gen_random_uuid(), project_url text not null, email text not null, user_id uuid not null,
  salt text not null, hash text not null, expires_at timestamptz not null, tries int not null default 0, used_at timestamptz,
  created_at timestamptz not null default now());
create index if not exists nv_pw_codes_k on public.nv_pw_codes(project_url, email, created_at desc);
create table if not exists public.nv_pw_log(id bigint generated always as identity primary key, k text not null, at timestamptz not null default now());
create index if not exists nv_pw_log_k on public.nv_pw_log(k, at desc);
alter table public.nv_pw_codes enable row level security;
alter table public.nv_pw_log enable row level security;
revoke all on public.nv_pw_codes, public.nv_pw_log from public, anon, authenticated;
do $g$ begin
  execute 'grant select, insert, update, delete on public.nv_pw_codes, public.nv_pw_log to service_role';
exception when undefined_object then null; end $g$;
create or replace function public.nv_pw_cleanup() returns int language plpgsql security definer set search_path = public as $$
declare k int; begin
  delete from public.nv_pw_codes where created_at < now() - interval '2 days';
  delete from public.nv_pw_log where at < now() - interval '2 days'; get diagnostics k = row_count; return k; end $$;
revoke all on function public.nv_pw_cleanup() from public, anon, authenticated;
do $do$ begin
  if exists(select 1 from pg_namespace where nspname = 'cron') then
    begin
      execute $c$select cron.unschedule(jobid) from cron.job where jobname = 'nv-pw-clean'$c$;
      execute $c$select cron.schedule('nv-pw-clean', '41 3 * * *', 'select public.nv_pw_cleanup()')$c$;
    exception when others then null; end;
  end if;
end $do$;
notify pgrst, 'reload schema';

-- ===================== 082_logo_lock.sql =====================
-- NV109: only the platform owner (an active system Admin) changes the application logo «شعار التطبيق».
-- Run in EVERY database (site project and every client project). Re-run safe.
-- A trigger guards every write path (nv_settings_save, direct updates); the service role / SQL editor (no auth.uid()) is allowed.
create or replace function public.nv_logo_guard_trg() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (new.data->'logo') is distinct from (old.data->'logo') and auth.uid() is not null and not public.nv_is_sys() then
    raise exception 'logo is platform only' using errcode = '42501';
  end if;
  return new;
end $$;
revoke all on function public.nv_logo_guard_trg() from public, anon, authenticated;
drop trigger if exists nv_logo_guard_t on public.nv_settings;
create trigger nv_logo_guard_t before update on public.nv_settings for each row execute function public.nv_logo_guard_trg();
notify pgrst, 'reload schema';

-- ===================== 083_appr_days.sql =====================
-- NV111: a deadline («المهلة») per approval stage of each project, shown on the approval stepper.
-- Run in EVERY client database (after 075 / 076). Re-run safe. A stage without a row uses the default of 2 days.
create table if not exists public.nv_appr_days(
  project_id text not null default '', stage_id text not null, days numeric(4,1) not null check(days>=0.5 and days<=60),
  updated_at timestamptz not null default now(), updated_by uuid, primary key(project_id, stage_id));
alter table public.nv_appr_days enable row level security;
revoke all on public.nv_appr_days from public, anon, authenticated;
grant all on public.nv_appr_days to service_role;
-- every project's deadlines for the devices that show approvals ({project: {stage: days}}, '' = buildings without a project)
create or replace function public.nv_appr_days_all() returns jsonb language sql stable security definer set search_path=public as $$
  select case when public.nv_can_read() or public.nv_perm('review') or public.nv_member()
    then coalesce((select jsonb_object_agg(p, m) from (select project_id p, jsonb_object_agg(stage_id, days) m from public.nv_appr_days group by project_id) x),'{}'::jsonb)
    else '{}'::jsonb end $$;
revoke all on function public.nv_appr_days_all() from public, anon;
grant execute on function public.nv_appr_days_all() to authenticated;
create or replace function public.nv_appr_days_set(p_project text, p_stage text, p_days numeric, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); old numeric;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if pr<>'' and not exists(select 1 from public.nv_projects where id=pr) then raise exception 'project not found'; end if;
  if not exists(select 1 from public.nv_approval_paths p, jsonb_array_elements(p.stages) s where p.id=public.nv_appr_path_of(pr) and s->>'id'=p_stage) then raise exception 'stage not found'; end if;
  if p_days is not null and (p_days<0.5 or p_days>60) then raise exception 'days between 0.5 and 60'; end if;
  select days into old from public.nv_appr_days where project_id=pr and stage_id=p_stage;
  if p_days is null then delete from public.nv_appr_days where project_id=pr and stage_id=p_stage;
  else insert into public.nv_appr_days(project_id,stage_id,days,updated_by) values(pr,p_stage,round(p_days*2)/2,auth.uid())
    on conflict(project_id,stage_id) do update set days=excluded.days,updated_at=now(),updated_by=auth.uid(); end if;
  insert into public.nv_project_approval_log(actor,project_id,stage_id,action,before_data,after_data,reason)
    values(auth.uid(),pr,p_stage,'days',case when old is null then null else jsonb_build_object('days',old) end,case when p_days is null then null else jsonb_build_object('days',round(p_days*2)/2) end,trim(p_reason));
  return jsonb_build_object('ok',true);
end $$;
revoke all on function public.nv_appr_days_set(text,text,numeric,text) from public, anon;
grant execute on function public.nv_appr_days_set(text,text,numeric,text) to authenticated;
notify pgrst, 'reload schema';
