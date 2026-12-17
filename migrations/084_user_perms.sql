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
