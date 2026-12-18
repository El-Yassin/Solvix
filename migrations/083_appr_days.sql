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
