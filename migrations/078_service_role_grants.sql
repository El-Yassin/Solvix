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
