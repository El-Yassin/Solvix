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
