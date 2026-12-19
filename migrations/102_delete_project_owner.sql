-- NV148: delete a project of the platform registry, or an owner (client), with an explicit confirmation.
-- Provider / site project only (does nothing elsewhere). Nothing is deleted while it still holds data:
--   project: refused while a price request points to it, or while it exists in the owner's database
--            (client-manager «project_delete» removes it there first, then calls this as the service role);
--   owner:   refused while it has projects, an accepted contract, invoices, a payment plan or archived documents.
--            Contracts never accepted (sent / void / expired) are deleted with it; price requests and support
--            tickets keep their history and lose the link. The owner's own Supabase project is NOT deleted.
-- Safe to re-run.

do $m$ begin
  if to_regclass('public.nv_client_projects') is not null then
    execute $f$create or replace function public.nv_cproj_delete(p_id uuid, p_reason text) returns jsonb
    language plpgsql security definer set search_path=public as $$
    declare r public.nv_client_projects; svc boolean:=auth.uid() is null; why text:=btrim(coalesce(p_reason,''));
    begin
      select * into r from public.nv_client_projects where id=p_id for update;
      if r.id is null then raise exception 'project not found'; end if;
      if not svc and not (public.nv_plat('clients', true) and public.nv_plat_cl(r.client_id)) then raise exception 'only the platform owner' using errcode='42501'; end if;
      if length(why)<3 then raise exception 'reason required'; end if;
      if to_regclass('public.nv_requests') is not null and exists(select 1 from public.nv_requests where cproj_id=p_id) then raise exception 'project linked to a price request'; end if;
      if not svc and r.remote_id is not null then raise exception 'project exists in the owner database'; end if;
      delete from public.nv_client_projects where id=p_id;
      insert into public.nv_audit(actor,table_name,operation,row_id,old_data,new_data)
        values(auth.uid(),'nv_client_projects','DELETE',p_id::text,to_jsonb(r)-'agreement',jsonb_build_object('reason',why));
      return jsonb_build_object('ok',true,'code',r.code);
    end $$$f$;
    execute $f$revoke all on function public.nv_cproj_delete(uuid, text) from public, anon$f$;
    execute $f$grant execute on function public.nv_cproj_delete(uuid, text) to authenticated$f$;
  end if;

  if to_regclass('public.nv_clients') is not null then
    -- what still holds an owner (shown before deleting)
    execute $f$create or replace function public.nv_client_ties(p_id uuid) returns jsonb
    language plpgsql stable security definer set search_path=public as $$
    declare c public.nv_clients; j jsonb; n int;
    begin
      if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
      select * into c from public.nv_clients where id=p_id;
      if c.id is null then raise exception 'client not found'; end if;
      j:=jsonb_build_object('name',c.name,'code',c.code,'provisioned',c.provisioned_at is not null,'project_url',c.project_url);
      if to_regclass('public.nv_client_projects') is not null then select count(*) into n from public.nv_client_projects where client_id=p_id; j:=j||jsonb_build_object('projects',n); end if;
      if to_regclass('public.nv_contracts') is not null then
        select count(*) into n from public.nv_contracts where client_id=p_id and (status='accepted' or accepted_at is not null); j:=j||jsonb_build_object('contracts',n);
        select count(*) into n from public.nv_contracts where client_id=p_id and not (status='accepted' or accepted_at is not null); j:=j||jsonb_build_object('contracts_open',n);
      end if;
      if to_regclass('public.nv_invoices') is not null then select count(*) into n from public.nv_invoices where client_id=p_id; j:=j||jsonb_build_object('invoices',n); end if;
      if to_regclass('public.nv_pay_plan') is not null then select count(*) into n from public.nv_pay_plan where client_id=p_id; j:=j||jsonb_build_object('plan',n); end if;
      if to_regclass('public.nv_client_files') is not null then select count(*) into n from public.nv_client_files where client_id=p_id; j:=j||jsonb_build_object('files',n); end if;
      if to_regclass('public.nv_requests') is not null then select count(*) into n from public.nv_requests where client_id=p_id; j:=j||jsonb_build_object('requests',n); end if;
      return j;
    end $$$f$;
    execute $f$revoke all on function public.nv_client_ties(uuid) from public, anon$f$;
    execute $f$grant execute on function public.nv_client_ties(uuid) to authenticated$f$;

    execute $f$create or replace function public.nv_client_delete(p_id uuid, p_reason text, p_confirm text) returns jsonb
    language plpgsql security definer set search_path=public as $$
    declare c public.nv_clients; t jsonb; why text:=btrim(coalesce(p_reason,''));
    begin
      if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
      select * into c from public.nv_clients where id=p_id for update;
      if c.id is null then raise exception 'client not found'; end if;
      if length(why)<3 then raise exception 'reason required'; end if;
      if lower(btrim(coalesce(p_confirm,''))) not in (lower(coalesce(c.code,'')), lower(btrim(c.name))) or btrim(coalesce(p_confirm,''))='' then raise exception 'confirmation does not match'; end if;
      t:=public.nv_client_ties(p_id);
      if coalesce((t->>'projects')::int,0)>0 then raise exception 'owner has projects'; end if;
      if coalesce((t->>'contracts')::int,0)>0 then raise exception 'owner has accepted contracts'; end if;
      if coalesce((t->>'invoices')::int,0)>0 then raise exception 'owner has invoices'; end if;
      if coalesce((t->>'plan')::int,0)>0 then raise exception 'owner has a payment plan'; end if;
      if coalesce((t->>'files')::int,0)>0 then raise exception 'owner has documents'; end if;
      -- keep the history of requests and tickets, without the link
      if to_regclass('public.nv_requests') is not null then execute 'update public.nv_requests set client_id=null where client_id=$1' using p_id; end if;
      if to_regclass('public.nv_support') is not null then execute 'update public.nv_support set client_id=null where client_id=$1' using p_id; end if;
      if to_regclass('public.nv_contracts') is not null then execute 'delete from public.nv_contracts where client_id=$1' using p_id; end if;
      delete from public.nv_clients where id=p_id;
      insert into public.nv_audit(actor,table_name,operation,row_id,old_data,new_data)
        values(auth.uid(),'nv_clients','DELETE',p_id::text,jsonb_build_object('name',c.name,'code',c.code,'email',c.email,'project_url',c.project_url,'provisioned_at',c.provisioned_at),jsonb_build_object('reason',why,'ties',t));
      return jsonb_build_object('ok',true,'code',c.code,'name',c.name,'provisioned',c.provisioned_at is not null,'project_url',c.project_url);
    end $$$f$;
    execute $f$revoke all on function public.nv_client_delete(uuid, text, text) from public, anon$f$;
    execute $f$grant execute on function public.nv_client_delete(uuid, text, text) to authenticated$f$;
  end if;
end $m$;
notify pgrst, 'reload schema';
