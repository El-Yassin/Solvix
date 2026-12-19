-- Run only on a disposable provider test database with migrations 095 and 096 installed.
-- Every synthetic record rolls back. Tests privileges and the transaction-level claim logic.
begin;
do $$
declare slot uuid:=gen_random_uuid(); ch uuid:=gen_random_uuid(); u text:='trial-test-'||slot::text||'@example.invalid'; a jsonb;
begin
 if has_table_privilege('anon','public.nv_trial_pool','SELECT') or has_table_privilege('authenticated','public.nv_trial_challenge','SELECT') or
 has_function_privilege('anon','public.nv_trial_claim(uuid,text)','EXECUTE') or has_function_privilege('authenticated','public.nv_trial_upgrade_snapshot(uuid,uuid)','EXECUTE') then
 raise exception 'trial data is publicly accessible';end if;
 if not has_function_privilege('service_role','public.nv_trial_claim(uuid,text)','EXECUTE') then raise exception 'missing service grant';end if;
 -- Dedicated clean test provider must have no other ready slots.
 if exists(select 1 from public.nv_trial_pool where claimed_at is null) then raise exception 'use a clean disposable provider fixture';end if;
 insert into public.nv_trial_pool(id,project_url,publishable_key,credential_cipher,portal_url,max_assets,max_schools,max_staff,max_field)
 values(slot,'https://fixture-'||slot::text||'.supabase.co','fixture','{}','https://example.invalid',50,2,2,2);
 if public.nv_trial_issue(ch,u,'اسم تجريبي','شركة تجريبية','fixture-hash')<>'sent' then raise exception 'challenge not issued';end if;
 a:=public.nv_trial_claim(ch,'wrong');if a->>'state'<>'invalid' then raise exception 'wrong code accepted';end if;
 a:=public.nv_trial_claim(ch,null);if a->>'state'<>'invalid' then raise exception 'missing hash accepted';end if;
 a:=public.nv_trial_claim(ch,'fixture-hash');if a->>'state'<>'claimed' or a->>'id'<>slot::text then raise exception 'slot not allocated';end if;
 a:=public.nv_trial_claim(ch,'fixture-hash');if a->>'state'<>'invalid' then raise exception 'code replay';end if;
 if not exists(select 1 from public.nv_clients where id=slot and email=u and plan='trial' and grace_days=0 and status='provisioning') then raise exception 'wrong new client';end if;
 if exists(select 1 from jsonb_array_elements(public.nv_req_tpls('rent','baseline')) x where x->>'need'='req') then raise exception 'rental baseline still requires files';end if;
 begin perform public.nv_trial_upgrade_snapshot(gen_random_uuid(),slot);raise exception 'unpaid request unexpectedly permitted';
 exception when others then if sqlerrm<>'trial upgrade not eligible' then raise;end if;end;
end $$;
rollback;
