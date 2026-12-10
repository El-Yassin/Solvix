-- NV82 — the client profile archive (PROVIDER project; harmless elsewhere: it does nothing without nv_clients).
-- Every document the platform owner keeps with a client (signed contract, purchase order, invoices, letters, handover minutes…)
-- is stored in the private bucket nv-client-docs under <client id>/… and listed in nv_client_files. Files are never deleted:
-- «حذف» moves them to the archive with a reason, and they stay downloadable for the platform owner.
do $do$ begin
  if to_regclass('public.nv_clients') is null then return; end if;
  create table if not exists public.nv_client_files(
    id uuid primary key default gen_random_uuid(),
    client_id uuid not null references public.nv_clients(id) on delete restrict,
    kind text not null default 'other' check (kind in ('contract','po','invoice','letter','handover','legal','tech','other')),
    title text not null check (length(title) between 1 and 200),
    note text not null default '' check (length(note)<=2000),
    path text not null unique check (length(path)<=400),
    name text not null check (length(name) between 1 and 200),
    mime text not null default '' check (length(mime)<=120),
    size bigint not null default 0 check (size>=0 and size<=26214400),
    created_at timestamptz not null default now(),
    created_by uuid,
    created_email text not null default '',
    deleted_at timestamptz,
    deleted_by uuid,
    delete_reason text
  );
  create index if not exists nv_client_files_client on public.nv_client_files(client_id,created_at desc);
  alter table public.nv_client_files enable row level security;
  revoke all on public.nv_client_files from public,anon,authenticated;
end $do$;

insert into storage.buckets(id,name,public,file_size_limit) values('nv-client-docs','nv-client-docs',false,26214400) on conflict(id) do nothing;
update storage.buckets set public=false,file_size_limit=26214400 where id='nv-client-docs';

do $do$ begin
  execute $q$drop policy if exists p_nv_cdoc_read on storage.objects$q$;
  execute $q$drop policy if exists p_nv_cdoc_insert on storage.objects$q$;
  if to_regprocedure('public.nv_platform()') is not null then
    execute $q$create policy p_nv_cdoc_read on storage.objects for select using (bucket_id='nv-client-docs' and public.nv_platform())$q$;
    execute $q$create policy p_nv_cdoc_insert on storage.objects for insert with check (bucket_id='nv-client-docs' and public.nv_platform())$q$;
  end if;
exception when insufficient_privilege then
  raise notice 'nv-client-docs: لم تُحدَّث سياسات التخزين (لا صلاحية على storage.objects) — أضف سياستي القراءة والرفع لمالك المنصة من Storage ← Policies';
end $do$;

do $do$ begin
  if to_regclass('public.nv_client_files') is null then return; end if;

  execute $f$
  create or replace function public.nv_client_files_list(p_client uuid) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(to_jsonb(f) order by f.deleted_at nulls first,f.created_at desc) from public.nv_client_files f where f.client_id=p_client),'[]'::jsonb);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_add(p_client uuid,p jsonb) returns jsonb
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files; v_path text:=coalesce(p->>'path','');
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    if not exists(select 1 from public.nv_clients where id=p_client) then raise exception 'invalid client'; end if;
    -- the file must sit in this client's folder and already be uploaded
    if v_path !~ ('^'||p_client::text||'/[A-Za-z0-9._-]{1,250}$') then raise exception 'invalid path'; end if;
    if not exists(select 1 from storage.objects o where o.bucket_id='nv-client-docs' and o.name=v_path) then raise exception 'file not uploaded'; end if;
    insert into public.nv_client_files(client_id,kind,title,note,path,name,mime,size,created_by,created_email)
    values(p_client,coalesce(nullif(p->>'kind',''),'other'),left(coalesce(nullif(trim(p->>'title'),''),p->>'name','ملف'),200),left(coalesce(p->>'note',''),2000),v_path,
           left(coalesce(nullif(p->>'name',''),'file'),200),left(coalesce(p->>'mime',''),120),greatest(0,coalesce((p->>'size')::bigint,0)),auth.uid(),coalesce((select email from auth.users where id=auth.uid()),''))
    returning * into r;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ADDED',p_client::text,jsonb_build_object('file',r.id,'title',r.title,'kind',r.kind,'name',r.name));
    return to_jsonb(r);
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_archive(p_id uuid,p_reason text) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    if length(trim(coalesce(p_reason,'')))<3 then raise exception 'reason required'; end if;
    update public.nv_client_files set deleted_at=now(),deleted_by=auth.uid(),delete_reason=left(trim(p_reason),500) where id=p_id and deleted_at is null returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_ARCHIVED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title,'reason',r.delete_reason));
  end $b$;$f$;

  execute $f$
  create or replace function public.nv_client_file_restore(p_id uuid) returns void
  language plpgsql security definer set search_path=public as $b$
  declare r public.nv_client_files;
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    update public.nv_client_files set deleted_at=null,deleted_by=null,delete_reason=null where id=p_id returning * into r;
    if r.id is null then raise exception 'file not found'; end if;
    insert into public.nv_audit(actor,table_name,operation,row_id,new_data) values(auth.uid(),'nv_client_files','FILE_RESTORED',r.client_id::text,jsonb_build_object('file',r.id,'title',r.title));
  end $b$;$f$;

  -- the client's history: audit rows of the client and of its files, newest first
  execute $f$
  create or replace function public.nv_client_history(p_client uuid,p_limit int default 200) returns jsonb
  language plpgsql stable security definer set search_path=public as $b$
  begin
    if not public.nv_platform() then raise exception 'not allowed' using errcode='42501'; end if;
    return coalesce((select jsonb_agg(x order by x.at desc) from (select a.at as at,a.operation as op,a.table_name as t,a.new_data as d,(select email from auth.users u where u.id=a.actor) as by
      from public.nv_audit a where a.row_id=p_client::text and a.table_name in ('nv_clients','nv_client_files') order by a.at desc limit least(greatest(coalesce(p_limit,200),1),1000)) x),'[]'::jsonb);
  end $b$;$f$;

  execute 'revoke all on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) from public,anon';
  execute 'grant execute on function public.nv_client_files_list(uuid),public.nv_client_file_add(uuid,jsonb),public.nv_client_file_archive(uuid,text),public.nv_client_file_restore(uuid),public.nv_client_history(uuid,int) to authenticated';
end $do$;
