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
