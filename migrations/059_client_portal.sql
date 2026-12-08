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
