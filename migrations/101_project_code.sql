-- NV147: the project code is made by the server from the owner's code and never changes.
-- Provider / site project: nv_client_projects gets <owner code>-P<nn> (CL-0001-P01, CL-0001-P02 …) on insert;
--   a code given by the page is ignored; an existing project keeps its code; nobody may change it afterwards
--   (the service role keeps the codes of projects that already exist in the owner's database — projects_sync).
-- Client databases: a project pushed from the platform (owner_code set) keeps its code; only the service role
--   (client-manager project_push) may write it.
-- Safe to run in every database and to re-run.

do $m$ begin
  if to_regclass('public.nv_client_projects') is not null then

    execute $f$create or replace function public.nv_cproj_next_code(p_client uuid) returns text
    language plpgsql security definer set search_path=public as $$
    declare oc text; n int;
    begin
      select nullif(btrim(code),'') into oc from public.nv_clients where id=p_client;
      oc:=coalesce(oc,'CL');
      perform pg_advisory_xact_lock(hashtext('nv_cproj_code:'||p_client::text));
      select coalesce(max(substring(code from '-P([0-9]{1,4})$')::int),0)+1 into n
        from public.nv_client_projects where client_id=p_client and code ~ '-P[0-9]{1,4}$';
      return left(oc,33)||'-P'||lpad(n::text,2,'0');
    end $$$f$;
    execute $f$revoke all on function public.nv_cproj_next_code(uuid) from public, anon, authenticated$f$;

    execute $f$create or replace function public.nv_cproj_code_trg() returns trigger
    language plpgsql security definer set search_path=public as $$
    begin
      if tg_op='INSERT' then
        -- a signed-in person never chooses the code; the service role (sync of existing projects) may keep one
        if auth.uid() is not null or coalesce(btrim(new.code),'')='' then new.code:=public.nv_cproj_next_code(new.client_id); end if;
      elsif new.code is distinct from old.code then
        raise exception 'project code is fixed';
      end if;
      return new;
    end $$$f$;
    execute $f$drop trigger if exists nv_cproj_code_t on public.nv_client_projects$f$;
    execute $f$create trigger nv_cproj_code_t before insert or update of code on public.nv_client_projects
      for each row execute function public.nv_cproj_code_trg()$f$;

    -- nv_cproj_save: the code is not taken from the page any more
    execute $f$create or replace function public.nv_cproj_save(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
    declare r public.nv_client_projects; v_id uuid:=nullif(p->>'id','')::uuid; v_client uuid;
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
      if length(v_name) not between 1 and 160 then raise exception 'project name required'; end if;
      if v_kind not in ('baseline','validation','reconciliation') then raise exception 'invalid project kind'; end if;
      if v_status not in ('active','paused','closed') then raise exception 'invalid project status'; end if;
      if v_s is not null and v_e is not null and v_e<v_s then raise exception 'end before start'; end if;
      if v_id is null then
        insert into public.nv_client_projects(client_id,code,name,kind,status,starts_on,ends_on,notes,created_by,created_email)
        values(v_client,'',v_name,v_kind,v_status,v_s,v_e,left(coalesce(p->>'notes',''),4000),auth.uid(),(select email from auth.users where id=auth.uid()))
        returning * into r;
        insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects','INSERT',r.id::text,jsonb_build_object('client',v_client,'code',r.code,'name',v_name,'kind',v_kind));
      else
        if r.kind<>v_kind and nullif(r.agreement->>'agreed_at','') is not null then raise exception 'agreement approved: kind locked'; end if;
        update public.nv_client_projects set name=v_name,kind=v_kind,status=v_status,starts_on=v_s,ends_on=v_e,
          notes=case when p ? 'notes' then left(coalesce(p->>'notes',''),4000) else notes end,sync_status='pending',updated_at=now()
        where id=v_id returning * into r;
        insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_projects','UPDATE',r.id::text,jsonb_build_object('code',r.code,'name',v_name,'kind',v_kind,'status',v_status));
      end if;
      return public.nv_cproj_row(r);
    end $$$f$;
    -- the next code an owner will get, shown in the new-project window
    execute $f$create or replace function public.nv_cproj_code_preview(p_client uuid) returns text
    language plpgsql stable security definer set search_path=public as $$
    declare oc text; n int;
    begin
      if not (public.nv_plat('clients', true) and public.nv_plat_cl(p_client)) then raise exception 'only the platform owner' using errcode='42501'; end if;
      select coalesce(nullif(btrim(code),''),'CL') into oc from public.nv_clients where id=p_client;
      select coalesce(max(substring(code from '-P([0-9]{1,4})$')::int),0)+1 into n
        from public.nv_client_projects where client_id=p_client and code ~ '-P[0-9]{1,4}$';
      return left(oc,33)||'-P'||lpad(n::text,2,'0');
    end $$$f$;
    execute $f$revoke all on function public.nv_cproj_code_preview(uuid) from public, anon$f$;
    execute $f$grant execute on function public.nv_cproj_code_preview(uuid) to authenticated$f$;
  end if;

  if to_regclass('public.nv_projects') is not null then
    execute $f$create or replace function public.nv_proj_code_lock_trg() returns trigger
    language plpgsql security definer set search_path=public as $$
    begin
      -- a project that came from the platform keeps its code; only client-manager (service role) writes it
      if old.owner_code is not null and new.code is distinct from old.code and auth.uid() is not null then
        raise exception 'project code is fixed';
      end if;
      return new;
    end $$$f$;
    if exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_projects' and column_name='owner_code') then
      execute $f$drop trigger if exists nv_proj_code_lock_t on public.nv_projects$f$;
      execute $f$create trigger nv_proj_code_lock_t before update of code on public.nv_projects
        for each row execute function public.nv_proj_code_lock_trg()$f$;
    end if;
  end if;
end $m$;
notify pgrst, 'reload schema';
