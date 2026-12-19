-- NV137 provider-only, after 095. Baseline SaaS rental can quote using entered quantities.
-- Validation / reconciliation and managed service retain their existing file requirements.
begin;
create or replace function public.nv_req_tpls(p_mode text,p_kind text) returns jsonb
language sql stable security definer set search_path=public as $$
 select coalesce(jsonb_agg(public.nv_xtpl_def(id)||jsonb_build_object('need',
 case when p_mode='rent' and p_kind='baseline' then 'opt' else use->>p_kind end) order by ord,id),'[]')
 from public.nv_xtpl where active and p_mode=any(modes) and coalesce(use->>p_kind,'no') in ('req','opt')
$$;
revoke all on function public.nv_req_tpls(text,text) from public,anon,authenticated;
-- Service-only snapshot: no supplied amount/terms from the browser.
create or replace function public.nv_trial_upgrade_snapshot(p_request uuid,p_client uuid) returns jsonb
language plpgsql stable set search_path=public,pg_temp as $$
declare r public.nv_requests;q public.nv_quotes;v public.nv_invoices;c public.nv_clients; d jsonb; nb int;
begin
 select * into r from public.nv_requests where id=p_request;
 select * into c from public.nv_clients where id=p_client;
 if r.id is null or c.id is null or c.plan<>'trial' or c.provisioned_at is null or c.status<>'active'
 or c.stage<>'work' or r.mode<>'rent' or r.status<>'won' or r.client_id is distinct from p_client
 or r.approved_at is null or r.paid_at is null or r.linked_at is null
 or lower(r.email)<>lower(c.email) then raise exception 'trial upgrade not eligible';end if;
 select * into q from public.nv_quotes where id=r.quote_id and request_id=r.id and status='ordered';
 select * into v from public.nv_invoices where id=r.invoice_id and request_id=r.id and client_id=c.id;
 if q.id is null or v.id is null or v.kind<>'invoice' or v.status<>'paid' or v.paid<v.total
 or v.total<=0 or v.total is distinct from (q.quote->>'total')::numeric then raise exception 'full payment not verified';end if;
 if r.contract_id is not null and not exists(select 1 from public.nv_contracts where id=r.contract_id and status='accepted' and client_id=c.id) then raise exception 'contract not accepted';end if;
 select rows into nb from public.nv_request_files where request_id=r.id and tpl_id='buildings' and ok;
 d:=public.nv_req_dates(r);
 return jsonb_build_object('request_id',r.id,'quote_id',q.id,'invoice_id',v.id,'input',q.input,'dates',d,'contract_id',r.contract_id,'max_schools',nullif(nb,0));
end $$;
revoke all on function public.nv_trial_upgrade_snapshot(uuid,uuid) from public,anon,authenticated;
grant execute on function public.nv_trial_upgrade_snapshot(uuid,uuid) to service_role;
grant execute on function public.nv_req_dates(public.nv_requests) to service_role;
create or replace function public.nv_request_done(p_id uuid, p_cproj uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  select * into r from public.nv_requests where id = p_id for update;
  if r.id is null then raise exception 'not found'; end if;
  if r.linked_at is null or r.client_id is null then raise exception 'request not linked'; end if;
  if r.mode='rent' and exists(select 1 from public.nv_clients c where c.id=r.client_id and c.plan='trial') then raise exception 'activate paid subscription before completing trial upgrade';end if;
  if p_cproj is not null and not exists(select 1 from public.nv_client_projects where id = p_cproj and client_id = r.client_id) then raise exception 'project not found'; end if;
  update public.nv_requests set provisioned_at = coalesce(provisioned_at, now()), cproj_id = coalesce(p_cproj, cproj_id), updated_at = now() where id = r.id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_requests', 'PROVISIONED', r.id::text, jsonb_build_object('code', r.code, 'client', r.client_id, 'project', p_cproj));
  return public.nv_request_draft(p_id);
end $f$;


commit;
