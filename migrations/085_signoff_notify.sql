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
