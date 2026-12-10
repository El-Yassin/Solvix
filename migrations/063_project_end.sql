-- NV83 — end of a project. Run in EVERY database (client databases: stage of the subscription; provider: nv_clients.stage).
-- stage 'work'   = normal work (as before: after ends_at + grace the platform is read only).
-- stage 'view'   = read-only viewing rental: nobody writes; reading and export stay until ends_at + grace, then it closes by itself.
-- stage 'closed' = handed over and closed: only the system Admin (sysadmin) sees anything; the data stays until the platform owner deletes it.
alter table public.nv_subscription add column if not exists stage text not null default 'work';
alter table public.nv_subscription add column if not exists closed_at timestamptz;
alter table public.nv_subscription add column if not exists closed_note text not null default '';
alter table public.nv_subscription add column if not exists handover_at timestamptz;
do $do$ begin
  if not exists(select 1 from pg_constraint where conname='nv_subscription_stage_ok') then
    alter table public.nv_subscription add constraint nv_subscription_stage_ok check (stage in ('work','view','closed'));
  end if;
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists stage text not null default 'work';
    alter table public.nv_clients add column if not exists closed_note text not null default '';
    if not exists(select 1 from pg_constraint where conname='nv_clients_stage_ok') then
      alter table public.nv_clients add constraint nv_clients_stage_ok check (stage in ('work','view','closed'));
    end if;
  end if;
end $do$;

create or replace function public.nv_sub_closed() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select s.stage = 'closed' or (s.stage = 'view' and s.ends_at is not null and now() >= s.ends_at + make_interval(days => s.grace_days))
    from public.nv_subscription s where s.id = 1), false) $$;
-- writes need stage 'work' (and the period running)
create or replace function public.nv_sub_ok() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select s.stage = 'work' and (s.ends_at is null or now() < s.ends_at + make_interval(days => s.grace_days)) from public.nv_subscription s where s.id = 1), true) $$;
-- view / export stop too once the project is closed (the system Admin keeps everything)
create or replace function public.nv_perm(p text) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_is_sys() or (exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and coalesce((s.perms->>p)::boolean, public.nv_role_perm(s.role, p)))
     and (p in ('view','export') or public.nv_sub_ok()) and not public.nv_sub_closed()) $$;
create or replace function public.nv_can_read() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role <> 'client')
    and (public.nv_is_sys() or not public.nv_sub_closed()) $$;
create or replace function public.nv_member() returns boolean language sql stable as $$
  select public.nv_can_read() or (public.nv_my_emp() is not null and not public.nv_sub_closed()) $$;
create or replace function public.nv_client_project(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role = 'client' and (s.projects is null or p_id = any(s.projects))) $$;
create or replace function public.nv_client_school(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s join public.nv_schools b on b.id = p_id
    where s.user_id = auth.uid() and s.active and s.role = 'client' and (s.projects is null or b.project_id = any(s.projects))) $$;
revoke all on function public.nv_sub_closed() from public, anon;
grant execute on function public.nv_sub_closed() to authenticated;

create or replace function public.nv_sub_save(p jsonb, p_action text default 'edit') returns jsonb language plpgsql security definer set search_path = public as $$
declare who text := (select email from public.nv_staff where user_id = auth.uid());
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode = '42501'; end if;
  update public.nv_subscription set customer = coalesce(p->>'customer', customer), plan = coalesce(p->>'plan', plan),
    starts_at = case when p ? 'starts_at' then nullif(p->>'starts_at','')::timestamptz else starts_at end,
    ends_at = case when p ? 'ends_at' then nullif(p->>'ends_at','')::timestamptz else ends_at end,
    grace_days = coalesce((p->>'grace_days')::int, grace_days),
    max_schools = case when p ? 'max_schools' then nullif(p->>'max_schools','')::int else max_schools end,
    max_field = case when p ? 'max_field' then nullif(p->>'max_field','')::int else max_field end,
    max_staff = case when p ? 'max_staff' then nullif(p->>'max_staff','')::int else max_staff end,
    max_assets = case when p ? 'max_assets' then nullif(p->>'max_assets','')::int else max_assets end,
    max_projects = case when p ? 'max_projects' then nullif(p->>'max_projects','')::int else max_projects end,
    modules = case when p ? 'modules' then public.nv_mods_clean(p->'modules') else modules end,
    stage = case when p ? 'stage' and p->>'stage' in ('work','view','closed') then p->>'stage' else stage end,
    closed_at = case when p ? 'stage' and p->>'stage' = 'closed' and stage <> 'closed' then now() when p ? 'stage' and p->>'stage' <> 'closed' then null else closed_at end,
    closed_note = case when p ? 'closed_note' then left(coalesce(p->>'closed_note',''),500) else closed_note end,
    notes = coalesce(p->>'notes', notes), updated_at = now(), updated_by = who where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, coalesce(nullif(p_action,''),'edit'), p);
  return public.nv_sub_get();
end $$;

create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'role', case when public.nv_perm('edit') or public.nv_perm('catalog') or public.nv_perm('users') or public.nv_perm('settings') or public.nv_perm('review') then 'admin'
                 when public.nv_can_read() then 'reader' when public.nv_is_client() then 'client' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'sys', public.nv_is_sys(),
    'platform', public.nv_platform(),
    'hide', (select to_jsonb(st.hide) from public.nv_staff st where st.user_id = auth.uid() and st.active),
    'doc_access',public.nv_document_access45(),
    'perms', case when public.nv_can_read() then (select coalesce(jsonb_agg(k), '[]') from unnest(array['view','edit','delete','users','settings','catalog','review','export','import','backup']) k where public.nv_perm(k))
                  when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules, 'max_projects', s.max_projects, 'max_client', s.max_client, 'signoff', s.signoff, 'stage', s.stage, 'closed', public.nv_sub_closed(), 'closed_note', s.closed_note) from public.nv_subscription s where s.id = 1),
    'projects', (select to_jsonb(st.projects) from public.nv_staff st where st.user_id = auth.uid() and st.active and st.role = 'client'),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;

-- the handover package was downloaded (recorded in the subscription log; the platform owner sees it before closing)
create or replace function public.nv_handover_mark(p jsonb) returns void language plpgsql security definer set search_path = public as $$
declare who text := (select email from public.nv_staff where user_id = auth.uid());
begin
  if not (public.nv_perm('export') or public.nv_is_sys()) then raise exception 'not allowed' using errcode = '42501'; end if;
  update public.nv_subscription set handover_at = now() where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, 'handover', coalesce(p, '{}'::jsonb));
end $$;
revoke all on function public.nv_handover_mark(jsonb) from public, anon;
grant execute on function public.nv_handover_mark(jsonb) to authenticated;
