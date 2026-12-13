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
