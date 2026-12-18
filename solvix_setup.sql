-- =====================================================================
--  Solvix (formerly Novaro) — school asset collection — Supabase setup for its OWN project
--  Paste this whole file in Supabase → SQL Editor → New query → Run. Safe to run again.
--  First administrator: create an Auth user, then explicitly provision nv_staff (UPGRADE_NV34_AR.md).
--  Further administrators/readers are created from Solvix → Users. Technicians (nv<number>@novaro.local) get their password from Solvix → Employees → Login.
--  Never put the service_role / secret key in any page.
-- =====================================================================
create extension if not exists pgcrypto with schema extensions;

-- ---------- 1) staff: who may open the admin pages ----------
create table if not exists public.nv_staff(user_id uuid primary key references auth.users(id) on delete cascade, email text not null,
  name text not null default '', role text not null default 'owner' check(role in ('sysadmin','owner','manager','coordinator','admin','reader')), active boolean not null default true,
  created_at timestamptz not null default now());
alter table public.nv_staff enable row level security;
-- NV10 roles: owner (مالك المشروع), manager (مدير المشروع), coordinator (منسق المشروع); the field supervisors (مشرف ميدان) are nv_employees
-- with a sign-in. 'admin' (older installs, now owner) and 'reader' (read only) are still accepted.
alter table public.nv_staff alter column role set default 'owner';
alter table public.nv_staff drop constraint if exists nv_staff_role_check;
alter table public.nv_staff add constraint nv_staff_role_check check(role in ('sysadmin','owner','manager','coordinator','admin','reader'));
update public.nv_staff set role = 'owner' where role = 'admin';
create or replace function public.nv_is_admin() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role in ('owner','manager','coordinator','admin')) $$;
-- who may manage users and the general settings: owner and manager
create or replace function public.nv_can_users() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role in ('owner','manager','admin')) $$;
create or replace function public.nv_is_owner() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role in ('owner','admin')) $$;
create or replace function public.nv_my_role() returns text language sql stable security definer set search_path = public as $$
  select s.role from public.nv_staff s where s.user_id = auth.uid() and s.active $$;
create or replace function public.nv_can_read() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active) $$;
-- the first account (not a technician) becomes the admin
-- NV34: administrators are provisioned explicitly by a trusted database operator.
drop trigger if exists nv_first_admin_t on auth.users;
drop policy if exists p_nv_staff_read on public.nv_staff;
create policy p_nv_staff_read on public.nv_staff for select using (public.nv_can_users() or user_id = auth.uid());
revoke all on public.nv_staff from anon, authenticated;
grant select on public.nv_staff to authenticated;
-- the admin adds staff (creates the sign-in), changes role / active, and resets passwords
create or replace function public.nv_staff_create(p_email text, p_password text, p_name text, p_role text) returns uuid
language plpgsql security definer set search_path = public, extensions, auth as $$
declare v_id uuid; v_email text := lower(trim(p_email));
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' or v_email like '%@novaro.local' then raise exception 'invalid email'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader') then raise exception 'invalid role'; end if;
  if p_role = 'sysadmin' and not public.nv_is_sys() then raise exception 'only the system Admin can add an Admin' using errcode = '42501'; end if;
  if p_role = 'owner' and not public.nv_is_owner() then raise exception 'only an owner can add an owner' using errcode = '42501'; end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role = 'sysadmin') and not public.nv_is_sys() then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role in ('owner','admin')) and not public.nv_is_owner() then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1))), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  insert into public.nv_staff(user_id, email, name, role) values (v_id, v_email, coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1)), p_role)
  on conflict (user_id) do update set name = excluded.name, role = excluded.role, active = true;
  return v_id;
end $$;
create or replace function public.nv_staff_set(p_user uuid, p_role text, p_active boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader') then raise exception 'invalid role'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own role or access'; end if;
  if not public.nv_is_sys() and (p_role = 'sysadmin' or exists(select 1 from public.nv_staff where user_id = p_user and role = 'sysadmin')) then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if not public.nv_is_owner() and (p_role = 'owner' or exists(select 1 from public.nv_staff where user_id = p_user and role in ('owner','admin'))) then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  update public.nv_staff set role = p_role, active = p_active where user_id = p_user;
  if not found then raise exception 'user not found'; end if;
end $$;
create or replace function public.nv_staff_set_password(p_user uuid, p_password text) returns void
language plpgsql security definer set search_path = public, extensions, auth as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  if not exists(select 1 from public.nv_staff where user_id = p_user) then raise exception 'user not found'; end if;
  if p_user <> auth.uid() and not public.nv_is_owner() and exists(select 1 from public.nv_staff where user_id = p_user and role in ('owner','admin')) then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  if p_user <> auth.uid() and not public.nv_is_sys() and exists(select 1 from public.nv_staff where user_id = p_user and role = 'sysadmin') then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = p_user;
end $$;
revoke all on function public.nv_staff_create(text,text,text,text), public.nv_staff_set(uuid,text,boolean), public.nv_staff_set_password(uuid,text) from public, anon;
grant execute on function public.nv_staff_create(text,text,text,text), public.nv_staff_set(uuid,text,boolean), public.nv_staff_set_password(uuid,text) to authenticated;

-- ---------- 2) data ----------
create table if not exists public.nv_employees(id text primary key, number text not null unique, name text not null,
  user_id uuid unique references auth.users(id) on delete set null, created_at timestamptz not null default now());
-- NV17: field supervisors sign in with their own e-mail (the account is nv<number>@novaro.local until one is set)
alter table public.nv_employees add column if not exists email text;
create unique index if not exists nv_employees_email_u on public.nv_employees(lower(email)) where email is not null and email <> '';
create or replace function public.nv_my_emp() returns text language sql stable security definer set search_path = public as $$
  select e.id from public.nv_employees e where e.user_id = auth.uid() and auth.uid() is not null $$;
create or replace function public.nv_member() returns boolean language sql stable as $$
  select public.nv_can_read() or public.nv_my_emp() is not null $$;

create table if not exists public.nv_schools(id text primary key, moe text not null default '', ident text not null unique, site text not null default '',
  name text not null, district text not null default '', city text not null default '', description text not null default '',
  status text not null default 'active' check(status in ('active','inactive')), completed_at timestamptz,
  completed_by text references public.nv_employees(id) on delete set null, created_at timestamptz not null default now());
create table if not exists public.nv_categories(id text primary key, ar text not null, en text not null default '');
create table if not exists public.nv_types(id text primary key, cat text not null references public.nv_categories(id) on delete cascade, ar text not null, en text not null default '');
-- NV14: the approved asset catalog has 4 levels: category (level 1) → l2 → l3 → type (level 4, «وصف الأصل الموحد») with its 12-digit code and criticality
alter table public.nv_types add column if not exists l2 text not null default '';
alter table public.nv_types add column if not exists l3 text not null default '';
alter table public.nv_types add column if not exists code text;
alter table public.nv_types add column if not exists critical boolean not null default false;
create unique index if not exists nv_types_code_u on public.nv_types(code) where code is not null and code <> '';
create table if not exists public.nv_conditions(id text primary key, ar text not null, en text not null default '');
create table if not exists public.nv_rooms(id text primary key, en text not null default '', ar text not null);
create table if not exists public.nv_collections(id text primary key, no bigint generated by default as identity,
  employee_id text not null references public.nv_employees(id) on delete cascade,
  school_id text not null references public.nv_schools(id) on delete cascade,
  school_image text, floor text, room_number text, room_name_id text references public.nv_rooms(id) on delete set null, notes text not null default '',
  category_id text references public.nv_categories(id) on delete set null, type_id text references public.nv_types(id) on delete set null,
  condition_id text references public.nv_conditions(id) on delete set null, quantity int not null default 1 check(quantity >= 0), price numeric(15,2),
  status text, manufacturer text not null default '', brand text not null default '', model text not null default '', capacity text not null default '',
  serial text not null default '', agency text not null default '', warranty text not null default '', install_date text not null default '',
  asad_country text not null default '', lat numeric(10,8), lng numeric(11,8), asset_image text, parent_child text, tag text not null default '',
  submitted_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
alter table public.nv_collections add column if not exists asset_image2 text; -- NV25: second on-site photo (nameplate / serial)
-- NV26: school coordinates (reference for the location check), distance of the photos from the school, photo review by the management
alter table public.nv_schools add column if not exists lat numeric(10,8);
alter table public.nv_schools add column if not exists lng numeric(11,8);
alter table public.nv_collections add column if not exists geo_dist int;
alter table public.nv_collections add column if not exists extra_images text[] not null default '{}'; -- NV27: optional extra photos
alter table public.nv_collections add column if not exists review_status text;
alter table public.nv_collections add column if not exists review_note text not null default '';
alter table public.nv_collections add column if not exists reviewed_at timestamptz;
alter table public.nv_collections add column if not exists reviewed_by text;
do $c$ begin alter table public.nv_collections add constraint nv_coll_review_chk check (review_status is null or review_status in ('ok','returned')); exception when duplicate_object then null; end $c$;
create index if not exists nv_collections_school on public.nv_collections(school_id);
create index if not exists nv_collections_emp on public.nv_collections(employee_id);
create table if not exists public.nv_log(id text primary key default gen_random_uuid()::text, at timestamptz not null default now(), by text not null,
  coll text, school text, emp text, changes jsonb not null default '{}');
create index if not exists nv_log_at on public.nv_log(at desc);
create table if not exists public.nv_settings(id int primary key default 1 check(id = 1), data jsonb not null default '{}', updated_at timestamptz not null default now());
insert into public.nv_settings(id) values (1) on conflict (id) do nothing;

-- every edit of a record that was already submitted goes to the change log (the Laravel app e-mailed the admin)
create or replace function public.nv_coll_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare ch jsonb := '{}'; k text; o jsonb; n jsonb;
begin
  new.updated_at := now();
  if tg_op = 'UPDATE' and public.nv_label_only(old, new) then return new; end if;
  -- NV26: only the management reviews photos. A supervisor's insert starts unreviewed; his edit sends the asset back to review
  -- (status cleared) and keeps the reviewer's note / name / time.
  if not public.nv_perm('review') then
    if tg_op = 'INSERT' then new.review_status := null; new.review_note := ''; new.reviewed_at := null; new.reviewed_by := null;
    elsif public.nv_my_emp() is not null and not public.nv_can_read() then new.review_status := null; new.review_note := old.review_note; new.reviewed_at := old.reviewed_at; new.reviewed_by := old.reviewed_by;
    else new.review_status := old.review_status; new.review_note := old.review_note; new.reviewed_at := old.reviewed_at; new.reviewed_by := old.reviewed_by; end if;
  end if;
  if tg_op = 'UPDATE' and old.submitted_at is not null then
    o := to_jsonb(old); n := to_jsonb(new);
    for k in select unnest(array['category_id','type_id','condition_id','quantity','price','status','manufacturer','brand','model','capacity','serial','agency',
               'warranty','install_date','asad_country','lat','lng','asset_image','asset_image2','extra_images','parent_child','tag','notes','floor','room_number','room_name_id','employee_id','school_id','school_image']) loop
      if (o->k) is distinct from (n->k) then ch := ch || jsonb_build_object(k, jsonb_build_object('old', o->k, 'new', n->k)); end if;
    end loop;
    if ch <> '{}' then
      insert into public.nv_log(by, coll, school, emp, changes) values (case when public.nv_is_admin() then 'admin' else 'emp:'||coalesce(public.nv_my_emp(),'?') end,
        new.id, new.school_id, new.employee_id, ch);
    end if;
  end if;
  return new;
end $$;
drop trigger if exists nv_coll_t on public.nv_collections;
create trigger nv_coll_t before insert or update on public.nv_collections for each row execute function public.nv_coll_trg();

alter table public.nv_employees enable row level security; alter table public.nv_schools enable row level security;
alter table public.nv_categories enable row level security; alter table public.nv_types enable row level security;
alter table public.nv_conditions enable row level security; alter table public.nv_rooms enable row level security;
alter table public.nv_collections enable row level security; alter table public.nv_log enable row level security;
alter table public.nv_settings enable row level security;
do $$ declare t text; begin
  foreach t in array array['nv_schools','nv_categories','nv_types','nv_conditions','nv_rooms'] loop
    execute format('drop policy if exists p_%1$s_read on public.%1$s', t);
    execute format('create policy p_%1$s_read on public.%1$s for select using (public.nv_member())', t);
    execute format('drop policy if exists p_%1$s_write on public.%1$s', t);
    execute format('create policy p_%1$s_write on public.%1$s for all using (public.nv_is_admin()) with check (public.nv_is_admin())', t);
  end loop;
end $$;
drop policy if exists p_nv_emp_read on public.nv_employees;
create policy p_nv_emp_read on public.nv_employees for select using (public.nv_can_read() or user_id = auth.uid());
drop policy if exists p_nv_emp_write on public.nv_employees;
create policy p_nv_emp_write on public.nv_employees for all using (public.nv_is_admin()) with check (public.nv_is_admin());
-- a technician's own records; a new record only on an active, unfinished school nobody else is working on
create or replace function public.nv_school_open_for_me(p_school text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_schools s where s.id = p_school and s.status = 'active' and s.completed_at is null)
     and not exists(select 1 from public.nv_collections c where c.school_id = p_school and c.employee_id <> public.nv_my_emp()) $$;
drop policy if exists p_nv_coll_read on public.nv_collections;
create policy p_nv_coll_read on public.nv_collections for select using (public.nv_can_read() or employee_id = public.nv_my_emp());
drop policy if exists p_nv_coll_ins on public.nv_collections;
create policy p_nv_coll_ins on public.nv_collections for insert with check (public.nv_is_admin() or (employee_id = public.nv_my_emp() and public.nv_school_open_for_me(school_id)));
drop policy if exists p_nv_coll_upd on public.nv_collections;
create policy p_nv_coll_upd on public.nv_collections for update using (public.nv_is_admin() or employee_id = public.nv_my_emp())
  with check (public.nv_is_admin() or employee_id = public.nv_my_emp());
drop policy if exists p_nv_coll_del on public.nv_collections;
create policy p_nv_coll_del on public.nv_collections for delete using (public.nv_is_admin() or (employee_id = public.nv_my_emp() and submitted_at is null));
drop policy if exists p_nv_log_read on public.nv_log;
create policy p_nv_log_read on public.nv_log for select using (public.nv_can_read());
drop policy if exists p_nv_set_read on public.nv_settings;
create policy p_nv_set_read on public.nv_settings for select using (true);
drop policy if exists p_nv_set_write on public.nv_settings;
create policy p_nv_set_write on public.nv_settings for update using (public.nv_can_users()) with check (public.nv_can_users());
revoke all on public.nv_employees, public.nv_schools, public.nv_categories, public.nv_types, public.nv_conditions, public.nv_rooms,
  public.nv_collections, public.nv_log, public.nv_settings from anon, authenticated;
grant select, insert, update, delete on public.nv_employees, public.nv_schools, public.nv_categories, public.nv_types, public.nv_conditions,
  public.nv_rooms, public.nv_collections to authenticated;
grant select on public.nv_log to authenticated;
grant select, update on public.nv_settings to authenticated;
grant select on public.nv_settings to anon;   -- the login pages show the application name and logo

-- who am I: role 'admin' (may edit data) | 'reader' | 'tech' (field supervisor) | null; staff_role = owner / manager / coordinator / reader
create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('role', case when public.nv_is_admin() then 'admin' when public.nv_can_read() then 'reader' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;
-- schools another technician is already working on (a technician cannot read other people's records)
create or replace function public.nv_busy_schools() returns setof text language sql stable security definer set search_path = public as $$
  select distinct c.school_id from public.nv_collections c where public.nv_member() and c.employee_id is distinct from public.nv_my_emp() $$;
-- «Complete and Finish Job»: only the technician working on the school, after at least one submitted record
create or replace function public.nv_complete_school(p_school text) returns void language plpgsql security definer set search_path = public as $$
declare me text := public.nv_my_emp();
begin
  if me is null or not public.nv_emp_perm('finish') then raise exception 'not allowed' using errcode = '42501'; end if;
  if not exists(select 1 from public.nv_collections where school_id = p_school and employee_id = me and submitted_at is not null) then raise exception 'no submitted assets'; end if;
  delete from public.nv_collections where school_id = p_school and employee_id = me and submitted_at is null;
  update public.nv_schools set completed_at = coalesce(completed_at, now()), completed_by = coalesce(completed_by, me), status = 'inactive' where id = p_school;
end $$;
-- the admin gives a technician a sign-in (creates nv<number>@novaro.local or resets its password)
create or replace function public.nv_emp_set_login(p_emp text, p_password text) returns text
language plpgsql security definer set search_path = public, extensions, auth as $$
declare e public.nv_employees; v_email text; v_id uuid;
begin
  if not public.nv_is_admin() then raise exception 'not allowed' using errcode = '42501'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  select * into e from public.nv_employees where id = p_emp;
  if e.id is null then raise exception 'employee not found'; end if;
  if coalesce(trim(e.email),'') <> '' then
    v_email := lower(trim(e.email));
    if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'invalid email'; end if;
    if exists(select 1 from public.nv_staff s join auth.users u on u.id = s.user_id where lower(u.email) = v_email) then raise exception 'this e-mail belongs to a management account'; end if;
    -- the supervisor already has a sign-in (old nv<number>@novaro.local or another e-mail): move it to the new e-mail, same account
    if e.user_id is not null and not exists(select 1 from auth.users where lower(email) = v_email) then
      update auth.users set email = v_email, email_confirmed_at = coalesce(email_confirmed_at, now()), updated_at = now() where id = e.user_id;
      update auth.identities set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(v_email)) where user_id = e.user_id and provider = 'email';
    end if;
  else
    v_email := 'nv' || lower(regexp_replace(e.number, '[^A-Za-z0-9]', '', 'g')) || '@novaro.local';
  end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_employees x where x.user_id = v_id and x.id <> e.id) then raise exception 'this e-mail is used by another field supervisor'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', e.name, 'novaro', true), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  update public.nv_employees set user_id = v_id where id = p_emp;
  return v_email;
end $$;
-- NV17: after an admin changes a supervisor's e-mail, move his existing sign-in to it (no password change)
create or replace function public.nv_emp_sync_email(p_emp text) returns text
language plpgsql security definer set search_path = public, auth as $$
declare e public.nv_employees; v_email text;
begin
  if not public.nv_is_admin() then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into e from public.nv_employees where id = p_emp;
  if e.id is null or e.user_id is null or coalesce(trim(e.email),'') = '' then return null; end if;
  v_email := lower(trim(e.email));
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'invalid email'; end if;
  if exists(select 1 from auth.users where lower(email) = v_email and id <> e.user_id) then raise exception 'this e-mail is used by another account'; end if;
  update auth.users set email = v_email, email_confirmed_at = coalesce(email_confirmed_at, now()), updated_at = now() where id = e.user_id;
  update auth.identities set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(v_email)) where user_id = e.user_id and provider = 'email';
  return v_email;
end $$;
revoke all on function public.nv_emp_sync_email(text) from public, anon;
grant execute on function public.nv_emp_sync_email(text) to authenticated;
create or replace function public.nv_emp_logins() returns table(id text, has_login boolean) language sql stable security definer set search_path = public as $$
  select e.id, e.user_id is not null from public.nv_employees e where public.nv_can_read() $$;
revoke all on function public.nv_can_users(), public.nv_is_owner(), public.nv_my_role() from public, anon;
grant execute on function public.nv_can_users(), public.nv_is_owner(), public.nv_my_role() to authenticated;
revoke all on function public.nv_is_admin(), public.nv_can_read(), public.nv_my_emp(), public.nv_member(), public.nv_school_open_for_me(text), public.nv_me(),
  public.nv_busy_schools(), public.nv_complete_school(text), public.nv_emp_set_login(text,text), public.nv_emp_logins() from public, anon;
grant execute on function public.nv_is_admin(), public.nv_can_read(), public.nv_my_emp(), public.nv_member(), public.nv_school_open_for_me(text), public.nv_me(),
  public.nv_busy_schools(), public.nv_complete_school(text), public.nv_emp_set_login(text,text), public.nv_emp_logins() to authenticated;

-- =====================================================================
-- NV28 — system Admin (above the owner), permissions per person, subscription (read only after it ends) and limits
-- =====================================================================
alter table public.nv_staff add column if not exists perms jsonb;
alter table public.nv_employees add column if not exists perms jsonb;
-- the account that set Solvix up (the oldest owner) becomes the system Admin when there is none yet
create or replace function public.nv_is_sys() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role = 'sysadmin') $$;
-- default permissions of each role (a person's own perms {key: true|false} override them)
create or replace function public.nv_role_perm(p_role text, p text) returns boolean language sql immutable as $$
  select case p_role
    when 'sysadmin' then true
    when 'owner' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'admin' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'manager' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'coordinator' then p in ('view','edit','delete','catalog','review','export','import')
    when 'reader' then p in ('view','export')
    when 'field' then p in ('collect','edit_sent','finish','gallery','extra')
    else false end $$;
create table if not exists public.nv_subscription(id int primary key default 1 check(id = 1), customer text not null default '', plan text not null default 'trial',
  starts_at timestamptz, ends_at timestamptz, grace_days int not null default 7 check(grace_days between 0 and 90),
  max_schools int, max_field int, max_staff int, max_assets int, notes text not null default '', updated_at timestamptz not null default now(), updated_by text);
insert into public.nv_subscription(id) values (1) on conflict (id) do nothing;
create table if not exists public.nv_sub_log(id bigserial primary key, at timestamptz not null default now(), by text, action text not null, data jsonb not null default '{}');
alter table public.nv_subscription enable row level security; alter table public.nv_sub_log enable row level security;
-- true while the subscription runs (no end date = no limit in time); after the end + grace days everything is read only, except for the system Admin
create or replace function public.nv_sub_ok() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select s.ends_at is null or now() < s.ends_at + make_interval(days => s.grace_days) from public.nv_subscription s where s.id = 1), true) $$;
create or replace function public.nv_perm(p text) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_is_sys() or (exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and coalesce((s.perms->>p)::boolean, public.nv_role_perm(s.role, p)))
     and (p in ('view','export') or public.nv_sub_ok())) $$;
create or replace function public.nv_emp_perm(p text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_employees e where e.user_id = auth.uid() and coalesce((e.perms->>p)::boolean, public.nv_role_perm('field', p))) and public.nv_sub_ok() $$;
-- the older helpers now follow the permissions
create or replace function public.nv_is_admin() returns boolean language sql stable security definer set search_path = public as $$ select public.nv_perm('edit') $$;
create or replace function public.nv_can_users() returns boolean language sql stable security definer set search_path = public as $$ select public.nv_perm('users') $$;
create or replace function public.nv_is_owner() returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_is_sys() or exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role in ('owner','admin')) $$;
-- policies by permission
do $$ declare t text; begin
  foreach t in array array['nv_categories','nv_types','nv_conditions','nv_rooms'] loop
    execute format('drop policy if exists p_%1$s_write on public.%1$s', t);
    execute format('create policy p_%1$s_write on public.%1$s for all using (public.nv_perm(''catalog'')) with check (public.nv_perm(''catalog''))', t);
  end loop;
  foreach t in array array['nv_schools','nv_employees'] loop
    execute format('drop policy if exists p_%1$s_write on public.%1$s', t);
    execute format('drop policy if exists p_%1$s_ins on public.%1$s', t);execute format('drop policy if exists p_%1$s_upd on public.%1$s', t);execute format('drop policy if exists p_%1$s_del on public.%1$s', t);
    execute format('create policy p_%1$s_ins on public.%1$s for insert with check (public.nv_perm(''edit''))', t);
    execute format('create policy p_%1$s_upd on public.%1$s for update using (public.nv_perm(''edit'')) with check (public.nv_perm(''edit''))', t);
    execute format('create policy p_%1$s_del on public.%1$s for delete using (public.nv_perm(''delete''))', t);
  end loop;
end $$;
drop policy if exists p_nv_emp_write on public.nv_employees;
drop policy if exists p_nv_coll_ins on public.nv_collections;
create policy p_nv_coll_ins on public.nv_collections for insert with check (public.nv_perm('edit') or (employee_id = public.nv_my_emp() and public.nv_emp_perm('collect') and public.nv_school_open_for_me(school_id)));
drop policy if exists p_nv_coll_upd on public.nv_collections;
create policy p_nv_coll_upd on public.nv_collections for update using (public.nv_perm('edit') or public.nv_perm('review') or (employee_id = public.nv_my_emp() and public.nv_sub_ok() and (submitted_at is null or public.nv_emp_perm('edit_sent'))))
  with check (public.nv_perm('edit') or public.nv_perm('review') or (employee_id = public.nv_my_emp() and public.nv_sub_ok()));
drop policy if exists p_nv_coll_del on public.nv_collections;
create policy p_nv_coll_del on public.nv_collections for delete using (public.nv_perm('delete') or (employee_id = public.nv_my_emp() and submitted_at is null and public.nv_sub_ok()));
drop policy if exists p_nv_set_write on public.nv_settings;
create policy p_nv_set_write on public.nv_settings for update using (public.nv_perm('settings')) with check (public.nv_perm('settings'));
-- the owner and the others never see the Admin accounts
drop policy if exists p_nv_staff_read on public.nv_staff;
create policy p_nv_staff_read on public.nv_staff for select using ((public.nv_can_users() and (role <> 'sysadmin' or public.nv_is_sys())) or user_id = auth.uid());
-- a reviewer without «edit» may change only the review fields
create or replace function public.nv_review_only_trg() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.nv_perm('review') and not public.nv_perm('edit') and public.nv_my_emp() is null then
    new := jsonb_populate_record(old, jsonb_build_object('review_status', new.review_status, 'review_note', new.review_note, 'reviewed_at', new.reviewed_at, 'reviewed_by', new.reviewed_by, 'updated_at', now()));
  end if;
  return new;
end $$;
drop trigger if exists nv_review_only_t on public.nv_collections;
create trigger nv_review_only_t before update on public.nv_collections for each row execute function public.nv_review_only_trg();
-- limits of the subscription (null = no limit; the system Admin is never limited)
create or replace function public.nv_limit_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare s public.nv_subscription; n int; lim int; what text;
begin
  if public.nv_is_sys() then return new; end if;
  select * into s from public.nv_subscription where id = 1;
  if tg_table_name = 'nv_schools' then lim := s.max_schools; what := 'schools'; select count(*) into n from public.nv_schools;
  elsif tg_table_name = 'nv_employees' then lim := s.max_field; what := 'field supervisors'; select count(*) into n from public.nv_employees;
  elsif tg_table_name = 'nv_staff' then if new.role = 'sysadmin' then return new; end if; lim := s.max_staff; what := 'management accounts';
    select count(*) into n from public.nv_staff where role <> 'sysadmin' and active and user_id <> new.user_id;
  else
    if new.type_id is null or (tg_op = 'UPDATE' and old.type_id is not null) then return new; end if;
    lim := s.max_assets; what := 'assets'; select count(*) into n from public.nv_collections where type_id is not null;
  end if;
  if lim is not null and n >= lim then raise exception 'subscription limit reached: % (%)', what, lim using errcode = 'P0001'; end if;
  return new;
end $$;
drop trigger if exists nv_limit_t on public.nv_schools; create trigger nv_limit_t before insert on public.nv_schools for each row execute function public.nv_limit_trg();
drop trigger if exists nv_limit_t on public.nv_employees; create trigger nv_limit_t before insert on public.nv_employees for each row execute function public.nv_limit_trg();
drop trigger if exists nv_limit_t on public.nv_staff; create trigger nv_limit_t before insert on public.nv_staff for each row execute function public.nv_limit_trg();
drop trigger if exists nv_limit_t on public.nv_collections; create trigger nv_limit_t before insert or update of type_id on public.nv_collections for each row execute function public.nv_limit_trg();
-- subscription: everyone signed in reads its status; only the system Admin changes it (every change is logged)
create or replace function public.nv_sub_get() returns jsonb language sql stable security definer set search_path = public as $$
  select case when public.nv_member() then to_jsonb(s) - 'updated_by' || jsonb_build_object('ok', public.nv_sub_ok(), 'now', now(),
    'usage', jsonb_build_object('schools', (select count(*) from public.nv_schools), 'field', (select count(*) from public.nv_employees),
      'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active), 'assets', (select count(*) from public.nv_collections where type_id is not null)),
    'log', case when public.nv_is_sys() then coalesce((select jsonb_agg(l order by l.at desc) from (select * from public.nv_sub_log order by at desc limit 50) l), '[]') end) end
  from public.nv_subscription s where s.id = 1 $$;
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
    notes = coalesce(p->>'notes', notes), updated_at = now(), updated_by = who where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, coalesce(nullif(p_action,''),'edit'), p);
  return public.nv_sub_get();
end $$;
-- permissions of a person (only the system Admin); null = back to the role's defaults
create or replace function public.nv_staff_perms(p_user uuid, p_perms jsonb) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode = '42501'; end if;
  update public.nv_staff set perms = p_perms where user_id = p_user and role <> 'sysadmin'; if not found then raise exception 'user not found'; end if;
end $$;
create or replace function public.nv_emp_perms(p_emp text, p_perms jsonb) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode = '42501'; end if;
  update public.nv_employees set perms = p_perms where id = p_emp; if not found then raise exception 'employee not found'; end if;
end $$;
-- the list of management accounts with their permissions, for the system Admin
create or replace function public.nv_staff_list() returns setof jsonb language sql stable security definer set search_path = public as $$
  select to_jsonb(s) from public.nv_staff s where public.nv_is_sys() order by s.role = 'sysadmin' desc, s.created_at $$;
-- who am I (NV28): + sys, the effective permissions and the subscription status
create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'role', case when public.nv_perm('edit') or public.nv_perm('catalog') or public.nv_perm('users') or public.nv_perm('settings') or public.nv_perm('review') then 'admin'
                 when public.nv_can_read() then 'reader' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'sys', public.nv_is_sys(),
    'perms', case when public.nv_can_read() then (select coalesce(jsonb_agg(k), '[]') from unnest(array['view','edit','delete','users','settings','catalog','review','export','import','backup']) k where public.nv_perm(k))
                  when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan) from public.nv_subscription s where s.id = 1),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;
revoke all on public.nv_subscription, public.nv_sub_log from anon, authenticated;
revoke all on function public.nv_is_sys(), public.nv_sub_ok(), public.nv_perm(text), public.nv_emp_perm(text), public.nv_sub_get(), public.nv_sub_save(jsonb,text),
  public.nv_staff_perms(uuid,jsonb), public.nv_emp_perms(text,jsonb), public.nv_staff_list() from public, anon;
grant execute on function public.nv_is_sys(), public.nv_sub_ok(), public.nv_perm(text), public.nv_emp_perm(text), public.nv_sub_get(), public.nv_sub_save(jsonb,text),
  public.nv_staff_perms(uuid,jsonb), public.nv_emp_perms(text,jsonb), public.nv_staff_list() to authenticated;

-- =====================================================================
-- NV29 — subscription e-mails: reminders 14 / 7 / 1 days before the end (+ once when it ends) and «طلب تجديد» from the owner.
-- The Edge Function solvix-mail sends them; these functions decide WHO and WHEN. The reminder helpers run only with the
-- service role (inside the Edge Function), never from a page.
-- =====================================================================
create or replace function public.nv_sub_reminder_due() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s public.nv_subscription; d int; st int;
begin
  select * into s from public.nv_subscription where id = 1;
  if s.ends_at is null then return null; end if;
  d := ceil(extract(epoch from (s.ends_at - now())) / 86400)::int;
  st := case when d <= 0 and now() < s.ends_at + make_interval(days => greatest(s.grace_days, 1)) then 0 when d between 1 and 1 then 1 when d between 2 and 7 then 7 when d between 8 and 14 then 14 end;
  if st is null then return null; end if;
  if exists(select 1 from public.nv_sub_log where action = 'reminder' and data->>'stage' = st::text and data->>'ends_at' = s.ends_at::text) then return null; end if;
  return jsonb_build_object('stage', st, 'days', d, 'ends_at', s.ends_at, 'grace_days', s.grace_days, 'customer', s.customer, 'plan', s.plan,
    'to', (select coalesce(jsonb_agg(distinct lower(email)), '[]') from public.nv_staff where active and role in ('owner','admin')),
    'cc', (select coalesce(jsonb_agg(distinct lower(email)), '[]') from public.nv_staff where active and role = 'sysadmin'));
end $$;
create or replace function public.nv_sub_reminder_mark(p_stage int, p_ends_at timestamptz, p_to jsonb) returns void language sql security definer set search_path = public as $$
  insert into public.nv_sub_log(by, action, data) values ('system', 'reminder', jsonb_build_object('stage', p_stage, 'ends_at', p_ends_at::text, 'to', p_to)) $$;
create or replace function public.nv_sys_emails() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(distinct lower(email)), '[]') from public.nv_staff where active and role = 'sysadmin' $$;
revoke all on function public.nv_sub_reminder_due(), public.nv_sub_reminder_mark(int,timestamptz,jsonb), public.nv_sys_emails() from public, anon, authenticated;
do $g$ begin execute 'grant execute on function public.nv_sub_reminder_due(), public.nv_sub_reminder_mark(int,timestamptz,jsonb), public.nv_sys_emails() to service_role'; exception when undefined_object then null; end $g$;
-- the owner (or anyone in the management except the Admin) asks for a renewal: logged, at most once every 12 hours per person
create or replace function public.nv_renew_request(p_note text default '') returns jsonb language plpgsql security definer set search_path = public as $$
declare me public.nv_staff; s public.nv_subscription;
begin
  select * into me from public.nv_staff where user_id = auth.uid() and active;
  if me.user_id is null or me.role = 'sysadmin' then raise exception 'not allowed' using errcode = '42501'; end if;
  if exists(select 1 from public.nv_sub_log where action = 'renew_request' and by = me.email and at > now() - interval '12 hours') then
    raise exception 'a renewal request was already sent in the last 12 hours'; end if;
  select * into s from public.nv_subscription where id = 1;
  insert into public.nv_sub_log(by, action, data) values (me.email, 'renew_request', jsonb_build_object('note', left(coalesce(p_note,''), 1000), 'ends_at', s.ends_at::text));
  return jsonb_build_object('by', me.email, 'name', me.name, 'role', me.role, 'note', left(coalesce(p_note,''), 1000), 'customer', s.customer, 'plan', s.plan, 'ends_at', s.ends_at,
    'ok', public.nv_sub_ok(), 'max_schools', s.max_schools, 'max_field', s.max_field, 'max_staff', s.max_staff, 'max_assets', s.max_assets,
    'usage', jsonb_build_object('schools', (select count(*) from public.nv_schools), 'field', (select count(*) from public.nv_employees),
      'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active), 'assets', (select count(*) from public.nv_collections where type_id is not null)));
end $$;
revoke all on function public.nv_renew_request(text) from public, anon;
grant execute on function public.nv_renew_request(text) to authenticated;

-- =====================================================================
-- NV30 — the same serial number on another asset (a supervisor reads only his own records, so the check runs here)
-- =====================================================================
create or replace function public.nv_serial_dupes(p_serial text, p_id text default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('label', '101' || lpad(c.no::text, 8, '0'), 'school', s.name, 'mine', c.employee_id = public.nv_my_emp()) order by c.no), '[]')
  from (select * from public.nv_collections c0
         where public.nv_member() and length(regexp_replace(upper(coalesce(p_serial,'')), '[^A-Z0-9]', '', 'g')) >= 4 and c0.id is distinct from p_id and c0.type_id is not null
           and regexp_replace(upper(c0.serial), '[^A-Z0-9]', '', 'g') = regexp_replace(upper(p_serial), '[^A-Z0-9]', '', 'g') limit 5) c
  left join public.nv_schools s on s.id = c.school_id $$;
revoke all on function public.nv_serial_dupes(text,text) from public, anon;
grant execute on function public.nv_serial_dupes(text,text) to authenticated;

-- =====================================================================
-- NV32 — the supervisor confirms the label is stuck on the asset, with a photo of it (QR read from the photo: ok / unread)
-- =====================================================================
alter table public.nv_collections add column if not exists label_photo text;
alter table public.nv_collections add column if not exists label_at timestamptz;
alter table public.nv_collections add column if not exists label_by text;
alter table public.nv_collections add column if not exists label_check text;
alter table public.nv_collections add column if not exists label_printed_at timestamptz;
do $c$ begin alter table public.nv_collections add constraint nv_coll_label_chk check (label_check is null or label_check in ('ok','unread')); exception when duplicate_object then null; end $c$;
-- only the label fields changed → not an edit of the asset: no change-log line and the photo review stays as it was
create or replace function public.nv_label_only(o public.nv_collections, n public.nv_collections) returns boolean language sql immutable as $$
  select (to_jsonb(o) - array['label_photo','label_at','label_by','label_check','label_printed_at','updated_at']) = (to_jsonb(n) - array['label_photo','label_at','label_by','label_check','label_printed_at','updated_at']) $$;
create or replace function public.nv_label_confirm(p_id text, p_photo text, p_check text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c public.nv_collections; me text := public.nv_my_emp(); who text;
begin
  select * into c from public.nv_collections where id = p_id;
  if c.id is null then raise exception 'asset not found'; end if;
  if not (public.nv_perm('edit') or (me is not null and c.employee_id = me and public.nv_sub_ok())) then raise exception 'not allowed' using errcode = '42501'; end if;
  if c.submitted_at is null or c.type_id is null then raise exception 'asset not submitted'; end if;
  if coalesce(p_photo,'') = '' then raise exception 'label photo required'; end if;
  who := case when me is not null then 'emp:' || me else coalesce((select email from public.nv_staff where user_id = auth.uid()), 'admin') end;
  update public.nv_collections set label_photo = p_photo, label_at = now(), label_by = who, label_printed_at = coalesce(label_printed_at, now()), label_check = case when p_check = 'ok' then 'ok' else 'unread' end where id = p_id;
  return (select jsonb_build_object('label_at', label_at, 'label_by', label_by, 'label_check', label_check) from public.nv_collections where id = p_id);
end $$;
-- the label was printed (first print time kept); the supervisor's own assets, or anyone with «edit»
create or replace function public.nv_label_printed(p_ids text[]) returns int language plpgsql security definer set search_path = public as $$
declare me text := public.nv_my_emp(); n int;
begin
  if not (public.nv_perm('edit') or (me is not null and public.nv_sub_ok())) then raise exception 'not allowed' using errcode = '42501'; end if;
  update public.nv_collections set label_printed_at = coalesce(label_printed_at, now())
   where id = any(p_ids) and submitted_at is not null and type_id is not null and (public.nv_perm('edit') or employee_id = me);
  get diagnostics n = row_count; return n;
end $$;
revoke all on function public.nv_label_printed(text[]) from public, anon;
grant execute on function public.nv_label_printed(text[]) to authenticated;
revoke all on function public.nv_label_confirm(text,text,text), public.nv_label_only(public.nv_collections, public.nv_collections) from public, anon;
grant execute on function public.nv_label_confirm(text,text,text) to authenticated;

-- photos: private bucket nv-photos, flat names <random key>.jpg; members upload and read, admins delete
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('nv-photos','nv-photos',false,8388608,array['image/jpeg','image/png','image/webp']) on conflict(id) do nothing;
do $do$ begin
  execute $q$drop policy if exists p_nv_obj_read on storage.objects$q$;
  execute $q$drop policy if exists p_nv_obj_insert on storage.objects$q$;
  execute $q$drop policy if exists p_nv_obj_update on storage.objects$q$;
  execute $q$drop policy if exists p_nv_obj_delete on storage.objects$q$;
  execute $q$create policy p_nv_obj_read on storage.objects for select using (bucket_id = 'nv-photos' and public.nv_member())$q$;
  execute $q$create policy p_nv_obj_insert on storage.objects for insert with check (bucket_id = 'nv-photos' and (public.nv_is_admin() or (public.nv_my_emp() is not null and public.nv_sub_ok())))$q$;
  execute $q$create policy p_nv_obj_update on storage.objects for update using (bucket_id = 'nv-photos' and (public.nv_is_admin() or owner = auth.uid()))$q$;
  execute $q$create policy p_nv_obj_delete on storage.objects for delete using (bucket_id = 'nv-photos' and public.nv_is_admin())$q$;
exception when insufficient_privilege then
  raise notice 'nv-photos: لم تُحدَّث سياسات التخزين (لا صلاحية على storage.objects) — أضفها من Storage ← Policies إن لزم';
end $do$;

-- done. Next: open Solvix → #admin, sign in with the first account, then Dashboard → «Load the built-in lists».



-- NV34 bundled migration
-- NV34. Apply AFTER the existing solvix_setup.sql on an existing installation.
-- On new installations this migration is already appended to solvix_setup.sql.
begin;

-- Only trusted database operators provision the initial system administrator.
drop trigger if exists nv_first_admin_t on auth.users;

-- A data editor must never rebind an authentication identity or grant permissions.
revoke insert, update on public.nv_employees from authenticated;
grant insert(id,number,name,email,created_at), update(number,name,email) on public.nv_employees to authenticated;

-- Anonymous clients receive only the branding, never the settings document.
revoke select on public.nv_settings from anon;
revoke update on public.nv_settings from authenticated;
drop policy if exists p_nv_set_read on public.nv_settings;
create policy p_nv_set_read on public.nv_settings for select to authenticated using(public.nv_can_read());
create or replace function public.nv_public_settings() returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('schema_version',34,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo')) from public.nv_settings where id=1
$$;
create or replace function public.nv_client_settings() returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('data',case when public.nv_can_read() then data else data-'admin_email' end)
  from public.nv_settings where id=1 and public.nv_member()
$$;
revoke all on function public.nv_public_settings(), public.nv_client_settings() from public,anon;
grant execute on function public.nv_public_settings() to anon,authenticated;
grant execute on function public.nv_client_settings() to authenticated;

-- Compare the previous snapshot while holding a row lock. Invoker privileges and
-- RLS still govern every SELECT, UPDATE and DELETE; never use SECURITY DEFINER here.
create or replace function public.nv_sync_mutate(p_table text,p_id text,p_expected jsonb,p_patch jsonb,p_delete boolean default false)
returns jsonb language plpgsql security invoker set search_path=public as $$
declare cur jsonb; expected_typed jsonb; k text; assignments text; affected int;
begin
  if p_table not in ('nv_categories','nv_conditions','nv_rooms','nv_types','nv_employees','nv_schools','nv_collections')
     or p_table is null then raise exception 'invalid table'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_patch) is distinct from 'object'
     or p_expected->>'id' is distinct from p_id then raise exception 'invalid snapshot'; end if;
  execute format('select to_jsonb(t) from public.%I t where id=$1 for update',p_table) into cur using p_id;
  if cur is null then raise exception 'SOLVIX_CONFLICT:%:%',p_table,p_id; end if;
  execute format('select to_jsonb(jsonb_populate_record(null::public.%I,$1))',p_table) into expected_typed using p_expected;
  for k in select jsonb_object_keys(p_expected) loop
    if not cur ? k then raise exception 'unknown snapshot column: %',k; end if;
    if cur->k is distinct from expected_typed->k then raise exception 'SOLVIX_CONFLICT:%:%',p_table,p_id; end if;
  end loop;
  if p_delete then
    execute format('delete from public.%I where id=$1',p_table) using p_id;
  else
    for k in select jsonb_object_keys(p_patch) loop
      if not cur ? k or k in ('id','no','user_id','perms','created_at','updated_at','assigned_employee_id') then
        raise exception 'protected or unknown column: %',k using errcode='42501';
      end if;
    end loop;
    select string_agg(format('%I = v.%I',x,x),',') into assignments from jsonb_object_keys(p_patch) x;
    if assignments is null then return cur; end if;
    execute format('update public.%I t set %s from jsonb_populate_record(null::public.%I,$2) v where t.id=$1',p_table,assignments,p_table)
      using p_id,p_patch;
  end if;
  get diagnostics affected=row_count;
  if affected<>1 then raise exception 'mutation not permitted' using errcode='42501'; end if;
  return jsonb_build_object('ok',true);
end $$;
revoke all on function public.nv_sync_mutate(text,text,jsonb,jsonb,boolean) from public,anon;
grant execute on function public.nv_sync_mutate(text,text,jsonb,jsonb,boolean) to authenticated;

create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl')) then raise exception 'unknown setting'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl');
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- Rate limit costly mail sends in the database so parallel Edge invocations share it.
create table if not exists public.nv_mail_rate(actor uuid not null,kind text not null,scope text not null,last_at timestamptz not null,
 primary key(actor,kind,scope));
alter table public.nv_mail_rate enable row level security;
revoke all on public.nv_mail_rate from public,anon,authenticated;
create or replace function public.nv_mail_claim(p_kind text,p_school text default '') returns boolean
language plpgsql security definer set search_path=public as $$
declare n int; scope_key text:=coalesce(p_school,'');
begin
 if p_kind='test' then
   if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
 elsif p_kind='school' then
   if not exists(select 1 from public.nv_schools s where s.id=scope_key and s.completed_at is not null and
     (public.nv_can_read() or (public.nv_my_emp() is not null and s.completed_by=public.nv_my_emp()))) then
     raise exception 'not allowed' using errcode='42501';
   end if;
 else raise exception 'invalid mail kind'; end if;
 insert into public.nv_mail_rate(actor,kind,scope,last_at) values(auth.uid(),p_kind,scope_key,now())
 on conflict(actor,kind,scope) do update set last_at=excluded.last_at where nv_mail_rate.last_at<now()-interval '10 minutes';
 get diagnostics n=row_count;
 return n=1;
end $$;
revoke all on function public.nv_mail_claim(text,text) from public,anon;
grant execute on function public.nv_mail_claim(text,text) to authenticated;

create or replace function public.nv_school_report_totals(p_school text) returns jsonb
language sql stable security invoker set search_path=public as $$
 select jsonb_build_object('count',count(*),'qty',coalesce(sum(quantity),0)) from public.nv_collections
 where school_id=p_school and submitted_at is not null and type_id is not null
$$;
revoke all on function public.nv_school_report_totals(text) from public,anon;
grant execute on function public.nv_school_report_totals(text) to authenticated;

-- Serialize collection writes against the school row, including school changes.
create or replace function public.nv_school_guard() returns trigger
language plpgsql security definer set search_path=public as $$
declare s public.nv_schools; me text:=public.nv_my_emp();
begin
  if public.nv_perm('edit') or me is null then return new; end if;
  if tg_op='UPDATE' and new.school_id is not distinct from old.school_id then return new; end if;
  select * into s from public.nv_schools where id=new.school_id for update;
  if s.id is null or s.status<>'active' or s.completed_at is not null then raise exception 'school is not open'; end if;
  if exists(select 1 from public.nv_collections where school_id=new.school_id and employee_id<>me) then raise exception 'school assigned to another supervisor'; end if;
  return new;
end $$;
drop trigger if exists nv_school_guard_t on public.nv_collections;
create trigger nv_school_guard_t before insert or update of school_id on public.nv_collections for each row execute function public.nv_school_guard();

-- Preserve inventory instead of cascading it away when a parent is deleted.
alter table public.nv_collections drop constraint if exists nv_collections_employee_id_fkey;
alter table public.nv_collections add constraint nv_collections_employee_id_fkey foreign key(employee_id) references public.nv_employees(id) on delete restrict;
alter table public.nv_collections drop constraint if exists nv_collections_school_id_fkey;
alter table public.nv_collections add constraint nv_collections_school_id_fkey foreign key(school_id) references public.nv_schools(id) on delete restrict;

-- Full audit of data mutations, including deletes and the actual actor identity.
create table if not exists public.nv_audit(id bigint generated always as identity primary key,at timestamptz not null default now(),
 actor uuid,table_name text not null,operation text not null,row_id text,old_data jsonb,new_data jsonb);
alter table public.nv_audit enable row level security;
revoke all on public.nv_audit from public,anon,authenticated;
grant select on public.nv_audit to authenticated;
drop policy if exists nv_audit_read on public.nv_audit;
create policy nv_audit_read on public.nv_audit for select to authenticated using(public.nv_can_read());
create or replace function public.nv_audit_write() returns trigger language plpgsql security definer set search_path=public as $$
declare o jsonb; n jsonb;
begin
  if tg_op<>'INSERT' then o:=to_jsonb(old); end if;
  if tg_op<>'DELETE' then n:=to_jsonb(new); end if;
  insert into public.nv_audit(actor,table_name,operation,row_id,old_data,new_data)
    values(auth.uid(),tg_table_name,tg_op,coalesce(n->>'id',o->>'id',n->>'user_id',o->>'user_id'),o,n);
  return null;
end $$;
do $$ declare t text; begin
  foreach t in array array['nv_collections','nv_schools','nv_employees','nv_staff','nv_settings'] loop
    execute format('drop trigger if exists nv_audit_t on public.%I',t);
    execute format('create trigger nv_audit_t after insert or update or delete on public.%I for each row execute function public.nv_audit_write()',t);
  end loop;
end $$;

-- Published labels retain a stable database identity.
alter table public.nv_collections alter column no set generated always;
do $$ begin
 if exists(select 1 from public.nv_collections group by no having count(*)>1) then
  raise exception 'NV34: duplicate asset numbers found; reconcile historical labels before migrating';
 end if;
end $$;
create unique index if not exists nv_collections_no_unique on public.nv_collections(no);
create or replace function public.nv_protect_asset_no() returns trigger language plpgsql set search_path=public as $$
begin
 if new.no is distinct from old.no then raise exception 'asset number is immutable'; end if;
 return new;
end $$;

do $$ begin
 if not exists(select 1 from pg_constraint where conname='nv_school_coordinates_v34' and conrelid='public.nv_schools'::regclass) then
  alter table public.nv_schools add constraint nv_school_coordinates_v34 check((lat is null or lat between -90 and 90) and (lng is null or lng between -180 and 180)) not valid;
 end if;
end $$;
drop trigger if exists nv_asset_no_t on public.nv_collections;
create trigger nv_asset_no_t before update of no on public.nv_collections for each row execute function public.nv_protect_asset_no();
-- NOT VALID enforces new writes without rejecting a migration because of legacy data.
do $$ begin
 if not exists(select 1 from pg_constraint where conname='nv_asset_values_v34' and conrelid='public.nv_collections'::regclass) then
  alter table public.nv_collections add constraint nv_asset_values_v34 check((price is null or price>=0) and (lat is null or lat between -90 and 90) and (lng is null or lng between -180 and 180)) not valid;
 end if;
end $$;

create or replace function public.nv_photo_read(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select public.nv_member() and exists(select 1 from public.nv_collections c where
   (public.nv_can_read() or c.employee_id=public.nv_my_emp()) and
   p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg']||
     array(select x||'.jpg' from unnest(c.extra_images) x)))
$$;
revoke all on function public.nv_photo_read(text) from public,anon;
grant execute on function public.nv_photo_read(text) to authenticated;
-- Fail closed if the operator cannot change storage policies: do not mask errors.
update storage.buckets set public=false where id='nv-photos';
drop policy if exists p_nv_obj_read on storage.objects;
drop policy if exists p_nv_obj_insert on storage.objects;
drop policy if exists p_nv_obj_update on storage.objects;
drop policy if exists p_nv_obj_delete on storage.objects;
create policy p_nv_obj_read on storage.objects for select to authenticated using(bucket_id='nv-photos' and
 (public.nv_photo_read(name) or (owner=auth.uid() and public.nv_member())));
create policy p_nv_obj_insert on storage.objects for insert to authenticated with check(bucket_id='nv-photos' and
 (public.nv_perm('edit') or public.nv_emp_perm('collect')));
create policy p_nv_obj_update on storage.objects for update to authenticated using(bucket_id='nv-photos' and
 (public.nv_perm('edit') or (owner=auth.uid() and public.nv_emp_perm('collect')))) with check(bucket_id='nv-photos' and
 (public.nv_perm('edit') or (owner=auth.uid() and public.nv_emp_perm('collect'))));
create policy p_nv_obj_delete on storage.objects for delete to authenticated using(bucket_id='nv-photos' and public.nv_perm('delete'));
notify pgrst,'reload schema';
commit;




-- NV35 bundled migration
-- Apply after NV34. A separate Supabase project is used for each client.
begin;
alter table public.nv_employees add column if not exists archived boolean not null default false;
alter table public.nv_employees add column if not exists deleted_at timestamptz;
alter table public.nv_employees add column if not exists previous_number text;
alter table public.nv_subscription add column if not exists contact_email text;
alter table public.nv_subscription add column if not exists contact_name text;
alter table public.nv_subscription add column if not exists mail_cc text[] not null default '{}';
alter table public.nv_subscription add column if not exists portal_url text;
alter table public.nv_subscription add column if not exists provider_email text;

create table if not exists public.nv_clients(
 id uuid primary key default gen_random_uuid(),name text not null,contact_name text not null,email text not null,cc text[] not null default '{}',
 project_url text not null unique,publishable_key text not null,credential_cipher jsonb not null,portal_url text not null,
 plan text not null default 'yearly',starts_at timestamptz,ends_at timestamptz,grace_days int not null default 7 check(grace_days between 0 and 90),
 max_schools int check(max_schools>=0),max_field int check(max_field>=0),max_staff int check(max_staff>=0),max_assets int check(max_assets>=0),
 status text not null default 'provisioning',mail_status text not null default 'pending',remote_user_id uuid,last_error text,
 provisioned_at timestamptz,busy_until timestamptz,lock_token uuid,last_reminder_check timestamptz,reminder_error text,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now());
alter table public.nv_clients enable row level security;
revoke all on public.nv_clients from public,anon,authenticated;
grant all on public.nv_clients to service_role;
grant insert on public.nv_audit to service_role;
grant usage,select on sequence public.nv_audit_id_seq to service_role;
create or replace function public.nv_client_lock(p_id uuid,p_token uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_clients;
begin
 update public.nv_clients set busy_until=now()+interval '10 minutes',lock_token=p_token
 where id=p_id and (busy_until is null or busy_until<now()) returning * into c;
 return case when c.id is not null then to_jsonb(c) end;
end $$;
revoke all on function public.nv_client_lock(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nv_client_lock(uuid,uuid) to service_role;
create or replace function public.nv_clients_list() returns setof jsonb
language plpgsql stable security definer set search_path=public as $$
begin
 if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501';end if;
 return query select to_jsonb(c)-array['credential_cipher','lock_token'] from public.nv_clients c order by c.created_at desc;
end $$;
revoke all on function public.nv_clients_list() from public,anon;
grant execute on function public.nv_clients_list() to authenticated;

create or replace function public.nv_all_users() returns setof jsonb
language plpgsql stable security definer set search_path=public,auth as $$
begin
 if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501';end if;
 return query select jsonb_build_object('id',u.id,'email',u.email,'name',coalesce(s.name,e.name,u.raw_user_meta_data->>'full_name',''),
  'role',coalesce(s.role,case when e.id is not null then 'field' else 'unassigned' end),'created_at',u.created_at)
 from auth.users u left join public.nv_staff s on s.user_id=u.id left join public.nv_employees e on e.user_id=u.id order by u.created_at;
end $$;
revoke all on function public.nv_all_users() from public,anon;
grant execute on function public.nv_all_users() to authenticated;

-- Removes the AUTH account for every role, including self and the last sysadmin.
-- Historical asset rows retain an archived employee reference, never a working login.
create or replace function public.nv_delete_user(p_user uuid default null,p_emp text default null) returns jsonb
language plpgsql security definer set search_path=public,auth as $$
declare target uuid:=p_user; e public.nv_employees; actor uuid:=auth.uid(); deleted_email text;
begin
 if not coalesce(public.nv_is_sys() or auth.role()='service_role',false) then raise exception 'only the system administrator' using errcode='42501';end if;
 if p_emp is not null then
  select * into e from public.nv_employees where id=p_emp for update;
  if e.id is null then raise exception 'user not found';end if;
  if target is not null and target is distinct from e.user_id then raise exception 'identity mismatch';end if;
  target:=e.user_id;
 end if;
 if target is null and p_emp is null then raise exception 'user required';end if;
 select email into deleted_email from auth.users where id=target;
 if target is not null and deleted_email is null then raise exception 'user not found';end if;
 update public.nv_employees set user_id=null,email=null,archived=true,deleted_at=now(),name='مستخدم محذوف',
  previous_number=number,number='deleted-'||gen_random_uuid()::text
  where (target is not null and user_id=target) or (p_emp is not null and id=p_emp);
 insert into public.nv_audit(actor,table_name,operation,row_id,old_data,new_data)
  values(actor,'auth.users','DELETE_ACCOUNT',coalesce(target::text,p_emp),jsonb_build_object('email',deleted_email),'{}');
 -- Standard Supabase Auth cascades invalidate identities and refresh sessions.
 if target is not null then delete from auth.users where id=target;end if;
 return jsonb_build_object('ok',true,'self',target=actor,'user_id',target,'employee_id',p_emp);
end $$;
revoke all on function public.nv_delete_user(uuid,text) from public,anon;
grant execute on function public.nv_delete_user(uuid,text) to authenticated,service_role;

-- Exclude archived historical references from subscription usage.
create or replace function public.nv_sub_get() returns jsonb language sql stable security definer set search_path=public as $$
 select case when public.nv_member() then to_jsonb(s)-'updated_by'||jsonb_build_object('ok',public.nv_sub_ok(),'now',now(),
 'usage',jsonb_build_object('schools',(select count(*) from public.nv_schools),'field',(select count(*) from public.nv_employees where not archived),
 'staff',(select count(*) from public.nv_staff where role<>'sysadmin' and active),'assets',(select count(*) from public.nv_collections where type_id is not null)),
 'log',case when public.nv_is_sys() then coalesce((select jsonb_agg(l order by l.at desc) from (select * from public.nv_sub_log order by at desc limit 50) l),'[]') end) end
 from public.nv_subscription s where id=1
$$;

-- Used on either the provider or an isolated client backend.
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',35,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo')) from public.nv_settings where id=1
$$;

-- Central and per-client schedulers share the same reminder claim and delivery log.
create table if not exists public.nv_reminder_claims(key text primary key,until_at timestamptz not null);
alter table public.nv_reminder_claims enable row level security;
revoke all on public.nv_reminder_claims from public,anon,authenticated;
create or replace function public.nv_sub_reminder_claim(p_stage int,p_ends_at timestamptz) returns boolean
language plpgsql security definer set search_path=public as $$
declare n int;
begin
 insert into public.nv_reminder_claims(key,until_at) values(p_ends_at::text||':'||p_stage::text,now()+interval '10 minutes')
 on conflict(key) do update set until_at=excluded.until_at where nv_reminder_claims.until_at<now();
 get diagnostics n=row_count;return n=1;
end $$;
revoke all on function public.nv_sub_reminder_claim(int,timestamptz) from public,anon,authenticated;
grant execute on function public.nv_sub_reminder_claim(int,timestamptz) to service_role;

create or replace function public.nv_sub_reminder_due() returns jsonb language plpgsql stable security definer set search_path=public as $$
declare s public.nv_subscription; d int; st int; recipients jsonb; copies jsonb;
begin
 select * into s from public.nv_subscription where id=1;
 if s.ends_at is null then return null;end if;
 d:=ceil(extract(epoch from (s.ends_at-now()))/86400)::int;
 st:=case when d<=0 and now()<s.ends_at+make_interval(days=>greatest(s.grace_days,1)) then 0 when d=1 then 1 when d between 2 and 7 then 7 when d between 8 and 14 then 14 end;
 if st is null or exists(select 1 from public.nv_sub_log where action='reminder' and data->>'stage'=st::text and (data->>'ends_at')::timestamptz=s.ends_at) then return null;end if;
 select coalesce(jsonb_agg(distinct email),'[]') into recipients from (
  select email from public.nv_staff where active and role in ('owner','admin') union select s.contact_email
 ) x where email is not null and email<>'';
 select coalesce(jsonb_agg(distinct email),'[]') into copies from (
  select email from public.nv_staff where active and role='sysadmin' union select unnest(s.mail_cc) union select s.provider_email
 ) x where email is not null and email<>'';
 return jsonb_build_object('stage',st,'days',d,'ends_at',s.ends_at,'grace_days',s.grace_days,'customer',s.customer,'to',recipients,'cc',copies,'portal_url',s.portal_url);
end $$;
revoke all on function public.nv_sub_reminder_due() from public,anon,authenticated;
grant execute on function public.nv_sub_reminder_due() to service_role;
create or replace function public.nv_sys_emails() returns jsonb language sql stable security definer set search_path=public as $$
 select coalesce(jsonb_agg(distinct email),'[]') from (
  select email from public.nv_staff where active and role='sysadmin'
  union select provider_email from public.nv_subscription where id=1
 ) x where email is not null and email<>''
$$;
revoke all on function public.nv_sys_emails() from public,anon,authenticated;
grant execute on function public.nv_sys_emails() to service_role;
create or replace function public.nv_emp_set_login(p_emp text, p_password text) returns text
language plpgsql security definer set search_path = public, extensions, auth as $$
declare e public.nv_employees; v_email text; v_id uuid;
begin
  if not public.nv_is_admin() then raise exception 'not allowed' using errcode = '42501'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  select * into e from public.nv_employees where id = p_emp;
  if e.id is null or e.archived then raise exception 'employee not found'; end if;
  if coalesce(trim(e.email),'') <> '' then
    v_email := lower(trim(e.email));
    if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'invalid email'; end if;
    if exists(select 1 from public.nv_staff s join auth.users u on u.id = s.user_id where lower(u.email) = v_email) then raise exception 'this e-mail belongs to a management account'; end if;
    -- the supervisor already has a sign-in (old nv<number>@novaro.local or another e-mail): move it to the new e-mail, same account
    if e.user_id is not null and not exists(select 1 from auth.users where lower(email) = v_email) then
      update auth.users set email = v_email, email_confirmed_at = coalesce(email_confirmed_at, now()), updated_at = now() where id = e.user_id;
      update auth.identities set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(v_email)) where user_id = e.user_id and provider = 'email';
    end if;
  else
    v_email := 'nv' || lower(regexp_replace(e.number, '[^A-Za-z0-9]', '', 'g')) || '@novaro.local';
  end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_employees x where x.user_id = v_id and x.id <> e.id) then raise exception 'this e-mail is used by another field supervisor'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', e.name, 'novaro', true), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  update public.nv_employees set user_id = v_id where id = p_emp;
  return v_email;
end $$;
create or replace function public.nv_limit_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare s public.nv_subscription; n int; lim int; what text;
begin
  if public.nv_is_sys() then return new; end if;
  select * into s from public.nv_subscription where id = 1 for update;
  if tg_table_name = 'nv_schools' then lim := s.max_schools; what := 'schools'; select count(*) into n from public.nv_schools;
  elsif tg_table_name = 'nv_employees' then lim := s.max_field; what := 'field supervisors'; select count(*) into n from public.nv_employees where not archived;
  elsif tg_table_name = 'nv_staff' then if new.role = 'sysadmin' then return new; end if; lim := s.max_staff; what := 'management accounts';
    select count(*) into n from public.nv_staff where role <> 'sysadmin' and active and user_id <> new.user_id;
  else
    if new.type_id is null or (tg_op = 'UPDATE' and old.type_id is not null) then return new; end if;
    lim := s.max_assets; what := 'assets'; select count(*) into n from public.nv_collections where type_id is not null;
  end if;
  if lim is not null and n >= lim then raise exception 'subscription limit reached: % (%)', what, lim using errcode = 'P0001'; end if;
  return new;
end $$;
notify pgrst,'reload schema';
commit;

-- NV36 bundled migration
-- Apply after NV35 in the provider and every independent client project.
begin;
create table if not exists public.nv_approval_paths(
 id uuid primary key default gen_random_uuid(),version bigint generated always as identity unique,name text not null,
 stages jsonb not null,requirements jsonb not null default '{"photos":false,"serial":false,"review":false}',active boolean not null default false,
 created_at timestamptz not null default now(),created_by uuid);
create unique index if not exists nv_approval_one_active on public.nv_approval_paths(active) where active;
insert into public.nv_approval_paths(name,stages,active)
 select 'الاعتماد الافتراضي','[{"id":"review","name":"اعتماد الجرد","roles":["owner","manager","coordinator","sysadmin"],"users":[]}]',true
 where not exists(select 1 from public.nv_approval_paths where active);
create table if not exists public.nv_approval_runs(
 asset_id text primary key references public.nv_collections(id) on delete cascade,path_id uuid not null references public.nv_approval_paths(id),
 stage_index int not null default 0 check(stage_index>=0),status text not null default 'pending' check(status in('pending','returned','approved')),
 revision bigint not null default 1,last_note text not null default '',updated_at timestamptz not null default now());
create index if not exists nv_approval_queue on public.nv_approval_runs(status,path_id,stage_index);
create table if not exists public.nv_approval_events(
 id bigint generated always as identity primary key,asset_id text not null,at timestamptz not null default now(),actor uuid,actor_label text,
 action text not null,path_id uuid,stage_index int,note text not null default '',revision bigint not null,request_id uuid unique);
create index if not exists nv_approval_history on public.nv_approval_events(asset_id,id desc);
alter table public.nv_approval_paths enable row level security;
alter table public.nv_approval_runs enable row level security;
alter table public.nv_approval_events enable row level security;
revoke all on public.nv_approval_paths,public.nv_approval_runs,public.nv_approval_events from public,anon,authenticated;
grant select on public.nv_approval_paths,public.nv_approval_runs,public.nv_approval_events to authenticated;
grant all on public.nv_approval_paths,public.nv_approval_runs,public.nv_approval_events to service_role;
grant usage,select on sequence public.nv_approval_paths_version_seq,public.nv_approval_events_id_seq to service_role;
drop policy if exists approval_paths_read on public.nv_approval_paths;
create policy approval_paths_read on public.nv_approval_paths for select to authenticated using(public.nv_member());
drop policy if exists approval_runs_read on public.nv_approval_runs;
create policy approval_runs_read on public.nv_approval_runs for select to authenticated using(exists(
 select 1 from public.nv_collections c where c.id=asset_id and (public.nv_can_read() or c.employee_id=public.nv_my_emp())));
drop policy if exists approval_events_read on public.nv_approval_events;
create policy approval_events_read on public.nv_approval_events for select to authenticated using(public.nv_can_read() or exists(
 select 1 from public.nv_collections c where c.id=asset_id and c.employee_id=public.nv_my_emp()));

create or replace function public.nv_approval_stage_allowed(p_stage jsonb) returns boolean
language sql stable security definer set search_path=public as $$
 select public.nv_perm('review') and (public.nv_is_sys() or
  coalesce(p_stage->'users','[]') ? auth.uid()::text or coalesce(p_stage->'roles','[]') ? public.nv_my_role())
$$;
revoke all on function public.nv_approval_stage_allowed(jsonb) from public,anon;
grant execute on function public.nv_approval_stage_allowed(jsonb) to authenticated;

-- Runs are managed only by the server. Asset edits restart their existing route;
-- photo-review and label metadata are independent and do not restart it.
create or replace function public.nv_approval_track() returns trigger
language plpgsql security definer set search_path=public as $$
declare r public.nv_approval_runs; pid uuid; ignored text[]:=array['updated_at','review_status','review_note','reviewed_at','reviewed_by',
 'label_photo','label_at','label_by','label_check','label_printed_at','no'];
begin
 if new.submitted_at is null or new.type_id is null then
  if tg_op='UPDATE' and exists(select 1 from public.nv_approval_runs where asset_id=new.id) then
   raise exception 'submitted inventory cannot be reverted to a draft; return it for correction';
  end if;
  return null;
 end if;
 select * into r from public.nv_approval_runs where asset_id=new.id for update;
 if r.asset_id is null then
  select id into pid from public.nv_approval_paths where active;
  insert into public.nv_approval_runs(asset_id,path_id) values(new.id,pid) returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'submitted',pid,0,r.revision);
 elsif tg_op='UPDATE' and ((to_jsonb(old)-ignored) is distinct from (to_jsonb(new)-ignored) or (old.review_status='ok' and new.review_status is distinct from 'ok' and exists(select 1 from public.nv_approval_paths where id=r.path_id and coalesce((requirements->>'review')::boolean,false)))) then
  update public.nv_approval_runs set status='pending',stage_index=0,revision=revision+1,last_note='',updated_at=now() where asset_id=new.id returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'data_changed',r.path_id,0,'تغيرت بيانات الأصل؛ أعيد الاعتماد من المرحلة الأولى',r.revision);
 end if;
 return null;
end $$;
drop trigger if exists nv_approval_track_t on public.nv_collections;
create trigger nv_approval_track_t after insert or update on public.nv_collections for each row execute function public.nv_approval_track();
insert into public.nv_approval_runs(asset_id,path_id)
 select c.id,p.id from public.nv_collections c cross join public.nv_approval_paths p
 where c.submitted_at is not null and c.type_id is not null and p.active on conflict(asset_id) do nothing;
insert into public.nv_approval_events(asset_id,actor_label,action,path_id,stage_index,note,revision)
 select r.asset_id,'النظام','migration',r.path_id,0,'أدرج الجرد السابق في مسار الاعتماد دون تغيير مراجعة صوره',r.revision
 from public.nv_approval_runs r where not exists(select 1 from public.nv_approval_events e where e.asset_id=r.asset_id);

create or replace function public.nv_approval_path_save(p_name text,p_stages jsonb,p_requirements jsonb,p_migrate boolean default false,p_reason text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare s jsonb; x text; p public.nv_approval_paths; r public.nv_approval_runs; c record; count_moved int:=0;
begin
 if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501';end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 120 or jsonb_typeof(p_stages) is distinct from 'array' then raise exception 'invalid approval path';end if;
 if jsonb_array_length(p_stages) not between 1 and 8 then raise exception 'approval path needs 1 to 8 stages';end if;
 if jsonb_typeof(p_requirements) is distinct from 'object' or exists(select 1 from jsonb_each(p_requirements) e where e.key not in('photos','serial','review') or jsonb_typeof(e.value)<>'boolean') then raise exception 'invalid approval requirements';end if;
 for s in select * from jsonb_array_elements(p_stages) loop
  if jsonb_typeof(s) is distinct from 'object' or length(trim(coalesce(s->>'name',''))) not between 1 and 120 or length(coalesce(s->>'id','')) not between 1 and 80 then raise exception 'invalid stage';end if;
  if jsonb_typeof(s->'roles') is distinct from 'array' or jsonb_typeof(s->'users') is distinct from 'array' then raise exception 'invalid stage assignees';end if;
  if jsonb_array_length(s->'roles')+jsonb_array_length(s->'users')=0 then raise exception 'stage requires an assignee';end if;
  for x in select jsonb_array_elements_text(s->'roles') loop
   if x not in('sysadmin','owner','manager','coordinator','reader') then raise exception 'invalid stage role';end if;
  end loop;
  for x in select jsonb_array_elements_text(s->'users') loop
   if not exists(select 1 from public.nv_staff where user_id::text=x and active) then raise exception 'stage user is not active';end if;
  end loop;
  if not exists(select 1 from public.nv_staff u where u.active and
   (u.role='sysadmin' or coalesce((u.perms->>'review')::boolean,public.nv_role_perm(u.role,'review'))) and
   ((s->'roles') ? u.role or (s->'users') ? u.user_id::text)) then raise exception 'stage has no active reviewer';end if;
 end loop;
 if (select count(distinct value->>'id') from jsonb_array_elements(p_stages))<>jsonb_array_length(p_stages) then raise exception 'duplicate stage identifiers';end if;
 if p_migrate and length(trim(coalesce(p_reason,''))) not between 1 and 2000 then raise exception 'reason required for rerouting existing inventory';end if;
 -- Every path editor locks the same row. Existing asset runs retain immutable path versions.
 perform 1 from public.nv_settings where id=1 for update;
 update public.nv_approval_paths set active=false where active;
 insert into public.nv_approval_paths(name,stages,requirements,active,created_by)
 values(trim(p_name),p_stages,p_requirements,true,auth.uid()) returning * into p;
 if p_migrate then
  -- Use the same asset -> run lock order as edit and decision operations.
  for c in select a.id from public.nv_collections a join public.nv_approval_runs w on w.asset_id=a.id where w.status<>'approved' order by a.id loop
   perform 1 from public.nv_collections where id=c.id for update;
   select * into r from public.nv_approval_runs where asset_id=c.id for update;
   if r.asset_id is not null and r.status<>'approved' then
    update public.nv_approval_runs set path_id=p.id,stage_index=0,status='pending',last_note=trim(p_reason),revision=revision+1,updated_at=now() where asset_id=c.id returning * into r;
    insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
    values(r.asset_id,auth.uid(),coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin'),'rerouted',p.id,0,trim(p_reason),r.revision);
    count_moved:=count_moved+1;
   end if;
  end loop;
 end if;
 insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PATH_CREATED',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',count_moved));
 return to_jsonb(p)||jsonb_build_object('migrated',count_moved);
end $$;
revoke all on function public.nv_approval_path_save(text,jsonb,jsonb,boolean,text) from public,anon;
grant execute on function public.nv_approval_path_save(text,jsonb,jsonb,boolean,text) to authenticated;

create or replace function public.nv_approval_act(p_asset text,p_revision bigint,p_action text,p_note text default '',p_request uuid default gen_random_uuid())
returns jsonb language plpgsql security definer set search_path=public as $$
declare c public.nv_collections; r public.nv_approval_runs; p public.nv_approval_paths; who text; final_stage boolean;
begin
 if not public.nv_perm('review') then raise exception 'review permission required' using errcode='42501';end if;
 select * into c from public.nv_collections where id=p_asset for update;
 if c.id is null then raise exception 'asset not found';end if;
 select * into r from public.nv_approval_runs where asset_id=p_asset for update;
 if r.asset_id is null then raise exception 'inventory has not been submitted';end if;
 if exists(select 1 from public.nv_approval_events where request_id=p_request and asset_id=p_asset and actor=auth.uid()) then return to_jsonb(r);end if;
 if r.revision is distinct from p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest approval state';end if;
 select * into p from public.nv_approval_paths where id=r.path_id;
 if r.status<>'pending' then raise exception 'inventory is not waiting for approval';end if;
 if not coalesce(public.nv_approval_stage_allowed(p.stages->r.stage_index),false) then raise exception 'this stage is assigned to another approver' using errcode='42501';end if;
 if p_action not in('approve','return') or p_action is null then raise exception 'invalid approval action';end if;
 if length(coalesce(p_note,''))>2000 or (p_action='return' and length(trim(coalesce(p_note,'')))=0) then raise exception 'return reason is required (maximum 2000 characters)';end if;
 final_stage:=r.stage_index+1>=jsonb_array_length(p.stages);
 if p_action='approve' and final_stage then
  if coalesce((p.requirements->>'photos')::boolean,false) and (not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=c.asset_image||'.jpg')) then raise exception 'required asset photos are missing';end if;
  if coalesce((p.requirements->>'serial')::boolean,false) and lower(trim(coalesce(c.serial,''))) in('','n/a','na','none','unknown','غير متوفر','لا يوجد','بدون') then raise exception 'serial number required';end if;
  if coalesce((p.requirements->>'review')::boolean,false) and c.review_status is distinct from 'ok' then raise exception 'photo review must be completed';end if;
 end if;
 who:=coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin');
 insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision,request_id)
 values(p_asset,auth.uid(),who,p_action,r.path_id,r.stage_index,trim(coalesce(p_note,'')),r.revision+1,p_request);
 update public.nv_approval_runs set
  status=case when p_action='return' then 'returned' when final_stage then 'approved' else 'pending' end,
  stage_index=case when p_action='approve' and not final_stage then stage_index+1 else stage_index end,
  last_note=trim(coalesce(p_note,'')),revision=revision+1,updated_at=now() where asset_id=p_asset returning * into r;
 return to_jsonb(r);
end $$;
revoke all on function public.nv_approval_act(text,bigint,text,text,uuid) from public,anon;
grant execute on function public.nv_approval_act(text,bigint,text,text,uuid) to authenticated;

create or replace function public.nv_approval_reroute(p_asset text,p_path uuid,p_revision bigint,p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_approval_runs;
begin
 if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501';end if;
 if length(trim(coalesce(p_reason,''))) not between 1 and 2000 then raise exception 'reroute reason required';end if;
 if not exists(select 1 from public.nv_approval_paths where id=p_path) then raise exception 'path not found';end if;
 perform 1 from public.nv_collections where id=p_asset for update;
 select * into r from public.nv_approval_runs where asset_id=p_asset for update;
 if r.asset_id is null then raise exception 'inventory not submitted';end if;
 if r.revision is distinct from p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest approval state';end if;
 update public.nv_approval_runs set path_id=p_path,stage_index=0,status='pending',revision=revision+1,last_note=trim(p_reason),updated_at=now() where asset_id=p_asset returning * into r;
 insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
 values(p_asset,auth.uid(),coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin'),'rerouted',p_path,0,trim(p_reason),r.revision);
 return to_jsonb(r);
end $$;
revoke all on function public.nv_approval_reroute(text,uuid,bigint,text) from public,anon;
grant execute on function public.nv_approval_reroute(text,uuid,bigint,text) to authenticated;

-- Server-backed diagnostics. All aggregates and rows share one SQL snapshot and scope.
create or replace function public.nv_quality_page(p_school text default null,p_employee text default null,p_issue text default 'all',p_query text default '',p_offset int default 0,p_limit int default 50)
returns jsonb language sql stable security definer set search_path=public as $$
 with visible as (
  select c.*,s.name as building_name,e.name as employee_name,t.ar as type_name,r.status as approval_status
  from public.nv_collections c left join public.nv_schools s on s.id=c.school_id
  left join public.nv_employees e on e.id=c.employee_id left join public.nv_types t on t.id=c.type_id
  left join public.nv_approval_runs r on r.asset_id=c.id
  where c.submitted_at is not null and c.type_id is not null and (public.nv_can_read() or c.employee_id=public.nv_my_emp())
   and (p_school is null or c.school_id=p_school) and (p_employee is null or c.employee_id=p_employee)
   and (coalesce(p_query,'')='' or strpos(lower(concat_ws(' ',c.no::text,c.serial,c.brand,c.model,s.name,t.ar)),lower(p_query))>0)
 ), flags as (
  select v.*,not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=v.asset_image||'.jpg') as missing_photo,
   not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=v.asset_image2||'.jpg') as missing_nameplate,
   lower(trim(coalesce(v.serial,''))) in('','n/a','na','none','unknown','غير متوفر','لا يوجد','بدون') as missing_serial,
   v.review_status is distinct from 'ok' as missing_review from visible v
 ), chosen as (
  select * from flags where case p_issue
   when 'photos' then missing_photo when 'serial' then missing_serial when 'review' then missing_review
   when 'approval' then approval_status is distinct from 'approved' when 'returned' then review_status='returned' or approval_status='returned'
   when 'complete' then not(missing_photo or missing_serial or missing_review)
   when 'all_assets' then true else missing_photo or missing_serial or missing_review end
 ), paged as (select * from chosen order by no,id offset greatest(coalesce(p_offset,0),0) limit least(greatest(coalesce(p_limit,50),1),200))
 select jsonb_build_object('checked_at',now(),'source','server','scope_total',(select count(*) from flags),
  'with_issues',(select count(*) from flags where missing_photo or missing_serial or missing_review),
  'photos',(select count(*) from flags where missing_photo),'serial',(select count(*) from flags where missing_serial),
  'review',(select count(*) from flags where missing_review),'approval',(select count(*) from flags where approval_status is distinct from 'approved'),
  'filtered_total',(select count(*) from chosen),'items',coalesce((select jsonb_agg(to_jsonb(p) order by p.no,p.id) from paged p),'[]'))
$$;
revoke all on function public.nv_quality_page(text,text,text,text,int,int) from public,anon;
grant execute on function public.nv_quality_page(text,text,text,text,int,int) to authenticated;

-- Published evidence is immutable. Taking a new photo creates a new key and an
-- asset edit, which restarts the approval run. Service operators retain maintenance access.
create or replace function public.nv_photo_unreferenced(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select not exists(select 1 from public.nv_collections c where p_name=any(
  array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg']||array(select x||'.jpg' from unnest(c.extra_images) x)))
$$;
revoke all on function public.nv_photo_unreferenced(text) from public,anon;
grant execute on function public.nv_photo_unreferenced(text) to authenticated;
drop policy if exists p_nv_obj_update on storage.objects;
create policy p_nv_obj_update on storage.objects for update to authenticated using(bucket_id='nv-photos' and public.nv_photo_unreferenced(name) and
 (public.nv_perm('edit') or (owner=auth.uid() and public.nv_emp_perm('collect')))) with check(bucket_id='nv-photos' and public.nv_photo_unreferenced(name) and
 (public.nv_perm('edit') or (owner=auth.uid() and public.nv_emp_perm('collect'))));
drop policy if exists p_nv_obj_delete on storage.objects;
create policy p_nv_obj_delete on storage.objects for delete to authenticated using(bucket_id='nv-photos' and public.nv_perm('delete') and public.nv_photo_unreferenced(name));

create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',36,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo')) from public.nv_settings where id=1
$$;
notify pgrst,'reload schema';
commit;

-- NV37 bundled migration
-- NV37: administrator-only usage history. Apply after NV36 in each isolated project.
begin;
create table if not exists public.nv_login_history(
 id bigint generated always as identity primary key,at timestamptz not null,
 actor uuid not null,email text,name text,source text not null default 'auth_timestamp');
create index if not exists nv_login_history_actor_at on public.nv_login_history(actor,at desc);
create index if not exists nv_login_history_at on public.nv_login_history(at desc);
create index if not exists nv_audit_actor_at on public.nv_audit(actor,at desc);
create index if not exists nv_approval_events_actor_at on public.nv_approval_events(actor,at desc);
alter table public.nv_login_history enable row level security;
revoke all on public.nv_login_history from public,anon,authenticated;
-- A fixed installation timestamp, not a backfilled or inferred login history.
create table if not exists public.nv_system_history_start(id int primary key check(id=1),at timestamptz not null default now());
alter table public.nv_system_history_start enable row level security;
revoke all on public.nv_system_history_start from public,anon,authenticated;
insert into public.nv_system_history_start(id) values(1) on conflict do nothing;
create or replace function public.nv_capture_login() returns trigger
language plpgsql security definer set search_path=public,auth as $$
begin
 if new.last_sign_in_at is null then return new;end if;
 if tg_op='UPDATE' then
  if new.last_sign_in_at is not distinct from old.last_sign_in_at then return new;end if;
 end if;
 insert into public.nv_login_history(at,actor,email,name)
 values(new.last_sign_in_at,new.id,new.email,coalesce(new.raw_user_meta_data->>'full_name',''));
 return new;
end $$;
revoke all on function public.nv_capture_login() from public,anon,authenticated;
drop trigger if exists nv_capture_login_insert on auth.users;
drop trigger if exists nv_capture_login_update on auth.users;
create trigger nv_capture_login_insert after insert on auth.users for each row execute function public.nv_capture_login();
create trigger nv_capture_login_update after update of last_sign_in_at on auth.users for each row execute function public.nv_capture_login();

create or replace function public.nv_usage_users() returns setof jsonb
language plpgsql stable security definer set search_path=public,auth as $$
begin
 if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501';end if;
 return query select jsonb_build_object('id',u.id,'email',u.email,
 'name',coalesce(s.name,e.name,u.raw_user_meta_data->>'full_name',''),
 'role',coalesce(s.role,case when e.id is not null then 'field' else 'unassigned' end),
 'active',case when s.user_id is not null then s.active when e.id is not null then not e.archived else false end,
 'created_at',u.created_at,'last_sign_in_at',u.last_sign_in_at,
 'recorded_logins',(select count(*) from public.nv_login_history h where h.actor=u.id),
 'last_change_at',(select max(a.at) from public.nv_audit a where a.actor=u.id))
 from auth.users u left join public.nv_staff s on s.user_id=u.id
 left join public.nv_employees e on e.user_id=u.id order by u.created_at;
end $$;

create or replace function public.nv_usage_page(p_actor uuid default null,p_kind text default 'all',
 p_from timestamptz default null,p_to timestamptz default null,p_offset int default 0,p_limit int default 50) returns jsonb
language plpgsql stable security definer set search_path=public,auth as $$
declare result jsonb;
begin
 if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501';end if;
 if p_kind not in('all','login','change','approval') or p_offset is null or p_offset<0
 or p_limit is null or p_limit<1 or p_limit>100 or (p_from is not null and p_to is not null and p_to<=p_from)
 then raise exception 'invalid history filter';end if;
 with events as (
 select 'login:'||h.id as id,h.at,h.actor,h.email,h.name,'login'::text as kind,'SIGN_IN'::text as action,
 'account'::text as entity,null::text as row_id from public.nv_login_history h
 union all
 select 'change:'||a.id,a.at,a.actor,u.email,coalesce(s.name,e.name,u.raw_user_meta_data->>'full_name',''),
 'change',a.operation,a.table_name,a.row_id
 from public.nv_audit a left join auth.users u on u.id=a.actor
 left join public.nv_staff s on s.user_id=a.actor left join public.nv_employees e on e.user_id=a.actor
 union all
 select 'approval:'||a.id,a.at,a.actor,u.email,coalesce(a.actor_label,''),'approval',a.action,'asset',a.asset_id
 from public.nv_approval_events a left join auth.users u on u.id=a.actor
 ), filtered as (select * from events where (p_actor is null or actor=p_actor) and
 (p_kind='all' or kind=p_kind) and (p_from is null or at>=p_from) and (p_to is null or at<p_to)),
 page as (select * from filtered order by at desc,id desc offset p_offset limit p_limit)
 select jsonb_build_object('total',(select count(*) from filtered),
 'items',coalesce((select jsonb_agg(to_jsonb(p) order by p.at desc,p.id desc) from page p),'[]'::jsonb),
 'checked_at',now(),'login_history_since',(select min(at) from public.nv_system_history_start where id=1)) into result;
 return result;
end $$;

revoke all on function public.nv_usage_users(),public.nv_usage_page(uuid,text,timestamptz,timestamptz,int,int) from public,anon;
grant execute on function public.nv_usage_users(),public.nv_usage_page(uuid,text,timestamptz,timestamptz,int,int) to authenticated;
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',37,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo')) from public.nv_settings where id=1
$$;
notify pgrst,'reload schema';
commit;

-- NV38 bundled migration
-- Apply after NV37 in each independent project.
begin;
create or replace function public.nv_identity_norm(v text) returns text language sql immutable as $$
 select lower(regexp_replace(translate(coalesce(v,''),'٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹','01234567890123456789'),'[[:space:]_.:/\\-]+','','g'))
$$;
create index if not exists nv_collections_serial_norm on public.nv_collections(public.nv_identity_norm(serial));
create index if not exists nv_collections_tag_norm on public.nv_collections(public.nv_identity_norm(tag));
create index if not exists nv_collections_number_check on public.nv_collections(no);
create or replace function public.nv_duplicate_check(p_rows jsonb) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare result jsonb;
begin
 if not public.nv_member() then raise exception 'not permitted' using errcode='42501';end if;
 if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows)>2000 then raise exception 'invalid duplicate batch';end if;
 if exists(select 1 from jsonb_array_elements(p_rows) r where length(coalesce(r->>'serial',''))>256 or length(coalesce(r->>'tag',''))>256) then raise exception 'identifier too long';end if;
 select jsonb_build_object('items',coalesce(jsonb_agg(jsonb_build_object('id',r->>'id',
 'serial_count',(select count(*) from public.nv_collections c where c.id is distinct from r->>'id' and public.nv_identity_norm(c.serial)=public.nv_identity_norm(r->>'serial') and public.nv_identity_norm(r->>'serial') not in('','na','none','unknown','غيرمتوفر','لايوجد','بدون','0')),
 'tag_count',(select count(*) from public.nv_collections c where c.id is distinct from r->>'id' and public.nv_identity_norm(c.tag)=public.nv_identity_norm(r->>'tag') and public.nv_identity_norm(r->>'tag')<>''),
 'no_count',(select count(*) from public.nv_collections c where c.id is distinct from r->>'id' and c.no::text=r->>'no'))),'[]'::jsonb),'checked_at',now())
 into result from jsonb_array_elements(p_rows) r;
 return result;
end $$;
create or replace function public.nv_identity_guard() returns trigger language plpgsql security definer set search_path=public as $$
declare changed boolean:=tg_op='INSERT';
begin
 if tg_op='UPDATE' then changed:=new.no is distinct from old.no or public.nv_identity_norm(new.tag) is distinct from public.nv_identity_norm(old.tag);end if;
 if changed then
  perform pg_advisory_xact_lock(380038);
  if exists(select 1 from public.nv_collections c where c.id<>new.id and ((new.no is not null and c.no=new.no) or
   (public.nv_identity_norm(new.tag)<>'' and public.nv_identity_norm(c.tag)=public.nv_identity_norm(new.tag))))
  then raise exception 'DUPLICATE_ASSET_NUMBER: رقم الأصل أو الرقم الخارجي مكرر';end if;
 end if;
 return new;
end $$;
revoke all on function public.nv_identity_guard() from public,anon,authenticated;
drop trigger if exists nv_identity_guard on public.nv_collections;
create trigger nv_identity_guard before insert or update on public.nv_collections for each row execute function public.nv_identity_guard();

create table if not exists public.nv_asset_trash(
 id uuid primary key default gen_random_uuid(),asset_id text not null,snapshot jsonb not null,
 deleted_at timestamptz not null default now(),expires_at timestamptz not null default now()+interval '30 days',
 deleted_by uuid,deleted_by_label text,reason text not null,restored_at timestamptz,restored_by uuid);
create index if not exists nv_asset_trash_expiry on public.nv_asset_trash(expires_at) where restored_at is null;
alter table public.nv_asset_trash enable row level security;
revoke all on public.nv_asset_trash from public,anon,authenticated;
create or replace function public.nv_trash_capture() returns trigger language plpgsql security definer set search_path=public,auth as $$
declare why text:=nullif(btrim(current_setting('solvix.delete_reason',true)),'');actor_name text;
begin
 if old.type_id is not null and old.submitted_at is not null and why is null and auth.uid() is not null
 then raise exception 'DELETE_REASON_REQUIRED: اكتب سبب حذف الأصل';end if;
 select coalesce(s.name,e.name,u.email) into actor_name from auth.users u left join public.nv_staff s on s.user_id=u.id left join public.nv_employees e on e.user_id=u.id where u.id=auth.uid();
 insert into public.nv_asset_trash(asset_id,snapshot,deleted_by,deleted_by_label,reason)
 values(old.id,to_jsonb(old),auth.uid(),coalesce(actor_name,'خدمة النظام'),coalesce(why,'إزالة مسودة غير مرسلة / إجراء صيانة بالخادم'));
 return old;
end $$;
revoke all on function public.nv_trash_capture() from public,anon,authenticated;
drop trigger if exists nv_trash_capture on public.nv_collections;
create trigger nv_trash_capture before delete on public.nv_collections for each row execute function public.nv_trash_capture();
create or replace function public.nv_asset_delete(p_id text,p_expected jsonb,p_reason text) returns jsonb
language plpgsql security invoker set search_path=public as $$
declare result jsonb;begin
 if not public.nv_perm('delete') then raise exception 'not permitted' using errcode='42501';end if;
 if length(btrim(coalesce(p_reason,''))) not between 3 and 1000 then raise exception 'DELETE_REASON_REQUIRED: اكتب سبب الحذف من 3 إلى 1000 حرف';end if;
 perform set_config('solvix.delete_reason',btrim(p_reason),true);
 result:=public.nv_sync_mutate('nv_collections',p_id,p_expected,'{}',true);
 perform set_config('solvix.delete_reason','',true);
 return result;
end $$;
create or replace function public.nv_trash_page(p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare result jsonb;begin
 if not public.nv_perm('delete') then raise exception 'not permitted' using errcode='42501';end if;
 if p_offset<0 or p_offset is null then raise exception 'invalid offset';end if;
 select jsonb_build_object('total',(select count(*) from public.nv_asset_trash where restored_at is null and expires_at>now()),
 'items',coalesce((select jsonb_agg(to_jsonb(x)) from (select id,asset_id,deleted_at,expires_at,deleted_by_label,reason,
 snapshot->>'no' as no,snapshot->>'serial' as serial,snapshot->>'tag' as tag
 from public.nv_asset_trash where restored_at is null and expires_at>now() order by deleted_at desc,id offset p_offset limit 50) x),'[]'::jsonb)) into result;
 return result;
end $$;
create or replace function public.nv_asset_restore(p_trash uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare t public.nv_asset_trash; restored text;begin
 if not public.nv_perm('delete') or not public.nv_perm('edit') then raise exception 'not permitted' using errcode='42501';end if;
 select * into t from public.nv_asset_trash where id=p_trash for update;
 if not found or t.restored_at is not null or t.expires_at<=now() then raise exception 'TRASH_EXPIRED: انتهت مهلة الاستعادة أو تمت الاستعادة بالفعل';end if;
 if exists(select 1 from public.nv_collections where id=t.asset_id) then raise exception 'الأصل موجود بالفعل؛ حدّث القائمة';end if;
 -- Foreign keys, subscription limits and identity checks still run. Old approvals never silently return.
 insert into public.nv_collections select (jsonb_populate_record(null::public.nv_collections,t.snapshot||
 jsonb_build_object('updated_at',now(),'review_status',null,'review_note','','reviewed_at',null,'reviewed_by',null))).* returning id into restored;
 update public.nv_asset_trash set restored_at=now(),restored_by=auth.uid() where id=t.id;
 insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_collections','RESTORE',restored,jsonb_build_object('trash_id',t.id));
 return jsonb_build_object('id',restored);
end $$;
-- Preserve referenced photos throughout the restoration window, including cached clients.
create or replace function public.nv_photo_unreferenced(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select not exists(select 1 from public.nv_collections c where p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg']||array(select x||'.jpg' from unnest(c.extra_images) x)))
 and not exists(select 1 from public.nv_asset_trash t where t.restored_at is null and t.expires_at>now() and
 p_name=any(array[(t.snapshot->>'school_image')||'.jpg',(t.snapshot->>'asset_image')||'.jpg',(t.snapshot->>'asset_image2')||'.jpg',(t.snapshot->>'label_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(t.snapshot->'extra_images','[]'::jsonb)) x)))
$$;
create or replace function public.nv_my_tasks(p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare result jsonb;begin
 if not public.nv_member() then raise exception 'not permitted' using errcode='42501';end if;
 if p_offset<0 or p_offset is null then raise exception 'invalid offset';end if;
 with tasks as (
 select 'approval:'||c.id as id,'approval'::text as kind,c.id as asset_id,c.no,c.serial,c.school_id,r.updated_at as at,
 coalesce(p.stages->r.stage_index->>'name','') as note
 from public.nv_approval_runs r join public.nv_approval_paths p on p.id=r.path_id join public.nv_collections c on c.id=r.asset_id
 where r.status='pending' and public.nv_approval_stage_allowed(p.stages->r.stage_index)
 union all
 select 'returned:'||c.id,'returned',c.id,c.no,c.serial,c.school_id,r.updated_at,r.last_note
 from public.nv_approval_runs r join public.nv_approval_paths p on p.id=r.path_id join public.nv_collections c on c.id=r.asset_id
 where r.status='returned' and (c.employee_id=public.nv_my_emp() or public.nv_approval_stage_allowed(p.stages->r.stage_index))
 union all
 select 'photo:'||c.id,'photo',c.id,c.no,c.serial,c.school_id,coalesce(c.reviewed_at,c.updated_at,c.created_at),c.review_note
 from public.nv_collections c where c.review_status='returned' and (c.employee_id=public.nv_my_emp() or public.nv_perm('review'))
 ), page as (select * from tasks order by at desc nulls last,id offset p_offset limit 50)
 select jsonb_build_object('total',(select count(*) from tasks),'approval',(select count(*) from tasks where kind='approval'),
 'returned',(select count(*) from tasks where kind in('returned','photo')),
 'items',coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc nulls last,x.id) from page x),'[]'::jsonb)) into result;
 return result;
end $$;
revoke all on function public.nv_duplicate_check(jsonb),public.nv_asset_delete(text,jsonb,text),public.nv_trash_page(int),public.nv_asset_restore(uuid),public.nv_my_tasks(int) from public,anon;
grant execute on function public.nv_duplicate_check(jsonb),public.nv_asset_delete(text,jsonb,text),public.nv_trash_page(int),public.nv_asset_restore(uuid),public.nv_my_tasks(int) to authenticated;
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',38,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo')) from public.nv_settings where id=1
$$;
notify pgrst,'reload schema';
commit;


-- NV44 lifecycle extension
-- NV44. Run after NV38 in each client's own database. No cross-client registry access.
begin;
create table if not exists public.nv_inventory_plans(
 id uuid primary key default gen_random_uuid(),building_id text not null,owner_id text not null,name text not null,
 due_date date not null,rooms jsonb not null default '[]',asset_ids jsonb not null default '[]',revision int not null default 1,
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),actor uuid);
create table if not exists public.nv_inventory_cycles(
 id uuid primary key default gen_random_uuid(),plan_id uuid not null references public.nv_inventory_plans(id),building_id text not null,
 owner_id text not null,name text not null,due_date date not null,rooms jsonb not null,asset_ids jsonb not null,
 expected jsonb not null,previous jsonb not null default '[]',previous_id uuid,status text not null default 'open' check(status in('open','closed')),
 snapshot jsonb,opened_at timestamptz not null default now(),closed_at timestamptz,actor uuid);
create unique index if not exists nv_one_open_cycle44 on public.nv_inventory_cycles(plan_id) where status='open';
create table if not exists public.nv_inventory_observations(
 cycle_id uuid not null references public.nv_inventory_cycles(id),asset_id text not null,snapshot jsonb not null,
 actual jsonb not null,seen_at timestamptz not null default now(),actor uuid,revision int not null default 1,
 primary key(cycle_id,asset_id));
create table if not exists public.nv_inventory_events(
 id bigint generated always as identity primary key,cycle_id uuid,action text not null,asset_id text,
 before_data jsonb,after_data jsonb,reason text not null default '',at timestamptz not null default now(),actor uuid);
create table if not exists public.nv_asset_movements(
 id uuid primary key,asset_id text not null,from_data jsonb not null,to_data jsonb not null,
 reason text not null,at timestamptz not null default now(),actor uuid);
create table if not exists public.nv_asset_splits(
 id uuid primary key,source_id text not null,before_data jsonb not null,asset_ids jsonb not null,
 reason text not null,at timestamptz not null default now(),actor uuid);
-- Identity persists through trash/restore. Do not cascade it on asset deletion.
create table if not exists public.nv_piece_identity(asset_id text primary key,event_id uuid,created_at timestamptz not null default now(),actor uuid);
do $$declare t text;begin
 foreach t in array array['nv_inventory_plans','nv_inventory_cycles','nv_inventory_observations','nv_inventory_events','nv_asset_movements','nv_asset_splits','nv_piece_identity'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from public,anon,authenticated',t);
 end loop;
end $$;
create or replace function public.nv_inventory_access44(p_owner text,p_write boolean default false) returns boolean
language sql stable security definer set search_path=public as $$
 select public.nv_member() and case when p_write then public.nv_sub_ok() and
 (public.nv_perm('edit') or (p_owner=public.nv_my_emp() and public.nv_emp_perm('collect')))
 else public.nv_can_read() or p_owner=public.nv_my_emp() end
$$;
create or replace function public.nv_inventory_asset44(c public.nv_collections) returns jsonb
language sql stable set search_path=public as $$
 select jsonb_build_object('id',c.id,'no',c.no,'type_id',c.type_id,'school_id',c.school_id,
 'floor',c.floor,'room_number',c.room_number,'room_name_id',c.room_name_id,'condition_id',c.condition_id,
 'quantity',c.quantity,'serial',c.serial,'brand',c.brand,'model',c.model)
$$;
create or replace function public.nv_inventory_scope44(c public.nv_collections,p_building text,p_rooms jsonb,p_ids jsonb) returns boolean
language sql immutable as $$ select c.school_id=p_building and c.type_id is not null and c.submitted_at is not null
 and (jsonb_array_length(p_ids)=0 or p_ids ? c.id)
 and (jsonb_array_length(p_rooms)=0 or exists(select 1 from jsonb_array_elements(p_rooms) r
 where coalesce(c.floor,'')=r->>'floor' and coalesce(c.room_number,'')=r->>'room_number'
 and (coalesce(r->>'room_name_id','')='' or c.room_name_id=r->>'room_name_id'))) $$;
create or replace function public.nv_inventory_actor44(p_user uuid) returns text
language sql stable security definer set search_path=public,auth as $$
 select coalesce(nullif(s.name,''),e.name,u.email,p_user::text) from auth.users u
 left join public.nv_staff s on s.user_id=u.id left join public.nv_employees e on e.user_id=u.id where u.id=p_user
$$;
create or replace function public.nv_inventory_stamp_actor44() returns trigger language plpgsql security definer set search_path=public as $$begin
 if tg_op='INSERT' then new.actor_label:=public.nv_inventory_actor44(new.actor);
 elsif tg_table_name in('nv_inventory_plans','nv_inventory_observations') or new.actor is distinct from old.actor then new.actor_label:=public.nv_inventory_actor44(new.actor);
 else new.actor_label:=coalesce(old.actor_label,public.nv_inventory_actor44(new.actor));end if;return new;
end $$;
do $$declare t text;begin
 foreach t in array array['nv_inventory_plans','nv_inventory_cycles','nv_inventory_observations','nv_inventory_events','nv_asset_movements','nv_asset_splits','nv_piece_identity'] loop
 execute format('alter table public.%I add column if not exists actor_label text',t);
 execute format('update public.%I set actor_label=public.nv_inventory_actor44(actor) where actor_label is null',t);
 execute format('drop trigger if exists nv_stamp_actor44 on public.%I',t);
 execute format('create trigger nv_stamp_actor44 before insert or update on public.%I for each row execute function public.nv_inventory_stamp_actor44()',t);
 end loop;
end $$;
create or replace function public.nv_inventory_list44() returns jsonb
language plpgsql stable security definer set search_path=public as $$begin
 if not public.nv_member() then raise exception 'not permitted' using errcode='42501';end if;
 return jsonb_build_object('plans',coalesce((select jsonb_agg(to_jsonb(x)) from
 (select * from public.nv_inventory_plans p where public.nv_inventory_access44(p.owner_id) order by updated_at desc limit 200) x),'[]'),
 'cycles',coalesce((select jsonb_agg(to_jsonb(x)-'rooms'-'asset_ids') from
 (select id,plan_id,building_id,owner_id,name,due_date,status,opened_at,closed_at,previous_id,
 jsonb_array_length(expected) target_count,(select count(*) from public.nv_inventory_observations o where o.cycle_id=c.id and exists(select 1 from jsonb_array_elements(c.expected) e where e->>'id'=o.asset_id)) seen_count
 from public.nv_inventory_cycles c where public.nv_inventory_access44(c.owner_id) order by opened_at desc limit 200) x),'[]'),
 'moves',case when public.nv_can_read() then coalesce((select jsonb_agg(to_jsonb(x)||jsonb_build_object('actor_label',coalesce(x.actor_label,public.nv_inventory_actor44(x.actor)))) from (select * from public.nv_asset_movements order by at desc limit 200) x),'[]') else '[]'::jsonb end,
 'splits',case when public.nv_can_read() then coalesce((select jsonb_agg(to_jsonb(x)||jsonb_build_object('actor_label',coalesce(x.actor_label,public.nv_inventory_actor44(x.actor)))) from (select * from public.nv_asset_splits order by at desc limit 100) x),'[]') else '[]'::jsonb end,
 'pieces',coalesce((select jsonb_agg(p.asset_id) from public.nv_piece_identity p join public.nv_collections c on c.id=p.asset_id where public.nv_can_read() or c.employee_id=public.nv_my_emp()),'[]'));
end $$;
create or replace function public.nv_inventory_plan44(p_id uuid,p_revision int,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare p public.nv_inventory_plans;r jsonb;ids jsonb:=coalesce(p_data->'asset_ids','[]');rooms jsonb:=coalesce(p_data->'rooms','[]');begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 if length(btrim(coalesce(p_data->>'name',''))) not between 1 and 120 or jsonb_typeof(rooms)<>'array' or jsonb_array_length(rooms)>100 or jsonb_typeof(ids)<>'array' or jsonb_array_length(ids)>5000 then raise exception 'invalid plan';end if;
 if not exists(select 1 from public.nv_schools where id=p_data->>'building_id') or not exists(select 1 from public.nv_employees where id=p_data->>'owner_id') or nullif(p_data->>'due_date','') is null then raise exception 'building, owner and deadline required';end if;
 for r in select * from jsonb_array_elements(rooms) loop
 if jsonb_typeof(r)<>'object' or length(btrim(coalesce(r->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(r->>'room_number',''))) not between 1 and 100 or (coalesce(r->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=r->>'room_name_id')) then raise exception 'invalid target room';end if;
 end loop;
 if exists(select 1 from jsonb_array_elements_text(ids) x where not exists(select 1 from public.nv_collections c where c.id=x and public.nv_inventory_scope44(c,p_data->>'building_id',rooms,'[]'))) then raise exception 'target asset outside building/rooms or not submitted';end if;
 if p_id is null then
 insert into public.nv_inventory_plans(building_id,owner_id,name,due_date,rooms,asset_ids,actor) values(p_data->>'building_id',p_data->>'owner_id',btrim(p_data->>'name'),(p_data->>'due_date')::date,rooms,ids,auth.uid()) returning * into p;
 else
 select * into p from public.nv_inventory_plans where id=p_id for update;
 if not found or p.revision is distinct from p_revision then raise exception 'PLAN_CONFLICT: حدّث الخطة قبل تعديلها';end if;
 update public.nv_inventory_plans set building_id=p_data->>'building_id',owner_id=p_data->>'owner_id',name=btrim(p_data->>'name'),due_date=(p_data->>'due_date')::date,rooms=rooms,asset_ids=ids,revision=revision+1,updated_at=now(),actor=auth.uid() where id=p_id returning * into p;
 end if;
 insert into public.nv_inventory_events(action,after_data,actor) values('plan_saved',to_jsonb(p),auth.uid());return to_jsonb(p);
end $$;
create or replace function public.nv_inventory_start44(p_plan uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare p public.nv_inventory_plans;c public.nv_inventory_cycles;prev public.nv_inventory_cycles;expected jsonb;begin
 select * into p from public.nv_inventory_plans where id=p_plan for update;
 if not found or not public.nv_inventory_access44(p.owner_id,true) then raise exception 'not permitted' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where plan_id=p.id and status='open';if found then return to_jsonb(c);end if;
 select coalesce(jsonb_agg(public.nv_inventory_asset44(a) order by a.no),'[]') into expected from public.nv_collections a where public.nv_inventory_scope44(a,p.building_id,p.rooms,p.asset_ids);
 if jsonb_array_length(expected)>5000 then raise exception 'نطاق الدورة أكبر من 5000 سجل؛ قسّم الخطة إلى غرف أو مجموعات أصغر';end if;
 select * into prev from public.nv_inventory_cycles where plan_id=p.id and status='closed' order by closed_at desc,id desc limit 1;
 insert into public.nv_inventory_cycles(plan_id,building_id,owner_id,name,due_date,rooms,asset_ids,expected,previous,previous_id,actor)
 values(p.id,p.building_id,p.owner_id,p.name,p.due_date,p.rooms,p.asset_ids,expected,coalesce(prev.snapshot,'[]'),prev.id,auth.uid()) returning * into c;
 insert into public.nv_inventory_events(cycle_id,action,actor) values(c.id,'cycle_opened',auth.uid());return to_jsonb(c);
end $$;
create or replace function public.nv_inventory_cycle44(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$declare c public.nv_inventory_cycles;begin
 select * into c from public.nv_inventory_cycles where id=p_id;
 if not found or not public.nv_inventory_access44(c.owner_id) then raise exception 'not permitted' using errcode='42501';end if;
 return jsonb_build_object('cycle',to_jsonb(c),'observations',coalesce((select jsonb_agg(to_jsonb(o)||jsonb_build_object('actor_label',coalesce(o.actor_label,public.nv_inventory_actor44(o.actor))) order by seen_at,asset_id) from public.nv_inventory_observations o where cycle_id=c.id),'[]'),
 'events',coalesce((select jsonb_agg(to_jsonb(e)||jsonb_build_object('actor_label',coalesce(e.actor_label,public.nv_inventory_actor44(e.actor))) order by at,id) from public.nv_inventory_events e where cycle_id=c.id),'[]'));
end $$;
create or replace function public.nv_inventory_scan44(p_cycle uuid,p_no bigint,p_actual jsonb,p_revision int default null,p_reason text default '') returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare c public.nv_inventory_cycles;a public.nv_collections;o public.nv_inventory_observations;actual jsonb;qty int;begin
 select * into c from public.nv_inventory_cycles where id=p_cycle for update;
 if not found or not public.nv_inventory_access44(c.owner_id,true) then raise exception 'not permitted' using errcode='42501';end if;
 if c.status<>'open' then raise exception 'CYCLE_CLOSED: الدورة مغلقة ولا تقبل المسح';end if;
 select * into a from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 if not found then raise exception 'UNKNOWN_ASSET: الرقم لا يطابق أصلًا مُرسلًا؛ أضفه وزامنه أولًا';end if;
 if a.school_id<>c.building_id and not public.nv_perm('edit') and not exists(select 1 from jsonb_array_elements(c.expected||c.previous) e where e->>'id'=a.id) then raise exception 'FOREIGN_ASSET: الأصل مسجل بمبنى آخر؛ راجع المسؤول لتوثيق نقله';end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=a.id;
 if found and p_revision is null then return to_jsonb(o)||jsonb_build_object('duplicate',true);end if;
 if p_revision is not null and (o.asset_id is null or o.revision<>p_revision or length(btrim(coalesce(p_reason,''))) not between 3 and 1000) then raise exception 'SCAN_CONFLICT: حدّث النتيجة واكتب سبب التصحيح';end if;
 if length(btrim(coalesce(p_actual->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_actual->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if jsonb_array_length(c.rooms)>0 and not exists(select 1 from jsonb_array_elements(c.rooms) r where r->>'floor'=btrim(p_actual->>'floor') and r->>'room_number'=btrim(p_actual->>'room_number')) then raise exception 'الموقع الفعلي خارج غرف نطاق الدورة';end if;
 if coalesce(p_actual->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p_actual->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p_actual->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_actual->>'room_name_id') then raise exception 'invalid room name';end if;
 qty:=nullif(p_actual->>'quantity','')::int;if qty is null then if a.quantity=1 then qty:=1;else raise exception 'ACTUAL_QUANTITY_REQUIRED: أكد الكمية الفعلية للسجل المجمّع';end if;end if;
 if qty<0 or qty>1000000 then raise exception 'invalid quantity';end if;
 if exists(select 1 from public.nv_piece_identity where asset_id=a.id) and qty<>1 then raise exception 'PIECE_QUANTITY_ONE: الأصل المستقل كميته واحدة';end if;
 actual:=jsonb_build_object('school_id',c.building_id,'floor',btrim(p_actual->>'floor'),'room_number',btrim(p_actual->>'room_number'),'room_name_id',nullif(p_actual->>'room_name_id',''),'condition_id',nullif(p_actual->>'condition_id',''),'quantity',qty,'note',left(coalesce(p_actual->>'note',''),1000));
 if o.asset_id is not null then
 insert into public.nv_inventory_events(cycle_id,action,asset_id,before_data,after_data,reason,actor) values(c.id,'observation_corrected',a.id,to_jsonb(o),actual,btrim(p_reason),auth.uid());
 update public.nv_inventory_observations set actual=actual,revision=revision+1,seen_at=now(),actor=auth.uid() where cycle_id=c.id and asset_id=a.id returning * into o;
 else
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,a.id,public.nv_inventory_asset44(a),actual,auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',a.id,to_jsonb(o),auth.uid());
 end if;return to_jsonb(o)||jsonb_build_object('duplicate',false);
end $$;
create or replace function public.nv_inventory_close44(p_id uuid,p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$declare c public.nv_inventory_cycles;result jsonb;begin
 if not public.nv_perm('review') or not public.nv_sub_ok() then raise exception 'review permission required' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where id=p_id for update;if not found then raise exception 'cycle not found';end if;
 if c.status='closed' then return to_jsonb(c);end if;
 if length(btrim(coalesce(p_reason,''))) not between 3 and 1000 then raise exception 'سبب إغلاق الدورة مطلوب؛ غير المفحوص سيصنّف مفقودًا في هذه الدورة';end if;
 select coalesce(jsonb_agg(x),'[]') into result from(
 select e||coalesce(o.actual,'{}')||jsonb_build_object('verified',o.asset_id is not null) x from jsonb_array_elements(c.expected) e left join public.nv_inventory_observations o on o.cycle_id=c.id and o.asset_id=e->>'id'
 union all select o.snapshot||o.actual||jsonb_build_object('verified',true) from public.nv_inventory_observations o where o.cycle_id=c.id and not exists(select 1 from jsonb_array_elements(c.expected) e where e->>'id'=o.asset_id)) s;
 update public.nv_inventory_cycles set status='closed',closed_at=now(),snapshot=result where id=c.id returning * into c;
 insert into public.nv_inventory_events(cycle_id,action,reason,actor) values(c.id,'cycle_closed',btrim(p_reason),auth.uid());return to_jsonb(c);
end $$;
create or replace function public.nv_piece_location_guard44() returns trigger language plpgsql security definer set search_path=public as $$begin
 if current_setting('solvix.transfer44',true)='on' or current_setting('solvix.split44',true)='on' then new.review_status:=null;new.review_note:='';new.reviewed_at:=null;new.reviewed_by:=null;end if;
 if exists(select 1 from public.nv_piece_identity where asset_id=new.id) and new.quantity<>1 then raise exception 'PIECE_QUANTITY_ONE: استخدم سجلًا مستقلًا لكل قطعة';end if;
 if tg_op='UPDATE' and old.submitted_at is not null and auth.uid() is not null and current_setting('solvix.transfer44',true) is distinct from 'on'
 and (new.school_id,new.floor,new.room_number,new.room_name_id) is distinct from (old.school_id,old.floor,old.room_number,old.room_name_id)
 then raise exception 'DOCUMENTED_MOVE_REQUIRED: انقل الأصل من شاشة النقل الموثق';end if;return new;
end $$;
drop trigger if exists nv_piece_location_guard44 on public.nv_collections;
create trigger nv_piece_location_guard44 before insert or update on public.nv_collections for each row execute function public.nv_piece_location_guard44();
create or replace function public.nv_asset_move44(p_request uuid,p_id text,p_expected jsonb,p_to jsonb,p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$declare c public.nv_collections;before_data jsonb;result public.nv_asset_movements;begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_request::text,44));select * into result from public.nv_asset_movements where id=p_request;if found then if result.asset_id<>p_id then raise exception 'request reused';end if;return to_jsonb(result);end if;
 select * into c from public.nv_collections where id=p_id for update;
 if not found or c.submitted_at is null then raise exception 'submitted asset required';end if;
 if to_jsonb(c) is distinct from to_jsonb(jsonb_populate_record(null::public.nv_collections,p_expected)) then raise exception 'ASSET_CONFLICT: تغير الأصل؛ حدّثه قبل النقل';end if;
 if length(btrim(coalesce(p_reason,''))) not between 3 and 1000 or length(btrim(coalesce(p_to->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_to->>'room_number',''))) not between 1 and 100 then raise exception 'destination and reason required';end if;
 if not exists(select 1 from public.nv_schools where id=p_to->>'school_id' and status='active' and completed_at is null) or not exists(select 1 from public.nv_employees where id=p_to->>'employee_id') or (coalesce(p_to->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_to->>'room_name_id')) then raise exception 'destination building must be open and references valid';end if;
 if (c.school_id,coalesce(c.floor,''),coalesce(c.room_number,''),coalesce(c.room_name_id,''))=(p_to->>'school_id',p_to->>'floor',p_to->>'room_number',coalesce(p_to->>'room_name_id','')) then raise exception 'الموقع الجديد مطابق للموقع الحالي';end if;
 before_data:=to_jsonb(c);perform set_config('solvix.transfer44','on',true);
 update public.nv_collections set school_id=p_to->>'school_id',employee_id=p_to->>'employee_id',floor=btrim(p_to->>'floor'),room_number=btrim(p_to->>'room_number'),room_name_id=nullif(p_to->>'room_name_id',''),
 review_status=null,review_note='',reviewed_by=null,reviewed_at=null,school_image=null,asset_image=null,asset_image2=null,extra_images='{}',label_photo=null,label_at=null,label_by=null,label_check=null,lat=null,lng=null,geo_dist=null where id=p_id returning * into c;
 perform set_config('solvix.transfer44','',true);
 insert into public.nv_asset_movements(id,asset_id,from_data,to_data,reason,actor) values(p_request,p_id,before_data,to_jsonb(c),btrim(p_reason),auth.uid()) returning * into result;return to_jsonb(result);
end $$;
create or replace function public.nv_asset_split44(p_request uuid,p_id text,p_expected jsonb,p_serials jsonb,p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$declare c public.nv_collections;original public.nv_collections;result public.nv_asset_splits;ids jsonb:='[]';i int;newid text;s text;begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_request::text,44));select * into result from public.nv_asset_splits where id=p_request;if found then if result.source_id<>p_id then raise exception 'request reused';end if;return to_jsonb(result);end if;
 select * into original from public.nv_collections where id=p_id for update;
 if not found or original.type_id is null or original.quantity not between 1 and 200 or exists(select 1 from public.nv_piece_identity where asset_id=p_id) then raise exception 'حدد سجلًا من 1 إلى 200 قطعة لم يفصل سابقًا';end if;
 if to_jsonb(original) is distinct from to_jsonb(jsonb_populate_record(null::public.nv_collections,p_expected)) then raise exception 'ASSET_CONFLICT: حدّث الأصل قبل الفصل';end if;
 if length(btrim(coalesce(p_reason,''))) not between 3 and 1000 or jsonb_typeof(p_serials) is distinct from 'array' or jsonb_array_length(p_serials)<>original.quantity then raise exception 'serial row per piece and reason required';end if;
 perform pg_advisory_xact_lock(380038);
 if exists(select 1 from jsonb_array_elements_text(p_serials) v where length(v)>256) or exists(select 1 from jsonb_array_elements_text(p_serials) v where public.nv_identity_norm(v)<>'' group by public.nv_identity_norm(v) having count(*)>1) or exists(select 1 from public.nv_collections a,jsonb_array_elements_text(p_serials) v where a.id<>p_id and public.nv_identity_norm(v)<>'' and public.nv_identity_norm(a.serial)=public.nv_identity_norm(v)) then raise exception 'الرقم التسلسلي مكرر أو طويل؛ لكل قطعة رقم مختلف أو اتركه ناقصًا لاستكماله';end if;
 perform set_config('solvix.split44','on',true);
 for i in 0..original.quantity-1 loop
 s:=btrim(p_serials->>i);
 if i=0 then newid:=p_id;update public.nv_collections set quantity=1,serial=s,review_status=null,review_note='',reviewed_by=null,reviewed_at=null where id=p_id;
 else
 newid:=gen_random_uuid()::text;
 insert into public.nv_collections(id,employee_id,school_id,floor,room_number,room_name_id,category_id,type_id,condition_id,quantity,price,manufacturer,brand,model,capacity,serial,agency,warranty,install_date,parent_child,notes,asad_country)
 values(newid,original.employee_id,original.school_id,original.floor,original.room_number,original.room_name_id,original.category_id,original.type_id,original.condition_id,1,original.price,original.manufacturer,original.brand,original.model,original.capacity,s,original.agency,original.warranty,original.install_date,original.parent_child,original.notes,original.asad_country);
 end if;
 insert into public.nv_piece_identity(asset_id,event_id,actor) values(newid,p_request,auth.uid());ids:=ids||jsonb_build_array(newid);
 end loop;
 perform set_config('solvix.split44','',true);
 insert into public.nv_asset_splits(id,source_id,before_data,asset_ids,reason,actor) values(p_request,p_id,to_jsonb(original),ids,btrim(p_reason),auth.uid()) returning * into result;return to_jsonb(result);
end $$;
create or replace function public.nv_piece_create44(p_request uuid,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$declare c public.nv_collections;begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_request::text,45));select * into c from public.nv_collections where id=p_request::text;if found then if not exists(select 1 from public.nv_piece_identity where asset_id=c.id) then raise exception 'request reused';end if;return to_jsonb(c);end if;
 if not exists(select 1 from public.nv_schools where id=p_data->>'school_id' and status='active' and completed_at is null) or not exists(select 1 from public.nv_employees where id=p_data->>'employee_id') or not exists(select 1 from public.nv_types where id=p_data->>'type_id') then raise exception 'valid open building, employee and type required';end if;
 if length(coalesce(p_data->>'serial',''))>256 then raise exception 'serial too long';end if;
 perform pg_advisory_xact_lock(380038);if public.nv_identity_norm(p_data->>'serial')<>'' and exists(select 1 from public.nv_collections where public.nv_identity_norm(serial)=public.nv_identity_norm(p_data->>'serial')) then raise exception 'الرقم التسلسلي مستخدم لأصل آخر';end if;
 insert into public.nv_collections(id,employee_id,school_id,type_id,category_id,quantity,floor,room_number,serial)
 values(p_request::text,p_data->>'employee_id',p_data->>'school_id',p_data->>'type_id',(select cat from public.nv_types where id=p_data->>'type_id'),1,left(p_data->>'floor',100),left(p_data->>'room_number',100),coalesce(p_data->>'serial','')) returning * into c;
 insert into public.nv_piece_identity(asset_id,actor) values(c.id,auth.uid());return to_jsonb(c);
end $$;
create or replace function public.nv_piece_finish44(p_id text,p_expected jsonb,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$declare c public.nv_collections;v public.nv_collections;k text;begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 select * into c from public.nv_collections where id=p_id for update;
 if not found or not exists(select 1 from public.nv_piece_identity where asset_id=p_id) then raise exception 'حدد أصلًا مستقلًا أو حوّل السجل أولًا من قطعة / فصل القطع';end if;
 if c.submitted_at is not null then return to_jsonb(c);end if;
 if to_jsonb(c) is distinct from to_jsonb(jsonb_populate_record(null::public.nv_collections,p_expected)) then raise exception 'ASSET_CONFLICT: تغيرت المسودة؛ حدّثها قبل الإرسال';end if;
 if jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid fields';end if;
 for k in select jsonb_object_keys(p_data) loop
 if k not in('floor','room_number','room_name_id','condition_id','price','manufacturer','brand','model','capacity','serial','agency','warranty','install_date','asad_country','lat','lng','parent_child','tag','notes','school_image','asset_image','asset_image2') then raise exception 'protected field %',k;end if;
 end loop;
 v:=jsonb_populate_record(c,p_data);
 if v.type_id is null or length(btrim(coalesce(v.floor,'')))=0 or length(btrim(coalesce(v.room_number,'')))=0 or v.condition_id is null or v.price<0 then raise exception 'نوع الأصل والموقع والحالة الفنية مطلوبة والسعر لا يكون سالبًا';end if;
 foreach k in array array[v.school_image,v.asset_image,v.asset_image2] loop
 if k is null or not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=k||'.jpg') then raise exception 'ارفع صور المبنى والأصل ولوحة البيانات قبل الإرسال';end if;
 end loop;
 perform pg_advisory_xact_lock(380038);
 if public.nv_identity_norm(v.serial)<>'' and exists(select 1 from public.nv_collections where id<>p_id and public.nv_identity_norm(serial)=public.nv_identity_norm(v.serial)) then raise exception 'الرقم التسلسلي مكرر؛ راجع القطعة';end if;
 update public.nv_collections set floor=v.floor,room_number=v.room_number,room_name_id=v.room_name_id,condition_id=v.condition_id,price=v.price,manufacturer=v.manufacturer,brand=v.brand,model=v.model,capacity=v.capacity,serial=v.serial,agency=v.agency,warranty=v.warranty,install_date=v.install_date,asad_country=v.asad_country,lat=v.lat,lng=v.lng,parent_child=v.parent_child,tag=v.tag,notes=v.notes,school_image=v.school_image,asset_image=v.asset_image,asset_image2=v.asset_image2,submitted_at=now(),review_status=null,review_note='',reviewed_by=null,reviewed_at=null where id=p_id returning * into c;
 return to_jsonb(c);
end $$;
revoke all on function public.nv_piece_finish44(text,jsonb,jsonb) from public,anon;
grant execute on function public.nv_piece_finish44(text,jsonb,jsonb) to authenticated;
-- No direct client mutations of histories, baselines, identities, observations or plans.
do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in('nv_inventory_access44','nv_inventory_asset44','nv_inventory_scope44','nv_inventory_actor44','nv_inventory_stamp_actor44','nv_piece_location_guard44','nv_inventory_list44','nv_inventory_plan44','nv_inventory_start44','nv_inventory_cycle44','nv_inventory_scan44','nv_inventory_close44','nv_asset_move44','nv_asset_split44','nv_piece_create44') loop
 execute 'revoke all on function '||n||' from public,anon,authenticated';
 if n ~ '(nv_inventory_(list|plan|start|cycle|scan|close)44|nv_asset_(move|split)44|nv_piece_create44)\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;
-- Restore the original identity explicitly: NV34 made "no" GENERATED ALWAYS.
create or replace function public.nv_asset_restore(p_trash uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare t public.nv_asset_trash;restored text;begin
 if not public.nv_perm('delete') or not public.nv_perm('edit') then raise exception 'not permitted' using errcode='42501';end if;
 select * into t from public.nv_asset_trash where id=p_trash for update;
 if not found or t.restored_at is not null or t.expires_at<=now() then raise exception 'TRASH_EXPIRED: انتهت مهلة الاستعادة أو تمت الاستعادة بالفعل';end if;
 if exists(select 1 from public.nv_collections where id=t.asset_id) then raise exception 'الأصل موجود بالفعل؛ حدّث القائمة';end if;
 insert into public.nv_collections overriding system value select (jsonb_populate_record(null::public.nv_collections,t.snapshot||
 jsonb_build_object('updated_at',now(),'review_status',null,'review_note','','reviewed_at',null,'reviewed_by',null))).* returning id into restored;
 update public.nv_asset_trash set restored_at=now(),restored_by=auth.uid() where id=t.id;
 insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_collections','RESTORE',restored,jsonb_build_object('trash_id',t.id));
 return jsonb_build_object('id',restored);
end $$;
revoke all on function public.nv_asset_restore(uuid) from public,anon;
grant execute on function public.nv_asset_restore(uuid) to authenticated;
-- Evidence referenced by a documented movement/split remains protected from storage cleanup.
create or replace function public.nv_photo_unreferenced(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select not exists(select 1 from public.nv_collections c where p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg']||array(select x||'.jpg' from unnest(c.extra_images) x)))
 and not exists(select 1 from public.nv_asset_trash t where t.restored_at is null and t.expires_at>now() and p_name=any(array[(t.snapshot->>'school_image')||'.jpg',(t.snapshot->>'asset_image')||'.jpg',(t.snapshot->>'asset_image2')||'.jpg',(t.snapshot->>'label_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(t.snapshot->'extra_images','[]')) x)))
 and not exists(select 1 from (select from_data snapshot from public.nv_asset_movements union all select before_data from public.nv_asset_splits) h
 where p_name=any(array[(h.snapshot->>'school_image')||'.jpg',(h.snapshot->>'asset_image')||'.jpg',(h.snapshot->>'asset_image2')||'.jpg',(h.snapshot->>'label_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(h.snapshot->'extra_images','[]')) x)))
$$;
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',38,'lifecycle_version',44,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo')) from public.nv_settings where id=1
$$;
notify pgrst,'reload schema';
commit;

-- NV45: explicit, independent documentation visibility. No role bypass.
begin;
create table if not exists public.nv_document_access45(
 user_id uuid primary key references auth.users(id) on delete cascade,
 guide boolean not null default false, releases boolean not null default false,
 updated_at timestamptz not null default now(), updated_by uuid
);
alter table public.nv_document_access45 enable row level security;
revoke all on public.nv_document_access45 from public, anon, authenticated;
create or replace function public.nv_document_access45() returns jsonb
language sql stable security definer set search_path=public as $$
 select jsonb_build_object('guide',coalesce(a.guide,false),'releases',coalesce(a.releases,false))
 from (select 1) x left join public.nv_document_access45 a
 on a.user_id=auth.uid() and public.nv_member()
$$;
create or replace function public.nv_document_set45(p_user uuid,p_guide boolean,p_releases boolean) returns void
language plpgsql security definer set search_path=public as $$
begin
 if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
 if p_guide is null or p_releases is null then raise exception 'boolean selection required'; end if;
 if not exists(select 1 from public.nv_staff where user_id=p_user) and not exists(select 1 from public.nv_employees where user_id=p_user) then raise exception 'user not found'; end if;
 insert into public.nv_document_access45(user_id,guide,releases,updated_by) values(p_user,p_guide,p_releases,auth.uid())
 on conflict(user_id) do update set guide=excluded.guide,releases=excluded.releases,updated_at=now(),updated_by=auth.uid();
end $$;
create or replace function public.nv_document_users45() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
 if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(to_jsonb(u)||jsonb_build_object('guide',coalesce(a.guide,false),'releases',coalesce(a.releases,false)) order by u.name,u.id)
 from (select user_id id,name,email,role from public.nv_staff
 union all select user_id,name,coalesce(email,''),'field' from public.nv_employees where user_id is not null and user_id not in(select user_id from public.nv_staff)) u
 left join public.nv_document_access45 a on a.user_id=u.id),'[]'::jsonb);
end $$;
create or replace function public.nv_staff_create45(p_email text,p_password text,p_name text,p_role text,p_guide boolean,p_releases boolean) returns uuid
language plpgsql security definer set search_path=public as $$
declare id uuid;
begin
 if (coalesce(p_guide,false) or coalesce(p_releases,false)) and not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
 id:=public.nv_staff_create(p_email,p_password,p_name,p_role);
 if public.nv_is_sys() then perform public.nv_document_set45(id,coalesce(p_guide,false),coalesce(p_releases,false)); end if;
 return id;
end $$;
create or replace function public.nv_emp_login45(p_emp text,p_password text,p_guide boolean,p_releases boolean) returns text
language plpgsql security definer set search_path=public as $$
declare result text; id uuid;
begin
 if (coalesce(p_guide,false) or coalesce(p_releases,false)) and not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
 result:=public.nv_emp_set_login(p_emp,p_password);
 select user_id into id from public.nv_employees where public.nv_employees.id=p_emp;
 if public.nv_is_sys() then perform public.nv_document_set45(id,coalesce(p_guide,false),coalesce(p_releases,false)); end if;
 return result;
end $$;
revoke all on function public.nv_document_access45(),public.nv_document_set45(uuid,boolean,boolean),public.nv_document_users45(),public.nv_staff_create45(text,text,text,text,boolean,boolean),public.nv_emp_login45(text,text,boolean,boolean) from public,anon;
grant execute on function public.nv_document_access45(),public.nv_document_set45(uuid,boolean,boolean),public.nv_document_users45(),public.nv_staff_create45(text,text,text,text,boolean,boolean),public.nv_emp_login45(text,text,boolean,boolean) to authenticated;
create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'role', case when public.nv_perm('edit') or public.nv_perm('catalog') or public.nv_perm('users') or public.nv_perm('settings') or public.nv_perm('review') then 'admin'
                 when public.nv_can_read() then 'reader' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'sys', public.nv_is_sys(),
    'doc_access',public.nv_document_access45(),
    'perms', case when public.nv_can_read() then (select coalesce(jsonb_agg(k), '[]') from unnest(array['view','edit','delete','users','settings','catalog','review','export','import','backup']) k where public.nv_perm(k))
                  when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan) from public.nv_subscription s where s.id = 1),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;
commit;

-- ===================== NV46 — building form per customer (= migrations/046_building_fields.sql) =====================
begin;
alter table public.nv_schools add column if not exists extra jsonb not null default '{}'::jsonb;
do $do$ begin
 if not exists(select 1 from pg_constraint where conname='nv_school_extra_v46' and conrelid='public.nv_schools'::regclass) then
  alter table public.nv_schools add constraint nv_school_extra_v46 check(jsonb_typeof(extra)='object' and pg_column_size(extra)<=16000);
 end if;
end $do$;
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site')) then raise exception 'unknown setting'; end if;
  -- the building form: {fields:{key:{on,l}}, extra:[{k,l,t,opts,req}]}, at most 40 own fields
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     -- «site» takes part only once it is set, like the client (Cloud.settingsOf)
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;
commit;

-- =====================================================================
-- NV51 (migration 048): exceptions, zone, rooms marked complete, «ops» settings
-- =====================================================================
-- NV51: field operations.
--  1) exceptions: an asset that could not be reached (exc_kind='access' + reason + photo, set by the supervisor with the record)
--     and a label that could not be stuck (label_check='fail' + label_note + label_photo, through nv_label_fail);
--  2) zone / department of the location (nv_collections.zone);
--  3) rooms marked complete by the supervisor (nv_room_done, written only through nv_room_mark);
--  4) settings key «ops» (daily target, zone field) in nv_settings_save;
--  5) quality page, approval photos and photo access know the exception photo.
begin;
alter table public.nv_collections add column if not exists zone text;
alter table public.nv_collections add column if not exists exc_kind text;
alter table public.nv_collections add column if not exists exc_reason text;
alter table public.nv_collections add column if not exists exc_photo text;
alter table public.nv_collections add column if not exists label_note text;
do $c$ begin alter table public.nv_collections add constraint nv_coll_exc_chk check (exc_kind is null or exc_kind in ('access')); exception when duplicate_object then null; end $c$;
do $c$ begin alter table public.nv_collections add constraint nv_coll_exc_len check (length(coalesce(exc_reason,''))<=500 and length(coalesce(label_note,''))<=500 and length(coalesce(zone,''))<=120); exception when duplicate_object then null; end $c$;
alter table public.nv_collections drop constraint if exists nv_coll_label_chk;
alter table public.nv_collections add constraint nv_coll_label_chk check (label_check is null or label_check in ('ok','unread','fail'));

-- the label fields (now with the note) are still «label only»: no change-log line, review kept
create or replace function public.nv_label_only(o public.nv_collections, n public.nv_collections) returns boolean language sql immutable as $$
  select (to_jsonb(o) - array['label_photo','label_at','label_by','label_check','label_printed_at','label_note','updated_at']) = (to_jsonb(n) - array['label_photo','label_at','label_by','label_check','label_printed_at','label_note','updated_at']) $$;

-- the change log also follows the zone and the access exception
create or replace function public.nv_coll_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare ch jsonb := '{}'; k text; o jsonb; n jsonb;
begin
  new.updated_at := now();
  if tg_op = 'UPDATE' and public.nv_label_only(old, new) then return new; end if;
  if not public.nv_perm('review') then
    if tg_op = 'INSERT' then new.review_status := null; new.review_note := ''; new.reviewed_at := null; new.reviewed_by := null;
    elsif public.nv_my_emp() is not null and not public.nv_can_read() then new.review_status := null; new.review_note := old.review_note; new.reviewed_at := old.reviewed_at; new.reviewed_by := old.reviewed_by;
    else new.review_status := old.review_status; new.review_note := old.review_note; new.reviewed_at := old.reviewed_at; new.reviewed_by := old.reviewed_by; end if;
  end if;
  if new.exc_kind is null then new.exc_reason := null; new.exc_photo := null; end if;
  if tg_op = 'UPDATE' and old.submitted_at is not null then
    o := to_jsonb(old); n := to_jsonb(new);
    for k in select unnest(array['category_id','type_id','condition_id','quantity','price','status','manufacturer','brand','model','capacity','serial','agency',
               'warranty','install_date','asad_country','lat','lng','asset_image','asset_image2','extra_images','parent_child','tag','notes','floor','room_number','room_name_id','employee_id','school_id','school_image',
               'zone','exc_kind','exc_reason','exc_photo']) loop
      if (o->k) is distinct from (n->k) then ch := ch || jsonb_build_object(k, jsonb_build_object('old', o->k, 'new', n->k)); end if;
    end loop;
    if ch <> '{}' then
      insert into public.nv_log(by, coll, school, emp, changes) values (case when public.nv_is_admin() then 'admin' else 'emp:'||coalesce(public.nv_my_emp(),'?') end,
        new.id, new.school_id, new.employee_id, ch);
    end if;
  end if;
  return new;
end $$;

-- a confirmed label clears an earlier «could not stick» note
create or replace function public.nv_label_confirm(p_id text, p_photo text, p_check text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c public.nv_collections; me text := public.nv_my_emp(); who text;
begin
  select * into c from public.nv_collections where id = p_id;
  if c.id is null then raise exception 'asset not found'; end if;
  if not (public.nv_perm('edit') or (me is not null and c.employee_id = me and public.nv_sub_ok())) then raise exception 'not allowed' using errcode = '42501'; end if;
  if c.submitted_at is null or c.type_id is null then raise exception 'asset not submitted'; end if;
  if coalesce(p_photo,'') = '' then raise exception 'label photo required'; end if;
  who := case when me is not null then 'emp:' || me else coalesce((select email from public.nv_staff where user_id = auth.uid()), 'admin') end;
  update public.nv_collections set label_photo = p_photo, label_at = now(), label_by = who, label_printed_at = coalesce(label_printed_at, now()), label_note = null,
    label_check = case when p_check = 'ok' then 'ok' else 'unread' end where id = p_id;
  return (select jsonb_build_object('label_at', label_at, 'label_by', label_by, 'label_check', label_check) from public.nv_collections where id = p_id);
end $$;
-- the label could not be stuck: a reason and a photo of the place, same rights as the confirmation
create or replace function public.nv_label_fail(p_id text, p_photo text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c public.nv_collections; me text := public.nv_my_emp(); who text;
begin
  select * into c from public.nv_collections where id = p_id;
  if c.id is null then raise exception 'asset not found'; end if;
  if not (public.nv_perm('edit') or (me is not null and c.employee_id = me and public.nv_sub_ok())) then raise exception 'not allowed' using errcode = '42501'; end if;
  if c.submitted_at is null or c.type_id is null then raise exception 'asset not submitted'; end if;
  if coalesce(p_photo,'') = '' then raise exception 'exception photo required'; end if;
  if length(trim(coalesce(p_reason,''))) = 0 or length(p_reason) > 500 then raise exception 'exception reason required'; end if;
  who := case when me is not null then 'emp:' || me else coalesce((select email from public.nv_staff where user_id = auth.uid()), 'admin') end;
  update public.nv_collections set label_photo = p_photo, label_at = now(), label_by = who, label_check = 'fail', label_note = trim(p_reason) where id = p_id;
  return (select jsonb_build_object('label_at', label_at, 'label_by', label_by, 'label_check', label_check) from public.nv_collections where id = p_id);
end $$;
revoke all on function public.nv_label_confirm(text,text,text), public.nv_label_fail(text,text,text), public.nv_label_only(public.nv_collections, public.nv_collections) from public, anon;
grant execute on function public.nv_label_confirm(text,text,text), public.nv_label_fail(text,text,text) to authenticated;

-- rooms marked complete
create table if not exists public.nv_room_done(
  id text primary key, school_id text not null references public.nv_schools(id) on delete cascade,
  floor text not null default '', room_number text not null default '', room_name_id text not null default '',
  employee_id text, done_at timestamptz not null default now(), done_by text not null default '');
create index if not exists nv_room_done_school on public.nv_room_done(school_id);
alter table public.nv_room_done enable row level security;
drop policy if exists p_nv_room_done_read on public.nv_room_done;
create policy p_nv_room_done_read on public.nv_room_done for select using (public.nv_can_read() or (employee_id is not null and employee_id = public.nv_my_emp()));
create or replace function public.nv_room_mark(p_school text, p_floor text, p_room text, p_name text, p_done boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare me text := public.nv_my_emp(); k text; who text;
begin
  if not (public.nv_perm('edit') or (me is not null and public.nv_emp_perm('collect') and public.nv_sub_ok()
          and exists(select 1 from public.nv_collections c where c.school_id = p_school and c.employee_id = me))) then raise exception 'not allowed' using errcode = '42501'; end if;
  if not exists(select 1 from public.nv_schools where id = p_school) then raise exception 'building not found'; end if;
  k := p_school || '|' || coalesce(p_floor,'') || '|' || coalesce(p_room,'') || '|' || coalesce(p_name,'');
  if not coalesce(p_done,false) then delete from public.nv_room_done where id = k and (public.nv_perm('edit') or employee_id = me); return jsonb_build_object('id', k, 'done', false); end if;
  who := case when me is not null then 'emp:' || me else coalesce((select email from public.nv_staff where user_id = auth.uid()), 'admin') end;
  insert into public.nv_room_done(id, school_id, floor, room_number, room_name_id, employee_id, done_at, done_by)
    values (k, p_school, coalesce(p_floor,''), coalesce(p_room,''), coalesce(p_name,''), me, now(), who)
    on conflict (id) do update set done_at = now(), done_by = excluded.done_by, employee_id = coalesce(excluded.employee_id, public.nv_room_done.employee_id);
  return jsonb_build_object('id', k, 'done', true, 'done_at', now());
end $$;
revoke all on function public.nv_room_mark(text,text,text,text,boolean) from public, anon;
grant execute on function public.nv_room_mark(text,text,text,text,boolean) to authenticated;
grant select on public.nv_room_done to authenticated;

-- the exception photo is readable / protected like the other photos
create or replace function public.nv_photo_read(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select public.nv_member() and exists(select 1 from public.nv_collections c where
   (public.nv_can_read() or c.employee_id=public.nv_my_emp()) and
   p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg',c.exc_photo||'.jpg']||
     array(select x||'.jpg' from unnest(c.extra_images) x)))
$$;
create or replace function public.nv_photo_unreferenced(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select not exists(select 1 from public.nv_collections c where p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg',c.exc_photo||'.jpg']||array(select x||'.jpg' from unnest(c.extra_images) x)))
 and not exists(select 1 from public.nv_asset_trash t where t.restored_at is null and t.expires_at>now() and p_name=any(array[(t.snapshot->>'school_image')||'.jpg',(t.snapshot->>'asset_image')||'.jpg',(t.snapshot->>'asset_image2')||'.jpg',(t.snapshot->>'label_photo')||'.jpg',(t.snapshot->>'exc_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(t.snapshot->'extra_images','[]')) x)))
 and not exists(select 1 from (select from_data snapshot from public.nv_asset_movements union all select before_data from public.nv_asset_splits) h
 where p_name=any(array[(h.snapshot->>'school_image')||'.jpg',(h.snapshot->>'asset_image')||'.jpg',(h.snapshot->>'asset_image2')||'.jpg',(h.snapshot->>'label_photo')||'.jpg',(h.snapshot->>'exc_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(h.snapshot->'extra_images','[]')) x)))
$$;

-- the serial check also returns the record number, so the page formats the label with the customer's own format
create or replace function public.nv_serial_dupes(p_serial text, p_id text default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('label', '101' || lpad(c.no::text, 8, '0'), 'no', c.no, 'school', s.name, 'mine', c.employee_id = public.nv_my_emp()) order by c.no), '[]')
  from (select * from public.nv_collections c0
         where public.nv_member() and length(regexp_replace(upper(coalesce(p_serial,'')), '[^A-Z0-9]', '', 'g')) >= 4 and c0.id is distinct from p_id and c0.type_id is not null
           and regexp_replace(upper(c0.serial), '[^A-Z0-9]', '', 'g') = regexp_replace(upper(p_serial), '[^A-Z0-9]', '', 'g') limit 5) c
  left join public.nv_schools s on s.id = c.school_id $$;
revoke all on function public.nv_serial_dupes(text,text) from public, anon;
grant execute on function public.nv_serial_dupes(text,text) to authenticated;

-- an approval path that requires photos accepts the exception photo of an unreachable asset
create or replace function public.nv_approval_act(p_asset text,p_revision bigint,p_action text,p_note text default '',p_request uuid default gen_random_uuid())
returns jsonb language plpgsql security definer set search_path=public as $$
declare c public.nv_collections; r public.nv_approval_runs; p public.nv_approval_paths; who text; final_stage boolean;
begin
 if not public.nv_perm('review') then raise exception 'review permission required' using errcode='42501';end if;
 select * into c from public.nv_collections where id=p_asset for update;
 if c.id is null then raise exception 'asset not found';end if;
 select * into r from public.nv_approval_runs where asset_id=p_asset for update;
 if r.asset_id is null then raise exception 'inventory has not been submitted';end if;
 if exists(select 1 from public.nv_approval_events where request_id=p_request and asset_id=p_asset and actor=auth.uid()) then return to_jsonb(r);end if;
 if r.revision is distinct from p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest approval state';end if;
 select * into p from public.nv_approval_paths where id=r.path_id;
 if r.status<>'pending' then raise exception 'inventory is not waiting for approval';end if;
 if not coalesce(public.nv_approval_stage_allowed(p.stages->r.stage_index),false) then raise exception 'this stage is assigned to another approver' using errcode='42501';end if;
 if p_action not in('approve','return') or p_action is null then raise exception 'invalid approval action';end if;
 if length(coalesce(p_note,''))>2000 or (p_action='return' and length(trim(coalesce(p_note,'')))=0) then raise exception 'return reason is required (maximum 2000 characters)';end if;
 final_stage:=r.stage_index+1>=jsonb_array_length(p.stages);
 if p_action='approve' and final_stage then
  if coalesce((p.requirements->>'photos')::boolean,false) and (not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=case when c.exc_kind='access' then c.exc_photo else c.asset_image end||'.jpg')) then raise exception 'required asset photos are missing';end if;
  if coalesce((p.requirements->>'serial')::boolean,false) and lower(trim(coalesce(c.serial,''))) in('','n/a','na','none','unknown','غير متوفر','لا يوجد','بدون') then raise exception 'serial number required';end if;
  if coalesce((p.requirements->>'review')::boolean,false) and c.review_status is distinct from 'ok' then raise exception 'photo review must be completed';end if;
 end if;
 who:=coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin');
 insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision,request_id)
 values(p_asset,auth.uid(),who,p_action,r.path_id,r.stage_index,trim(coalesce(p_note,'')),r.revision+1,p_request);
 update public.nv_approval_runs set
  status=case when p_action='return' then 'returned' when final_stage then 'approved' else 'pending' end,
  stage_index=case when p_action='approve' and not final_stage then stage_index+1 else stage_index end,
  last_note=trim(coalesce(p_note,'')),revision=revision+1,updated_at=now() where asset_id=p_asset returning * into r;
 return to_jsonb(r);
end $$;
revoke all on function public.nv_approval_act(text,bigint,text,text,uuid) from public,anon;
grant execute on function public.nv_approval_act(text,bigint,text,text,uuid) to authenticated;

-- «جودة البيانات»: exceptions are counted and filtered (issue 'exceptions'); an unreachable asset is judged by its exception photo
create or replace function public.nv_quality_page(p_school text default null,p_employee text default null,p_issue text default 'all',p_query text default '',p_offset int default 0,p_limit int default 50)
returns jsonb language sql stable security definer set search_path=public as $$
 with visible as (
  select c.*,s.name as building_name,e.name as employee_name,t.ar as type_name,r.status as approval_status
  from public.nv_collections c left join public.nv_schools s on s.id=c.school_id
  left join public.nv_employees e on e.id=c.employee_id left join public.nv_types t on t.id=c.type_id
  left join public.nv_approval_runs r on r.asset_id=c.id
  where c.submitted_at is not null and c.type_id is not null and (public.nv_can_read() or c.employee_id=public.nv_my_emp())
   and (p_school is null or c.school_id=p_school) and (p_employee is null or c.employee_id=p_employee)
   and (coalesce(p_query,'')='' or strpos(lower(concat_ws(' ',c.no::text,c.serial,c.brand,c.model,s.name,t.ar)),lower(p_query))>0)
 ), flags as (
  select v.*,not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=case when v.exc_kind='access' then v.exc_photo else v.asset_image end||'.jpg') as missing_photo,
   (v.exc_kind is not null or v.label_check='fail') as has_exception,
   not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=v.asset_image2||'.jpg') as missing_nameplate,
   lower(trim(coalesce(v.serial,''))) in('','n/a','na','none','unknown','غير متوفر','لا يوجد','بدون') as missing_serial,
   v.review_status is distinct from 'ok' as missing_review from visible v
 ), chosen as (
  select * from flags where case p_issue
   when 'photos' then missing_photo when 'serial' then missing_serial when 'review' then missing_review
   when 'approval' then approval_status is distinct from 'approved' when 'returned' then review_status='returned' or approval_status='returned'
   when 'exceptions' then has_exception when 'complete' then not(missing_photo or missing_serial or missing_review)
   when 'all_assets' then true else missing_photo or missing_serial or missing_review end
 ), paged as (select * from chosen order by no,id offset greatest(coalesce(p_offset,0),0) limit least(greatest(coalesce(p_limit,50),1),200))
 select jsonb_build_object('checked_at',now(),'source','server','scope_total',(select count(*) from flags),
  'with_issues',(select count(*) from flags where missing_photo or missing_serial or missing_review),
  'photos',(select count(*) from flags where missing_photo),'serial',(select count(*) from flags where missing_serial),
  'review',(select count(*) from flags where missing_review),'approval',(select count(*) from flags where approval_status is distinct from 'approved'),
  'exceptions',(select count(*) from flags where has_exception),
  'filtered_total',(select count(*) from chosen),'items',coalesce((select jsonb_agg(to_jsonb(p) order by p.no,p.id) from paged p),'[]'))
$$;
revoke all on function public.nv_quality_page(text,text,text,text,int,int) from public,anon;
grant execute on function public.nv_quality_page(text,text,text,text,int,int) to authenticated;

-- settings key «ops» (sent only once set, like «site»)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops')) then raise exception 'unknown setting'; end if;
  -- the building form: {fields:{key:{on,l}}, extra:[{k,l,t,opts,req}]}, at most 40 own fields
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  -- NV51 «ops»: {target: assets per supervisor per day, zone: {on, l}}
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     -- «site» takes part only once it is set, like the client (Cloud.settingsOf)
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/049_admin_docs.sql
-- ============================================================
-- NV54: the system Admin always sees «دليل المنصة» and «الإصدارات والفحص»; other accounts keep their own grant (NV45).
create or replace function public.nv_document_access45() returns jsonb
language sql stable security definer set search_path=public as $$
 select case when public.nv_is_sys() then jsonb_build_object('guide',true,'releases',true)
  else jsonb_build_object('guide',coalesce(a.guide,false),'releases',coalesce(a.releases,false)) end
 from (select 1) x left join public.nv_document_access45 a
 on a.user_id=auth.uid() and public.nv_member()
$$;
revoke all on function public.nv_document_access45() from public,anon;
grant execute on function public.nv_document_access45() to authenticated;

-- ============================================================
-- migrations/050_ai_assistant.sql
-- ============================================================
-- NV55: «مساعدك الذكي» (AI assistant).
--  1) settings key «ai» {on, daily} in nv_settings_save (sent only once set, like «site» / «ops»);
--  2) nv_ai_usage + nv_ai_take(kind): the Edge Function «solvix-ai» calls it (as the signed-in user) before every request:
--     the assistant must be switched on, the subscription running (the system Admin is exempt) and the user under his daily limit.
--  The Anthropic API key lives only in the Edge Function secrets (ANTHROPIC_API_KEY), never in the database or a page.
begin;
create table if not exists public.nv_ai_usage(
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null,
  n int not null default 0,
  chat int not null default 0,
  asset int not null default 0,
  primary key(user_id,day)
);
alter table public.nv_ai_usage enable row level security;
revoke all on public.nv_ai_usage from public,anon,authenticated;

create or replace function public.nv_ai_take(p_kind text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare cfg jsonb; lim int; v_n int; today date:=(now() at time zone 'Asia/Riyadh')::date;
begin
  if auth.uid() is null or not public.nv_member() then raise exception 'not allowed' using errcode='42501'; end if;
  if p_kind is null or p_kind not in ('chat','asset') then raise exception 'invalid kind'; end if;
  select data->'ai' into cfg from public.nv_settings where id=1;
  if cfg is null or jsonb_typeof(cfg)<>'object' or coalesce((cfg->>'on')::boolean,false) is false then raise exception 'ai disabled' using errcode='42501'; end if;
  if not public.nv_sub_ok() and not public.nv_is_sys() then raise exception 'subscription ended' using errcode='42501'; end if;
  lim:=greatest(1,least(1000,coalesce(nullif(cfg->>'daily','')::int,50)));
  insert into public.nv_ai_usage(user_id,day,n,chat,asset) values(auth.uid(),today,1,(p_kind='chat')::int,(p_kind='asset')::int)
  on conflict(user_id,day) do update set n=nv_ai_usage.n+1,chat=nv_ai_usage.chat+(p_kind='chat')::int,asset=nv_ai_usage.asset+(p_kind='asset')::int
  returning n into v_n;
  -- over the limit: the exception rolls the increment back
  if v_n>lim then raise exception 'ai limit reached' using errcode='42501'; end if;
  return jsonb_build_object('used',v_n,'limit',lim);
end $$;
revoke all on function public.nv_ai_take(text) from public,anon;
grant execute on function public.nv_ai_take(text) to authenticated;

-- usage for the management (perm view): per user and day, the last N days
create or replace function public.nv_ai_usage_report(p_days int default 30) returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_perm('view') then raise exception 'not allowed' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('day',u.day,'n',u.n,'chat',u.chat,'asset',u.asset,
      'name',coalesce(e.name,s.email,''),'kind',case when e.id is not null then 'field' else 'staff' end) order by u.day desc,u.n desc)
    from public.nv_ai_usage u left join public.nv_employees e on e.user_id=u.user_id left join public.nv_staff s on s.user_id=u.user_id
    where u.day>=(now() at time zone 'Asia/Riyadh')::date-greatest(1,least(366,coalesce(p_days,30)))),'[]'::jsonb);
end $$;
revoke all on function public.nv_ai_usage_report(int) from public,anon;
grant execute on function public.nv_ai_usage_report(int) to authenticated;

-- settings key «ai» (sent only once set)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  -- NV55 «ai»: {on: boolean, daily: requests per user per day}
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;
-- NV55: which upgrades this database has (the «حالة قاعدة البيانات» card in «إدارة النظام»). Each item checks the object the upgrade adds.
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare fn text:=''; q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','050','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;

notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/051_live_presence.sql
-- ============================================================
-- NV56: live monitoring of the field supervisors («المتابعة المباشرة»).
--  The field app sends a short heartbeat (nv_presence_ping) when the page changes and every 2 minutes while open:
--  the building / floor / room it is on, the page, how many changes wait on the phone, the app version.
--  nv_presence_list() (perm view) returns every active supervisor with his last heartbeat, today's assets and his last asset time.
begin;
create table if not exists public.nv_presence(
  emp_id text primary key references public.nv_employees(id) on delete cascade,
  user_id uuid,
  at timestamptz not null default now(),
  school_id text,
  floor text,
  room text,
  page text,
  pending int not null default 0,
  version text,
  updated_at timestamptz not null default now()
);
alter table public.nv_presence enable row level security;
revoke all on public.nv_presence from public,anon,authenticated;

create or replace function public.nv_presence_ping(p jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare e text:=public.nv_my_emp();
begin
  if e is null then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid presence'; end if;
  insert into public.nv_presence(emp_id,user_id,at,school_id,floor,room,page,pending,version,updated_at)
  values(e,auth.uid(),now(),left(nullif(p->>'school',''),80),left(nullif(p->>'floor',''),60),left(nullif(p->>'room',''),80),left(nullif(p->>'page',''),40),
    greatest(0,least(100000,coalesce(nullif(p->>'pending','')::int,0))),left(nullif(p->>'version',''),20),now())
  on conflict(emp_id) do update set user_id=excluded.user_id,at=now(),school_id=excluded.school_id,floor=excluded.floor,room=excluded.room,page=excluded.page,
    pending=excluded.pending,version=excluded.version,updated_at=now();
end $$;
revoke all on function public.nv_presence_ping(jsonb) from public,anon;
grant execute on function public.nv_presence_ping(jsonb) to authenticated;

create or replace function public.nv_presence_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare today date:=(now() at time zone 'Asia/Riyadh')::date;
begin
  if not public.nv_perm('view') then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('now',now(),'items',coalesce((select jsonb_agg(jsonb_build_object(
      'emp',e.id,'name',e.name,'number',e.number,'login',e.user_id is not null,
      'at',p.at,'school_id',p.school_id,'school',s.name,'floor',p.floor,'room',p.room,'page',p.page,'pending',coalesce(p.pending,0),'version',p.version,
      'today',coalesce(t.n,0),'last_asset',t.last,'last_school',ls.name) order by p.at desc nulls last,e.name)
    from public.nv_employees e
    left join public.nv_presence p on p.emp_id=e.id
    left join public.nv_schools s on s.id=p.school_id
    left join lateral (select count(*) filter (where (c.submitted_at at time zone 'Asia/Riyadh')::date=today and c.type_id is not null) n,max(c.submitted_at) last
      from public.nv_collections c where c.employee_id=e.id) t on true
    left join lateral (select s2.name from public.nv_collections c2 join public.nv_schools s2 on s2.id=c2.school_id where c2.employee_id=e.id and c2.submitted_at is not null order by c2.submitted_at desc limit 1) ls on true
    where coalesce(e.archived,false)=false and (e.user_id is not null or p.emp_id is not null)),'[]'::jsonb));
end $$;
revoke all on function public.nv_presence_list() from public,anon;
grant execute on function public.nv_presence_list() to authenticated;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','051','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/052_project_reset.sql
-- ============================================================
-- NV57: «حذف الاشتراك وكل بياناته» — the system Admin empties this project for a new customer.
-- Deletes every building, asset (with its history, trash, approvals, inventory cycles, rooms, labels), field supervisor and
-- management account (except the system Admins) with their sign-ins, AI usage and login history; resets the subscription
-- (customer, dates, limits, log) and, when p_settings, the customer's own settings (name, logo, e-mail, building form, room templates,
-- label texts and logo). Kept: the asset catalog, room names, conditions, approval paths, platform settings (AI, photo distance), the audit log.
-- The photos in storage are removed by the page afterwards (Supabase refuses SQL deletes in storage), all of them now unreferenced.
-- One transaction: anything that fails rolls everything back.
begin;
create or replace function public.nv_project_reset(p_confirm text,p_settings boolean default true) returns jsonb
language plpgsql security definer set search_path=public,auth as $$
declare s public.nv_subscription; uids uuid[]; n jsonb; seq text; d jsonb;
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
  select * into s from public.nv_subscription where id=1 for update;
  if coalesce(btrim(p_confirm),'')<>coalesce(nullif(btrim(s.customer),''),'حذف') then raise exception 'confirmation does not match'; end if;
  n:=jsonb_build_object('customer',s.customer,
    'schools',(select count(*) from public.nv_schools),
    'assets',(select count(*) from public.nv_collections where type_id is not null),
    'field',(select count(*) from public.nv_employees where not archived),
    'staff',(select count(*) from public.nv_staff where role<>'sysadmin'));
  -- sign-ins to remove: field supervisors and management accounts, never a system Admin (nor the caller)
  select coalesce(array_agg(distinct u),'{}') into uids from (
    select user_id u from public.nv_employees where user_id is not null
    union select user_id from public.nv_staff where role<>'sysadmin') x
  where u is not null and u<>auth.uid() and not exists(select 1 from public.nv_staff a where a.user_id=x.u and a.role='sysadmin');
  perform set_config('solvix.delete_reason','حذف الاشتراك وكل بياناته (مدير النظام)',true);
  -- asset history first, then the assets, then what the delete trigger wrote
  delete from public.nv_approval_events; delete from public.nv_approval_runs;
  delete from public.nv_inventory_observations; delete from public.nv_inventory_events; delete from public.nv_inventory_cycles; delete from public.nv_inventory_plans;
  delete from public.nv_asset_movements; delete from public.nv_asset_splits; delete from public.nv_piece_identity;
  delete from public.nv_collections;
  delete from public.nv_asset_trash; delete from public.nv_log; delete from public.nv_room_done; delete from public.nv_presence;
  delete from public.nv_schools;
  delete from public.nv_employees;
  delete from public.nv_staff where role<>'sysadmin';
  delete from public.nv_login_history where actor=any(uids);
  delete from public.nv_mail_rate; delete from public.nv_reminder_claims;
  delete from public.nv_ai_usage;
  delete from auth.users where id=any(uids);
  -- asset numbers start again at 1
  seq:=pg_get_serial_sequence('public.nv_collections','no');
  if seq is not null then execute format('alter sequence %s restart with 1',seq); end if;
  update public.nv_subscription set customer='',plan='trial',starts_at=null,ends_at=null,grace_days=7,max_schools=null,max_field=null,max_staff=null,max_assets=null,notes='',updated_at=now(),updated_by=auth.uid()::text where id=1;
  delete from public.nv_sub_log;
  insert into public.nv_sub_log(by,action,data) values(auth.uid()::text,'reset',n);
  if coalesce(p_settings,true) then
    select data into d from public.nv_settings where id=1 for update;
    d:=coalesce(d,'{}'::jsonb);
    d:=jsonb_build_object('app_name','Solvix','admin_email','','logo',null,'room_tpl',null)
       ||case when jsonb_typeof(d->'geo')='object' then jsonb_build_object('geo',d->'geo') else '{}'::jsonb end
       ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
       ||case when jsonb_typeof(d->'label')='object' then jsonb_build_object('label',(d->'label')-'logo'-'ar'-'en'-'fmt') else '{}'::jsonb end;
    update public.nv_settings set data=d,updated_at=now() where id=1;
  end if;
  insert into public.nv_audit(actor,table_name,operation,row_id,old_data,new_data) values(auth.uid(),'project','RESET','1',n,jsonb_build_object('settings',coalesce(p_settings,true)));
  return n||jsonb_build_object('ok',true,'logins',coalesce(array_length(uids,1),0));
end $$;
revoke all on function public.nv_project_reset(text,boolean) from public,anon;
grant execute on function public.nv_project_reset(text,boolean) to authenticated;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','052','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/053_leads.sql
-- ============================================================
-- NV58: the public front page of Solvix (for visitors who are not signed in).
--  1) nv_leads + nv_lead_new(p): a visitor's «اطلب عرضاً / تجربة» request, sent with the site's public key (anon), checked and rate limited;
--  2) nv_leads_list / nv_lead_set: the system Admin follows the requests («طلبات العملاء»);
--  3) settings key «contact» {company, phone, whatsapp, email} (nv_settings_save) shown on the front page through nv_public_settings.
begin;
create table if not exists public.nv_leads(
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  name text not null, company text not null default '', phone text not null, email text not null default '', city text not null default '',
  buildings int, assets int, message text not null default '', source text not null default 'site',
  status text not null default 'new' check(status in('new','contacted','won','lost')),
  note text not null default '', handled_by uuid, handled_at timestamptz
);
create index if not exists nv_leads_created on public.nv_leads(created_at desc);
alter table public.nv_leads enable row level security;
revoke all on public.nv_leads from public,anon,authenticated;

create or replace function public.nv_lead_new(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_name text:=btrim(coalesce(p->>'name','')); v_phone text:=regexp_replace(coalesce(p->>'phone',''),'[^0-9+]','','g');
  v_email text:=lower(btrim(coalesce(p->>'email',''))); v_id uuid; b int; a int;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid request'; end if;
  -- a filled honeypot field means a bot: accept silently, store nothing
  if coalesce(p->>'website','')<>'' then return jsonb_build_object('ok',true); end if;
  if length(v_name)<2 or length(v_name)>120 then raise exception 'name required'; end if;
  if length(regexp_replace(v_phone,'[^0-9]','','g')) not between 7 and 16 then raise exception 'phone required'; end if;
  if v_email<>'' and (length(v_email)>160 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'invalid email'; end if;
  if (select count(*) from public.nv_leads where created_at>now()-interval '1 day' and (phone=v_phone or (v_email<>'' and email=v_email)))>=3 then raise exception 'too many requests'; end if;
  if (select count(*) from public.nv_leads where created_at>now()-interval '1 hour')>=60 then raise exception 'busy'; end if;
  b:=case when coalesce(p->>'buildings','') ~ '^\d{1,6}$' then (p->>'buildings')::int end;
  a:=case when coalesce(p->>'assets','') ~ '^\d{1,8}$' then (p->>'assets')::int end;
  insert into public.nv_leads(name,company,phone,email,city,buildings,assets,message,source)
  values(v_name,left(btrim(coalesce(p->>'company','')),160),v_phone,v_email,left(btrim(coalesce(p->>'city','')),80),b,a,left(btrim(coalesce(p->>'message','')),2000),left(coalesce(nullif(p->>'source',''),'site'),40))
  returning id into v_id;
  return jsonb_build_object('ok',true,'id',v_id);
end $$;
revoke all on function public.nv_lead_new(jsonb) from public;
grant execute on function public.nv_lead_new(jsonb) to anon,authenticated;

create or replace function public.nv_leads_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(l) order by l.created_at desc) from (select * from public.nv_leads order by created_at desc limit 1000) l),'[]'::jsonb);
end $$;
revoke all on function public.nv_leads_list() from public,anon;
grant execute on function public.nv_leads_list() to authenticated;

create or replace function public.nv_lead_set(p_id uuid,p_status text,p_note text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode='42501'; end if;
  if p_status not in('new','contacted','won','lost') then raise exception 'invalid status'; end if;
  update public.nv_leads set status=p_status,note=left(coalesce(p_note,''),2000),handled_by=auth.uid(),handled_at=now() where id=p_id;
  if not found then raise exception 'request not found'; end if;
end $$;
revoke all on function public.nv_lead_set(uuid,text,text) from public,anon;
grant execute on function public.nv_lead_set(uuid,text,text) to authenticated;

-- the front page reads the contact details with the public key
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',38,'lifecycle_version',44,'leads',true,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo',
   'contact',case when jsonb_typeof(data->'contact')='object' then data->'contact' else null end)) from public.nv_settings where id=1
$$;
revoke all on function public.nv_public_settings() from public;
grant execute on function public.nv_public_settings() to anon,authenticated;

-- settings key «contact» (sent only once set)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  -- NV58 «contact»: {company, phone, whatsapp, email}
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','053','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/054_alerts_reports.sql
-- ============================================================
-- NV65: alerts and reports.
--  1) upload errors in live monitoring: the field app sends the last upload error with its heartbeat (nv_presence.err / err_since),
--     «المتابعة المباشرة» lists every supervisor whose phone cannot upload and why;
--  2) a mail for every new customer request: nv_lead_mail_claim(id) (service role only, used by the solvix-mail function) hands out
--     a request at most once, within 30 minutes of its creation, with the recipients (system Admins + the contact e-mail of the settings);
--  3) the weekly progress report by e-mail: settings key «report» {weekly, day 0–6 (0 = Sunday), to}; nv_weekly_report() builds the
--     numbers, nv_weekly_due() says whether this week's report is due, nv_report_claim / nv_report_mark send it once (service role only).
begin;
-- (1)
alter table public.nv_presence add column if not exists err text;
alter table public.nv_presence add column if not exists err_since timestamptz;
create or replace function public.nv_presence_ping(p jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare e text:=public.nv_my_emp(); v_err text;
begin
  if e is null then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid presence'; end if;
  v_err:=left(nullif(btrim(coalesce(p->>'err','')),''),300);
  insert into public.nv_presence(emp_id,user_id,at,school_id,floor,room,page,pending,version,err,err_since,updated_at)
  values(e,auth.uid(),now(),left(nullif(p->>'school',''),80),left(nullif(p->>'floor',''),60),left(nullif(p->>'room',''),80),left(nullif(p->>'page',''),40),
    greatest(0,least(100000,coalesce(nullif(p->>'pending','')::int,0))),left(nullif(p->>'version',''),20),v_err,case when v_err is null then null else now() end,now())
  on conflict(emp_id) do update set user_id=excluded.user_id,at=now(),school_id=excluded.school_id,floor=excluded.floor,room=excluded.room,page=excluded.page,
    pending=excluded.pending,version=excluded.version,err=excluded.err,
    err_since=case when excluded.err is null then null when nv_presence.err is null then now() else coalesce(nv_presence.err_since,now()) end,updated_at=now();
end $$;
revoke all on function public.nv_presence_ping(jsonb) from public,anon;
grant execute on function public.nv_presence_ping(jsonb) to authenticated;

create or replace function public.nv_presence_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare today date:=(now() at time zone 'Asia/Riyadh')::date;
begin
  if not public.nv_perm('view') then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('now',now(),'items',coalesce((select jsonb_agg(jsonb_build_object(
      'emp',e.id,'name',e.name,'number',e.number,'login',e.user_id is not null,
      'at',p.at,'school_id',p.school_id,'school',s.name,'floor',p.floor,'room',p.room,'page',p.page,'pending',coalesce(p.pending,0),'version',p.version,
      'err',p.err,'err_since',p.err_since,
      'today',coalesce(t.n,0),'last_asset',t.last,'last_school',ls.name) order by p.at desc nulls last,e.name)
    from public.nv_employees e
    left join public.nv_presence p on p.emp_id=e.id
    left join public.nv_schools s on s.id=p.school_id
    left join lateral (select count(*) filter (where (c.submitted_at at time zone 'Asia/Riyadh')::date=today and c.type_id is not null) n,max(c.submitted_at) last
      from public.nv_collections c where c.employee_id=e.id) t on true
    left join lateral (select s2.name from public.nv_collections c2 join public.nv_schools s2 on s2.id=c2.school_id where c2.employee_id=e.id and c2.submitted_at is not null order by c2.submitted_at desc limit 1) ls on true
    where coalesce(e.archived,false)=false and (e.user_id is not null or p.emp_id is not null)),'[]'::jsonb));
end $$;
revoke all on function public.nv_presence_list() from public,anon;
grant execute on function public.nv_presence_list() to authenticated;

-- (2)
alter table public.nv_leads add column if not exists mailed_at timestamptz;
create or replace function public.nv_lead_mail_claim(p_id uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_leads; d jsonb; rc jsonb;
begin
  update public.nv_leads set mailed_at=now() where id=p_id and mailed_at is null and created_at>now()-interval '30 minutes' returning * into r;
  if r.id is null then return null; end if;
  select data into d from public.nv_settings where id=1;
  select coalesce(jsonb_agg(distinct x),'[]'::jsonb) into rc from (
    select lower(email) x from public.nv_staff where active and role='sysadmin' and coalesce(email,'')<>''
    union select lower(btrim(d->'contact'->>'email')) where coalesce(btrim(d->'contact'->>'email'),'')<>'') q;
  return to_jsonb(r)||jsonb_build_object('to',rc,'app',coalesce(nullif(d->>'app_name',''),'Solvix'));
end $$;
revoke all on function public.nv_lead_mail_claim(uuid) from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_lead_mail_claim(uuid) to service_role'; exception when undefined_object then null; end $g$;

-- (3)
create table if not exists public.nv_report_sent(key text primary key, status text not null default 'sending', at timestamptz not null default now(), recipients jsonb);
alter table public.nv_report_sent enable row level security;
revoke all on public.nv_report_sent from public,anon,authenticated;

create or replace function public.nv_weekly_report() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare t0 timestamptz:=now()-interval '7 days'; t1 timestamptz:=now()-interval '14 days'; d jsonb;
begin
  select data into d from public.nv_settings where id=1;
  return jsonb_build_object(
    'app',coalesce(nullif(d->>'app_name',''),'Solvix'),'from',t0,'to',now(),
    'buildings',(select count(*) from public.nv_schools),
    'done',(select count(*) from public.nv_schools where completed_at is not null),
    'done_week',(select count(*) from public.nv_schools where completed_at>=t0),
    'started',(select count(*) from public.nv_schools s where s.completed_at is null and exists(select 1 from public.nv_collections c where c.school_id=s.id and c.submitted_at is not null)),
    'assets',(select count(*) from public.nv_collections where submitted_at is not null and type_id is not null),
    'week',(select count(*) from public.nv_collections where submitted_at>=t0 and type_id is not null),
    'prev',(select count(*) from public.nv_collections where submitted_at>=t1 and submitted_at<t0 and type_id is not null),
    'exceptions',(select count(*) from public.nv_collections where submitted_at>=t0 and (exc_kind is not null or label_check='fail')),
    'pending_review',(select count(*) from public.nv_collections where submitted_at is not null and type_id is not null and review_status is null),
    'returned',(select count(*) from public.nv_collections where review_status='returned'),
    'labels',(select count(*) from public.nv_collections where type_id is not null and label_check in ('ok','unread')),
    'supervisors',coalesce((select jsonb_agg(x order by (x->>'n')::int desc) from (
       select jsonb_build_object('name',e.name,'n',count(*),'buildings',count(distinct c.school_id)) x
       from public.nv_collections c join public.nv_employees e on e.id=c.employee_id
       where c.submitted_at>=t0 and c.type_id is not null group by e.id,e.name order by count(*) desc limit 10) q),'[]'::jsonb));
end $$;
revoke all on function public.nv_weekly_report() from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_weekly_report() to service_role'; exception when undefined_object then null; end $g$;

-- who receives the report: owners and project managers with an e-mail, plus «report.to»; else «بريد المستلمين»
create or replace function public.nv_weekly_recipients() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare d jsonb; r jsonb;
begin
  select data into d from public.nv_settings where id=1;
  select coalesce(jsonb_agg(distinct x),'[]'::jsonb) into r from (
    select lower(email) x from public.nv_staff where active and role in ('owner','manager','admin') and coalesce(email,'')<>'' and email not like '%@novaro.local'
    union select lower(btrim(t)) from regexp_split_to_table(coalesce(d->'report'->>'to',''),'[,;[:space:]]+') t where btrim(t)<>'') q;
  if jsonb_array_length(r)=0 then
    select coalesce(jsonb_agg(distinct lower(btrim(t))),'[]'::jsonb) into r from regexp_split_to_table(coalesce(d->>'admin_email',''),'[,;[:space:]]+') t where btrim(t)<>'';
  end if;
  return r;
end $$;
revoke all on function public.nv_weekly_recipients() from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_weekly_recipients() to service_role'; exception when undefined_object then null; end $g$;

-- this week's report is due when it is switched on, today is the chosen day (Riyadh time) and it was not sent this week
create or replace function public.nv_weekly_due() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare d jsonb; k text:='week:'||to_char(now() at time zone 'Asia/Riyadh','IYYY-IW');
begin
  select data into d from public.nv_settings where id=1;
  if coalesce((d->'report'->>'weekly')::boolean,false) is not true then return null; end if;
  if extract(dow from now() at time zone 'Asia/Riyadh')::int<>coalesce(nullif(d->'report'->>'day','')::int,0) then return null; end if;
  if exists(select 1 from public.nv_report_sent where key=k and status='sent') then return null; end if;
  return jsonb_build_object('key',k,'report',public.nv_weekly_report(),'to',public.nv_weekly_recipients());
end $$;
revoke all on function public.nv_weekly_due() from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_weekly_due() to service_role'; exception when undefined_object then null; end $g$;

-- one sender at a time per key (a claim is released after 10 minutes if the send did not finish)
create or replace function public.nv_report_claim(p_key text) returns boolean
language plpgsql security definer set search_path=public as $$
declare n int;
begin
  insert into public.nv_report_sent(key,status,at) values(left(p_key,80),'sending',now())
  on conflict(key) do update set status='sending',at=now() where nv_report_sent.status='sending' and nv_report_sent.at<now()-interval '10 minutes';
  get diagnostics n=row_count;return n=1;
end $$;
create or replace function public.nv_report_mark(p_key text,p_to jsonb) returns void
language sql security definer set search_path=public as $$
  update public.nv_report_sent set status='sent',at=now(),recipients=p_to where key=left(p_key,80) $$;
revoke all on function public.nv_report_claim(text),public.nv_report_mark(text,jsonb) from public,anon,authenticated;
do $g$ begin execute 'grant execute on function public.nv_report_claim(text),public.nv_report_mark(text,jsonb) to service_role'; exception when undefined_object then null; end $g$;

-- settings key «report» (sent only once set)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  -- NV65 «report»: {weekly, day, to}
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','054','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/055_reconcile.sql
-- ============================================================
-- NV66: «مطابقة الحصر الميداني مع سجل الأصول» — built on the NV44 inventory plans / cycles (needs 044 and 054).
--  A plan marked «جلسة مطابقة» (recon) with an optional asset category: starting it snapshots the approved register of that building +
--  category (nv_inventory_cycles.expected). Field results stay inside the session: codes read through nv_recon_scan (the Solvix QR number
--  or the customer's asset number; never the name or the place alone), entries without a readable code through nv_recon_entry (serial +
--  supporting data → a PROPOSED match), rooms marked finished through nv_recon_room. nv_recon_result classifies every item:
--  matched / moved / unregistered / not_found (only after its room is finished or the session is closed) / review / not_checked.
--  nv_recon_settle (permission «review»): the reviewer approves or rejects a settlement — confirm_match, update_location, add_asset,
--  keep_open, confirm_missing — with a note (and a photo). Only an approval changes the register (a documented move in
--  nv_asset_movements, or a new asset); nothing is ever deleted; every decision is kept with who, when, before and after.
begin;
-- ---------- session data (inside the session only; the approved register is never written here) ----------
alter table public.nv_inventory_plans add column if not exists recon boolean not null default false;
alter table public.nv_inventory_plans add column if not exists category_id text;
alter table public.nv_inventory_cycles add column if not exists recon boolean not null default false;
alter table public.nv_inventory_cycles add column if not exists category_id text;
create table if not exists public.nv_recon_entries(
 id uuid primary key default gen_random_uuid(),cycle_id uuid not null references public.nv_inventory_cycles(id),
 kind text not null check(kind in('manual','unknown_code','dup_code')),code text not null default '',asset_id text,
 serial text not null default '',type_id text,brand text not null default '',model text not null default '',
 floor text not null,room_number text not null,room_name_id text,condition_id text,
 label_state text not null default 'none' check(label_state in('ok','none','unreadable')),
 plate_state text not null default 'ok' check(plate_state in('ok','none','unreadable')),
 note text not null default '',photo text,linked_asset text,at timestamptz not null default now(),actor uuid,actor_label text);
create index if not exists nv_recon_entries_cycle on public.nv_recon_entries(cycle_id);
create table if not exists public.nv_recon_rooms(cycle_id uuid not null references public.nv_inventory_cycles(id),floor text not null,room_number text not null,
 done_at timestamptz not null default now(),actor uuid,actor_label text,primary key(cycle_id,floor,room_number));
create table if not exists public.nv_recon_settlements(
 id uuid primary key default gen_random_uuid(),cycle_id uuid not null references public.nv_inventory_cycles(id),item_key text not null,
 action text not null check(action in('confirm_match','update_location','add_asset','keep_open','confirm_missing')),
 decision text not null check(decision in('approved','rejected')),note text not null default '',photo text,target_asset text,
 before_data jsonb,after_data jsonb,at timestamptz not null default now(),actor uuid,actor_label text);
create index if not exists nv_recon_settlements_cycle on public.nv_recon_settlements(cycle_id,item_key,at);
do $$declare t text;begin
 foreach t in array array['nv_recon_entries','nv_recon_rooms','nv_recon_settlements'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('revoke all on public.%I from public,anon,authenticated',t);
  execute format('drop trigger if exists nv_stamp_actor44 on public.%I',t);
  execute format('create trigger nv_stamp_actor44 before insert or update on public.%I for each row execute function public.nv_inventory_stamp_actor44()',t);
 end loop;
end $$;

-- the place of an asset, compared without spaces / dashes / case
create or replace function public.nv_recon_loc(j jsonb) returns text language sql immutable as $$
 select coalesce(j->>'school_id','')||'|'||public.nv_identity_norm(j->>'floor')||'|'||public.nv_identity_norm(j->>'room_number') $$;

create or replace function public.nv_recon_cycle(p_cycle uuid,p_write boolean) returns public.nv_inventory_cycles
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 if not found or not public.nv_inventory_access44(c.owner_id,p_write) then raise exception 'not permitted' using errcode='42501';end if;
 if not c.recon then raise exception 'NOT_RECON: هذه الدورة ليست جلسة مطابقة';end if;
 if p_write and c.status<>'open' then raise exception 'CYCLE_CLOSED: الجلسة مغلقة ولا تقبل نتائج جديدة';end if;
 return c;
end $$;

-- (1) a field result read from a QR / the asset's unique number. Never writes the register.
create or replace function public.nv_recon_scan(p_cycle uuid,p_code text,p_no bigint,p_actual jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;a public.nv_collections;n int;o public.nv_inventory_observations;actual jsonb;code text:=left(btrim(coalesce(p_code,'')),120);e public.nv_recon_entries;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_actual->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_actual->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p_actual->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p_actual->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p_actual->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_actual->>'room_name_id') then raise exception 'invalid room name';end if;
 actual:=jsonb_build_object('school_id',c.building_id,'floor',btrim(p_actual->>'floor'),'room_number',btrim(p_actual->>'room_number'),'room_name_id',nullif(p_actual->>'room_name_id',''),'condition_id',nullif(p_actual->>'condition_id',''),'note',left(coalesce(p_actual->>'note',''),1000));
 -- the unique number first: the Solvix number (QR) or the customer's asset number
 if p_no is not null then select count(*) into n from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else
  if public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
  select count(*) into n from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;
 end if;
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مسجل لأكثر من أصل في السجل' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 if p_no is not null then select * into a from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else select * into a from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=a.id;
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  -- the same QR in a second place: never merged, goes to review
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),a.id,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,a.id,public.nv_inventory_asset44(a),actual||jsonb_build_object('quantity',a.quantity),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',a.id,to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;

-- (1) a field result without a readable code (no QR, damaged QR): serial and supporting data, for a proposed match or a new asset
create or replace function public.nv_recon_entry(p_cycle uuid,p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;e public.nv_recon_entries;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid entry';end if;
 if length(btrim(coalesce(p->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p->>'type_id','')<>'' and not exists(select 1 from public.nv_types where id=p->>'type_id') then raise exception 'invalid asset type';end if;
 if c.category_id is not null and coalesce(p->>'type_id','')<>'' and not exists(select 1 from public.nv_types where id=p->>'type_id' and cat=c.category_id) then raise exception 'نوع الأصل من خارج فئة الجلسة';end if;
 if coalesce(p->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p->>'room_name_id') then raise exception 'invalid room name';end if;
 if coalesce(p->>'label_state','none') not in('ok','none','unreadable') or coalesce(p->>'plate_state','ok') not in('ok','none','unreadable') then raise exception 'invalid label state';end if;
 if btrim(coalesce(p->>'serial',''))='' and coalesce(p->>'type_id','')='' then raise exception 'SERIAL_OR_TYPE_REQUIRED: اكتب الرقم التسلسلي أو اختر نوع الأصل';end if;
 insert into public.nv_recon_entries(cycle_id,kind,serial,type_id,brand,model,floor,room_number,room_name_id,condition_id,label_state,plate_state,note,photo,actor)
 values(c.id,'manual',left(btrim(coalesce(p->>'serial','')),256),nullif(p->>'type_id',''),left(btrim(coalesce(p->>'brand','')),120),left(btrim(coalesce(p->>'model','')),120),
  btrim(p->>'floor'),btrim(p->>'room_number'),nullif(p->>'room_name_id',''),nullif(p->>'condition_id',''),coalesce(p->>'label_state','none'),coalesce(p->>'plate_state','ok'),
  left(coalesce(p->>'note',''),1000),nullif(left(coalesce(p->>'photo',''),120),''),auth.uid()) returning * into e;
 return to_jsonb(e);
end $$;

-- (1) «اكتمل حصر الغرفة»: an asset of a finished room that was not seen becomes «لم يُعثر عليه»; before that it is «لم يُفحص»
create or replace function public.nv_recon_room(p_cycle uuid,p_floor text,p_room text,p_done boolean) returns void
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_done then insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor) values(c.id,btrim(p_floor),btrim(p_room),auth.uid()) on conflict do nothing;
 else delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,actor) values(c.id,case when p_done then 'recon_room_done' else 'recon_room_reopened' end,jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room)),auth.uid());
end $$;

-- (2) the results: one item per reference asset, per asset seen outside the reference and per field entry
create or replace function public.nv_recon_items(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb:='[]';e jsonb;o public.nv_inventory_observations;en public.nv_recon_entries;a public.nv_collections;
 st text;why text;seen jsonb;cand jsonb;ids jsonb;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 select coalesce(jsonb_agg(x->>'id'),'[]') into ids from jsonb_array_elements(c.expected) x;
 for e in select * from jsonb_array_elements(c.expected) loop
  seen:=null;why:='';
  select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=e->>'id';
  if found then seen:=o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code');
  else
   select * into en from public.nv_recon_entries where cycle_id=c.id and linked_asset=e->>'id' and kind='manual' order by at limit 1;
   if found then seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,'via','serial','entry',en.id);end if;
  end if;
  if seen is not null then st:=case when public.nv_recon_loc(e)=public.nv_recon_loc(seen) then 'matched' else 'moved' end;
  elsif c.status='closed' or exists(select 1 from public.nv_recon_rooms r where r.cycle_id=c.id and public.nv_identity_norm(r.floor)=public.nv_identity_norm(e->>'floor') and public.nv_identity_norm(r.room_number)=public.nv_identity_norm(e->>'room_number')) then
   st:='not_found';why:=case when c.status='closed' then 'لم يُعثر عليه حتى إغلاق الجلسة' else 'لم يُعثر عليه بعد اكتمال حصر غرفته' end;
  else st:='not_checked';end if;
  items:=items||jsonb_build_object('key','a:'||(e->>'id'),'status',st,'why',why,'ref',e,'seen',seen);
 end loop;
 -- an asset read by its code but registered outside the session's reference
 for o in select * from public.nv_inventory_observations x where x.cycle_id=c.id and not ids ? x.asset_id loop
  select * into a from public.nv_collections where id=o.asset_id;
  if c.category_id is null or a.category_id=c.category_id then st:='moved';why:='مسجل في السجل بموقع آخر خارج نطاق الجلسة';
  else st:='review';why:='الأصل من فئة أخرى غير فئة الجلسة';end if;
  items:=items||jsonb_build_object('key','o:'||o.asset_id,'status',st,'why',why,'ref',o.snapshot,'seen',o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code'));
 end loop;
 for en in select * from public.nv_recon_entries x where x.cycle_id=c.id order by x.at,x.id loop
  if en.kind='manual' and en.linked_asset is not null and ids ? en.linked_asset then continue;end if;
  seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,
    'serial',en.serial,'type_id',en.type_id,'brand',en.brand,'model',en.model,'label_state',en.label_state,'plate_state',en.plate_state,'photo',en.photo,'code',en.code);
  cand:='[]';
  if en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في السجل المعتمد';
  elsif en.kind='dup_code' then st:='review';why:=case when en.asset_id is null then 'الرقم «'||en.code||'» مسجل لأكثر من أصل' else 'رمز مكرر: نفس الرمز قُرئ في موقع آخر في هذه الجلسة' end;
  elsif en.linked_asset is not null then st:='unregistered';why:='أضيف للسجل بعد الاعتماد';
  else
   -- a proposed match needs the serial AND a supporting field (type, brand or model); never the name or the place alone
   select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x
    where public.nv_identity_norm(en.serial)<>'' and public.nv_identity_norm(x->>'serial')=public.nv_identity_norm(en.serial)
      and ((en.type_id is not null and x->>'type_id'=en.type_id) or (en.brand<>'' and public.nv_identity_norm(x->>'brand')=public.nv_identity_norm(en.brand)) or (en.model<>'' and public.nv_identity_norm(x->>'model')=public.nv_identity_norm(en.model)));
   if jsonb_array_length(cand)=1 then st:='review';why:='مطابقة مقترحة بالرقم التسلسلي — تحتاج تأكيد المراجع';
   elsif jsonb_array_length(cand)>1 then st:='review';why:='الرقم التسلسلي يطابق أكثر من أصل — لا ربط تلقائي';
   elsif public.nv_identity_norm(en.serial)='' and (en.label_state='unreadable' or en.plate_state='unreadable') then st:='review';why:='الملصق أو لوحة البيانات غير مقروءة';
   else st:='unregistered';why:='موجود ميدانيًا وغير مسجل في السجل';end if;
  end if;
  items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',case when en.asset_id is not null then (select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=en.asset_id) end,'seen',seen,'candidates',cand,'kind',en.kind);
 end loop;
 return items;
end $$;

create or replace function public.nv_recon_result(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb;sett jsonb;out jsonb:='[]';it jsonb;sv jsonb;cnt jsonb;
begin
 c:=public.nv_recon_cycle(p_cycle,false);
 items:=public.nv_recon_items(c.id);
 select coalesce(jsonb_object_agg(k,v),'{}') into sett from (select distinct on (item_key) item_key k,to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) v
  from public.nv_recon_settlements s where s.cycle_id=c.id order by item_key,at desc,id desc) q;
 for it in select * from jsonb_array_elements(items) loop
  sv:=sett->(it->>'key');
  it:=it||jsonb_build_object('settlement',sv,'exception',it->>'status' in('moved','unregistered','not_found','review'),
    'open',it->>'status' in('moved','unregistered','not_found','review') and not (sv is not null and sv->>'decision'='approved' and sv->>'action'<>'keep_open'));
  out:=out||it;
 end loop;
 select jsonb_build_object('matched',count(*) filter(where x->>'status'='matched'),'moved',count(*) filter(where x->>'status'='moved'),'unregistered',count(*) filter(where x->>'status'='unregistered'),
  'not_found',count(*) filter(where x->>'status'='not_found'),'review',count(*) filter(where x->>'status'='review'),'not_checked',count(*) filter(where x->>'status'='not_checked'),
  'exceptions',count(*) filter(where (x->>'exception')::boolean),'open',count(*) filter(where (x->>'open')::boolean),'reference',jsonb_array_length(c.expected)) into cnt from jsonb_array_elements(out) x;
 return jsonb_build_object('cycle',to_jsonb(c)-'previous','items',out,'counts',cnt,
  'project',(select coalesce(nullif(s.customer,''),(select data->>'app_name' from public.nv_settings where id=1),'') from public.nv_subscription s where s.id=1),
  'rooms',coalesce((select jsonb_agg(jsonb_build_object('floor',f,'room_number',r,'assets',n,'done',d) order by f,r) from (
     select g.f,g.r,g.n,exists(select 1 from public.nv_recon_rooms z where z.cycle_id=c.id and public.nv_identity_norm(z.floor)=public.nv_identity_norm(g.f) and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(g.r)) d
     from (select x->>'floor' f,x->>'room_number' r,count(*) n from jsonb_array_elements(c.expected) x group by 1,2) g
     union all select z.floor,z.room_number,0,true from public.nv_recon_rooms z where z.cycle_id=c.id and not exists(select 1 from jsonb_array_elements(c.expected) x where public.nv_identity_norm(z.floor)=public.nv_identity_norm(x->>'floor') and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(x->>'room_number'))) q),'[]'),
  'history',coalesce((select jsonb_agg(to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) order by s.at desc) from public.nv_recon_settlements s where s.cycle_id=c.id),'[]'),
  'can_settle',public.nv_perm('review') and public.nv_sub_ok());
end $$;

-- (2) the reviewer accepts or rejects a settlement. Only an approval changes the register; a rejection leaves it as it was.
create or replace function public.nv_recon_settle(p_cycle uuid,p_key text,p_action text,p_decision text,p_note text,p_photo text default null,p_target text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare c public.nv_inventory_cycles;it jsonb;prev public.nv_recon_settlements;r public.nv_recon_settlements;a public.nv_collections;before_data jsonb;after_data jsonb;
 en public.nv_recon_entries;st text;target text;emp text;loc jsonb;
begin
 if not public.nv_member() or not public.nv_perm('review') or not public.nv_sub_ok() then raise exception 'review permission required' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where id=p_cycle for update;
 if not found or not c.recon then raise exception 'NOT_RECON: هذه الدورة ليست جلسة مطابقة';end if;
 if p_decision not in('approved','rejected') then raise exception 'invalid decision';end if;
 if length(btrim(coalesce(p_note,''))) not between 3 and 1000 then raise exception 'NOTE_REQUIRED: اكتب ملاحظة التسوية (3 أحرف على الأقل)';end if;
 select x into it from jsonb_array_elements(public.nv_recon_items(c.id)) x where x->>'key'=p_key;
 if it is null then raise exception 'item not found';end if;
 st:=it->>'status';
 if not (p_action='keep_open' or (st='moved' and p_action='update_location') or (st='unregistered' and p_action='add_asset' and p_key like 'e:%')
   or (st='not_found' and p_action='confirm_missing') or (st='review' and p_action='confirm_match' and jsonb_array_length(coalesce(it->'candidates','[]'))>0)) then
  raise exception 'INVALID_ACTION: هذا الإجراء لا يناسب حالة «%»',st;end if;
 select * into prev from public.nv_recon_settlements where cycle_id=c.id and item_key=p_key and decision='approved' and action in('confirm_match','update_location','add_asset') order by at desc limit 1;
 if found then raise exception 'ALREADY_SETTLED: سُوّي هذا البند سابقًا';end if;
 if p_decision='approved' then
  if p_action='confirm_match' then
   target:=p_target;
   if target is null or not exists(select 1 from jsonb_array_elements(it->'candidates') x where x->>'id'=target) then raise exception 'اختر الأصل المطابق من المرشحين';end if;
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   before_data:=to_jsonb(en);update public.nv_recon_entries set linked_asset=target where id=en.id returning to_jsonb(nv_recon_entries.*) into after_data;
  elsif p_action='update_location' then
   select * into a from public.nv_collections where id=coalesce(it->'ref'->>'id','') for update;
   if not found or a.submitted_at is null then raise exception 'submitted asset required';end if;
   loc:=it->'seen';before_data:=to_jsonb(a);
   if public.nv_recon_loc(to_jsonb(a))=public.nv_recon_loc(loc) then raise exception 'الموقع في السجل مطابق للموقع الميداني';end if;
   perform set_config('solvix.transfer44','on',true);
   update public.nv_collections set school_id=c.building_id,floor=loc->>'floor',room_number=loc->>'room_number',room_name_id=coalesce(nullif(loc->>'room_name_id',''),room_name_id),
    review_status=null,review_note='',reviewed_by=null,reviewed_at=null where id=a.id returning * into a;
   perform set_config('solvix.transfer44','',true);
   after_data:=to_jsonb(a);
   insert into public.nv_asset_movements(id,asset_id,from_data,to_data,reason,actor) values(gen_random_uuid(),a.id,before_data,after_data,'مطابقة الحصر: '||btrim(p_note),auth.uid());
  elsif p_action='add_asset' then
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   if en.type_id is null then raise exception 'TYPE_REQUIRED: نوع الأصل مطلوب لإضافته للسجل';end if;
   select id into emp from public.nv_employees where user_id=en.actor;if emp is null then emp:=c.owner_id;end if;
   insert into public.nv_collections(id,employee_id,school_id,floor,room_number,room_name_id,category_id,type_id,condition_id,quantity,brand,model,serial,asset_image,notes,submitted_at)
   values(gen_random_uuid()::text,emp,c.building_id,en.floor,en.room_number,en.room_name_id,(select cat from public.nv_types where id=en.type_id),en.type_id,en.condition_id,1,en.brand,en.model,en.serial,en.photo,
     'أضيف من مطابقة الحصر: '||btrim(p_note),now()) returning * into a;
   update public.nv_recon_entries set linked_asset=a.id where id=en.id;
   before_data:=null;after_data:=to_jsonb(a);
  end if;
 end if;
 insert into public.nv_recon_settlements(cycle_id,item_key,action,decision,note,photo,target_asset,before_data,after_data,actor)
 values(c.id,p_key,p_action,p_decision,btrim(p_note),nullif(left(coalesce(p_photo,''),120),''),coalesce(target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,auth.uid()) returning * into r;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,before_data,after_data,reason,actor)
 values(c.id,'recon_'||p_action||'_'||p_decision,coalesce(a.id,target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,btrim(p_note),auth.uid());
 return to_jsonb(r);
end $$;

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in('nv_recon_cycle','nv_recon_items','nv_recon_scan','nv_recon_entry','nv_recon_room','nv_recon_result','nv_recon_settle') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_recon_(scan|entry|room|result|settle)\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;

-- the plan keeps «recon» and the category; starting it snapshots only that category
create or replace function public.nv_inventory_plan44(p_id uuid,p_revision int,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare p public.nv_inventory_plans;r jsonb;v_recon boolean:=coalesce((p_data->>'recon')::boolean,false);v_cat text:=nullif(p_data->>'category_id','');ids jsonb:=coalesce(p_data->'asset_ids','[]');rooms jsonb:=coalesce(p_data->'rooms','[]');begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 if length(btrim(coalesce(p_data->>'name',''))) not between 1 and 120 or jsonb_typeof(rooms)<>'array' or jsonb_array_length(rooms)>100 or jsonb_typeof(ids)<>'array' or jsonb_array_length(ids)>5000 then raise exception 'invalid plan';end if;
 if not exists(select 1 from public.nv_schools where id=p_data->>'building_id') or not exists(select 1 from public.nv_employees where id=p_data->>'owner_id') or nullif(p_data->>'due_date','') is null then raise exception 'building, owner and deadline required';end if;
 for r in select * from jsonb_array_elements(rooms) loop
 if jsonb_typeof(r)<>'object' or length(btrim(coalesce(r->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(r->>'room_number',''))) not between 1 and 100 or (coalesce(r->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=r->>'room_name_id')) then raise exception 'invalid target room';end if;
 end loop;
 if exists(select 1 from jsonb_array_elements_text(ids) x where not exists(select 1 from public.nv_collections c where c.id=x and public.nv_inventory_scope44(c,p_data->>'building_id',rooms,'[]'))) then raise exception 'target asset outside building/rooms or not submitted';end if;
 if v_cat is not null and not exists(select 1 from public.nv_categories where id=v_cat) then raise exception 'invalid asset category';end if;
 if p_id is null then
 insert into public.nv_inventory_plans(building_id,owner_id,name,due_date,rooms,asset_ids,actor,recon,category_id) values(p_data->>'building_id',p_data->>'owner_id',btrim(p_data->>'name'),(p_data->>'due_date')::date,rooms,ids,auth.uid(),v_recon,v_cat) returning * into p;
 else
 select * into p from public.nv_inventory_plans where id=p_id for update;
 if not found or p.revision is distinct from p_revision then raise exception 'PLAN_CONFLICT: حدّث الخطة قبل تعديلها';end if;
 update public.nv_inventory_plans set building_id=p_data->>'building_id',owner_id=p_data->>'owner_id',name=btrim(p_data->>'name'),due_date=(p_data->>'due_date')::date,rooms=rooms,asset_ids=ids,recon=v_recon,category_id=v_cat,revision=revision+1,updated_at=now(),actor=auth.uid() where id=p_id returning * into p;
 end if;
 insert into public.nv_inventory_events(action,after_data,actor) values('plan_saved',to_jsonb(p),auth.uid());return to_jsonb(p);
end $$;

create or replace function public.nv_inventory_start44(p_plan uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare p public.nv_inventory_plans;c public.nv_inventory_cycles;prev public.nv_inventory_cycles;expected jsonb;begin
 select * into p from public.nv_inventory_plans where id=p_plan for update;
 if not found or not public.nv_inventory_access44(p.owner_id,true) then raise exception 'not permitted' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where plan_id=p.id and status='open';if found then return to_jsonb(c);end if;
 select coalesce(jsonb_agg(public.nv_inventory_asset44(a) order by a.no),'[]') into expected from public.nv_collections a where public.nv_inventory_scope44(a,p.building_id,p.rooms,p.asset_ids) and (p.category_id is null or a.category_id=p.category_id);
 if jsonb_array_length(expected)>5000 then raise exception 'نطاق الدورة أكبر من 5000 سجل؛ قسّم الخطة إلى غرف أو مجموعات أصغر';end if;
 select * into prev from public.nv_inventory_cycles where plan_id=p.id and status='closed' order by closed_at desc,id desc limit 1;
 insert into public.nv_inventory_cycles(plan_id,building_id,owner_id,name,due_date,rooms,asset_ids,expected,previous,previous_id,actor,recon,category_id)
 values(p.id,p.building_id,p.owner_id,p.name,p.due_date,p.rooms,p.asset_ids,expected,coalesce(prev.snapshot,'[]'),prev.id,auth.uid(),coalesce(p.recon,false),p.category_id) returning * into c;
 insert into public.nv_inventory_events(cycle_id,action,actor) values(c.id,'cycle_opened',auth.uid());return to_jsonb(c);
end $$;

-- the snapshot carries the category and the customer asset number
create or replace function public.nv_inventory_asset44(c public.nv_collections) returns jsonb
language sql stable set search_path=public as $$
 select jsonb_build_object('id',c.id,'no',c.no,'type_id',c.type_id,'school_id',c.school_id,
 'floor',c.floor,'room_number',c.room_number,'room_name_id',c.room_name_id,'condition_id',c.condition_id,
 'quantity',c.quantity,'serial',c.serial,'brand',c.brand,'model',c.model,'category_id',c.category_id,'tag',c.tag)
$$;

-- photos of field entries and settlements are readable by whoever can open the session, and never cleaned up as unreferenced
create or replace function public.nv_photo_read(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select public.nv_member() and exists(select 1 from public.nv_collections c where
   (public.nv_can_read() or c.employee_id=public.nv_my_emp()) and
   p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg',c.exc_photo||'.jpg']||
     array(select x||'.jpg' from unnest(c.extra_images) x)))
 or (public.nv_member() and exists(select 1 from public.nv_recon_entries r join public.nv_inventory_cycles c on c.id=r.cycle_id where r.photo||'.jpg'=p_name and public.nv_inventory_access44(c.owner_id)))
 or (public.nv_member() and exists(select 1 from public.nv_recon_settlements r join public.nv_inventory_cycles c on c.id=r.cycle_id where r.photo||'.jpg'=p_name and public.nv_inventory_access44(c.owner_id)))
$$;

create or replace function public.nv_photo_unreferenced(p_name text) returns boolean
language sql stable security definer set search_path=public as $$
 select not exists(select 1 from public.nv_collections c where p_name=any(array[c.school_image||'.jpg',c.asset_image||'.jpg',c.asset_image2||'.jpg',c.label_photo||'.jpg',c.exc_photo||'.jpg']||array(select x||'.jpg' from unnest(c.extra_images) x)))
 and not exists(select 1 from public.nv_asset_trash t where t.restored_at is null and t.expires_at>now() and p_name=any(array[(t.snapshot->>'school_image')||'.jpg',(t.snapshot->>'asset_image')||'.jpg',(t.snapshot->>'asset_image2')||'.jpg',(t.snapshot->>'label_photo')||'.jpg',(t.snapshot->>'exc_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(t.snapshot->'extra_images','[]')) x)))
 and not exists(select 1 from (select from_data snapshot from public.nv_asset_movements union all select before_data from public.nv_asset_splits) h
 where p_name=any(array[(h.snapshot->>'school_image')||'.jpg',(h.snapshot->>'asset_image')||'.jpg',(h.snapshot->>'asset_image2')||'.jpg',(h.snapshot->>'label_photo')||'.jpg',(h.snapshot->>'exc_photo')||'.jpg']||array(select x||'.jpg' from jsonb_array_elements_text(coalesce(h.snapshot->'extra_images','[]')) x)))
 and not exists(select 1 from public.nv_recon_entries r where r.photo||'.jpg'=p_name)
 and not exists(select 1 from public.nv_recon_settlements r where r.photo||'.jpg'=p_name)
$$;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','055','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',true)));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ============================================================
-- migrations/056_projects.sql
-- ============================================================
-- NV74: projects inside the client's database (phase 1 of the SaaS roadmap).
--  One Supabase project per client company; inside it the client may run several projects. A project groups buildings
--  (nv_schools.project_id) and through them every asset, room and report. Projects are written only through nv_project_save /
--  nv_project_delete (permission «edit»); everyone who may read the data (management, read-only, field supervisors) reads them.
--  The subscription gets max_projects (null = no limit): active and paused projects count, closed ones do not.
begin;
create table if not exists public.nv_projects(
 id text primary key default ('p'||replace(gen_random_uuid()::text,'-','')),
 code text not null check(length(trim(code)) between 1 and 40),
 name text not null check(length(trim(name)) between 1 and 160),
 client text not null default '',
 status text not null default 'active' check(status in('active','paused','closed')),
 starts_on date, ends_on date,
 notes text not null default '',
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), updated_by text);
create unique index if not exists nv_projects_code on public.nv_projects(lower(trim(code)));
alter table public.nv_projects enable row level security;
revoke all on public.nv_projects from public,anon,authenticated;
grant select on public.nv_projects to authenticated;
drop policy if exists nv_projects_read on public.nv_projects;
create policy nv_projects_read on public.nv_projects for select to authenticated using (public.nv_can_read() or public.nv_my_emp() is not null);
alter table public.nv_schools add column if not exists project_id text references public.nv_projects(id) on delete set null;
create index if not exists nv_schools_project on public.nv_schools(project_id);
alter table public.nv_subscription add column if not exists max_projects int check(max_projects>=0);

-- create / edit a project; returns the saved row
create or replace function public.nv_project_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_projects; v_id text:=nullif(trim(p->>'id'),''); v_status text:=coalesce(nullif(p->>'status',''),'active');
  lim int; n int; who text:=(select email from public.nv_staff where user_id=auth.uid());
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if v_status not in('active','paused','closed') then raise exception 'invalid status'; end if;
  if length(trim(coalesce(p->>'code','')))=0 or length(trim(coalesce(p->>'name','')))=0 then raise exception 'code and name required'; end if;
  if nullif(p->>'starts_on','') is not null and nullif(p->>'ends_on','') is not null and (p->>'ends_on')::date<(p->>'starts_on')::date then raise exception 'end before start'; end if;
  if exists(select 1 from public.nv_projects where lower(trim(code))=lower(trim(p->>'code')) and id is distinct from v_id) then raise exception 'project code exists'; end if;
  if v_status<>'closed' and not public.nv_is_sys() then
    select max_projects into lim from public.nv_subscription where id=1;
    select count(*) into n from public.nv_projects where status<>'closed' and id is distinct from v_id;
    if lim is not null and n+1>lim then raise exception 'subscription limit reached: projects (%)',lim; end if;
  end if;
  if v_id is null then
    insert into public.nv_projects(code,name,client,status,starts_on,ends_on,notes,updated_by)
    values(trim(p->>'code'),trim(p->>'name'),coalesce(p->>'client',''),v_status,nullif(p->>'starts_on','')::date,nullif(p->>'ends_on','')::date,coalesce(p->>'notes',''),who) returning * into r;
  else
    update public.nv_projects set code=trim(p->>'code'),name=trim(p->>'name'),client=coalesce(p->>'client',client),status=v_status,
      starts_on=nullif(p->>'starts_on','')::date,ends_on=nullif(p->>'ends_on','')::date,notes=coalesce(p->>'notes',notes),updated_at=now(),updated_by=who
    where id=v_id returning * into r;
    if not found then raise exception 'project not found'; end if;
  end if;
  return to_jsonb(r);
end $$;
-- delete a project only when no building belongs to it (close it instead when it has buildings)
create or replace function public.nv_project_delete(p_id text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_perm('delete') then raise exception 'not allowed' using errcode='42501'; end if;
  if exists(select 1 from public.nv_schools where project_id=p_id) then raise exception 'project has buildings'; end if;
  delete from public.nv_projects where id=p_id;
end $$;
revoke all on function public.nv_project_save(jsonb), public.nv_project_delete(text) from public,anon;
grant execute on function public.nv_project_save(jsonb), public.nv_project_delete(text) to authenticated;

-- the subscription knows the projects: limit + usage
create or replace function public.nv_sub_get() returns jsonb language sql stable security definer set search_path = public as $$
  select case when public.nv_member() then to_jsonb(s) - 'updated_by' || jsonb_build_object('ok', public.nv_sub_ok(), 'now', now(),
    'usage', jsonb_build_object('schools', (select count(*) from public.nv_schools), 'field', (select count(*) from public.nv_employees),
      'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active), 'assets', (select count(*) from public.nv_collections where type_id is not null),
      'projects', (select count(*) from public.nv_projects where status <> 'closed')),
    'log', case when public.nv_is_sys() then coalesce((select jsonb_agg(l order by l.at desc) from (select * from public.nv_sub_log order by at desc limit 50) l), '[]') end) end
  from public.nv_subscription s where s.id = 1 $$;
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
    notes = coalesce(p->>'notes', notes), updated_at = now(), updated_by = who where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, coalesce(nullif(p_action,''),'edit'), p);
  return public.nv_sub_get();
end $$;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','056','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects'))));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ===================== NV75 — platform parts per client + usage snapshot (= migrations/057_modules_usage.sql) =====================
-- NV75 — platform parts per client + usage snapshot for the provider's owner dashboard (phase 2).
-- Runs in every client database AND in the provider's own project (the central nv_clients columns are added only where that table exists).
-- Idempotent: safe to run again.
begin;

-- 1) parts of the platform each client bought. modules = null → every part (older subscriptions keep working);
--    an object {key: true|false} → only the keys set to true. Keys: ai, recon, live, reports, analytics, map, projects.
alter table public.nv_subscription add column if not exists modules jsonb;
create or replace function public.nv_mod_keys() returns text[] language sql immutable as $$
  select array['ai','recon','live','reports','analytics','map','projects'] $$;
create or replace function public.nv_mods_clean(j jsonb) returns jsonb language sql immutable as $$
  select case when j is null or jsonb_typeof(j)<>'object' then null
    else (select coalesce(jsonb_object_agg(k, coalesce((j->>k)::boolean,false)),'{}'::jsonb) from unnest(public.nv_mod_keys()) k where j ? k) end $$;
create or replace function public.nv_mod(k text) returns boolean language sql stable security definer set search_path=public as $$
  select coalesce((select s.modules is null or coalesce((s.modules->>k)::boolean,false) from public.nv_subscription s where s.id=1), true) $$;
revoke all on function public.nv_mod(text) from public,anon;
grant execute on function public.nv_mod(text), public.nv_mod_keys(), public.nv_mods_clean(jsonb) to authenticated;

-- a part that is off refuses new rows on the server (the pages are hidden in the app as well)
create or replace function public.nv_mod_guard() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if tg_argv[0]='recon' then
    if not coalesce((to_jsonb(new)->>'recon')::boolean,false) then return new; end if;
  end if;
  if not public.nv_mod(tg_argv[0]) then raise exception 'module disabled: %', tg_argv[0] using errcode='42501'; end if;
  return new;
end $$;
drop trigger if exists nv_mod_ai on public.nv_ai_usage;
create trigger nv_mod_ai before insert or update on public.nv_ai_usage for each row execute function public.nv_mod_guard('ai');
drop trigger if exists nv_mod_projects on public.nv_projects;
create trigger nv_mod_projects before insert on public.nv_projects for each row execute function public.nv_mod_guard('projects');
drop trigger if exists nv_mod_recon on public.nv_inventory_cycles;
create trigger nv_mod_recon before insert on public.nv_inventory_cycles for each row execute function public.nv_mod_guard('recon');

-- the signed-in person learns the parts (nv_me.sub.modules)
create or replace function public.nv_me() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'role', case when public.nv_perm('edit') or public.nv_perm('catalog') or public.nv_perm('users') or public.nv_perm('settings') or public.nv_perm('review') then 'admin'
                 when public.nv_can_read() then 'reader' when public.nv_my_emp() is not null then 'tech' end,
    'staff_role', (select case when s.role = 'admin' then 'owner' else s.role end from public.nv_staff s where s.user_id = auth.uid() and s.active),
    'sys', public.nv_is_sys(),
    'doc_access',public.nv_document_access45(),
    'perms', case when public.nv_can_read() then (select coalesce(jsonb_agg(k), '[]') from unnest(array['view','edit','delete','users','settings','catalog','review','export','import','backup']) k where public.nv_perm(k))
                  when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules, 'max_projects', s.max_projects) from public.nv_subscription s where s.id = 1),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;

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
    notes = coalesce(p->>'notes', notes), updated_at = now(), updated_by = who where id = 1;
  insert into public.nv_sub_log(by, action, data) values (who, coalesce(nullif(p_action,''),'edit'), p);
  return public.nv_sub_get();
end $$;

-- 2) usage snapshot read by the provider's control plane with the client's service key (never by a browser).
--    Numbers only: no names, buildings or assets leave the client database.
create or replace function public.nv_usage_snapshot() returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object(
    'at', now(),
    'schools', (select count(*) from public.nv_schools),
    'schools_done', (select count(*) from public.nv_schools where completed_at is not null),
    'field', (select count(*) from public.nv_employees),
    'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active),
    'assets', (select count(*) from public.nv_collections where type_id is not null),
    'assets_7', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '7 days'),
    'assets_30', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '30 days'),
    'projects', (select count(*) from public.nv_projects where status <> 'closed'),
    'active_7', (select count(*) from public.nv_presence where at > now() - interval '7 days'),
    'last_asset', (select max(submitted_at) from public.nv_collections),
    'last_seen', (select max(at) from public.nv_presence),
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules,
        'max_schools', s.max_schools, 'max_field', s.max_field, 'max_staff', s.max_staff, 'max_assets', s.max_assets, 'max_projects', s.max_projects)
      from public.nv_subscription s where s.id = 1),
    'schema', '057') $$;
revoke all on function public.nv_usage_snapshot() from public,anon,authenticated;
grant execute on function public.nv_usage_snapshot() to service_role;

-- 3) the provider's own project: the client list keeps the parts, the project limit and the last usage snapshot
do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists max_projects int check(max_projects>=0);
    alter table public.nv_clients add column if not exists modules jsonb;
    alter table public.nv_clients add column if not exists usage jsonb;
    alter table public.nv_clients add column if not exists usage_at timestamptz;
    alter table public.nv_clients add column if not exists usage_error text;
  end if;
end $do$;

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','057','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot'))));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ===================== NV76 — contracts accepted electronically (= migrations/058_contracts.sql) =====================
-- NV76 — phase 3: contracts accepted electronically activate the subscription.
-- Provider (central) project: templates + contracts; the client reads and accepts on a public page with a code sent to the signatory's e-mail
-- (Edge Function solvix-contract); acceptance freezes the text fingerprint and activates the subscription through client-manager.
-- Idempotent: safe to run again. Harmless in a client database (the tables stay empty there).
begin;

create table if not exists public.nv_contract_templates(
  id uuid primary key default gen_random_uuid(),
  code text not null, version int not null default 1,
  kind text not null default 'licence' check (kind in ('licence','service')),
  title text not null, body_ar text not null default '', body_en text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now(), created_by text,
  unique (code, version));
create table if not exists public.nv_contracts(
  id uuid primary key default gen_random_uuid(),
  no text unique,
  client_id uuid references public.nv_clients(id) on delete restrict,
  template_id uuid references public.nv_contract_templates(id),
  kind text not null default 'licence',
  token text not null unique,
  status text not null default 'sent' check (status in ('sent','accepted','void','expired')),
  terms jsonb not null,
  text_ar text not null default '', text_en text not null default '', text_hash text not null,
  signer_name text, signer_capacity text, signer_email text not null, signer_mobile text,
  expires_at timestamptz not null,
  viewed_at timestamptz,
  otp_hash text, otp_expires timestamptz, otp_tries int not null default 0, otp_sent int not null default 0, otp_window timestamptz,
  accepted_at timestamptz, accepted_name text, accepted_capacity text, accepted_ip text, accepted_ua text, accepted_hash text,
  activated_at timestamptz, activate_error text,
  void_reason text,
  created_at timestamptz not null default now(), created_by text);
alter table public.nv_contract_templates enable row level security;
alter table public.nv_contracts enable row level security;
revoke all on public.nv_contract_templates, public.nv_contracts from public, anon, authenticated;
grant all on public.nv_contract_templates, public.nv_contracts to service_role;
do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists contract_id uuid;
  end if;
end $do$;

-- the plans a contract may carry (same list as the clients page)
create or replace function public.nv_contract_terms_clean(t jsonb) returns jsonb
language plpgsql immutable as $$
declare o jsonb := '{}'; k text; v numeric; fee numeric; vat numeric;
begin
  if t is null or jsonb_typeof(t) <> 'object' then raise exception 'invalid terms'; end if;
  if coalesce(t->>'plan','') not in ('trial','quarterly','half','yearly','custom') then raise exception 'invalid plan'; end if;
  if coalesce(t->>'model','licence') not in ('licence','service') then raise exception 'invalid model'; end if;
  if nullif(t->>'ends_at','') is null then raise exception 'end date required'; end if;
  if nullif(t->>'starts_at','') is not null and (t->>'ends_at')::date < (t->>'starts_at')::date then raise exception 'end before start'; end if;
  o := jsonb_build_object('model', coalesce(t->>'model','licence'), 'plan', t->>'plan',
    'starts_at', nullif(t->>'starts_at',''), 'ends_at', t->>'ends_at',
    'grace_days', greatest(0, least(90, coalesce(nullif(t->>'grace_days','')::int, 7))),
    'modules', public.nv_mods_clean(t->'modules'),
    'signoff', coalesce((t->>'signoff')::boolean, false),
    'portal_users', nullif(t->>'portal_users','')::int,
    'payment_method', coalesce(t->>'payment_method',''), 'payment_schedule', coalesce(t->>'payment_schedule',''),
    'notes', coalesce(t->>'notes',''));
  foreach k in array array['max_schools','max_field','max_staff','max_assets','max_projects'] loop
    if nullif(t->>k,'') is null then o := o || jsonb_build_object(k, null);
    else v := (t->>k)::numeric; if v < 0 or v <> trunc(v) then raise exception 'invalid limit %', k; end if; o := o || jsonb_build_object(k, v::int); end if;
  end loop;
  fee := coalesce(nullif(t->>'fee','')::numeric, 0); if fee < 0 then raise exception 'invalid fee'; end if;
  vat := coalesce(nullif(t->>'vat_pct','')::numeric, 15); if vat < 0 or vat > 100 then raise exception 'invalid vat'; end if;
  return o || jsonb_build_object('fee', round(fee, 2), 'vat_pct', vat, 'vat', round(fee * vat / 100, 2), 'total', round(fee + round(fee * vat / 100, 2), 2));
end $$;

create or replace function public.nv_contract_render(body text, c public.nv_clients, t jsonb, no text) returns text
language sql immutable as $$
  select replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(coalesce(body,''),
    '{{no}}', coalesce(no,'')), '{{customer}}', coalesce(c.name,'')), '{{contact}}', coalesce(c.contact_name,'')),
    '{{plan}}', coalesce(t->>'plan','')), '{{starts_at}}', coalesce(t->>'starts_at','—')), '{{ends_at}}', coalesce(t->>'ends_at','')),
    '{{fee}}', to_char((t->>'fee')::numeric,'FM999,999,999,990.00')), '{{vat}}', to_char((t->>'vat')::numeric,'FM999,999,999,990.00')),
    '{{total}}', to_char((t->>'total')::numeric,'FM999,999,999,990.00')), '{{payment}}', coalesce(t->>'payment_schedule','')) $$;

-- ---------- system Admin of the provider project ----------
create or replace function public.nv_contract_tpl_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.code, t.version desc) from public.nv_contract_templates t), '[]');
end $$;
create or replace function public.nv_contract_tpl_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contract_templates; v_code text := lower(trim(coalesce(p->>'code','')));
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  if v_code !~ '^[a-z0-9_-]{2,40}$' then raise exception 'invalid template code'; end if;
  if length(trim(coalesce(p->>'title',''))) = 0 or length(trim(coalesce(p->>'body_ar',''))) = 0 then raise exception 'title and arabic text required'; end if;
  if coalesce(p->>'kind','licence') not in ('licence','service') then raise exception 'invalid model'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_tpl:'||v_code));
  update public.nv_contract_templates set active = false where code = v_code;
  insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en, active, created_by)
  values (v_code, coalesce((select max(version) from public.nv_contract_templates where code = v_code), 0) + 1, coalesce(p->>'kind','licence'),
    trim(p->>'title'), p->>'body_ar', coalesce(p->>'body_en',''), true, (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_contract_create(p jsonb) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare c public.nv_clients; tp public.nv_contract_templates; t jsonb; v_no text; v_tok text; v_ar text; v_en text; r public.nv_contracts;
  v_mail text := lower(trim(coalesce(p->'signer'->>'email','')));
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  select * into c from public.nv_clients where id = nullif(p->>'client_id','')::uuid; if not found then raise exception 'client not found'; end if;
  select * into tp from public.nv_contract_templates where id = nullif(p->>'template_id','')::uuid; if not found then raise exception 'template not found'; end if;
  if v_mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'signer e-mail required'; end if;
  if length(trim(coalesce(p->'signer'->>'name',''))) = 0 then raise exception 'signer name required'; end if;
  t := public.nv_contract_terms_clean(p->'terms') || jsonb_build_object('model', tp.kind);
  perform pg_advisory_xact_lock(hashtext('nv_contract_no'));
  v_no := 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-'||lpad((coalesce((select count(*) from public.nv_contracts where no like 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-%'),0)+1)::text, 4, '0');
  v_tok := encode(gen_random_bytes(32), 'hex');
  v_ar := public.nv_contract_render(tp.body_ar, c, t, v_no); v_en := public.nv_contract_render(tp.body_en, c, t, v_no);
  insert into public.nv_contracts(no, client_id, template_id, kind, token, terms, text_ar, text_en, text_hash, signer_name, signer_capacity, signer_email, signer_mobile, expires_at, created_by)
  values (v_no, c.id, tp.id, tp.kind, v_tok, t, v_ar, v_en,
    encode(digest(v_ar||E'\n--\n'||v_en||E'\n--\n'||t::text, 'sha256'), 'hex'),
    trim(p->'signer'->>'name'), nullif(trim(coalesce(p->'signer'->>'capacity','')),''), v_mail, nullif(trim(coalesce(p->'signer'->>'mobile','')),''),
    now() + make_interval(days => greatest(1, least(90, coalesce(nullif(p->>'days','')::int, 14)))),
    (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'CREATED', r.id::text, jsonb_build_object('no', r.no, 'client', c.name, 'total', t->>'total'));
  return jsonb_build_object('id', r.id, 'no', r.no, 'token', r.token, 'expires_at', r.expires_at, 'text_hash', r.text_hash);
end $$;
create or replace function public.nv_contracts_list(p_client uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(x) - array['otp_hash','text_ar','text_en'] || jsonb_build_object('status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end) order by x.created_at desc)
    from public.nv_contracts x where p_client is null or x.client_id = p_client), '[]');
end $$;
create or replace function public.nv_contract_void(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_contracts set status = 'void', void_reason = trim(p_reason), otp_hash = null where id = p_id and status = 'sent';
  if not found then raise exception 'only a contract waiting for acceptance can be cancelled'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'VOID', p_id::text, jsonb_build_object('reason', p_reason));
end $$;

-- ---------- public page (no sign-in): read by its private link ----------
create or replace function public.nv_contract_view(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contracts; v_cust text; v_st text;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_contracts where token = p_token; if not found then raise exception 'invalid link'; end if;
  if r.viewed_at is null then update public.nv_contracts set viewed_at = now() where id = r.id; end if;
  select name into v_cust from public.nv_clients where id = r.client_id;
  v_st := case when r.status = 'sent' and r.expires_at < now() then 'expired' else r.status end;
  return jsonb_build_object('no', r.no, 'kind', r.kind, 'status', v_st, 'customer', v_cust, 'terms', r.terms,
    'text_ar', r.text_ar, 'text_en', r.text_en, 'text_hash', r.text_hash, 'expires_at', r.expires_at, 'created_at', r.created_at,
    'signer_name', r.signer_name, 'signer_capacity', r.signer_capacity,
    'signer_email', regexp_replace(r.signer_email, '^(.).*(@.*)$', '\1***\2'),
    'accepted', case when r.status = 'accepted' then jsonb_build_object('at', r.accepted_at, 'name', r.accepted_name, 'capacity', r.accepted_capacity, 'hash', r.accepted_hash, 'activated', r.activated_at is not null) end,
    'provider', (select data->'contact' from public.nv_settings where id = 1));
end $$;
revoke all on function public.nv_contract_view(text) from public;
grant execute on function public.nv_contract_view(text) to anon, authenticated;

-- ---------- Edge Function solvix-contract (service role only) ----------
create or replace function public.nv_contract_otp(p_token text) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare r public.nv_contracts; v_code text;
begin
  select * into r from public.nv_contracts where token = p_token for update; if not found then raise exception 'invalid link'; end if;
  if r.status <> 'sent' then raise exception 'contract not open'; end if;
  if r.expires_at < now() then raise exception 'contract expired'; end if;
  if r.otp_window is not null and r.otp_window > now() - interval '1 hour' and r.otp_sent >= 5 then raise exception 'too many codes'; end if;
  v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
  update public.nv_contracts set otp_hash = encode(digest(v_code || r.id::text, 'sha256'), 'hex'), otp_expires = now() + interval '10 minutes', otp_tries = 0,
    otp_sent = case when otp_window is null or otp_window < now() - interval '1 hour' then 1 else otp_sent + 1 end,
    otp_window = case when otp_window is null or otp_window < now() - interval '1 hour' then now() else otp_window end
  where id = r.id;
  return jsonb_build_object('code', v_code, 'email', r.signer_email, 'name', r.signer_name, 'no', r.no);
end $$;
create or replace function public.nv_contract_accept(p_token text, p_code text, p_name text, p_capacity text, p_hash text, p_ip text, p_ua text) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare r public.nv_contracts;
begin
  select * into r from public.nv_contracts where token = p_token for update; if not found then raise exception 'invalid link'; end if;
  if r.status <> 'sent' then raise exception 'contract not open'; end if;
  if r.expires_at < now() then raise exception 'contract expired'; end if;
  if r.otp_hash is null or r.otp_expires < now() then raise exception 'code expired'; end if;
  if r.otp_tries >= 5 then raise exception 'too many attempts'; end if;
  if coalesce(p_hash,'') <> r.text_hash then raise exception 'text changed'; end if;
  if length(trim(coalesce(p_name,''))) < 3 then raise exception 'signer name required'; end if;
  if encode(digest(coalesce(p_code,'') || r.id::text, 'sha256'), 'hex') <> r.otp_hash then
    update public.nv_contracts set otp_tries = otp_tries + 1 where id = r.id;
    return jsonb_build_object('ok', false, 'error', 'invalid code', 'left', greatest(0, 4 - r.otp_tries));
  end if;
  update public.nv_contracts set status = 'accepted', accepted_at = now(), accepted_name = trim(p_name), accepted_capacity = nullif(trim(coalesce(p_capacity,'')),''),
    accepted_ip = left(coalesce(p_ip,''), 80), accepted_ua = left(coalesce(p_ua,''), 300), accepted_hash = r.text_hash, otp_hash = null
  where id = r.id returning * into r;
  update public.nv_clients set contract_id = r.id where id = r.client_id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (null, 'nv_contracts', 'ACCEPTED', r.id::text,
    jsonb_build_object('no', r.no, 'name', r.accepted_name, 'ip', r.accepted_ip, 'hash', r.accepted_hash));
  return jsonb_build_object('ok', true) || (to_jsonb(r) - array['otp_hash','token']);
end $$;
create or replace function public.nv_contract_activated(p_id uuid, p_error text) returns void
language sql security definer set search_path=public as $$
  update public.nv_contracts set activated_at = case when p_error is null then now() else activated_at end, activate_error = p_error where id = p_id and status = 'accepted' $$;
create or replace function public.nv_contract_get(p_id uuid) returns jsonb
language sql stable security definer set search_path=public as $$
  select to_jsonb(r) - array['otp_hash','token'] from public.nv_contracts r where r.id = p_id $$;
revoke all on function public.nv_contract_otp(text), public.nv_contract_accept(text,text,text,text,text,text,text), public.nv_contract_activated(uuid,text), public.nv_contract_get(uuid) from public, anon, authenticated;
grant execute on function public.nv_contract_otp(text), public.nv_contract_accept(text,text,text,text,text,text,text), public.nv_contract_activated(uuid,text), public.nv_contract_get(uuid) to service_role;
revoke all on function public.nv_contract_tpl_list(), public.nv_contract_tpl_save(jsonb), public.nv_contract_create(jsonb), public.nv_contracts_list(uuid), public.nv_contract_void(uuid,text) from public, anon;
grant execute on function public.nv_contract_tpl_list(), public.nv_contract_tpl_save(jsonb), public.nv_contract_create(jsonb), public.nv_contracts_list(uuid), public.nv_contract_void(uuid,text) to authenticated;

-- the clients list shows the contract state
create or replace function public.nv_clients_list() returns setof jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  return query select to_jsonb(c)-array['credential_cipher','lock_token'] || jsonb_build_object('contract',
      (select jsonb_build_object('id', x.id, 'no', x.no, 'status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end, 'accepted_at', x.accepted_at, 'activated_at', x.activated_at, 'activate_error', x.activate_error)
       from public.nv_contracts x where x.client_id = c.id order by x.created_at desc limit 1))
    from public.nv_clients c order by c.created_at desc;
end $$;

-- starter templates (a draft until counsel approves the final text; edit them from the clients page — every save is a new version)
insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en)
select 'licence', 1, 'licence', 'اتفاقية ترخيص استخدام منصة Solvix',
$ar$# اتفاقية ترخيص استخدام منصة Solvix — رقم {{no}}
أُبرمت هذه الاتفاقية بين مزوّد منصة Solvix («المزوّد») و{{customer}} («العميل»)، ويمثله {{contact}}.
## 1. الترخيص
يمنح المزوّد العميل ترخيصاً غير حصري وغير قابل للتنازل لاستخدام المنصة لإدارة حصر أصوله بفرقه، ضمن الباقة والأجزاء والحدود المذكورة في نموذج الطلب أدناه، من {{starts_at}} حتى {{ends_at}}.
## 2. قاعدة البيانات والبيانات
تُحفظ بيانات العميل في قاعدة بيانات مستقلة خاصة به، وهي ملك له، ويحق له تصديرها خلال 60 يوماً من انتهاء الاتفاقية.
## 3. الرسوم والضريبة
الرسوم {{fee}} ريال قبل ضريبة القيمة المضافة، والضريبة {{vat}} ريال، والإجمالي {{total}} ريال. جدول الدفع: {{payment}}.
## 4. القبول الإلكتروني
يُعد قبول هذه الاتفاقية إلكترونياً عبر المنصة، بعد التحقق برمز يُرسل إلى بريد المفوّض بالتوقيع، توقيعاً ملزماً للعميل، ويُفعَّل الاشتراك تلقائياً بعده.
## 5. الشروط العامة
تسري الشروط العامة لمنصة Solvix (السرية، حماية البيانات الشخصية، حدود المسؤولية، المدة والإنهاء، النظام الحاكم) بالصيغة المعتمدة لدى الطرفين.$ar$,
$en$# Solvix Platform Licence Agreement — No. {{no}}
This agreement is made between the provider of the Solvix platform (the "Provider") and {{customer}} (the "Client"), represented by {{contact}}.
## 1. Licence
The Provider grants the Client a non-exclusive, non-transferable licence to use the Platform to run its own asset inventory with its own teams, within the plan, modules and limits in the order form below, from {{starts_at}} to {{ends_at}}.
## 2. Database and data
Client data is kept in a separate database dedicated to the Client; it belongs to the Client, who may export it within 60 days after the agreement ends.
## 3. Fees and VAT
Fees are SAR {{fee}} before VAT, VAT SAR {{vat}}, total SAR {{total}}. Payment schedule: {{payment}}.
## 4. Electronic acceptance
Accepting this agreement electronically on the Platform, after verification by a code sent to the authorised signatory's e-mail, is a binding signature of the Client and activates the subscription automatically.
## 5. General terms
The Solvix general terms (confidentiality, personal data protection, limitation of liability, term and termination, governing law) apply as approved by both parties.$en$
where not exists (select 1 from public.nv_contract_templates where code = 'licence');
insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en)
select 'service', 1, 'service', 'اتفاقية خدمة الحصر المُدارة',
$ar$# اتفاقية خدمة الحصر المُدارة — رقم {{no}}
أُبرمت هذه الاتفاقية بين مزوّد منصة Solvix («المزوّد») و{{customer}} («العميل»)، ويمثله {{contact}}.
## 1. النطاق
ينفّذ المزوّد بفرقه حصر أصول المباني المحددة في نطاق الخدمة، ويسلّم السجل والصور والملصقات والتقارير عبر المنصة، من {{starts_at}} حتى {{ends_at}}.
## 2. بوابة العميل والاعتماد
يتابع العميل التنفيذ من حسابات المتابعة المذكورة في نموذج الطلب، ويعتمد التسليم إذا نص نموذج الطلب على ذلك.
## 3. القيمة والضريبة
القيمة {{fee}} ريال قبل ضريبة القيمة المضافة، والضريبة {{vat}} ريال، والإجمالي {{total}} ريال. جدول الدفع: {{payment}}.
## 4. القبول الإلكتروني
يُعد قبول هذه الاتفاقية إلكترونياً عبر المنصة، بعد التحقق برمز يُرسل إلى بريد المفوّض بالتوقيع، توقيعاً ملزماً للعميل.
## 5. الشروط العامة
تسري الشروط العامة لمنصة Solvix بالصيغة المعتمدة لدى الطرفين.$ar$,
$en$# Managed Inventory Service Agreement — No. {{no}}
This agreement is made between the provider of the Solvix platform (the "Provider") and {{customer}} (the "Client"), represented by {{contact}}.
## 1. Scope
The Provider's teams carry out the asset inventory of the buildings in the service scope and deliver the register, photos, labels and reports through the Platform, from {{starts_at}} to {{ends_at}}.
## 2. Client portal and sign-off
The Client follows the work through the follow-up accounts in the order form and signs off the deliverables where the order form requires it.
## 3. Price and VAT
Price SAR {{fee}} before VAT, VAT SAR {{vat}}, total SAR {{total}}. Payment schedule: {{payment}}.
## 4. Electronic acceptance
Accepting this agreement electronically on the Platform, after verification by a code sent to the authorised signatory's e-mail, is a binding signature of the Client.
## 5. General terms
The Solvix general terms apply as approved by both parties.$en$
where not exists (select 1 from public.nv_contract_templates where code = 'service');

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','058','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts'))));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;

-- ===================== NV77 — client portal, sign-off, platform owner, pages per person (= migrations/059_client_portal.sql) =====================
-- ============================================================================
-- NV77 — (1) client representative (portal) and delivery sign-off, (2) the platform owner: only he and whom he delegates
-- manage companies, contracts and requests, (3) per-user page visibility set by the system Admin.
-- Runs in every Solvix database (provider and clients); idempotent.
-- ============================================================================
begin;

-- ---------- roles and columns ----------
alter table public.nv_staff drop constraint if exists nv_staff_role_check;
alter table public.nv_staff add constraint nv_staff_role_check check(role in ('sysadmin','owner','manager','coordinator','admin','reader','client'));
alter table public.nv_staff add column if not exists projects text[];          -- client representative: project ids he follows (null = every project)
alter table public.nv_staff add column if not exists platform boolean not null default false;  -- platform owner / delegate (companies, contracts, requests)
alter table public.nv_staff add column if not exists hide text[];              -- admin pages hidden for this person (set by the system Admin)
alter table public.nv_subscription add column if not exists max_client int;
alter table public.nv_subscription add column if not exists signoff boolean not null default false;
alter table public.nv_clients add column if not exists max_client int;
alter table public.nv_clients add column if not exists signoff boolean not null default false;

-- ---------- the client representative reads nothing by default ----------
create or replace function public.nv_is_client() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role = 'client') $$;
-- «staff who may read» no longer includes the client representative: every policy and function built on it closes for him
create or replace function public.nv_can_read() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role <> 'client') $$;
create or replace function public.nv_client_project(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role = 'client' and (s.projects is null or p_id = any(s.projects))) $$;
create or replace function public.nv_client_school(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s join public.nv_schools b on b.id = p_id
    where s.user_id = auth.uid() and s.active and s.role = 'client' and (s.projects is null or b.project_id = any(s.projects))) $$;
create or replace function public.nv_client_photo(p_name text) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_is_client() and p_name like '%.jpg' and (
    exists(select 1 from public.nv_collections c where c.submitted_at is not null and public.nv_client_school(c.school_id)
      and split_part(p_name, '.', 1) in (c.asset_image, c.asset_image2, c.label_photo, c.exc_photo, c.school_image))
    or exists(select 1 from public.nv_collections c where c.submitted_at is not null and public.nv_client_school(c.school_id)
      and split_part(p_name, '.', 1) = any(coalesce(c.extra_images, '{}')))) $$;
revoke all on function public.nv_client_project(text), public.nv_client_school(text), public.nv_client_photo(text) from public, anon;
-- the read rules call them as the signed-in person (each answers only about the caller's own scope)
grant execute on function public.nv_is_client(), public.nv_client_project(text), public.nv_client_school(text), public.nv_client_photo(text) to authenticated;

drop policy if exists p_nv_sch_client on public.nv_schools;
create policy p_nv_sch_client on public.nv_schools for select to authenticated using (public.nv_client_school(id));
drop policy if exists p_nv_coll_client on public.nv_collections;
create policy p_nv_coll_client on public.nv_collections for select to authenticated using (submitted_at is not null and type_id is not null and public.nv_client_school(school_id));
drop policy if exists p_nv_proj_client on public.nv_projects;
create policy p_nv_proj_client on public.nv_projects for select to authenticated using (public.nv_client_project(id));
drop policy if exists p_nv_room_client on public.nv_room_done;
create policy p_nv_room_client on public.nv_room_done for select to authenticated using (public.nv_client_school(school_id));
drop policy if exists p_nv_emp_client on public.nv_employees;
create policy p_nv_emp_client on public.nv_employees for select to authenticated using (public.nv_is_client() and exists(
  select 1 from public.nv_collections c where c.employee_id = nv_employees.id and c.submitted_at is not null and public.nv_client_school(c.school_id)));
drop policy if exists p_nv_set_client on public.nv_settings;
create policy p_nv_set_client on public.nv_settings for select to authenticated using (public.nv_is_client());
do $$ declare t text; begin
  foreach t in array array['nv_categories','nv_types','nv_conditions','nv_rooms'] loop
    execute format('drop policy if exists p_%1$s_client on public.%1$s', t);
    execute format('create policy p_%1$s_client on public.%1$s for select to authenticated using (public.nv_is_client())', t);
  end loop;
end $$;
do $do$ begin
  execute $q$drop policy if exists p_nv_obj_client on storage.objects$q$;
  execute $q$create policy p_nv_obj_client on storage.objects for select using (bucket_id = 'nv-photos' and public.nv_client_photo(name))$q$;
exception when insufficient_privilege then raise notice 'storage policy for the client representative must be added from the dashboard (Storage → Policies)';
end $do$;

-- ---------- staff functions accept the new role ----------
create or replace function public.nv_staff_create(p_email text, p_password text, p_name text, p_role text) returns uuid
language plpgsql security definer set search_path = public, extensions, auth as $$
declare v_id uuid; v_email text := lower(trim(p_email));
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' or v_email like '%@novaro.local' then raise exception 'invalid email'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader','client') then raise exception 'invalid role'; end if;
  if p_role = 'sysadmin' and not public.nv_is_sys() then raise exception 'only the system Admin can add an Admin' using errcode = '42501'; end if;
  if p_role = 'owner' and not public.nv_is_owner() then raise exception 'only an owner can add an owner' using errcode = '42501'; end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role = 'sysadmin') and not public.nv_is_sys() then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role in ('owner','admin')) and not public.nv_is_owner() then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1))), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  insert into public.nv_staff(user_id, email, name, role) values (v_id, v_email, coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1)), p_role)
  on conflict (user_id) do update set name = excluded.name, role = excluded.role, active = true;
  return v_id;
end $$;
create or replace function public.nv_staff_set(p_user uuid, p_role text, p_active boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader','client') then raise exception 'invalid role'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own role or access'; end if;
  if not public.nv_is_sys() and (p_role = 'sysadmin' or exists(select 1 from public.nv_staff where user_id = p_user and role = 'sysadmin')) then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if not public.nv_is_owner() and (p_role = 'owner' or exists(select 1 from public.nv_staff where user_id = p_user and role in ('owner','admin'))) then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  update public.nv_staff set role = p_role, active = p_active, projects = case when p_role = 'client' then projects end where user_id = p_user;
  if not found then raise exception 'user not found'; end if;
end $$;
create or replace function public.nv_staff_projects(p_user uuid, p_projects text[]) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if not exists(select 1 from public.nv_staff where user_id = p_user and role = 'client') then raise exception 'not a client representative'; end if;
  if p_projects is not null and exists(select 1 from unnest(p_projects) x where not exists(select 1 from public.nv_projects p where p.id = x)) then raise exception 'project not found'; end if;
  update public.nv_staff set projects = case when coalesce(array_length(p_projects, 1), 0) = 0 then null else p_projects end where user_id = p_user;
end $$;
revoke all on function public.nv_staff_projects(uuid, text[]) from public, anon; grant execute on function public.nv_staff_projects(uuid, text[]) to authenticated;
create or replace function public.nv_limit_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare s public.nv_subscription; n int; lim int; what text;
begin
  if public.nv_is_sys() then return new; end if;
  select * into s from public.nv_subscription where id = 1 for update;
  if tg_table_name = 'nv_schools' then lim := s.max_schools; what := 'schools'; select count(*) into n from public.nv_schools;
  elsif tg_table_name = 'nv_employees' then lim := s.max_field; what := 'field supervisors'; select count(*) into n from public.nv_employees where not archived;
  elsif tg_table_name = 'nv_staff' then if new.role = 'sysadmin' or not new.active then return new; end if;
    if tg_op = 'UPDATE' and old.active and old.role is not distinct from new.role then return new; end if;
    if new.role = 'client' then lim := s.max_client; what := 'client accounts';
      select count(*) into n from public.nv_staff where role = 'client' and active and user_id <> new.user_id;
    else lim := s.max_staff; what := 'management accounts';
      select count(*) into n from public.nv_staff where role not in ('sysadmin','client') and active and user_id <> new.user_id; end if;
  else
    if new.type_id is null or (tg_op = 'UPDATE' and old.type_id is not null) then return new; end if;
    lim := s.max_assets; what := 'assets'; select count(*) into n from public.nv_collections where type_id is not null;
  end if;
  if lim is not null and n >= lim then raise exception 'subscription limit reached: % (%)', what, lim using errcode = 'P0001'; end if;
  return new;
end $$;
drop trigger if exists nv_limit_t on public.nv_staff;
create trigger nv_limit_t before insert or update of role, active on public.nv_staff for each row execute function public.nv_limit_trg();

-- ---------- the platform owner ----------
create or replace function public.nv_platform() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role = 'sysadmin' and s.platform) $$;
-- the first time: the oldest active Admin becomes the platform owner (he then delegates from «إدارة النظام»)
update public.nv_staff set platform = true where user_id = (select user_id from public.nv_staff where role = 'sysadmin' and active order by created_at limit 1)
  and not exists(select 1 from public.nv_staff where platform);
create or replace function public.nv_platform_set(p_user uuid, p_on boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode = '42501'; end if;
  if p_on and not exists(select 1 from public.nv_staff where user_id = p_user and role = 'sysadmin' and active) then raise exception 'make the account an Admin first'; end if;
  if not p_on and p_user = auth.uid() and not exists(select 1 from public.nv_staff where platform and active and user_id <> auth.uid()) then
    raise exception 'at least one platform owner must stay'; end if;
  update public.nv_staff set platform = coalesce(p_on, false) where user_id = p_user; if not found then raise exception 'user not found'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_staff', 'PLATFORM', p_user::text, jsonb_build_object('on', p_on));
end $$;
-- companies, contracts and requests: the platform owner only (was: any Admin)
create or replace function public.nv_clients_list() returns setof jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return query select to_jsonb(c)-array['credential_cipher','lock_token'] || jsonb_build_object('contract',
      (select jsonb_build_object('id', x.id, 'no', x.no, 'status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end, 'accepted_at', x.accepted_at, 'activated_at', x.activated_at, 'activate_error', x.activate_error)
       from public.nv_contracts x where x.client_id = c.id order by x.created_at desc limit 1))
    from public.nv_clients c order by c.created_at desc;
end $$;
create or replace function public.nv_contract_tpl_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.code, t.version desc) from public.nv_contract_templates t), '[]');
end $$;
create or replace function public.nv_contract_tpl_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contract_templates; v_code text := lower(trim(coalesce(p->>'code','')));
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_code !~ '^[a-z0-9_-]{2,40}$' then raise exception 'invalid template code'; end if;
  if length(trim(coalesce(p->>'title',''))) = 0 or length(trim(coalesce(p->>'body_ar',''))) = 0 then raise exception 'title and arabic text required'; end if;
  if coalesce(p->>'kind','licence') not in ('licence','service') then raise exception 'invalid model'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_tpl:'||v_code));
  update public.nv_contract_templates set active = false where code = v_code;
  insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en, active, created_by)
  values (v_code, coalesce((select max(version) from public.nv_contract_templates where code = v_code), 0) + 1, coalesce(p->>'kind','licence'),
    trim(p->>'title'), p->>'body_ar', coalesce(p->>'body_en',''), true, (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_contract_create(p jsonb) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare c public.nv_clients; tp public.nv_contract_templates; t jsonb; v_no text; v_tok text; v_ar text; v_en text; r public.nv_contracts;
  v_mail text := lower(trim(coalesce(p->'signer'->>'email','')));
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  select * into c from public.nv_clients where id = nullif(p->>'client_id','')::uuid; if not found then raise exception 'client not found'; end if;
  select * into tp from public.nv_contract_templates where id = nullif(p->>'template_id','')::uuid; if not found then raise exception 'template not found'; end if;
  if v_mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'signer e-mail required'; end if;
  if length(trim(coalesce(p->'signer'->>'name',''))) = 0 then raise exception 'signer name required'; end if;
  t := public.nv_contract_terms_clean(p->'terms') || jsonb_build_object('model', tp.kind);
  perform pg_advisory_xact_lock(hashtext('nv_contract_no'));
  v_no := 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-'||lpad((coalesce((select count(*) from public.nv_contracts where no like 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-%'),0)+1)::text, 4, '0');
  v_tok := encode(gen_random_bytes(32), 'hex');
  v_ar := public.nv_contract_render(tp.body_ar, c, t, v_no); v_en := public.nv_contract_render(tp.body_en, c, t, v_no);
  insert into public.nv_contracts(no, client_id, template_id, kind, token, terms, text_ar, text_en, text_hash, signer_name, signer_capacity, signer_email, signer_mobile, expires_at, created_by)
  values (v_no, c.id, tp.id, tp.kind, v_tok, t, v_ar, v_en,
    encode(digest(v_ar||E'\n--\n'||v_en||E'\n--\n'||t::text, 'sha256'), 'hex'),
    trim(p->'signer'->>'name'), nullif(trim(coalesce(p->'signer'->>'capacity','')),''), v_mail, nullif(trim(coalesce(p->'signer'->>'mobile','')),''),
    now() + make_interval(days => greatest(1, least(90, coalesce(nullif(p->>'days','')::int, 14)))),
    (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'CREATED', r.id::text, jsonb_build_object('no', r.no, 'client', c.name, 'total', t->>'total'));
  return jsonb_build_object('id', r.id, 'no', r.no, 'token', r.token, 'expires_at', r.expires_at, 'text_hash', r.text_hash);
end $$;
create or replace function public.nv_contracts_list(p_client uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(x) - array['otp_hash','text_ar','text_en'] || jsonb_build_object('status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end) order by x.created_at desc)
    from public.nv_contracts x where p_client is null or x.client_id = p_client), '[]');
end $$;
create or replace function public.nv_contract_void(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_contracts set status = 'void', void_reason = trim(p_reason), otp_hash = null where id = p_id and status = 'sent';
  if not found then raise exception 'only a contract waiting for acceptance can be cancelled'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'VOID', p_id::text, jsonb_build_object('reason', p_reason));
end $$;
create or replace function public.nv_leads_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(l) order by l.created_at desc) from (select * from public.nv_leads order by created_at desc limit 1000) l),'[]'::jsonb);
end $$;
create or replace function public.nv_lead_set(p_id uuid,p_status text,p_note text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if p_status not in('new','contacted','won','lost') then raise exception 'invalid status'; end if;
  update public.nv_leads set status=p_status,note=left(coalesce(p_note,''),2000),handled_by=auth.uid(),handled_at=now() where id=p_id;
  if not found then raise exception 'request not found'; end if;
end $$;
revoke all on function public.nv_platform_set(uuid, boolean) from public, anon; grant execute on function public.nv_platform_set(uuid, boolean) to authenticated;
-- an Admin who loses the role loses the platform flag with it
create or replace function public.nv_platform_trg() returns trigger language plpgsql as $$
begin if new.role <> 'sysadmin' or not new.active then new.platform := false; end if; return new; end $$;
drop trigger if exists nv_platform_t on public.nv_staff;
create trigger nv_platform_t before insert or update of role, active, platform on public.nv_staff for each row execute function public.nv_platform_trg();

-- ---------- pages each person sees (the system Admin decides) ----------
create or replace function public.nv_staff_hide(p_user uuid, p_hide text[]) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode = '42501'; end if;
  if coalesce(array_length(p_hide, 1), 0) > 80 or exists(select 1 from unnest(coalesce(p_hide, '{}')) x where x !~ '^[a-z0-9-]{1,40}$') then raise exception 'invalid pages'; end if;
  update public.nv_staff set hide = case when coalesce(array_length(p_hide, 1), 0) = 0 then null else p_hide end where user_id = p_user and role <> 'sysadmin';
  if not found then raise exception 'user not found'; end if;
end $$;
revoke all on function public.nv_staff_hide(uuid, text[]) from public, anon; grant execute on function public.nv_staff_hide(uuid, text[]) to authenticated;

-- ---------- delivery sign-off by the client representative ----------
create table if not exists public.nv_signoffs(id uuid primary key default gen_random_uuid(), kind text not null check(kind in ('building','project')),
  ref text not null, decision text not null check(decision in ('approved','rejected')), note text not null default '',
  by_id uuid, by_name text, at timestamptz not null default now(), snapshot jsonb not null default '{}');
create index if not exists nv_signoffs_ref on public.nv_signoffs(kind, ref, at desc);
alter table public.nv_signoffs enable row level security;
create or replace function public.nv_signoff_act(p_kind text, p_ref text, p_decision text, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare snap jsonb; r public.nv_signoffs; v_name text;
begin
  if not public.nv_is_client() then raise exception 'only the client representative' using errcode = '42501'; end if;
  if not coalesce((select signoff from public.nv_subscription where id = 1), false) then raise exception 'sign-off not in contract'; end if;
  if not public.nv_sub_ok() then raise exception 'subscription ended'; end if;
  if p_decision not in ('approved','rejected') then raise exception 'invalid decision'; end if;
  if p_decision = 'rejected' and length(trim(coalesce(p_note,''))) < 3 then raise exception 'reason required'; end if;
  if p_kind = 'building' then
    if not public.nv_client_school(p_ref) then raise exception 'not found'; end if;
    if (select completed_at from public.nv_schools where id = p_ref) is null then raise exception 'building not completed'; end if;
    select jsonb_build_object('name', b.name, 'ident', b.ident, 'completed_at', b.completed_at,
      'assets', (select count(*) from public.nv_collections c where c.school_id = b.id and c.submitted_at is not null and c.type_id is not null))
      into snap from public.nv_schools b where b.id = p_ref;
  elsif p_kind = 'project' then
    if not public.nv_client_project(p_ref) then raise exception 'not found'; end if;
    if not exists(select 1 from public.nv_schools where project_id = p_ref and status = 'active') then raise exception 'project has no buildings'; end if;
    if exists(select 1 from public.nv_schools where project_id = p_ref and status = 'active' and completed_at is null) then raise exception 'project not completed'; end if;
    select jsonb_build_object('name', p.name, 'code', p.code,
      'buildings', (select count(*) from public.nv_schools b where b.project_id = p.id and b.status = 'active'),
      'assets', (select count(*) from public.nv_collections c join public.nv_schools b on b.id = c.school_id where b.project_id = p.id and c.submitted_at is not null and c.type_id is not null))
      into snap from public.nv_projects p where p.id = p_ref;
  else raise exception 'invalid kind'; end if;
  select coalesce(nullif(s.name,''), s.email) into v_name from public.nv_staff s where s.user_id = auth.uid();
  insert into public.nv_signoffs(kind, ref, decision, note, by_id, by_name, snapshot) values (p_kind, p_ref, p_decision, trim(coalesce(p_note,'')), auth.uid(), v_name, snap) returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_signoffs', upper(p_decision), r.id::text, jsonb_build_object('kind', p_kind, 'ref', p_ref, 'note', r.note));
  return to_jsonb(r);
end $$;
create or replace function public.nv_signoff_list() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('enabled', coalesce((select signoff from public.nv_subscription where id = 1), false), 'can', public.nv_is_client(),
    'rows', coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc) from public.nv_signoffs x
      where public.nv_can_read() or (x.kind = 'building' and public.nv_client_school(x.ref)) or (x.kind = 'project' and public.nv_client_project(x.ref))), '[]'))
  where public.nv_can_read() or public.nv_is_client() $$;
revoke all on function public.nv_signoff_act(text,text,text,text), public.nv_signoff_list() from public, anon;
grant execute on function public.nv_signoff_act(text,text,text,text), public.nv_signoff_list() to authenticated;

-- ---------- who am I ----------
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
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules, 'max_projects', s.max_projects, 'max_client', s.max_client, 'signoff', s.signoff) from public.nv_subscription s where s.id = 1),
    'projects', (select to_jsonb(st.projects) from public.nv_staff st where st.user_id = auth.uid() and st.active and st.role = 'client'),
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','059','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV78 (migration 060): tax invoices, payments, payment plans, onboarding =====
-- NV78 — phase 5: tax invoices with VAT (QR of the simplified tax invoice), payments by every method, payment plans, onboarding.
-- Provider (central) project: the seller data, the invoices of every client, their payments and payment plans.
-- Issued invoices are never edited or deleted: a mistake is corrected with a credit note (إشعار دائن); numbers have no gaps.
-- Card / mada / Apple Pay go through the gateway Edge Function solvix-pay (Moyasar); bank transfer and the rest are recorded here.
-- Idempotent: safe to run again. Harmless in a client database (the tables stay empty there).
begin;

create table if not exists public.nv_billing(
  id int primary key default 1 check (id = 1),
  seller_ar text not null default '', seller_en text not null default '',
  vat_no text not null default '', cr_no text not null default '',
  address text not null default '', city text not null default '',
  bank text not null default '', iban text not null default '',
  due_days int not null default 7 check (due_days between 0 and 120),
  vat_pct numeric not null default 15 check (vat_pct between 0 and 100),
  footer text not null default '',
  gateway boolean not null default false,
  updated_at timestamptz not null default now(), updated_by text);
insert into public.nv_billing(id) values (1) on conflict do nothing;

create table if not exists public.nv_inv_seq(k text primary key, n int not null default 0);

do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists vat_no text not null default '';
    alter table public.nv_clients add column if not exists cr_no text not null default '';
    alter table public.nv_clients add column if not exists address text not null default '';
    alter table public.nv_clients add column if not exists city text not null default '';
    alter table public.nv_clients add column if not exists onboard jsonb not null default '{}';
  end if;
end $do$;

create table if not exists public.nv_invoices(
  id uuid primary key default gen_random_uuid(),
  no text not null unique,
  kind text not null default 'invoice' check (kind in ('invoice','credit')),
  ref_id uuid references public.nv_invoices(id),
  client_id uuid not null references public.nv_clients(id) on delete restrict,
  contract_id uuid, plan_id uuid,
  token text not null unique,
  issue_at timestamptz not null default now(),
  supply_from date, supply_to date, due_date date,
  seller jsonb not null, buyer jsonb not null, simplified boolean not null default true,
  lines jsonb not null,
  subtotal numeric(14,2) not null, vat_pct numeric not null, vat numeric(14,2) not null, total numeric(14,2) not null,
  paid numeric(14,2) not null default 0,
  status text not null default 'issued' check (status in ('issued','partial','paid','credited')),
  note text not null default '', reason text,
  qr text not null, hash text not null, prev_hash text,
  sent_at timestamptz, viewed_at timestamptz,
  pay_gid text, pay_url text, pay_amount numeric(14,2), pay_at timestamptz,
  created_at timestamptz not null default now(), created_by text);
create index if not exists nv_invoices_client on public.nv_invoices(client_id);
create index if not exists nv_invoices_gid on public.nv_invoices(pay_gid);

create table if not exists public.nv_payments(
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.nv_invoices(id) on delete restrict,
  amount numeric(14,2) not null check (amount > 0),
  method text not null check (method in ('bank','card','mada','applepay','stcpay','cash','cheque','other')),
  ref text not null default '',
  paid_on date not null default ((now() at time zone 'Asia/Riyadh')::date),
  note text not null default '', gateway_id text unique,
  status text not null default 'posted' check (status in ('posted','void')),
  void_reason text, created_at timestamptz not null default now(), created_by text);
create index if not exists nv_payments_inv on public.nv_payments(invoice_id);

create table if not exists public.nv_pay_plan(
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.nv_clients(id) on delete restrict,
  contract_id uuid, seq int not null, due_date date not null, label text not null,
  amount numeric(14,2) not null check (amount >= 0),
  invoice_id uuid references public.nv_invoices(id),
  status text not null default 'planned' check (status in ('planned','invoiced','skipped')),
  created_at timestamptz not null default now(), created_by text);
create index if not exists nv_pay_plan_client on public.nv_pay_plan(client_id);

alter table public.nv_billing enable row level security;
alter table public.nv_inv_seq enable row level security;
alter table public.nv_invoices enable row level security;
alter table public.nv_payments enable row level security;
alter table public.nv_pay_plan enable row level security;
revoke all on public.nv_billing, public.nv_inv_seq, public.nv_invoices, public.nv_payments, public.nv_pay_plan from public, anon, authenticated;
grant all on public.nv_billing, public.nv_inv_seq, public.nv_invoices, public.nv_payments, public.nv_pay_plan to service_role;

-- ---------- helpers ----------
create or replace function public.nv_vat_ok(v text) returns boolean language sql immutable as $$ select coalesce(v,'') ~ '^3[0-9]{13}3$' $$;
-- one TLV field of the e-invoice QR (tag, byte length, UTF-8 value); every value here is < 256 bytes
create or replace function public.nv_tlv(p_tag int, p_v text) returns bytea language sql immutable as $$
  select set_byte('\x00'::bytea, 0, p_tag) || set_byte('\x00'::bytea, 0, octet_length(convert_to(coalesce(p_v,''),'UTF8'))) || convert_to(coalesce(p_v,''),'UTF8') $$;
-- QR of a simplified tax invoice (phase 1 fields): seller name, VAT number, time stamp, total with VAT, VAT
create or replace function public.nv_inv_qr(p_seller text, p_vat_no text, p_at timestamptz, p_total numeric, p_vat numeric) returns text
language sql immutable as $$
  select replace(encode(public.nv_tlv(1, left(coalesce(p_seller,''), 100)) || public.nv_tlv(2, p_vat_no)
    || public.nv_tlv(3, to_char(p_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
    || public.nv_tlv(4, to_char(p_total, 'FM9999999999990.00')) || public.nv_tlv(5, to_char(p_vat, 'FM9999999999990.00')), 'base64'), E'\n', '') $$;

create or replace function public.nv_inv_refresh(p_id uuid) returns void
language plpgsql security definer set search_path=public as $$
declare v_paid numeric;
begin
  select coalesce(sum(amount),0) into v_paid from public.nv_payments where invoice_id = p_id and status = 'posted';
  update public.nv_invoices set paid = v_paid,
    status = case when status = 'credited' then 'credited' when v_paid >= total then 'paid' when v_paid > 0 then 'partial' else 'issued' end
  where id = p_id;
end $$;

-- makes one invoice / credit note: cleaned lines, VAT, sequential number, chained fingerprint, QR
create or replace function public.nv_inv_make(p_client uuid, p_contract uuid, p_plan uuid, p_lines jsonb, p_from date, p_to date, p_due date,
  p_note text, p_kind text, p_ref uuid, p_vat_pct numeric, p_who text) returns public.nv_invoices
language plpgsql security definer set search_path=public, extensions as $$
declare b public.nv_billing; c public.nv_clients; r public.nv_invoices; l jsonb; v_lines jsonb := '[]'; v_sub numeric := 0; v_q numeric; v_p numeric; v_a numeric;
  v_pct numeric; v_vat numeric; v_total numeric; v_key text; v_n int; v_no text; v_prev text; v_at timestamptz := now(); v_buyer jsonb; v_seller jsonb;
begin
  select * into b from public.nv_billing where id = 1;
  if b.id is null or length(trim(b.seller_ar)) = 0 or not public.nv_vat_ok(b.vat_no) then raise exception 'seller VAT number required'; end if;
  select * into c from public.nv_clients where id = p_client; if c.id is null then raise exception 'client not found'; end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 or jsonb_array_length(p_lines) > 50 then raise exception 'invoice lines required'; end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    if length(trim(coalesce(l->>'t',''))) = 0 then raise exception 'line description required'; end if;
    v_q := coalesce(nullif(l->>'q','')::numeric, 1); v_p := coalesce(nullif(l->>'p','')::numeric, 0);
    if v_q <= 0 or v_p < 0 then raise exception 'invalid line amount'; end if;
    v_p := round(v_p, 2); v_a := round(v_q * v_p, 2); v_sub := v_sub + v_a;
    v_lines := v_lines || jsonb_build_array(jsonb_build_object('t', left(trim(l->>'t'), 200), 'q', v_q, 'p', v_p, 'a', v_a));
  end loop;
  if v_sub <= 0 then raise exception 'invoice total must be positive'; end if;
  v_pct := coalesce(p_vat_pct, b.vat_pct); if v_pct < 0 or v_pct > 100 then raise exception 'invalid vat'; end if;
  v_vat := round(v_sub * v_pct / 100, 2); v_total := v_sub + v_vat;
  if p_from is not null and p_to is not null and p_to < p_from then raise exception 'end before start'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_invoices'));
  v_key := (case when p_kind = 'credit' then 'CRN-' else 'INV-' end) || to_char(v_at at time zone 'Asia/Riyadh', 'YYYY');
  insert into public.nv_inv_seq(k, n) values (v_key, 0) on conflict do nothing;
  update public.nv_inv_seq set n = n + 1 where k = v_key returning n into v_n;
  v_no := v_key || '-' || lpad(v_n::text, 5, '0');
  select hash into v_prev from public.nv_invoices order by created_at desc, no desc limit 1;
  v_seller := jsonb_build_object('name', b.seller_ar, 'name_en', b.seller_en, 'vat_no', b.vat_no, 'cr_no', b.cr_no, 'address', b.address, 'city', b.city,
    'bank', b.bank, 'iban', b.iban, 'footer', b.footer);
  v_buyer := jsonb_build_object('name', c.name, 'contact', c.contact_name, 'email', c.email, 'vat_no', coalesce(c.vat_no,''), 'cr_no', coalesce(c.cr_no,''),
    'address', coalesce(c.address,''), 'city', coalesce(c.city,''));
  insert into public.nv_invoices(no, kind, ref_id, client_id, contract_id, plan_id, token, issue_at, supply_from, supply_to, due_date, seller, buyer, simplified,
      lines, subtotal, vat_pct, vat, total, note, qr, hash, prev_hash, created_by)
    values (v_no, coalesce(p_kind,'invoice'), p_ref, c.id, p_contract, p_plan, encode(gen_random_bytes(32), 'hex'), v_at, p_from, p_to,
      coalesce(p_due, ((v_at at time zone 'Asia/Riyadh')::date + b.due_days)), v_seller, v_buyer, not public.nv_vat_ok(c.vat_no),
      v_lines, v_sub, v_pct, v_vat, v_total, coalesce(p_note,''),
      public.nv_inv_qr(b.seller_ar, b.vat_no, v_at, v_total, v_vat),
      encode(digest(v_no || '|' || to_char(v_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS') || '|' || b.vat_no || '|' || c.name || '|' || v_lines::text || '|'
        || v_total::text || '|' || v_vat::text || '|' || coalesce(v_prev,''), 'sha256'), 'hex'), v_prev, p_who)
    returning * into r;
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_invoices', 'ISSUE', r.id::text, jsonb_build_object('no', r.no, 'total', r.total, 'by', p_who));
  return r;
end $$;
revoke all on function public.nv_inv_make(uuid,uuid,uuid,jsonb,date,date,date,text,text,uuid,numeric,text) from public, anon, authenticated;
revoke all on function public.nv_inv_refresh(uuid) from public, anon, authenticated;

-- ---------- platform owner ----------
create or replace function public.nv_billing_get() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return (select to_jsonb(b) from public.nv_billing b where id = 1);
end $$;
create or replace function public.nv_billing_set(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_vat text := regexp_replace(coalesce(p->>'vat_no',''), '\s', '', 'g'); v_iban text := upper(regexp_replace(coalesce(p->>'iban',''), '\s', '', 'g'));
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  if v_iban <> '' and v_iban !~ '^SA[0-9]{22}$' then raise exception 'invalid IBAN'; end if;
  update public.nv_billing set seller_ar = left(trim(coalesce(p->>'seller_ar', seller_ar)), 160), seller_en = left(trim(coalesce(p->>'seller_en', seller_en)), 160),
    vat_no = v_vat, cr_no = left(trim(coalesce(p->>'cr_no', cr_no)), 30), address = left(trim(coalesce(p->>'address', address)), 300), city = left(trim(coalesce(p->>'city', city)), 80),
    bank = left(trim(coalesce(p->>'bank', bank)), 120), iban = v_iban, footer = left(coalesce(p->>'footer', footer), 600),
    due_days = coalesce(nullif(p->>'due_days','')::int, due_days), vat_pct = coalesce(nullif(p->>'vat_pct','')::numeric, vat_pct),
    gateway = coalesce((p->>'gateway')::boolean, gateway), updated_at = now(), updated_by = (select email from auth.users where id = auth.uid())
  where id = 1;
  return public.nv_billing_get();
end $$;
-- the buyer's tax data (a buyer with a VAT number gets a standard tax invoice, else a simplified one)
create or replace function public.nv_client_tax_set(p_client uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_vat text := regexp_replace(coalesce(p->>'vat_no',''), '\s', '', 'g');
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  update public.nv_clients set vat_no = v_vat, cr_no = left(trim(coalesce(p->>'cr_no','')), 30), address = left(trim(coalesce(p->>'address','')), 300),
    city = left(trim(coalesce(p->>'city','')), 80) where id = p_client;
  if not found then raise exception 'client not found'; end if;
  return (select jsonb_build_object('id', id, 'vat_no', vat_no, 'cr_no', cr_no, 'address', address, 'city', city) from public.nv_clients where id = p_client);
end $$;
create or replace function public.nv_inv_issue(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices; v_client uuid := nullif(p->>'client_id','')::uuid; v_contract uuid := nullif(p->>'contract_id','')::uuid;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_contract is not null and not exists(select 1 from public.nv_contracts where id = v_contract and client_id = v_client) then raise exception 'contract not found'; end if;
  r := public.nv_inv_make(v_client, v_contract, null, p->'lines', nullif(p->>'supply_from','')::date, nullif(p->>'supply_to','')::date, nullif(p->>'due_date','')::date,
    p->>'note', 'invoice', null, nullif(p->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
  return to_jsonb(r);
end $$;
-- a credit note cancels an unpaid invoice (issued invoices are never edited or deleted)
create or replace function public.nv_inv_credit(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; r public.nv_invoices;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice already credited'; end if;
  if exists(select 1 from public.nv_payments where invoice_id = o.id and status = 'posted') then raise exception 'void payments first'; end if;
  r := public.nv_inv_make(o.client_id, o.contract_id, null, o.lines, o.supply_from, o.supply_to, (now() at time zone 'Asia/Riyadh')::date,
    'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), 'credit', o.id, o.vat_pct, (select email from auth.users where id = auth.uid()));
  update public.nv_invoices set status = 'credited', reason = trim(p_reason) where id = o.id;
  update public.nv_pay_plan set status = 'planned', invoice_id = null where invoice_id = o.id;
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_add(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; v_amt numeric := round(coalesce(nullif(p->>'amount','')::numeric, 0), 2); r public.nv_payments;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  select * into o from public.nv_invoices where id = nullif(p->>'invoice_id','')::uuid for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice credited'; end if;
  if v_amt <= 0 then raise exception 'invalid amount'; end if;
  if v_amt > o.total - o.paid then raise exception 'more than remaining'; end if;
  if coalesce(p->>'method','') not in ('bank','card','mada','applepay','stcpay','cash','cheque','other') then raise exception 'invalid method'; end if;
  insert into public.nv_payments(invoice_id, amount, method, ref, paid_on, note, created_by)
    values (o.id, v_amt, p->>'method', left(trim(coalesce(p->>'ref','')), 120), coalesce(nullif(p->>'paid_on','')::date, (now() at time zone 'Asia/Riyadh')::date),
      left(coalesce(p->>'note',''), 300), (select email from auth.users where id = auth.uid())) returning * into r;
  perform public.nv_inv_refresh(o.id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT', r.id::text, jsonb_build_object('invoice', o.no, 'amount', v_amt, 'method', r.method));
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_void(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_payments;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_payments set status = 'void', void_reason = trim(p_reason) where id = p_id and status = 'posted' returning * into r;
  if r.id is null then raise exception 'payment not found'; end if;
  perform public.nv_inv_refresh(r.invoice_id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT_VOID', r.id::text, jsonb_build_object('reason', p_reason));
  return to_jsonb(r);
end $$;
-- payment plan of one client (rows already invoiced stay; planned / skipped ones are replaced)
create or replace function public.nv_plan_set(p_client uuid, p_contract uuid, p_rows jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare x jsonb; i int := 0; v_base int;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not exists(select 1 from public.nv_clients where id = p_client) then raise exception 'client not found'; end if;
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 60 then raise exception 'invalid plan'; end if;
  delete from public.nv_pay_plan where client_id = p_client and status <> 'invoiced';
  select coalesce(max(seq),0) into v_base from public.nv_pay_plan where client_id = p_client;
  for x in select * from jsonb_array_elements(p_rows) loop
    i := i + 1;
    if nullif(x->>'due_date','') is null or length(trim(coalesce(x->>'label',''))) = 0 then raise exception 'due date and label required'; end if;
    if coalesce(nullif(x->>'amount','')::numeric, -1) < 0 then raise exception 'invalid amount'; end if;
    insert into public.nv_pay_plan(client_id, contract_id, seq, due_date, label, amount, created_by)
      values (p_client, p_contract, v_base + i, (x->>'due_date')::date, left(trim(x->>'label'), 200), round((x->>'amount')::numeric, 2), (select email from auth.users where id = auth.uid()));
  end loop;
  return coalesce((select jsonb_agg(to_jsonb(r) order by r.seq) from public.nv_pay_plan r where client_id = p_client), '[]');
end $$;
create or replace function public.nv_plan_act(p_id uuid, p_act text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pl public.nv_pay_plan; r public.nv_invoices; c public.nv_contracts;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  select * into pl from public.nv_pay_plan where id = p_id for update; if pl.id is null then raise exception 'plan row not found'; end if;
  if p_act = 'skip' then if pl.status <> 'planned' then raise exception 'plan row not open'; end if; update public.nv_pay_plan set status = 'skipped' where id = p_id;
  elsif p_act = 'restore' then if pl.status <> 'skipped' then raise exception 'plan row not skipped'; end if; update public.nv_pay_plan set status = 'planned' where id = p_id;
  elsif p_act = 'invoice' then
    if pl.status <> 'planned' then raise exception 'plan row not open'; end if;
    if pl.amount <= 0 then raise exception 'invoice total must be positive'; end if;
    if pl.contract_id is not null then select * into c from public.nv_contracts where id = pl.contract_id; end if;
    r := public.nv_inv_make(pl.client_id, pl.contract_id, pl.id, jsonb_build_array(jsonb_build_object('t', pl.label, 'q', 1, 'p', pl.amount)),
      null, null, greatest(pl.due_date, (now() at time zone 'Asia/Riyadh')::date), case when c.no is not null then 'العقد ' || c.no else '' end,
      'invoice', null, nullif(c.terms->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
    update public.nv_pay_plan set status = 'invoiced', invoice_id = r.id where id = p_id;
    return to_jsonb(r);
  else raise exception 'invalid action'; end if;
  return (select to_jsonb(x) from public.nv_pay_plan x where id = p_id);
end $$;
create or replace function public.nv_billing_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return jsonb_build_object('cfg', (select to_jsonb(b) from public.nv_billing b where id = 1),
    'invoices', coalesce((select jsonb_agg(to_jsonb(i) - 'hash' order by i.issue_at desc) from public.nv_invoices i), '[]'),
    'payments', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('no', i.no, 'client_id', i.client_id) order by x.created_at desc)
      from public.nv_payments x join public.nv_invoices i on i.id = x.invoice_id), '[]'),
    'plans', coalesce((select jsonb_agg(to_jsonb(x) order by x.client_id, x.seq) from public.nv_pay_plan x), '[]'),
    'clients', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'email', c.email, 'contact_name', c.contact_name, 'cc', c.cc, 'status', c.status,
       'plan', c.plan, 'starts_at', c.starts_at, 'ends_at', c.ends_at, 'vat_no', c.vat_no, 'cr_no', c.cr_no, 'address', c.address, 'city', c.city) order by c.name) from public.nv_clients c), '[]'),
    'contracts', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'no', x.no, 'client_id', x.client_id, 'status', x.status, 'terms', x.terms, 'accepted_at', x.accepted_at) order by x.created_at desc)
      from public.nv_contracts x where x.status = 'accepted'), '[]'));
end $$;
create or replace function public.nv_onboard_mark(p_client uuid, p_step text, p_on boolean) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v jsonb;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if coalesce(p_step,'') !~ '^[a-z_]{2,20}$' then raise exception 'invalid step'; end if;
  update public.nv_clients set onboard = case when p_on then coalesce(onboard,'{}') || jsonb_build_object(p_step, now()) else coalesce(onboard,'{}') - p_step end
    where id = p_client returning onboard into v;
  if not found then raise exception 'client not found'; end if;
  return v;
end $$;
revoke all on function public.nv_billing_get(), public.nv_billing_set(jsonb), public.nv_client_tax_set(uuid,jsonb), public.nv_inv_issue(jsonb), public.nv_inv_credit(uuid,text),
  public.nv_pay_add(jsonb), public.nv_pay_void(uuid,text), public.nv_plan_set(uuid,uuid,jsonb), public.nv_plan_act(uuid,text), public.nv_billing_list(),
  public.nv_onboard_mark(uuid,text,boolean) from public, anon;
grant execute on function public.nv_billing_get(), public.nv_billing_set(jsonb), public.nv_client_tax_set(uuid,jsonb), public.nv_inv_issue(jsonb), public.nv_inv_credit(uuid,text),
  public.nv_pay_add(jsonb), public.nv_pay_void(uuid,text), public.nv_plan_set(uuid,uuid,jsonb), public.nv_plan_act(uuid,text), public.nv_billing_list(),
  public.nv_onboard_mark(uuid,text,boolean) to authenticated;

-- ---------- public invoice page (private link, no account) ----------
create or replace function public.nv_inv_view(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_invoices where token = p_token; if r.id is null then raise exception 'invalid link'; end if;
  if r.viewed_at is null then update public.nv_invoices set viewed_at = now() where id = r.id; end if;
  return to_jsonb(r) - array['id','client_id','contract_id','plan_id','token','created_by','pay_gid','pay_url','prev_hash','ref_id']
    || jsonb_build_object('remaining', case when r.kind = 'invoice' and r.status <> 'credited' then r.total - r.paid else 0 end,
      'ref_no', (select no from public.nv_invoices where id = r.ref_id),
      'credit_no', (select no from public.nv_invoices where ref_id = r.id and kind = 'credit' limit 1),
      'gateway', (select gateway from public.nv_billing where id = 1),
      'payments', coalesce((select jsonb_agg(jsonb_build_object('amount', x.amount, 'method', x.method, 'paid_on', x.paid_on) order by x.paid_on)
        from public.nv_payments x where x.invoice_id = r.id and x.status = 'posted'), '[]'));
end $$;
revoke all on function public.nv_inv_view(text) from public;
grant execute on function public.nv_inv_view(text) to anon, authenticated;

-- ---------- Edge Function solvix-pay (service role only) ----------
create or replace function public.nv_inv_pay_get(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_invoices where token = p_token; if r.id is null then raise exception 'invalid link'; end if;
  return jsonb_build_object('id', r.id, 'no', r.no, 'kind', r.kind, 'status', r.status, 'total', r.total, 'paid', r.paid,
    'remaining', case when r.kind = 'invoice' and r.status <> 'credited' then r.total - r.paid else 0 end,
    'gid', r.pay_gid, 'url', r.pay_url, 'pay_amount', r.pay_amount, 'pay_at', r.pay_at, 'buyer', r.buyer->>'name',
    'gateway', (select gateway from public.nv_billing where id = 1), 'seller', r.seller->>'name');
end $$;
create or replace function public.nv_inv_pay_link(p_id uuid, p_gid text, p_url text, p_amount numeric) returns void
language sql security definer set search_path=public as $$
  update public.nv_invoices set pay_gid = p_gid, pay_url = p_url, pay_amount = p_amount, pay_at = now() where id = p_id $$;
-- a gateway payment verified by the function against the gateway's API; one row per gateway payment id
create or replace function public.nv_inv_gateway_paid(p_id uuid, p_payment text, p_amount numeric, p_method text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; v_amt numeric := round(p_amount, 2);
begin
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if exists(select 1 from public.nv_payments where gateway_id = p_payment) then return jsonb_build_object('ok', true, 'dup', true); end if;
  if v_amt <= 0 then raise exception 'invalid amount'; end if;
  insert into public.nv_payments(invoice_id, amount, method, ref, note, gateway_id, created_by)
    values (o.id, v_amt, case when p_method in ('card','mada','applepay','stcpay') then p_method else 'card' end, p_payment, 'بوابة الدفع', p_payment, 'gateway');
  perform public.nv_inv_refresh(o.id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'GATEWAY_PAYMENT', o.id::text, jsonb_build_object('invoice', o.no, 'amount', v_amt, 'payment', p_payment));
  return jsonb_build_object('ok', true, 'dup', false, 'over', v_amt > o.total - o.paid);
end $$;
create or replace function public.nv_inv_by_gid(p_gid text) returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('id', id, 'token', token, 'no', no) from public.nv_invoices where pay_gid = p_gid limit 1 $$;
create or replace function public.nv_inv_mail_get(p_id uuid) returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('id', i.id, 'no', i.no, 'kind', i.kind, 'token', i.token, 'total', i.total, 'vat', i.vat, 'paid', i.paid, 'due_date', i.due_date, 'status', i.status,
    'seller', i.seller->>'name', 'email', c.email, 'cc', c.cc, 'name', c.name, 'contact', c.contact_name)
  from public.nv_invoices i join public.nv_clients c on c.id = i.client_id where i.id = p_id $$;
create or replace function public.nv_inv_sent(p_id uuid) returns void
language sql security definer set search_path=public as $$ update public.nv_invoices set sent_at = now() where id = p_id $$;
revoke all on function public.nv_inv_pay_get(text), public.nv_inv_pay_link(uuid,text,text,numeric), public.nv_inv_gateway_paid(uuid,text,numeric,text),
  public.nv_inv_by_gid(text), public.nv_inv_mail_get(uuid), public.nv_inv_sent(uuid) from public, anon, authenticated;
grant execute on function public.nv_inv_pay_get(text), public.nv_inv_pay_link(uuid,text,text,numeric), public.nv_inv_gateway_paid(uuid,text,numeric,text),
  public.nv_inv_by_gid(text), public.nv_inv_mail_get(uuid), public.nv_inv_sent(uuid) to service_role;

-- ---------- the client database reports this level (read by the onboarding wizard of the provider) ----------
create or replace function public.nv_usage_snapshot() returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object(
    'at', now(),
    'schools', (select count(*) from public.nv_schools),
    'schools_done', (select count(*) from public.nv_schools where completed_at is not null),
    'field', (select count(*) from public.nv_employees),
    'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active),
    'assets', (select count(*) from public.nv_collections where type_id is not null),
    'assets_7', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '7 days'),
    'assets_30', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '30 days'),
    'projects', (select count(*) from public.nv_projects where status <> 'closed'),
    'active_7', (select count(*) from public.nv_presence where at > now() - interval '7 days'),
    'last_asset', (select max(submitted_at) from public.nv_collections),
    'last_seen', (select max(at) from public.nv_presence),
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules,
        'max_schools', s.max_schools, 'max_field', s.max_field, 'max_staff', s.max_staff, 'max_assets', s.max_assets, 'max_projects', s.max_projects)
      from public.nv_subscription s where s.id = 1),
    'schema', '060') $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','060','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV81 (migration 061): report logos =====
-- NV81 — logos of the client, its consultant and the project owner on every report.
-- Run in EVERY database (client databases and the provider). Idempotent.
-- Client database: settings key «logos» {client, consultant, owner: PNG / JPEG / WebP data URL | null, names: {client, consultant, owner}}.
-- Provider database: nv_clients.logos (same shape); client-manager copies it into the client database.

do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists logos jsonb;
  end if;
end $do$;

create or replace function public.nv_logos_ok(p jsonb) returns boolean language plpgsql immutable set search_path=public as $$
declare k text; v jsonb;
begin
  if p is null or p='null'::jsonb then return true; end if;
  if jsonb_typeof(p)<>'object' or pg_column_size(p)>620000 then return false; end if;
  for k,v in select * from jsonb_each(p) loop
    if k in ('client','consultant','owner') then
      if v<>'null'::jsonb and (jsonb_typeof(v)<>'string' or length(v#>>'{}')>200000 or (v#>>'{}') !~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$') then return false; end if;
    elsif k='names' then
      if jsonb_typeof(v)<>'object' or exists(select 1 from jsonb_each(v) n where n.key not in ('client','consultant','owner') or jsonb_typeof(n.value)<>'string' or length(n.value#>>'{}')>120) then return false; end if;
    else return false; end if;
  end loop;
  return true;
end $$;

do $do$ begin
  if to_regclass('public.nv_clients') is not null and not exists(select 1 from pg_constraint where conname='nv_clients_logos_ok') then
    alter table public.nv_clients add constraint nv_clients_logos_ok check (public.nv_logos_ok(logos));
  end if;
end $do$;

-- settings: accept and project «logos» (the rest is the NV65 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  if p_data ? 'logos' and (jsonb_typeof(p_data->'logos') is distinct from 'object' or not public.nv_logos_ok(p_data->'logos')) then raise exception 'invalid logos'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'logos')='object' then jsonb_build_object('logos',d->'logos') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- ===== NV81 (migration 062): client profile archive =====
-- NV82 — the client profile archive (PROVIDER project; harmless elsewhere: it does nothing without nv_clients).
-- Every document the platform owner keeps with a client (signed contract, purchase order, invoices, letters, handover minutes…)
-- is stored in the private bucket nv-client-docs under <client id>/… and listed in nv_client_files. Files are never deleted:
-- «حذف» moves them to the archive with a reason, and they stay downloadable for the platform owner.
do $do$ begin
  if to_regclass('public.nv_clients') is null then return; end if;
  create table if not exists public.nv_client_files(
    id uuid primary key default gen_random_uuid(),
    client_id uuid not null references public.nv_clients(id) on delete restrict,
    kind text not null default 'other' check (kind in ('contract','po','invoice','letter','handover','legal','tech','other')),
    title text not null check (length(title) between 1 and 200),
    note text not null default '' check (length(note)<=2000),
    path text not null unique check (length(path)<=400),
    name text not null check (length(name) between 1 and 200),
    mime text not null default '' check (length(mime)<=120),
    size bigint not null default 0 check (size>=0 and size<=26214400),
    created_at timestamptz not null default now(),
    created_by uuid,
    created_email text not null default '',
    deleted_at timestamptz,
    deleted_by uuid,
    delete_reason text
  );
  create index if not exists nv_client_files_client on public.nv_client_files(client_id,created_at desc);
  alter table public.nv_client_files enable row level security;
  revoke all on public.nv_client_files from public,anon,authenticated;
end $do$;

insert into storage.buckets(id,name,public,file_size_limit) values('nv-client-docs','nv-client-docs',false,26214400) on conflict(id) do nothing;
update storage.buckets set public=false,file_size_limit=26214400 where id='nv-client-docs';

do $do$ begin
  execute $q$drop policy if exists p_nv_cdoc_read on storage.objects$q$;
  execute $q$drop policy if exists p_nv_cdoc_insert on storage.objects$q$;
  if to_regprocedure('public.nv_platform()') is not null then
    execute $q$create policy p_nv_cdoc_read on storage.objects for select using (bucket_id='nv-client-docs' and public.nv_platform())$q$;
    execute $q$create policy p_nv_cdoc_insert on storage.objects for insert with check (bucket_id='nv-client-docs' and public.nv_platform())$q$;
  end if;
exception when insufficient_privilege then
  raise notice 'nv-client-docs: لم تُحدَّث سياسات التخزين (لا صلاحية على storage.objects) — أضف سياستي القراءة والرفع لمالك المنصة من Storage ← Policies';
end $do$;

do $do$ begin
  if to_regclass('public.nv_client_files') is null then return; end if;

  execute $f$
  create or replace function public.nv_client_files_list(p_client uuid) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(to_jsonb(f) order by f.deleted_at nulls first,f.created_at desc) from public.nv_client_files f where f.client_id=p_client),'[]'::jsonb);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_add(p_client uuid,p jsonb) returns jsonb
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files; v_path text:=coalesce(p->>'path','');
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    if not exists(select 1 from public.nv_clients where id=p_client) then raise exception 'invalid client'; end if;
    -- the file must sit in this client's folder and already be uploaded
    if v_path !~ ('^'||p_client::text||'/[A-Za-z0-9._-]{1,250}$') then raise exception 'invalid path'; end if;
    if not exists(select 1 from storage.objects o where o.bucket_id='nv-client-docs' and o.name=v_path) then raise exception 'file not uploaded'; end if;
    insert into public.nv_client_files(client_id,kind,title,note,path,name,mime,size,created_by,created_email)
    values(p_client,coalesce(nullif(p->>'kind',''),'other'),left(coalesce(nullif(trim(p->>'title'),''),p->>'name','ملف'),200),left(coalesce(p->>'note',''),2000),v_path,
           left(coalesce(nullif(p->>'name',''),'file'),200),left(coalesce(p->>'mime',''),120),greatest(0,coalesce((p->>'size')::bigint,0)),auth.uid(),coalesce((select email from auth.users where id=auth.uid()),''))
    returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ADDED',p_client::text,jsonb_build_object('file',r.id,'title',r.title,'kind',r.kind,'name',r.name));
    return to_jsonb(r);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_archive(p_id uuid,p_reason text) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
    update public.nv_client_files set deleted_at=now(),deleted_by=auth.uid(),delete_reason=left(trim(p_reason),500) where id=p_id and deleted_at is null returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ARCHIVED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title,'reason',r.delete_reason));
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_restore(p_id uuid) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    update public.nv_client_files set deleted_at=null,deleted_by=null,delete_reason=null where id=p_id returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_RESTORED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title));
  end $b$;$f$;

  -- the client's history: audit rows of the client and of its files, newest first
  execute $f$
  create or replace function public.nv_client_history(p_client uuid,p_limit int default 200) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(x order by x.at desc) from (select a.at as at,a.operation as op,a.table_name as t,a.new_data as d,(select email from auth.users u where u.id=a.actor) as by
      from public.nv_audit a where a.row_id=p_client::text and a.table_name in ('nv_clients','nv_client_files') order by a.at desc limit least(greatest(coalesce(p_limit,200),1),1000)) x),'[]'::jsonb);
  end $b$;$f$;

  execute 'revoke all on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) from public,anon';
  execute 'grant execute on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) to authenticated';
end $do$;

-- ===== NV83 (migration 063): end of project =====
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

-- ===== NV84 (migration 064): job titles, permission matrix, projects per person, platform team =====
-- NV84 — job titles with a permission matrix, every person on his own projects, and the platform team (page by page, client by client).
-- Runs in EVERY database (client databases and the provider). Idempotent.

-- ---------- 1) job titles ----------
-- مدير المنصة = sysadmin, مالك المشروع = owner, مدير المشروع = manager, منسق المشروع = coordinator, مشرف = supervisor, مدقق = auditor,
-- قائد فريق = leader (also a field account, same e-mail), ممثل الجهة المالكة = owner_rep, ممثل الاستشاري = consultant_rep, ممثل العميل = client
alter table public.nv_staff drop constraint if exists nv_staff_role_check;
alter table public.nv_staff add constraint nv_staff_role_check check(role in ('sysadmin','owner','manager','coordinator','admin','reader','client',
  'supervisor','auditor','leader','owner_rep','consultant_rep'));
-- the representatives of the client side read only their projects, through the client policies of 059
create or replace function public.nv_rep_role(r text) returns boolean language sql immutable as $$ select r in ('client','owner_rep','consultant_rep') $$;
create or replace function public.nv_role_perm(p_role text, p text) returns boolean language sql immutable as $$
  select case p_role
    when 'sysadmin' then true
    when 'owner' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'admin' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'manager' then p in ('view','edit','delete','users','settings','catalog','review','export','import','backup')
    when 'coordinator' then p in ('view','edit','delete','catalog','review','export','import')
    when 'supervisor' then p in ('view','edit','review','export','import')
    when 'auditor' then p in ('view','review','export')
    when 'leader' then p in ('view','review','export')
    when 'reader' then p in ('view','export')
    when 'client' then p in ('view','export')
    when 'owner_rep' then p in ('view','export')
    when 'consultant_rep' then p in ('view','export')
    when 'field' then p in ('collect','edit_sent','finish','gallery','extra')
    else false end $$;

-- ---------- 2) the matrix by title (set by the system Admin; a person's own perms still override it) ----------
create table if not exists public.nv_title_perms(role text primary key, perms text[] not null default '{}', updated_at timestamptz not null default now(), updated_by text);
alter table public.nv_title_perms enable row level security;
revoke all on public.nv_title_perms from public, anon, authenticated;
create or replace function public.nv_staff_keys() returns text[] language sql immutable as $$
  select array['view','edit','delete','users','settings','catalog','review','export','import','backup'] $$;
create or replace function public.nv_title_perm(p_role text, p text) returns boolean language sql stable security definer set search_path = public as $$
  select case when p_role = 'sysadmin' then true
    else coalesce((select p = any(t.perms) from public.nv_title_perms t where t.role = case when p_role = 'admin' then 'owner' else p_role end), public.nv_role_perm(p_role, p)) end $$;
create or replace function public.nv_title_perms_get() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_perm('users') then raise exception 'not allowed' using errcode = '42501'; end if;
  return (select jsonb_agg(jsonb_build_object('role', r, 'perms', (select coalesce(jsonb_agg(k), '[]') from unnest(public.nv_staff_keys()) k where public.nv_title_perm(r, k)),
      'custom', exists(select 1 from public.nv_title_perms t where t.role = r),
      'n', (select count(*) from public.nv_staff s where s.active and case when s.role = 'admin' then 'owner' else s.role end = r)) order by o)
    from unnest(array['owner','manager','coordinator','supervisor','auditor','leader','reader','owner_rep','consultant_rep','client']) with ordinality x(r, o));
end $$;
create or replace function public.nv_title_perms_set(p_role text, p_perms text[]) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system Admin' using errcode = '42501'; end if;
  if p_role not in ('owner','manager','coordinator','supervisor','auditor','leader','reader','owner_rep','consultant_rep','client') then raise exception 'invalid title'; end if;
  if p_perms is null then delete from public.nv_title_perms where role = p_role; return; end if;
  if exists(select 1 from unnest(p_perms) k where k <> all(public.nv_staff_keys())) then raise exception 'invalid permission'; end if;
  if public.nv_rep_role(p_role) and exists(select 1 from unnest(p_perms) k where k not in ('view','export')) then raise exception 'a representative reads only'; end if;
  if 'view' <> all(p_perms) and cardinality(p_perms) > 0 then raise exception 'view is required'; end if;
  insert into public.nv_title_perms(role, perms, updated_at, updated_by) values (p_role, (select coalesce(array_agg(distinct k), '{}') from unnest(p_perms) k), now(), (select email from auth.users where id = auth.uid()))
    on conflict (role) do update set perms = excluded.perms, updated_at = now(), updated_by = excluded.updated_by;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_title_perms', 'SET', p_role, jsonb_build_object('perms', p_perms));
end $$;
revoke all on function public.nv_title_perms_get(), public.nv_title_perms_set(text, text[]) from public, anon;
grant execute on function public.nv_title_perms_get(), public.nv_title_perms_set(text, text[]) to authenticated;

create or replace function public.nv_perm(p text) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_is_sys() or (exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and coalesce((s.perms->>p)::boolean, public.nv_title_perm(s.role, p)))
     and (p in ('view','export') or public.nv_sub_ok()) and not public.nv_sub_closed()) $$;
create or replace function public.nv_approval_path_save(p_name text,p_stages jsonb,p_requirements jsonb,p_migrate boolean default false,p_reason text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare s jsonb; x text; p public.nv_approval_paths; r public.nv_approval_runs; c record; count_moved int:=0;
begin
 if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501';end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 120 or jsonb_typeof(p_stages) is distinct from 'array' then raise exception 'invalid approval path';end if;
 if jsonb_array_length(p_stages) not between 1 and 8 then raise exception 'approval path needs 1 to 8 stages';end if;
 if jsonb_typeof(p_requirements) is distinct from 'object' or exists(select 1 from jsonb_each(p_requirements) e where e.key not in('photos','serial','review') or jsonb_typeof(e.value)<>'boolean') then raise exception 'invalid approval requirements';end if;
 for s in select * from jsonb_array_elements(p_stages) loop
  if jsonb_typeof(s) is distinct from 'object' or length(trim(coalesce(s->>'name',''))) not between 1 and 120 or length(coalesce(s->>'id','')) not between 1 and 80 then raise exception 'invalid stage';end if;
  if jsonb_typeof(s->'roles') is distinct from 'array' or jsonb_typeof(s->'users') is distinct from 'array' then raise exception 'invalid stage assignees';end if;
  if jsonb_array_length(s->'roles')+jsonb_array_length(s->'users')=0 then raise exception 'stage requires an assignee';end if;
  for x in select jsonb_array_elements_text(s->'roles') loop
   if x not in('sysadmin','owner','manager','coordinator','reader') then raise exception 'invalid stage role';end if;
  end loop;
  for x in select jsonb_array_elements_text(s->'users') loop
   if not exists(select 1 from public.nv_staff where user_id::text=x and active) then raise exception 'stage user is not active';end if;
  end loop;
  if not exists(select 1 from public.nv_staff u where u.active and
   (u.role='sysadmin' or coalesce((u.perms->>'review')::boolean,public.nv_title_perm(u.role,'review'))) and
   ((s->'roles') ? u.role or (s->'users') ? u.user_id::text)) then raise exception 'stage has no active reviewer';end if;
 end loop;
 if (select count(distinct value->>'id') from jsonb_array_elements(p_stages))<>jsonb_array_length(p_stages) then raise exception 'duplicate stage identifiers';end if;
 if p_migrate and length(trim(coalesce(p_reason,''))) not between 1 and 2000 then raise exception 'reason required for rerouting existing inventory';end if;
 -- Every path editor locks the same row. Existing asset runs retain immutable path versions.
 perform 1 from public.nv_settings where id=1 for update;
 update public.nv_approval_paths set active=false where active;
 insert into public.nv_approval_paths(name,stages,requirements,active,created_by)
 values(trim(p_name),p_stages,p_requirements,true,auth.uid()) returning * into p;
 if p_migrate then
  -- Use the same asset -> run lock order as edit and decision operations.
  for c in select a.id from public.nv_collections a join public.nv_approval_runs w on w.asset_id=a.id where w.status<>'approved' order by a.id loop
   perform 1 from public.nv_collections where id=c.id for update;
   select * into r from public.nv_approval_runs where asset_id=c.id for update;
   if r.asset_id is not null and r.status<>'approved' then
    update public.nv_approval_runs set path_id=p.id,stage_index=0,status='pending',last_note=trim(p_reason),revision=revision+1,updated_at=now() where asset_id=c.id returning * into r;
    insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
    values(r.asset_id,auth.uid(),coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin'),'rerouted',p.id,0,trim(p_reason),r.revision);
    count_moved:=count_moved+1;
   end if;
  end loop;
 end if;
 insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PATH_CREATED',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',count_moved));
 return to_jsonb(p)||jsonb_build_object('migrated',count_moved);
end $$;
create or replace function public.nv_is_client() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role)) $$;
create or replace function public.nv_can_read() returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and not public.nv_rep_role(s.role))
    and (public.nv_is_sys() or not public.nv_sub_closed()) $$;
create or replace function public.nv_client_project(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role) and (s.projects is null or p_id = any(s.projects))) $$;
create or replace function public.nv_client_school(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s join public.nv_schools b on b.id = p_id
    where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role) and (s.projects is null or b.project_id = any(s.projects))) $$;
create or replace function public.nv_limit_trg() returns trigger language plpgsql security definer set search_path = public as $$
declare s public.nv_subscription; n int; lim int; what text;
begin
  if public.nv_is_sys() then return new; end if;
  select * into s from public.nv_subscription where id = 1 for update;
  if tg_table_name = 'nv_schools' then lim := s.max_schools; what := 'schools'; select count(*) into n from public.nv_schools;
  elsif tg_table_name = 'nv_employees' then lim := s.max_field; what := 'field supervisors'; select count(*) into n from public.nv_employees where not archived;
  elsif tg_table_name = 'nv_staff' then if new.role = 'sysadmin' or not new.active then return new; end if;
    if tg_op = 'UPDATE' and old.active and old.role is not distinct from new.role then return new; end if;
    if public.nv_rep_role(new.role) then lim := s.max_client; what := 'client accounts';
      select count(*) into n from public.nv_staff where public.nv_rep_role(role) and active and user_id <> new.user_id;
    else lim := s.max_staff; what := 'management accounts';
      select count(*) into n from public.nv_staff where role <> 'sysadmin' and not public.nv_rep_role(role) and active and user_id <> new.user_id; end if;
  else
    if new.type_id is null or (tg_op = 'UPDATE' and old.type_id is not null) then return new; end if;
    lim := s.max_assets; what := 'assets'; select count(*) into n from public.nv_collections where type_id is not null;
  end if;
  if lim is not null and n >= lim then raise exception 'subscription limit reached: % (%)', what, lim using errcode = 'P0001'; end if;
  return new;
end $$;
create or replace function public.nv_staff_create(p_email text, p_password text, p_name text, p_role text) returns uuid
language plpgsql security definer set search_path = public, extensions, auth as $$
declare v_id uuid; v_email text := lower(trim(p_email));
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' or v_email like '%@novaro.local' then raise exception 'invalid email'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader','client','supervisor','auditor','leader','owner_rep','consultant_rep') then raise exception 'invalid role'; end if;
  if p_role = 'sysadmin' and not public.nv_is_sys() then raise exception 'only the system Admin can add an Admin' using errcode = '42501'; end if;
  if p_role = 'owner' and not public.nv_is_owner() then raise exception 'only an owner can add an owner' using errcode = '42501'; end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role = 'sysadmin') and not public.nv_is_sys() then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if v_id is not null and exists(select 1 from public.nv_staff where user_id = v_id and role in ('owner','admin')) and not public.nv_is_owner() then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1))), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  insert into public.nv_staff(user_id, email, name, role) values (v_id, v_email, coalesce(nullif(trim(p_name),''), split_part(v_email,'@',1)), p_role)
  on conflict (user_id) do update set name = excluded.name, role = excluded.role, active = true;
  return v_id;
end $$;
create or replace function public.nv_staff_set(p_user uuid, p_role text, p_active boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_role not in ('sysadmin','owner','manager','coordinator','reader','client','supervisor','auditor','leader','owner_rep','consultant_rep') then raise exception 'invalid role'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own role or access'; end if;
  if not public.nv_is_sys() and (p_role = 'sysadmin' or exists(select 1 from public.nv_staff where user_id = p_user and role = 'sysadmin')) then
    raise exception 'only the system Admin can change an Admin' using errcode = '42501'; end if;
  if not public.nv_is_owner() and (p_role = 'owner' or exists(select 1 from public.nv_staff where user_id = p_user and role in ('owner','admin'))) then
    raise exception 'only an owner can change an owner' using errcode = '42501'; end if;
  update public.nv_staff set role = p_role, active = p_active, projects = case when p_role = 'sysadmin' then null else projects end where user_id = p_user;
  if not found then raise exception 'user not found'; end if;
end $$;
create or replace function public.nv_emp_set_login(p_emp text, p_password text) returns text
language plpgsql security definer set search_path = public, extensions, auth as $$
declare e public.nv_employees; v_email text; v_id uuid;
begin
  if not public.nv_is_admin() then raise exception 'not allowed' using errcode = '42501'; end if;
  if length(coalesce(p_password,'')) < 8 then raise exception 'password too short'; end if;
  select * into e from public.nv_employees where id = p_emp;
  if e.id is null or e.archived then raise exception 'employee not found'; end if;
  if coalesce(trim(e.email),'') <> '' then
    v_email := lower(trim(e.email));
    if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then raise exception 'invalid email'; end if;
    if exists(select 1 from public.nv_staff s join auth.users u on u.id = s.user_id where lower(u.email) = v_email and s.role <> 'leader') then raise exception 'this e-mail belongs to a management account'; end if;
    -- the supervisor already has a sign-in (old nv<number>@novaro.local or another e-mail): move it to the new e-mail, same account
    if e.user_id is not null and not exists(select 1 from auth.users where lower(email) = v_email) then
      update auth.users set email = v_email, email_confirmed_at = coalesce(email_confirmed_at, now()), updated_at = now() where id = e.user_id;
      update auth.identities set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(v_email)) where user_id = e.user_id and provider = 'email';
    end if;
  else
    v_email := 'nv' || lower(regexp_replace(e.number, '[^A-Za-z0-9]', '', 'g')) || '@novaro.local';
  end if;
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is not null and exists(select 1 from public.nv_employees x where x.user_id = v_id and x.id <> e.id) then raise exception 'this e-mail is used by another field supervisor'; end if;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                            created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email, extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('full_name', e.name, 'novaro', true), now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text, jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  end if;
  update public.nv_employees set user_id = v_id where id = p_emp;
  return v_email;
end $$;

-- ---------- 3) every person on his own projects ----------
-- nv_staff.projects (059) now holds the projects of ANY management account (null = all projects of the database; the system Admin always all)
create or replace function public.nv_scope_projects() returns text[] language sql stable security definer set search_path = public as $$
  select s.projects from public.nv_staff s where s.user_id = auth.uid() and s.active and s.role <> 'sysadmin' $$;
create or replace function public.nv_proj_in(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select case when x is null then true else p_id = any(x) end from (select public.nv_scope_projects() x) q $$;
create or replace function public.nv_sch_in(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select case when x is null then true else exists(select 1 from public.nv_schools b where b.id = p_id and b.project_id = any(x)) end from (select public.nv_scope_projects() x) q $$;
drop policy if exists p_nv_sch_scope84 on public.nv_schools;
create policy p_nv_sch_scope84 on public.nv_schools as restrictive for all to authenticated using (public.nv_proj_in(project_id)) with check (public.nv_proj_in(project_id));
drop policy if exists p_nv_coll_scope84 on public.nv_collections;
create policy p_nv_coll_scope84 on public.nv_collections as restrictive for all to authenticated using (public.nv_sch_in(school_id)) with check (public.nv_sch_in(school_id));
drop policy if exists p_nv_proj_scope84 on public.nv_projects;
create policy p_nv_proj_scope84 on public.nv_projects as restrictive for select to authenticated using (public.nv_proj_in(id));
revoke all on function public.nv_scope_projects(), public.nv_proj_in(text), public.nv_sch_in(text) from public, anon;
grant execute on function public.nv_scope_projects(), public.nv_proj_in(text), public.nv_sch_in(text) to authenticated;

create or replace function public.nv_staff_projects(p_user uuid, p_projects text[]) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_can_users() then raise exception 'not allowed' using errcode = '42501'; end if;
  if not exists(select 1 from public.nv_staff where user_id = p_user and role <> 'sysadmin') then raise exception 'user not found'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own projects'; end if;
  -- a person limited to some projects can only give those
  if public.nv_scope_projects() is not null and (p_projects is null or coalesce(array_length(p_projects, 1), 0) = 0 or exists(select 1 from unnest(p_projects) x where x <> all(public.nv_scope_projects()))) then
    raise exception 'outside your projects' using errcode = '42501'; end if;
  if p_projects is not null and exists(select 1 from unnest(p_projects) x where not exists(select 1 from public.nv_projects p where p.id = x)) then raise exception 'project not found'; end if;
  update public.nv_staff set projects = case when coalesce(array_length(p_projects, 1), 0) = 0 then null else p_projects end where user_id = p_user;
end $$;

-- ---------- 4) the platform team (provider): the platform owner gives a person pages (view / edit) and clients (all or some) ----------
alter table public.nv_staff add column if not exists plat_pages jsonb;
alter table public.nv_staff add column if not exists plat_clients uuid[];
alter table public.nv_staff drop constraint if exists nv_staff_plat_pages_ok;
create or replace function public.nv_plat_pages_ok(p jsonb) returns boolean language sql immutable as $$
  select p is null or (jsonb_typeof(p) = 'object' and not exists(select 1 from jsonb_each(p) e where e.key not in ('clients','contracts','billing','leads') or e.value not in ('"view"'::jsonb,'"edit"'::jsonb))) $$;
alter table public.nv_staff add constraint nv_staff_plat_pages_ok check(public.nv_plat_pages_ok(plat_pages));
create or replace function public.nv_plat(p_page text, p_edit boolean) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_platform() or exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and not s.platform
    and (s.plat_pages->>p_page = 'edit' or (not p_edit and s.plat_pages->>p_page = 'view'))) $$;
create or replace function public.nv_plat_cl(p_client uuid) returns boolean language sql stable security definer set search_path = public as $$
  select public.nv_platform() or exists(select 1 from public.nv_staff s where s.user_id = auth.uid() and s.active and s.plat_pages is not null
    and (s.plat_clients is null or p_client = any(s.plat_clients))) $$;
create or replace function public.nv_plat_team_set(p_user uuid, p_pages jsonb, p_clients uuid[]) returns void language plpgsql security definer set search_path = public as $$
declare v jsonb := case when p_pages is null or p_pages = '{}'::jsonb then null else (select jsonb_object_agg(key, value) from jsonb_each(p_pages) where value <> '"none"'::jsonb) end;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode = '42501'; end if;
  if p_user = auth.uid() then raise exception 'you cannot change your own access'; end if;
  if exists(select 1 from public.nv_staff where user_id = p_user and platform) then raise exception 'already a platform owner'; end if;
  if to_regclass('public.nv_clients') is not null and p_clients is not null
     and exists(select 1 from unnest(p_clients) c where not exists(select 1 from public.nv_clients x where x.id = c)) then raise exception 'client not found'; end if;
  update public.nv_staff set plat_pages = v, plat_clients = case when v is null or coalesce(array_length(p_clients, 1), 0) = 0 then null else p_clients end
    where user_id = p_user and active;
  if not found then raise exception 'user not found'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_staff', 'PLATFORM_TEAM', p_user::text, jsonb_build_object('pages', v, 'clients', p_clients));
end $$;
create or replace function public.nv_plat_team_list() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('user_id', s.user_id, 'name', s.name, 'email', s.email, 'role', s.role, 'platform', s.platform,
     'pages', s.plat_pages, 'clients', to_jsonb(s.plat_clients)) order by s.platform desc, s.name) from public.nv_staff s where s.active), '[]');
end $$;
revoke all on function public.nv_plat(text, boolean), public.nv_plat_cl(uuid), public.nv_plat_team_set(uuid, jsonb, uuid[]), public.nv_plat_team_list() from public, anon;
grant execute on function public.nv_plat(text, boolean), public.nv_plat_cl(uuid), public.nv_plat_team_set(uuid, jsonb, uuid[]), public.nv_plat_team_list() to authenticated;

create or replace function public.nv_clients_list() returns setof jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('clients', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return query select to_jsonb(c)-array['credential_cipher','lock_token'] || jsonb_build_object('contract',
      (select jsonb_build_object('id', x.id, 'no', x.no, 'status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end, 'accepted_at', x.accepted_at, 'activated_at', x.activated_at, 'activate_error', x.activate_error)
       from public.nv_contracts x where x.client_id = c.id order by x.created_at desc limit 1))
    from public.nv_clients c where public.nv_plat_cl(c.id) order by c.created_at desc;
end $$;
create or replace function public.nv_client_tax_set(p_client uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_vat text := regexp_replace(coalesce(p->>'vat_no',''), '\s', '', 'g');
begin
  if not public.nv_plat('clients', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(p_client) then raise exception 'client not allowed' using errcode='42501'; end if;
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  update public.nv_clients set vat_no = v_vat, cr_no = left(trim(coalesce(p->>'cr_no','')), 30), address = left(trim(coalesce(p->>'address','')), 300),
    city = left(trim(coalesce(p->>'city','')), 80) where id = p_client;
  if not found then raise exception 'client not found'; end if;
  return (select jsonb_build_object('id', id, 'vat_no', vat_no, 'cr_no', cr_no, 'address', address, 'city', city) from public.nv_clients where id = p_client);
end $$;
create or replace function public.nv_onboard_mark(p_client uuid, p_step text, p_on boolean) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v jsonb;
begin
  if not public.nv_plat('clients', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(p_client) then raise exception 'client not allowed' using errcode='42501'; end if;
  if coalesce(p_step,'') !~ '^[a-z_]{2,20}$' then raise exception 'invalid step'; end if;
  update public.nv_clients set onboard = case when p_on then coalesce(onboard,'{}') || jsonb_build_object(p_step, now()) else coalesce(onboard,'{}') - p_step end
    where id = p_client returning onboard into v;
  if not found then raise exception 'client not found'; end if;
  return v;
end $$;
create or replace function public.nv_contract_tpl_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('contracts', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.code, t.version desc) from public.nv_contract_templates t), '[]');
end $$;
create or replace function public.nv_contract_tpl_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contract_templates; v_code text := lower(trim(coalesce(p->>'code','')));
begin
  if not public.nv_plat('contracts', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_platform() and exists(select 1 from public.nv_staff where user_id = auth.uid() and plat_clients is not null) then raise exception 'client not allowed' using errcode='42501'; end if;
  if v_code !~ '^[a-z0-9_-]{2,40}$' then raise exception 'invalid template code'; end if;
  if length(trim(coalesce(p->>'title',''))) = 0 or length(trim(coalesce(p->>'body_ar',''))) = 0 then raise exception 'title and arabic text required'; end if;
  if coalesce(p->>'kind','licence') not in ('licence','service') then raise exception 'invalid model'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_tpl:'||v_code));
  update public.nv_contract_templates set active = false where code = v_code;
  insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en, active, created_by)
  values (v_code, coalesce((select max(version) from public.nv_contract_templates where code = v_code), 0) + 1, coalesce(p->>'kind','licence'),
    trim(p->>'title'), p->>'body_ar', coalesce(p->>'body_en',''), true, (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_contract_create(p jsonb) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare c public.nv_clients; tp public.nv_contract_templates; t jsonb; v_no text; v_tok text; v_ar text; v_en text; r public.nv_contracts;
  v_mail text := lower(trim(coalesce(p->'signer'->>'email','')));
begin
  if not public.nv_plat('contracts', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(nullif(p->>'client_id','')::uuid) then raise exception 'client not allowed' using errcode='42501'; end if;
  select * into c from public.nv_clients where id = nullif(p->>'client_id','')::uuid; if not found then raise exception 'client not found'; end if;
  select * into tp from public.nv_contract_templates where id = nullif(p->>'template_id','')::uuid; if not found then raise exception 'template not found'; end if;
  if v_mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'signer e-mail required'; end if;
  if length(trim(coalesce(p->'signer'->>'name',''))) = 0 then raise exception 'signer name required'; end if;
  t := public.nv_contract_terms_clean(p->'terms') || jsonb_build_object('model', tp.kind);
  perform pg_advisory_xact_lock(hashtext('nv_contract_no'));
  v_no := 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-'||lpad((coalesce((select count(*) from public.nv_contracts where no like 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-%'),0)+1)::text, 4, '0');
  v_tok := encode(gen_random_bytes(32), 'hex');
  v_ar := public.nv_contract_render(tp.body_ar, c, t, v_no); v_en := public.nv_contract_render(tp.body_en, c, t, v_no);
  insert into public.nv_contracts(no, client_id, template_id, kind, token, terms, text_ar, text_en, text_hash, signer_name, signer_capacity, signer_email, signer_mobile, expires_at, created_by)
  values (v_no, c.id, tp.id, tp.kind, v_tok, t, v_ar, v_en,
    encode(digest(v_ar||E'\n--\n'||v_en||E'\n--\n'||t::text, 'sha256'), 'hex'),
    trim(p->'signer'->>'name'), nullif(trim(coalesce(p->'signer'->>'capacity','')),''), v_mail, nullif(trim(coalesce(p->'signer'->>'mobile','')),''),
    now() + make_interval(days => greatest(1, least(90, coalesce(nullif(p->>'days','')::int, 14)))),
    (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'CREATED', r.id::text, jsonb_build_object('no', r.no, 'client', c.name, 'total', t->>'total'));
  return jsonb_build_object('id', r.id, 'no', r.no, 'token', r.token, 'expires_at', r.expires_at, 'text_hash', r.text_hash);
end $$;
create or replace function public.nv_contract_void(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_plat('contracts', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_contracts where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_contracts set status = 'void', void_reason = trim(p_reason), otp_hash = null where id = p_id and status = 'sent';
  if not found then raise exception 'only a contract waiting for acceptance can be cancelled'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'VOID', p_id::text, jsonb_build_object('reason', p_reason));
end $$;
create or replace function public.nv_contracts_list(p_client uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('contracts', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(x) - array['otp_hash','text_ar','text_en'] || jsonb_build_object('status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end) order by x.created_at desc)
    from public.nv_contracts x where (p_client is null or x.client_id = p_client) and public.nv_plat_cl(x.client_id)), '[]');
end $$;
create or replace function public.nv_billing_get() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('billing', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return (select to_jsonb(b) from public.nv_billing b where id = 1);
end $$;
create or replace function public.nv_billing_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('billing', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return jsonb_build_object('cfg', (select to_jsonb(b) from public.nv_billing b where id = 1),
    'invoices', coalesce((select jsonb_agg(to_jsonb(i) - 'hash' order by i.issue_at desc) from public.nv_invoices i where public.nv_plat_cl(i.client_id)), '[]'),
    'payments', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('no', i.no, 'client_id', i.client_id) order by x.created_at desc)
      from public.nv_payments x join public.nv_invoices i on i.id = x.invoice_id where public.nv_plat_cl(i.client_id)), '[]'),
    'plans', coalesce((select jsonb_agg(to_jsonb(x) order by x.client_id, x.seq) from public.nv_pay_plan x where public.nv_plat_cl(x.client_id)), '[]'),
    'clients', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'email', c.email, 'contact_name', c.contact_name, 'cc', c.cc, 'status', c.status,
       'plan', c.plan, 'starts_at', c.starts_at, 'ends_at', c.ends_at, 'vat_no', c.vat_no, 'cr_no', c.cr_no, 'address', c.address, 'city', c.city) order by c.name) from public.nv_clients c where public.nv_plat_cl(c.id)), '[]'),
    'contracts', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'no', x.no, 'client_id', x.client_id, 'status', x.status, 'terms', x.terms, 'accepted_at', x.accepted_at) order by x.created_at desc)
      from public.nv_contracts x where x.status = 'accepted' and public.nv_plat_cl(x.client_id)), '[]'));
end $$;
create or replace function public.nv_inv_issue(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices; v_client uuid := nullif(p->>'client_id','')::uuid; v_contract uuid := nullif(p->>'contract_id','')::uuid;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(nullif(p->>'client_id','')::uuid) then raise exception 'client not allowed' using errcode='42501'; end if;
  if v_contract is not null and not exists(select 1 from public.nv_contracts where id = v_contract and client_id = v_client) then raise exception 'contract not found'; end if;
  r := public.nv_inv_make(v_client, v_contract, null, p->'lines', nullif(p->>'supply_from','')::date, nullif(p->>'supply_to','')::date, nullif(p->>'due_date','')::date,
    p->>'note', 'invoice', null, nullif(p->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
  return to_jsonb(r);
end $$;
create or replace function public.nv_inv_credit(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; r public.nv_invoices;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_invoices where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice already credited'; end if;
  if exists(select 1 from public.nv_payments where invoice_id = o.id and status = 'posted') then raise exception 'void payments first'; end if;
  r := public.nv_inv_make(o.client_id, o.contract_id, null, o.lines, o.supply_from, o.supply_to, (now() at time zone 'Asia/Riyadh')::date,
    'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), 'credit', o.id, o.vat_pct, (select email from auth.users where id = auth.uid()));
  update public.nv_invoices set status = 'credited', reason = trim(p_reason) where id = o.id;
  update public.nv_pay_plan set status = 'planned', invoice_id = null where invoice_id = o.id;
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_add(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; v_amt numeric := round(coalesce(nullif(p->>'amount','')::numeric, 0), 2); r public.nv_payments;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_invoices where id = nullif(p->>'invoice_id','')::uuid)) then raise exception 'client not allowed' using errcode='42501'; end if;
  select * into o from public.nv_invoices where id = nullif(p->>'invoice_id','')::uuid for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice credited'; end if;
  if v_amt <= 0 then raise exception 'invalid amount'; end if;
  if v_amt > o.total - o.paid then raise exception 'more than remaining'; end if;
  if coalesce(p->>'method','') not in ('bank','card','mada','applepay','stcpay','cash','cheque','other') then raise exception 'invalid method'; end if;
  insert into public.nv_payments(invoice_id, amount, method, ref, paid_on, note, created_by)
    values (o.id, v_amt, p->>'method', left(trim(coalesce(p->>'ref','')), 120), coalesce(nullif(p->>'paid_on','')::date, (now() at time zone 'Asia/Riyadh')::date),
      left(coalesce(p->>'note',''), 300), (select email from auth.users where id = auth.uid())) returning * into r;
  perform public.nv_inv_refresh(o.id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT', r.id::text, jsonb_build_object('invoice', o.no, 'amount', v_amt, 'method', r.method));
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_void(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_payments;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select i.client_id from public.nv_payments x join public.nv_invoices i on i.id = x.invoice_id where x.id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_payments set status = 'void', void_reason = trim(p_reason) where id = p_id and status = 'posted' returning * into r;
  if r.id is null then raise exception 'payment not found'; end if;
  perform public.nv_inv_refresh(r.invoice_id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT_VOID', r.id::text, jsonb_build_object('reason', p_reason));
  return to_jsonb(r);
end $$;
create or replace function public.nv_plan_set(p_client uuid, p_contract uuid, p_rows jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare x jsonb; i int := 0; v_base int;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl(p_client) then raise exception 'client not allowed' using errcode='42501'; end if;
  if not exists(select 1 from public.nv_clients where id = p_client) then raise exception 'client not found'; end if;
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 60 then raise exception 'invalid plan'; end if;
  delete from public.nv_pay_plan where client_id = p_client and status <> 'invoiced';
  select coalesce(max(seq),0) into v_base from public.nv_pay_plan where client_id = p_client;
  for x in select * from jsonb_array_elements(p_rows) loop
    i := i + 1;
    if nullif(x->>'due_date','') is null or length(trim(coalesce(x->>'label',''))) = 0 then raise exception 'due date and label required'; end if;
    if coalesce(nullif(x->>'amount','')::numeric, -1) < 0 then raise exception 'invalid amount'; end if;
    insert into public.nv_pay_plan(client_id, contract_id, seq, due_date, label, amount, created_by)
      values (p_client, p_contract, v_base + i, (x->>'due_date')::date, left(trim(x->>'label'), 200), round((x->>'amount')::numeric, 2), (select email from auth.users where id = auth.uid()));
  end loop;
  return coalesce((select jsonb_agg(to_jsonb(r) order by r.seq) from public.nv_pay_plan r where client_id = p_client), '[]');
end $$;
create or replace function public.nv_plan_act(p_id uuid, p_act text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pl public.nv_pay_plan; r public.nv_invoices; c public.nv_contracts;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_pay_plan where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  select * into pl from public.nv_pay_plan where id = p_id for update; if pl.id is null then raise exception 'plan row not found'; end if;
  if p_act = 'skip' then if pl.status <> 'planned' then raise exception 'plan row not open'; end if; update public.nv_pay_plan set status = 'skipped' where id = p_id;
  elsif p_act = 'restore' then if pl.status <> 'skipped' then raise exception 'plan row not skipped'; end if; update public.nv_pay_plan set status = 'planned' where id = p_id;
  elsif p_act = 'invoice' then
    if pl.status <> 'planned' then raise exception 'plan row not open'; end if;
    if pl.amount <= 0 then raise exception 'invoice total must be positive'; end if;
    if pl.contract_id is not null then select * into c from public.nv_contracts where id = pl.contract_id; end if;
    r := public.nv_inv_make(pl.client_id, pl.contract_id, pl.id, jsonb_build_array(jsonb_build_object('t', pl.label, 'q', 1, 'p', pl.amount)),
      null, null, greatest(pl.due_date, (now() at time zone 'Asia/Riyadh')::date), case when c.no is not null then 'العقد ' || c.no else '' end,
      'invoice', null, nullif(c.terms->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
    update public.nv_pay_plan set status = 'invoiced', invoice_id = r.id where id = p_id;
    return to_jsonb(r);
  else raise exception 'invalid action'; end if;
  return (select to_jsonb(x) from public.nv_pay_plan x where id = p_id);
end $$;
create or replace function public.nv_leads_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('leads', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(l) order by l.created_at desc) from (select * from public.nv_leads order by created_at desc limit 1000) l),'[]'::jsonb);
end $$;
create or replace function public.nv_lead_set(p_id uuid,p_status text,p_note text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_plat('leads', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if p_status not in('new','contacted','won','lost') then raise exception 'invalid status'; end if;
  update public.nv_leads set status=p_status,note=left(coalesce(p_note,''),2000),handled_by=auth.uid(),handled_at=now() where id=p_id;
  if not found then raise exception 'request not found'; end if;
end $$;
do $do$ begin
  if to_regclass('public.nv_client_files') is null then return; end if;

  execute $f$
  create or replace function public.nv_client_files_list(p_client uuid) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_plat('clients',false) or not public.nv_plat_cl(p_client) then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(to_jsonb(f) order by f.deleted_at nulls first,f.created_at desc) from public.nv_client_files f where f.client_id=p_client),'[]'::jsonb);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_add(p_client uuid,p jsonb) returns jsonb
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files; v_path text:=coalesce(p->>'path','');
  begin
    if not public.nv_plat('clients',true) or not public.nv_plat_cl(p_client) then raise exception 'not allowed' using errcode='42501'; end if;
    if not exists(select 1 from public.nv_clients where id=p_client) then raise exception 'invalid client'; end if;
    -- the file must sit in this client's folder and already be uploaded
    if v_path !~ ('^'||p_client::text||'/[A-Za-z0-9._-]{1,250}$') then raise exception 'invalid path'; end if;
    if not exists(select 1 from storage.objects o where o.bucket_id='nv-client-docs' and o.name=v_path) then raise exception 'file not uploaded'; end if;
    insert into public.nv_client_files(client_id,kind,title,note,path,name,mime,size,created_by,created_email)
    values(p_client,coalesce(nullif(p->>'kind',''),'other'),left(coalesce(nullif(trim(p->>'title'),''),p->>'name','ملف'),200),left(coalesce(p->>'note',''),2000),v_path,
           left(coalesce(nullif(p->>'name',''),'file'),200),left(coalesce(p->>'mime',''),120),greatest(0,coalesce((p->>'size')::bigint,0)),auth.uid(),coalesce((select email from auth.users where id=auth.uid()),''))
    returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ADDED',p_client::text,jsonb_build_object('file',r.id,'title',r.title,'kind',r.kind,'name',r.name));
    return to_jsonb(r);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_archive(p_id uuid,p_reason text) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_plat('clients',true) or not public.nv_plat_cl((select client_id from public.nv_client_files where id=p_id)) then raise exception 'not allowed' using errcode='42501'; end if;
    if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
    update public.nv_client_files set deleted_at=now(),deleted_by=auth.uid(),delete_reason=left(trim(p_reason),500) where id=p_id and deleted_at is null returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ARCHIVED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title,'reason',r.delete_reason));
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_restore(p_id uuid) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_plat('clients',true) or not public.nv_plat_cl((select client_id from public.nv_client_files where id=p_id)) then raise exception 'not allowed' using errcode='42501'; end if;
    update public.nv_client_files set deleted_at=null,deleted_by=null,delete_reason=null where id=p_id returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_RESTORED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title));
  end $b$;$f$;

  -- the client's history: audit rows of the client and of its files, newest first
  execute $f$
  create or replace function public.nv_client_history(p_client uuid,p_limit int default 200) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_plat('clients',false) or not public.nv_plat_cl(p_client) then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(x order by x.at desc) from (select a.at as at,a.operation as op,a.table_name as t,a.new_data as d,(select email from auth.users u where u.id=a.actor) as by
      from public.nv_audit a where a.row_id=p_client::text and a.table_name in ('nv_clients','nv_client_files') order by a.at desc limit least(greatest(coalesce(p_limit,200),1),1000)) x),'[]'::jsonb);
  end $b$;$f$;

  execute 'revoke all on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) from public,anon';
  execute 'grant execute on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) to authenticated';
end $do$;

do $do$ begin
  execute $q$drop policy if exists p_nv_cdoc_read on storage.objects$q$;
  execute $q$drop policy if exists p_nv_cdoc_insert on storage.objects$q$;
  execute $q$create policy p_nv_cdoc_read on storage.objects for select using (bucket_id='nv-client-docs' and public.nv_plat('clients', false) and public.nv_plat_cl(nullif(split_part(name,'/',1),'')::uuid))$q$;
  execute $q$create policy p_nv_cdoc_insert on storage.objects for insert with check (bucket_id='nv-client-docs' and public.nv_plat('clients', true) and public.nv_plat_cl(nullif(split_part(name,'/',1),'')::uuid))$q$;
exception when insufficient_privilege then
  raise notice 'nv-client-docs: لم تُحدَّث سياسات التخزين (لا صلاحية على storage.objects)';
when invalid_text_representation then null;
end $do$;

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
    'projects', (select to_jsonb(st.projects) from public.nv_staff st where st.user_id = auth.uid() and st.active and st.role <> 'sysadmin'),
    'plat', (select jsonb_build_object('pages', st.plat_pages, 'clients', to_jsonb(st.plat_clients)) from public.nv_staff st where st.user_id = auth.uid() and st.active and st.plat_pages is not null),
    'eperms', case when public.nv_my_emp() is not null then (select coalesce(jsonb_agg(k), '[]') from unnest(array['collect','edit_sent','finish','gallery','extra']) k where public.nv_emp_perm(k)) end,
    'emp', (select to_jsonb(e) - 'user_id' from public.nv_employees e where e.user_id = auth.uid())) $$;
notify pgrst, 'reload schema';

-- ===== NV86 (migration 065): projects kept apart, a building in several projects =====
-- NV86 — every project on its own: a building may belong to several projects, work is recorded under its project,
-- closing or pausing one project stops writes only on the buildings it owns, and deliveries are per project.
-- Run in EVERY client database (harmless on the provider). Idempotent.
--
-- Model
--   nv_projects.kind            baseline | validation | reconciliation (the project type; validation never writes the register)
--   nv_projects.status          active | paused | closed (the operational state, unchanged column)
--   nv_projects.delivery_status not_started | ready | submitted | accepted | rejected (accepted / rejected only by the client sign-off)
--   nv_schools.project_id       the ONE project that writes this building's register now (baseline / reconciliation)
--   nv_project_buildings        every project a building belongs to (the writing project + any number of validation projects)
--   nv_collections.project_id   the project an asset was recorded under (provenance; set by the server)
begin;

-- ---------- 1) project type, delivery status ----------
alter table public.nv_projects add column if not exists kind text not null default 'baseline';
alter table public.nv_projects drop constraint if exists nv_projects_kind_check;
alter table public.nv_projects add constraint nv_projects_kind_check check(kind in ('baseline','validation','reconciliation'));
alter table public.nv_projects add column if not exists delivery_status text not null default 'not_started';
alter table public.nv_projects drop constraint if exists nv_projects_delivery_check;
alter table public.nv_projects add constraint nv_projects_delivery_check check(delivery_status in ('not_started','ready','submitted','accepted','rejected'));
alter table public.nv_projects add column if not exists delivery_at timestamptz;
alter table public.nv_projects add column if not exists delivery_note text not null default '';
alter table public.nv_projects add column if not exists closed_at timestamptz;
update public.nv_projects set closed_at = coalesce(closed_at, updated_at) where status = 'closed' and closed_at is null;
-- a project that the client already signed off is «accepted»
update public.nv_projects p set delivery_status = case x.decision when 'approved' then 'accepted' else 'rejected' end, delivery_at = x.at, delivery_note = x.note
  from (select distinct on (ref) ref, decision, at, note from public.nv_signoffs where kind = 'project' order by ref, at desc) x
  where x.ref = p.id and p.delivery_status = 'not_started';

-- ---------- 2) buildings in several projects ----------
create table if not exists public.nv_project_buildings(
  project_id text not null references public.nv_projects(id) on delete cascade,
  school_id text not null references public.nv_schools(id) on delete cascade,
  added_at timestamptz not null default now(), added_by text not null default '',
  primary key (project_id, school_id));
create index if not exists nv_project_buildings_school on public.nv_project_buildings(school_id);
alter table public.nv_project_buildings enable row level security;
revoke all on public.nv_project_buildings from public, anon, authenticated;
grant select on public.nv_project_buildings to authenticated;
insert into public.nv_project_buildings(project_id, school_id, added_by)
  select project_id, id, 'NV86' from public.nv_schools where project_id is not null on conflict do nothing;

-- the asset knows its project
alter table public.nv_collections add column if not exists project_id text references public.nv_projects(id) on delete set null;
create index if not exists nv_collections_project on public.nv_collections(project_id);
update public.nv_collections c set project_id = b.project_id from public.nv_schools b where b.id = c.school_id and c.project_id is null and b.project_id is not null;

-- ---------- 3) helpers ----------
-- a project that does not accept writes now
create or replace function public.nv_proj_locked(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select p_id is not null and exists(select 1 from public.nv_projects p where p.id = p_id and p.status <> 'active') $$;
-- a building whose writing project is paused / closed
create or replace function public.nv_sch_locked(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_schools b join public.nv_projects p on p.id = b.project_id where b.id = p_id and p.status <> 'active') $$;
-- every person on his own projects (NV84): a building is in scope when its writing project or any linked project is
create or replace function public.nv_sch_in(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select case when x is null then true else exists(select 1 from public.nv_schools b where b.id = p_id and b.project_id = any(x))
    or exists(select 1 from public.nv_project_buildings l where l.school_id = p_id and l.project_id = any(x)) end
  from (select public.nv_scope_projects() x) q $$;
create or replace function public.nv_client_school(p_id text) returns boolean language sql stable security definer set search_path = public as $$
  select not public.nv_sub_closed() and exists(select 1 from public.nv_staff s join public.nv_schools b on b.id = p_id
    where s.user_id = auth.uid() and s.active and public.nv_rep_role(s.role) and (s.projects is null or b.project_id = any(s.projects)
      or exists(select 1 from public.nv_project_buildings l where l.school_id = b.id and l.project_id = any(s.projects)))) $$;
revoke all on function public.nv_proj_locked(text), public.nv_sch_locked(text) from public, anon;
grant execute on function public.nv_proj_locked(text), public.nv_sch_locked(text) to authenticated;

drop policy if exists p_nv_sch_scope84 on public.nv_schools;
create policy p_nv_sch_scope84 on public.nv_schools as restrictive for all to authenticated using (public.nv_sch_in(id)) with check (public.nv_proj_in(project_id));
drop policy if exists p_nv_pb_read on public.nv_project_buildings;
create policy p_nv_pb_read on public.nv_project_buildings for select to authenticated
  using (((public.nv_can_read() or public.nv_my_emp() is not null) and public.nv_proj_in(project_id)) or public.nv_client_project(project_id));

-- ---------- 4) server rules ----------
-- buildings: no change while the writing project is paused / closed, except handing the building to another project;
-- a validation project never writes the register
create or replace function public.nv_sch_p86() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op <> 'DELETE' and new.project_id is not null and exists(select 1 from public.nv_projects where id = new.project_id and kind = 'validation') then
    raise exception 'validation project cannot own a building'; end if;
  if public.nv_is_sys() then return case when tg_op = 'DELETE' then old else new end; end if;
  if tg_op = 'INSERT' then
    if public.nv_proj_locked(new.project_id) then raise exception 'project closed'; end if; return new; end if;
  if tg_op = 'DELETE' then
    if public.nv_proj_locked(old.project_id) then raise exception 'project closed'; end if; return old; end if;
  if public.nv_proj_locked(new.project_id) and new.project_id is distinct from old.project_id then raise exception 'project closed'; end if;
  if public.nv_proj_locked(old.project_id) and (to_jsonb(new) - 'project_id') is distinct from (to_jsonb(old) - 'project_id') then raise exception 'project closed'; end if;
  return new;
end $$;
drop trigger if exists nv_sch_p86_t on public.nv_schools;
create trigger nv_sch_p86_t before insert or update or delete on public.nv_schools for each row execute function public.nv_sch_p86();

-- the writing project changed: the building joins the new project; leaving an OPEN project moves its assets along,
-- leaving a CLOSED project keeps the old project's link and assets (they stay part of its delivery). Defined below (nv_sch_p86_after).
create or replace function public.nv_sch_p86_after() returns trigger language plpgsql as $$ begin return null; end $$;
drop trigger if exists nv_sch_p86_a on public.nv_schools;
create trigger nv_sch_p86_a after insert or update of project_id on public.nv_schools for each row execute function public.nv_sch_p86_after();

-- assets: recorded under the building's writing project; no write while that project is paused / closed
create or replace function public.nv_coll_p86() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    if not public.nv_is_sys() and public.nv_sch_locked(old.school_id) then raise exception 'project closed'; end if; return old; end if;
  if current_setting('solvix.p86', true) = 'on' then return new; end if;
  if tg_op = 'INSERT' or new.school_id is distinct from old.school_id then
    new.project_id := (select project_id from public.nv_schools where id = new.school_id);
  else new.project_id := old.project_id; end if;
  if not public.nv_is_sys() and (public.nv_sch_locked(new.school_id) or (tg_op = 'UPDATE' and public.nv_sch_locked(old.school_id))) then raise exception 'project closed'; end if;
  return new;
end $$;
drop trigger if exists nv_coll_p86_t on public.nv_collections;
create trigger nv_coll_p86_t before insert or update or delete on public.nv_collections for each row execute function public.nv_coll_p86();

-- moving the provenance of an asset is not a data change: the approval stays where it is
create or replace function public.nv_approval_track() returns trigger
language plpgsql security definer set search_path=public as $$
declare r public.nv_approval_runs; pid uuid; ignored text[]:=array['updated_at','review_status','review_note','reviewed_at','reviewed_by',
 'label_photo','label_at','label_by','label_check','label_printed_at','no','project_id'];
begin
 if new.submitted_at is null or new.type_id is null then
  if tg_op='UPDATE' and exists(select 1 from public.nv_approval_runs where asset_id=new.id) then
   raise exception 'submitted inventory cannot be reverted to a draft; return it for correction';
  end if;
  return null;
 end if;
 select * into r from public.nv_approval_runs where asset_id=new.id for update;
 if r.asset_id is null then
  select id into pid from public.nv_approval_paths where active;
  insert into public.nv_approval_runs(asset_id,path_id) values(new.id,pid) returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'submitted',pid,0,r.revision);
 elsif tg_op='UPDATE' and ((to_jsonb(old)-ignored) is distinct from (to_jsonb(new)-ignored) or (old.review_status='ok' and new.review_status is distinct from 'ok' and exists(select 1 from public.nv_approval_paths where id=r.path_id and coalesce((requirements->>'review')::boolean,false)))) then
  update public.nv_approval_runs set status='pending',stage_index=0,revision=revision+1,last_note='',updated_at=now() where asset_id=new.id returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'data_changed',r.path_id,0,'تغيرت بيانات الأصل؛ أعيد الاعتماد من المرحلة الأولى',r.revision);
 end if;
 return null;
end $$;

-- rooms marked done and inventory plans follow the same rule
create or replace function public.nv_sch_ref_p86() returns trigger language plpgsql security definer set search_path = public as $$
declare v text;
begin
  if public.nv_is_sys() then return case when tg_op = 'DELETE' then old else new end; end if;
  v := case when tg_op = 'DELETE' then to_jsonb(old)->>tg_argv[0] else to_jsonb(new)->>tg_argv[0] end;
  if public.nv_sch_locked(v) then raise exception 'project closed'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_room_p86_t on public.nv_room_done;
create trigger nv_room_p86_t before insert or update or delete on public.nv_room_done for each row execute function public.nv_sch_ref_p86('school_id');
drop trigger if exists nv_plan_p86_t on public.nv_inventory_plans;
create trigger nv_plan_p86_t before insert or update on public.nv_inventory_plans for each row execute function public.nv_sch_ref_p86('building_id');
drop trigger if exists nv_cycle_p86_t on public.nv_inventory_cycles;
create trigger nv_cycle_p86_t before insert on public.nv_inventory_cycles for each row execute function public.nv_sch_ref_p86('building_id');

-- the client's project sign-off sets the delivery status
create or replace function public.nv_signoff_p86() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.kind = 'project' then
    update public.nv_projects set delivery_status = case new.decision when 'approved' then 'accepted' else 'rejected' end,
      delivery_at = new.at, delivery_note = new.note where id = new.ref;
  end if;
  return null;
end $$;
drop trigger if exists nv_signoff_p86_t on public.nv_signoffs;
create trigger nv_signoff_p86_t after insert on public.nv_signoffs for each row execute function public.nv_signoff_p86();

-- ---------- 5) RPCs ----------
create or replace function public.nv_project_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_projects; o public.nv_projects; v_id text:=nullif(trim(p->>'id'),''); v_status text:=coalesce(nullif(p->>'status',''),'active');
  v_kind text; lim int; n int; who text:=(select email from public.nv_staff where user_id=auth.uid());
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if v_id is not null then select * into o from public.nv_projects where id=v_id; if o.id is null then raise exception 'project not found'; end if;
    if not public.nv_proj_in(v_id) then raise exception 'outside your projects' using errcode='42501'; end if; end if;
  v_kind:=coalesce(nullif(p->>'kind',''),o.kind,'baseline');
  if v_status not in('active','paused','closed') then raise exception 'invalid status'; end if;
  if v_kind not in('baseline','validation','reconciliation') then raise exception 'invalid kind'; end if;
  if o.id is not null and v_kind<>o.kind and (exists(select 1 from public.nv_project_buildings where project_id=v_id) or exists(select 1 from public.nv_collections where project_id=v_id)) then
    raise exception 'kind locked'; end if;
  if length(trim(coalesce(p->>'code','')))=0 or length(trim(coalesce(p->>'name','')))=0 then raise exception 'code and name required'; end if;
  if nullif(p->>'starts_on','') is not null and nullif(p->>'ends_on','') is not null and (p->>'ends_on')::date<(p->>'starts_on')::date then raise exception 'end before start'; end if;
  if exists(select 1 from public.nv_projects where lower(trim(code))=lower(trim(p->>'code')) and id is distinct from v_id) then raise exception 'project code exists'; end if;
  if v_status<>'closed' and not public.nv_is_sys() and (o.id is null or o.status='closed') then
    select max_projects into lim from public.nv_subscription where id=1;
    select count(*) into n from public.nv_projects where status<>'closed' and id is distinct from v_id;
    if lim is not null and n+1>lim then raise exception 'subscription limit reached: projects (%)',lim; end if;
  end if;
  if v_id is null then
    if public.nv_scope_projects() is not null then raise exception 'outside your projects' using errcode='42501'; end if;
    insert into public.nv_projects(code,name,client,status,kind,starts_on,ends_on,notes,updated_by,closed_at)
    values(trim(p->>'code'),trim(p->>'name'),coalesce(p->>'client',''),v_status,v_kind,nullif(p->>'starts_on','')::date,nullif(p->>'ends_on','')::date,coalesce(p->>'notes',''),who,
      case when v_status='closed' then now() end) returning * into r;
  else
    update public.nv_projects set code=trim(p->>'code'),name=trim(p->>'name'),client=coalesce(p->>'client',client),status=v_status,kind=v_kind,
      starts_on=nullif(p->>'starts_on','')::date,ends_on=nullif(p->>'ends_on','')::date,notes=coalesce(p->>'notes',notes),updated_at=now(),updated_by=who,
      closed_at=case when v_status='closed' then coalesce(closed_at,now()) end
    where id=v_id returning * into r;
    if o.status is distinct from v_status then
      insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_projects','STATUS',v_id,jsonb_build_object('from',o.status,'to',v_status)); end if;
  end if;
  return to_jsonb(r);
end $$;

create or replace function public.nv_project_delete(p_id text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_perm('delete') then raise exception 'not allowed' using errcode='42501'; end if;
  if not public.nv_proj_in(p_id) then raise exception 'outside your projects' using errcode='42501'; end if;
  if exists(select 1 from public.nv_schools where project_id=p_id) or exists(select 1 from public.nv_project_buildings where project_id=p_id)
     or exists(select 1 from public.nv_collections where project_id=p_id) then raise exception 'project has buildings'; end if;
  delete from public.nv_projects where id=p_id;
end $$;

-- add / remove buildings of a project. A baseline / reconciliation project becomes the writing project of a building
-- that has none or whose writing project is closed; a validation project only reads, any number of them per building.
create or replace function public.nv_project_link(p_project text, p_add text[], p_remove text[]) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr public.nv_projects; b public.nv_schools; x text; w text; added int:=0; removed int:=0; who text:=coalesce((select email from public.nv_staff where user_id=auth.uid()),'');
  busy jsonb:='[]';
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  select * into pr from public.nv_projects where id=p_project;
  if pr.id is null then raise exception 'project not found'; end if;
  if not public.nv_proj_in(p_project) then raise exception 'outside your projects' using errcode='42501'; end if;
  if pr.status='closed' and not public.nv_is_sys() then raise exception 'project closed'; end if;
  foreach x in array coalesce(p_add,'{}') loop
    select * into b from public.nv_schools where id=x for update;
    if b.id is null or not public.nv_sch_in(x) then raise exception 'building not found'; end if;
    if exists(select 1 from public.nv_project_buildings where project_id=p_project and school_id=x) then continue; end if;
    if pr.kind='validation' then
      insert into public.nv_project_buildings(project_id,school_id,added_by) values(p_project,x,who);
    else
      if b.project_id is not null and b.project_id<>p_project and exists(select 1 from public.nv_projects where id=b.project_id and status<>'closed') then
        select code into w from public.nv_projects where id=b.project_id;
        busy:=busy||jsonb_build_object('id',x,'name',b.name,'project',w); continue; end if;
      update public.nv_schools set project_id=p_project where id=x;
    end if;
    added:=added+1;
  end loop;
  foreach x in array coalesce(p_remove,'{}') loop
    if not exists(select 1 from public.nv_project_buildings where project_id=p_project and school_id=x) and not exists(select 1 from public.nv_schools where id=x and project_id=p_project) then continue; end if;
    if exists(select 1 from public.nv_schools where id=x and project_id=p_project) then
      perform set_config('solvix.p86keep','on',true);
      update public.nv_schools set project_id=null where id=x;
      perform set_config('solvix.p86keep','off',true);
    end if;
    delete from public.nv_project_buildings where project_id=p_project and school_id=x;
    removed:=removed+1;
  end loop;
  if busy<>'[]' and added=0 and removed=0 then raise exception 'building has an open writing project: %', (select string_agg(distinct v->>'project',', ') from jsonb_array_elements(busy) v); end if;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_project_buildings','LINK',p_project,
    jsonb_build_object('add',to_jsonb(coalesce(p_add,'{}')),'remove',to_jsonb(coalesce(p_remove,'{}')),'busy',busy));
  return jsonb_build_object('added',added,'removed',removed,'busy',busy);
end $$;

-- removing a building from its writing project keeps its assets recorded under that project
create or replace function public.nv_sch_p86_after() returns trigger language plpgsql security definer set search_path = public as $$
declare who text := coalesce((select email from public.nv_staff where user_id = auth.uid()), '');
begin
  if tg_op = 'UPDATE' and old.project_id is not distinct from new.project_id then return null; end if;
  if new.project_id is not null then
    insert into public.nv_project_buildings(project_id, school_id, added_by) values (new.project_id, new.id, who) on conflict do nothing; end if;
  if tg_op = 'UPDATE' and old.project_id is not null and current_setting('solvix.p86keep', true) is distinct from 'on'
     and not exists(select 1 from public.nv_projects where id = old.project_id and status = 'closed') then
    delete from public.nv_project_buildings where project_id = old.project_id and school_id = new.id;
    perform set_config('solvix.p86', 'on', true);
    update public.nv_collections set project_id = new.project_id where school_id = new.id and project_id is not distinct from old.project_id;
    perform set_config('solvix.p86', 'off', true);
  end if;
  return null;
end $$;

-- the team marks the delivery ready / submitted; accepted / rejected come only from the client's sign-off
create or replace function public.nv_project_delivery(p_project text, p_status text, p_note text default '') returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_projects;
begin
  if not (public.nv_perm('edit') or public.nv_perm('export')) then raise exception 'not allowed' using errcode='42501'; end if;
  if not public.nv_proj_in(p_project) then raise exception 'outside your projects' using errcode='42501'; end if;
  if p_status not in ('not_started','ready','submitted') then raise exception 'invalid delivery status'; end if;
  select * into r from public.nv_projects where id=p_project for update;
  if r.id is null then raise exception 'project not found'; end if;
  if r.delivery_status='accepted' and not public.nv_is_sys() then raise exception 'delivery already accepted'; end if;
  update public.nv_projects set delivery_status=p_status, delivery_at=now(), delivery_note=left(coalesce(p_note,''),500) where id=p_project returning * into r;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_projects','DELIVERY',p_project,jsonb_build_object('status',p_status,'note',r.delivery_note));
  return to_jsonb(r);
end $$;
revoke all on function public.nv_project_link(text,text[],text[]), public.nv_project_delivery(text,text,text) from public, anon;
grant execute on function public.nv_project_link(text,text[],text[]), public.nv_project_delivery(text,text,text) to authenticated;

-- ---------- 6) database status card ----------
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','065','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV87 (migration 066): reconciliation rules — locked room, QR / serial conflict =====
-- NV87 — reconciliation rules (phase 2 of the approved project design). Run in EVERY client database after 055 and 065. Idempotent.
--  (1) a room that could not be entered (locked, no key, no access) is recorded as «locked»: its assets stay «لم تُفحص» (not inspected),
--      never «مدرج ولم يُعثر عليه», even after the session is closed. «اكتمل حصر الغرفة» still turns the unseen assets of an entered room into not found.
--  (2) when the QR points to one unit but the serial read on the nameplate belongs to another unit (or differs from the unit's registered serial),
--      the result is one review item «تحتاج مراجعة»: no observation, no move, no link until a reviewer chooses the real unit.
begin;
alter table public.nv_recon_rooms add column if not exists state text not null default 'done';
alter table public.nv_recon_rooms drop constraint if exists nv_recon_rooms_state_check;
alter table public.nv_recon_rooms add constraint nv_recon_rooms_state_check check(state in ('done','locked'));
alter table public.nv_recon_rooms add column if not exists reason text not null default '';
alter table public.nv_recon_rooms add column if not exists photo text;
alter table public.nv_recon_entries drop constraint if exists nv_recon_entries_kind_check;
alter table public.nv_recon_entries add constraint nv_recon_entries_kind_check check(kind in('manual','unknown_code','dup_code','qr_serial'));
alter table public.nv_recon_entries add column if not exists serial_owner text;

-- a room is «done» (entered and finished) or «locked» (could not be entered: reason required); null reopens it
create or replace function public.nv_recon_room_state(p_cycle uuid,p_floor text,p_room text,p_state text,p_reason text default '',p_photo text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;r public.nv_recon_rooms;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_state is not null and p_state not in('done','locked') then raise exception 'invalid room state';end if;
 if p_state='locked' and length(btrim(coalesce(p_reason,''))) not between 3 and 300 then raise exception 'LOCK_REASON_REQUIRED: اكتب سبب تعذّر دخول الغرفة';end if;
 if p_state is null then
  delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);
 else
  delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room) and (floor,room_number)<>(btrim(p_floor),btrim(p_room));
  insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor,state,reason,photo) values(c.id,btrim(p_floor),btrim(p_room),auth.uid(),p_state,case when p_state='locked' then btrim(p_reason) else '' end,case when p_state='locked' then nullif(left(coalesce(p_photo,''),120),'') end)
  on conflict (cycle_id,floor,room_number) do update set state=excluded.state,reason=excluded.reason,photo=excluded.photo,done_at=now(),actor=auth.uid() returning * into r;
 end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,reason,actor) values(c.id,case p_state when 'done' then 'recon_room_done' when 'locked' then 'recon_room_locked' else 'recon_room_reopened' end,
  jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room),'state',p_state,'photo',r.photo),btrim(coalesce(p_reason,'')),auth.uid());
 return to_jsonb(r);
end $$;

create or replace function public.nv_recon_room(p_cycle uuid,p_floor text,p_room text,p_done boolean) returns void
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_done then insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor,state) values(c.id,btrim(p_floor),btrim(p_room),auth.uid(),'done') on conflict (cycle_id,floor,room_number) do update set state='done',reason='',photo=null,done_at=now(),actor=auth.uid();
 else delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,actor) values(c.id,case when p_done then 'recon_room_done' else 'recon_room_reopened' end,jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room)),auth.uid());
end $$;

create or replace function public.nv_recon_scan(p_cycle uuid,p_code text,p_no bigint,p_actual jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;a public.nv_collections;n int;o public.nv_inventory_observations;actual jsonb;code text:=left(btrim(coalesce(p_code,'')),120);e public.nv_recon_entries;sr text;other text;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_actual->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_actual->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p_actual->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p_actual->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p_actual->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_actual->>'room_name_id') then raise exception 'invalid room name';end if;
 actual:=jsonb_build_object('school_id',c.building_id,'floor',btrim(p_actual->>'floor'),'room_number',btrim(p_actual->>'room_number'),'room_name_id',nullif(p_actual->>'room_name_id',''),'condition_id',nullif(p_actual->>'condition_id',''),'note',left(coalesce(p_actual->>'note',''),1000));
 -- the unique number first: the Solvix number (QR) or the customer's asset number
 if p_no is not null then select count(*) into n from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else
  if public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
  select count(*) into n from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;
 end if;
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مسجل لأكثر من أصل في السجل' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 if p_no is not null then select * into a from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else select * into a from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;end if;
 -- NV87: the serial read on the nameplate must belong to the unit the QR points to; otherwise review, never an automatic link or move
 sr:=public.nv_identity_norm(p_actual->>'serial');
 if sr<>'' then
  select z.id into other from public.nv_collections z where z.id<>a.id and z.type_id is not null and z.submitted_at is not null and public.nv_identity_norm(z.serial)=sr order by z.no limit 1;
  if other is not null or (public.nv_identity_norm(a.serial)<>'' and public.nv_identity_norm(a.serial)<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=a.id and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),a.id,left(btrim(p_actual->>'serial'),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_actual->>'serial'),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=a.id;
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  -- the same QR in a second place: never merged, goes to review
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),a.id,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,a.id,public.nv_inventory_asset44(a),actual||jsonb_build_object('quantity',a.quantity),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',a.id,to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;

create or replace function public.nv_recon_items(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb:='[]';e jsonb;o public.nv_inventory_observations;en public.nv_recon_entries;a public.nv_collections;
 st text;why text;seen jsonb;cand jsonb;ids jsonb;rm public.nv_recon_rooms;ow public.nv_collections;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 select coalesce(jsonb_agg(x->>'id'),'[]') into ids from jsonb_array_elements(c.expected) x;
 for e in select * from jsonb_array_elements(c.expected) loop
  seen:=null;why:='';
  select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=e->>'id';
  if found then seen:=o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code');
  else
   select * into en from public.nv_recon_entries where cycle_id=c.id and linked_asset=e->>'id' and kind in('manual','qr_serial') order by at limit 1;
   if found then seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,'via','serial','entry',en.id);end if;
  end if;
  -- NV87: a unit whose QR was read with another unit's serial waits for the review item of that conflict
  if seen is null and exists(select 1 from public.nv_recon_entries x where x.cycle_id=c.id and x.kind='qr_serial' and x.asset_id=e->>'id' and x.linked_asset is null) then continue;end if;
  select * into rm from public.nv_recon_rooms r where r.cycle_id=c.id and public.nv_identity_norm(r.floor)=public.nv_identity_norm(e->>'floor') and public.nv_identity_norm(r.room_number)=public.nv_identity_norm(e->>'room_number');
  if seen is not null then st:=case when public.nv_recon_loc(e)=public.nv_recon_loc(seen) then 'matched' else 'moved' end;
  -- NV87: a locked room is «not inspected», never «empty» — not even after the session is closed
  elsif rm.state='locked' then st:='not_checked';why:='الغرفة مقفلة / تعذّر الوصول — لم تُفحص'||coalesce(nullif(': '||rm.reason,': '),'');
  elsif c.status='closed' or rm.state='done' then
   st:='not_found';why:=case when c.status='closed' then 'لم يُعثر عليه حتى إغلاق الجلسة' else 'لم يُعثر عليه بعد اكتمال حصر غرفته' end;
  else st:='not_checked';end if;
  items:=items||jsonb_build_object('key','a:'||(e->>'id'),'status',st,'why',why,'ref',e,'seen',seen,'room_locked',coalesce(rm.state='locked',false));
 end loop;
 -- an asset read by its code but registered outside the session's reference
 for o in select * from public.nv_inventory_observations x where x.cycle_id=c.id and not ids ? x.asset_id loop
  select * into a from public.nv_collections where id=o.asset_id;
  if c.category_id is null or a.category_id=c.category_id then st:='moved';why:='مسجل في السجل بموقع آخر خارج نطاق الجلسة';
  else st:='review';why:='الأصل من فئة أخرى غير فئة الجلسة';end if;
  items:=items||jsonb_build_object('key','o:'||o.asset_id,'status',st,'why',why,'ref',o.snapshot,'seen',o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code'));
 end loop;
 for en in select * from public.nv_recon_entries x where x.cycle_id=c.id order by x.at,x.id loop
  if en.kind in('manual','qr_serial') and en.linked_asset is not null and ids ? en.linked_asset then continue;end if;
  seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,
    'serial',en.serial,'type_id',en.type_id,'brand',en.brand,'model',en.model,'label_state',en.label_state,'plate_state',en.plate_state,'photo',en.photo,'code',en.code);
  cand:='[]';
  if en.kind='qr_serial' then
   select * into ow from public.nv_collections where id=en.serial_owner;
   if en.linked_asset is not null then st:='moved';why:='رُبط بأصل مسجل خارج نطاق الجلسة';
   else st:='review';why:='تعارض: الرمز «'||en.code||'» يشير إلى أصل، والرقم التسلسلي «'||en.serial||'» '||case when ow.id is not null then 'يخص أصلاً آخر في السجل' else 'لا يطابق الرقم المسجل لهذا الأصل' end||' — لا نقل ولا ربط تلقائي';end if;
   select coalesce(jsonb_agg(public.nv_inventory_asset44(z) order by z.no),'[]') into cand from public.nv_collections z where z.id in (en.asset_id,en.serial_owner);
   items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',(select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=coalesce(en.linked_asset,en.asset_id)),'seen',seen,'candidates',cand,'kind',en.kind);
   continue;
  elsif en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في السجل المعتمد';
  elsif en.kind='dup_code' then st:='review';why:=case when en.asset_id is null then 'الرقم «'||en.code||'» مسجل لأكثر من أصل' else 'رمز مكرر: نفس الرمز قُرئ في موقع آخر في هذه الجلسة' end;
  elsif en.linked_asset is not null then st:='unregistered';why:='أضيف للسجل بعد الاعتماد';
  else
   -- a proposed match needs the serial AND a supporting field (type, brand or model); never the name or the place alone
   select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x
    where public.nv_identity_norm(en.serial)<>'' and public.nv_identity_norm(x->>'serial')=public.nv_identity_norm(en.serial)
      and ((en.type_id is not null and x->>'type_id'=en.type_id) or (en.brand<>'' and public.nv_identity_norm(x->>'brand')=public.nv_identity_norm(en.brand)) or (en.model<>'' and public.nv_identity_norm(x->>'model')=public.nv_identity_norm(en.model)));
   if jsonb_array_length(cand)=1 then st:='review';why:='مطابقة مقترحة بالرقم التسلسلي — تحتاج تأكيد المراجع';
   elsif jsonb_array_length(cand)>1 then st:='review';why:='الرقم التسلسلي يطابق أكثر من أصل — لا ربط تلقائي';
   elsif public.nv_identity_norm(en.serial)='' and (en.label_state='unreadable' or en.plate_state='unreadable') then st:='review';why:='الملصق أو لوحة البيانات غير مقروءة';
   else st:='unregistered';why:='موجود ميدانيًا وغير مسجل في السجل';end if;
  end if;
  items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',case when en.asset_id is not null then (select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=en.asset_id) end,'seen',seen,'candidates',cand,'kind',en.kind);
 end loop;
 return items;
end $$;

create or replace function public.nv_recon_result(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb;sett jsonb;out jsonb:='[]';it jsonb;sv jsonb;cnt jsonb;
begin
 c:=public.nv_recon_cycle(p_cycle,false);
 items:=public.nv_recon_items(c.id);
 select coalesce(jsonb_object_agg(k,v),'{}') into sett from (select distinct on (item_key) item_key k,to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) v
  from public.nv_recon_settlements s where s.cycle_id=c.id order by item_key,at desc,id desc) q;
 for it in select * from jsonb_array_elements(items) loop
  sv:=sett->(it->>'key');
  it:=it||jsonb_build_object('settlement',sv,'exception',it->>'status' in('moved','unregistered','not_found','review'),
    'open',it->>'status' in('moved','unregistered','not_found','review') and not (sv is not null and sv->>'decision'='approved' and sv->>'action'<>'keep_open'));
  out:=out||it;
 end loop;
 select jsonb_build_object('matched',count(*) filter(where x->>'status'='matched'),'moved',count(*) filter(where x->>'status'='moved'),'unregistered',count(*) filter(where x->>'status'='unregistered'),
  'not_found',count(*) filter(where x->>'status'='not_found'),'review',count(*) filter(where x->>'status'='review'),'not_checked',count(*) filter(where x->>'status'='not_checked'),'locked',count(*) filter(where (x->>'room_locked')::boolean),
  'exceptions',count(*) filter(where (x->>'exception')::boolean),'open',count(*) filter(where (x->>'open')::boolean),'reference',jsonb_array_length(c.expected)) into cnt from jsonb_array_elements(out) x;
 return jsonb_build_object('cycle',to_jsonb(c)-'previous','items',out,'counts',cnt,
  'project',(select coalesce(nullif(s.customer,''),(select data->>'app_name' from public.nv_settings where id=1),'') from public.nv_subscription s where s.id=1),
  'rooms',coalesce((select jsonb_agg(jsonb_build_object('floor',f,'room_number',r,'assets',n,'done',coalesce(st,'')='done','state',coalesce(st,''),'reason',coalesce(rs,''),'photo',ph,'by',ab,'at',da) order by f,r) from (
     select g.f,g.r,g.n,z.state st,z.reason rs,z.photo ph,coalesce(z.actor_label,public.nv_inventory_actor44(z.actor)) ab,z.done_at da
     from (select x->>'floor' f,x->>'room_number' r,count(*) n from jsonb_array_elements(c.expected) x group by 1,2) g
     left join public.nv_recon_rooms z on z.cycle_id=c.id and public.nv_identity_norm(z.floor)=public.nv_identity_norm(g.f) and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(g.r)
     union all select z.floor,z.room_number,0,z.state,z.reason,z.photo,coalesce(z.actor_label,public.nv_inventory_actor44(z.actor)),z.done_at from public.nv_recon_rooms z where z.cycle_id=c.id and not exists(select 1 from jsonb_array_elements(c.expected) x where public.nv_identity_norm(z.floor)=public.nv_identity_norm(x->>'floor') and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(x->>'room_number'))) q),'[]'),
  'history',coalesce((select jsonb_agg(to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) order by s.at desc) from public.nv_recon_settlements s where s.cycle_id=c.id),'[]'),
  'can_settle',public.nv_perm('review') and public.nv_sub_ok());
end $$;

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in('nv_recon_items','nv_recon_scan','nv_recon_room','nv_recon_room_state','nv_recon_result') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_recon_(scan|room|room_state|result)\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','066','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV88 (migration 067): project reference copy — dated, sealed, never written to the register =====
-- NV88 — project reference copy (phase 3 of the approved project design). Run in EVERY client database after 065 and 066. Idempotent.
--  (1) a validation / reconciliation project works against a FIXED, DATED reference copy of the register: taken from the register
--      (nv_project_ref_take) or imported from the customer's own Excel register (begin → add in chunks → seal). Once sealed it is
--      never changed: rows cannot be updated or deleted, its SHA-256 is stored and can be re-checked (nv_project_ref_verify).
--      Building a reference NEVER writes nv_collections.
--  (2) an inventory / matching plan may name a project and its sealed reference: the session then takes its expected list from the
--      reference (that building, category and rooms), not from the live register. An imported reference is matched on its own
--      numbers (customer asset number / Solvix number) and serials.
--  (3) a session of a validation project never changes the register: «تحديث الموقع» and «إضافة للسجل» are refused; the reviewer
--      records the decision only. A session of a paused / closed project accepts no new results.
begin;
-- ---------- 1) the reference copy ----------
create table if not exists public.nv_project_refs(
 id uuid primary key default gen_random_uuid(),
 project_id text not null references public.nv_projects(id),
 no int not null,
 source text not null check(source in('register','import')),
 status text not null default 'draft' check(status in('draft','sealed')),
 file_name text not null default '', note text not null default '',
 as_of date not null default current_date,
 total int not null default 0, n int not null default 0, buildings int not null default 0,
 sha256 text,
 created_at timestamptz not null default now(), created_by uuid, created_label text not null default '',
 sealed_at timestamptz);
create unique index if not exists nv_project_refs_no on public.nv_project_refs(project_id,no);
create table if not exists public.nv_project_ref_rows(
 ref_id uuid not null references public.nv_project_refs(id) on delete cascade,
 seq int not null, school_id text not null, data jsonb not null,
 primary key(ref_id,seq));
create index if not exists nv_project_ref_rows_school on public.nv_project_ref_rows(ref_id,school_id);
alter table public.nv_project_refs enable row level security;
alter table public.nv_project_ref_rows enable row level security;
revoke all on public.nv_project_refs, public.nv_project_ref_rows from public, anon, authenticated;
grant select on public.nv_project_refs to authenticated;
drop policy if exists p_nv_refs_read on public.nv_project_refs;
create policy p_nv_refs_read on public.nv_project_refs for select to authenticated using (public.nv_can_read() and public.nv_proj_in(project_id));

-- sealed = frozen: no row is added, changed or removed, and the header never changes
create or replace function public.nv_ref_rows_guard() returns trigger language plpgsql security definer set search_path = public as $$
declare st text;
begin
  select status into st from public.nv_project_refs where id = case when tg_op = 'DELETE' then old.ref_id else new.ref_id end;
  if st = 'sealed' and coalesce(current_setting('solvix.refdrop', true), '') <> 'on' then
    raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_ref_rows_guard_t on public.nv_project_ref_rows;
create trigger nv_ref_rows_guard_t before insert or update or delete on public.nv_project_ref_rows for each row execute function public.nv_ref_rows_guard();
create or replace function public.nv_refs_guard() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and old.status = 'sealed' then raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  if tg_op = 'DELETE' and old.status = 'sealed' and coalesce(current_setting('solvix.refdrop', true), '') <> 'on' then
    raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_refs_guard_t on public.nv_project_refs;
create trigger nv_refs_guard_t before update or delete on public.nv_project_refs for each row execute function public.nv_refs_guard();

-- the plans and sessions carry the project and its reference
alter table public.nv_inventory_plans add column if not exists project_id text references public.nv_projects(id);
alter table public.nv_inventory_plans add column if not exists ref_id uuid references public.nv_project_refs(id);
alter table public.nv_inventory_cycles add column if not exists project_id text references public.nv_projects(id);
alter table public.nv_inventory_cycles add column if not exists ref_id uuid references public.nv_project_refs(id);

-- ---------- 2) helpers ----------
create or replace function public.nv_ref_hash(p_ref uuid) returns text language sql stable security definer set search_path = public, extensions as $$
  select encode(digest(coalesce(string_agg(r.seq::text || '|' || r.school_id || '|' || r.data::text, E'\n' order by r.seq), ''), 'sha256'), 'hex')
  from public.nv_project_ref_rows r where r.ref_id = p_ref $$;
-- the buildings a project works on: its own (writing) buildings and the linked ones
create or replace function public.nv_proj_has_school(p_project text, p_school text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_project_buildings l where l.project_id = p_project and l.school_id = p_school)
      or exists(select 1 from public.nv_schools b where b.id = p_school and b.project_id = p_project) $$;
create or replace function public.nv_ref_proj(p_project text, p_write boolean) returns public.nv_projects
language plpgsql stable security definer set search_path = public as $$
declare pr public.nv_projects;
begin
  if p_write and (not public.nv_perm('edit') or not public.nv_sub_ok()) then raise exception 'not allowed' using errcode = '42501'; end if;
  if not p_write and not public.nv_can_read() then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into pr from public.nv_projects where id = p_project;
  if pr.id is null or not public.nv_proj_in(p_project) then raise exception 'project not found'; end if;
  if p_write and pr.status <> 'active' and not public.nv_is_sys() then raise exception 'project closed'; end if;
  if p_write and pr.kind not in ('validation','reconciliation') then raise exception 'REF_KIND: النسخة المرجعية لمشاريع التدقيق والمطابقة فقط'; end if;
  return pr;
end $$;
create or replace function public.nv_ref_label() returns text language sql stable security definer set search_path = public as $$
  select coalesce((select coalesce(nullif(s.name,''), s.email) from public.nv_staff s where s.user_id = auth.uid()),
                  (select e.name from public.nv_employees e where e.user_id = auth.uid()), '') $$;
create or replace function public.nv_ref_seal_i(p_ref uuid) returns public.nv_project_refs language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs; v_n int; v_b int;
begin
  select * into r from public.nv_project_refs where id = p_ref for update;
  select count(*), count(distinct school_id) into v_n, v_b from public.nv_project_ref_rows where ref_id = p_ref;
  if v_n <> r.total then raise exception 'REF_INCOMPLETE: وصل % من % سطر — أعد رفع الأجزاء الناقصة', v_n, r.total; end if;
  update public.nv_project_refs set status = 'sealed', n = v_n, buildings = v_b, sha256 = public.nv_ref_hash(p_ref), sealed_at = now() where id = p_ref returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data)
    values (auth.uid(), 'nv_project_refs', 'SEAL', p_ref::text, jsonb_build_object('project', r.project_id, 'no', r.no, 'source', r.source, 'n', r.n, 'sha256', r.sha256, 'as_of', r.as_of));
  return r;
end $$;

-- ---------- 3) RPCs ----------
-- (a) a copy of the register of the project's buildings, now. Sealed at once.
create or replace function public.nv_project_ref_take(p_project text, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare pr public.nv_projects; r public.nv_project_refs; v_n int;
begin
  pr := public.nv_ref_proj(p_project, true);
  perform pg_advisory_xact_lock(hashtext('nv_ref:' || p_project));
  select count(*) into v_n from public.nv_collections a where a.type_id is not null and a.submitted_at is not null and public.nv_proj_has_school(p_project, a.school_id);
  if v_n = 0 then raise exception 'REF_EMPTY: لا توجد أصول مرسلة في مباني المشروع'; end if;
  if v_n > 50000 then raise exception 'REF_TOO_BIG: أكثر من 50000 أصل'; end if;
  insert into public.nv_project_refs(project_id, no, source, note, as_of, total, created_by, created_label)
    values (p_project, coalesce((select max(no) from public.nv_project_refs where project_id = p_project), 0) + 1, 'register', left(btrim(coalesce(p_note,'')), 500),
            (now() at time zone 'Asia/Riyadh')::date, v_n, auth.uid(), public.nv_ref_label()) returning * into r;
  insert into public.nv_project_ref_rows(ref_id, seq, school_id, data)
    select r.id, row_number() over (order by a.school_id, a.no), a.school_id, public.nv_inventory_asset44(a)
    from public.nv_collections a where a.type_id is not null and a.submitted_at is not null and public.nv_proj_has_school(p_project, a.school_id);
  r := public.nv_ref_seal_i(r.id);
  return to_jsonb(r);
end $$;

-- (b) the customer's own register from Excel: begin → add (≤ 1000 rows a call, retry-safe by position) → seal
create or replace function public.nv_project_ref_begin(p_project text, p_file text, p_total int, p_as_of date, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare pr public.nv_projects; r public.nv_project_refs;
begin
  pr := public.nv_ref_proj(p_project, true);
  if coalesce(p_total, 0) not between 1 and 50000 then raise exception 'REF_TOO_BIG: من 1 إلى 50000 سطر'; end if;
  if p_as_of is null or p_as_of > current_date + 1 then raise exception 'REF_DATE: حدد تاريخ السجل (لا يكون في المستقبل)'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_ref:' || p_project));
  delete from public.nv_project_refs where project_id = p_project and status = 'draft' and created_by = auth.uid();
  insert into public.nv_project_refs(project_id, no, source, file_name, note, as_of, total, created_by, created_label)
    values (p_project, coalesce((select max(no) from public.nv_project_refs where project_id = p_project), 0) + 1, 'import', left(btrim(coalesce(p_file,'')), 200),
            left(btrim(coalesce(p_note,'')), 500), p_as_of, p_total, auth.uid(), public.nv_ref_label()) returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_project_ref_add(p_ref uuid, p_start int, p_rows jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs; x jsonb; i int; v_seq int; d jsonb; q text;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or r.status <> 'draft' then raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  perform public.nv_ref_proj(r.project_id, true);
  if r.created_by is distinct from auth.uid() then raise exception 'not allowed' using errcode = '42501'; end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 1000 then raise exception 'invalid rows'; end if;
  if coalesce(p_start, 0) < 1 or p_start + jsonb_array_length(p_rows) - 1 > r.total then raise exception 'invalid row position'; end if;
  for x, i in select e, o from jsonb_array_elements(p_rows) with ordinality t(e, o) loop
    v_seq := p_start + i - 1;
    if jsonb_typeof(x) is distinct from 'object' then raise exception 'السطر %: بيانات غير صالحة', v_seq; end if;
    if not public.nv_proj_has_school(r.project_id, x->>'school_id') then raise exception 'السطر %: المبنى ليس ضمن مباني المشروع', v_seq; end if;
    if length(btrim(coalesce(x->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(x->>'room_number',''))) not between 1 and 100 then raise exception 'السطر %: الدور والغرفة مطلوبان', v_seq; end if;
    if coalesce(x->>'type_id','') <> '' and not exists(select 1 from public.nv_types where id = x->>'type_id') then raise exception 'السطر %: نوع الأصل غير موجود', v_seq; end if;
    if coalesce(x->>'category_id','') <> '' and not exists(select 1 from public.nv_categories where id = x->>'category_id') then raise exception 'السطر %: الفئة غير موجودة', v_seq; end if;
    if coalesce(x->>'room_name_id','') <> '' and not exists(select 1 from public.nv_rooms where id = x->>'room_name_id') then raise exception 'السطر %: اسم الغرفة غير موجود', v_seq; end if;
    if coalesce(x->>'condition_id','') <> '' and not exists(select 1 from public.nv_conditions where id = x->>'condition_id') then raise exception 'السطر %: الحالة غير موجودة', v_seq; end if;
    q := coalesce(nullif(x->>'quantity',''), '1');
    if q !~ '^\d{1,6}$' then raise exception 'السطر %: الكمية غير صالحة', v_seq; end if;
    if coalesce(x->>'no','') <> '' and x->>'no' !~ '^\d{1,15}$' then raise exception 'السطر %: رقم Solvix غير صالح', v_seq; end if;
    -- the same shape as a register snapshot (nv_inventory_asset44); the id is the position in the file
    d := jsonb_build_object('id', 'R' || v_seq, 'no', nullif(x->>'no','')::bigint, 'type_id', nullif(x->>'type_id',''), 'school_id', x->>'school_id',
      'floor', btrim(x->>'floor'), 'room_number', btrim(x->>'room_number'), 'room_name_id', nullif(x->>'room_name_id',''), 'condition_id', nullif(x->>'condition_id',''),
      'quantity', q::int, 'serial', left(btrim(coalesce(x->>'serial','')), 256), 'brand', left(btrim(coalesce(x->>'brand','')), 120), 'model', left(btrim(coalesce(x->>'model','')), 120),
      'category_id', nullif(x->>'category_id',''), 'tag', left(btrim(coalesce(x->>'tag','')), 120), 'desc', left(btrim(coalesce(x->>'desc','')), 300));
    insert into public.nv_project_ref_rows(ref_id, seq, school_id, data) values (p_ref, v_seq, x->>'school_id', d)
      on conflict (ref_id, seq) do update set school_id = excluded.school_id, data = excluded.data;
  end loop;
  return (select count(*) from public.nv_project_ref_rows where ref_id = p_ref);
end $$;
create or replace function public.nv_project_ref_seal(p_ref uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null then raise exception 'reference not found'; end if;
  if r.status = 'sealed' then return to_jsonb(r); end if;
  perform public.nv_ref_proj(r.project_id, true);
  if r.created_by is distinct from auth.uid() then raise exception 'not allowed' using errcode = '42501'; end if;
  if exists(select 1 from public.nv_project_ref_rows a join public.nv_project_ref_rows b on b.ref_id = a.ref_id and b.seq > a.seq
     and public.nv_identity_norm(b.data->>'tag') = public.nv_identity_norm(a.data->>'tag') where a.ref_id = p_ref and public.nv_identity_norm(a.data->>'tag') <> '') then
    raise exception 'REF_DUP_TAG: رقم أصل مكرر في الملف'; end if;
  return to_jsonb(public.nv_ref_seal_i(p_ref));
end $$;
-- the stored hash against the rows now (proof that nothing changed)
create or replace function public.nv_project_ref_verify(p_ref uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.nv_project_refs; h text;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or not public.nv_can_read() or not public.nv_proj_in(r.project_id) then raise exception 'reference not found'; end if;
  h := public.nv_ref_hash(p_ref);
  return jsonb_build_object('ok', r.status = 'sealed' and h = r.sha256, 'sha256', r.sha256, 'now', h, 'n', (select count(*) from public.nv_project_ref_rows where ref_id = p_ref));
end $$;
create or replace function public.nv_project_ref_rows(p_ref uuid, p_offset int default 0, p_limit int default 1000) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or not public.nv_can_read() or not public.nv_proj_in(r.project_id) then raise exception 'reference not found'; end if;
  return coalesce((select jsonb_agg(data order by seq) from (select seq, data from public.nv_project_ref_rows where ref_id = p_ref order by seq
    offset greatest(coalesce(p_offset,0),0) limit least(greatest(coalesce(p_limit,1000),1),2000)) q), '[]');
end $$;
create or replace function public.nv_project_refs_list(p_project text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.nv_ref_proj(p_project, false);
  return coalesce((select jsonb_agg(to_jsonb(r) || jsonb_build_object('used', (select count(*) from public.nv_inventory_plans p where p.ref_id = r.id)
      + (select count(*) from public.nv_inventory_cycles c where c.ref_id = r.id)) order by r.no desc)
    from public.nv_project_refs r where r.project_id = p_project and (r.status = 'sealed' or r.created_by = auth.uid())), '[]');
end $$;
-- a draft goes at any time; a sealed copy only when no plan or session used it (with a reason, kept in the audit log)
create or replace function public.nv_project_ref_drop(p_ref uuid, p_reason text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref for update;
  if r.id is null then raise exception 'reference not found'; end if;
  if r.status = 'draft' then
    perform public.nv_ref_proj(r.project_id, true);
    if r.created_by is distinct from auth.uid() and not public.nv_perm('delete') then raise exception 'not allowed' using errcode = '42501'; end if;
  else
    if not public.nv_perm('delete') or not public.nv_proj_in(r.project_id) then raise exception 'not allowed' using errcode = '42501'; end if;
    if exists(select 1 from public.nv_inventory_plans where ref_id = p_ref) or exists(select 1 from public.nv_inventory_cycles where ref_id = p_ref) then
      raise exception 'REF_USED: استُخدمت هذه النسخة في خطة أو جلسة ولا تُحذف'; end if;
    if length(btrim(coalesce(p_reason,''))) < 3 then raise exception 'DELETE_REASON_REQUIRED: اكتب سبب الحذف'; end if;
  end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, old_data)
    values (auth.uid(), 'nv_project_refs', 'DELETE', p_ref::text, to_jsonb(r) || jsonb_build_object('reason', btrim(coalesce(p_reason,''))));
  perform set_config('solvix.refdrop', 'on', true);
  delete from public.nv_project_refs where id = p_ref;
  perform set_config('solvix.refdrop', '', true);
end $$;

-- ---------- 4) sessions on a project ----------
-- a plan / session of an active project that works on the building is allowed even when the building's writing project is closed
create or replace function public.nv_sch_ref_p86() returns trigger language plpgsql security definer set search_path = public as $$
declare v text; pj text;
begin
  if public.nv_is_sys() then return case when tg_op = 'DELETE' then old else new end; end if;
  v := case when tg_op = 'DELETE' then to_jsonb(old)->>tg_argv[0] else to_jsonb(new)->>tg_argv[0] end;
  pj := case when tg_op = 'DELETE' then to_jsonb(old)->>'project_id' else to_jsonb(new)->>'project_id' end;
  if pj is not null then
    if public.nv_proj_locked(pj) then raise exception 'project closed'; end if;
    if public.nv_proj_has_school(pj, v) then return case when tg_op = 'DELETE' then old else new end; end if;
  end if;
  if public.nv_sch_locked(v) then raise exception 'project closed'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
-- a session of a paused / closed project accepts no new results
create or replace function public.nv_cycle_res_p88() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() and exists(select 1 from public.nv_inventory_cycles c where c.id = new.cycle_id and public.nv_proj_locked(c.project_id)) then
    raise exception 'project closed'; end if;
  return new;
end $$;
drop trigger if exists nv_obs_p88_t on public.nv_inventory_observations;
create trigger nv_obs_p88_t before insert or update on public.nv_inventory_observations for each row execute function public.nv_cycle_res_p88();
drop trigger if exists nv_rent_p88_t on public.nv_recon_entries;
create trigger nv_rent_p88_t before insert or update on public.nv_recon_entries for each row execute function public.nv_cycle_res_p88();
drop trigger if exists nv_rroom_p88_t on public.nv_recon_rooms;
create trigger nv_rroom_p88_t before insert or update on public.nv_recon_rooms for each row execute function public.nv_cycle_res_p88();

-- the session takes its expected list from the reference: that building, category and rooms
create or replace function public.nv_inventory_start44(p_plan uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare p public.nv_inventory_plans;c public.nv_inventory_cycles;prev public.nv_inventory_cycles;expected jsonb;begin
 select * into p from public.nv_inventory_plans where id=p_plan for update;
 if not found or not public.nv_inventory_access44(p.owner_id,true) then raise exception 'not permitted' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where plan_id=p.id and status='open';if found then return to_jsonb(c);end if;
 if p.ref_id is not null then
  if not exists(select 1 from public.nv_project_refs where id=p.ref_id and status='sealed') then raise exception 'REF_NOT_SEALED: النسخة المرجعية غير مختومة';end if;
  select coalesce(jsonb_agg(r.data order by r.seq),'[]') into expected from public.nv_project_ref_rows r where r.ref_id=p.ref_id and r.school_id=p.building_id
   and (p.category_id is null or r.data->>'category_id'=p.category_id or (r.data->>'category_id' is null and exists(select 1 from public.nv_types t where t.id=r.data->>'type_id' and t.cat=p.category_id)))
   and (jsonb_array_length(p.rooms)=0 or exists(select 1 from jsonb_array_elements(p.rooms) m where public.nv_identity_norm(m->>'floor')=public.nv_identity_norm(r.data->>'floor') and public.nv_identity_norm(m->>'room_number')=public.nv_identity_norm(r.data->>'room_number')));
 else
  select coalesce(jsonb_agg(public.nv_inventory_asset44(a) order by a.no),'[]') into expected from public.nv_collections a where public.nv_inventory_scope44(a,p.building_id,p.rooms,p.asset_ids) and (p.category_id is null or a.category_id=p.category_id);
 end if;
 if jsonb_array_length(expected)>5000 then raise exception 'نطاق الدورة أكبر من 5000 سجل؛ قسّم الخطة إلى غرف أو مجموعات أصغر';end if;
 select * into prev from public.nv_inventory_cycles where plan_id=p.id and status='closed' order by closed_at desc,id desc limit 1;
 insert into public.nv_inventory_cycles(plan_id,building_id,owner_id,name,due_date,rooms,asset_ids,expected,previous,previous_id,actor,recon,category_id,project_id,ref_id)
 values(p.id,p.building_id,p.owner_id,p.name,p.due_date,p.rooms,p.asset_ids,expected,coalesce(prev.snapshot,'[]'),prev.id,auth.uid(),coalesce(p.recon,false),p.category_id,p.project_id,p.ref_id) returning * into c;
 insert into public.nv_inventory_events(cycle_id,action,actor) values(c.id,'cycle_opened',auth.uid());return to_jsonb(c);
end $$;

-- an imported reference is matched on its own numbers and serials (the live register is not read)
create or replace function public.nv_recon_scan_ref(c public.nv_inventory_cycles,code text,p_no bigint,actual jsonb,p_serial text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare n int;x jsonb;o public.nv_inventory_observations;e public.nv_recon_entries;sr text:=public.nv_identity_norm(p_serial);other text;
begin
 if p_no is null and public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
 select count(*) into n from jsonb_array_elements(c.expected) z where (p_no is not null and (z->>'no')::bigint=p_no) or (p_no is null and public.nv_identity_norm(z->>'tag')=public.nv_identity_norm(code));
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مكرر في النسخة المرجعية' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 select z into x from jsonb_array_elements(c.expected) z where (p_no is not null and (z->>'no')::bigint=p_no) or (p_no is null and public.nv_identity_norm(z->>'tag')=public.nv_identity_norm(code));
 if sr<>'' then
  select z->>'id' into other from jsonb_array_elements(c.expected) z where z->>'id'<>x->>'id' and public.nv_identity_norm(z->>'serial')=sr limit 1;
  if other is not null or (public.nv_identity_norm(x->>'serial')<>'' and public.nv_identity_norm(x->>'serial')<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=x->>'id' and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),x->>'id',left(btrim(p_serial),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_serial),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=x->>'id';
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),x->>'id',actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,x->>'id',x,actual||jsonb_build_object('quantity',coalesce((x->>'quantity')::int,1)),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',x->>'id',to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;
revoke all on function public.nv_recon_scan_ref(public.nv_inventory_cycles,text,bigint,jsonb,text) from public, anon, authenticated;
-- a session that never writes the register: a validation project, or an imported reference
create or replace function public.nv_cycle_audit_only(c public.nv_inventory_cycles) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_projects p where p.id = c.project_id and p.kind = 'validation')
      or exists(select 1 from public.nv_project_refs r where r.id = c.ref_id and r.source = 'import') $$;

-- ---------- 5) the session functions, now reading the reference ----------
create or replace function public.nv_inventory_plan44(p_id uuid,p_revision int,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare p public.nv_inventory_plans;r jsonb;v_recon boolean:=coalesce((p_data->>'recon')::boolean,false);v_cat text:=nullif(p_data->>'category_id','');ids jsonb:=coalesce(p_data->'asset_ids','[]');rooms jsonb:=coalesce(p_data->'rooms','[]');v_ref uuid:=nullif(p_data->>'ref_id','')::uuid;v_proj text:=null;rf public.nv_project_refs;begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 if length(btrim(coalesce(p_data->>'name',''))) not between 1 and 120 or jsonb_typeof(rooms)<>'array' or jsonb_array_length(rooms)>100 or jsonb_typeof(ids)<>'array' or jsonb_array_length(ids)>5000 then raise exception 'invalid plan';end if;
 if not exists(select 1 from public.nv_schools where id=p_data->>'building_id') or not exists(select 1 from public.nv_employees where id=p_data->>'owner_id') or nullif(p_data->>'due_date','') is null then raise exception 'building, owner and deadline required';end if;
 for r in select * from jsonb_array_elements(rooms) loop
 if jsonb_typeof(r)<>'object' or length(btrim(coalesce(r->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(r->>'room_number',''))) not between 1 and 100 or (coalesce(r->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=r->>'room_name_id')) then raise exception 'invalid target room';end if;
 end loop;
 if exists(select 1 from jsonb_array_elements_text(ids) x where not exists(select 1 from public.nv_collections c where c.id=x and public.nv_inventory_scope44(c,p_data->>'building_id',rooms,'[]'))) then raise exception 'target asset outside building/rooms or not submitted';end if;
 if v_cat is not null and not exists(select 1 from public.nv_categories where id=v_cat) then raise exception 'invalid asset category';end if;
 -- NV88: a plan on a project's sealed reference copy (a matching session of that project)
 if v_ref is not null then
  select * into rf from public.nv_project_refs where id=v_ref;
  if rf.id is null or rf.status<>'sealed' or not public.nv_proj_in(rf.project_id) then raise exception 'REF_NOT_SEALED: النسخة المرجعية غير مختومة';end if;
  if not public.nv_proj_has_school(rf.project_id,p_data->>'building_id') then raise exception 'REF_BUILDING: المبنى ليس ضمن مباني المشروع';end if;
  if not v_recon then raise exception 'REF_RECON: النسخة المرجعية تُستخدم في جلسات المطابقة فقط';end if;
  v_proj:=rf.project_id;ids:='[]';
 end if;
 if p_id is null then
 insert into public.nv_inventory_plans(building_id,owner_id,name,due_date,rooms,asset_ids,actor,recon,category_id,project_id,ref_id) values(p_data->>'building_id',p_data->>'owner_id',btrim(p_data->>'name'),(p_data->>'due_date')::date,rooms,ids,auth.uid(),v_recon,v_cat,v_proj,v_ref) returning * into p;
 else
 select * into p from public.nv_inventory_plans where id=p_id for update;
 if not found or p.revision is distinct from p_revision then raise exception 'PLAN_CONFLICT: حدّث الخطة قبل تعديلها';end if;
 update public.nv_inventory_plans set building_id=p_data->>'building_id',owner_id=p_data->>'owner_id',name=btrim(p_data->>'name'),due_date=(p_data->>'due_date')::date,rooms=rooms,asset_ids=ids,recon=v_recon,category_id=v_cat,project_id=v_proj,ref_id=v_ref,revision=revision+1,updated_at=now(),actor=auth.uid() where id=p_id returning * into p;
 end if;
 insert into public.nv_inventory_events(action,after_data,actor) values('plan_saved',to_jsonb(p),auth.uid());return to_jsonb(p);
end $$;

create or replace function public.nv_recon_scan(p_cycle uuid,p_code text,p_no bigint,p_actual jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;a public.nv_collections;n int;o public.nv_inventory_observations;actual jsonb;code text:=left(btrim(coalesce(p_code,'')),120);e public.nv_recon_entries;sr text;other text;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_actual->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_actual->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p_actual->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p_actual->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p_actual->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_actual->>'room_name_id') then raise exception 'invalid room name';end if;
 actual:=jsonb_build_object('school_id',c.building_id,'floor',btrim(p_actual->>'floor'),'room_number',btrim(p_actual->>'room_number'),'room_name_id',nullif(p_actual->>'room_name_id',''),'condition_id',nullif(p_actual->>'condition_id',''),'note',left(coalesce(p_actual->>'note',''),1000));
 -- NV88: an imported reference copy is matched on its own numbers and serials
 if exists(select 1 from public.nv_project_refs r where r.id=c.ref_id and r.source='import') then return public.nv_recon_scan_ref(c,code,p_no,actual,coalesce(p_actual->>'serial',''));end if;
 -- the unique number first: the Solvix number (QR) or the customer's asset number
 if p_no is not null then select count(*) into n from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else
  if public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
  select count(*) into n from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;
 end if;
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مسجل لأكثر من أصل في السجل' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 if p_no is not null then select * into a from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else select * into a from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;end if;
 -- NV87: the serial read on the nameplate must belong to the unit the QR points to; otherwise review, never an automatic link or move
 sr:=public.nv_identity_norm(p_actual->>'serial');
 if sr<>'' then
  select z.id into other from public.nv_collections z where z.id<>a.id and z.type_id is not null and z.submitted_at is not null and public.nv_identity_norm(z.serial)=sr order by z.no limit 1;
  if other is not null or (public.nv_identity_norm(a.serial)<>'' and public.nv_identity_norm(a.serial)<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=a.id and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),a.id,left(btrim(p_actual->>'serial'),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_actual->>'serial'),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=a.id;
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  -- the same QR in a second place: never merged, goes to review
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),a.id,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,a.id,public.nv_inventory_asset44(a),actual||jsonb_build_object('quantity',a.quantity),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',a.id,to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;

create or replace function public.nv_recon_items(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb:='[]';e jsonb;o public.nv_inventory_observations;en public.nv_recon_entries;a public.nv_collections;
 st text;why text;seen jsonb;cand jsonb;ids jsonb;rm public.nv_recon_rooms;ow public.nv_collections;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 select coalesce(jsonb_agg(x->>'id'),'[]') into ids from jsonb_array_elements(c.expected) x;
 for e in select * from jsonb_array_elements(c.expected) loop
  seen:=null;why:='';
  select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=e->>'id';
  if found then seen:=o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code');
  else
   select * into en from public.nv_recon_entries where cycle_id=c.id and linked_asset=e->>'id' and kind in('manual','qr_serial') order by at limit 1;
   if found then seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,'via','serial','entry',en.id);end if;
  end if;
  -- NV87: a unit whose QR was read with another unit's serial waits for the review item of that conflict
  if seen is null and exists(select 1 from public.nv_recon_entries x where x.cycle_id=c.id and x.kind='qr_serial' and x.asset_id=e->>'id' and x.linked_asset is null) then continue;end if;
  select * into rm from public.nv_recon_rooms r where r.cycle_id=c.id and public.nv_identity_norm(r.floor)=public.nv_identity_norm(e->>'floor') and public.nv_identity_norm(r.room_number)=public.nv_identity_norm(e->>'room_number');
  if seen is not null then st:=case when public.nv_recon_loc(e)=public.nv_recon_loc(seen) then 'matched' else 'moved' end;
  -- NV87: a locked room is «not inspected», never «empty» — not even after the session is closed
  elsif rm.state='locked' then st:='not_checked';why:='الغرفة مقفلة / تعذّر الوصول — لم تُفحص'||coalesce(nullif(': '||rm.reason,': '),'');
  elsif c.status='closed' or rm.state='done' then
   st:='not_found';why:=case when c.status='closed' then 'لم يُعثر عليه حتى إغلاق الجلسة' else 'لم يُعثر عليه بعد اكتمال حصر غرفته' end;
  else st:='not_checked';end if;
  items:=items||jsonb_build_object('key','a:'||(e->>'id'),'status',st,'why',why,'ref',e,'seen',seen,'room_locked',coalesce(rm.state='locked',false));
 end loop;
 -- an asset read by its code but registered outside the session's reference
 for o in select * from public.nv_inventory_observations x where x.cycle_id=c.id and not ids ? x.asset_id loop
  select * into a from public.nv_collections where id=o.asset_id;
  if c.category_id is null or a.category_id=c.category_id then st:='moved';why:='مسجل في السجل بموقع آخر خارج نطاق الجلسة';
  else st:='review';why:='الأصل من فئة أخرى غير فئة الجلسة';end if;
  items:=items||jsonb_build_object('key','o:'||o.asset_id,'status',st,'why',why,'ref',o.snapshot,'seen',o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code'));
 end loop;
 for en in select * from public.nv_recon_entries x where x.cycle_id=c.id order by x.at,x.id loop
  if en.kind in('manual','qr_serial') and en.linked_asset is not null and ids ? en.linked_asset then continue;end if;
  seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,
    'serial',en.serial,'type_id',en.type_id,'brand',en.brand,'model',en.model,'label_state',en.label_state,'plate_state',en.plate_state,'photo',en.photo,'code',en.code);
  cand:='[]';
  if en.kind='qr_serial' then
   select * into ow from public.nv_collections where id=en.serial_owner;
   if en.linked_asset is not null then st:='moved';why:='رُبط بأصل مسجل خارج نطاق الجلسة';
   else st:='review';why:='تعارض: الرمز «'||en.code||'» يشير إلى أصل، والرقم التسلسلي «'||en.serial||'» '||case when en.serial_owner is not null then 'يخص أصلاً آخر في السجل' else 'لا يطابق الرقم المسجل لهذا الأصل' end||' — لا نقل ولا ربط تلقائي';end if;
   select coalesce(jsonb_agg(public.nv_inventory_asset44(z) order by z.no),'[]') into cand from public.nv_collections z where z.id in (en.asset_id,en.serial_owner);
   if jsonb_array_length(cand)=0 then select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x where x->>'id' in (en.asset_id,en.serial_owner);end if;
   items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',coalesce((select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=coalesce(en.linked_asset,en.asset_id)),(select x from jsonb_array_elements(c.expected) x where x->>'id'=coalesce(en.linked_asset,en.asset_id) limit 1)),'seen',seen,'candidates',cand,'kind',en.kind);
   continue;
  elsif en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في '||case when c.ref_id is not null then 'النسخة المرجعية' else 'السجل المعتمد' end;
  elsif en.kind='dup_code' then st:='review';why:=case when en.asset_id is null then 'الرقم «'||en.code||'» مسجل لأكثر من أصل' else 'رمز مكرر: نفس الرمز قُرئ في موقع آخر في هذه الجلسة' end;
  elsif en.linked_asset is not null then st:='unregistered';why:='أضيف للسجل بعد الاعتماد';
  else
   -- a proposed match needs the serial AND a supporting field (type, brand or model); never the name or the place alone
   select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x
    where public.nv_identity_norm(en.serial)<>'' and public.nv_identity_norm(x->>'serial')=public.nv_identity_norm(en.serial)
      and ((en.type_id is not null and x->>'type_id'=en.type_id) or (en.brand<>'' and public.nv_identity_norm(x->>'brand')=public.nv_identity_norm(en.brand)) or (en.model<>'' and public.nv_identity_norm(x->>'model')=public.nv_identity_norm(en.model)));
   if jsonb_array_length(cand)=1 then st:='review';why:='مطابقة مقترحة بالرقم التسلسلي — تحتاج تأكيد المراجع';
   elsif jsonb_array_length(cand)>1 then st:='review';why:='الرقم التسلسلي يطابق أكثر من أصل — لا ربط تلقائي';
   elsif public.nv_identity_norm(en.serial)='' and (en.label_state='unreadable' or en.plate_state='unreadable') then st:='review';why:='الملصق أو لوحة البيانات غير مقروءة';
   else st:='unregistered';why:='موجود ميدانيًا وغير مسجل في السجل';end if;
  end if;
  items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',case when en.asset_id is not null then coalesce((select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=en.asset_id),(select x from jsonb_array_elements(c.expected) x where x->>'id'=en.asset_id limit 1)) end,'seen',seen,'candidates',cand,'kind',en.kind);
 end loop;
 return items;
end $$;

create or replace function public.nv_recon_settle(p_cycle uuid,p_key text,p_action text,p_decision text,p_note text,p_photo text default null,p_target text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare c public.nv_inventory_cycles;it jsonb;prev public.nv_recon_settlements;r public.nv_recon_settlements;a public.nv_collections;before_data jsonb;after_data jsonb;
 en public.nv_recon_entries;st text;target text;emp text;loc jsonb;
begin
 if not public.nv_member() or not public.nv_perm('review') or not public.nv_sub_ok() then raise exception 'review permission required' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where id=p_cycle for update;
 if not found or not c.recon then raise exception 'NOT_RECON: هذه الدورة ليست جلسة مطابقة';end if;
 if p_decision not in('approved','rejected') then raise exception 'invalid decision';end if;
 if length(btrim(coalesce(p_note,''))) not between 3 and 1000 then raise exception 'NOTE_REQUIRED: اكتب ملاحظة التسوية (3 أحرف على الأقل)';end if;
 select x into it from jsonb_array_elements(public.nv_recon_items(c.id)) x where x->>'key'=p_key;
 if it is null then raise exception 'item not found';end if;
 st:=it->>'status';
 -- NV88: a validation project (or an imported reference) never changes the register: the decision is recorded only
 if p_decision='approved' and p_action in('update_location','add_asset') and public.nv_cycle_audit_only(c) then
  raise exception 'AUDIT_ONLY: جلسة تدقيق — لا تغيّر السجل؛ سجّل القرار بـ«إبقاء مفتوح» أو «تأكيد عدم الوجود»';end if;
 if not (p_action='keep_open' or (st='moved' and p_action='update_location') or (st='unregistered' and p_action='add_asset' and p_key like 'e:%')
   or (st='not_found' and p_action='confirm_missing') or (st='review' and p_action='confirm_match' and jsonb_array_length(coalesce(it->'candidates','[]'))>0)) then
  raise exception 'INVALID_ACTION: هذا الإجراء لا يناسب حالة «%»',st;end if;
 select * into prev from public.nv_recon_settlements where cycle_id=c.id and item_key=p_key and decision='approved' and action in('confirm_match','update_location','add_asset') order by at desc limit 1;
 if found then raise exception 'ALREADY_SETTLED: سُوّي هذا البند سابقًا';end if;
 if p_decision='approved' then
  if p_action='confirm_match' then
   target:=p_target;
   if target is null or not exists(select 1 from jsonb_array_elements(it->'candidates') x where x->>'id'=target) then raise exception 'اختر الأصل المطابق من المرشحين';end if;
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   before_data:=to_jsonb(en);update public.nv_recon_entries set linked_asset=target where id=en.id returning to_jsonb(nv_recon_entries.*) into after_data;
  elsif p_action='update_location' then
   select * into a from public.nv_collections where id=coalesce(it->'ref'->>'id','') for update;
   if not found or a.submitted_at is null then raise exception 'submitted asset required';end if;
   loc:=it->'seen';before_data:=to_jsonb(a);
   if public.nv_recon_loc(to_jsonb(a))=public.nv_recon_loc(loc) then raise exception 'الموقع في السجل مطابق للموقع الميداني';end if;
   perform set_config('solvix.transfer44','on',true);
   update public.nv_collections set school_id=c.building_id,floor=loc->>'floor',room_number=loc->>'room_number',room_name_id=coalesce(nullif(loc->>'room_name_id',''),room_name_id),
    review_status=null,review_note='',reviewed_by=null,reviewed_at=null where id=a.id returning * into a;
   perform set_config('solvix.transfer44','',true);
   after_data:=to_jsonb(a);
   insert into public.nv_asset_movements(id,asset_id,from_data,to_data,reason,actor) values(gen_random_uuid(),a.id,before_data,after_data,'مطابقة الحصر: '||btrim(p_note),auth.uid());
  elsif p_action='add_asset' then
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   if en.type_id is null then raise exception 'TYPE_REQUIRED: نوع الأصل مطلوب لإضافته للسجل';end if;
   select id into emp from public.nv_employees where user_id=en.actor;if emp is null then emp:=c.owner_id;end if;
   insert into public.nv_collections(id,employee_id,school_id,floor,room_number,room_name_id,category_id,type_id,condition_id,quantity,brand,model,serial,asset_image,notes,submitted_at)
   values(gen_random_uuid()::text,emp,c.building_id,en.floor,en.room_number,en.room_name_id,(select cat from public.nv_types where id=en.type_id),en.type_id,en.condition_id,1,en.brand,en.model,en.serial,en.photo,
     'أضيف من مطابقة الحصر: '||btrim(p_note),now()) returning * into a;
   update public.nv_recon_entries set linked_asset=a.id where id=en.id;
   before_data:=null;after_data:=to_jsonb(a);
  end if;
 end if;
 insert into public.nv_recon_settlements(cycle_id,item_key,action,decision,note,photo,target_asset,before_data,after_data,actor)
 values(c.id,p_key,p_action,p_decision,btrim(p_note),nullif(left(coalesce(p_photo,''),120),''),coalesce(target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,auth.uid()) returning * into r;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,before_data,after_data,reason,actor)
 values(c.id,'recon_'||p_action||'_'||p_decision,coalesce(a.id,target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,btrim(p_note),auth.uid());
 return to_jsonb(r);
end $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','067','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs'))));
end $$;

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in(
   'nv_project_ref_take','nv_project_ref_begin','nv_project_ref_add','nv_project_ref_seal','nv_project_ref_verify','nv_project_ref_rows','nv_project_refs_list','nv_project_ref_drop',
   'nv_ref_hash','nv_proj_has_school','nv_ref_proj','nv_ref_label','nv_ref_seal_i','nv_cycle_audit_only','nv_recon_scan_ref','nv_recon_items','nv_recon_scan','nv_recon_settle','nv_inventory_plan44','nv_inventory_start44') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_(project_ref_(take|begin|add|seal|verify|rows|drop)|project_refs_list|recon_(scan|settle)|inventory_(plan44|start44))\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV90 (migration 068): classification levels per customer (1 to 6) =====
-- NV90 — classification levels per customer. Run in EVERY client database after 067. Idempotent.
--  The asset catalog may have 1 to 6 levels, named by the customer: settings key «catalog» {levels:[{ar,en}]}.
--  Level 1 = the category (nv_categories), the last level = the asset description (nv_types), the levels between = nv_types.l2 … l5
--  (l4 / l5 are new). No «catalog» key = the approved 4 levels (category → l2 → l3 → asset) as before.
begin;
alter table public.nv_types add column if not exists l4 text not null default '';
alter table public.nv_types add column if not exists l5 text not null default '';
create or replace function public.nv_catalog_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare x jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' or exists(select 1 from jsonb_object_keys(p) k where k <> 'levels') then return false; end if;
  if jsonb_typeof(p->'levels') is distinct from 'array' or jsonb_array_length(p->'levels') not between 1 and 6 then return false; end if;
  for x in select * from jsonb_array_elements(p->'levels') loop
    if jsonb_typeof(x) is distinct from 'object' or exists(select 1 from jsonb_object_keys(x) k where k not in ('ar','en')) then return false; end if;
    if jsonb_typeof(x->'ar') is distinct from 'string' or length(btrim(x->>'ar')) not between 1 and 60 then return false; end if;
    if x ? 'en' and (jsonb_typeof(x->'en') is distinct from 'string' or length(x->>'en') > 60) then return false; end if;
  end loop;
  return true;
end $$;

-- settings: accept and project «catalog» (the rest is the NV81 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos','catalog')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  if p_data ? 'logos' and (jsonb_typeof(p_data->'logos') is distinct from 'object' or not public.nv_logos_ok(p_data->'logos')) then raise exception 'invalid logos'; end if;
  if p_data ? 'catalog' and not public.nv_catalog_ok(p_data->'catalog') then raise exception 'invalid catalog levels'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'logos')='object' then jsonb_build_object('logos',d->'logos') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'catalog')='object' then jsonb_build_object('catalog',d->'catalog') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','068','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV91 (migration 069): the code already on the asset and pre-printed labels =====
-- NV91 — the code already stuck on an asset (QR / barcode) becomes its code in the system. Run in EVERY client database after 068. Idempotent.
--  nv_collections.tag (the external code, unique through nv_identity_guard) gains tag_src: 'existing' = a code that was on the asset,
--  'pre' = a label printed in advance and stuck during the survey. A bound code counts as a confirmed label (label_at / label_check 'ok'),
--  so no new label is printed for it. Pre-printed numbers are reserved per prefix (nv_prelabel_reserve) so two batches never repeat.
begin;
alter table public.nv_collections add column if not exists tag_src text;
do $c$ begin alter table public.nv_collections add constraint nv_coll_tag_src_chk check (tag_src is null or tag_src in ('existing','pre')); exception when duplicate_object then null; end $c$;
create index if not exists nv_collections_tag_norm on public.nv_collections(public.nv_identity_norm(tag)) where tag<>'';

-- binding a code = the label is done; removing it undoes only what the binding set (a label photo stays)
create or replace function public.nv_tag_bind_trg() returns trigger language plpgsql security definer set search_path=public as $$
begin
  new.tag := left(btrim(coalesce(new.tag,'')),120);
  if new.tag = '' then new.tag_src := null; end if;
  if new.tag_src is not null and (tg_op='INSERT' or new.tag is distinct from old.tag or old.tag_src is null) then
    new.label_at := now(); new.label_check := 'ok'; new.label_note := null;
    new.label_by := case when public.nv_my_emp() is not null and not public.nv_can_read() then 'emp:'||public.nv_my_emp() else 'admin' end;
  elsif tg_op='UPDATE' and new.tag_src is null and old.tag_src is not null and new.label_photo is null and new.label_check='ok' then
    new.label_at := null; new.label_check := null; new.label_by := null;
  end if;
  return new;
end $$;
drop trigger if exists zz_nv_tag_bind_t on public.nv_collections;
-- named after nv_coll_t / nv_identity_guard so it runs last among the BEFORE triggers
create trigger zz_nv_tag_bind_t before insert or update on public.nv_collections for each row execute function public.nv_tag_bind_trg();

-- reserved numbers of labels printed in advance
create table if not exists public.nv_prelabels(prefix text primary key check (prefix ~ '^[A-Z0-9-]{1,10}$'), next bigint not null default 1 check (next >= 1),
  printed bigint not null default 0, updated_at timestamptz not null default now(), updated_by text);
alter table public.nv_prelabels enable row level security;
revoke all on public.nv_prelabels from anon, authenticated;
create or replace function public.nv_prelabel_reserve(p_prefix text, p_count int) returns jsonb
language plpgsql security definer set search_path=public as $$
declare px text := upper(btrim(coalesce(p_prefix,''))); s bigint;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if px !~ '^[A-Z0-9-]{1,10}$' then raise exception 'invalid prefix'; end if;
  if p_count is null or p_count < 1 or p_count > 2000 then raise exception 'invalid count'; end if;
  insert into public.nv_prelabels(prefix) values (px) on conflict (prefix) do nothing;
  update public.nv_prelabels set next = next + p_count, printed = printed + p_count, updated_at = now(), updated_by = coalesce(auth.uid()::text,'')
    where prefix = px returning next - p_count into s;
  return jsonb_build_object('prefix',px,'start',s,'count',p_count);
end $$;
create or replace function public.nv_prelabel_list() returns jsonb language sql stable security definer set search_path=public as $$
  select case when public.nv_perm('edit') then coalesce(jsonb_agg(jsonb_build_object('prefix',prefix,'next',next,'printed',printed,
    'bound',(select count(*) from public.nv_collections c where c.tag_src='pre' and c.tag like p.prefix||'%')) order by prefix),'[]'::jsonb) else '[]'::jsonb end
  from public.nv_prelabels p $$;
revoke all on function public.nv_prelabel_reserve(text,int), public.nv_prelabel_list() from public, anon;
grant execute on function public.nv_prelabel_reserve(text,int), public.nv_prelabel_list() to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','069','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV92 (migration 070): help and support tickets =====
-- NV92 — help and support. Tickets live in the PLATFORM's own project (the site's SOLVIX_CFG), so the platform team sees the problems of
--  every client database in one place. Run in every database (harmless in a client database: nobody there opens the support page).
--  A user (signed in to any client project, or not) raises a ticket through anon nv_support_new → code SUP-YYYY-#### + a private 64-hex
--  token kept on his device; he follows it and replies with the token (nv_support_mine / nv_support_user_reply). The platform team
--  (nv_plat('support')) lists, answers, changes the status and assigns. No direct table access.
begin;
create table if not exists public.nv_support(
  id uuid primary key default gen_random_uuid(), code text not null unique, token text not null unique,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  category text not null check (category in ('bug','howto','access','billing','feature','other')),
  priority text not null default 'normal' check (priority in ('normal','urgent')),
  status text not null default 'open' check (status in ('open','pending','resolved','closed')),
  subject text not null, body text not null, shot text,
  name text not null, email text not null default '', phone text not null default '', role text not null default '',
  project_host text not null default '', project_name text not null default '', client_id uuid,
  diag jsonb not null default '{}', source text not null default 'app',
  assignee uuid, assignee_name text, first_reply_at timestamptz, resolved_at timestamptz,
  user_seen_at timestamptz, staff_seen_at timestamptz, mail_new_at timestamptz);
create index if not exists nv_support_status on public.nv_support(status, updated_at desc);
create table if not exists public.nv_support_msgs(
  id uuid primary key default gen_random_uuid(), ticket uuid not null references public.nv_support(id) on delete cascade,
  at timestamptz not null default now(), by_kind text not null check (by_kind in ('user','staff','note','system')),
  by_name text not null default '', body text not null, shot text, mailed_at timestamptz);
create index if not exists nv_support_msgs_t on public.nv_support_msgs(ticket, at);
alter table public.nv_support enable row level security;
alter table public.nv_support_msgs enable row level security;
revoke all on public.nv_support, public.nv_support_msgs from anon, authenticated;
create sequence if not exists public.nv_support_seq;

-- the support page is a platform page: allow the key «support» in the platform team's pages
create or replace function public.nv_plat_pages_ok(p jsonb) returns boolean language sql immutable as $$
  select p is null or (jsonb_typeof(p) = 'object' and not exists(select 1 from jsonb_each(p) e where e.key not in ('clients','contracts','billing','leads','support') or e.value not in ('"view"'::jsonb,'"edit"'::jsonb))) $$;

create or replace function public.nv_support_shot_ok(s text) returns boolean language sql immutable as $$
  select s is null or (length(s) <= 600000 and s ~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$') $$;

create or replace function public.nv_support_new(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_name text := left(btrim(coalesce(p->>'name','')),120); v_email text := lower(btrim(coalesce(p->>'email','')));
  v_phone text := left(regexp_replace(coalesce(p->>'phone',''),'[^0-9+]','','g'),20); v_sub text := left(btrim(coalesce(p->>'subject','')),160);
  v_body text := left(btrim(coalesce(p->>'body','')),5000); v_cat text := coalesce(p->>'category','other'); v_pri text := coalesce(p->>'priority','normal');
  v_shot text := nullif(p->>'shot',''); v_host text := lower(left(btrim(coalesce(p->>'project_host','')),200)); v_cl uuid; v_id uuid; v_code text; v_tok text; d jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid request'; end if;
  if coalesce(p->>'website','') <> '' then return jsonb_build_object('ok', true); end if;   -- honeypot
  if length(v_name) < 2 then raise exception 'name required'; end if;
  if v_email = '' and length(regexp_replace(v_phone,'[^0-9]','','g')) < 7 then raise exception 'contact required'; end if;
  if v_email <> '' and (length(v_email) > 160 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'invalid email'; end if;
  if length(v_sub) < 3 then raise exception 'subject required'; end if;
  if length(v_body) < 10 then raise exception 'description required'; end if;
  if v_cat not in ('bug','howto','access','billing','feature','other') then raise exception 'invalid category'; end if;
  if v_pri not in ('normal','urgent') then raise exception 'invalid priority'; end if;
  if not public.nv_support_shot_ok(v_shot) then raise exception 'invalid screenshot'; end if;
  if (select count(*) from public.nv_support where created_at > now() - interval '1 hour'
        and ((v_email <> '' and email = v_email) or (v_phone <> '' and phone = v_phone))) >= 5 then raise exception 'too many requests'; end if;
  if (select count(*) from public.nv_support where created_at > now() - interval '1 hour') >= 120 then raise exception 'busy'; end if;
  -- diagnostics: a flat object of short values only
  select coalesce(jsonb_object_agg(left(key,40), to_jsonb(left(value #>> '{}',300))),'{}'::jsonb) into d
    from (select * from jsonb_each(case when jsonb_typeof(p->'diag') = 'object' then p->'diag' else '{}'::jsonb end) limit 30) x;
  if to_regclass('public.nv_clients') is not null and v_host <> '' then
    execute 'select id from public.nv_clients where lower(project_url) like $1 limit 1' into v_cl using '%'||v_host||'%';
  end if;
  v_code := 'SUP-'||to_char(now(),'YYYY')||'-'||lpad(nextval('public.nv_support_seq')::text,4,'0');
  v_tok := md5(gen_random_uuid()::text)||md5(gen_random_uuid()::text);
  insert into public.nv_support(code,token,category,priority,subject,body,shot,name,email,phone,role,project_host,project_name,client_id,diag,source)
  values (v_code,v_tok,v_cat,v_pri,v_sub,v_body,v_shot,v_name,v_email,v_phone,left(coalesce(p->>'role',''),40),v_host,
          left(btrim(coalesce(p->>'project_name','')),160),v_cl,d,left(coalesce(nullif(p->>'source',''),'app'),20))
  returning id into v_id;
  insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (v_id,'system','','تم استلام طلبك برقم '||v_code||'. سيتواصل معك فريق الدعم.');
  return jsonb_build_object('ok', true, 'id', v_id, 'code', v_code, 'token', v_tok);
end $$;

-- the requester follows his tickets with their tokens (≤ 50)
create or replace function public.nv_support_mine(p_tokens text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if p_tokens is null or cardinality(p_tokens) > 50 then raise exception 'invalid request'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('code',s.code,'token',s.token,'status',s.status,'subject',s.subject,'category',s.category,'priority',s.priority,
      'created_at',s.created_at,'updated_at',s.updated_at,'unread',exists(select 1 from public.nv_support_msgs m where m.ticket = s.id and m.by_kind = 'staff' and m.at > coalesce(s.user_seen_at,'epoch')),
      'msgs',(select coalesce(jsonb_agg(jsonb_build_object('at',m.at,'by',m.by_kind,'name',case when m.by_kind = 'staff' then 'فريق الدعم' else m.by_name end,'body',m.body,'shot',m.shot is not null) order by m.at),'[]'::jsonb)
              from public.nv_support_msgs m where m.ticket = s.id and m.by_kind <> 'note')) order by s.updated_at desc),'[]'::jsonb)
    into r from public.nv_support s where s.token = any(p_tokens) and p_tokens <> '{}';
  return r;
end $$;
create or replace function public.nv_support_seen(p_token text) returns void language sql security definer set search_path = public as $$
  update public.nv_support set user_seen_at = now() where token = p_token and length(p_token) = 64 $$;

create or replace function public.nv_support_user_reply(p_token text, p_body text, p_shot text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.nv_support; v text := left(btrim(coalesce(p_body,'')),5000);
begin
  select * into t from public.nv_support where token = p_token and length(p_token) = 64 for update;
  if t.id is null then raise exception 'ticket not found'; end if;
  if length(v) < 2 then raise exception 'message required'; end if;
  if not public.nv_support_shot_ok(nullif(p_shot,'')) then raise exception 'invalid screenshot'; end if;
  if (select count(*) from public.nv_support_msgs where ticket = t.id and by_kind = 'user' and at > now() - interval '1 hour') >= 20 then raise exception 'too many requests'; end if;
  insert into public.nv_support_msgs(ticket,by_kind,by_name,body,shot) values (t.id,'user',t.name,v,nullif(p_shot,''));
  -- a reply reopens a ticket that was answered or solved
  update public.nv_support set updated_at = now(), user_seen_at = now(), status = case when status in ('pending','resolved','closed') then 'open' else status end,
    resolved_at = case when status in ('resolved','closed') then null else resolved_at end where id = t.id;
  return jsonb_build_object('ok', true);
end $$;

-- the platform team
create or replace function public.nv_support_list(p_status text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(x order by x->>'updated_at' desc) from (
    select to_jsonb(s) - 'token' - 'shot' || jsonb_build_object('has_shot', s.shot is not null,
      'client_name', (case when to_regclass('public.nv_clients') is not null and s.client_id is not null then (select c.name from public.nv_clients c where c.id = s.client_id) end),
      'last_by', (select m.by_kind from public.nv_support_msgs m where m.ticket = s.id and m.by_kind in ('user','staff') order by m.at desc limit 1),
      'unread', exists(select 1 from public.nv_support_msgs m where m.ticket = s.id and m.by_kind = 'user' and m.at > coalesce(s.staff_seen_at,'epoch'))) x
    from public.nv_support s where p_status is null or s.status = p_status order by s.updated_at desc limit 1000) q),'[]'::jsonb);
end $$;
create or replace function public.nv_support_get(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  update public.nv_support set staff_seen_at = now() where id = p_id;
  select to_jsonb(s) - 'token' || jsonb_build_object('msgs',(select coalesce(jsonb_agg(to_jsonb(m) order by m.at),'[]'::jsonb) from public.nv_support_msgs m where m.ticket = s.id))
    into r from public.nv_support s where s.id = p_id;
  if r is null then raise exception 'ticket not found'; end if;
  return r;
end $$;
create or replace function public.nv_support_act(p_id uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.nv_support; v_body text := left(btrim(coalesce(p->>'body','')),5000); v_kind text := coalesce(p->>'kind',''); v_st text := nullif(p->>'status','');
  me text := coalesce((select coalesce(nullif(s.name,''),s.email) from public.nv_staff s where s.user_id = auth.uid()),'');
begin
  if not public.nv_plat('support', true) then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into t from public.nv_support where id = p_id for update;
  if t.id is null then raise exception 'ticket not found'; end if;
  if v_st is not null and v_st not in ('open','pending','resolved','closed') then raise exception 'invalid status'; end if;
  if v_body <> '' then
    if v_kind not in ('staff','note') then raise exception 'invalid message kind'; end if;
    insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (t.id,v_kind,me,v_body);
    if v_kind = 'staff' then
      update public.nv_support set first_reply_at = coalesce(first_reply_at, now()) where id = t.id;
      -- an answer waits for the user unless another status was chosen
      if v_st is null and t.status = 'open' then v_st := 'pending'; end if;
    end if;
  end if;
  if p ? 'assignee' then
    update public.nv_support set assignee = nullif(p->>'assignee','')::uuid,
      assignee_name = (select coalesce(nullif(s.name,''),s.email) from public.nv_staff s where s.user_id = nullif(p->>'assignee','')::uuid) where id = t.id;
  end if;
  if p ? 'priority' and p->>'priority' in ('normal','urgent') then update public.nv_support set priority = p->>'priority' where id = t.id; end if;
  if v_st is not null and v_st <> t.status then
    update public.nv_support set status = v_st, resolved_at = case when v_st in ('resolved','closed') then now() else null end where id = t.id;
    insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (t.id,'system',me,
      case v_st when 'pending' then 'بانتظار ردك' when 'resolved' then 'تم الحل' when 'closed' then 'أُغلق الطلب' else 'أُعيد فتح الطلب' end);
  end if;
  update public.nv_support set updated_at = now(), staff_seen_at = now() where id = t.id;
  return jsonb_build_object('ok', true);
end $$;
create or replace function public.nv_support_shot(p_id uuid, p_msg uuid default null) returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_msg is null then return (select shot from public.nv_support where id = p_id); end if;
  return (select shot from public.nv_support_msgs where id = p_msg and ticket = p_id);
end $$;
create or replace function public.nv_support_team() returns jsonb language sql stable security definer set search_path = public as $$
  select case when public.nv_plat('support', false) then coalesce(jsonb_agg(jsonb_build_object('id',s.user_id,'name',coalesce(nullif(s.name,''),s.email)) order by s.email),'[]'::jsonb) else '[]'::jsonb end
  from public.nv_staff s where s.active and (s.platform or s.plat_pages ? 'support') $$;
-- mails (service role, from solvix-mail): a new ticket once to the platform team, each staff answer once to the requester
create or replace function public.nv_support_mail_new(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  update public.nv_support set mail_new_at = now() where id = p_id and mail_new_at is null and created_at > now() - interval '30 minutes'
    returning to_jsonb(nv_support.*) - 'token' - 'shot' into r;
  if r is null then return null; end if;
  return r || jsonb_build_object('to',(select coalesce(jsonb_agg(distinct s.email),'[]'::jsonb) from public.nv_staff s where s.active and (s.platform or s.plat_pages ? 'support')),
    'client_name',(case when to_regclass('public.nv_clients') is not null and (r->>'client_id') is not null then (select c.name from public.nv_clients c where c.id = (r->>'client_id')::uuid) end));
end $$;
create or replace function public.nv_support_mail_replies(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  with u as (update public.nv_support_msgs set mailed_at = now() where ticket = p_id and by_kind = 'staff' and mailed_at is null and at > now() - interval '1 day' returning body, at)
  select jsonb_build_object('ticket',(select to_jsonb(s) - 'shot' from public.nv_support s where s.id = p_id),'msgs',coalesce((select jsonb_agg(jsonb_build_object('body',body,'at',at) order by at) from u),'[]'::jsonb)) into r;
  return r;
end $$;
revoke all on function public.nv_support_new(jsonb), public.nv_support_mine(text[]), public.nv_support_seen(text), public.nv_support_user_reply(text,text,text),
  public.nv_support_list(text), public.nv_support_get(uuid), public.nv_support_act(uuid,jsonb), public.nv_support_shot(uuid,uuid), public.nv_support_team(),
  public.nv_support_mail_new(uuid), public.nv_support_mail_replies(uuid) from public, anon, authenticated;
grant execute on function public.nv_support_new(jsonb), public.nv_support_mine(text[]), public.nv_support_seen(text), public.nv_support_user_reply(text,text,text) to anon, authenticated;
grant execute on function public.nv_support_list(text), public.nv_support_get(uuid), public.nv_support_act(uuid,jsonb), public.nv_support_shot(uuid,uuid), public.nv_support_team() to authenticated;
grant execute on function public.nv_support_mail_new(uuid), public.nv_support_mail_replies(uuid) to service_role;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','070','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV93 (migration 071): feature status and extra survey fields =====
-- NV93 — feature status and extra survey fields. Run in EVERY database (client databases and the platform project) after 070. Idempotent.
--  (1) settings key «features» {key: 'on' | 'beta' | 'soon'}: the system Admin sets each part of the platform as launched, trial or coming soon.
--      It is a display rule: the app labels trial parts and hides parts that are coming soon from everyone but the system Admin;
--      nv_public_settings returns it so the public front page shows the same badges.
--  (2) settings key «afields» {fields:[{k, l, en, d, t text|number|date|select|yesno, opts[], req, on}]}: extra data the field team
--      collects for every asset (shown in the field form, the asset page and the register export). Values in nv_collections.xf {k: value}.
begin;
alter table public.nv_collections add column if not exists xf jsonb;
do $do$ begin
  alter table public.nv_collections add constraint nv_coll_xf_chk check (xf is null or (jsonb_typeof(xf)='object' and pg_column_size(xf)<=8000));
exception when duplicate_object then null; end $do$;

create or replace function public.nv_features_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare k text;
begin
  if jsonb_typeof(p) is distinct from 'object' then return false; end if;
  if (select count(*) from jsonb_object_keys(p))>80 then return false; end if;
  for k in select jsonb_object_keys(p) loop
    if k !~ '^[a-z0-9_]{1,30}$' or jsonb_typeof(p->k) is distinct from 'string' or p->>k not in ('on','beta','soon') then return false; end if;
  end loop;
  return true;
end $$;

create or replace function public.nv_afields_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare x jsonb; o jsonb; seen text[]:='{}';
begin
  if jsonb_typeof(p) is distinct from 'object' or exists(select 1 from jsonb_object_keys(p) k where k <> 'fields') then return false; end if;
  if jsonb_typeof(p->'fields') is distinct from 'array' or jsonb_array_length(p->'fields')>30 or pg_column_size(p)>20000 then return false; end if;
  for x in select * from jsonb_array_elements(p->'fields') loop
    if jsonb_typeof(x) is distinct from 'object' or exists(select 1 from jsonb_object_keys(x) k where k not in ('k','l','en','d','t','opts','req','on')) then return false; end if;
    if jsonb_typeof(x->'k') is distinct from 'string' or x->>'k' !~ '^f[0-9]{1,4}$' or x->>'k' = any(seen) then return false; end if;
    seen:=seen||(x->>'k');
    if jsonb_typeof(x->'l') is distinct from 'string' or length(btrim(x->>'l')) not between 1 and 60 then return false; end if;
    if x ? 'en' and (jsonb_typeof(x->'en') is distinct from 'string' or length(x->>'en')>60) then return false; end if;
    if x ? 'd' and (jsonb_typeof(x->'d') is distinct from 'string' or length(x->>'d')>300) then return false; end if;
    if jsonb_typeof(x->'t') is distinct from 'string' or x->>'t' not in ('text','number','date','select','yesno') then return false; end if;
    if x ? 'req' and jsonb_typeof(x->'req') is distinct from 'boolean' then return false; end if;
    if x ? 'on' and jsonb_typeof(x->'on') is distinct from 'boolean' then return false; end if;
    if x ? 'opts' then
      if jsonb_typeof(x->'opts') is distinct from 'array' or jsonb_array_length(x->'opts')>50 then return false; end if;
      for o in select * from jsonb_array_elements(x->'opts') loop
        if jsonb_typeof(o) is distinct from 'string' or length(btrim(o#>>'{}')) not between 1 and 60 then return false; end if;
      end loop;
    end if;
    if x->>'t'='select' and coalesce(jsonb_array_length(x->'opts'),0)<1 then return false; end if;
  end loop;
  return true;
end $$;

-- settings: accept and project «features» and «afields» (the rest is the NV90 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos','catalog','features','afields')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  if p_data ? 'logos' and (jsonb_typeof(p_data->'logos') is distinct from 'object' or not public.nv_logos_ok(p_data->'logos')) then raise exception 'invalid logos'; end if;
  if p_data ? 'catalog' and not public.nv_catalog_ok(p_data->'catalog') then raise exception 'invalid catalog levels'; end if;
  if p_data ? 'features' then
    if not public.nv_features_ok(p_data->'features') then raise exception 'invalid feature status'; end if;
    -- only the system Admin decides what is launched, trial or coming soon
    if not public.nv_is_sys() then
      select data into d from public.nv_settings where id=1;
      if (p_data->'features') is distinct from coalesce(d->'features','{}'::jsonb) then raise exception 'not allowed' using errcode='42501'; end if;
    end if;
  end if;
  if p_data ? 'afields' and not public.nv_afields_ok(p_data->'afields') then raise exception 'invalid extra fields'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'logos')='object' then jsonb_build_object('logos',d->'logos') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'catalog')='object' then jsonb_build_object('catalog',d->'catalog') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'features')='object' then jsonb_build_object('features',d->'features') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'afields')='object' then jsonb_build_object('afields',d->'afields') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

-- the front page reads the contact details and the feature status with the public key
create or replace function public.nv_public_settings() returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('schema_version',38,'lifecycle_version',44,'leads',true,'data',jsonb_build_object('app_name',data->>'app_name','logo',data->'logo',
   'contact',case when jsonb_typeof(data->'contact')='object' then data->'contact' else null end,
   'features',case when jsonb_typeof(data->'features')='object' then data->'features' else null end)) from public.nv_settings where id=1
$$;
revoke all on function public.nv_public_settings() from public;
grant execute on function public.nv_public_settings() to anon,authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','071','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- ===== NV94 (migration 072): the project agreement with the owner =====
-- NV94 — the owner's project agreement (template). Run in EVERY database after 071. Idempotent.
--  Settings key «tpl» {ok:{step: true}, owner:{name, rep, phone, email, ref, consultant}, scope:{types:[type ids]} (no scope = every asset type),
--  notes, agreed_at, agreed_by}: what was agreed with the owner when the project was added — who approves the survey (the approval path),
--  the classification levels («catalog»), which assets are surveyed (scope), the project type (nv_projects.kind), the owner and the logos
--  («logos»), and the other data (building form, extra fields, label). The field form lists only the asset types in scope.
begin;
create or replace function public.nv_tpl_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare k text; x jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' or pg_column_size(p)>120000 then return false; end if;
  for k in select jsonb_object_keys(p) loop if k not in ('ok','owner','scope','notes','agreed_at','agreed_by') then return false; end if; end loop;
  if p ? 'ok' and jsonb_typeof(p->'ok') is distinct from 'object' then return false; end if;
  if p ? 'ok' and exists(select 1 from jsonb_each(p->'ok') e where e.key !~ '^[a-z0-9_]{1,20}$' or jsonb_typeof(e.value) is distinct from 'boolean') then return false; end if;
  if p ? 'owner' then
    if jsonb_typeof(p->'owner') is distinct from 'object' then return false; end if;
    for k in select jsonb_object_keys(p->'owner') loop
      if k not in ('name','rep','phone','email','ref','consultant') or jsonb_typeof(p->'owner'->k) is distinct from 'string' or length(p->'owner'->>k)>200 then return false; end if;
    end loop;
  end if;
  if p ? 'scope' and jsonb_typeof(p->'scope') is distinct from 'null' then
    if jsonb_typeof(p->'scope') is distinct from 'object' or jsonb_typeof(p->'scope'->'types') is distinct from 'array' or jsonb_array_length(p->'scope'->'types')>5000 then return false; end if;
    for x in select * from jsonb_array_elements(p->'scope'->'types') loop if jsonb_typeof(x) is distinct from 'string' or length(x#>>'{}')>80 then return false; end if; end loop;
  end if;
  if p ? 'notes' and (jsonb_typeof(p->'notes') is distinct from 'string' or length(p->>'notes')>4000) then return false; end if;
  if p ? 'agreed_at' and jsonb_typeof(p->'agreed_at') not in ('string','null') then return false; end if;
  if p ? 'agreed_by' and jsonb_typeof(p->'agreed_by') not in ('string','null') then return false; end if;
  return true;
end $$;

-- settings: accept and project «tpl» (the rest is the NV93 body)
create or replace function public.nv_settings_save(p_expected jsonb,p_data jsonb) returns void
language plpgsql security definer set search_path=public as $$
declare d jsonb; projection jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_expected) is distinct from 'object' or jsonb_typeof(p_data) is distinct from 'object' then raise exception 'invalid settings'; end if;
  if exists(select 1 from jsonb_object_keys(p_data) k where k not in ('app_name','admin_email','logo','label','geo','room_tpl','site','ops','ai','contact','report','logos','catalog','features','afields','tpl')) then raise exception 'unknown setting'; end if;
  if p_data ? 'site' and (jsonb_typeof(p_data->'site') is distinct from 'object' or pg_column_size(p_data->'site')>20000
     or (p_data->'site' ? 'extra' and (jsonb_typeof(p_data->'site'->'extra') is distinct from 'array' or jsonb_array_length(p_data->'site'->'extra')>40))) then
    raise exception 'invalid building form'; end if;
  if p_data ? 'ops' and (jsonb_typeof(p_data->'ops') is distinct from 'object' or pg_column_size(p_data->'ops')>4000) then raise exception 'invalid ops settings'; end if;
  if p_data ? 'ai' and (jsonb_typeof(p_data->'ai') is distinct from 'object' or pg_column_size(p_data->'ai')>1000) then raise exception 'invalid ai settings'; end if;
  if p_data ? 'contact' and (jsonb_typeof(p_data->'contact') is distinct from 'object' or pg_column_size(p_data->'contact')>2000) then raise exception 'invalid contact settings'; end if;
  if p_data ? 'report' and (jsonb_typeof(p_data->'report') is distinct from 'object' or pg_column_size(p_data->'report')>2000) then raise exception 'invalid report settings'; end if;
  if p_data ? 'logos' and (jsonb_typeof(p_data->'logos') is distinct from 'object' or not public.nv_logos_ok(p_data->'logos')) then raise exception 'invalid logos'; end if;
  if p_data ? 'catalog' and not public.nv_catalog_ok(p_data->'catalog') then raise exception 'invalid catalog levels'; end if;
  if p_data ? 'features' then
    if not public.nv_features_ok(p_data->'features') then raise exception 'invalid feature status'; end if;
    -- only the system Admin decides what is launched, trial or coming soon
    if not public.nv_is_sys() then
      select data into d from public.nv_settings where id=1;
      if (p_data->'features') is distinct from coalesce(d->'features','{}'::jsonb) then raise exception 'not allowed' using errcode='42501'; end if;
    end if;
  end if;
  if p_data ? 'afields' and not public.nv_afields_ok(p_data->'afields') then raise exception 'invalid extra fields'; end if;
  if p_data ? 'tpl' and not public.nv_tpl_ok(p_data->'tpl') then raise exception 'invalid project template'; end if;
  select data into d from public.nv_settings where id=1 for update;
  projection:=jsonb_build_object('app_name',coalesce(nullif(d->>'app_name',''),'Solvix'),'admin_email',coalesce(d->>'admin_email',''),
     'logo',d->'logo','label',d->'label','geo',d->'geo','room_tpl',d->'room_tpl')
     ||case when jsonb_typeof(d->'site')='object' then jsonb_build_object('site',d->'site') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ops')='object' then jsonb_build_object('ops',d->'ops') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'ai')='object' then jsonb_build_object('ai',d->'ai') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'contact')='object' then jsonb_build_object('contact',d->'contact') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'report')='object' then jsonb_build_object('report',d->'report') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'logos')='object' then jsonb_build_object('logos',d->'logos') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'catalog')='object' then jsonb_build_object('catalog',d->'catalog') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'features')='object' then jsonb_build_object('features',d->'features') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'afields')='object' then jsonb_build_object('afields',d->'afields') else '{}'::jsonb end
     ||case when jsonb_typeof(d->'tpl')='object' then jsonb_build_object('tpl',d->'tpl') else '{}'::jsonb end;
  if projection is distinct from p_expected then raise exception 'SOLVIX_CONFLICT:nv_settings:1'; end if;
  update public.nv_settings set data=d||p_data,updated_at=now() where id=1;
end $$;
revoke all on function public.nv_settings_save(jsonb,jsonb) from public,anon;
grant execute on function public.nv_settings_save(jsonb,jsonb) to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','072','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf')),
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- NV98 — owners (clients) with a code, and the platform's projects registry. Run in EVERY database after 072. Idempotent.
--  Provider (platform) project: nv_clients.code (the owner's code, CL-0001 … given automatically, editable) and nv_client_projects
--  = every project of every owner, created from the platform page «المشاريع» (group «البيع وإنشاء المشاريع»): owner, code, name, kind,
--  status, dates, notes and the project agreement (six items) — then pushed into the owner's own database by client-manager
--  (action project_push; projects_sync reads back the projects made inside the owner's database). No direct client access.
--  Client databases: nv_projects.agreement (the agreement pushed from the platform, shown to the owner's team).
begin;
-- (1) the owner's code
alter table public.nv_clients add column if not exists code text;
do $$ begin
  if not exists(select 1 from pg_constraint where conname='nv_clients_code_chk') then
    alter table public.nv_clients add constraint nv_clients_code_chk check(code is null or code ~ '^[A-Za-z0-9][A-Za-z0-9_-]{1,19}$');
  end if;
end $$;
create unique index if not exists nv_clients_code_uq on public.nv_clients(lower(code)) where code is not null;
create or replace function public.nv_client_next_code() returns text language sql volatile security definer set search_path=public as $$
  select 'CL-'||lpad((coalesce(max(substring(code from '^CL-([0-9]+)$')::int),0)+1)::text,4,'0') from public.nv_clients $$;
revoke all on function public.nv_client_next_code() from public,anon,authenticated;
create or replace function public.nv_client_code_trg() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if new.code is null or btrim(new.code)='' then
    perform pg_advisory_xact_lock(hashtext('nv_client_code'));
    new.code := public.nv_client_next_code();
  else new.code := btrim(new.code);
  end if;
  return new;
end $$;
drop trigger if exists nv_client_code_t on public.nv_clients;
create trigger nv_client_code_t before insert or update of code on public.nv_clients for each row execute function public.nv_client_code_trg();
do $$ declare r record; begin
  for r in select id from public.nv_clients where code is null order by created_at loop
    update public.nv_clients set code=null where id=r.id;
  end loop;
end $$;
create or replace function public.nv_client_set_code(p_client uuid, p_code text) returns text
language plpgsql security definer set search_path=public as $$
declare v text:=btrim(coalesce(p_code,''));
begin
  if not (public.nv_plat('clients', true) and public.nv_plat_cl(p_client)) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v !~ '^[A-Za-z0-9][A-Za-z0-9_-]{1,19}$' then raise exception 'invalid owner code'; end if;
  if exists(select 1 from public.nv_clients where lower(code)=lower(v) and id<>p_client) then raise exception 'owner code in use'; end if;
  update public.nv_clients set code=v, updated_at=now() where id=p_client;
  if not found then raise exception 'invalid client'; end if;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_clients','CODE',p_client::text,jsonb_build_object('code',v));
  return v;
end $$;
revoke all on function public.nv_client_set_code(uuid,text) from public,anon;
grant execute on function public.nv_client_set_code(uuid,text) to authenticated;

-- (2) the projects registry
create table if not exists public.nv_client_projects(
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.nv_clients(id) on delete restrict,
  code text not null check(code ~ '^[A-Za-z0-9][A-Za-z0-9_.-]{0,39}$'),
  name text not null check(length(btrim(name)) between 1 and 160),
  kind text not null default 'baseline' check(kind in ('baseline','validation','reconciliation')),
  status text not null default 'active' check(status in ('active','paused','closed')),
  starts_on date, ends_on date,
  notes text not null default '' check(length(notes)<=4000),
  agreement jsonb not null default '{}'::jsonb,
  remote_id text,
  sync_status text not null default 'pending' check(sync_status in ('pending','ok','error')),
  sync_error text, synced_at timestamptz,
  created_by uuid, created_email text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check(ends_on is null or starts_on is null or ends_on>=starts_on));
create unique index if not exists nv_client_projects_code_uq on public.nv_client_projects(client_id, lower(code));
create unique index if not exists nv_client_projects_remote_uq on public.nv_client_projects(client_id, remote_id) where remote_id is not null;
alter table public.nv_client_projects enable row level security;
revoke all on public.nv_client_projects from public,anon,authenticated;
grant all on public.nv_client_projects to service_role;

-- the agreement: six items, each marked agreed; agreed_at / agreed_by are set only by the server
create or replace function public.nv_cproj_agr_ok(p jsonb) returns boolean language plpgsql immutable as $$
declare k text; s text; o jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' or length(p::text)>30000 then return false; end if;
  for k in select jsonb_object_keys(p) loop
    if k not in ('ok','approver','levels','scope','kind_note','owner','other','agreed_at','agreed_by') then return false; end if;
  end loop;
  if p ? 'ok' then
    if jsonb_typeof(p->'ok') is distinct from 'object' then return false; end if;
    if exists(select 1 from jsonb_each(p->'ok') e where e.key not in ('approver','levels','scope','kind','owner','other') or jsonb_typeof(e.value) is distinct from 'boolean') then return false; end if;
  end if;
  foreach s in array array['approver','levels','scope','owner','other'] loop
    if p ? s then
      o := p->s;
      if jsonb_typeof(o) is distinct from 'object' then return false; end if;
      if exists(select 1 from jsonb_each(o) e where e.key !~ '^[a-z_]{1,20}$' or jsonb_typeof(e.value) not in ('string','number','null') or length(e.value#>>'{}')>3000) then return false; end if;
    end if;
  end loop;
  if p ? 'kind_note' and (jsonb_typeof(p->'kind_note') is distinct from 'string' or length(p->>'kind_note')>3000) then return false; end if;
  return true;
end $$;

create or replace function public.nv_cproj_row(r public.nv_client_projects) returns jsonb language sql stable security definer set search_path=public as $$
  select to_jsonb(r)||jsonb_build_object('client_name',c.name,'client_code',c.code,'client_status',c.status,'client_ready',c.provisioned_at is not null)
  from public.nv_clients c where c.id=r.client_id $$;
revoke all on function public.nv_cproj_row(public.nv_client_projects) from public,anon,authenticated;

create or replace function public.nv_cproj_list() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_plat('clients', false) then raise exception 'only the platform owner' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(public.nv_cproj_row(r) order by r.created_at desc) from public.nv_client_projects r where public.nv_plat_cl(r.client_id)),'[]'::jsonb);
end $$;

create or replace function public.nv_cproj_save(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare r public.nv_client_projects; v_id uuid:=nullif(p->>'id','')::uuid; v_client uuid; v_code text:=btrim(coalesce(p->>'code',''));
  v_name text:=btrim(coalesce(p->>'name','')); v_kind text:=coalesce(nullif(p->>'kind',''),'baseline'); v_status text:=coalesce(nullif(p->>'status',''),'active');
  v_s date:=nullif(p->>'starts_on','')::date; v_e date:=nullif(p->>'ends_on','')::date;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid project'; end if;
  if v_id is not null then
    select * into r from public.nv_client_projects where id=v_id for update;
    if r.id is null then raise exception 'project not found'; end if;
    v_client:=r.client_id;
  else v_client:=nullif(p->>'client_id','')::uuid;
  end if;
  if v_client is null or not exists(select 1 from public.nv_clients where id=v_client) then raise exception 'owner required'; end if;
  if not (public.nv_plat('clients', true) and public.nv_plat_cl(v_client)) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_code !~ '^[A-Za-z0-9][A-Za-z0-9_.-]{0,39}$' then raise exception 'invalid project code'; end if;
  if length(v_name) not between 1 and 160 then raise exception 'project name required'; end if;
  if v_kind not in ('baseline','validation','reconciliation') then raise exception 'invalid project kind'; end if;
  if v_status not in ('active','paused','closed') then raise exception 'invalid project status'; end if;
  if v_s is not null and v_e is not null and v_e<v_s then raise exception 'end before start'; end if;
  if exists(select 1 from public.nv_client_projects where client_id=v_client and lower(code)=lower(v_code) and id is distinct from v_id) then raise exception 'project code in use for this owner'; end if;
  if v_id is null then
    insert into public.nv_client_projects(client_id,code,name,kind,status,starts_on,ends_on,notes,created_by,created_email)
    values(v_client,v_code,v_name,v_kind,v_status,v_s,v_e,left(coalesce(p->>'notes',''),4000),auth.uid(),(select email from auth.users where id=auth.uid()))
    returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects','INSERT',r.id::text,jsonb_build_object('client',v_client,'code',v_code,'name',v_name,'kind',v_kind));
  else
    if r.kind<>v_kind and nullif(r.agreement->>'agreed_at','') is not null then raise exception 'agreement approved: kind locked'; end if;
    update public.nv_client_projects set code=v_code,name=v_name,kind=v_kind,status=v_status,starts_on=v_s,ends_on=v_e,
      notes=case when p ? 'notes' then left(coalesce(p->>'notes',''),4000) else notes end,sync_status='pending',updated_at=now()
    where id=v_id returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects','UPDATE',r.id::text,jsonb_build_object('code',v_code,'name',v_name,'kind',v_kind,'status',v_status));
  end if;
  return public.nv_cproj_row(r);
end $$;

create or replace function public.nv_cproj_agreement(p_id uuid, p_agreement jsonb, p_agree boolean default false, p_name text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_client_projects; a jsonb:=coalesce(p_agreement,'{}'::jsonb)-'agreed_at'-'agreed_by'; n int;
begin
  select * into r from public.nv_client_projects where id=p_id for update;
  if r.id is null then raise exception 'project not found'; end if;
  if not (public.nv_plat('clients', true) and public.nv_plat_cl(r.client_id)) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_cproj_agr_ok(a) then raise exception 'invalid agreement'; end if;
  select count(*) into n from jsonb_each(coalesce(a->'ok','{}'::jsonb)) e where e.value='true'::jsonb;
  if coalesce(p_agree,false) then
    if n<6 then raise exception 'agreement incomplete: %', n; end if;
    if length(btrim(coalesce(p_name,'')))<2 then raise exception 'approver name required'; end if;
    a:=a||jsonb_build_object('agreed_at',now(),'agreed_by',left(btrim(p_name),120));
  elsif nullif(r.agreement->>'agreed_at','') is not null and (r.agreement-'agreed_at'-'agreed_by')=a then
    a:=a||jsonb_build_object('agreed_at',r.agreement->'agreed_at','agreed_by',r.agreement->'agreed_by');
  end if;
  update public.nv_client_projects set agreement=a,sync_status='pending',updated_at=now() where id=p_id returning * into r;
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects',case when coalesce(p_agree,false) then 'AGREED' else 'AGREEMENT' end,r.id::text,jsonb_build_object('items',n));
  return public.nv_cproj_row(r);
end $$;
revoke all on function public.nv_cproj_list(), public.nv_cproj_save(jsonb), public.nv_cproj_agreement(uuid,jsonb,boolean,text) from public,anon;
grant execute on function public.nv_cproj_list(), public.nv_cproj_save(jsonb), public.nv_cproj_agreement(uuid,jsonb,boolean,text) to authenticated;

-- (3) client databases: the agreement pushed from the platform
alter table public.nv_projects add column if not exists agreement jsonb;
do $$ begin
  if not exists(select 1 from pg_constraint where conname='nv_projects_agreement_chk') then
    alter table public.nv_projects add constraint nv_projects_agreement_chk check(agreement is null or (jsonb_typeof(agreement)='object' and length(agreement::text)<=30000));
  end if;
end $$;
alter table public.nv_projects add column if not exists owner_code text;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','073','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf')),
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok')),
    jsonb_build_object('m','073','name','المشاريع من المنصة وكود المالك','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='agreement'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- NV99 — the survey plan (خطة الحصر). Run in EVERY client database after 073. Idempotent.
--  One plan row per project × building: wave, dates, team leader, supervisor, approver (sign-in accounts), note.
--  Assessors per building (nv_employees), each with the level-1 categories he records (empty = every category).
--  nv_survey_cfg.mode: warn (default — the field app warns) | block (the server refuses an asset whose category
--  is not given to that assessor in that building). Writes only through the RPCs below (perm edit).
begin;
create table if not exists public.nv_survey_plan(
  id uuid primary key default gen_random_uuid(),
  project_id text references public.nv_projects(id) on delete cascade,
  school_id text not null references public.nv_schools(id) on delete cascade,
  wave text not null default '' check(length(wave)<=60),
  start_on date, end_on date,
  leader_id uuid references auth.users(id) on delete set null,
  supervisor_id uuid references auth.users(id) on delete set null,
  approver_id uuid references auth.users(id) on delete set null,
  note text not null default '' check(length(note)<=1000),
  revision int not null default 1,
  updated_at timestamptz not null default now(), updated_by uuid,
  check(end_on is null or start_on is null or end_on>=start_on));
create unique index if not exists nv_survey_plan_uq on public.nv_survey_plan(coalesce(project_id,''),school_id);
create table if not exists public.nv_survey_assign(
  plan_id uuid not null references public.nv_survey_plan(id) on delete cascade,
  emp_id text not null references public.nv_employees(id) on delete cascade,
  cats text[] not null default '{}',
  primary key(plan_id,emp_id));
create index if not exists nv_survey_assign_emp on public.nv_survey_assign(emp_id);
create table if not exists public.nv_survey_cfg(id int primary key default 1 check(id=1), mode text not null default 'warn' check(mode in('warn','block')),
  updated_at timestamptz not null default now(), updated_by uuid);
insert into public.nv_survey_cfg(id) values(1) on conflict do nothing;
create table if not exists public.nv_survey_events(id bigint generated always as identity primary key, at timestamptz not null default now(),
  actor uuid, action text not null, project_id text, school_id text, detail jsonb not null default '{}');
do $$declare t text;begin
  foreach t in array array['nv_survey_plan','nv_survey_assign','nv_survey_cfg','nv_survey_events'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on public.%I from public,anon,authenticated',t);
  end loop;
end $$;

-- a sign-in account that may hold a plan role: an active staff member, or a field employee with a sign-in
create or replace function public.nv_survey_user_ok(p uuid) returns boolean language sql stable security definer set search_path=public as $$
  select p is null or exists(select 1 from public.nv_staff s where s.user_id=p and s.active) or exists(select 1 from public.nv_employees e where e.user_id=p) $$;

-- people the plan can name (staff + field employees); readers of the plan only
create or replace function public.nv_survey_people() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_perm('edit') or public.nv_can_read()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object(
    'staff',coalesce((select jsonb_agg(jsonb_build_object('id',s.user_id,'name',s.name,'email',s.email,'role',s.role) order by s.name) from public.nv_staff s where s.active),'[]'),
    'emps',coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'number',e.number,'name',e.name,'email',e.email,'user_id',e.user_id) order by e.name) from public.nv_employees e),'[]'));
end $$;

create or replace function public.nv_survey_row(p public.nv_survey_plan) returns jsonb language sql stable security definer set search_path=public as $$
  select to_jsonb(p)||jsonb_build_object('assess',coalesce((select jsonb_agg(jsonb_build_object('emp',a.emp_id,'cats',to_jsonb(a.cats)) order by a.emp_id) from public.nv_survey_assign a where a.plan_id=p.id),'[]')) $$;
revoke all on function public.nv_survey_row(public.nv_survey_plan) from public,anon,authenticated;

-- the plan of a project (null project = buildings without a project)
create or replace function public.nv_survey_list(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_perm('edit') or public.nv_can_read()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('mode',(select mode from public.nv_survey_cfg where id=1),'can',public.nv_perm('edit'),'can_cfg',public.nv_perm('settings'),
    'rows',coalesce((select jsonb_agg(public.nv_survey_row(p) order by p.wave,p.start_on nulls last) from public.nv_survey_plan p
      where p.project_id is not distinct from nullif(p_project,'') and public.nv_sch_in(p.school_id)),'[]'));
end $$;

-- save rows (all or nothing). p_rows: [{school_id, wave, start_on, end_on, leader_id, supervisor_id, approver_id, note, assess:[{emp, cats[]}]}]
-- p_replace: true = the plan of this project becomes exactly these rows (buildings not listed leave the plan)
create or replace function public.nv_survey_save(p_project text, p_rows jsonb, p_replace boolean default false) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r jsonb; a jsonb; pid uuid; pr text:=nullif(p_project,''); n int:=0; i int:=0; sid text; seen text[]:='{}'; cat text; used text[]; c text;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if jsonb_typeof(p_rows)<>'array' then raise exception 'rows must be an array'; end if;
  if jsonb_array_length(p_rows)>5000 then raise exception 'too many rows'; end if;
  if pr is not null and not exists(select 1 from public.nv_projects where id=pr) then raise exception 'project not found'; end if;
  if pr is not null and not public.nv_proj_in(pr) then raise exception 'not allowed' using errcode='42501'; end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    i:=i+1; sid:=r->>'school_id';
    if sid is null or not exists(select 1 from public.nv_schools where id=sid) then raise exception 'row %: building not found', i; end if;
    if not public.nv_sch_in(sid) then raise exception 'row %: building out of your projects', i; end if;
    if sid = any(seen) then raise exception 'row %: building repeated', i; end if;
    seen:=seen||sid;
    if not (public.nv_survey_user_ok(nullif(r->>'leader_id','')::uuid) and public.nv_survey_user_ok(nullif(r->>'supervisor_id','')::uuid) and public.nv_survey_user_ok(nullif(r->>'approver_id','')::uuid))
      then raise exception 'row %: unknown account', i; end if;
    used:='{}';
    for a in select * from jsonb_array_elements(coalesce(r->'assess','[]')) loop
      if not exists(select 1 from public.nv_employees where id=a->>'emp') then raise exception 'row %: unknown assessor', i; end if;
      for cat in select jsonb_array_elements_text(coalesce(a->'cats','[]')) loop
        if not exists(select 1 from public.nv_categories where id=cat) then raise exception 'row %: unknown category', i; end if;
        if cat = any(used) then raise exception 'row %: category given twice: %', i, cat; end if;
        used:=used||cat;
      end loop;
    end loop;
    insert into public.nv_survey_plan(project_id,school_id,wave,start_on,end_on,leader_id,supervisor_id,approver_id,note,updated_by)
      values(pr,sid,coalesce(r->>'wave',''),nullif(r->>'start_on','')::date,nullif(r->>'end_on','')::date,nullif(r->>'leader_id','')::uuid,
        nullif(r->>'supervisor_id','')::uuid,nullif(r->>'approver_id','')::uuid,coalesce(r->>'note',''),auth.uid())
      on conflict(coalesce(project_id,''),school_id) do update set wave=excluded.wave,start_on=excluded.start_on,end_on=excluded.end_on,
        leader_id=excluded.leader_id,supervisor_id=excluded.supervisor_id,approver_id=excluded.approver_id,note=excluded.note,
        revision=nv_survey_plan.revision+1,updated_at=now(),updated_by=auth.uid()
      returning id into pid;
    delete from public.nv_survey_assign where plan_id=pid;
    insert into public.nv_survey_assign(plan_id,emp_id,cats)
      select pid,x->>'emp',coalesce(array(select jsonb_array_elements_text(coalesce(x->'cats','[]'))),'{}')
      from jsonb_array_elements(coalesce(r->'assess','[]')) x on conflict(plan_id,emp_id) do update set cats=excluded.cats;
    n:=n+1;
  end loop;
  if p_replace then
    delete from public.nv_survey_plan p where p.project_id is not distinct from pr and not (p.school_id = any(seen)) and public.nv_sch_in(p.school_id);
  end if;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),case when p_replace then 'replace' else 'save' end,pr,jsonb_build_object('rows',n));
  return jsonb_build_object('saved',n);
end $$;

create or replace function public.nv_survey_delete(p_project text, p_schools text[]) returns jsonb language plpgsql security definer set search_path=public as $$
declare n int;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  delete from public.nv_survey_plan p where p.project_id is not distinct from nullif(p_project,'') and p.school_id = any(p_schools) and public.nv_sch_in(p.school_id);
  get diagnostics n=row_count;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),'delete',nullif(p_project,''),jsonb_build_object('n',n,'schools',to_jsonb(p_schools)));
  return jsonb_build_object('deleted',n);
end $$;

-- hand an assessor's work to another one (all his buildings of the project, or the given ones); merges categories
create or replace function public.nv_survey_reassign(p_project text, p_from text, p_to text, p_schools text[] default null, p_reason text default '') returns jsonb
language plpgsql security definer set search_path=public as $$
declare r record; n int:=0;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if p_from=p_to or not exists(select 1 from public.nv_employees where id=p_to) then raise exception 'invalid assessor'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  for r in select a.plan_id,a.cats from public.nv_survey_assign a join public.nv_survey_plan p on p.id=a.plan_id
      where a.emp_id=p_from and p.project_id is not distinct from nullif(p_project,'') and (p_schools is null or p.school_id=any(p_schools)) and public.nv_sch_in(p.school_id) loop
    insert into public.nv_survey_assign(plan_id,emp_id,cats) values(r.plan_id,p_to,r.cats)
      on conflict(plan_id,emp_id) do update set cats=case when cardinality(nv_survey_assign.cats)=0 or cardinality(excluded.cats)=0 then '{}'
        else array(select distinct unnest(nv_survey_assign.cats||excluded.cats)) end;
    delete from public.nv_survey_assign where plan_id=r.plan_id and emp_id=p_from;
    update public.nv_survey_plan set revision=revision+1,updated_at=now(),updated_by=auth.uid() where id=r.plan_id;
    n:=n+1;
  end loop;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),'reassign',nullif(p_project,''),jsonb_build_object('from',p_from,'to',p_to,'n',n,'reason',p_reason));
  return jsonb_build_object('moved',n);
end $$;

create or replace function public.nv_survey_mode(p_mode text) returns jsonb language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if p_mode not in('warn','block') then raise exception 'invalid mode'; end if;
  update public.nv_survey_cfg set mode=p_mode,updated_at=now(),updated_by=auth.uid() where id=1;
  insert into public.nv_survey_events(actor,action,detail) values(auth.uid(),'mode',jsonb_build_object('mode',p_mode));
  return jsonb_build_object('mode',p_mode);
end $$;

create or replace function public.nv_survey_log(p_project text, p_limit int default 100) returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_perm('edit') or public.nv_can_read()) then raise exception 'not allowed' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(x) from (select e.at,e.action,e.detail,coalesce((select s.name from public.nv_staff s where s.user_id=e.actor),(select m.name from public.nv_employees m where m.user_id=e.actor),'') actor
    from public.nv_survey_events e where e.project_id is not distinct from nullif(p_project,'') or e.action='mode' order by e.id desc limit least(greatest(p_limit,1),500)) x),'[]');
end $$;

-- the field employee's own plan (also a team leader with a shared sign-in)
create or replace function public.nv_survey_my() returns jsonb language plpgsql stable security definer set search_path=public as $$
declare e text:=public.nv_my_emp();
begin
  return jsonb_build_object('mode',(select mode from public.nv_survey_cfg where id=1),'emp',e,
    'rows',coalesce((select jsonb_agg(jsonb_build_object('school_id',p.school_id,'project_id',p.project_id,'wave',p.wave,'start_on',p.start_on,'end_on',p.end_on,
      'cats',to_jsonb(a.cats),'team',(select jsonb_agg(jsonb_build_object('emp',b.emp_id,'name',m.name,'cats',to_jsonb(b.cats))) from public.nv_survey_assign b join public.nv_employees m on m.id=b.emp_id where b.plan_id=p.id),
      'leader',(select coalesce(s.name,m.name) from (select 1) z left join public.nv_staff s on s.user_id=p.leader_id left join public.nv_employees m on m.user_id=p.leader_id),
      'supervisor',(select coalesce(s.name,m.name) from (select 1) z left join public.nv_staff s on s.user_id=p.supervisor_id left join public.nv_employees m on m.user_id=p.supervisor_id),
      'approver',(select coalesce(s.name,m.name) from (select 1) z left join public.nv_staff s on s.user_id=p.approver_id left join public.nv_employees m on m.user_id=p.approver_id)))
      from public.nv_survey_plan p join public.nv_survey_assign a on a.plan_id=p.id where e is not null and a.emp_id=e),'[]'));
end $$;

-- block mode: an assessor with categories in this building may only record those
create or replace function public.nv_survey_guard_trg() returns trigger language plpgsql security definer set search_path=public as $$
declare cats text[]; found_any boolean; any_all boolean;
begin
  if new.category_id is null or (tg_op='UPDATE' and old.category_id is not distinct from new.category_id and old.school_id=new.school_id) then return new; end if;
  if coalesce((select mode from public.nv_survey_cfg where id=1),'warn')<>'block' or public.nv_perm('edit') then return new; end if;
  select bool_or(true), bool_or(cardinality(a.cats)=0) into found_any, any_all from public.nv_survey_assign a join public.nv_survey_plan p on p.id=a.plan_id
    where a.emp_id=new.employee_id and p.school_id=new.school_id;
  if found_any is null or any_all then return new; end if;
  select array(select distinct unnest(a.cats) from public.nv_survey_assign a join public.nv_survey_plan p on p.id=a.plan_id where a.emp_id=new.employee_id and p.school_id=new.school_id) into cats;
  if not (new.category_id = any(cats)) then raise exception 'category not assigned: %', new.category_id using errcode='42501'; end if;
  return new;
end $$;
drop trigger if exists nv_survey_guard_t on public.nv_collections;
create trigger nv_survey_guard_t before insert or update of category_id,school_id on public.nv_collections for each row execute function public.nv_survey_guard_trg();

revoke all on function public.nv_survey_user_ok(uuid), public.nv_survey_people(), public.nv_survey_list(text), public.nv_survey_save(text,jsonb,boolean),
  public.nv_survey_delete(text,text[]), public.nv_survey_reassign(text,text,text,text[],text), public.nv_survey_mode(text), public.nv_survey_log(text,int),
  public.nv_survey_my() from public,anon;
grant execute on function public.nv_survey_people(), public.nv_survey_list(text), public.nv_survey_save(text,jsonb,boolean),
  public.nv_survey_delete(text,text[]), public.nv_survey_reassign(text,text,text,text[],text), public.nv_survey_mode(text), public.nv_survey_log(text,int),
  public.nv_survey_my() to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','074','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf')),
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok')),
    jsonb_build_object('m','073','name','المشاريع من المنصة وكود المالك','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='agreement')),
    jsonb_build_object('m','074','name','خطة الحصر وفرق المباني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_survey_plan'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- NV100 — the approval route of each project. Run in EVERY client database after 074. Idempotent.
--  The stages stay those of the active approval path («مسار الاعتماد»). Per project, each stage gets its owner:
--   path       = the stage's own roles / people (as before)
--   users      = chosen accounts for the whole project
--   leader / supervisor / approver = the person the survey plan (NV99) names for the asset's building
--  With no setting the LAST stage is owned by the plan's approver (falls back to the path when the building has none).
--  The system Admin may always act. Changing an owner takes effect at once for every pending asset (nothing is re-routed).
begin;
create table if not exists public.nv_project_approval(
  project_id text primary key,           -- '' = buildings without a project
  stages jsonb not null default '{}' check(jsonb_typeof(stages)='object'),
  revision int not null default 1, updated_at timestamptz not null default now(), updated_by uuid);
create table if not exists public.nv_project_approval_log(id bigint generated always as identity primary key, at timestamptz not null default now(),
  actor uuid, project_id text not null, stage_id text, action text not null, before_data jsonb, after_data jsonb, reason text not null default '');
do $$declare t text;begin
  foreach t in array array['nv_project_approval','nv_project_approval_log'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on public.%I from public,anon,authenticated',t);
  end loop;
end $$;

create or replace function public.nv_appr_project(p_asset text) returns text language sql stable security definer set search_path=public as $$
  select coalesce(c.project_id,s.project_id,'') from public.nv_collections c left join public.nv_schools s on s.id=c.school_id where c.id=p_asset $$;

-- who owns stage p_idx of p_stages for this asset: {src, users[], from_plan, fallback}
create or replace function public.nv_appr_owner(p_asset text, p_stages jsonb, p_idx int) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare pr text; st jsonb:=p_stages->p_idx; cfg jsonb; src text; u uuid; sch text; L jsonb;
begin
  if st is null then return jsonb_build_object('src','path','users','[]'::jsonb); end if;
  pr:=coalesce(public.nv_appr_project(p_asset),'');
  select stages->(st->>'id') into cfg from public.nv_project_approval where project_id=pr;
  src:=coalesce(cfg->>'src',case when p_idx=jsonb_array_length(p_stages)-1 then 'approver' else 'path' end);
  if src='users' then
    L:=coalesce(cfg->'users','[]');
    if jsonb_array_length(L)>0 then return jsonb_build_object('src','users','users',L); end if;
    return jsonb_build_object('src','path','users','[]'::jsonb,'fallback',true,'want','users');
  end if;
  if src in('leader','supervisor','approver') then
    select school_id into sch from public.nv_collections where id=p_asset;
    select case src when 'leader' then p.leader_id when 'supervisor' then p.supervisor_id else p.approver_id end into u
      from public.nv_survey_plan p where p.school_id=sch and coalesce(p.project_id,'')=pr;
    if u is not null then return jsonb_build_object('src',src,'users',jsonb_build_array(u)); end if;
    return jsonb_build_object('src','path','users','[]'::jsonb,'fallback',true,'want',src);
  end if;
  return jsonb_build_object('src','path','users','[]'::jsonb);
end $$;

create or replace function public.nv_approval_allowed(p_asset text, p_stages jsonb, p_idx int) returns boolean
language plpgsql stable security definer set search_path=public as $$
declare w jsonb;
begin
  if auth.uid() is null then return false; end if;
  if public.nv_is_sys() then return true; end if;
  w:=public.nv_appr_owner(p_asset,p_stages,p_idx);
  if w->>'src'='path' then return coalesce(public.nv_approval_stage_allowed(p_stages->p_idx),false); end if;
  return (w->'users') ? auth.uid()::text and public.nv_sub_ok() and not public.nv_sub_closed()
    and (exists(select 1 from public.nv_staff s where s.user_id=auth.uid() and s.active) or exists(select 1 from public.nv_employees e where e.user_id=auth.uid()));
end $$;
revoke all on function public.nv_appr_project(text), public.nv_appr_owner(text,jsonb,int), public.nv_approval_allowed(text,jsonb,int) from public,anon;
grant execute on function public.nv_approval_allowed(text,jsonb,int) to authenticated;

-- the route of a project, for the page: stages of the active path, each with its owner setting, names, and pending counts
create or replace function public.nv_appr_route_get(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); p public.nv_approval_paths; cfg public.nv_project_approval; out jsonb:='[]'; st jsonb; i int:=0; n int; s jsonb; src text;
  pend int; nofb int; nb int;
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  select * into p from public.nv_approval_paths where active limit 1;
  select * into cfg from public.nv_project_approval where project_id=pr;
  if p.id is null then return jsonb_build_object('stages','[]'::jsonb); end if;
  n:=jsonb_array_length(p.stages);
  select count(*) into nb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) or exists(select 1 from public.nv_project_buildings l where l.school_id=b.id and l.project_id=nullif(pr,''));
  for st in select * from jsonb_array_elements(p.stages) loop
    s:=coalesce(cfg.stages->(st->>'id'),'{}');
    src:=coalesce(s->>'src',case when i=n-1 then 'approver' else 'path' end);
    select count(*) into pend from public.nv_approval_runs r join public.nv_collections c on c.id=r.asset_id
      where r.status='pending' and r.path_id=p.id and r.stage_index=i and coalesce(c.project_id,(select project_id from public.nv_schools where id=c.school_id),'')=pr;
    nofb:=null;
    if src in('leader','supervisor','approver') then
      select count(*) into nofb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) and not exists(select 1 from public.nv_survey_plan q
        where q.school_id=b.id and coalesce(q.project_id,'')=pr and case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end is not null);
    end if;
    out:=out||jsonb_build_object('idx',i,'id',st->>'id','name',st->>'name','roles',coalesce(st->'roles','[]'),'path_users',coalesce(st->'users','[]'),
      'src',src,'set',coalesce(cfg.stages ? (st->>'id'),false),'users',coalesce(s->'users','[]'),'pending',pend,'missing',nofb,
      'people',case when src in('leader','supervisor','approver') then coalesce((select jsonb_agg(distinct x.u) from (select case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end u
        from public.nv_survey_plan q where coalesce(q.project_id,'')=pr) x where x.u is not null),'[]') else '[]' end);
    i:=i+1;
  end loop;
  return jsonb_build_object('path',jsonb_build_object('id',p.id,'name',p.name,'version',p.version),'stages',out,'buildings',nb,
    'revision',coalesce(cfg.revision,0),'can',public.nv_perm('settings'),
    'log',coalesce((select jsonb_agg(x) from (select l.at,l.stage_id,l.action,l.before_data,l.after_data,l.reason,coalesce((select s2.name from public.nv_staff s2 where s2.user_id=l.actor),'') actor
      from public.nv_project_approval_log l where l.project_id=pr order by l.id desc limit 50) x),'[]'));
end $$;

-- change one stage's owner for the whole project. p_set: {src, users[]} or null = back to the default
create or replace function public.nv_appr_route_set(p_project text, p_stage text, p_set jsonb, p_revision int, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); cfg public.nv_project_approval; src text; u text; before jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if pr<>'' and not exists(select 1 from public.nv_projects where id=pr) then raise exception 'project not found'; end if;
  if not exists(select 1 from public.nv_approval_paths p, jsonb_array_elements(p.stages) s where p.active and s->>'id'=p_stage) then raise exception 'stage not found'; end if;
  if p_set is not null then
    src:=p_set->>'src';
    if src is null or src not in('path','users','leader','supervisor','approver') then raise exception 'invalid source'; end if;
    if src='users' then
      if jsonb_typeof(p_set->'users')<>'array' or jsonb_array_length(p_set->'users')=0 or jsonb_array_length(p_set->'users')>20 then raise exception 'choose 1 to 20 people'; end if;
      for u in select jsonb_array_elements_text(p_set->'users') loop
        if not (exists(select 1 from public.nv_staff s where s.user_id::text=u and s.active) or exists(select 1 from public.nv_employees e where e.user_id::text=u)) then raise exception 'unknown account'; end if;
      end loop;
      p_set:=jsonb_build_object('src','users','users',p_set->'users');
    else p_set:=jsonb_build_object('src',src); end if;
  end if;
  insert into public.nv_project_approval(project_id) values(pr) on conflict do nothing;
  select * into cfg from public.nv_project_approval where project_id=pr for update;
  if p_revision is not null and p_revision<>0 and cfg.revision<>p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest route'; end if;
  before:=cfg.stages->p_stage;
  update public.nv_project_approval set stages=case when p_set is null then stages-p_stage else jsonb_set(stages,array[p_stage],p_set) end,
    revision=revision+1,updated_at=now(),updated_by=auth.uid() where project_id=pr returning * into cfg;
  insert into public.nv_project_approval_log(actor,project_id,stage_id,action,before_data,after_data,reason) values(auth.uid(),pr,p_stage,case when p_set is null then 'reset' else 'set' end,before,p_set,trim(p_reason));
  return jsonb_build_object('revision',cfg.revision);
end $$;

-- replace one person by another in a plan role across every building of the project (leader / supervisor / approver)
create or replace function public.nv_survey_role_swap(p_project text, p_role text, p_from uuid, p_to uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=nullif(p_project,''); n int;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if p_role not in('leader','supervisor','approver') then raise exception 'invalid role'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if p_to is null or p_to=p_from or not public.nv_survey_user_ok(p_to) then raise exception 'unknown account'; end if;
  execute format('update public.nv_survey_plan set %I=$1,revision=revision+1,updated_at=now(),updated_by=auth.uid() where project_id is not distinct from $2 and (%I=$3 or ($3 is null and %I is null)) and public.nv_sch_in(school_id)',p_role||'_id',p_role||'_id',p_role||'_id')
    using p_to,pr,p_from;
  get diagnostics n=row_count;
  insert into public.nv_survey_events(actor,action,project_id,detail) values(auth.uid(),'role_swap',pr,jsonb_build_object('role',p_role,'from',p_from,'to',p_to,'n',n,'reason',p_reason));
  return jsonb_build_object('changed',n);
end $$;

-- for the approvals page: every project's stage owners + the plan roles per building (to decide «المسند إليّ» on the device)
create or replace function public.nv_appr_routes() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_member()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('cfg',coalesce((select jsonb_object_agg(project_id,stages) from public.nv_project_approval),'{}'),
    'plan',coalesce((select jsonb_agg(jsonb_build_object('p',coalesce(project_id,''),'s',school_id,'leader',leader_id,'supervisor',supervisor_id,'approver',approver_id)) from public.nv_survey_plan),'[]'),
    'names',coalesce((select jsonb_object_agg(id,name) from (select s.user_id::text id,s.name from public.nv_staff s union select e.user_id::text,e.name from public.nv_employees e where e.user_id is not null) x),'{}'));
end $$;
revoke all on function public.nv_appr_route_get(text), public.nv_appr_route_set(text,text,jsonb,int,text), public.nv_survey_role_swap(text,text,uuid,uuid,text), public.nv_appr_routes() from public,anon;
grant execute on function public.nv_appr_route_get(text), public.nv_appr_route_set(text,text,jsonb,int,text), public.nv_survey_role_swap(text,text,uuid,uuid,text), public.nv_appr_routes() to authenticated;

-- the decision and «مهامي» follow the project's stage owner
create or replace function public.nv_approval_act(p_asset text,p_revision bigint,p_action text,p_note text default '',p_request uuid default gen_random_uuid())
returns jsonb language plpgsql security definer set search_path=public as $$
declare c public.nv_collections; r public.nv_approval_runs; p public.nv_approval_paths; who text; final_stage boolean;
begin
  select * into c from public.nv_collections where id=p_asset for update;
 if c.id is null then raise exception 'asset not found';end if;
 select * into r from public.nv_approval_runs where asset_id=p_asset for update;
 if r.asset_id is null then raise exception 'inventory has not been submitted';end if;
 if exists(select 1 from public.nv_approval_events where request_id=p_request and asset_id=p_asset and actor=auth.uid()) then return to_jsonb(r);end if;
 if r.revision is distinct from p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest approval state';end if;
 select * into p from public.nv_approval_paths where id=r.path_id;
 if r.status<>'pending' then raise exception 'inventory is not waiting for approval';end if;
 if not coalesce(public.nv_approval_allowed(p_asset,p.stages,r.stage_index),false) then raise exception 'this stage is assigned to another approver' using errcode='42501';end if;
 if p_action not in('approve','return') or p_action is null then raise exception 'invalid approval action';end if;
 if length(coalesce(p_note,''))>2000 or (p_action='return' and length(trim(coalesce(p_note,'')))=0) then raise exception 'return reason is required (maximum 2000 characters)';end if;
 final_stage:=r.stage_index+1>=jsonb_array_length(p.stages);
 if p_action='approve' and final_stage then
  if coalesce((p.requirements->>'photos')::boolean,false) and (not exists(select 1 from storage.objects where bucket_id='nv-photos' and name=case when c.exc_kind='access' then c.exc_photo else c.asset_image end||'.jpg')) then raise exception 'required asset photos are missing';end if;
  if coalesce((p.requirements->>'serial')::boolean,false) and lower(trim(coalesce(c.serial,''))) in('','n/a','na','none','unknown','غير متوفر','لا يوجد','بدون') then raise exception 'serial number required';end if;
  if coalesce((p.requirements->>'review')::boolean,false) and c.review_status is distinct from 'ok' then raise exception 'photo review must be completed';end if;
 end if;
 who:=coalesce((select email from public.nv_staff where user_id=auth.uid()),(select coalesce(nullif(email,''),name) from public.nv_employees where user_id=auth.uid()),'admin');
 insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision,request_id)
 values(p_asset,auth.uid(),who,p_action,r.path_id,r.stage_index,trim(coalesce(p_note,'')),r.revision+1,p_request);
 update public.nv_approval_runs set
  status=case when p_action='return' then 'returned' when final_stage then 'approved' else 'pending' end,
  stage_index=case when p_action='approve' and not final_stage then stage_index+1 else stage_index end,
  last_note=trim(coalesce(p_note,'')),revision=revision+1,updated_at=now() where asset_id=p_asset returning * into r;
 return to_jsonb(r);
end $$;
revoke all on function public.nv_approval_act(text,bigint,text,text,uuid) from public,anon;
grant execute on function public.nv_approval_act(text,bigint,text,text,uuid) to authenticated;
create or replace function public.nv_my_tasks(p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare result jsonb;begin
 if not public.nv_member() then raise exception 'not permitted' using errcode='42501';end if;
 if p_offset<0 or p_offset is null then raise exception 'invalid offset';end if;
 with tasks as (
 select 'approval:'||c.id as id,'approval'::text as kind,c.id as asset_id,c.no,c.serial,c.school_id,r.updated_at as at,
 coalesce(p.stages->r.stage_index->>'name','') as note
 from public.nv_approval_runs r join public.nv_approval_paths p on p.id=r.path_id join public.nv_collections c on c.id=r.asset_id
 where r.status='pending' and public.nv_approval_allowed(c.id,p.stages,r.stage_index)
 union all
 select 'returned:'||c.id,'returned',c.id,c.no,c.serial,c.school_id,r.updated_at,r.last_note
 from public.nv_approval_runs r join public.nv_approval_paths p on p.id=r.path_id join public.nv_collections c on c.id=r.asset_id
 where r.status='returned' and (c.employee_id=public.nv_my_emp() or public.nv_approval_allowed(c.id,p.stages,r.stage_index))
 union all
 select 'photo:'||c.id,'photo',c.id,c.no,c.serial,c.school_id,coalesce(c.reviewed_at,c.updated_at,c.created_at),c.review_note
 from public.nv_collections c where c.review_status='returned' and (c.employee_id=public.nv_my_emp() or public.nv_perm('review'))
 ), page as (select * from tasks order by at desc nulls last,id offset p_offset limit 50)
 select jsonb_build_object('total',(select count(*) from tasks),'approval',(select count(*) from tasks where kind='approval'),
 'returned',(select count(*) from tasks where kind in('returned','photo')),
 'items',coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc nulls last,x.id) from page x),'[]'::jsonb)) into result;
 return result;
end $$;
revoke all on function public.nv_my_tasks(int) from public,anon;
grant execute on function public.nv_my_tasks(int) to authenticated;
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','075','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf')),
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok')),
    jsonb_build_object('m','073','name','المشاريع من المنصة وكود المالك','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='agreement')),
    jsonb_build_object('m','074','name','خطة الحصر وفرق المباني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_survey_plan')),
    jsonb_build_object('m','075','name','مسار الاعتماد لكل مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_approval'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- NV101 — each project may have its own approval stages (+ add / − remove), built on the general path. Run in EVERY client database after 075. Idempotent.
--  nv_approval_paths.project_id: null = the general path (unchanged page «مسار الاعتماد»), else the project's own versions; one active per project.
--  New assets of a project start on the project's active path, else the general one. Changing the stages keeps every waiting asset
--  where it is: same stage (by id) → same stage; a removed stage → the next stage that still exists, else the new last stage.
begin;
alter table public.nv_approval_paths add column if not exists project_id text;
drop index if exists public.nv_approval_one_active;
create unique index if not exists nv_approval_one_active2 on public.nv_approval_paths(coalesce(project_id,'')) where active;

create or replace function public.nv_appr_path_of(p_project text) returns uuid language sql stable security definer set search_path=public as $$
  select coalesce((select id from public.nv_approval_paths where active and project_id=nullif(p_project,'') limit 1),(select id from public.nv_approval_paths where active and project_id is null limit 1)) $$;
revoke all on function public.nv_appr_path_of(text) from public,anon,authenticated;

-- move the waiting / returned runs of a project from whatever path they are on to p_to, keeping their place (see header)
create or replace function public.nv_appr_migrate(p_project text, p_to uuid, p_first boolean, p_reason text) returns int
language plpgsql security definer set search_path=public as $$
declare c record; r public.nv_approval_runs; old jsonb; nw jsonb; sid text; k int; i int; n int:=0; newi int;
begin
  select stages into nw from public.nv_approval_paths where id=p_to;
  for c in select a.id from public.nv_collections a join public.nv_approval_runs w on w.asset_id=a.id left join public.nv_schools s on s.id=a.school_id
      where w.status<>'approved' and w.path_id<>p_to and coalesce(a.project_id,s.project_id,'')=coalesce(p_project,'') order by a.id loop
    perform 1 from public.nv_collections where id=c.id for update;
    select * into r from public.nv_approval_runs where asset_id=c.id for update;
    select stages into old from public.nv_approval_paths where id=r.path_id;
    newi:=null;
    for k in r.stage_index..jsonb_array_length(old)-1 loop
      sid:=old->k->>'id';
      select (x.o-1)::int into i from jsonb_array_elements(nw) with ordinality x(v,o) where x.v->>'id'=sid;
      if i is not null then newi:=i; exit; end if;
    end loop;
    if newi is null then newi:=case when p_first then 0 else jsonb_array_length(nw)-1 end; end if;
    update public.nv_approval_runs set path_id=p_to,stage_index=newi,revision=revision+1,updated_at=now() where asset_id=c.id returning * into r;
    insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
      values(r.asset_id,auth.uid(),coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin'),'rerouted',p_to,newi,trim(coalesce(p_reason,'')),r.revision);
    n:=n+1;
  end loop;
  return n;
end $$;
revoke all on function public.nv_appr_migrate(text,uuid,boolean,text) from public,anon,authenticated;

-- the project's stages. p_stages: [{id, name, roles[], users[], owner?:{src, users[]}}] (1 to 8). p_base = the path the editor started from.
create or replace function public.nv_project_path_set(p_project text, p_stages jsonb, p_reason text, p_base uuid default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare cur uuid; base public.nv_approval_paths; p public.nv_approval_paths; s jsonb; x text; o jsonb; cfg jsonb:='{}'; oldcfg jsonb; moved int; v_code text; clean jsonb:='[]';
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if coalesce(p_project,'')='' then raise exception 'choose a project'; end if;
  select pj.code into v_code from public.nv_projects pj where pj.id=p_project; if v_code is null then raise exception 'project not found'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if jsonb_typeof(p_stages) is distinct from 'array' or jsonb_array_length(p_stages) not between 1 and 8 then raise exception 'approval path needs 1 to 8 stages'; end if;
  if (select count(distinct value->>'id') from jsonb_array_elements(p_stages))<>jsonb_array_length(p_stages) then raise exception 'duplicate stage identifiers'; end if;
  perform 1 from public.nv_settings where id=1 for update;
  cur:=public.nv_appr_path_of(p_project);
  if p_base is not null and p_base<>cur then raise exception 'APPROVAL_CONFLICT: reload the latest route'; end if;
  select * into base from public.nv_approval_paths where id=cur;
  select stages into oldcfg from public.nv_project_approval where project_id=p_project; oldcfg:=coalesce(oldcfg,'{}');
  for s in select * from jsonb_array_elements(p_stages) loop
    if jsonb_typeof(s) is distinct from 'object' or length(trim(coalesce(s->>'name',''))) not between 1 and 120 or length(coalesce(s->>'id','')) not between 1 and 80 then raise exception 'invalid stage'; end if;
    if jsonb_typeof(coalesce(s->'roles','[]'))<>'array' or jsonb_typeof(coalesce(s->'users','[]'))<>'array' then raise exception 'invalid stage assignees'; end if;
    for x in select jsonb_array_elements_text(coalesce(s->'roles','[]')) loop if x not in('sysadmin','owner','manager','coordinator','reader','supervisor','auditor','leader') then raise exception 'invalid stage role'; end if; end loop;
    for x in select jsonb_array_elements_text(coalesce(s->'users','[]')) loop if not exists(select 1 from public.nv_staff where user_id::text=x and active) then raise exception 'stage user is not active'; end if; end loop;
    o:=case when s ? 'owner' then s->'owner' else oldcfg->(s->>'id') end;
    if o is not null and jsonb_typeof(o)='object' then
      if coalesce(o->>'src','') not in('path','users','leader','supervisor','approver') then raise exception 'invalid source'; end if;
      if o->>'src'='users' then
        if jsonb_typeof(o->'users')<>'array' or jsonb_array_length(o->'users') not between 1 and 20 then raise exception 'choose 1 to 20 people'; end if;
        for x in select jsonb_array_elements_text(o->'users') loop
          if not (exists(select 1 from public.nv_staff t where t.user_id::text=x and t.active) or exists(select 1 from public.nv_employees e where e.user_id::text=x)) then raise exception 'unknown account'; end if;
        end loop;
        o:=jsonb_build_object('src','users','users',o->'users');
      else o:=jsonb_build_object('src',o->>'src'); end if;
      if o->>'src'<>'path' then cfg:=cfg||jsonb_build_object(s->>'id',o); end if;
    end if;
    -- a stage that follows the path needs a role or a person (plan roles fall back to the path, so the last stage too)
    if jsonb_array_length(coalesce(s->'roles','[]'))+jsonb_array_length(coalesce(s->'users','[]'))=0 and (o is null or o->>'src' in('path','leader','supervisor','approver')) then
      raise exception 'stage requires an owner: %', s->>'name'; end if;
    clean:=clean||jsonb_build_object('id',s->>'id','name',trim(s->>'name'),'roles',coalesce(s->'roles','[]'),'users',coalesce(s->'users','[]'));
  end loop;
  update public.nv_approval_paths set active=false where active and project_id=p_project;
  insert into public.nv_approval_paths(name,stages,requirements,active,created_by,project_id)
    values('مسار المشروع '||v_code,clean,coalesce(base.requirements,'{}'),true,auth.uid(),p_project) returning * into p;
  insert into public.nv_project_approval(project_id,stages) values(p_project,cfg)
    on conflict(project_id) do update set stages=excluded.stages,revision=nv_project_approval.revision+1,updated_at=now(),updated_by=auth.uid();
  moved:=public.nv_appr_migrate(p_project,p.id,false,p_reason);
  insert into public.nv_project_approval_log(actor,project_id,action,before_data,after_data,reason)
    values(auth.uid(),p_project,'path',(select jsonb_agg(v->>'name') from jsonb_array_elements(base.stages) v),(select jsonb_agg(v->>'name') from jsonb_array_elements(clean) v),trim(p_reason));
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PROJECT_PATH',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',moved));
  return jsonb_build_object('path_id',p.id,'version',p.version,'moved',moved);
end $$;

-- back to the general path: waiting assets start at its first stage unless the same stage id exists there
create or replace function public.nv_project_path_reset(p_project text, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare g uuid; moved int; had public.nv_approval_paths;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  select * into had from public.nv_approval_paths where active and project_id=p_project;
  if had.id is null then return jsonb_build_object('moved',0); end if;
  perform 1 from public.nv_settings where id=1 for update;
  update public.nv_approval_paths set active=false where id=had.id;
  select id into g from public.nv_approval_paths where active and project_id is null;
  moved:=public.nv_appr_migrate(p_project,g,true,p_reason);
  insert into public.nv_project_approval_log(actor,project_id,action,before_data,after_data,reason)
    values(auth.uid(),p_project,'path_reset',(select jsonb_agg(v->>'name') from jsonb_array_elements(had.stages) v),null,trim(p_reason));
  return jsonb_build_object('moved',moved);
end $$;

-- every project's stages in one call (projects page, survey page strip)
create or replace function public.nv_appr_route_summary() returns jsonb language plpgsql stable security definer set search_path=public as $$
declare out jsonb:='{}'; pr record; pid uuid; st jsonb; cfg jsonb; n int; i int; arr jsonb;
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  for pr in select id from public.nv_projects union all select '' loop
    pid:=public.nv_appr_path_of(pr.id); select stages into st from public.nv_approval_paths where id=pid;
    select stages into cfg from public.nv_project_approval where project_id=pr.id; cfg:=coalesce(cfg,'{}');
    n:=jsonb_array_length(coalesce(st,'[]')); arr:='[]';
    for i in 0..n-1 loop arr:=arr||jsonb_build_object('name',st->i->>'name','src',coalesce(cfg->(st->i->>'id')->>'src',case when i=n-1 then 'approver' else 'path' end)); end loop;
    out:=out||jsonb_build_object(pr.id,jsonb_build_object('own',exists(select 1 from public.nv_approval_paths where active and project_id=nullif(pr.id,'')),'stages',arr));
  end loop;
  return out;
end $$;
revoke all on function public.nv_project_path_set(text,jsonb,text,uuid), public.nv_project_path_reset(text,text), public.nv_appr_route_summary() from public,anon;
grant execute on function public.nv_project_path_set(text,jsonb,text,uuid), public.nv_project_path_reset(text,text), public.nv_appr_route_summary() to authenticated;
-- the general path editor leaves project paths alone
create or replace function public.nv_approval_path_save(p_name text,p_stages jsonb,p_requirements jsonb,p_migrate boolean default false,p_reason text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare s jsonb; x text; p public.nv_approval_paths; r public.nv_approval_runs; c record; count_moved int:=0;
begin
 if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501';end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 120 or jsonb_typeof(p_stages) is distinct from 'array' then raise exception 'invalid approval path';end if;
 if jsonb_array_length(p_stages) not between 1 and 8 then raise exception 'approval path needs 1 to 8 stages';end if;
 if jsonb_typeof(p_requirements) is distinct from 'object' or exists(select 1 from jsonb_each(p_requirements) e where e.key not in('photos','serial','review') or jsonb_typeof(e.value)<>'boolean') then raise exception 'invalid approval requirements';end if;
 for s in select * from jsonb_array_elements(p_stages) loop
  if jsonb_typeof(s) is distinct from 'object' or length(trim(coalesce(s->>'name',''))) not between 1 and 120 or length(coalesce(s->>'id','')) not between 1 and 80 then raise exception 'invalid stage';end if;
  if jsonb_typeof(s->'roles') is distinct from 'array' or jsonb_typeof(s->'users') is distinct from 'array' then raise exception 'invalid stage assignees';end if;
  if jsonb_array_length(s->'roles')+jsonb_array_length(s->'users')=0 then raise exception 'stage requires an assignee';end if;
  for x in select jsonb_array_elements_text(s->'roles') loop
   if x not in('sysadmin','owner','manager','coordinator','reader') then raise exception 'invalid stage role';end if;
  end loop;
  for x in select jsonb_array_elements_text(s->'users') loop
   if not exists(select 1 from public.nv_staff where user_id::text=x and active) then raise exception 'stage user is not active';end if;
  end loop;
  if not exists(select 1 from public.nv_staff u where u.active and
   (u.role='sysadmin' or coalesce((u.perms->>'review')::boolean,public.nv_title_perm(u.role,'review'))) and
   ((s->'roles') ? u.role or (s->'users') ? u.user_id::text)) then raise exception 'stage has no active reviewer';end if;
 end loop;
 if (select count(distinct value->>'id') from jsonb_array_elements(p_stages))<>jsonb_array_length(p_stages) then raise exception 'duplicate stage identifiers';end if;
 if p_migrate and length(trim(coalesce(p_reason,''))) not between 1 and 2000 then raise exception 'reason required for rerouting existing inventory';end if;
 -- Every path editor locks the same row. Existing asset runs retain immutable path versions.
 perform 1 from public.nv_settings where id=1 for update;
 update public.nv_approval_paths set active=false where active and project_id is null;
 insert into public.nv_approval_paths(name,stages,requirements,active,created_by)
 values(trim(p_name),p_stages,p_requirements,true,auth.uid()) returning * into p;
 if p_migrate then
  -- Use the same asset -> run lock order as edit and decision operations.
  for c in select a.id from public.nv_collections a join public.nv_approval_runs w on w.asset_id=a.id join public.nv_approval_paths q on q.id=w.path_id where w.status<>'approved' and q.project_id is null order by a.id loop
   perform 1 from public.nv_collections where id=c.id for update;
   select * into r from public.nv_approval_runs where asset_id=c.id for update;
   if r.asset_id is not null and r.status<>'approved' then
    update public.nv_approval_runs set path_id=p.id,stage_index=0,status='pending',last_note=trim(p_reason),revision=revision+1,updated_at=now() where asset_id=c.id returning * into r;
    insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
    values(r.asset_id,auth.uid(),coalesce((select email from public.nv_staff where user_id=auth.uid()),'admin'),'rerouted',p.id,0,trim(p_reason),r.revision);
    count_moved:=count_moved+1;
   end if;
  end loop;
 end if;
 insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PATH_CREATED',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',count_moved));
 return to_jsonb(p)||jsonb_build_object('migrated',count_moved);
end $$;
-- a new asset starts on its project's path
create or replace function public.nv_approval_track() returns trigger
language plpgsql security definer set search_path=public as $$
declare r public.nv_approval_runs; pid uuid; ignored text[]:=array['updated_at','review_status','review_note','reviewed_at','reviewed_by',
 'label_photo','label_at','label_by','label_check','label_printed_at','no','project_id'];
begin
 if new.submitted_at is null or new.type_id is null then
  if tg_op='UPDATE' and exists(select 1 from public.nv_approval_runs where asset_id=new.id) then
   raise exception 'submitted inventory cannot be reverted to a draft; return it for correction';
  end if;
  return null;
 end if;
 select * into r from public.nv_approval_runs where asset_id=new.id for update;
 if r.asset_id is null then
  pid:=public.nv_appr_path_of(coalesce(new.project_id,(select s.project_id from public.nv_schools s where s.id=new.school_id),''));
  insert into public.nv_approval_runs(asset_id,path_id) values(new.id,pid) returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'submitted',pid,0,r.revision);
 elsif tg_op='UPDATE' and ((to_jsonb(old)-ignored) is distinct from (to_jsonb(new)-ignored) or (old.review_status='ok' and new.review_status is distinct from 'ok' and exists(select 1 from public.nv_approval_paths where id=r.path_id and coalesce((requirements->>'review')::boolean,false)))) then
  update public.nv_approval_runs set status='pending',stage_index=0,revision=revision+1,last_note='',updated_at=now() where asset_id=new.id returning * into r;
  insert into public.nv_approval_events(asset_id,actor,actor_label,action,path_id,stage_index,note,revision)
   values(new.id,auth.uid(),coalesce(public.nv_my_role(),'field'),'data_changed',r.path_id,0,'تغيرت بيانات الأصل؛ أعيد الاعتماد من المرحلة الأولى',r.revision);
 end if;
 return null;
end $$;
create or replace function public.nv_appr_route_get(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); p public.nv_approval_paths; cfg public.nv_project_approval; out jsonb:='[]'; st jsonb; i int:=0; n int; s jsonb; src text;
  pend int; nofb int; nb int;
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  select * into p from public.nv_approval_paths where id=public.nv_appr_path_of(pr);
  select * into cfg from public.nv_project_approval where project_id=pr;
  if p.id is null then return jsonb_build_object('stages','[]'::jsonb); end if;
  n:=jsonb_array_length(p.stages);
  select count(*) into nb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) or exists(select 1 from public.nv_project_buildings l where l.school_id=b.id and l.project_id=nullif(pr,''));
  for st in select * from jsonb_array_elements(p.stages) loop
    s:=coalesce(cfg.stages->(st->>'id'),'{}');
    src:=coalesce(s->>'src',case when i=n-1 then 'approver' else 'path' end);
    select count(*) into pend from public.nv_approval_runs r join public.nv_collections c on c.id=r.asset_id
      where r.status='pending' and r.path_id=p.id and r.stage_index=i and coalesce(c.project_id,(select project_id from public.nv_schools where id=c.school_id),'')=pr;
    nofb:=null;
    if src in('leader','supervisor','approver') then
      select count(*) into nofb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) and not exists(select 1 from public.nv_survey_plan q
        where q.school_id=b.id and coalesce(q.project_id,'')=pr and case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end is not null);
    end if;
    out:=out||jsonb_build_object('idx',i,'id',st->>'id','name',st->>'name','roles',coalesce(st->'roles','[]'),'path_users',coalesce(st->'users','[]'),
      'src',src,'set',coalesce(cfg.stages ? (st->>'id'),false),'users',coalesce(s->'users','[]'),'pending',pend,'missing',nofb,
      'people',case when src in('leader','supervisor','approver') then coalesce((select jsonb_agg(distinct x.u) from (select case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end u
        from public.nv_survey_plan q where coalesce(q.project_id,'')=pr) x where x.u is not null),'[]') else '[]' end);
    i:=i+1;
  end loop;
  return jsonb_build_object('own',p.project_id is not null,'path',jsonb_build_object('id',p.id,'name',p.name,'version',p.version),'stages',out,'buildings',nb,
    'revision',coalesce(cfg.revision,0),'can',public.nv_perm('settings'),'general',(select jsonb_build_object('id',g.id,'name',g.name,'stages',g.stages) from public.nv_approval_paths g where g.active and g.project_id is null),
    'log',coalesce((select jsonb_agg(x) from (select l.at,l.stage_id,l.action,l.before_data,l.after_data,l.reason,coalesce((select s2.name from public.nv_staff s2 where s2.user_id=l.actor),'') actor
      from public.nv_project_approval_log l where l.project_id=pr order by l.id desc limit 50) x),'[]'));
end $$;
create or replace function public.nv_appr_route_set(p_project text, p_stage text, p_set jsonb, p_revision int, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); cfg public.nv_project_approval; src text; u text; before jsonb;
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if pr<>'' and not exists(select 1 from public.nv_projects where id=pr) then raise exception 'project not found'; end if;
  if not exists(select 1 from public.nv_approval_paths p, jsonb_array_elements(p.stages) s where p.id=public.nv_appr_path_of(pr) and s->>'id'=p_stage) then raise exception 'stage not found'; end if;
  if p_set is not null then
    src:=p_set->>'src';
    if src is null or src not in('path','users','leader','supervisor','approver') then raise exception 'invalid source'; end if;
    if src='users' then
      if jsonb_typeof(p_set->'users')<>'array' or jsonb_array_length(p_set->'users')=0 or jsonb_array_length(p_set->'users')>20 then raise exception 'choose 1 to 20 people'; end if;
      for u in select jsonb_array_elements_text(p_set->'users') loop
        if not (exists(select 1 from public.nv_staff s where s.user_id::text=u and s.active) or exists(select 1 from public.nv_employees e where e.user_id::text=u)) then raise exception 'unknown account'; end if;
      end loop;
      p_set:=jsonb_build_object('src','users','users',p_set->'users');
    else p_set:=jsonb_build_object('src',src); end if;
  end if;
  insert into public.nv_project_approval(project_id) values(pr) on conflict do nothing;
  select * into cfg from public.nv_project_approval where project_id=pr for update;
  if p_revision is not null and p_revision<>0 and cfg.revision<>p_revision then raise exception 'APPROVAL_CONFLICT: reload the latest route'; end if;
  before:=cfg.stages->p_stage;
  update public.nv_project_approval set stages=case when p_set is null then stages-p_stage else jsonb_set(stages,array[p_stage],p_set) end,
    revision=revision+1,updated_at=now(),updated_by=auth.uid() where project_id=pr returning * into cfg;
  insert into public.nv_project_approval_log(actor,project_id,stage_id,action,before_data,after_data,reason) values(auth.uid(),pr,p_stage,case when p_set is null then 'reset' else 'set' end,before,p_set,trim(p_reason));
  return jsonb_build_object('revision',cfg.revision);
end $$;
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','076','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf')),
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok')),
    jsonb_build_object('m','073','name','المشاريع من المنصة وكود المالك','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='agreement')),
    jsonb_build_object('m','074','name','خطة الحصر وفرق المباني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_survey_plan')),
    jsonb_build_object('m','075','name','مسار الاعتماد لكل مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_approval')),
    jsonb_build_object('m','076','name','مراحل اعتماد خاصة بكل مشروع','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_approval_paths' and column_name='project_id'))));
end $$;
notify pgrst, 'reload schema';
commit;
-- NV102 — a building may have its own person for an approval block (stage). Run in EVERY client database after 076. Idempotent.
--  nv_building_approval (project × building × stage id → accounts) wins over the project's rule for that building only.
begin;
create table if not exists public.nv_building_approval(project_id text not null default '', school_id text not null references public.nv_schools(id) on delete cascade,
  stage_id text not null, users uuid[] not null check(cardinality(users) between 1 and 20), updated_at timestamptz not null default now(), updated_by uuid,
  primary key(project_id,school_id,stage_id));
alter table public.nv_building_approval enable row level security;
revoke all on public.nv_building_approval from public,anon,authenticated;

-- set / clear the person of one block for one building (perm edit, like the survey plan). p_users empty or null = back to the project rule
create or replace function public.nv_bld_appr_set(p_project text, p_school text, p_stage text, p_users uuid[], p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); u uuid; before uuid[];
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if not exists(select 1 from public.nv_schools where id=p_school) or not public.nv_sch_in(p_school) then raise exception 'building not found'; end if;
  if not exists(select 1 from public.nv_approval_paths p, jsonb_array_elements(p.stages) s where p.id=public.nv_appr_path_of(pr) and s->>'id'=p_stage) then raise exception 'stage not found'; end if;
  if cardinality(coalesce(p_users,'{}'))>20 then raise exception 'choose 1 to 20 people'; end if;
  foreach u in array coalesce(p_users,'{}') loop
    if not (exists(select 1 from public.nv_staff t where t.user_id=u and t.active) or exists(select 1 from public.nv_employees e where e.user_id=u)) then raise exception 'unknown account'; end if;
  end loop;
  select users into before from public.nv_building_approval where project_id=pr and school_id=p_school and stage_id=p_stage;
  if cardinality(coalesce(p_users,'{}'))=0 then delete from public.nv_building_approval where project_id=pr and school_id=p_school and stage_id=p_stage;
  else insert into public.nv_building_approval(project_id,school_id,stage_id,users,updated_by) values(pr,p_school,p_stage,p_users,auth.uid())
    on conflict(project_id,school_id,stage_id) do update set users=excluded.users,updated_at=now(),updated_by=auth.uid(); end if;
  insert into public.nv_project_approval_log(actor,project_id,stage_id,action,before_data,after_data,reason)
    values(auth.uid(),pr,p_stage,'building',jsonb_build_object('school',p_school,'users',to_jsonb(before)),jsonb_build_object('school',p_school,'users',to_jsonb(nullif(p_users,'{}'))),trim(p_reason));
  return jsonb_build_object('ok',true);
end $$;
create or replace function public.nv_bld_appr_list(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('school',b.school_id,'stage',b.stage_id,'users',to_jsonb(b.users))) from public.nv_building_approval b
    where b.project_id=coalesce(p_project,'') and public.nv_sch_in(b.school_id)),'[]');
end $$;
revoke all on function public.nv_bld_appr_set(text,text,text,uuid[],text), public.nv_bld_appr_list(text) from public,anon;
grant execute on function public.nv_bld_appr_set(text,text,text,uuid[],text), public.nv_bld_appr_list(text) to authenticated;

create or replace function public.nv_appr_owner(p_asset text, p_stages jsonb, p_idx int) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare pr text; st jsonb:=p_stages->p_idx; cfg jsonb; src text; u uuid; sch text; L jsonb; bu uuid[];
begin
  if st is null then return jsonb_build_object('src','path','users','[]'::jsonb); end if;
  pr:=coalesce(public.nv_appr_project(p_asset),'');
  select stages->(st->>'id') into cfg from public.nv_project_approval where project_id=pr;
  select b.users into bu from public.nv_building_approval b join public.nv_collections c on c.school_id=b.school_id where c.id=p_asset and b.project_id=pr and b.stage_id=st->>'id';
  if bu is not null then return jsonb_build_object('src','building','users',to_jsonb(bu)); end if;
  src:=coalesce(cfg->>'src',case when p_idx=jsonb_array_length(p_stages)-1 then 'approver' else 'path' end);
  if src='users' then
    L:=coalesce(cfg->'users','[]');
    if jsonb_array_length(L)>0 then return jsonb_build_object('src','users','users',L); end if;
    return jsonb_build_object('src','path','users','[]'::jsonb,'fallback',true,'want','users');
  end if;
  if src in('leader','supervisor','approver') then
    select school_id into sch from public.nv_collections where id=p_asset;
    select case src when 'leader' then p.leader_id when 'supervisor' then p.supervisor_id else p.approver_id end into u
      from public.nv_survey_plan p where p.school_id=sch and coalesce(p.project_id,'')=pr;
    if u is not null then return jsonb_build_object('src',src,'users',jsonb_build_array(u)); end if;
    return jsonb_build_object('src','path','users','[]'::jsonb,'fallback',true,'want',src);
  end if;
  return jsonb_build_object('src','path','users','[]'::jsonb);
end $$;
create or replace function public.nv_appr_routes() returns jsonb language plpgsql stable security definer set search_path=public as $$
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_member()) then raise exception 'not allowed' using errcode='42501'; end if;
  return jsonb_build_object('cfg',coalesce((select jsonb_object_agg(project_id,stages) from public.nv_project_approval),'{}'),
    'plan',coalesce((select jsonb_agg(jsonb_build_object('p',coalesce(project_id,''),'s',school_id,'leader',leader_id,'supervisor',supervisor_id,'approver',approver_id)) from public.nv_survey_plan),'[]'),
    'bld',coalesce((select jsonb_agg(jsonb_build_object('p',project_id,'s',school_id,'st',stage_id,'users',to_jsonb(users))) from public.nv_building_approval),'[]'),
    'names',coalesce((select jsonb_object_agg(id,name) from (select s.user_id::text id,s.name from public.nv_staff s union select e.user_id::text,e.name from public.nv_employees e where e.user_id is not null) x),'{}'));
end $$;
create or replace function public.nv_appr_route_get(p_project text) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare pr text:=coalesce(p_project,''); p public.nv_approval_paths; cfg public.nv_project_approval; out jsonb:='[]'; st jsonb; i int:=0; n int; s jsonb; src text;
  pend int; nofb int; nb int;
begin
  if not (public.nv_can_read() or public.nv_perm('review') or public.nv_perm('edit')) then raise exception 'not allowed' using errcode='42501'; end if;
  select * into p from public.nv_approval_paths where id=public.nv_appr_path_of(pr);
  select * into cfg from public.nv_project_approval where project_id=pr;
  if p.id is null then return jsonb_build_object('stages','[]'::jsonb); end if;
  n:=jsonb_array_length(p.stages);
  select count(*) into nb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) or exists(select 1 from public.nv_project_buildings l where l.school_id=b.id and l.project_id=nullif(pr,''));
  for st in select * from jsonb_array_elements(p.stages) loop
    s:=coalesce(cfg.stages->(st->>'id'),'{}');
    src:=coalesce(s->>'src',case when i=n-1 then 'approver' else 'path' end);
    select count(*) into pend from public.nv_approval_runs r join public.nv_collections c on c.id=r.asset_id
      where r.status='pending' and r.path_id=p.id and r.stage_index=i and coalesce(c.project_id,(select project_id from public.nv_schools where id=c.school_id),'')=pr;
    nofb:=null;
    if src in('leader','supervisor','approver') then
      select count(*) into nofb from public.nv_schools b where (b.project_id is not distinct from nullif(pr,'')) and not exists(select 1 from public.nv_survey_plan q
        where q.school_id=b.id and coalesce(q.project_id,'')=pr and case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end is not null);
    end if;
    out:=out||jsonb_build_object('idx',i,'id',st->>'id','name',st->>'name','roles',coalesce(st->'roles','[]'),'path_users',coalesce(st->'users','[]'),
      'src',src,'set',coalesce(cfg.stages ? (st->>'id'),false),'users',coalesce(s->'users','[]'),'pending',pend,'missing',nofb,'bld',(select count(*) from public.nv_building_approval b where b.project_id=pr and b.stage_id=st->>'id'),
      'people',case when src in('leader','supervisor','approver') then coalesce((select jsonb_agg(distinct x.u) from (select case src when 'leader' then q.leader_id when 'supervisor' then q.supervisor_id else q.approver_id end u
        from public.nv_survey_plan q where coalesce(q.project_id,'')=pr) x where x.u is not null),'[]') else '[]' end);
    i:=i+1;
  end loop;
  return jsonb_build_object('own',p.project_id is not null,'path',jsonb_build_object('id',p.id,'name',p.name,'version',p.version),'stages',out,'buildings',nb,
    'revision',coalesce(cfg.revision,0),'can',public.nv_perm('settings'),'general',(select jsonb_build_object('id',g.id,'name',g.name,'stages',g.stages) from public.nv_approval_paths g where g.active and g.project_id is null),
    'log',coalesce((select jsonb_agg(x) from (select l.at,l.stage_id,l.action,l.before_data,l.after_data,l.reason,coalesce((select s2.name from public.nv_staff s2 where s2.user_id=l.actor),'') actor
      from public.nv_project_approval_log l where l.project_id=pr order by l.id desc limit 50) x),'[]'));
end $$;
-- a project leaving the general path: waiting assets whose stage is not in the new blocks start at the first block (not the last)
create or replace function public.nv_project_path_set(p_project text, p_stages jsonb, p_reason text, p_base uuid default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare cur uuid; base public.nv_approval_paths; p public.nv_approval_paths; s jsonb; x text; o jsonb; cfg jsonb:='{}'; oldcfg jsonb; moved int; v_code text; clean jsonb:='[]';
begin
  if not public.nv_perm('settings') then raise exception 'not allowed' using errcode='42501'; end if;
  if coalesce(p_project,'')='' then raise exception 'choose a project'; end if;
  select pj.code into v_code from public.nv_projects pj where pj.id=p_project; if v_code is null then raise exception 'project not found'; end if;
  if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
  if jsonb_typeof(p_stages) is distinct from 'array' or jsonb_array_length(p_stages) not between 1 and 8 then raise exception 'approval path needs 1 to 8 stages'; end if;
  if (select count(distinct value->>'id') from jsonb_array_elements(p_stages))<>jsonb_array_length(p_stages) then raise exception 'duplicate stage identifiers'; end if;
  perform 1 from public.nv_settings where id=1 for update;
  cur:=public.nv_appr_path_of(p_project);
  if p_base is not null and p_base<>cur then raise exception 'APPROVAL_CONFLICT: reload the latest route'; end if;
  select * into base from public.nv_approval_paths where id=cur;
  select stages into oldcfg from public.nv_project_approval where project_id=p_project; oldcfg:=coalesce(oldcfg,'{}');
  for s in select * from jsonb_array_elements(p_stages) loop
    if jsonb_typeof(s) is distinct from 'object' or length(trim(coalesce(s->>'name',''))) not between 1 and 120 or length(coalesce(s->>'id','')) not between 1 and 80 then raise exception 'invalid stage'; end if;
    if jsonb_typeof(coalesce(s->'roles','[]'))<>'array' or jsonb_typeof(coalesce(s->'users','[]'))<>'array' then raise exception 'invalid stage assignees'; end if;
    for x in select jsonb_array_elements_text(coalesce(s->'roles','[]')) loop if x not in('sysadmin','owner','manager','coordinator','reader','supervisor','auditor','leader') then raise exception 'invalid stage role'; end if; end loop;
    for x in select jsonb_array_elements_text(coalesce(s->'users','[]')) loop if not exists(select 1 from public.nv_staff where user_id::text=x and active) then raise exception 'stage user is not active'; end if; end loop;
    o:=case when s ? 'owner' then s->'owner' else oldcfg->(s->>'id') end;
    if o is not null and jsonb_typeof(o)='object' then
      if coalesce(o->>'src','') not in('path','users','leader','supervisor','approver') then raise exception 'invalid source'; end if;
      if o->>'src'='users' then
        if jsonb_typeof(o->'users')<>'array' or jsonb_array_length(o->'users') not between 1 and 20 then raise exception 'choose 1 to 20 people'; end if;
        for x in select jsonb_array_elements_text(o->'users') loop
          if not (exists(select 1 from public.nv_staff t where t.user_id::text=x and t.active) or exists(select 1 from public.nv_employees e where e.user_id::text=x)) then raise exception 'unknown account'; end if;
        end loop;
        o:=jsonb_build_object('src','users','users',o->'users');
      else o:=jsonb_build_object('src',o->>'src'); end if;
      if o->>'src'<>'path' then cfg:=cfg||jsonb_build_object(s->>'id',o); end if;
    end if;
    -- a stage that follows the path needs a role or a person (plan roles fall back to the path, so the last stage too)
    if jsonb_array_length(coalesce(s->'roles','[]'))+jsonb_array_length(coalesce(s->'users','[]'))=0 and (o is null or o->>'src' in('path','leader','supervisor','approver')) then
      raise exception 'stage requires an owner: %', s->>'name'; end if;
    clean:=clean||jsonb_build_object('id',s->>'id','name',trim(s->>'name'),'roles',coalesce(s->'roles','[]'),'users',coalesce(s->'users','[]'));
  end loop;
  update public.nv_approval_paths set active=false where active and project_id=p_project;
  insert into public.nv_approval_paths(name,stages,requirements,active,created_by,project_id)
    values('مسار المشروع '||v_code,clean,coalesce(base.requirements,'{}'),true,auth.uid(),p_project) returning * into p;
  insert into public.nv_project_approval(project_id,stages) values(p_project,cfg)
    on conflict(project_id) do update set stages=excluded.stages,revision=nv_project_approval.revision+1,updated_at=now(),updated_by=auth.uid();
  moved:=public.nv_appr_migrate(p_project,p.id,base.project_id is null,p_reason);  -- from the general path: no matching stage → first block
  insert into public.nv_project_approval_log(actor,project_id,action,before_data,after_data,reason)
    values(auth.uid(),p_project,'path',(select jsonb_agg(v->>'name') from jsonb_array_elements(base.stages) v),(select jsonb_agg(v->>'name') from jsonb_array_elements(clean) v),trim(p_reason));
  insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_approval_paths','PROJECT_PATH',p.id::text,to_jsonb(p)||jsonb_build_object('migrated',moved));
  return jsonb_build_object('path_id',p.id,'version',p.version,'moved',moved);
end $$;
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','077','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support')),
    jsonb_build_object('m','071','name','حالة الخصائص وحقول الحصر الإضافية','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='xf')),
    jsonb_build_object('m','072','name','اتفاق المشروع مع المالك','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_tpl_ok')),
    jsonb_build_object('m','073','name','المشاريع من المنصة وكود المالك','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='agreement')),
    jsonb_build_object('m','074','name','خطة الحصر وفرق المباني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_survey_plan')),
    jsonb_build_object('m','075','name','مسار الاعتماد لكل مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_approval')),
    jsonb_build_object('m','076','name','مراحل اعتماد خاصة بكل مشروع','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_approval_paths' and column_name='project_id')),
    jsonb_build_object('m','077','name','مسؤول خاص لكل مبنى في مراحل الاعتماد','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_building_approval'))));
end $$;
notify pgrst, 'reload schema';
commit;

-- NV102 — the service role (the client project's secret key, used by client-manager and the Edge Functions) gets every table,
--  sequence and function of the public schema. Newer Supabase projects no longer give it these by default, so provisioning failed with
--  «permission denied for table nv_staff» / «function nv_public_settings». Safe to run again; it never touches anon / authenticated.
do $g$
declare r record;
begin
  execute 'grant usage on schema public to service_role';
  execute 'grant all on all tables in schema public to service_role';
  execute 'grant all on all sequences in schema public to service_role';
  for r in select p.oid::regprocedure as f from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prokind in ('f','p') loop
    execute format('grant execute on function %s to service_role', r.f);
  end loop;
  execute 'alter default privileges in schema public grant all on tables to service_role';
  execute 'alter default privileges in schema public grant all on sequences to service_role';
  execute 'alter default privileges in schema public grant execute on functions to service_role';
exception when undefined_object then null;   -- a database without the service_role role (plain PostgreSQL)
end $g$;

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
-- NV115 (migration 084): permissions per person set from «المستخدمون» by whoever manages the users (perm users),
-- not only by the system Admin. The title's permissions stay the default; a person's own perms override them.
-- Rules (system Admin exempt): never yourself, never a system Admin, an owner only by an owner, you can give only a
-- permission you have yourself (removing is always allowed), a client representative reads only, «العرض» stays on.
create or replace function public.nv_staff_perms(p_user uuid, p_perms jsonb) returns void language plpgsql security definer set search_path = public as $$
declare t public.nv_staff; k text; v jsonb; sys boolean := public.nv_is_sys();
begin
  if not (sys or public.nv_perm('users')) then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into t from public.nv_staff where user_id = p_user;
  if not found or t.role = 'sysadmin' then raise exception 'user not found'; end if;
  if p_perms is not null then
    if jsonb_typeof(p_perms) <> 'object' then raise exception 'invalid permissions'; end if;
    for k, v in select * from jsonb_each(p_perms) loop
      if k <> all(public.nv_staff_keys()) or jsonb_typeof(v) <> 'boolean' then raise exception 'invalid permission: %', k; end if;
      if not sys then
        if v = 'true' and not public.nv_perm(k) then raise exception 'cannot give a permission you do not have: %', k; end if;
        if k = 'view' and v = 'false' then raise exception 'view is required'; end if;
      end if;
      if public.nv_rep_role(t.role) and v = 'true' and k not in ('view','export') then raise exception 'a representative reads only'; end if;
    end loop;
    if p_perms = '{}'::jsonb then p_perms := null; end if;
  end if;
  if not sys then
    if p_user = auth.uid() then raise exception 'cannot change your own permissions'; end if;
    if t.role in ('owner','admin') and not public.nv_is_owner() then raise exception 'only an owner changes an owner'; end if;
  end if;
  update public.nv_staff set perms = p_perms where user_id = p_user;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_staff', 'PERMS', p_user::text, jsonb_build_object('perms', p_perms));
end $$;
create or replace function public.nv_emp_perms(p_emp text, p_perms jsonb) returns void language plpgsql security definer set search_path = public as $$
declare k text; v jsonb;
begin
  if not (public.nv_is_sys() or public.nv_perm('users')) then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_perms is not null then
    if jsonb_typeof(p_perms) <> 'object' then raise exception 'invalid permissions'; end if;
    for k, v in select * from jsonb_each(p_perms) loop
      if k not in ('collect','edit_sent','finish','gallery','extra') or jsonb_typeof(v) <> 'boolean' then raise exception 'invalid permission: %', k; end if;
    end loop;
    if p_perms = '{}'::jsonb then p_perms := null; end if;
  end if;
  update public.nv_employees set perms = p_perms where id = p_emp; if not found then raise exception 'employee not found'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_employees', 'PERMS', p_emp, jsonb_build_object('perms', p_perms));
end $$;
revoke all on function public.nv_staff_perms(uuid, jsonb), public.nv_emp_perms(text, jsonb) from public, anon;
grant execute on function public.nv_staff_perms(uuid, jsonb), public.nv_emp_perms(text, jsonb) to authenticated;

-- NV118 (migration 085, EVERY client database): a client rejection (or approval) reaches the people of that building / project.
-- The push names the building / project and opens it; a rejection also goes by e-mail (solvix-mail kind 'signoff', once).
alter table public.nv_signoffs add column if not exists mailed_at timestamptz;

-- who and what a sign-off is about: name, page, and the accounts of its survey plan (team leader, supervisor, approver)
create or replace function public.nv_signoff_target(p_kind text, p_ref text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare nm text; ppl uuid[] := '{}';
begin
  if p_kind = 'building' then
    select coalesce(nullif(name,''), ident, p_ref) into nm from public.nv_schools where id = p_ref;
    if to_regclass('public.nv_survey_plan') is not null then
      execute 'select coalesce(array_agg(distinct u), ''{}'') from public.nv_survey_plan p, unnest(array[p.leader_id, p.supervisor_id, p.approver_id]) u where p.school_id = $1 and u is not null'
        into ppl using p_ref;
    end if;
    return jsonb_build_object('name', coalesce(nm, p_ref), 'url', '#admin/collections/building/' || p_ref, 'people', to_jsonb(ppl), 'kind', 'المبنى');
  end if;
  select coalesce(nullif(name,''), code, p_ref) into nm from public.nv_projects where id = p_ref;
  if to_regclass('public.nv_survey_plan') is not null then
    execute 'select coalesce(array_agg(distinct u), ''{}'') from public.nv_survey_plan p, unnest(array[p.supervisor_id, p.approver_id]) u where p.project_id = $1 and u is not null'
      into ppl using p_ref;
  end if;
  return jsonb_build_object('name', coalesce(nm, p_ref), 'url', '#admin/projects', 'people', to_jsonb(ppl), 'kind', 'المشروع');
exception when others then return jsonb_build_object('name', p_ref, 'url', '#admin/portal', 'people', '[]'::jsonb, 'kind', '');
end $$;
revoke all on function public.nv_signoff_target(text, text) from public, anon, authenticated;

-- the push: the management + the people of that building / project, with the name, opening that page
do $do$ begin
  if to_regprocedure('public.nv_push_add_many(uuid[],text,text,text,text,text)') is not null then
    create or replace function public.nv_push_sign_trg() returns trigger language plpgsql security definer set search_path = public as $f$
    declare t jsonb := public.nv_signoff_target(new.kind, new.ref); u uuid[];
    begin
      select coalesce(array_agg(distinct x), '{}') into u from (
        select unnest(public.nv_push_roles(array['sysadmin', 'owner', 'manager'])) x
        union select (jsonb_array_elements_text(t->'people'))::uuid) q;
      perform public.nv_push_add_many(u, 'signoff',
        case when new.decision = 'approved' then '🖊️ اعتمد العميل ' else '⛔ رفض العميل ' end || coalesce(t->>'kind', '') || ': ' || coalesce(t->>'name', new.ref),
        coalesce(new.by_name, '') || coalesce(' — ' || nullif(new.note, ''), ''), coalesce(t->>'url', '#admin/portal'), 'signoff-' || new.ref);
      return null;
    exception when others then return null; end $f$;
  end if;
end $do$;

-- the e-mail of a rejection (service role, called by solvix-mail): once, within 30 minutes
create or replace function public.nv_signoff_mail_claim(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.nv_signoffs; t jsonb; d jsonb; rc jsonb;
begin
  update public.nv_signoffs set mailed_at = now() where id = p_id and mailed_at is null and decision = 'rejected' and at > now() - interval '30 minutes' returning * into r;
  if r.id is null then return null; end if;
  t := public.nv_signoff_target(r.kind, r.ref);
  select data into d from public.nv_settings where id = 1;
  select coalesce(jsonb_agg(distinct x), '[]'::jsonb) into rc from (
    select lower(s.email) x from public.nv_staff s where s.active and s.role in ('sysadmin','owner','admin','manager') and coalesce(s.email,'') <> ''
    union select lower(s.email) from public.nv_staff s where s.active and coalesce(s.email,'') <> '' and s.user_id::text in (select jsonb_array_elements_text(t->'people'))
    union select lower(e.email) from public.nv_employees e where coalesce(e.email,'') <> '' and e.user_id::text in (select jsonb_array_elements_text(t->'people'))) q;
  return to_jsonb(r) || jsonb_build_object('target', t, 'to', rc, 'app', coalesce(nullif(d->>'app_name',''), 'Solvix'));
end $$;
revoke all on function public.nv_signoff_mail_claim(uuid) from public, anon, authenticated;
do $g$ begin execute 'grant execute on function public.nv_signoff_mail_claim(uuid) to service_role'; exception when undefined_object then null; end $g$;

-- NV120 — monthly usage history per client (PROVIDER / site project; harmless in a client database: it does nothing there).
-- Each time client-manager refreshes nv_clients.usage, the month's row is kept (the latest snapshot of that month wins),
-- so the owner page can draw usage month by month. Only counts are stored (the same snapshot as nv_clients.usage).
do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;

create table if not exists public.nv_client_usage_hist(
  client_id uuid not null references public.nv_clients(id) on delete cascade,
  month date not null,
  usage jsonb not null,
  at timestamptz not null default now(),
  primary key (client_id, month));
alter table public.nv_client_usage_hist enable row level security;
revoke all on public.nv_client_usage_hist from public, anon, authenticated;

create or replace function public.nv_usage_hist_trg() returns trigger language plpgsql security definer set search_path = public as $f$
begin
  if new.usage is null or (tg_op = 'UPDATE' and new.usage is not distinct from old.usage) then return new; end if;
  begin
    insert into public.nv_client_usage_hist(client_id, month, usage, at)
    values (new.id, date_trunc('month', coalesce(new.usage_at, now()) at time zone 'Asia/Riyadh')::date, new.usage, coalesce(new.usage_at, now()))
    on conflict (client_id, month) do update set usage = excluded.usage, at = excluded.at
      where public.nv_client_usage_hist.at <= excluded.at;
  exception when others then null; end;
  return new;
end $f$;
drop trigger if exists nv_usage_hist_t on public.nv_clients;
create trigger nv_usage_hist_t after insert or update of usage on public.nv_clients for each row execute function public.nv_usage_hist_trg();

-- keep what is already there
insert into public.nv_client_usage_hist(client_id, month, usage, at)
select id, date_trunc('month', coalesce(usage_at, now()) at time zone 'Asia/Riyadh')::date, usage, coalesce(usage_at, now())
from public.nv_clients where usage is not null
on conflict (client_id, month) do nothing;
end $m$;

-- months of one client (or every client the caller may see when p_client is null), newest first
create or replace function public.nv_client_usage_hist(p_client uuid default null, p_months int default 12) returns jsonb
language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_client_usage_hist') is null then return '[]'::jsonb; end if;
  if not coalesce(public.nv_plat('clients', false), false) then raise exception 'not allowed'; end if;
  if p_client is not null and not coalesce(public.nv_plat_cl(p_client), false) then raise exception 'not allowed'; end if;
  execute $q$
    select coalesce(jsonb_agg(jsonb_build_object('client_id', h.client_id, 'month', to_char(h.month, 'YYYY-MM'), 'at', h.at,
      'schools', h.usage->'schools', 'schools_done', h.usage->'schools_done', 'assets', h.usage->'assets', 'assets_30', h.usage->'assets_30',
      'field', h.usage->'field', 'staff', h.usage->'staff', 'projects', h.usage->'projects', 'active_7', h.usage->'active_7')
      order by h.client_id, h.month desc), '[]'::jsonb)
    from public.nv_client_usage_hist h
    where ($1 is null or h.client_id = $1) and public.nv_plat_cl(h.client_id)
      and h.month >= (date_trunc('month', now() at time zone 'Asia/Riyadh') - make_interval(months => greatest(1, least(coalesce($2, 12), 36)) - 1))::date $q$
  into r using p_client, p_months;
  return r;
end $f$;
revoke all on function public.nv_client_usage_hist(uuid, int) from public, anon;
grant execute on function public.nv_client_usage_hist(uuid, int) to authenticated;

-- NV122 — «خريطة المنصة»: flowcharts of the whole platform, readable and editable ONLY by the platform owner (nv_platform()).
-- PROVIDER / site project only (does nothing in a client database: there is no nv_clients there).
-- The charts live in the database, never inside index.html (the app file is public: anyone can read its text).
-- Every save keeps the previous text as a version; built-in charts are refreshed by a later run of this file only while the owner has not edited them.
do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;

create table if not exists public.nv_plat_maps(
  id text primary key check (id ~ '^[a-z0-9_-]{1,40}$'),
  title text not null check (length(btrim(title)) between 1 and 120),
  grp text not null default 'other' check (length(grp) between 1 and 40),
  ord int not null default 100,
  body text not null check (length(body) between 1 and 60000),
  note text check (note is null or length(note) <= 4000),
  ver int not null default 1,
  builtin boolean not null default false,
  edited boolean not null default false,
  archived boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid,
  updated_name text);
create table if not exists public.nv_plat_map_vers(
  map_id text not null references public.nv_plat_maps(id) on delete cascade,
  ver int not null,
  title text not null,
  body text not null,
  note text,
  at timestamptz not null default now(),
  by_id uuid,
  by_name text,
  primary key (map_id, ver));
alter table public.nv_plat_maps enable row level security;
alter table public.nv_plat_map_vers enable row level security;
revoke all on public.nv_plat_maps from public, anon, authenticated;
revoke all on public.nv_plat_map_vers from public, anon, authenticated;
end $m$;

create or replace function public.nv_pmap_ok() returns void language plpgsql stable security definer set search_path = public as $f$
begin
  if to_regclass('public.nv_plat_maps') is null then raise exception 'platform map not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
end $f$;
revoke all on function public.nv_pmap_ok() from public, anon, authenticated;

-- every chart (archived too) with its text
create or replace function public.nv_pmap_list() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_pmap_ok();
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', id, 'title', title, 'grp', grp, 'ord', ord, 'body', body, 'note', note, 'ver', ver,
      'builtin', builtin, 'edited', edited, 'archived', archived, 'updated_at', updated_at, 'updated_name', updated_name) order by ord, title), '[]'::jsonb)
    from public.nv_plat_maps $q$ into r;
  return r;
end $f$;

-- add (no id) or change a chart; p.base = the version the editor started from (stale → «version conflict»)
create or replace function public.nv_pmap_save(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_id text := nullif(btrim(coalesce(p->>'id', '')), ''); v_t text := btrim(coalesce(p->>'title', '')); v_b text := coalesce(p->>'body', '');
  v_g text := coalesce(nullif(btrim(p->>'grp'), ''), 'other'); v_o int; v_n text := nullif(btrim(coalesce(p->>'note', '')), '');
  v_name text; v_cur record; v_ver int;
begin
  perform public.nv_pmap_ok();
  if length(v_t) < 1 or length(v_t) > 120 then raise exception 'title required'; end if;
  if length(btrim(v_b)) < 1 or length(v_b) > 60000 then raise exception 'chart text required'; end if;
  if v_n is not null and length(v_n) > 4000 then raise exception 'note too long'; end if;
  if length(v_g) > 40 then raise exception 'invalid group'; end if;
  begin v_o := coalesce((p->>'ord')::int, 100); exception when others then v_o := 100; end;
  select coalesce(nullif(name, ''), email) into v_name from public.nv_staff where user_id = auth.uid();
  if v_id is null then
    v_id := 'm' || substr(md5(random()::text || clock_timestamp()::text), 1, 10);
    insert into public.nv_plat_maps(id, title, grp, ord, body, note, ver, edited, updated_by, updated_name)
    values (v_id, v_t, v_g, v_o, v_b, v_n, 1, true, auth.uid(), v_name);
    insert into public.nv_plat_map_vers values (v_id, 1, v_t, v_b, v_n, now(), auth.uid(), v_name);
    return jsonb_build_object('id', v_id, 'ver', 1);
  end if;
  select * into v_cur from public.nv_plat_maps where id = v_id for update;
  if not found then raise exception 'chart not found'; end if;
  if p ? 'base' and (p->>'base')::int <> v_cur.ver then raise exception 'version conflict'; end if;
  if v_cur.title = v_t and v_cur.body = v_b and coalesce(v_cur.note, '') = coalesce(v_n, '') and v_cur.grp = v_g and v_cur.ord = v_o then
    return jsonb_build_object('id', v_id, 'ver', v_cur.ver, 'same', true); end if;
  v_ver := v_cur.ver + 1;
  update public.nv_plat_maps set title = v_t, grp = v_g, ord = v_o, body = v_b, note = v_n, ver = v_ver, edited = true,
    updated_at = now(), updated_by = auth.uid(), updated_name = v_name where id = v_id;
  insert into public.nv_plat_map_vers values (v_id, v_ver, v_t, v_b, v_n, now(), auth.uid(), v_name);
  return jsonb_build_object('id', v_id, 'ver', v_ver);
end $f$;

create or replace function public.nv_pmap_versions(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_pmap_ok();
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('ver', ver, 'title', title, 'body', body, 'note', note, 'at', at, 'by_name', by_name) order by ver desc), '[]'::jsonb)
    from public.nv_plat_map_vers where map_id = $1 $q$ into r using p_id;
  return r;
end $f$;

-- bring an older version back as a NEW version (nothing is lost)
create or replace function public.nv_pmap_restore(p_id text, p_ver int) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v record; c record;
begin
  perform public.nv_pmap_ok();
  select * into v from public.nv_plat_map_vers where map_id = p_id and ver = p_ver;
  if not found then raise exception 'version not found'; end if;
  select * into c from public.nv_plat_maps where id = p_id;
  return public.nv_pmap_save(jsonb_build_object('id', p_id, 'title', v.title, 'body', v.body, 'note', v.note, 'grp', c.grp, 'ord', c.ord));
end $f$;

create or replace function public.nv_pmap_archive(p_id text, p_on boolean) returns void language plpgsql security definer set search_path = public as $f$
begin
  perform public.nv_pmap_ok();
  update public.nv_plat_maps set archived = coalesce(p_on, true), updated_at = now() where id = p_id;
  if not found then raise exception 'chart not found'; end if;
end $f$;

do $g$ begin
  revoke all on function public.nv_pmap_list() from public, anon;
  revoke all on function public.nv_pmap_save(jsonb) from public, anon;
  revoke all on function public.nv_pmap_versions(text) from public, anon;
  revoke all on function public.nv_pmap_restore(text, int) from public, anon;
  revoke all on function public.nv_pmap_archive(text, boolean) from public, anon;
  grant execute on function public.nv_pmap_list() to authenticated;
  grant execute on function public.nv_pmap_save(jsonb) to authenticated;
  grant execute on function public.nv_pmap_versions(text) to authenticated;
  grant execute on function public.nv_pmap_restore(text, int) to authenticated;
  grant execute on function public.nv_pmap_archive(text, boolean) to authenticated;
end $g$;

-- built-in charts (refreshed on a re-run only while the owner has not edited them; added only where nv_clients has rows)
do $s$
declare r record;
begin
-- only the platform's own project has clients; a client database (same setup file) gets the table but no charts
if to_regclass('public.nv_plat_maps') is null or not exists(select 1 from public.nv_clients) then return; end if;
for r in select * from (values
('journey', 'رحلة العميل الجديدة (مقترح NV123–NV128)', 'plan', 10, $mm$flowchart TD
  A["زائر يفتح صفحة الأسعار في الموقع"] --> M0{"ماذا يريد العميل؟"}
  M0 -->|"تأجير المنصة: فريقه يعمل"| B["حاسبة: نوع المشروع + المباني والأصول التقديرية"]
  M0 -->|"خدمة كاملة: فرقنا تعمل وتسلّم التقارير"| B
  B --> C["سعر تقديري فوري"]
  C --> D["بيانات العميل والشركة والمشروع"]
  D --> E["عميل محتمل + كود ثابت CL-####"]
  E --> F["بريد برابط خاص + واتساب"]
  F --> G["صفحة الطلب بالرابط"]
  G --> H{"نوع المشروع"}
  H -->|"حصر"| I1["قالب المباني"]
  H -->|"تدقيق / مطابقة"| I2["قالب المباني + قالب سجل الأصول"]
  I1 --> J["تنزيل القالب المحمي ← تعبئته ← رفعه"]
  I2 --> J
  J --> K{"فحص الملف"}
  K -->|"معدّل أو أخطاء"| L["رفض مع السبب لكل صف"] --> J
  K -->|"سليم"| N["السعر يُعاد حسابه + طلبات إضافية (المستويات، الوحدات، المدة)"]
  N --> P{"الخيار"}
  P -->|"حفظ"| Q["يرجع بنفس الرابط + تذكير"] --> G
  P -->|"عرض سعر"| R["PDF برقم QT ← متابعة المبيعات"]
  P -->|"دفع"| S["عقد بكود على البريد أو دفع مباشر"] --> T["فاتورة ← ميسر"]
  T --> U["تجهيز المشروع بموافقة المالك"]
  U --> X{"طريقة العمل"}
  X -->|"تأجير"| X1["حسابات فريق العميل"]
  X -->|"خدمة كاملة"| X2["قاعدة مستقلة للعميل ← فرقنا تنفذ فيها ← ممثله يتابع ويعتمد ← التقارير وشهادة التسليم"]$mm$,
 'مقترح معتمد بقرارات المالك: سعر الحصر بالمبنى والأصل معاً، مستويات التصنيف يختارها العميل وتؤثر في السعر، الدفع بالعقد أو مباشرة، التجهيز بموافقة المالك، واتساب زر + مزوّد آلي، المطابقة ظاهرة للعملاء، والخدمة الكاملة تُنفَّذ في قاعدة مستقلة للعميل يدخل عليها ممثله.'),
('sales', 'البيع وإنشاء المشاريع', 'sales', 20, $mm$flowchart TD
  A0["حاسبة الموقع: احسب السعر"] --> A1["طلب سعر RQ برمز مالك ثابت CL + بريد ورابط خاص"]
  A1 --> B1["طلبات الأسعار: جديد ← تم التواصل ← أُرسل العرض ← اتفاق"]
  B1 --> C
  A["طلب من الموقع (nv_leads)"] --> B["طلبات العملاء: جديد ← تم التواصل ← فاز / خسر"]
  B --> C["العملاء: عميل جديد + كود ثابت CL-####"]
  C --> D["العقود: قالب ترخيص أو خدمة ← إرسال الرابط"]
  D --> E["العميل يفتح العقد ← كود على البريد ← قبول"]
  E --> F["client-manager: تجهيز قاعدة العميل + حساب المالك"]
  C -->|"بدون عقد"| F
  F --> G["بيانات الدخول: واتساب / بريد / نسخ"]
  F --> H["خطة الفواتير ← فاتورة ضريبية برمز QR"]
  H --> I{"الدفع"}
  I -->|"ميسر"| J["رابط دفع ← تأكيد من البوابة"]
  I -->|"تحويل / نقدي"| K["تسجيل دفعة يدوياً"]
  C --> L["سجل المشاريع: مشروع بنوعه + اتفاق من 6 بنود"]
  L --> M["دفع المشروع إلى قاعدة العميل"]
  C --> N["ملف العميل: المستندات، العقود، الفواتير، الحسابات، الاستخدام الشهري"]$mm$, null),
('prep', 'التحضير للمشروع', 'prep', 30, $mm$flowchart TD
  A["مشروع بنوعه: حصر / تدقيق / مطابقة"] --> B["اتفاق المشروع مع المالك: 6 خطوات"]
  B --> B1["المعتمد"]
  B --> B2["مستويات التصنيف 1–6"]
  B --> B3["نطاق الأصول"]
  B --> B4["نوع المشروع"]
  B --> B5["بيانات المالك والشعارات"]
  B --> B6["بيانات أخرى: نموذج المباني، الحقول، الملصق"]
  B2 --> C["دليل الأصول (الأكواد والأهمية)"]
  B6 --> D["المباني: إضافة أو Excel + الإحداثيات + ربط بالمشروع"]
  D --> E["المستخدمون: المسمى ← الصلاحيات ← المشاريع لكل شخص"]
  E --> F["خطة الحصر: موجة، تواريخ، قائد، مشرف، معتمد، مُقيِّمون وفئاتهم"]
  F --> G["دورة الاعتماد: مراحل المشروع ← مسؤول كل مرحلة ← مهلة"]
  G --> H["إعدادات الملصق والأكواد المطبوعة مسبقاً"]
  H --> I["جاهز للميدان"]$mm$, null),
('field', 'العمل الميداني (المُقيِّم)', 'field', 40, $mm$flowchart TD
  A["دخول المُقيِّم"] --> B["الرئيسية: اليوم مقابل الهدف + يحتاج إجراء"]
  B --> C["مبانيي: مباني الخطة أولاً"]
  C --> D["الدور ← الغرفة ← المنطقة"]
  D --> E{"الغرفة متاحة؟"}
  E -->|"لا"| E1["تعذّر الوصول: سبب + صورة"]
  E -->|"نعم"| F["أصل جديد: التصنيف بالمستويات"]
  F --> G["الحالة، الكمية، الماركة، الموديل، الرقم التسلسلي"]
  G --> H["صورة الأصل (مطلوبة) + لوحة البيانات (اختيارية)"]
  H --> H1["فحص المسافة من المبنى GPS"]
  H --> H2["قراءة اللوحة / المساعد الذكي"]
  H1 --> I["حفظ: يعمل دون اتصال"]
  H2 --> I
  I --> J["الرفع عند الاتصال ← رقم Tag"]
  J --> K{"الملصق"}
  K -->|"كود موجود على الأصل"| K1["ربط الكود"]
  K -->|"ملصق جديد"| K2["طباعة ← لصق ← تصوير للتأكيد"]
  K1 --> L["الغرفة مكتملة"]
  K2 --> L
  L --> M["إنهاء المبنى ← بريد بالتقرير الكامل"]$mm$, null),
('review', 'المراجعة والاعتماد', 'review', 50, $mm$flowchart TD
  A["أصل مرسل"] --> B["مراجعة الصور: اعتماد أو إرجاع بملاحظة"]
  A --> C["مسار اعتماد المشروع (أو المسار الافتراضي)"]
  C --> D["المرحلة الحالية ← مسؤولها: المسار / أشخاص / قائد / مشرف / معتمد الخطة / تخصيص للمبنى"]
  D --> E{"قرار المرحلة"}
  E -->|"اعتماد"| F{"آخر مرحلة؟"}
  F -->|"لا"| D
  F -->|"نعم"| G["معتمد نهائياً"]
  E -->|"إرجاع"| H["إشعار للمُقيِّم + سبب"]
  H --> I["تعديل وإعادة إرسال"] --> D
  D --> J["مهلة المرحلة ← متأخر يظهر بالأحمر"]
  G --> K["مهامي + لوحة التحكم + الإجراء التالي"]$mm$, null),
('inventory', 'الجرد والتدقيق والمطابقة', 'inv', 60, $mm$flowchart TD
  A["نسخة مرجعية: من السجل أو من ملف"] --> B["ختم النسخة + بصمة SHA-256"]
  B --> C["خطة جرد ← جلسة"]
  C --> D["مسح كود Solvix أو كود العميل"]
  C --> E["أصل بلا كود: رقم تسلسلي + بيانات + صورة"]
  C --> F["حالة الغرفة: مكتملة / مقفلة بسبب"]
  D --> G{"التصنيف"}
  E --> G
  F --> G
  G --> G1["مطابق"]
  G --> G2["منقول"]
  G --> G3["غير مسجل"]
  G --> G4["غير موجود"]
  G --> G5["يحتاج مراجعة / تعارض رقم تسلسلي"]
  G --> G6["لم يُفحص"]
  G2 --> H["التسوية: تأكيد، تحديث موقع، إضافة، إبقاء مفتوح، تأكيد فقد"]
  G3 --> H
  G4 --> H
  G5 --> H
  H --> I{"نوع المشروع"}
  I -->|"تدقيق"| I1["تقرير فقط: السجل لا يتغير"]
  I -->|"مطابقة"| I2["السجل يُحدَّث بموافقة موثقة"]$mm$, null),
('deliver', 'التسليم ونهاية المشروع', 'deliver', 70, $mm$flowchart TD
  A["التقارير: الحالة، الصيانة، الملصقات، المُقيِّمون، الفئات، تعذّر الوصول"] --> B["Excel كامل بالصور و QR"]
  A --> C["تقرير المبنى الشامل PDF"]
  A --> D["ملف الصور ZIP"]
  B --> E["بوابة العميل: ممثل المالك أو الاستشاري"]
  C --> E
  E --> F{"قرار العميل على المبنى أو المشروع"}
  F -->|"رفض بسبب"| G["إشعار جوال + بريد للفريق"] --> H["تصحيح"] --> E
  F -->|"اعتماد"| I["شهادة التسليم برمز تحقق و QR"]
  I --> J["حزمة نهاية المشروع ← تأكيد الاستلام"]
  J --> K{"بعد التسليم"}
  K -->|"إغلاق"| K1["المشروع مغلق"]
  K -->|"مشاهدة"| K2["قراءة وتصدير فقط حتى نهاية المدة"]$mm$, null),
('system', 'النظام: الاشتراك والصلاحيات والإشعارات والدعم', 'system', 80, $mm$flowchart TD
  S["الاشتراك"] --> S1["مرحلة: عمل / مشاهدة / مغلق"]
  S --> S2["الحدود: مباني، مُقيِّمون، إدارة، أصول، مشاريع"]
  S --> S3["تذكير 14 / 7 / 1 / 0 يوم ← طلب تجديد"]
  S --> S4["الوحدات لكل عميل + حالة الميزات: متاح / تجريبي / قريباً"]
  P["الصلاحيات"] --> P1["المسمى الوظيفي ← مصفوفة الصلاحيات"]
  P1 --> P2["استثناء لكل شخص"]
  P2 --> P3["المشاريع لكل شخص + إخفاء صفحات"]
  N["حدث في المنصة"] --> N1["طابور الإشعارات"]
  N1 --> N2["الجرس داخل المنصة"]
  N1 --> N3["وظيفة الإشعارات ← الجوال"]
  N1 --> N4["بريد: إنهاء مبنى، رفض العميل، تقرير أسبوعي"]
  T["الدعم الفني"] --> T1["تذكرة من أي مشروع ← فريق المنصة"]
  T1 --> T2["رد ← بريد للعميل ← إغلاق"]
  B["النسخ والبيانات"] --> B1["نسخ احتياطي / استيراد"]
  B --> B2["حذف الاشتراك وكل بياناته (مدير النظام)"]$mm$, null),
('access', 'الدخول والحسابات', 'system', 90, $mm$flowchart TD
  A["صفحة الدخول"] --> B{"الحساب"}
  B -->|"بريد + كلمة مرور"| C["الموقع الرئيسي"]
  B -->|"رقم موظف"| C
  C -->|"الحساب في مشروع عميل"| D["البحث بالبريد أو كود الشركة ← فتح مشروعه"]
  A --> E["نسيت كلمة المرور ← كود 6 أرقام بالبريد ← كلمة جديدة"]
  C --> F{"الدور"}
  D --> F
  F -->|"مُقيِّم / قائد فريق (وضع ميداني)"| G["تطبيق الميدان"]
  F -->|"إدارة"| H["لوحة التحكم"]
  F -->|"ممثل العميل"| I["بوابة العميل"]
  F -->|"مالك المنصة"| J["البيع وإنشاء المشاريع + خريطة المنصة"]
  G --> K["التطبيق المثبت على الجوال ← يعمل دون اتصال"]$mm$, null)
) as t(id, title, grp, ord, body, note)
loop
  insert into public.nv_plat_maps(id, title, grp, ord, body, note, ver, builtin, updated_name)
  values (r.id, r.title, r.grp, r.ord, r.body, r.note, 1, true, 'Solvix')
  on conflict (id) do update set title = excluded.title, grp = excluded.grp, ord = excluded.ord, body = excluded.body, note = excluded.note,
    ver = public.nv_plat_maps.ver + 1, updated_at = now(), updated_name = 'Solvix'
    where public.nv_plat_maps.builtin and not public.nv_plat_maps.edited and public.nv_plat_maps.body is distinct from excluded.body;
  insert into public.nv_plat_map_vers(map_id, ver, title, body, note, by_name)
  select id, ver, title, body, note, 'Solvix' from public.nv_plat_maps where id = r.id
  on conflict (map_id, ver) do nothing;
end loop;
end $s$;

-- NV123 — price table + ONE price function on the server (PROVIDER / site project).
-- The platform owner keeps the price table here (every save = a version). nv_price_calc(cfg, input) is the only place a price is computed:
-- the owner's «جرّب سعراً» now, the public calculator / request page / quotation / invoice later (NV125–NV127) all call it, so a number sent by
-- a browser is never trusted. Two working modes: rent (the client's team uses the platform: subscription) and service (our teams do the survey).
-- Every value of the default table is an EXAMPLE for the owner to replace.

do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;
create table if not exists public.nv_price_cfg(
  id int primary key default 1 check (id = 1),
  cfg jsonb not null,
  ver int not null default 1,
  updated_at timestamptz not null default now(),
  updated_by uuid,
  updated_name text);
create table if not exists public.nv_price_vers(
  ver int primary key,
  cfg jsonb not null,
  note text check (note is null or length(note) <= 500),
  at timestamptz not null default now(),
  by_id uuid,
  by_name text);
alter table public.nv_price_cfg enable row level security;
alter table public.nv_price_vers enable row level security;
revoke all on public.nv_price_cfg from public, anon, authenticated;
revoke all on public.nv_price_vers from public, anon, authenticated;
end $m$;

-- a number from json (number or numeric string), else the default
create or replace function public.nv_price_num(j jsonb, d numeric default 0) returns numeric language sql immutable as $$
  select case when jsonb_typeof(j) = 'number' then (j #>> '{}')::numeric
              when jsonb_typeof(j) = 'string' and btrim(j #>> '{}') ~ '^-?[0-9]+(\.[0-9]+)?$' then btrim(j #>> '{}')::numeric
              else d end $$;

create or replace function public.nv_price_default() returns jsonb language sql immutable as $$ select $j${
  "currency": "SAR", "vat": 15, "min_total": 5000, "label": 2.5,
  "kinds": {
    "baseline":       {"on": true, "mult": 1,   "l": "حصر"},
    "validation":     {"on": true, "mult": 0.6, "l": "تدقيق"},
    "reconciliation": {"on": true, "mult": 1.3, "l": "مطابقة"}},
  "levels": {"1": 0.85, "2": 0.9, "3": 0.95, "4": 1, "5": 1.1, "6": 1.2},
  "rent": {
    "base_month": 500, "users_incl": 5, "user_month": 50, "yearly": 10,
    "tiers": [{"upto": 1000, "price": 1.5}, {"upto": 5000, "price": 1.2}, {"upto": 20000, "price": 0.9}, {"upto": 0, "price": 0.6}],
    "terms": [{"min": 6, "pct": 5}, {"min": 12, "pct": 10}, {"min": 24, "pct": 15}],
    "modules": {
      "ai":        {"l": "المساعد الذكي", "month": 300, "on": true},
      "live":      {"l": "المتابعة المباشرة", "month": 200, "on": true},
      "reports":   {"l": "التقارير المتقدمة", "month": 200, "on": true},
      "analytics": {"l": "التحليلات", "month": 150, "on": true},
      "map":       {"l": "خريطة المباني", "month": 100, "on": true},
      "projects":  {"l": "المشاريع المتعددة", "month": 250, "on": true},
      "recon":     {"l": "المطابقة والجرد الدوري", "month": 300, "on": true}}},
  "service": {
    "bld": {"كبير": 1500, "وسط": 900, "صغير": 500},
    "asset": 8, "far_pct": 15, "view_month": 300,
    "reports": {"basic": {"l": "التقارير الأساسية", "amount": 0}, "full": {"l": "حزمة التقارير الكاملة بالصور", "amount": 3000}},
    "vol": [{"min": 100, "pct": 5}, {"min": 300, "pct": 10}]}
}$j$::jsonb $$;

-- the price table is checked before it is saved: a problem names its place («invalid price table: …»)
create or replace function public.nv_price_cfg_ok(c jsonb) returns text language plpgsql immutable as $f$
declare k text; v jsonb; n int := 0; last numeric := -1;
begin
  if jsonb_typeof(c) <> 'object' then return 'not an object'; end if;
  if public.nv_price_num(c->'vat', -1) not between 0 and 100 then return 'vat'; end if;
  if public.nv_price_num(c->'min_total', -1) < 0 then return 'min_total'; end if;
  if public.nv_price_num(c->'label', -1) < 0 then return 'label'; end if;
  for k in select unnest(array['baseline','validation','reconciliation']) loop
    if jsonb_typeof(c->'kinds'->k) <> 'object' or public.nv_price_num(c->'kinds'->k->'mult', -1) <= 0 then return 'kinds.' || k; end if;
  end loop;
  for k in select generate_series(1, 6)::text loop
    if public.nv_price_num(c->'levels'->k, -1) <= 0 then return 'levels.' || k; end if;
  end loop;
  if jsonb_typeof(c->'rent') <> 'object' then return 'rent'; end if;
  for k in select unnest(array['base_month','users_incl','user_month','yearly']) loop
    if public.nv_price_num(c->'rent'->k, -1) < 0 then return 'rent.' || k; end if;
  end loop;
  if public.nv_price_num(c->'rent'->'yearly') > 100 then return 'rent.yearly'; end if;
  if jsonb_typeof(c->'rent'->'tiers') <> 'array' or jsonb_array_length(c->'rent'->'tiers') = 0 or jsonb_array_length(c->'rent'->'tiers') > 20 then return 'rent.tiers'; end if;
  for v in select * from jsonb_array_elements(c->'rent'->'tiers') loop
    n := n + 1;
    if public.nv_price_num(v->'price', -1) < 0 or public.nv_price_num(v->'upto', -1) < 0 then return 'rent.tiers.' || n; end if;
    if public.nv_price_num(v->'upto') = 0 and n < jsonb_array_length(c->'rent'->'tiers') then return 'rent.tiers.' || n || ' (open tier must be last)'; end if;
    if public.nv_price_num(v->'upto') > 0 and public.nv_price_num(v->'upto') <= last then return 'rent.tiers.' || n || ' (ascending)'; end if;
    last := public.nv_price_num(v->'upto');
  end loop;
  if public.nv_price_num(c->'rent'->'tiers'->-1->'upto') <> 0 then return 'rent.tiers (last tier must be open)'; end if;
  for v in select * from jsonb_array_elements(coalesce(c->'rent'->'terms', '[]')) loop
    if public.nv_price_num(v->'min', -1) < 1 or public.nv_price_num(v->'pct', -1) not between 0 and 100 then return 'rent.terms'; end if;
  end loop;
  for k, v in select * from jsonb_each(coalesce(c->'rent'->'modules', '{}')) loop
    if k !~ '^[a-z0-9_]{1,30}$' or public.nv_price_num(v->'month', -1) < 0 or length(coalesce(v->>'l', '')) not between 1 and 80 then return 'rent.modules.' || k; end if;
  end loop;
  if jsonb_typeof(c->'service') <> 'object' then return 'service'; end if;
  if jsonb_typeof(c->'service'->'bld') <> 'object' or (select count(*) from jsonb_object_keys(c->'service'->'bld')) = 0 then return 'service.bld'; end if;
  for k, v in select * from jsonb_each(c->'service'->'bld') loop
    if length(k) not between 1 and 30 or public.nv_price_num(v, -1) < 0 then return 'service.bld.' || k; end if;
  end loop;
  for k in select unnest(array['asset','far_pct','view_month']) loop
    if public.nv_price_num(c->'service'->k, -1) < 0 then return 'service.' || k; end if;
  end loop;
  if public.nv_price_num(c->'service'->'far_pct') > 500 then return 'service.far_pct'; end if;
  for k, v in select * from jsonb_each(coalesce(c->'service'->'reports', '{}')) loop
    if k !~ '^[a-z0-9_]{1,30}$' or public.nv_price_num(v->'amount', -1) < 0 or length(coalesce(v->>'l', '')) not between 1 and 80 then return 'service.reports.' || k; end if;
  end loop;
  for v in select * from jsonb_array_elements(coalesce(c->'service'->'vol', '[]')) loop
    if public.nv_price_num(v->'min', -1) < 1 or public.nv_price_num(v->'pct', -1) not between 0 and 100 then return 'service.vol'; end if;
  end loop;
  return null;
end $f$;

create or replace function public.nv_price_line(k text, l text, q numeric, unit numeric) returns jsonb language sql immutable as $$
  select jsonb_build_object('k', k, 'l', l, 'q', q, 'unit', round(unit, 4), 'amount', round(q * unit, 2)) $$;

/* THE price function. input:
   {mode rent|service, kind baseline|validation|reconciliation, levels 1–6, assets,
    rent:    users, modules [keys], months 1–60, billing month|year, labels,
    service: buildings {size: count}, far (buildings in far cities), labels, reports (key), view_months}
   → {ok, mode, kind, levels, lines [{k, l, q, unit, amount}], sub, discounts [{k, l, pct, base, amount}], after, min_applied,
      vat_pct, vat, total, currency, months, per_month, warnings} */
create or replace function public.nv_price_calc(c jsonb, i jsonb) returns jsonb language plpgsql immutable as $f$
declare
  v_mode text := coalesce(nullif(i->>'mode', ''), 'rent');
  v_kind text := coalesce(nullif(i->>'kind', ''), 'baseline');
  v_lv int; v_assets numeric; v_months int; v_users numeric; v_labels numeric;
  v_km numeric; v_lm numeric; v_tier numeric; v_k text; v_v jsonb; v_q numeric; v_nb numeric := 0; v_bsum numeric := 0;
  v_lines jsonb := '[]'; v_disc jsonb := '[]'; v_warn jsonb := '[]'; v_sub numeric; v_base numeric; v_pct numeric; v_after numeric;
  v_min numeric; v_min_applied boolean := false; v_vat numeric; v_far numeric; v_dsum numeric := 0;
begin
  if v_mode not in ('rent', 'service') then raise exception 'invalid mode'; end if;
  if v_kind not in ('baseline', 'validation', 'reconciliation') then raise exception 'invalid kind'; end if;
  if not coalesce((c->'kinds'->v_kind->>'on')::boolean, true) then raise exception 'kind not offered'; end if;
  v_lv := greatest(1, least(6, round(public.nv_price_num(i->'levels', 4))::int));
  v_assets := greatest(0, least(10000000, floor(public.nv_price_num(i->'assets', 0))));
  v_labels := greatest(0, least(10000000, floor(public.nv_price_num(i->'labels', 0))));
  v_km := public.nv_price_num(c->'kinds'->v_kind->'mult', 1);
  v_lm := public.nv_price_num(c->'levels'->(v_lv::text), 1);
  if v_mode = 'rent' then
    v_months := greatest(1, least(60, round(public.nv_price_num(i->'months', 12))::int));
    v_users := greatest(0, least(100000, floor(public.nv_price_num(i->'users', 0))));
    select public.nv_price_num(t->'price') into v_tier from jsonb_array_elements(c->'rent'->'tiers') t
      where public.nv_price_num(t->'upto') = 0 or v_assets <= public.nv_price_num(t->'upto')
      order by (public.nv_price_num(t->'upto') = 0), public.nv_price_num(t->'upto') limit 1;
    v_lines := v_lines || public.nv_price_line('base', 'رسوم المنصة الأساسية (شهرياً)', v_months, public.nv_price_num(c->'rent'->'base_month'));
    if v_assets > 0 then
      v_lines := v_lines || public.nv_price_line('assets', 'الأصول (' || v_months || ' شهر، ' || v_lv || ' مستويات تصنيف، ' || coalesce(c->'kinds'->v_kind->>'l', v_kind) || ')',
        v_assets, coalesce(v_tier, 0) * v_km * v_lm * v_months);
    end if;
    v_q := greatest(0, v_users - public.nv_price_num(c->'rent'->'users_incl'));
    if v_q > 0 then v_lines := v_lines || public.nv_price_line('users', 'مستخدمون إضافيون فوق ' || public.nv_price_num(c->'rent'->'users_incl') || ' (لكل الفترة)', v_q, public.nv_price_num(c->'rent'->'user_month') * v_months); end if;
    for v_k in select distinct value from jsonb_array_elements_text(case when jsonb_typeof(i->'modules') = 'array' then i->'modules' else '[]' end) loop
      v_v := c->'rent'->'modules'->v_k;
      if v_v is null or not coalesce((v_v->>'on')::boolean, true) then v_warn := v_warn || to_jsonb('وحدة غير متاحة: ' || v_k); continue; end if;
      v_lines := v_lines || public.nv_price_line('mod:' || v_k, (v_v->>'l') || ' (لكل الفترة)', 1, public.nv_price_num(v_v->'month') * v_months);
    end loop;
  else
    if jsonb_typeof(i->'buildings') = 'object' then
      for v_k, v_v in select * from jsonb_each(i->'buildings') loop
        v_q := greatest(0, least(100000, floor(public.nv_price_num(v_v, 0))));
        if v_q = 0 then continue; end if;
        if not (c->'service'->'bld') ? v_k then raise exception 'invalid size: %', v_k; end if;
        v_lines := v_lines || public.nv_price_line('bld:' || v_k, 'مبانٍ حجم ' || v_k || ' (' || coalesce(c->'kinds'->v_kind->>'l', v_kind) || ')', v_q, public.nv_price_num(c->'service'->'bld'->v_k) * v_km);
        v_nb := v_nb + v_q; v_bsum := v_bsum + round(v_q * public.nv_price_num(c->'service'->'bld'->v_k) * v_km, 2);
      end loop;
    end if;
    if v_nb = 0 and v_assets = 0 then raise exception 'buildings or assets required'; end if;
    if v_assets > 0 then
      v_lines := v_lines || public.nv_price_line('assets', 'الأصول (' || v_lv || ' مستويات تصنيف)', v_assets, public.nv_price_num(c->'service'->'asset') * v_km * v_lm);
    end if;
    v_far := greatest(0, least(v_nb, floor(public.nv_price_num(i->'far', 0))));
    if public.nv_price_num(i->'far', 0) > v_nb then v_warn := v_warn || to_jsonb('عدد المباني البعيدة أكبر من عدد المباني — اعتُمد ' || v_nb::text); end if;
    if v_far > 0 and v_nb > 0 then
      v_lines := v_lines || public.nv_price_line('far', 'مبانٍ في مدن بعيدة (' || public.nv_price_num(c->'service'->'far_pct') || '٪ من متوسط سعر المبنى)', v_far,
        (v_bsum / v_nb) * public.nv_price_num(c->'service'->'far_pct') / 100);
    end if;
    v_k := nullif(i->>'reports', '');
    if v_k is not null then
      v_v := c->'service'->'reports'->v_k;
      if v_v is null then v_warn := v_warn || to_jsonb('خيار تقارير غير معروف: ' || v_k);
      elsif public.nv_price_num(v_v->'amount') > 0 then v_lines := v_lines || public.nv_price_line('rep:' || v_k, v_v->>'l', 1, public.nv_price_num(v_v->'amount')); end if;
    end if;
    v_q := greatest(0, least(60, floor(public.nv_price_num(i->'view_months', 0))));
    if v_q > 0 then v_lines := v_lines || public.nv_price_line('view', 'مشاهدة البيانات بعد التسليم (شهرياً)', v_q, public.nv_price_num(c->'service'->'view_month')); end if;
  end if;
  if v_labels > 0 then v_lines := v_lines || public.nv_price_line('labels', 'ملصقات QR مطبوعة', v_labels, public.nv_price_num(c->'label')); end if;
  select coalesce(sum((x->>'amount')::numeric), 0) into v_sub from jsonb_array_elements(v_lines) x;
  if v_mode = 'rent' then
    select coalesce(sum((x->>'amount')::numeric), 0) into v_base from jsonb_array_elements(v_lines) x where x->>'k' <> 'labels';
    select public.nv_price_num(t->'pct') into v_pct from jsonb_array_elements(coalesce(c->'rent'->'terms', '[]')) t
      where v_months >= public.nv_price_num(t->'min') order by public.nv_price_num(t->'min') desc limit 1;
    if coalesce(v_pct, 0) > 0 then
      v_disc := v_disc || jsonb_build_object('k', 'term', 'l', 'خصم مدة ' || v_months || ' شهراً', 'pct', v_pct, 'base', v_base, 'amount', round(v_base * v_pct / 100, 2));
      v_dsum := v_dsum + round(v_base * v_pct / 100, 2); v_base := v_base - round(v_base * v_pct / 100, 2);
    end if;
    if coalesce(i->>'billing', 'month') = 'year' and public.nv_price_num(c->'rent'->'yearly') > 0 then
      v_pct := public.nv_price_num(c->'rent'->'yearly');
      v_disc := v_disc || jsonb_build_object('k', 'yearly', 'l', 'خصم الدفع السنوي مقدماً', 'pct', v_pct, 'base', v_base, 'amount', round(v_base * v_pct / 100, 2));
      v_dsum := v_dsum + round(v_base * v_pct / 100, 2);
    end if;
  else
    select coalesce(sum((x->>'amount')::numeric), 0) into v_base from jsonb_array_elements(v_lines) x where x->>'k' like 'bld:%' or x->>'k' in ('assets', 'far');
    select public.nv_price_num(t->'pct') into v_pct from jsonb_array_elements(coalesce(c->'service'->'vol', '[]')) t
      where v_nb >= public.nv_price_num(t->'min') order by public.nv_price_num(t->'min') desc limit 1;
    if coalesce(v_pct, 0) > 0 then
      v_disc := v_disc || jsonb_build_object('k', 'vol', 'l', 'خصم الكمية (' || v_nb || ' مبنى)', 'pct', v_pct, 'base', v_base, 'amount', round(v_base * v_pct / 100, 2));
      v_dsum := v_dsum + round(v_base * v_pct / 100, 2);
    end if;
  end if;
  v_after := v_sub - v_dsum;
  v_min := public.nv_price_num(c->'min_total');
  if v_after < v_min then v_after := v_min; v_min_applied := true; end if;
  v_vat := round(v_after * public.nv_price_num(c->'vat') / 100, 2);
  return jsonb_build_object('ok', true, 'mode', v_mode, 'kind', v_kind, 'levels', v_lv, 'lines', v_lines, 'sub', v_sub, 'discounts', v_disc,
    'after', v_after, 'min_applied', v_min_applied, 'min_total', v_min, 'vat_pct', public.nv_price_num(c->'vat'), 'vat', v_vat, 'total', v_after + v_vat,
    'currency', coalesce(c->>'currency', 'SAR'), 'months', v_months, 'buildings', v_nb,
    'per_month', case when v_mode = 'rent' then round((v_after + v_vat) / v_months, 2) end, 'warnings', v_warn);
end $f$;
revoke all on function public.nv_price_calc(jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.nv_price_cfg_ok(jsonb) from public, anon;

-- the current table (seeded with the example values the first time)
create or replace function public.nv_price_cur() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available here'; end if;
  execute 'select cfg from public.nv_price_cfg where id = 1' into r;
  return coalesce(r, public.nv_price_default());
end $f$;
revoke all on function public.nv_price_cur() from public, anon, authenticated;

create or replace function public.nv_price_get() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select jsonb_build_object('cfg', coalesce((select cfg from public.nv_price_cfg where id = 1), public.nv_price_default()),
      'ver', coalesce((select ver from public.nv_price_cfg where id = 1), 0),
      'at', (select updated_at from public.nv_price_cfg where id = 1), 'by_name', (select updated_name from public.nv_price_cfg where id = 1),
      'default', public.nv_price_default(),
      'vers', coalesce((select jsonb_agg(jsonb_build_object('ver', ver, 'at', at, 'by_name', by_name, 'note', note) order by ver desc) from (select * from public.nv_price_vers order by ver desc limit 50) v), '[]'::jsonb)) $q$ into r;
  return r;
end $f$;

-- save the whole table as a new version; p_base = the version the editor opened (0 = never saved)
create or replace function public.nv_price_set(p_cfg jsonb, p_base int, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_bad text; v_cur int; v_name text; v_ver int;
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  v_bad := public.nv_price_cfg_ok(p_cfg);
  if v_bad is not null then raise exception 'invalid price table: %', v_bad; end if;
  if length(p_cfg::text) > 60000 then raise exception 'invalid price table: too large'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_price_cfg'));
  select ver into v_cur from public.nv_price_cfg where id = 1;
  if coalesce(v_cur, 0) <> coalesce(p_base, 0) then raise exception 'version conflict'; end if;
  select coalesce(nullif(name, ''), email) into v_name from public.nv_staff where user_id = auth.uid();
  v_ver := coalesce(v_cur, 0) + 1;
  insert into public.nv_price_cfg(id, cfg, ver, updated_at, updated_by, updated_name) values (1, p_cfg, v_ver, now(), auth.uid(), v_name)
    on conflict (id) do update set cfg = excluded.cfg, ver = excluded.ver, updated_at = excluded.updated_at, updated_by = excluded.updated_by, updated_name = excluded.updated_name;
  insert into public.nv_price_vers(ver, cfg, note, at, by_id, by_name) values (v_ver, p_cfg, nullif(btrim(coalesce(p_note, '')), ''), now(), auth.uid(), v_name);
  return jsonb_build_object('ver', v_ver);
end $f$;

create or replace function public.nv_price_version(p_ver int) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  if to_regclass('public.nv_price_vers') is null then raise exception 'pricing not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute 'select cfg from public.nv_price_vers where ver = $1' into r using p_ver;
  if r is null then raise exception 'version not found'; end if;
  return r;
end $f$;

-- «جرّب سعراً»: the owner prices with the saved table, or with the table he is editing (p_cfg, checked first)
create or replace function public.nv_price_try(p_input jsonb, p_cfg jsonb default null) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare v_bad text;
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  if p_cfg is not null then
    v_bad := public.nv_price_cfg_ok(p_cfg);
    if v_bad is not null then raise exception 'invalid price table: %', v_bad; end if;
    return public.nv_price_calc(p_cfg, p_input);
  end if;
  return public.nv_price_calc(public.nv_price_cur(), p_input);
end $f$;

do $g$ begin
  revoke all on function public.nv_price_get() from public, anon;
  revoke all on function public.nv_price_set(jsonb, int, text) from public, anon;
  revoke all on function public.nv_price_version(int) from public, anon;
  revoke all on function public.nv_price_try(jsonb, jsonb) from public, anon;
  grant execute on function public.nv_price_get() to authenticated;
  grant execute on function public.nv_price_set(jsonb, int, text) to authenticated;
  grant execute on function public.nv_price_version(int) to authenticated;
  grant execute on function public.nv_price_try(jsonb, jsonb) to authenticated;
end $g$;

-- NV124 — protected Excel templates (PROVIDER / site project; the table only where nv_clients exists).
-- The platform owner defines each template (sheet, columns, what each column accepts, for which project kind / working mode).
-- The platform builds a locked Excel file from it (header and layout locked, a hidden sheet holds template id + version + fingerprint);
-- nv_xtpl_check is the real protection: a file whose structure differs from the CURRENT version is refused, whatever was used to change it,
-- and every row is checked against the column rules. Later the request page (NV126) and provisioning (NV128) call the same check.

do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;
create table if not exists public.nv_xtpl(
  id text primary key check (id ~ '^[a-z0-9_]{2,30}$'),
  title text not null check (length(btrim(title)) between 1 and 80),
  sheet text not null check (length(sheet) between 1 and 31 and sheet !~ '[\[\]:*?/\\]' and sheet <> '_solvix'),
  ord int not null default 100,
  cols jsonb not null,
  use jsonb not null default '{"baseline":"req","validation":"req","reconciliation":"req"}',
  modes text[] not null default array['rent','service'],
  note text check (note is null or length(note) <= 2000),
  ver int not null default 1,
  fp text not null,
  active boolean not null default true,
  builtin boolean not null default false,
  edited boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid,
  updated_name text);
create table if not exists public.nv_xtpl_vers(
  tpl_id text not null references public.nv_xtpl(id) on delete cascade,
  ver int not null,
  def jsonb not null,
  fp text not null,
  note text,
  at timestamptz not null default now(),
  by_name text,
  primary key (tpl_id, ver));
alter table public.nv_xtpl enable row level security;
alter table public.nv_xtpl_vers enable row level security;
revoke all on public.nv_xtpl from public, anon, authenticated;
revoke all on public.nv_xtpl_vers from public, anon, authenticated;
end $m$;

-- the column rules: null = fine, else the bad place («invalid template: <place>»)
create or replace function public.nv_xtpl_cols_ok(c jsonb) returns text language plpgsql immutable as $f$
declare v jsonb; n int := 0; ks text[] := '{}'; hs text[] := '{}'; o jsonb;
begin
  if jsonb_typeof(c) <> 'array' or jsonb_array_length(c) not between 1 and 60 then return 'cols'; end if;
  for v in select * from jsonb_array_elements(c) loop
    n := n + 1;
    if coalesce(v->>'k', '') !~ '^[a-z0-9_]{1,30}$' or (v->>'k') = any(ks) then return 'cols.' || n || '.k'; end if;
    if length(btrim(coalesce(v->>'h', ''))) not between 1 and 60 or btrim(v->>'h') = any(hs) then return 'cols.' || n || '.h'; end if;
    ks := ks || (v->>'k'); hs := hs || btrim(v->>'h');
    if coalesce(v->>'t', '') not in ('text','number','int','date','list','yesno','email','phone') then return 'cols.' || n || '.t'; end if;
    if v->>'t' = 'list' and coalesce(v->>'src', '') = '' then
      if jsonb_typeof(v->'opts') <> 'array' or jsonb_array_length(v->'opts') not between 1 and 200 then return 'cols.' || n || '.opts'; end if;
      for o in select * from jsonb_array_elements(v->'opts') loop
        if jsonb_typeof(o) <> 'string' or length(btrim(o #>> '{}')) not between 1 and 100 then return 'cols.' || n || '.opts'; end if;
      end loop;
    end if;
    if coalesce(v->>'src', '') not in ('', 'sizes') then return 'cols.' || n || '.src'; end if;
    if coalesce(v->>'ref', '') not in ('', 'bld') then return 'cols.' || n || '.ref'; end if;
    if v ? 'len' and public.nv_price_num(v->'len', -1) not between 1 and 2000 then return 'cols.' || n || '.len'; end if;
    if v ? 'min' and jsonb_typeof(v->'min') not in ('number', 'null') then return 'cols.' || n || '.min'; end if;
    if v ? 'max' and jsonb_typeof(v->'max') not in ('number', 'null') then return 'cols.' || n || '.max'; end if;
    if jsonb_typeof(v->'min') = 'number' and jsonb_typeof(v->'max') = 'number' and (v->>'min')::numeric > (v->>'max')::numeric then return 'cols.' || n || '.min'; end if;
    if length(coalesce(v->>'hint', '')) > 200 then return 'cols.' || n || '.hint'; end if;
  end loop;
  return null;
end $f$;

create or replace function public.nv_xtpl_fp(p_id text, p_ver int, p_sheet text, p_cols jsonb) returns text
language sql immutable set search_path = public, extensions as $$
  select encode(digest(p_id || '|' || p_ver || '|' || p_sheet || '|' ||
    coalesce((select string_agg(coalesce(c->>'k','') || ':' || btrim(coalesce(c->>'h','')) || ':' || coalesce(c->>'t',''), '|' order by i)
              from jsonb_array_elements(p_cols) with ordinality x(c, i)), ''), 'sha256'), 'hex') $$;

-- list values of a column: its own options, or the building sizes of the price table (src sizes)
create or replace function public.nv_xtpl_opts(c jsonb) returns text[] language plpgsql stable security definer set search_path = public as $f$
declare r text[];
begin
  if c->>'t' = 'yesno' then return array['نعم','لا']; end if;
  if c->>'t' <> 'list' then return null; end if;
  if c->>'src' = 'sizes' then
    begin select array_agg(k order by (public.nv_price_cur()->'service'->'bld'->>k)::numeric desc, k) into r from jsonb_object_keys(public.nv_price_cur()->'service'->'bld') k;
    exception when others then r := array['كبير','وسط','صغير']; end;
    return r;
  end if;
  select array_agg(btrim(o) order by i) into r from jsonb_array_elements_text(c->'opts') with ordinality x(o, i);
  return r;
end $f$;

-- the full definition the file generator / the checker use (options resolved)
create or replace function public.nv_xtpl_def(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare t record;
begin
  if to_regclass('public.nv_xtpl') is null then return null; end if;
  select * into t from public.nv_xtpl where id = p_id;
  if not found then return null; end if;
  return jsonb_build_object('id', t.id, 'title', t.title, 'sheet', t.sheet, 'ver', t.ver, 'fp', t.fp, 'use', t.use, 'modes', to_jsonb(t.modes), 'note', t.note, 'active', t.active,
    'cols', (select jsonb_agg(c || jsonb_build_object('opts', to_jsonb(public.nv_xtpl_opts(c))) order by i) from jsonb_array_elements(t.cols) with ordinality x(c, i)));
end $f$;
revoke all on function public.nv_xtpl_opts(jsonb) from public, anon, authenticated;
revoke all on function public.nv_xtpl_def(text) from public, anon, authenticated;

/* THE check. p = {meta {id, ver, fp, req}, sheets [names], sheet (the data sheet's name), headers [..], rows [[cell text]] ≤ 20 000,
   ctx {req (the request code the file must carry), buildings [ids the asset file may refer to]}}.
   → {ok, structure ok | not_template | unknown | inactive | old_version | modified | other_request, msg, template, ver, rows, ok_rows, bad_rows,
      errors [{r (Excel row), c (column number), h, m}] ≤ 300, total_errors, tally {col key: {value: n}} (list / yesno columns), ids [first column values] ≤ 20 000} */
create or replace function public.nv_xtpl_check(p jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare d jsonb; m jsonb := coalesce(p->'meta', '{}'); hs jsonb := coalesce(p->'headers', '[]'); rows jsonb := coalesce(p->'rows', '[]');
  cols jsonb; nc int; i int; j int; r jsonb; v text; c jsonb; t text; errs jsonb := '[]'; nerr int := 0; bad int := 0; rowbad boolean;
  seen jsonb := '{}'; tally jsonb := '{}'; bld text[]; ids jsonb := '[]'; opts text[]; num numeric; diff text := ''; n int;
begin
  if jsonb_typeof(rows) <> 'array' or jsonb_array_length(rows) > 20000 then raise exception 'too many rows'; end if;
  if coalesce(m->>'id', '') = '' then
    return jsonb_build_object('ok', false, 'structure', 'not_template', 'msg', 'الملف ليس قالباً من المنصة — نزّل القالب ثم عبّئه');
  end if;
  d := public.nv_xtpl_def(m->>'id');
  if d is null then return jsonb_build_object('ok', false, 'structure', 'unknown', 'msg', 'قالب غير معروف: ' || (m->>'id')); end if;
  if not coalesce((d->>'active')::boolean, true) then return jsonb_build_object('ok', false, 'structure', 'inactive', 'msg', 'هذا القالب متوقف'); end if;
  if public.nv_price_num(m->'ver', -1) <> (d->>'ver')::numeric then
    return jsonb_build_object('ok', false, 'structure', 'old_version', 'template', d->>'id', 'ver', (d->>'ver')::int,
      'msg', 'الملف من إصدار قديم للقالب (' || coalesce(m->>'ver', '?') || ') — نزّل الإصدار الحالي (' || (d->>'ver') || ') وانقل بياناتك إليه');
  end if;
  if coalesce(m->>'fp', '') <> (d->>'fp') then diff := 'بصمة القالب'; end if;
  if coalesce(p->>'sheet', '') <> (d->>'sheet') then diff := diff || case when diff = '' then '' else '، ' end || 'اسم الورقة'; end if;
  cols := d->'cols'; nc := jsonb_array_length(cols);
  if jsonb_typeof(hs) <> 'array' or jsonb_array_length(hs) <> nc then
    diff := diff || case when diff = '' then '' else '، ' end || 'عدد الأعمدة (' || coalesce(jsonb_array_length(hs), 0) || ' بدل ' || nc || ')';
  else
    for i in 0 .. nc - 1 loop
      if btrim(coalesce(hs->>i, '')) <> btrim(cols->i->>'h') then
        diff := diff || case when diff = '' then '' else '، ' end || 'العمود ' || (i + 1) || ' «' || coalesce(hs->>i, '') || '» بدل «' || (cols->i->>'h') || '»';
        exit;
      end if;
    end loop;
  end if;
  if diff <> '' then
    return jsonb_build_object('ok', false, 'structure', 'modified', 'template', d->>'id', 'ver', (d->>'ver')::int,
      'msg', 'تم تعديل شكل القالب (' || diff || ') — نزّل القالب الأصلي وانقل بياناتك إليه دون تغيير الأعمدة');
  end if;
  if coalesce(p->'ctx'->>'req', '') <> '' and coalesce(m->>'req', '') <> (p->'ctx'->>'req') then
    return jsonb_build_object('ok', false, 'structure', 'other_request', 'template', d->>'id', 'msg', 'هذا الملف نُزِّل لطلب آخر — نزّل القالب من صفحة طلبك');
  end if;
  if jsonb_typeof(p->'ctx'->'buildings') = 'array' then select array_agg(btrim(x)) into bld from jsonb_array_elements_text(p->'ctx'->'buildings') x; end if;
  n := jsonb_array_length(rows);
  for i in 0 .. n - 1 loop
    r := rows->i; rowbad := false;
    if jsonb_typeof(r) <> 'array' then continue; end if;
    -- a completely empty row is ignored
    if not exists(select 1 from jsonb_array_elements_text(r) x where btrim(x) <> '') then continue; end if;
    for j in 0 .. nc - 1 loop
      c := cols->j; t := c->>'t'; v := btrim(coalesce(r->>j, ''));
      if v = '' then
        if coalesce((c->>'req')::boolean, false) then rowbad := true; nerr := nerr + 1;
          if jsonb_array_length(errs) < 300 then errs := errs || jsonb_build_object('r', i + 2, 'c', j + 1, 'h', c->>'h', 'm', 'مطلوب'); end if;
        end if;
        continue;
      end if;
      declare e text := null;
      begin
        if t in ('number', 'int') then
          if v !~ '^-?[0-9]+(\.[0-9]+)?$' then e := 'يجب أن يكون رقماً';
          else num := v::numeric;
            if t = 'int' and num <> trunc(num) then e := 'يجب أن يكون عدداً صحيحاً';
            elsif jsonb_typeof(c->'min') = 'number' and num < (c->>'min')::numeric then e := 'أقل من ' || (c->>'min');
            elsif jsonb_typeof(c->'max') = 'number' and num > (c->>'max')::numeric then e := 'أكبر من ' || (c->>'max'); end if;
          end if;
        elsif t = 'date' then
          if v !~ '^\d{4}-\d{2}-\d{2}$' then e := 'تاريخ بالشكل YYYY-MM-DD';
          else begin perform v::date; exception when others then e := 'تاريخ غير صحيح'; end; end if;
        elsif t in ('list', 'yesno') then
          opts := public.nv_xtpl_opts(c);
          if t = 'yesno' then v := case when lower(v) in ('نعم','yes','y','1','true') then 'نعم' when lower(v) in ('لا','no','n','0','false') then 'لا' else v end; end if;
          if not (v = any(opts)) then e := 'قيمة غير مسموحة (المسموح: ' || array_to_string(opts[1:8], '، ') || case when array_length(opts, 1) > 8 then '…' else '' end || ')';
          else tally := jsonb_set(tally, array[c->>'k'], coalesce(tally->(c->>'k'), '{}') || jsonb_build_object(v, coalesce((tally->(c->>'k')->>v)::int, 0) + 1)); end if;
        elsif t = 'email' then
          if v !~* '^[^@\s]+@[^@\s]+\.[a-z]{2,}$' then e := 'بريد إلكتروني غير صحيح'; end if;
        elsif t = 'phone' then
          if regexp_replace(v, '[\s\-+()]', '', 'g') !~ '^(9665|05|5)[0-9]{8}$' then e := 'جوال غير صحيح (05xxxxxxxx)'; end if;
        end if;
        if e is null and length(v) > coalesce(public.nv_price_num(c->'len', 0), 0)::int and public.nv_price_num(c->'len', 0) > 0 then e := 'أطول من ' || (c->>'len') || ' حرفاً'; end if;
        if e is null and length(v) > 2000 then e := 'نص طويل جداً'; end if;
        if e is null and c->>'ref' = 'bld' and bld is not null and not (v = any(bld)) then e := 'المبنى غير موجود في ملف المباني'; end if;
        if e is null and coalesce((c->>'uniq')::boolean, false) then
          if seen ? ((c->>'k') || '|' || lower(v)) then e := 'مكرر (سبق في السطر ' || (seen->>((c->>'k') || '|' || lower(v))) || ')';
          else seen := seen || jsonb_build_object((c->>'k') || '|' || lower(v), i + 2); end if;
        end if;
        if e is not null then rowbad := true; nerr := nerr + 1;
          if jsonb_array_length(errs) < 300 then errs := errs || jsonb_build_object('r', i + 2, 'c', j + 1, 'h', c->>'h', 'm', e, 'v', left(v, 60)); end if;
        end if;
      end;
    end loop;
    if rowbad then bad := bad + 1; end if;
    if btrim(coalesce(r->>0, '')) <> '' then ids := ids || to_jsonb(btrim(r->>0)); end if;
  end loop;
  n := (select count(*) from jsonb_array_elements(rows) x where jsonb_typeof(x) = 'array' and exists(select 1 from jsonb_array_elements_text(x) y where btrim(y) <> ''));
  return jsonb_build_object('ok', nerr = 0 and n > 0, 'structure', 'ok', 'template', d->>'id', 'ver', (d->>'ver')::int,
    'msg', case when n = 0 then 'الملف لا يحتوي على بيانات' when nerr = 0 then 'الملف سليم' else 'في الملف أخطاء: صحّحها ثم ارفعه مرة أخرى' end,
    'rows', n, 'ok_rows', n - bad, 'bad_rows', bad, 'errors', errs, 'total_errors', nerr, 'tally', tally, 'ids', ids);
end $f$;
revoke all on function public.nv_xtpl_check(jsonb) from public, anon, authenticated;

create or replace function public.nv_xtpl_own() returns void language plpgsql stable security definer set search_path = public as $f$
begin
  if to_regclass('public.nv_xtpl') is null then raise exception 'templates not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
end $f$;
revoke all on function public.nv_xtpl_own() from public, anon, authenticated;

create or replace function public.nv_xtpl_list() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_xtpl_own();
  execute $q$ select coalesce(jsonb_agg(public.nv_xtpl_def(id) || jsonb_build_object('ord', ord, 'builtin', builtin, 'edited', edited, 'updated_at', updated_at, 'updated_name', updated_name,
      'raw', cols) order by ord, id), '[]'::jsonb) from public.nv_xtpl $q$ into r;
  return r;
end $f$;

-- add or change a template; a change of sheet / columns / their order or types makes a new version (old files are refused from then on)
create or replace function public.nv_xtpl_save(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_id text := lower(btrim(coalesce(p->>'id', ''))); v_bad text; cur record; v_ver int; v_fp text; v_name text;
  v_use jsonb := coalesce(p->'use', '{"baseline":"req","validation":"req","reconciliation":"req"}'); v_modes text[]; k text;
begin
  perform public.nv_xtpl_own();
  if v_id !~ '^[a-z0-9_]{2,30}$' then raise exception 'invalid template: id'; end if;
  if length(btrim(coalesce(p->>'title', ''))) not between 1 and 80 then raise exception 'invalid template: title'; end if;
  if length(coalesce(p->>'sheet', '')) not between 1 and 31 or (p->>'sheet') ~ '[\[\]:*?/\\]' or (p->>'sheet') = '_solvix' then raise exception 'invalid template: sheet'; end if;
  v_bad := public.nv_xtpl_cols_ok(p->'cols');
  if v_bad is not null then raise exception 'invalid template: %', v_bad; end if;
  for k in select unnest(array['baseline','validation','reconciliation']) loop
    if coalesce(v_use->>k, '') not in ('req', 'opt', 'no') then raise exception 'invalid template: use.%', k; end if;
  end loop;
  select array_agg(x) into v_modes from jsonb_array_elements_text(coalesce(p->'modes', '["rent","service"]')) x where x in ('rent', 'service');
  if v_modes is null then raise exception 'invalid template: modes'; end if;
  select coalesce(nullif(name, ''), email) into v_name from public.nv_staff where user_id = auth.uid();
  perform pg_advisory_xact_lock(hashtext('nv_xtpl:' || v_id));
  select * into cur from public.nv_xtpl where id = v_id;
  if found then
    if p ? 'base' and (p->>'base')::int <> cur.ver then raise exception 'version conflict'; end if;
    if cur.sheet = p->>'sheet' and public.nv_xtpl_fp(v_id, cur.ver, cur.sheet, cur.cols) = public.nv_xtpl_fp(v_id, cur.ver, p->>'sheet', p->'cols') then
      v_ver := cur.ver; else v_ver := cur.ver + 1; end if;
  else
    if p ? 'base' and (p->>'base')::int <> 0 then raise exception 'version conflict'; end if;
    v_ver := 1;
  end if;
  v_fp := public.nv_xtpl_fp(v_id, v_ver, p->>'sheet', p->'cols');
  insert into public.nv_xtpl(id, title, sheet, ord, cols, use, modes, note, ver, fp, active, edited, updated_at, updated_by, updated_name)
  values (v_id, btrim(p->>'title'), p->>'sheet', coalesce(public.nv_price_num(p->'ord', 100), 100)::int, p->'cols', v_use, v_modes,
    nullif(btrim(coalesce(p->>'note', '')), ''), v_ver, v_fp, coalesce((p->>'active')::boolean, true), true, now(), auth.uid(), v_name)
  on conflict (id) do update set title = excluded.title, sheet = excluded.sheet, ord = excluded.ord, cols = excluded.cols, use = excluded.use, modes = excluded.modes,
    note = excluded.note, ver = excluded.ver, fp = excluded.fp, active = excluded.active, edited = true, updated_at = now(), updated_by = excluded.updated_by, updated_name = excluded.updated_name;
  insert into public.nv_xtpl_vers(tpl_id, ver, def, fp, note, by_name)
  values (v_id, v_ver, jsonb_build_object('title', btrim(p->>'title'), 'sheet', p->>'sheet', 'cols', p->'cols', 'use', v_use, 'modes', to_jsonb(v_modes), 'note', p->>'note'), v_fp, p->>'vnote', v_name)
  on conflict (tpl_id, ver) do update set def = excluded.def, note = coalesce(excluded.note, public.nv_xtpl_vers.note), at = now(), by_name = excluded.by_name;
  return jsonb_build_object('id', v_id, 'ver', v_ver, 'new_version', v_ver <> coalesce(cur.ver, 0));
end $f$;

create or replace function public.nv_xtpl_versions(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_xtpl_own();
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('ver', ver, 'at', at, 'by_name', by_name, 'note', note, 'def', def) order by ver desc), '[]'::jsonb)
    from public.nv_xtpl_vers where tpl_id = $1 $q$ into r using p_id;
  return r;
end $f$;

-- the owner tries a file against a template (same check the request page will use)
create or replace function public.nv_xtpl_try(p jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $f$
begin
  perform public.nv_xtpl_own();
  return public.nv_xtpl_check(p);
end $f$;

do $g$ begin
  revoke all on function public.nv_xtpl_list() from public, anon;
  revoke all on function public.nv_xtpl_save(jsonb) from public, anon;
  revoke all on function public.nv_xtpl_versions(text) from public, anon;
  revoke all on function public.nv_xtpl_try(jsonb) from public, anon;
  grant execute on function public.nv_xtpl_list() to authenticated;
  grant execute on function public.nv_xtpl_save(jsonb) to authenticated;
  grant execute on function public.nv_xtpl_versions(text) to authenticated;
  grant execute on function public.nv_xtpl_try(jsonb) to authenticated;
end $g$;

-- the three built-in templates (headers = the names the platform's own importers already read). A re-run never touches an edited one.
do $s$
declare r record;
begin
if to_regclass('public.nv_xtpl') is null then return; end if;
for r in select * from (values
 ('buildings', 'المباني', 'المباني', 10, $j$[
  {"k":"ident","h":"معرّف المبنى","t":"text","req":true,"uniq":true,"len":60,"hint":"رقم ثابت لكل مبنى لا يتكرر"},
  {"k":"name","h":"اسم المبنى","t":"text","req":true,"len":150},
  {"k":"moe","h":"رقم المبنى","t":"text","len":40,"hint":"الرقم الرسمي إن وجد"},
  {"k":"city","h":"المحافظة","t":"text","req":true,"len":80},
  {"k":"district","h":"الحي / المكتب","t":"text","len":80},
  {"k":"site","h":"الموقع","t":"text","len":120},
  {"k":"size","h":"حجم المبنى","t":"list","src":"sizes","req":true,"hint":"يؤثر في السعر"},
  {"k":"far","h":"مدينة بعيدة","t":"yesno","hint":"نعم إذا كان المبنى خارج نطاق المدن الرئيسية"},
  {"k":"lat","h":"خط العرض","t":"number","min":16,"max":33},
  {"k":"lng","h":"خط الطول","t":"number","min":34,"max":56},
  {"k":"floors","h":"عدد الأدوار","t":"int","min":0,"max":200},
  {"k":"area","h":"المساحة (م²)","t":"number","min":0},
  {"k":"rep","h":"ممثل المبنى","t":"text","len":100},
  {"k":"rep_phone","h":"جوال ممثل المبنى","t":"phone"},
  {"k":"description","h":"الوصف","t":"text","len":300}]$j$, '{"baseline":"req","validation":"req","reconciliation":"req"}', array['rent','service'],
  'كل سطر مبنى واحد. معرّف المبنى لا يتكرر، والحجم من القائمة.'),
 ('assets', 'سجل الأصول الحالي', 'سجل الأصول', 20, $j$[
  {"k":"bld","h":"معرّف المبنى","t":"text","req":true,"ref":"bld","len":60,"hint":"نفس المعرّف في ملف المباني"},
  {"k":"floor","h":"الدور","t":"text","req":true,"len":40},
  {"k":"room","h":"رقم الغرفة","t":"text","req":true,"len":40},
  {"k":"room_name","h":"اسم الغرفة","t":"text","len":80},
  {"k":"category","h":"الفئة","t":"text","req":true,"len":100},
  {"k":"type","h":"نوع الأصل","t":"text","req":true,"len":150},
  {"k":"code","h":"رمز الأصل","t":"text","len":40},
  {"k":"tag","h":"رقم الأصل","t":"text","uniq":true,"len":120,"hint":"الكود أو الرقم المثبت على الأصل إن وجد"},
  {"k":"serial","h":"الرقم التسلسلي","t":"text","len":120},
  {"k":"brand","h":"الماركة","t":"text","len":80},
  {"k":"model","h":"الموديل","t":"text","len":80},
  {"k":"condition","h":"الحالة الفنية","t":"text","len":60},
  {"k":"qty","h":"الكمية","t":"int","min":1,"max":100000}]$j$, '{"baseline":"no","validation":"req","reconciliation":"req"}', array['rent','service'],
  'سجل الأصول الموجود لدى العميل (للتدقيق والمطابقة). كل سطر أصل واحد.'),
 ('users', 'المستخدمون', 'المستخدمون', 30, $j$[
  {"k":"name","h":"الاسم","t":"text","req":true,"len":100},
  {"k":"email","h":"البريد الإلكتروني","t":"email","req":true,"uniq":true},
  {"k":"phone","h":"الجوال","t":"phone"},
  {"k":"title","h":"المسمى","t":"list","req":true,"opts":["المُقيِّم","المشرف","قائد الفريق","مدير المشروع","ضمان الجودة الفنية","ممثل الجهة المالكة"]}]$j$, '{"baseline":"opt","validation":"opt","reconciliation":"opt"}', array['rent'],
  'حسابات فريق العميل في تأجير المنصة.')
) as t(id, title, sheet, ord, cols, use, modes, note)
loop
  insert into public.nv_xtpl(id, title, sheet, ord, cols, use, modes, note, ver, fp, builtin, updated_name)
  values (r.id, r.title, r.sheet, r.ord, r.cols::jsonb, r.use::jsonb, r.modes, r.note, 1, public.nv_xtpl_fp(r.id, 1, r.sheet, r.cols::jsonb), true, 'Solvix')
  on conflict (id) do update set title = excluded.title, ord = excluded.ord, use = excluded.use, modes = excluded.modes, note = excluded.note,
    sheet = excluded.sheet, cols = excluded.cols,
    ver = public.nv_xtpl.ver + case when public.nv_xtpl_fp(public.nv_xtpl.id, 0, public.nv_xtpl.sheet, public.nv_xtpl.cols) <> public.nv_xtpl_fp(public.nv_xtpl.id, 0, excluded.sheet, excluded.cols) then 1 else 0 end,
    updated_at = now(), updated_name = 'Solvix'
    where public.nv_xtpl.builtin and not public.nv_xtpl.edited and (public.nv_xtpl.cols is distinct from excluded.cols or public.nv_xtpl.sheet is distinct from excluded.sheet or public.nv_xtpl.note is distinct from excluded.note);
  update public.nv_xtpl set fp = public.nv_xtpl_fp(id, ver, sheet, cols) where id = r.id and fp <> public.nv_xtpl_fp(id, ver, sheet, cols);
  insert into public.nv_xtpl_vers(tpl_id, ver, def, fp, by_name)
  select id, ver, jsonb_build_object('title', title, 'sheet', sheet, 'cols', cols, 'use', use, 'modes', to_jsonb(modes), 'note', note), fp, 'Solvix' from public.nv_xtpl where id = r.id
  on conflict (tpl_id, ver) do nothing;
end loop;
end $s$;

-- NV125 — public price calculator and price requests (PROVIDER / site project; tables only where nv_clients exists).
-- A visitor prices his project on the front page: every number comes from nv_price_calc (NV123) with the CURRENT price table.
-- Sending the request stores it with the server's own price, a request code RQ-YYYY-#### and a private link token, and gives the
-- client a FIXED owner code CL-####: the code of the platform client with that e-mail, else the code of his earlier request, else a
-- new one taken from the same series as nv_clients.code (so the code he gets now is the code his company keeps after provisioning).

do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;
create table if not exists public.nv_requests(
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  token text not null unique check (token ~ '^[0-9a-f]{64}$'),
  owner_code text not null,
  client_id uuid,
  name text not null, company text not null default '', email text not null, phone text not null, city text not null default '',
  mode text not null check (mode in ('rent','service')),
  kind text not null,
  input jsonb not null,
  quote jsonb not null,
  price_ver int not null default 0,
  status text not null default 'new' check (status in ('new','contacted','quoted','won','lost','cancelled')),
  note text not null default '',
  source text not null default 'calc',
  mailed_at timestamptz,
  seen_at timestamptz,
  handled_by uuid, handled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now());
create index if not exists nv_requests_created on public.nv_requests(created_at desc);
create index if not exists nv_requests_email on public.nv_requests(lower(email));
create index if not exists nv_requests_owner on public.nv_requests(lower(owner_code));
alter table public.nv_requests enable row level security;
revoke all on public.nv_requests from public, anon, authenticated;
end $m$;

-- the CL-#### series is shared by platform clients and price requests
create or replace function public.nv_client_next_code() returns text language plpgsql volatile security definer set search_path=public as $f$
declare n int;
begin
  select coalesce(max(substring(code from '^CL-([0-9]+)$')::int), 0) into n from public.nv_clients;
  if to_regclass('public.nv_requests') is not null then
    execute $q$ select greatest($1, coalesce(max(substring(owner_code from '^CL-([0-9]+)$')::int), 0)) from public.nv_requests $q$ into n using n;
  end if;
  return 'CL-' || lpad((n + 1)::text, 4, '0');
end $f$;
revoke all on function public.nv_client_next_code() from public, anon, authenticated;

create or replace function public.nv_req_phone(p text) returns text language sql immutable as $$
  select case
    when d ~ '^9665[0-9]{8}$' then '0' || substr(d, 4)
    when d ~ '^05[0-9]{8}$' then d
    when d ~ '^5[0-9]{8}$' then '0' || d
    else null end
  from (select regexp_replace(translate(coalesce(p, ''), '٠١٢٣٤٥٦٧٨٩', '0123456789'), '[^0-9]', '', 'g') d) x $$;

-- what the front page needs to draw the form: names and choices only, no prices
create or replace function public.nv_price_public() returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare c jsonb;
begin
  if to_regclass('public.nv_price_cfg') is null then return jsonb_build_object('ok', false); end if;
  c := public.nv_price_cur();
  return jsonb_build_object('ok', true, 'currency', c->>'currency', 'vat', c->'vat',
    'kinds', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l')), '{}') from jsonb_each(c->'kinds') x(k, v) where coalesce((v->>'on')::boolean, true)),
    'sizes', (select coalesce(jsonb_agg(k order by (c->'service'->'bld'->>k)::numeric desc, k), '[]') from jsonb_object_keys(c->'service'->'bld') k),
    'modules', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l')), '{}') from jsonb_each(c->'rent'->'modules') x(k, v) where coalesce((v->>'on')::boolean, true)),
    'reports', (select coalesce(jsonb_object_agg(k, jsonb_build_object('l', v->>'l')), '{}') from jsonb_each(c->'service'->'reports') x(k, v)),
    'users_incl', c->'rent'->'users_incl', 'yearly', c->'rent'->'yearly', 'terms', c->'rent'->'terms', 'vol', c->'service'->'vol', 'min_total', c->'min_total');
end $f$;

-- the clean input a visitor may send (anything else is dropped)
create or replace function public.nv_req_input(i jsonb) returns jsonb language plpgsql immutable as $f$
declare o jsonb := '{}'; b jsonb := '{}'; k text; v jsonb;
begin
  if jsonb_typeof(i) is distinct from 'object' then raise exception 'invalid request'; end if;
  o := jsonb_build_object('mode', case when i->>'mode' = 'rent' then 'rent' else 'service' end,
    'kind', left(coalesce(i->>'kind', 'baseline'), 30),
    'levels', least(6, greatest(1, coalesce(public.nv_price_num(i->'levels', 4), 4)))::int,
    'assets', least(10000000, greatest(0, coalesce(public.nv_price_num(i->'assets', 0), 0)))::bigint,
    'labels', least(10000000, greatest(0, coalesce(public.nv_price_num(i->'labels', 0), 0)))::bigint);
  if o->>'mode' = 'rent' then
    o := o || jsonb_build_object('users', least(100000, greatest(0, coalesce(public.nv_price_num(i->'users', 0), 0)))::int,
      'months', least(60, greatest(1, coalesce(public.nv_price_num(i->'months', 12), 12)))::int,
      'billing', case when i->>'billing' = 'year' then 'year' else 'month' end,
      'modules', coalesce((select jsonb_agg(distinct x) from jsonb_array_elements_text(case when jsonb_typeof(i->'modules') = 'array' then i->'modules' else '[]' end) x where x ~ '^[a-z0-9_]{1,30}$'), '[]'));
  else
    if jsonb_typeof(i->'buildings') = 'object' then
      for k, v in select * from jsonb_each(i->'buildings') loop
        if length(k) <= 30 and public.nv_price_num(v, 0) > 0 then b := b || jsonb_build_object(k, least(100000, floor(public.nv_price_num(v, 0)))::int); end if;
      end loop;
    end if;
    o := o || jsonb_build_object('buildings', b, 'far', least(100000, greatest(0, coalesce(public.nv_price_num(i->'far', 0), 0)))::int,
      'reports', left(coalesce(i->>'reports', ''), 30), 'view_months', least(60, greatest(0, coalesce(public.nv_price_num(i->'view_months', 0), 0)))::int);
  end if;
  return o;
end $f$;

-- the live price on the front page (anon). Pure computation from the current table.
create or replace function public.nv_price_quote(i jsonb) returns jsonb language plpgsql stable security definer set search_path=public as $f$
begin
  if to_regclass('public.nv_price_cfg') is null then raise exception 'pricing not available'; end if;
  return public.nv_price_calc(public.nv_price_cur(), public.nv_req_input(i));
end $f$;

-- a visitor sends his request (anon): checked, rate limited, priced by the server
create or replace function public.nv_request_new(p jsonb) returns jsonb language plpgsql security definer set search_path=public, extensions as $f$
declare v_name text := btrim(coalesce(p->>'name', '')); v_email text := lower(btrim(coalesce(p->>'email', ''))); v_phone text := public.nv_req_phone(p->>'phone');
  v_in jsonb; v_q jsonb; v_owner text; v_cl uuid; v_code text; v_tok text; v_id uuid; v_ver int := 0; v_old boolean := false; u uuid;
begin
  if to_regclass('public.nv_requests') is null then raise exception 'requests not available'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid request'; end if;
  if coalesce(p->>'website', '') <> '' then return jsonb_build_object('ok', true); end if;
  if length(v_name) not between 2 and 120 then raise exception 'name required'; end if;
  if length(v_email) > 160 or v_email !~ '^[^@\s]+@[^@\s]+\.[a-z]{2,}$' then raise exception 'invalid email'; end if;
  if v_phone is null then raise exception 'invalid phone'; end if;
  if (select count(*) from public.nv_requests where created_at > now() - interval '1 day' and (lower(email) = v_email or phone = v_phone)) >= 5 then raise exception 'too many requests'; end if;
  if (select count(*) from public.nv_requests where created_at > now() - interval '1 hour') >= 120 then raise exception 'busy'; end if;
  v_in := public.nv_req_input(coalesce(p->'input', '{}'));
  v_q := public.nv_price_calc(public.nv_price_cur(), v_in);
  begin select ver into v_ver from public.nv_price_cfg limit 1; exception when others then v_ver := 0; end;
  perform pg_advisory_xact_lock(hashtext('nv_client_code'));
  select id, code into v_cl, v_owner from public.nv_clients where lower(email) = v_email and code is not null order by created_at limit 1;
  if v_owner is null then select owner_code into v_owner from public.nv_requests where lower(email) = v_email order by created_at limit 1; end if;
  v_old := v_owner is not null;
  if v_owner is null then v_owner := public.nv_client_next_code(); end if;
  perform pg_advisory_xact_lock(hashtext('nv_request_code'));
  select 'RQ-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-' || lpad((coalesce(max(substring(code from '^RQ-\d{4}-(\d+)$')::int), 0) + 1)::text, 4, '0')
    into v_code from public.nv_requests where code like 'RQ-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-%';
  v_tok := encode(gen_random_bytes(32), 'hex');
  insert into public.nv_requests(code, token, owner_code, client_id, name, company, email, phone, city, mode, kind, input, quote, price_ver, source)
  values (v_code, v_tok, v_owner, v_cl, v_name, left(btrim(coalesce(p->>'company', '')), 160), v_email, v_phone, left(btrim(coalesce(p->>'city', '')), 80),
    v_in->>'mode', v_in->>'kind', v_in, v_q, coalesce(v_ver, 0), left(coalesce(nullif(p->>'source', ''), 'calc'), 40))
  returning id into v_id;
  -- tell the platform owner(s); a notification never blocks the request
  begin
    for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
      perform public.nv_push_add(u, 'lead', '🧮 طلب سعر جديد ' || v_code, v_name || coalesce(' — ' || nullif(left(btrim(coalesce(p->>'company', '')), 60), ''), '') || ' — ' || (v_q->>'total') || ' ' || coalesce(v_q->>'currency', 'SAR'), '#admin/requests', 'req-' || v_code);
    end loop;
  exception when others then null; end;
  return jsonb_build_object('ok', true, 'id', v_id, 'code', v_code, 'owner_code', v_owner, 'owner_known', v_old, 'token', v_tok, 'quote', v_q);
end $f$;

-- the client's private link (anon, by token): his request and its price — the request page itself comes in NV126
create or replace function public.nv_request_view(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r record;
begin
  if to_regclass('public.nv_requests') is null or coalesce(p_token, '') !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  execute 'select * from public.nv_requests where token = $1' into r using p_token;
  if r.id is null then raise exception 'invalid link'; end if;
  execute 'update public.nv_requests set seen_at = now() where id = $1 and seen_at is null' using r.id;
  return jsonb_build_object('code', r.code, 'owner_code', r.owner_code, 'name', r.name, 'company', r.company, 'email', r.email, 'phone', r.phone, 'city', r.city,
    'mode', r.mode, 'kind', r.kind, 'input', r.input, 'quote', r.quote, 'status', r.status, 'created_at', r.created_at);
end $f$;

-- service role (solvix-mail kind «request»): the welcome mail, once, within 30 minutes
create or replace function public.nv_request_mail_claim(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r record;
begin
  execute 'update public.nv_requests set mailed_at = now() where id = $1 and mailed_at is null and created_at > now() - interval ''30 minutes'' returning *' into r using p_id;
  if r.id is null then return null; end if;
  return jsonb_build_object('to', r.email, 'name', r.name, 'company', r.company, 'code', r.code, 'owner_code', r.owner_code, 'token', r.token,
    'mode', r.mode, 'kind', r.kind, 'total', r.quote->'total', 'currency', r.quote->'currency', 'contact', coalesce((select data->'contact' from public.nv_settings limit 1), '{}'));
end $f$;

-- the platform team: list and follow
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', id, 'code', code, 'owner_code', owner_code, 'client_id', client_id, 'name', name, 'company', company,
      'email', email, 'phone', phone, 'city', city, 'mode', mode, 'kind', kind, 'input', input, 'total', quote->'total', 'quote', quote, 'price_ver', price_ver,
      'status', status, 'note', note, 'mailed', mailed_at is not null, 'seen_at', seen_at, 'created_at', created_at, 'handled_at', handled_at) order by created_at desc), '[]')
    from public.nv_requests where created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

create or replace function public.nv_request_set(p_id uuid, p_status text, p_note text default null) returns jsonb language plpgsql security definer set search_path=public as $f$
declare n int;
begin
  if not coalesce(public.nv_plat('leads', true), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  if p_status not in ('new','contacted','quoted','won','lost','cancelled') then raise exception 'invalid status'; end if;
  execute 'update public.nv_requests set status = $2, note = coalesce(left($3, 2000), note), handled_by = auth.uid(), handled_at = now(), updated_at = now() where id = $1'
    using p_id, p_status, p_note;
  get diagnostics n = row_count;
  if n = 0 then raise exception 'not found'; end if;
  return jsonb_build_object('ok', true);
end $f$;

do $g$ begin
  revoke all on function public.nv_req_input(jsonb) from public, anon, authenticated;
  revoke all on function public.nv_request_mail_claim(uuid) from public, anon, authenticated;
  grant execute on function public.nv_request_mail_claim(uuid) to service_role;
  revoke all on function public.nv_price_public() from public;
  revoke all on function public.nv_price_quote(jsonb) from public;
  revoke all on function public.nv_request_new(jsonb) from public;
  revoke all on function public.nv_request_view(text) from public;
  grant execute on function public.nv_price_public(), public.nv_price_quote(jsonb), public.nv_request_new(jsonb), public.nv_request_view(text) to anon, authenticated;
  revoke all on function public.nv_requests_list(int) from public, anon;
  revoke all on function public.nv_request_set(uuid, text, text) from public, anon;
  grant execute on function public.nv_requests_list(int), public.nv_request_set(uuid, text, text) to authenticated;
end $g$;

-- NV126 — the client's request page (#req/<token>) (PROVIDER / site project; tables only where nv_clients exists).
-- With his private link the client edits his project data (working mode, kind, levels, counts, project name / city / start / notes),
-- downloads the protected templates his project needs (NV124, by kind and working mode), fills and uploads them. Each upload is
-- checked by nv_xtpl_check (NV124) on the server; a good file is stored and DRIVES the price: the buildings file sets the buildings
-- by size and the far ones, the asset register sets the asset count. The quote is always recomputed by nv_price_calc (NV123).

do $m$ begin
if to_regclass('public.nv_requests') is null then return; end if;
alter table public.nv_requests add column if not exists project jsonb not null default '{}';
alter table public.nv_requests add column if not exists ready_at timestamptz;
alter table public.nv_requests add column if not exists edits int not null default 0;
alter table public.nv_requests add column if not exists typed jsonb;  -- what the client typed; input = typed + what the good files say
create table if not exists public.nv_request_files(
  request_id uuid not null references public.nv_requests(id) on delete cascade,
  tpl_id text not null,
  ver int not null,
  file_name text not null default '',
  ok boolean not null,
  structure text not null,
  msg text not null default '',
  rows int not null default 0,
  bad_rows int not null default 0,
  total_errors int not null default 0,
  errors jsonb not null default '[]',
  tally jsonb not null default '{}',
  ids jsonb not null default '[]',
  data jsonb,
  tries int not null default 1,
  at timestamptz not null default now(),
  primary key (request_id, tpl_id));
alter table public.nv_request_files enable row level security;
revoke all on public.nv_request_files from public, anon, authenticated;
create table if not exists public.nv_request_uploads(request_id uuid not null, at timestamptz not null default now());
create index if not exists nv_request_uploads_i on public.nv_request_uploads(request_id, at);
alter table public.nv_request_uploads enable row level security;
revoke all on public.nv_request_uploads from public, anon, authenticated;
end $m$;

-- the request of a private link (internal)
create or replace function public.nv_req_by_token(p_token text) returns public.nv_requests language plpgsql stable security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  if coalesce(p_token, '') !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_requests where token = p_token;
  if r.id is null then raise exception 'invalid link'; end if;
  return r;
end $f$;

-- the templates a request needs: active, offered for its working mode, and not «no» for its kind
create or replace function public.nv_req_tpls(p_mode text, p_kind text) returns jsonb language sql stable security definer set search_path=public as $$
  select coalesce(jsonb_agg(public.nv_xtpl_def(id) || jsonb_build_object('need', use->>p_kind) order by ord, id), '[]')
  from public.nv_xtpl where active and p_mode = any(modes) and coalesce(use->>p_kind, 'no') in ('req','opt') $$;

-- the input with what the good files say (buildings by size + far from the buildings file, assets from the asset register)
create or replace function public.nv_req_apply(p_id uuid, p_in jsonb) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare i jsonb := p_in; f record; s text; n int; b jsonb := '{}'; d jsonb; qi int;
begin
  if i->>'mode' = 'service' then
    select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'buildings' and ok;
    if f.request_id is not null then
      for s, n in select k, (v)::int from jsonb_each_text(coalesce(f.tally->'size', '{}')) x(k, v) loop b := b || jsonb_build_object(s, n); end loop;
      i := i || jsonb_build_object('buildings', b, 'far', coalesce((f.tally->'far'->>'نعم')::int, 0), 'from_file', jsonb_build_object('buildings', f.rows));
    end if;
  end if;
  select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'assets' and ok;
  if f.request_id is not null then
    d := public.nv_xtpl_def('assets');
    select i2 - 1 into qi from jsonb_array_elements(d->'cols') with ordinality x(c, i2) where c->>'k' = 'qty';
    i := i || jsonb_build_object('assets', coalesce((select sum(greatest(1, coalesce(nullif(r->>qi, '')::numeric, 1))) from jsonb_array_elements(f.data) r), f.rows))
          || jsonb_build_object('from_file', coalesce(i->'from_file', '{}') || jsonb_build_object('assets', f.rows));
  end if;
  return i;
end $f$;

-- what the page shows (anon, by link)
create or replace function public.nv_request_page(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; t jsonb; fl jsonb; need int; good int;
begin
  r := public.nv_req_by_token(p_token);
  update public.nv_requests set seen_at = coalesce(seen_at, now()) where id = r.id;
  t := public.nv_req_tpls(r.mode, r.kind);
  select coalesce(jsonb_object_agg(tpl_id, jsonb_build_object('ver', ver, 'file_name', file_name, 'ok', ok, 'structure', structure, 'msg', msg, 'rows', rows, 'bad_rows', bad_rows,
      'total_errors', total_errors, 'errors', errors, 'tally', tally, 'at', at, 'stale', ver <> coalesce((public.nv_xtpl_def(tpl_id)->>'ver')::int, ver))), '{}')
    into fl from public.nv_request_files where request_id = r.id;
  select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and coalesce((fl->(x->>'id')->>'ok')::boolean, false))
    into need, good from jsonb_array_elements(t) x;
  return jsonb_build_object('code', r.code, 'owner_code', r.owner_code, 'name', r.name, 'company', r.company, 'email', r.email, 'phone', r.phone, 'city', r.city,
    'mode', r.mode, 'kind', r.kind, 'input', r.input, 'typed', coalesce(r.typed, r.input), 'quote', r.quote, 'status', r.status, 'project', r.project, 'created_at', r.created_at,
    'editable', r.status in ('new','contacted','quoted'), 'templates', t, 'files', fl, 'need', need, 'good', good, 'ready', need = good);
end $f$;

-- recompute and store the price after any change; tell the platform owners once when every required file is good
create or replace function public.nv_req_reprice(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; i jsonb; q jsonb; need int; good int; v int := 0; u uuid;
begin
  select * into r from public.nv_requests where id = p_id;
  i := public.nv_req_apply(r.id, public.nv_req_input(coalesce(r.typed, r.input)));
  begin q := public.nv_price_calc(public.nv_price_cur(), public.nv_req_input(i)); exception when others then q := r.quote || jsonb_build_object('error', sqlerrm); end;
  begin select ver into v from public.nv_price_cfg limit 1; exception when others then v := 0; end;
  select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and exists(select 1 from public.nv_request_files f where f.request_id = r.id and f.tpl_id = x->>'id' and f.ok))
    into need, good from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x;
  update public.nv_requests set input = i, quote = q, price_ver = coalesce(v, 0), updated_at = now(),
    ready_at = case when need = good then coalesce(ready_at, now()) else null end where id = r.id;
  if need = good and r.ready_at is null and need > 0 then
    begin
      for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
        perform public.nv_push_add(u, 'lead', '📎 اكتملت ملفات الطلب ' || r.code, r.name || ' — ' || coalesce(q->>'total', '') || ' ' || coalesce(q->>'currency', 'SAR'), '#admin/requests', 'reqok-' || r.code);
      end loop;
    exception when others then null; end;
  end if;
  return q;
end $f$;

-- the client edits his project data (anon, by link): the input is cleaned, the file counts win, the price is recomputed
create or replace function public.nv_request_update(p_token text, p jsonb) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; i jsonb; pr jsonb := '{}'; k text;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  if r.edits >= 300 then raise exception 'too many changes'; end if;
  if jsonb_typeof(p->'input') = 'object' then
    i := public.nv_req_input(p->'input');
    perform public.nv_price_calc(public.nv_price_cur(), i);  -- refuse an input that cannot be priced (kind off, nothing to price…)
  else i := coalesce(r.typed, public.nv_req_input(r.input)); end if;
  if jsonb_typeof(p->'project') = 'object' then
    for k in select unnest(array['name','city','start','notes','sites']) loop
      if coalesce(p->'project'->>k, '') <> '' then pr := pr || jsonb_build_object(k, left(btrim(p->'project'->>k), case when k = 'notes' then 2000 else 160 end)); end if;
    end loop;
    if pr ? 'start' and (pr->>'start') !~ '^\d{4}-\d{2}-\d{2}$' then pr := pr - 'start'; end if;
  else pr := r.project; end if;
  update public.nv_requests set typed = i, input = i, mode = i->>'mode', kind = i->>'kind', project = pr, edits = edits + 1, updated_at = now() where id = r.id;
  perform public.nv_req_reprice(r.id);
  return public.nv_request_page(p_token);
end $f$;

-- the client uploads a filled template (anon, by link): checked by nv_xtpl_check, stored, and the price follows
create or replace function public.nv_request_upload(p_token text, p_tpl text, p jsonb) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; t jsonb; chk jsonb; bld jsonb; v_ok boolean; a jsonb; d jsonb;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  select x into t from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x where x->>'id' = p_tpl;
  if t is null then raise exception 'template not needed'; end if;
  if (select count(*) from public.nv_request_uploads where request_id = r.id and at > now() - interval '1 day') >= 60 then raise exception 'too many uploads'; end if;
  if pg_column_size(p) > 12000000 then raise exception 'file too large'; end if;
  insert into public.nv_request_uploads(request_id) values (r.id);
  select to_jsonb(coalesce(ids, '[]')) into bld from public.nv_request_files where request_id = r.id and tpl_id = 'buildings' and ok;
  chk := public.nv_xtpl_check(jsonb_build_object('meta', p->'meta', 'sheet', p->'sheet', 'headers', p->'headers', 'rows', p->'rows',
    'ctx', jsonb_build_object('req', r.code) || case when p_tpl <> 'buildings' and bld is not null then jsonb_build_object('buildings', bld) else '{}' end));
  v_ok := coalesce((chk->>'ok')::boolean, false);
  insert into public.nv_request_files(request_id, tpl_id, ver, file_name, ok, structure, msg, rows, bad_rows, total_errors, errors, tally, ids, data)
  values (r.id, p_tpl, coalesce((chk->>'ver')::int, (t->>'ver')::int), left(coalesce(p->>'file', ''), 200), v_ok, coalesce(chk->>'structure', 'error'), coalesce(chk->>'msg', ''),
    coalesce((chk->>'rows')::int, 0), coalesce((chk->>'bad_rows')::int, 0), coalesce((chk->>'total_errors')::int, 0), coalesce(chk->'errors', '[]'), coalesce(chk->'tally', '{}'),
    case when v_ok then coalesce(chk->'ids', '[]') else '[]' end, case when v_ok then p->'rows' end)
  on conflict (request_id, tpl_id) do update set ver = excluded.ver, file_name = excluded.file_name, ok = excluded.ok, structure = excluded.structure, msg = excluded.msg,
    rows = excluded.rows, bad_rows = excluded.bad_rows, total_errors = excluded.total_errors, errors = excluded.errors, tally = excluded.tally, ids = excluded.ids,
    data = excluded.data, tries = public.nv_request_files.tries + 1, at = now();
  -- a new buildings file: the stored asset register is checked again against its buildings
  if p_tpl = 'buildings' and v_ok then
    select data into d from public.nv_request_files where request_id = r.id and tpl_id = 'assets' and ok;
    if d is not null then
      a := public.nv_xtpl_def('assets');
      chk := public.nv_xtpl_check(jsonb_build_object('meta', jsonb_build_object('id', 'assets', 'ver', a->'ver', 'fp', a->>'fp', 'req', r.code), 'sheet', a->>'sheet',
        'headers', (select jsonb_agg(c->'h' order by n) from jsonb_array_elements(a->'cols') with ordinality x(c, n)), 'rows', d,
        'ctx', jsonb_build_object('req', r.code, 'buildings', (select ids from public.nv_request_files where request_id = r.id and tpl_id = 'buildings'))));
      update public.nv_request_files set ok = coalesce((chk->>'ok')::boolean, false), structure = coalesce(chk->>'structure', 'error'),
        msg = case when coalesce((chk->>'ok')::boolean, false) then msg else 'أُعيد فحص السجل بعد تغيير ملف المباني: ' || coalesce(chk->>'msg', '') end,
        bad_rows = coalesce((chk->>'bad_rows')::int, 0), total_errors = coalesce((chk->>'total_errors')::int, 0), errors = coalesce(chk->'errors', '[]'),
        data = case when coalesce((chk->>'ok')::boolean, false) then data end
      where request_id = r.id and tpl_id = 'assets';
    end if;
  end if;
  perform public.nv_req_reprice(r.id);
  return public.nv_request_page(p_token) || jsonb_build_object('check', chk - 'ids');
end $f$;

create or replace function public.nv_request_file_del(p_token text, p_tpl text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  delete from public.nv_request_files where request_id = r.id and tpl_id = p_tpl;
  perform public.nv_req_reprice(r.id);
  return public.nv_request_page(p_token);
end $f$;

-- the platform team: the list adds the project, the files and readiness; a stored file can be read back
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'code', q.code, 'owner_code', q.owner_code, 'client_id', q.client_id, 'name', q.name, 'company', q.company,
      'email', q.email, 'phone', q.phone, 'city', q.city, 'mode', q.mode, 'kind', q.kind, 'input', q.input, 'total', q.quote->'total', 'quote', q.quote, 'price_ver', q.price_ver,
      'status', q.status, 'note', q.note, 'mailed', q.mailed_at is not null, 'seen_at', q.seen_at, 'created_at', q.created_at, 'handled_at', q.handled_at,
      'project', q.project, 'ready_at', q.ready_at,
      'files', (select coalesce(jsonb_agg(jsonb_build_object('tpl', f.tpl_id, 'ok', f.ok, 'rows', f.rows, 'errors', f.total_errors, 'at', f.at, 'file', f.file_name) order by f.tpl_id), '[]')
                from public.nv_request_files f where f.request_id = q.id)) order by q.created_at desc), '[]')
    from public.nv_requests q where q.created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

create or replace function public.nv_request_file_get(p_id uuid, p_tpl text) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare f record; d jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into f from public.nv_request_files where request_id = p_id and tpl_id = p_tpl;
  if f.request_id is null then raise exception 'not found'; end if;
  d := public.nv_xtpl_def(p_tpl);
  return jsonb_build_object('tpl', p_tpl, 'ver', f.ver, 'ok', f.ok, 'file', f.file_name, 'sheet', d->>'sheet',
    'headers', (select jsonb_agg(c->'h' order by n) from jsonb_array_elements(d->'cols') with ordinality x(c, n)), 'rows', coalesce(f.data, '[]'), 'errors', f.errors);
end $f$;

do $g$ begin
  revoke all on function public.nv_req_by_token(text), public.nv_req_tpls(text, text), public.nv_req_apply(uuid, jsonb), public.nv_req_reprice(uuid) from public, anon, authenticated;
  revoke all on function public.nv_request_page(text), public.nv_request_update(text, jsonb), public.nv_request_upload(text, text, jsonb), public.nv_request_file_del(text, text) from public;
  grant execute on function public.nv_request_page(text), public.nv_request_update(text, jsonb), public.nv_request_upload(text, text, jsonb), public.nv_request_file_del(text, text) to anon, authenticated;
  revoke all on function public.nv_request_file_get(uuid, text) from public, anon;
  grant execute on function public.nv_request_file_get(uuid, text) to authenticated;
end $g$;

-- NV127 — save with reminders, the formal quotation (QT-YYYY-####) and payment from the client's request page (PROVIDER / site project;
-- does nothing in a client database: everything is guarded by nv_requests).
-- * Save: the client keeps his link and turns e-mail reminders on / off (2, then 5, then 7 days without activity; at most 3).
-- * Quote: once every required file is good, the client issues a formal quotation; it is a frozen copy (input, price, project, seller,
--   buyer, SHA-256) valid 30 days. Issuing again with the same data returns the same quotation; any change supersedes the old one.
-- * Order: from a valid quotation the client chooses (a) a contract accepted with a code sent to his e-mail (NV76 solvix-contract),
--   after which the invoice is issued, or (b) direct payment: he accepts the quotation terms and the invoice is issued at once.
--   The invoice is the NV78 tax invoice (numbering, QR, chained hash) paid on its page through the gateway (solvix-pay / Moyasar).
-- * Paid: the request becomes «paid» and the platform owners are told; preparing the client's space is NV128 (owner approval).
-- Idempotent: safe to run again.

do $m$
declare c record;
begin
if to_regclass('public.nv_requests') is null then return; end if;
for c in select conname from pg_constraint where conrelid = 'public.nv_requests'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%status%' loop
  execute format('alter table public.nv_requests drop constraint %I', c.conname);
end loop;
alter table public.nv_requests add constraint nv_requests_status_check check (status in ('new','contacted','quoted','ordered','paid','won','lost','cancelled'));
alter table public.nv_requests add column if not exists remind boolean not null default true;
alter table public.nv_requests add column if not exists remind_n int not null default 0;
alter table public.nv_requests add column if not exists remind_at timestamptz;
alter table public.nv_requests add column if not exists saved_at timestamptz;
alter table public.nv_requests add column if not exists quote_id uuid;
alter table public.nv_requests add column if not exists contract_id uuid;
alter table public.nv_requests add column if not exists invoice_id uuid;
alter table public.nv_requests add column if not exists pay_mode text;
alter table public.nv_requests add column if not exists ordered_at timestamptz;
alter table public.nv_requests add column if not exists paid_at timestamptz;
alter table public.nv_requests add column if not exists accept jsonb;
alter table public.nv_requests add column if not exists buyer jsonb not null default '{}';
create table if not exists public.nv_quotes(
  id uuid primary key default gen_random_uuid(),
  no text not null unique,
  request_id uuid not null references public.nv_requests(id) on delete restrict,
  ver int not null,
  status text not null default 'issued' check (status in ('issued','superseded','ordered')),
  issued_at timestamptz not null default now(),
  valid_until date not null,
  input jsonb not null, quote jsonb not null, price_ver int not null default 0,
  project jsonb not null default '{}', buyer jsonb not null, seller jsonb not null,
  hash text not null,
  unique (request_id, ver));
alter table public.nv_quotes enable row level security;
revoke all on public.nv_quotes from public, anon, authenticated;
grant all on public.nv_quotes to service_role;
if to_regclass('public.nv_invoices') is not null then
  alter table public.nv_invoices alter column client_id drop not null;
  alter table public.nv_invoices add column if not exists request_id uuid;
end if;
if to_regclass('public.nv_contracts') is not null then
  alter table public.nv_contracts add column if not exists request_id uuid;
  alter table public.nv_contracts add column if not exists customer text;
end if;
end $m$;

-- the seller block of a quotation (the NV78 billing data; «Solvix» until it is filled)
create or replace function public.nv_req_seller() returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare b record;
begin
  begin select * into b from public.nv_billing where id = 1; exception when others then b := null; end;
  if b is null then return jsonb_build_object('name', 'Solvix', 'ready', false); end if;
  return jsonb_build_object('name', coalesce(nullif(b.seller_ar, ''), 'Solvix'), 'name_en', b.seller_en, 'vat_no', b.vat_no, 'cr_no', b.cr_no,
    'address', b.address, 'city', b.city, 'bank', b.bank, 'iban', b.iban, 'footer', b.footer, 'ready', public.nv_vat_ok(b.vat_no) and length(trim(b.seller_ar)) > 0);
end $f$;

-- the public view of one quotation
create or replace function public.nv_req_quote_view(q public.nv_quotes) returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('no', q.no, 'ver', q.ver, 'status', case when q.status = 'issued' and q.valid_until < (now() at time zone 'Asia/Riyadh')::date then 'expired' else q.status end,
    'issued_at', q.issued_at, 'valid_until', q.valid_until, 'input', q.input, 'quote', q.quote, 'project', q.project, 'buyer', q.buyer, 'seller', q.seller, 'hash', q.hash,
    'code', (select code from public.nv_requests where id = q.request_id), 'owner_code', (select owner_code from public.nv_requests where id = q.request_id)) $$;

-- required files of a request: need / good
create or replace function public.nv_req_files_ok(r public.nv_requests) returns boolean language plpgsql stable security definer set search_path=public as $f$
declare need int; good int;
begin
  select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and exists(select 1 from public.nv_request_files f where f.request_id = r.id and f.tpl_id = x->>'id' and f.ok))
    into need, good from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x;
  return need = good;
end $f$;

-- what the request page shows under the steps: save, quotation, order, payment
create or replace function public.nv_request_deal(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes; kj jsonb; ij jsonb;
begin
  r := public.nv_req_by_token(p_token);
  select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
  select jsonb_build_object('no', k.no, 'token', k.token, 'accepted_at', k.accepted_at, 'status', case when k.status = 'sent' and k.expires_at < now() then 'expired' else k.status end)
    into kj from public.nv_contracts k where k.id = r.contract_id;
  select jsonb_build_object('no', i.no, 'token', i.token, 'status', i.status, 'total', i.total, 'paid', i.paid, 'due_date', i.due_date)
    into ij from public.nv_invoices i where i.id = r.invoice_id;
  return jsonb_build_object('status', r.status, 'remind', r.remind, 'saved_at', r.saved_at, 'remind_n', r.remind_n, 'pay_mode', r.pay_mode,
    'ordered_at', r.ordered_at, 'paid_at', r.paid_at, 'buyer', r.buyer, 'files_ok', public.nv_req_files_ok(r),
    'quote', case when q.id is not null then public.nv_req_quote_view(q) end,
    'quotes', coalesce((select jsonb_agg(jsonb_build_object('no', x.no, 'ver', x.ver, 'issued_at', x.issued_at, 'total', x.quote->'total',
        'status', case when x.status = 'issued' and x.valid_until < (now() at time zone 'Asia/Riyadh')::date then 'expired' else x.status end) order by x.ver desc)
      from public.nv_quotes x where x.request_id = r.id), '[]'),
    'contract', kj, 'invoice', ij,
    'seller_ready', coalesce((public.nv_req_seller()->>'ready')::boolean, false),
    'contract_ok', exists(select 1 from public.nv_contract_templates t where t.active and t.kind = case when r.mode = 'rent' then 'licence' else 'service' end));
end $f$;

-- save: keep the link and choose e-mail reminders
create or replace function public.nv_request_save(p_token text, p_remind boolean) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  r := public.nv_req_by_token(p_token);
  update public.nv_requests set saved_at = coalesce(saved_at, now()), remind = coalesce(p_remind, true), remind_n = case when coalesce(p_remind, true) and not remind then 0 else remind_n end where id = r.id;
  return public.nv_request_deal(p_token);
end $f$;

-- the formal quotation: every required file good, the stored price; same data → the same quotation, a change → a new one
create or replace function public.nv_request_quote(p_token text) returns jsonb language plpgsql security definer set search_path=public, extensions as $f$
declare r public.nv_requests; q public.nv_quotes; v_no text; v_n int; v_key text; v_buyer jsonb; v_seller jsonb; v_until date; v_ver int; u uuid;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  perform public.nv_req_reprice(r.id);
  select * into r from public.nv_requests where id = r.id for update;
  if not public.nv_req_files_ok(r) then raise exception 'files incomplete'; end if;
  if r.quote is null or r.quote ? 'error' or coalesce((r.quote->>'total')::numeric, 0) <= 0 then raise exception 'price unavailable'; end if;
  select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
  if q.id is not null and q.status = 'issued' and q.valid_until >= (now() at time zone 'Asia/Riyadh')::date and q.input = r.input and q.quote = r.quote
     and q.price_ver = coalesce(r.price_ver, 0) and q.project = coalesce(r.project, '{}') then
    return public.nv_req_quote_view(q) || jsonb_build_object('reused', true);
  end if;
  if (select count(*) from public.nv_quotes where request_id = r.id and issued_at > now() - interval '1 day') >= 20 then raise exception 'too many quotes'; end if;
  update public.nv_quotes set status = 'superseded' where request_id = r.id and status = 'issued';
  v_seller := public.nv_req_seller();
  v_buyer := jsonb_build_object('name', r.name, 'company', r.company, 'email', r.email, 'phone', r.phone, 'city', r.city, 'owner_code', r.owner_code) || coalesce(r.buyer, '{}');
  v_until := (now() at time zone 'Asia/Riyadh')::date + 30;
  v_ver := coalesce(q.ver, 0) + 1;
  perform pg_advisory_xact_lock(hashtext('nv_quotes'));
  v_key := 'QT-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY');
  insert into public.nv_inv_seq(k, n) values (v_key, 0) on conflict do nothing;
  update public.nv_inv_seq set n = n + 1 where k = v_key returning n into v_n;
  v_no := v_key || '-' || lpad(v_n::text, 4, '0');
  insert into public.nv_quotes(no, request_id, ver, valid_until, input, quote, price_ver, project, buyer, seller, hash)
  values (v_no, r.id, v_ver, v_until, r.input, r.quote, coalesce(r.price_ver, 0), coalesce(r.project, '{}'), v_buyer, v_seller,
    encode(digest(v_no || '|' || r.code || '|' || r.input::text || '|' || r.quote::text || '|' || coalesce(r.project, '{}')::text || '|' || v_until::text, 'sha256'), 'hex'))
  returning * into q;
  update public.nv_requests set quote_id = q.id, status = 'quoted', updated_at = now() where id = r.id;
  begin
    for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
      perform public.nv_push_add(u, 'lead', '📄 عرض سعر ' || q.no, r.code || ' — ' || coalesce(r.company, r.name) || ' — ' || coalesce(r.quote->>'total', '') || ' SAR', '#admin/requests', 'qt-' || r.code);
    end loop;
  exception when others then null; end;
  return public.nv_req_quote_view(q) || jsonb_build_object('reused', false);
end $f$;

-- read a quotation of this request (null = the latest), for printing
create or replace function public.nv_request_quote_get(p_token text, p_no text default null) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes;
begin
  r := public.nv_req_by_token(p_token);
  select * into q from public.nv_quotes where request_id = r.id and (p_no is null or no = p_no) order by ver desc limit 1;
  if q.id is null then raise exception 'quote not found'; end if;
  return public.nv_req_quote_view(q);
end $f$;

-- one NV78 invoice / credit note from ready snapshots (no client account exists yet for a request); internal
create or replace function public.nv_inv_make_snap(p_kind text, p_ref uuid, p_req uuid, p_contract uuid, p_buyer jsonb, p_lines jsonb, p_sub numeric, p_pct numeric,
  p_note text, p_who text) returns public.nv_invoices
language plpgsql security definer set search_path=public, extensions as $f$
declare b public.nv_billing; o public.nv_invoices; v_vat numeric; v_total numeric; v_key text; v_n int; v_no text; v_prev text; v_at timestamptz := now(); v_seller jsonb;
begin
  select * into b from public.nv_billing where id = 1;
  if b.id is null or length(trim(b.seller_ar)) = 0 or not public.nv_vat_ok(b.vat_no) then raise exception 'seller VAT number required'; end if;
  if p_sub is null or p_sub <= 0 then raise exception 'invoice total must be positive'; end if;
  v_vat := round(p_sub * p_pct / 100, 2); v_total := p_sub + v_vat;
  perform pg_advisory_xact_lock(hashtext('nv_invoices'));
  v_key := (case when p_kind = 'credit' then 'CRN-' else 'INV-' end) || to_char(v_at at time zone 'Asia/Riyadh', 'YYYY');
  insert into public.nv_inv_seq(k, n) values (v_key, 0) on conflict do nothing;
  update public.nv_inv_seq set n = n + 1 where k = v_key returning n into v_n;
  v_no := v_key || '-' || lpad(v_n::text, 5, '0');
  select hash into v_prev from public.nv_invoices order by created_at desc, no desc limit 1;
  v_seller := jsonb_build_object('name', b.seller_ar, 'name_en', b.seller_en, 'vat_no', b.vat_no, 'cr_no', b.cr_no, 'address', b.address, 'city', b.city,
    'bank', b.bank, 'iban', b.iban, 'footer', b.footer);
  insert into public.nv_invoices(no, kind, ref_id, client_id, contract_id, request_id, token, issue_at, due_date, seller, buyer, simplified,
      lines, subtotal, vat_pct, vat, total, note, qr, hash, prev_hash, created_by)
    values (v_no, p_kind, p_ref, null, p_contract, p_req, encode(gen_random_bytes(32), 'hex'), v_at, (v_at at time zone 'Asia/Riyadh')::date + b.due_days,
      v_seller, p_buyer, not public.nv_vat_ok(p_buyer->>'vat_no'), p_lines, p_sub, p_pct, v_vat, v_total, coalesce(p_note, ''),
      public.nv_inv_qr(b.seller_ar, b.vat_no, v_at, v_total, v_vat),
      encode(digest(v_no || '|' || to_char(v_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS') || '|' || b.vat_no || '|' || coalesce(p_buyer->>'name', '') || '|' || p_lines::text || '|'
        || v_total::text || '|' || v_vat::text || '|' || coalesce(v_prev, ''), 'sha256'), 'hex'), v_prev, p_who)
    returning * into o;
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_invoices', 'ISSUE', o.id::text, jsonb_build_object('no', o.no, 'total', o.total, 'by', p_who));
  return o;
end $f$;

-- the tax invoice of a request: one line for the quotation total after discounts; internal
create or replace function public.nv_inv_make_req(p_req uuid, p_contract uuid, p_who text) returns public.nv_invoices
language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes; o public.nv_invoices; v_sub numeric; v_name text;
begin
  select * into r from public.nv_requests where id = p_req; if r.id is null then raise exception 'request not found'; end if;
  select * into q from public.nv_quotes where id = r.quote_id; if q.id is null then raise exception 'quote not found'; end if;
  v_sub := round((q.quote->>'after')::numeric, 2);
  v_name := coalesce(nullif(r.buyer->>'legal', ''), nullif(r.company, ''), r.name);
  o := public.nv_inv_make_snap('invoice', null, r.id, p_contract,
    jsonb_build_object('name', v_name, 'contact', r.name, 'email', r.email, 'vat_no', coalesce(r.buyer->>'vat_no', ''), 'cr_no', coalesce(r.buyer->>'cr_no', ''),
      'address', coalesce(r.buyer->>'address', ''), 'city', coalesce(nullif(r.buyer->>'city', ''), r.city, ''), 'owner_code', r.owner_code),
    jsonb_build_array(jsonb_build_object('t', left('خدمات منصة Solvix حسب عرض السعر ' || q.no || ' (الطلب ' || r.code || ')', 200), 'q', 1, 'p', v_sub, 'a', v_sub)),
    v_sub, coalesce((q.quote->>'vat_pct')::numeric, 15), 'عرض السعر ' || q.no || ' — رمز المالك ' || r.owner_code, p_who);
  update public.nv_requests set invoice_id = o.id, updated_at = now() where id = r.id;
  return o;
end $f$;

-- a credit note also works for an invoice issued to a request (no client account yet)
create or replace function public.nv_inv_credit(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; r public.nv_invoices;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_invoices where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice already credited'; end if;
  if exists(select 1 from public.nv_payments where invoice_id = o.id and status = 'posted') then raise exception 'void payments first'; end if;
  if o.client_id is null then
    r := public.nv_inv_make_snap('credit', o.id, o.request_id, o.contract_id, o.buyer, o.lines, o.subtotal, o.vat_pct,
      'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), (select email from auth.users where id = auth.uid()));
  else
    r := public.nv_inv_make(o.client_id, o.contract_id, null, o.lines, o.supply_from, o.supply_to, (now() at time zone 'Asia/Riyadh')::date,
      'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), 'credit', o.id, o.vat_pct, (select email from auth.users where id = auth.uid()));
  end if;
  update public.nv_invoices set status = 'credited', reason = trim(p_reason) where id = o.id;
  update public.nv_pay_plan set status = 'planned', invoice_id = null where invoice_id = o.id;
  return to_jsonb(r);
end $$;

-- the client confirms the order from his latest valid quotation: contract (accepted by a code) or direct payment
create or replace function public.nv_request_order(p_token text, p jsonb) returns jsonb language plpgsql security definer set search_path=public, extensions as $f$
declare r public.nv_requests; q public.nv_quotes; tp public.nv_contract_templates; c public.nv_clients; k public.nv_contracts; o public.nv_invoices;
  v_mode text := coalesce(p->>'mode', ''); v_b jsonb; v_legal text; v_vat text; v_sname text := btrim(coalesce(p->'signer'->>'name', '')); v_cap text := left(btrim(coalesce(p->'signer'->>'capacity', '')), 160);
  t jsonb; v_start date; v_end date; v_no text; v_tok text; v_ar text; v_en text; h jsonb; u uuid; v_go text;
begin
  r := public.nv_req_by_token(p_token);
  if v_mode not in ('contract','direct') then raise exception 'invalid mode'; end if;
  select * into r from public.nv_requests where id = r.id for update;
  -- already ordered: the same open step is returned
  if r.status = 'ordered' then
    if r.invoice_id is not null then return public.nv_request_deal(p_token) || jsonb_build_object('go', '#invoice/' || (select token from public.nv_invoices where id = r.invoice_id)); end if;
    if r.contract_id is not null and exists(select 1 from public.nv_contracts where id = r.contract_id and status = 'sent' and expires_at > now()) then
      if v_mode = 'contract' then return public.nv_request_deal(p_token) || jsonb_build_object('go', '#contract/' || (select token from public.nv_contracts where id = r.contract_id)); end if;
      update public.nv_contracts set status = 'void', void_reason = 'اختار العميل الدفع المباشر', otp_hash = null where id = r.contract_id and status = 'sent';
    end if;
  elsif r.status not in ('new','contacted','quoted') then raise exception 'request closed';
  end if;
  select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
  if q.id is null or q.no is distinct from p->>'quote_no' then raise exception 'quote changed'; end if;
  if q.status not in ('issued','ordered') then raise exception 'quote changed'; end if;
  if q.valid_until < (now() at time zone 'Asia/Riyadh')::date then raise exception 'quote expired'; end if;
  if coalesce((p->>'accept')::boolean, false) is not true then raise exception 'acceptance required'; end if;
  if length(v_sname) < 3 then raise exception 'signer name required'; end if;
  v_b := coalesce(p->'buyer', '{}');
  v_legal := left(btrim(coalesce(nullif(v_b->>'legal', ''), nullif(r.company, ''), r.name)), 160);
  v_vat := regexp_replace(coalesce(v_b->>'vat_no', ''), '\s', '', 'g');
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  update public.nv_requests set buyer = jsonb_build_object('legal', v_legal, 'vat_no', v_vat, 'cr_no', left(btrim(coalesce(v_b->>'cr_no', '')), 30),
    'address', left(btrim(coalesce(v_b->>'address', '')), 300), 'city', left(btrim(coalesce(v_b->>'city', r.city, '')), 80)) where id = r.id
    returning * into r;
  begin h := current_setting('request.headers', true)::jsonb; exception when others then h := '{}'; end;
  if v_mode = 'direct' then
    if not coalesce((public.nv_req_seller()->>'ready')::boolean, false) then raise exception 'seller VAT number required'; end if;
    update public.nv_requests set accept = jsonb_build_object('name', left(v_sname, 160), 'capacity', v_cap, 'at', now(), 'quote', q.no, 'hash', q.hash,
      'ip', left(split_part(coalesce(h->>'cf-connecting-ip', h->>'x-forwarded-for', h->>'x-real-ip', ''), ',', 1), 80), 'ua', left(coalesce(h->>'user-agent', ''), 300)) where id = r.id;
    o := public.nv_inv_make_req(r.id, null, 'request ' || r.code);
    update public.nv_requests set status = 'ordered', pay_mode = 'direct', contract_id = null, ordered_at = now(), updated_at = now() where id = r.id;
    v_go := '#invoice/' || o.token;
  else
    select * into tp from public.nv_contract_templates where active and kind = case when r.mode = 'rent' then 'licence' else 'service' end order by version desc limit 1;
    if tp.id is null then raise exception 'contract template missing'; end if;
    v_start := coalesce(case when coalesce(q.project->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$' then (q.project->>'start')::date end, (now() at time zone 'Asia/Riyadh')::date);
    if v_start < (now() at time zone 'Asia/Riyadh')::date then v_start := (now() at time zone 'Asia/Riyadh')::date; end if;
    v_end := case when r.mode = 'rent' then v_start + make_interval(months => greatest(1, coalesce((q.input->>'months')::int, 12)))
      else v_start + make_interval(months => 3 + greatest(0, coalesce((q.input->>'view_months')::int, 0))) end;
    t := public.nv_contract_terms_clean(jsonb_build_object('plan', 'custom', 'model', tp.kind, 'starts_at', v_start, 'ends_at', v_end,
      'modules', case when jsonb_typeof(q.input->'modules') = 'array' then (select jsonb_object_agg(m, true) from jsonb_array_elements_text(q.input->'modules') m) end,
      'fee', q.quote->>'after', 'vat_pct', coalesce(q.quote->>'vat_pct', '15'),
      'payment_method', 'بطاقة / مدى / تحويل', 'payment_schedule', 'دفعة واحدة بعد قبول العقد', 'notes', 'حسب عرض السعر ' || q.no || ' — الطلب ' || r.code)) || jsonb_build_object('model', tp.kind, 'quote_no', q.no, 'request', r.code, 'owner_code', r.owner_code);
    c.name := v_legal; c.contact_name := v_sname;
    perform pg_advisory_xact_lock(hashtext('nv_contract_no'));
    v_no := 'CT-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-' || lpad((coalesce((select count(*) from public.nv_contracts where no like 'CT-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-%'), 0) + 1)::text, 4, '0');
    v_tok := encode(gen_random_bytes(32), 'hex');
    v_ar := public.nv_contract_render(tp.body_ar, c, t, v_no); v_en := public.nv_contract_render(tp.body_en, c, t, v_no);
    insert into public.nv_contracts(no, client_id, template_id, kind, token, terms, text_ar, text_en, text_hash, signer_name, signer_capacity, signer_email, signer_mobile, expires_at, created_by, request_id, customer)
    values (v_no, null, tp.id, tp.kind, v_tok, t, v_ar, v_en, encode(digest(v_ar || E'\n--\n' || v_en || E'\n--\n' || t::text, 'sha256'), 'hex'),
      left(v_sname, 160), nullif(v_cap, ''), lower(r.email), r.phone, now() + interval '14 days', 'request ' || r.code, r.id, v_legal)
    returning * into k;
    insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_contracts', 'CREATED', k.id::text, jsonb_build_object('no', k.no, 'request', r.code, 'total', t->>'total'));
    update public.nv_requests set status = 'ordered', pay_mode = 'contract', contract_id = k.id, ordered_at = now(), updated_at = now() where id = r.id;
    v_go := '#contract/' || k.token;
  end if;
  update public.nv_quotes set status = 'ordered' where id = q.id;
  begin
    for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
      perform public.nv_push_add(u, 'lead', '🛒 طلب مؤكد ' || r.code, coalesce(r.company, r.name) || ' — ' || case when v_mode = 'direct' then 'دفع مباشر' else 'عقد بانتظار القبول' end, '#admin/requests', 'ord-' || r.code);
    end loop;
  exception when others then null; end;
  return public.nv_request_deal(p_token) || jsonb_build_object('go', v_go);
end $f$;

-- back to editing before anything was invoiced (a contract not accepted yet is cancelled)
create or replace function public.nv_request_unorder(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  r := public.nv_req_by_token(p_token);
  select * into r from public.nv_requests where id = r.id for update;
  if r.status <> 'ordered' then raise exception 'not ordered'; end if;
  if r.invoice_id is not null then raise exception 'already invoiced'; end if;
  update public.nv_contracts set status = 'void', void_reason = 'عاد العميل لتعديل الطلب', otp_hash = null where id = r.contract_id and status = 'sent';
  update public.nv_quotes set status = 'superseded' where request_id = r.id and status = 'ordered';
  update public.nv_requests set status = 'quoted', pay_mode = null, contract_id = null, ordered_at = null, updated_at = now() where id = r.id;
  return public.nv_request_deal(p_token);
end $f$;

-- solvix-contract (service role): a request's contract was accepted → its invoice (once)
create or replace function public.nv_request_contract_done(p_contract uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare k public.nv_contracts; r public.nv_requests; o public.nv_invoices;
begin
  select * into k from public.nv_contracts where id = p_contract;
  if k.id is null or k.request_id is null then raise exception 'not a request contract'; end if;
  if k.status <> 'accepted' then raise exception 'contract not accepted'; end if;
  select * into r from public.nv_requests where id = k.request_id for update;
  if r.invoice_id is not null then select * into o from public.nv_invoices where id = r.invoice_id;
  else o := public.nv_inv_make_req(r.id, k.id, 'contract ' || k.no); end if;
  update public.nv_contracts set activated_at = coalesce(activated_at, now()), activate_error = null where id = k.id;
  return jsonb_build_object('invoice', o.token, 'no', o.no, 'total', o.total);
end $f$;

-- an invoice of a request paid → the request is paid (the owners are told; preparing the space is NV128); credited → back to quoted
create or replace function public.nv_req_inv_trg() returns trigger language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; u uuid;
begin
  if new.request_id is null or new.status is not distinct from old.status then return new; end if;
  select * into r from public.nv_requests where id = new.request_id;
  if r.id is null then return new; end if;
  if new.status = 'paid' then
    update public.nv_requests set status = 'paid', paid_at = now(), updated_at = now() where id = r.id and status in ('ordered','quoted');
    begin
      for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
        perform public.nv_push_add(u, 'lead', '💳 تم الدفع ' || r.code, coalesce(r.company, r.name) || ' — ' || new.no || ' — بانتظار موافقتك على تجهيز المساحة', '#admin/requests', 'paid-' || r.code);
      end loop;
    exception when others then null; end;
  elsif new.status = 'credited' and r.invoice_id = new.id then
    update public.nv_requests set status = 'quoted', invoice_id = null, contract_id = null, pay_mode = null, ordered_at = null, updated_at = now() where id = r.id and status in ('ordered','paid');
    update public.nv_quotes set status = 'superseded' where request_id = r.id and status = 'ordered';
  end if;
  return new;
end $f$;
do $t$ begin
  if to_regclass('public.nv_invoices') is not null and to_regclass('public.nv_requests') is not null then
    drop trigger if exists nv_req_inv_t on public.nv_invoices;
    create trigger nv_req_inv_t after update of status on public.nv_invoices for each row execute function public.nv_req_inv_trg();
  end if;
end $t$;

-- reminders (solvix-mail, service role): requests without activity for 2, then 5, then 7 days; at most 3; claimed once
create or replace function public.nv_request_remind_claim(p_n int default 20) returns jsonb language plpgsql security definer set search_path=public as $f$
declare out jsonb := '[]'; r public.nv_requests; v_need int; v_good int; q public.nv_quotes;
begin
  for r in select * from public.nv_requests x
      where x.remind and x.status in ('new','contacted','quoted') and x.remind_n < 3 and x.created_at > now() - interval '60 days'
        and x.email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
        and greatest(x.updated_at, coalesce(x.remind_at, '-infinity')) < now() - make_interval(days => case x.remind_n when 0 then 2 when 1 then 5 else 7 end)
      order by x.created_at limit greatest(1, least(100, p_n)) for update skip locked loop
    update public.nv_requests set remind_n = remind_n + 1, remind_at = now() where id = r.id;
    select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and exists(select 1 from public.nv_request_files f where f.request_id = r.id and f.tpl_id = x->>'id' and f.ok))
      into v_need, v_good from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x;
    select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
    out := out || jsonb_build_array(jsonb_build_object('id', r.id, 'code', r.code, 'owner_code', r.owner_code, 'name', r.name, 'to', r.email, 'token', r.token,
      'n', r.remind_n + 1, 'need', v_need, 'good', v_good, 'total', r.quote->'total', 'currency', coalesce(r.quote->>'currency', 'SAR'),
      'quote_no', q.no, 'valid_until', q.valid_until));
  end loop;
  return out;
end $f$;

-- the contract page shows the customer of a request contract and its invoice
create or replace function public.nv_contract_view(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contracts; v_cust text; v_st text; v_pay jsonb;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_contracts where token = p_token; if not found then raise exception 'invalid link'; end if;
  if r.viewed_at is null then update public.nv_contracts set viewed_at = now() where id = r.id; end if;
  select name into v_cust from public.nv_clients where id = r.client_id;
  v_st := case when r.status = 'sent' and r.expires_at < now() then 'expired' else r.status end;
  if r.request_id is not null then
    select jsonb_build_object('request', q.code, 'invoice', i.token, 'invoice_no', i.no, 'status', i.status, 'total', i.total, 'back', '#req/' || q.token)
      into v_pay from public.nv_requests q left join public.nv_invoices i on i.id = q.invoice_id where q.id = r.request_id;
  end if;
  return jsonb_build_object('no', r.no, 'kind', r.kind, 'status', v_st, 'customer', coalesce(v_cust, r.customer), 'terms', r.terms,
    'text_ar', r.text_ar, 'text_en', r.text_en, 'text_hash', r.text_hash, 'expires_at', r.expires_at, 'created_at', r.created_at,
    'signer_name', r.signer_name, 'signer_capacity', r.signer_capacity,
    'signer_email', regexp_replace(r.signer_email, '^(.).*(@.*)$', '\1***\2'),
    'accepted', case when r.status = 'accepted' then jsonb_build_object('at', r.accepted_at, 'name', r.accepted_name, 'capacity', r.accepted_capacity, 'hash', r.accepted_hash, 'activated', r.activated_at is not null) end,
    'pay', v_pay,
    'provider', (select data->'contact' from public.nv_settings where id = 1));
end $$;

-- an invoice mail reaches the request's e-mail when there is no client yet
create or replace function public.nv_inv_mail_get(p_id uuid) returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('id', i.id, 'no', i.no, 'kind', i.kind, 'token', i.token, 'total', i.total, 'vat', i.vat, 'paid', i.paid, 'due_date', i.due_date, 'status', i.status,
    'seller', i.seller->>'name', 'email', coalesce(c.email, i.buyer->>'email'), 'cc', coalesce(c.cc, '{}'), 'name', coalesce(c.name, i.buyer->>'name'), 'contact', coalesce(c.contact_name, i.buyer->>'contact'))
  from public.nv_invoices i left join public.nv_clients c on c.id = i.client_id where i.id = p_id $$;

-- the platform team: the list adds the quotation, the order and the payment
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'code', q.code, 'owner_code', q.owner_code, 'client_id', q.client_id, 'name', q.name, 'company', q.company,
      'email', q.email, 'phone', q.phone, 'city', q.city, 'mode', q.mode, 'kind', q.kind, 'input', q.input, 'total', q.quote->'total', 'quote', q.quote, 'price_ver', q.price_ver,
      'status', q.status, 'note', q.note, 'mailed', q.mailed_at is not null, 'seen_at', q.seen_at, 'created_at', q.created_at, 'handled_at', q.handled_at,
      'project', q.project, 'ready_at', q.ready_at,
      'files', (select coalesce(jsonb_agg(jsonb_build_object('tpl', f.tpl_id, 'ok', f.ok, 'rows', f.rows, 'errors', f.total_errors, 'at', f.at, 'file', f.file_name) order by f.tpl_id), '[]')
                from public.nv_request_files f where f.request_id = q.id),
      'remind', q.remind, 'remind_n', q.remind_n, 'saved_at', q.saved_at, 'pay_mode', q.pay_mode, 'ordered_at', q.ordered_at, 'paid_at', q.paid_at, 'buyer', q.buyer,
      'qt', (select jsonb_build_object('no', x.no, 'status', x.status, 'valid_until', x.valid_until, 'total', x.quote->'total') from public.nv_quotes x where x.request_id = q.id order by x.ver desc limit 1),
      'ct', (select jsonb_build_object('no', k.no, 'status', k.status, 'accepted_at', k.accepted_at) from public.nv_contracts k where k.id = q.contract_id),
      'inv', (select jsonb_build_object('no', i.no, 'status', i.status, 'total', i.total, 'paid', i.paid) from public.nv_invoices i where i.id = q.invoice_id))
      order by q.created_at desc), '[]')
    from public.nv_requests q where q.created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

do $g$ begin
  revoke all on function public.nv_req_seller(), public.nv_req_quote_view(public.nv_quotes), public.nv_req_files_ok(public.nv_requests),
    public.nv_inv_make_req(uuid, uuid, text), public.nv_inv_make_snap(text, uuid, uuid, uuid, jsonb, jsonb, numeric, numeric, text, text) from public, anon, authenticated;
  revoke all on function public.nv_request_contract_done(uuid), public.nv_request_remind_claim(int) from public, anon, authenticated;
  grant execute on function public.nv_request_contract_done(uuid), public.nv_request_remind_claim(int) to service_role;
  revoke all on function public.nv_request_deal(text), public.nv_request_save(text, boolean), public.nv_request_quote(text), public.nv_request_quote_get(text, text),
    public.nv_request_order(text, jsonb), public.nv_request_unorder(text) from public;
  grant execute on function public.nv_request_deal(text), public.nv_request_save(text, boolean), public.nv_request_quote(text), public.nv_request_quote_get(text, text),
    public.nv_request_order(text, jsonb), public.nv_request_unorder(text) to anon, authenticated;
  revoke all on function public.nv_contract_view(text) from public;
  grant execute on function public.nv_contract_view(text) to anon, authenticated;
  revoke all on function public.nv_inv_mail_get(uuid) from public, anon, authenticated;
  grant execute on function public.nv_inv_mail_get(uuid) to service_role;
  revoke all on function public.nv_requests_list(int) from public, anon;
  grant execute on function public.nv_requests_list(int) to authenticated;
exception when undefined_function or undefined_table or undefined_object then null;
end $g$;

-- NV128 — a paid price request becomes a client: the platform owner approves it, then prepares the client's space (PROVIDER / site
-- project; does nothing in a client database: everything is guarded by nv_requests / nv_clients).
-- 1) Approve: only the platform owner, only a «paid» request (nv_request_approve). Nothing is created by the payment alone.
-- 2) Prepare: the owner creates an empty Supabase project for the client (solvix_setup.sql run in it) and gives its address and keys;
--    client-manager «create» with request_id makes the nv_clients row from the request draft (nv_request_draft) and links it
--    (nv_request_client_link_svc) BEFORE the database is prepared: the client keeps the owner code CL-#### he got with his first request,
--    his tax data, his contract and his invoice. An owner who already has a client account is linked to it instead (no new database).
-- 3) After provisioning the page registers the project (NV98 registry, kind of the request), sends it to the client database and
--    imports the buildings of his uploaded file (client-manager project_push / schools_import), then nv_request_done records it.
-- Idempotent: safe to run again.

do $m$ begin
if to_regclass('public.nv_requests') is null or to_regclass('public.nv_clients') is null then return; end if;
alter table public.nv_requests add column if not exists approved_at timestamptz;
alter table public.nv_requests add column if not exists approved_by uuid;
alter table public.nv_requests add column if not exists approved_name text;
alter table public.nv_requests add column if not exists approve_note text;
alter table public.nv_requests add column if not exists linked_at timestamptz;
alter table public.nv_requests add column if not exists provisioned_at timestamptz;
alter table public.nv_requests add column if not exists cproj_id uuid;
end $m$;

-- the request's contract dates (accepted contract terms, else the same rule as the order: start = project start or today)
create or replace function public.nv_req_dates(r public.nv_requests) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare t jsonb; q public.nv_quotes; s date; e date; today date := (now() at time zone 'Asia/Riyadh')::date;
begin
  select terms into t from public.nv_contracts where id = r.contract_id and status = 'accepted';
  if t is not null and nullif(t->>'starts_at', '') is not null then return jsonb_build_object('starts_at', t->>'starts_at', 'ends_at', t->>'ends_at'); end if;
  select * into q from public.nv_quotes where id = r.quote_id;
  s := case when coalesce(q.project->>'start', r.project->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$' then coalesce(q.project->>'start', r.project->>'start')::date end;
  if s is null or s < today then s := today; end if;
  e := case when r.mode = 'rent' then s + make_interval(months => greatest(1, coalesce((coalesce(q.input, r.input)->>'months')::int, 12)))
    else s + make_interval(months => 3 + greatest(0, coalesce((coalesce(q.input, r.input)->>'view_months')::int, 0))) end;
  return jsonb_build_object('starts_at', s, 'ends_at', e);
end $f$;

-- the owner approves preparing the space of a paid request
create or replace function public.nv_request_approve(p_id uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into r from public.nv_requests where id = p_id for update;
  if r.id is null then raise exception 'not found'; end if;
  if r.status <> 'paid' then raise exception 'request not paid'; end if;
  update public.nv_requests set approved_at = coalesce(approved_at, now()), approved_by = coalesce(approved_by, auth.uid()),
    approved_name = coalesce(approved_name, (select coalesce(nullif(name, ''), email) from public.nv_staff where user_id = auth.uid())),
    approve_note = coalesce(left(nullif(btrim(p_note), ''), 1000), approve_note), updated_at = now() where id = r.id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_requests', 'APPROVE', r.id::text, jsonb_build_object('code', r.code, 'note', p_note));
  return public.nv_request_draft(p_id);
end $f$;

-- what the preparation dialog starts from (the owner can change every value before creating the client)
create or replace function public.nv_request_draft(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes; d jsonb; f record; i jsonb; c record; k record; nb int := 0;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into r from public.nv_requests where id = p_id;
  if r.id is null then raise exception 'not found'; end if;
  select * into q from public.nv_quotes where id = r.quote_id;
  i := coalesce(q.input, r.input, '{}');
  d := public.nv_req_dates(r);
  select rows into nb from public.nv_request_files where request_id = r.id and tpl_id = 'buildings' and ok;
  select id, name, code, email, status, provisioned_at into c from public.nv_clients
    where id = r.client_id or lower(email) = lower(r.email) or code = r.owner_code order by (id = r.client_id) desc nulls last, created_at limit 1;
  select no, status, accepted_at into k from public.nv_contracts where id = r.contract_id;
  return jsonb_build_object('id', r.id, 'code', r.code, 'owner_code', r.owner_code, 'status', r.status, 'mode', r.mode, 'kind', r.kind,
    'approved_at', r.approved_at, 'approved_name', r.approved_name, 'linked_at', r.linked_at, 'provisioned_at', r.provisioned_at, 'client_id', r.client_id, 'cproj_id', r.cproj_id,
    'quote', jsonb_build_object('no', q.no, 'total', q.quote->'total', 'after', q.quote->'after'), 'contract', case when k.no is not null then jsonb_build_object('no', k.no, 'status', k.status) end,
    'buildings_rows', coalesce(nb, 0),
    'existing', case when c.id is not null then jsonb_build_object('id', c.id, 'name', c.name, 'code', c.code, 'email', c.email, 'status', c.status, 'provisioned', c.provisioned_at is not null) end,
    'client', jsonb_build_object('name', coalesce(nullif(r.buyer->>'legal', ''), nullif(r.company, ''), r.name), 'contact_name', r.name, 'email', lower(r.email), 'phone', r.phone,
      'plan', 'custom', 'starts_at', d->>'starts_at', 'ends_at', d->>'ends_at', 'grace_days', 7,
      'max_assets', case when r.mode = 'rent' then nullif((i->>'assets')::int, 0) end,
      'max_schools', case when r.mode = 'rent' and coalesce(nb, 0) > 0 then nb end,
      'max_staff', case when r.mode = 'rent' then greatest(1, coalesce((i->>'users')::int, 0)) end,
      'max_projects', 1, 'max_client', case when r.mode = 'service' then 2 end, 'signoff', r.mode = 'service',
      'modules', case when r.mode = 'rent' and jsonb_typeof(i->'modules') = 'array' and jsonb_array_length(i->'modules') > 0 then (select jsonb_object_agg(m, true) from jsonb_array_elements_text(i->'modules') m) end,
      'vat_no', coalesce(r.buyer->>'vat_no', ''), 'cr_no', coalesce(r.buyer->>'cr_no', ''), 'address', coalesce(r.buyer->>'address', ''), 'city', coalesce(nullif(r.buyer->>'city', ''), r.city, '')),
    'project', jsonb_build_object('code', r.code, 'name', coalesce(nullif(r.project->>'name', ''), 'مشروع ' || r.code), 'kind', coalesce(r.kind, 'baseline'),
      'starts_on', d->>'starts_at', 'ends_on', d->>'ends_at', 'notes', coalesce(r.project->>'notes', '')));
end $f$;

-- link a paid, approved request to a client: the owner code, the tax data, the contract and the invoices follow (internal)
create or replace function public.nv_request_link_do(p_request uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; c public.nv_clients;
begin
  select * into r from public.nv_requests where id = p_request for update;
  if r.id is null then raise exception 'not found'; end if;
  if r.status not in ('paid','won') then raise exception 'request not paid'; end if;
  if r.approved_at is null then raise exception 'request not approved'; end if;
  if r.client_id is not null and r.client_id <> p_client and r.linked_at is not null then raise exception 'request linked to another client'; end if;
  select * into c from public.nv_clients where id = p_client for update;
  if c.id is null then raise exception 'client not found'; end if;
  -- the owner code he got with his first request (unless the client already carries another one, or it belongs to someone else)
  if c.code is distinct from r.owner_code and not exists(select 1 from public.nv_clients x where x.code = r.owner_code and x.id <> c.id)
     and (c.code is null or c.created_at > now() - interval '1 day') then
    update public.nv_clients set code = r.owner_code where id = c.id;
  end if;
  begin
    update public.nv_clients set vat_no = case when coalesce(vat_no, '') = '' then coalesce(r.buyer->>'vat_no', '') else vat_no end,
      cr_no = case when coalesce(cr_no, '') = '' then coalesce(r.buyer->>'cr_no', '') else cr_no end,
      address = case when coalesce(address, '') = '' then coalesce(r.buyer->>'address', '') else address end,
      city = case when coalesce(city, '') = '' then coalesce(nullif(r.buyer->>'city', ''), r.city, '') else city end where id = c.id;
  exception when undefined_column then null; end;
  update public.nv_contracts set client_id = c.id where request_id = r.id and client_id is null;
  update public.nv_invoices set client_id = c.id where request_id = r.id and client_id is null;
  if r.contract_id is not null and exists(select 1 from public.nv_contracts where id = r.contract_id and status = 'accepted') then
    begin update public.nv_clients set contract_id = r.contract_id where id = c.id and contract_id is null; exception when undefined_column then null; end;
  end if;
  update public.nv_requests set client_id = c.id, status = 'won', linked_at = coalesce(linked_at, now()), handled_at = now(), updated_at = now() where id = r.id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_requests', 'LINK_CLIENT', r.id::text, jsonb_build_object('code', r.code, 'client', c.id, 'owner_code', r.owner_code));
  return jsonb_build_object('ok', true, 'client_id', c.id, 'code', (select code from public.nv_clients where id = c.id));
end $f$;
-- the platform owner links to an existing client (no new database)
create or replace function public.nv_request_client_link(p_request uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  return public.nv_request_link_do(p_request, p_client);
end $f$;
-- client-manager «create» with request_id (service role), right after the client row is made
create or replace function public.nv_request_client_link_svc(p_request uuid, p_client uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
begin return public.nv_request_link_do(p_request, p_client); end $f$;

-- the buildings of the request's good file in the client-manager «schools_import» shape
create or replace function public.nv_request_buildings(p_id uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare f record; d jsonb; ks text[]; o jsonb := '[]'; x jsonb; n int := 0;
  g text;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into f from public.nv_request_files where request_id = p_id and tpl_id = 'buildings' and ok;
  if f.request_id is null or f.data is null then return '[]'; end if;
  d := public.nv_xtpl_def('buildings');
  select array_agg(c->>'k' order by w) into ks from jsonb_array_elements(d->'cols') with ordinality z(c, w);
  for x in select * from jsonb_array_elements(f.data) loop
    n := n + 1;
    o := o || jsonb_build_array((select jsonb_object_agg(ks[w], btrim(coalesce(v #>> '{}', ''))) from jsonb_array_elements(x) with ordinality y(v, w) where w <= array_length(ks, 1)) || jsonb_build_object('row', n + 1));
  end loop;
  -- what schools_import reads: ident, name, moe, site, district, city, description (+ size and floors in the description), lat, lng
  return (select coalesce(jsonb_agg(jsonb_build_object('row', b->'row', 'ident', b->>'ident', 'name', b->>'name', 'moe', coalesce(b->>'moe', ''), 'site', coalesce(b->>'site', ''),
      'district', coalesce(b->>'district', ''), 'city', coalesce(b->>'city', ''), 'lat', nullif(b->>'lat', ''), 'lng', nullif(b->>'lng', ''),
      'description', btrim(concat_ws(' · ', nullif(b->>'description', ''), case when coalesce(b->>'size', '') <> '' then 'الحجم: ' || (b->>'size') end,
        case when coalesce(b->>'floors', '') <> '' then 'الأدوار: ' || (b->>'floors') end, case when coalesce(b->>'area', '') <> '' then 'المساحة: ' || (b->>'area') || ' م²' end,
        case when coalesce(b->>'rep', '') <> '' then 'ممثل المبنى: ' || (b->>'rep') || coalesce(' ' || nullif(b->>'rep_phone', ''), '') end)))), '[]') from jsonb_array_elements(o) b);
end $f$;

-- the preparation is finished: the registry project of the request
create or replace function public.nv_request_done(p_id uuid, p_cproj uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into r from public.nv_requests where id = p_id for update;
  if r.id is null then raise exception 'not found'; end if;
  if r.linked_at is null or r.client_id is null then raise exception 'request not linked'; end if;
  if p_cproj is not null and not exists(select 1 from public.nv_client_projects where id = p_cproj and client_id = r.client_id) then raise exception 'project not found'; end if;
  update public.nv_requests set provisioned_at = coalesce(provisioned_at, now()), cproj_id = coalesce(p_cproj, cproj_id), updated_at = now() where id = r.id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_requests', 'PROVISIONED', r.id::text, jsonb_build_object('code', r.code, 'client', r.client_id, 'project', p_cproj));
  return public.nv_request_draft(p_id);
end $f$;

-- the client's page tells him where his space is once it is ready (the link only, the password goes by e-mail)
create or replace function public.nv_request_space(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; c record;
begin
  r := public.nv_req_by_token(p_token);
  if r.provisioned_at is null or r.client_id is null then return jsonb_build_object('ready', false, 'approved', r.approved_at is not null); end if;
  select name, email, code, project_url, publishable_key, portal_url, status into c from public.nv_clients where id = r.client_id;
  return jsonb_build_object('ready', c.status = 'active', 'approved', true, 'name', c.name, 'code', c.code,
    'email', regexp_replace(coalesce(c.email, ''), '^(.).*(@.*)$', '\1***\2'), 'project_url', c.project_url, 'publishable_key', c.publishable_key, 'at', r.provisioned_at);
end $f$;

-- the team list adds the approval and the client
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'code', q.code, 'owner_code', q.owner_code, 'client_id', q.client_id, 'name', q.name, 'company', q.company,
      'email', q.email, 'phone', q.phone, 'city', q.city, 'mode', q.mode, 'kind', q.kind, 'input', q.input, 'total', q.quote->'total', 'quote', q.quote, 'price_ver', q.price_ver,
      'status', q.status, 'note', q.note, 'mailed', q.mailed_at is not null, 'seen_at', q.seen_at, 'created_at', q.created_at, 'handled_at', q.handled_at,
      'project', q.project, 'ready_at', q.ready_at,
      'files', (select coalesce(jsonb_agg(jsonb_build_object('tpl', f.tpl_id, 'ok', f.ok, 'rows', f.rows, 'errors', f.total_errors, 'at', f.at, 'file', f.file_name) order by f.tpl_id), '[]')
                from public.nv_request_files f where f.request_id = q.id),
      'remind', q.remind, 'remind_n', q.remind_n, 'saved_at', q.saved_at, 'pay_mode', q.pay_mode, 'ordered_at', q.ordered_at, 'paid_at', q.paid_at, 'buyer', q.buyer,
      'qt', (select jsonb_build_object('no', x.no, 'status', x.status, 'valid_until', x.valid_until, 'total', x.quote->'total') from public.nv_quotes x where x.request_id = q.id order by x.ver desc limit 1),
      'ct', (select jsonb_build_object('no', k.no, 'status', k.status, 'accepted_at', k.accepted_at) from public.nv_contracts k where k.id = q.contract_id),
      'inv', (select jsonb_build_object('no', i.no, 'status', i.status, 'total', i.total, 'paid', i.paid) from public.nv_invoices i where i.id = q.invoice_id),
      'approved_at', q.approved_at, 'approved_name', q.approved_name, 'linked_at', q.linked_at, 'provisioned_at', q.provisioned_at,
      'client', (select jsonb_build_object('id', c.id, 'name', c.name, 'code', c.code, 'status', c.status) from public.nv_clients c where c.id = q.client_id))
      order by q.created_at desc), '[]')
    from public.nv_requests q where q.created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

do $g$ begin
  revoke all on function public.nv_req_dates(public.nv_requests), public.nv_request_link_do(uuid, uuid) from public, anon, authenticated;
  revoke all on function public.nv_request_client_link_svc(uuid, uuid) from public, anon, authenticated;
  grant execute on function public.nv_request_client_link_svc(uuid, uuid) to service_role;
  revoke all on function public.nv_request_approve(uuid, text), public.nv_request_draft(uuid), public.nv_request_client_link(uuid, uuid),
    public.nv_request_buildings(uuid), public.nv_request_done(uuid, uuid), public.nv_requests_list(int) from public, anon;
  grant execute on function public.nv_request_approve(uuid, text), public.nv_request_draft(uuid), public.nv_request_client_link(uuid, uuid),
    public.nv_request_buildings(uuid), public.nv_request_done(uuid, uuid), public.nv_requests_list(int) to authenticated;
  revoke all on function public.nv_request_space(text) from public;
  grant execute on function public.nv_request_space(text) to anon, authenticated;
exception when undefined_function or undefined_table or undefined_object then null;
end $g$;
