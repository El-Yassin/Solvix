-- NV143 — report logos and the client's handover sign-off per project.
-- Run in EVERY database (client databases and the provider / site project); each part runs only where its tables exist.
-- Client database: nv_projects.logos (same shape as settings «logos», checked by nv_logos_ok) and nv_projects.signoff
--   (true / false; null = follow the subscription, i.e. nv_subscription.signoff). nv_signoff_act checks the project of the
--   building (or the project itself); nv_signoff_list adds 'default' (the subscription value) and 'projects' {id: effective}.
-- Provider database: nv_client_projects.logos / signoff, written by nv_cproj_brand; client-manager «project_push» copies them.

do $m$ begin
  -- ---------- client database ----------
  if to_regclass('public.nv_projects') is not null then
    alter table public.nv_projects add column if not exists logos jsonb;
    alter table public.nv_projects add column if not exists signoff boolean;
    if to_regprocedure('public.nv_logos_ok(jsonb)') is not null and not exists(select 1 from pg_constraint where conname='nv_projects_logos_ok') then
      alter table public.nv_projects add constraint nv_projects_logos_ok check (public.nv_logos_ok(logos));
    end if;
  end if;

  if to_regclass('public.nv_signoffs') is not null and to_regclass('public.nv_projects') is not null then
    -- effective sign-off of a project: its own value, else the subscription's
    execute $f$
    create or replace function public.nv_signoff_on(p_project text) returns boolean language sql stable security definer set search_path = public as $$
      select coalesce((select p.signoff from public.nv_projects p where p.id = p_project), (select signoff from public.nv_subscription where id = 1), false) $$;
    $f$;
    execute $f$revoke all on function public.nv_signoff_on(text) from public, anon$f$;
    execute $f$grant execute on function public.nv_signoff_on(text) to authenticated$f$;

    execute $f$
    create or replace function public.nv_signoff_act(p_kind text, p_ref text, p_decision text, p_note text) returns jsonb
    language plpgsql security definer set search_path = public as $$
    declare snap jsonb; r public.nv_signoffs; v_name text; v_proj text;
    begin
      if not public.nv_is_client() then raise exception 'only the client representative' using errcode = '42501'; end if;
      v_proj := case when p_kind = 'project' then p_ref when p_kind = 'building' then (select project_id from public.nv_schools where id = p_ref) end;
      if not public.nv_signoff_on(v_proj) then raise exception 'sign-off not in contract'; end if;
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
    $f$;

    execute $f$
    create or replace function public.nv_signoff_list() returns jsonb language sql stable security definer set search_path = public as $$
      select jsonb_build_object(
        'enabled', coalesce((select signoff from public.nv_subscription where id = 1), false) or exists(select 1 from public.nv_projects where signoff),
        'default', coalesce((select signoff from public.nv_subscription where id = 1), false),
        'projects', coalesce((select jsonb_object_agg(p.id, public.nv_signoff_on(p.id)) from public.nv_projects p), '{}'::jsonb),
        'can', public.nv_is_client(),
        'rows', coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc) from public.nv_signoffs x
          where public.nv_can_read() or (x.kind = 'building' and public.nv_client_school(x.ref)) or (x.kind = 'project' and public.nv_client_project(x.ref))), '[]'))
      where public.nv_can_read() or public.nv_is_client() $$;
    $f$;
    execute $f$revoke all on function public.nv_signoff_act(text,text,text,text), public.nv_signoff_list() from public, anon$f$;
    execute $f$grant execute on function public.nv_signoff_act(text,text,text,text), public.nv_signoff_list() to authenticated$f$;
  end if;

  -- ---------- provider database ----------
  if to_regclass('public.nv_client_projects') is not null then
    alter table public.nv_client_projects add column if not exists logos jsonb;
    alter table public.nv_client_projects add column if not exists signoff boolean;
    if to_regprocedure('public.nv_logos_ok(jsonb)') is not null and not exists(select 1 from pg_constraint where conname='nv_client_projects_logos_ok') then
      alter table public.nv_client_projects add constraint nv_client_projects_logos_ok check (public.nv_logos_ok(logos));
    end if;
    -- p_signoff: 'on' | 'off' | 'default' (= follow the owner's contract); p_logos null = no project logos (the owner's logos apply)
    execute $f$
    create or replace function public.nv_cproj_brand(p_id uuid, p_logos jsonb, p_signoff text) returns jsonb
    language plpgsql security definer set search_path = public as $$
    declare r public.nv_client_projects; v_l jsonb := case when p_logos is null or p_logos = 'null'::jsonb then null else p_logos end;
    begin
      select * into r from public.nv_client_projects where id = p_id for update;
      if r.id is null then raise exception 'project not found'; end if;
      if not (public.nv_plat('clients', true) and public.nv_plat_cl(r.client_id)) then raise exception 'only the platform owner' using errcode = '42501'; end if;
      if coalesce(p_signoff,'default') not in ('on','off','default') then raise exception 'invalid sign-off'; end if;
      if v_l is not null and (jsonb_typeof(v_l) <> 'object' or not public.nv_logos_ok(v_l)) then raise exception 'invalid logos'; end if;
      if v_l is not null and coalesce(v_l->>'client', v_l->>'consultant', v_l->>'owner') is null then v_l := null; end if;
      update public.nv_client_projects set logos = v_l,
        signoff = case coalesce(p_signoff,'default') when 'on' then true when 'off' then false else null end,
        sync_status = 'pending', updated_at = now()
      where id = p_id returning * into r;
      insert into public.nv_audit(actor, table_name, operation, row_id, new_data)
      values (auth.uid(), 'nv_client_projects', 'BRAND', r.id::text, jsonb_build_object('logos', v_l is not null, 'signoff', r.signoff));
      return public.nv_cproj_row(r);
    end $$;
    $f$;
    execute $f$revoke all on function public.nv_cproj_brand(uuid, jsonb, text) from public, anon$f$;
    execute $f$grant execute on function public.nv_cproj_brand(uuid, jsonb, text) to authenticated$f$;
  end if;
end $m$;
notify pgrst, 'reload schema';
