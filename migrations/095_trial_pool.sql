-- NV136; PROVIDER project only. Run on staging first, before deploying the new client-manager.
-- There are no public table policies: only the provider service role can reserve a preconfigured slot.
begin;
create table if not exists public.nv_trial_pool (
 id uuid primary key, project_url text not null unique, publishable_key text not null,
 credential_cipher jsonb not null, portal_url text not null,
 max_assets int not null check(max_assets between 1 and 10000),
 max_schools int not null check(max_schools between 1 and 50),
 max_staff int not null check(max_staff between 1 and 10),
 max_field int not null check(max_field between 0 and 10),
 created_at timestamptz not null default now(), claimed_at timestamptz
);
create table if not exists public.nv_trial_challenge (
 id uuid primary key, email text not null, name text not null, company text not null,
 hash text not null, created_at timestamptz not null default now(),
 expires_at timestamptz not null default now()+interval '10 minutes',
 tries int not null default 0, used_at timestamptz, client_id uuid
);
alter table public.nv_trial_pool enable row level security;
alter table public.nv_trial_challenge enable row level security;
revoke all on public.nv_trial_pool,public.nv_trial_challenge from public,anon,authenticated;
grant select,insert,update,delete on public.nv_trial_pool,public.nv_trial_challenge to service_role;
create index if not exists nv_trial_challenge_email on public.nv_trial_challenge(email,created_at desc);

-- Rate limit issuance across simultaneous requests. Keep very little PII and prune old unclaimed codes.
create or replace function public.nv_trial_issue(p_id uuid,p_email text,p_name text,p_company text,p_hash text)
returns text language plpgsql set search_path=public,pg_temp as $$
begin
 perform pg_advisory_xact_lock(hashtext('nv_trial_issue'));
 delete from public.nv_trial_challenge where created_at<now()-interval '2 days';
 if (select count(*) from public.nv_trial_challenge where email=p_email and created_at>now()-interval '1 hour')>=3
 or (select count(*) from public.nv_trial_challenge where created_at>now()-interval '1 hour')>=30 then return 'busy';end if;
 if not exists(select 1 from public.nv_trial_pool where claimed_at is null) then return 'unavailable';end if;
 insert into public.nv_trial_challenge(id,email,name,company,hash) values(p_id,p_email,p_name,p_company,p_hash);
 return 'sent';
end $$;
-- A correct code claims at most one unused, isolated project. Never recycle slots automatically.
create or replace function public.nv_trial_claim(p_id uuid,p_hash text)
returns jsonb language plpgsql set search_path=public,pg_temp as $$
declare ch public.nv_trial_challenge; pool public.nv_trial_pool;
begin
 select * into ch from public.nv_trial_challenge where id=p_id for update;
 if not found or ch.used_at is not null or ch.expires_at<=now() or ch.tries>=5 then return jsonb_build_object('state','invalid');end if;
 update public.nv_trial_challenge set tries=tries+1 where id=p_id;
 if ch.hash is distinct from p_hash then return jsonb_build_object('state','invalid');end if;
 perform pg_advisory_xact_lock(hashtext('nv_trial_claim'));
 if exists(select 1 from public.nv_clients where lower(email)=ch.email) then
  update public.nv_trial_challenge set used_at=now() where id=p_id;
  return jsonb_build_object('state','existing');
 end if;
 select p.* into pool from public.nv_trial_pool p where p.claimed_at is null
  and not exists(select 1 from public.nv_clients c where c.project_url=p.project_url)
  order by p.created_at limit 1 for update of p skip locked;
 if not found then return jsonb_build_object('state','unavailable');end if;
 insert into public.nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,
 plan,grace_days,max_assets,max_schools,max_staff,max_field,max_projects,status,stage)
 values(pool.id,ch.company,ch.name,ch.email,pool.project_url,pool.publishable_key,pool.credential_cipher,pool.portal_url,
 'trial',0,pool.max_assets,pool.max_schools,pool.max_staff,pool.max_field,1,'provisioning','work');
 update public.nv_trial_pool set claimed_at=now() where id=pool.id;
 update public.nv_trial_challenge set used_at=now(),client_id=pool.id where id=p_id;
 return jsonb_build_object('state','claimed','id',pool.id);
end $$;
revoke all on function public.nv_trial_issue(uuid,text,text,text,text),public.nv_trial_claim(uuid,text) from public,anon,authenticated;
grant execute on function public.nv_trial_issue(uuid,text,text,text,text),public.nv_trial_claim(uuid,text) to service_role;
-- Aggregate only preallocated self-service slots; paid upgrades are counted by verified audit.
create or replace function public.nv_trial_pool_metrics() returns jsonb
language sql stable set search_path=public,pg_temp as $$
 select jsonb_build_object(
  'claimed',count(*) filter(where p.claimed_at is not null),
  'ready',count(*) filter(where p.claimed_at is null and c.id is null),
  'active',count(*) filter(where c.plan='trial' and c.provisioned_at is not null and c.ends_at>now()),
  'expired',count(*) filter(where c.plan='trial' and c.provisioned_at is not null and c.ends_at<=now()),
  'upgraded',count(*) filter(where p.claimed_at is not null and exists(select 1 from public.nv_audit a where a.table_name='nv_clients' and a.operation='TRIAL_UPGRADED' and a.row_id=p.id::text))
 ) from public.nv_trial_pool p left join public.nv_clients c on c.id=p.id
$$;
revoke all on function public.nv_trial_pool_metrics() from public,anon,authenticated;
grant execute on function public.nv_trial_pool_metrics() to service_role;
commit;
