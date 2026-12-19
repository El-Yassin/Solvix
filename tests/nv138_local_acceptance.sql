-- Disposable PostgreSQL only. All synthetic rows roll back.
begin;
set local role service_role;
do $$
declare
 slot uuid:=gen_random_uuid(); ch uuid:=gen_random_uuid(); ch2 uuid:=gen_random_uuid(); ch3 uuid:=gen_random_uuid(); slot2 uuid:=gen_random_uuid(); expired_ch uuid:=gen_random_uuid();
 rid uuid:=gen_random_uuid(); qid uuid:=gen_random_uuid(); vid uuid:=gen_random_uuid();
 em text:='acceptance@example.invalid'; a jsonb; failed boolean; i int;
begin
 -- Service role must actually execute claim and metrics, not just have listed grants.
 insert into public.nv_trial_pool(id,project_url,publishable_key,credential_cipher,portal_url,max_assets,max_schools,max_staff,max_field)
 values(slot,'https://fixture-'||slot||'.supabase.co','fixture','{}','https://example.invalid',50,2,2,2);
 if public.nv_trial_issue(ch,em,'Manager','Fixture','correct')<>'sent' then raise exception 'issue failed';end if;
 for i in 1..5 loop
  a:=public.nv_trial_claim(ch,'wrong');if a->>'state'<>'invalid' then raise exception 'wrong code accepted';end if;
 end loop;
 a:=public.nv_trial_claim(ch,'correct');if a->>'state'<>'invalid' then raise exception 'attempt limit failed';end if;
 if public.nv_trial_issue(ch2,em,'Manager','Fixture','correct')<>'sent' then raise exception 'second issue failed';end if;
 if public.nv_trial_issue(ch3,em,'Manager','Fixture','correct')<>'sent' then raise exception 'third issue failed';end if;
 if public.nv_trial_issue(gen_random_uuid(),em,'Manager','Fixture','correct')<>'busy' then raise exception 'issuance rate limit failed';end if;
 a:=public.nv_trial_claim(ch2,'correct');if a->>'state'<>'claimed' or a->>'id'<>slot::text then raise exception 'claim failed';end if;
 if (public.nv_trial_pool_metrics()->>'claimed')::int<>1 then raise exception 'claimed metric failed';end if;
 insert into public.nv_trial_pool(id,project_url,publishable_key,credential_cipher,portal_url,max_assets,max_schools,max_staff,max_field)
 values(slot2,'https://fixture-'||slot2||'.supabase.co','fixture','{}','https://example.invalid',50,2,2,2);
 a:=public.nv_trial_claim(ch3,'correct');if a->>'state'<>'existing' then raise exception 'same email allocated twice';end if;
 if (public.nv_trial_pool_metrics()->>'ready')::int<>1 then raise exception 'duplicate claim consumed capacity';end if;
 if public.nv_trial_issue(expired_ch,'expired@example.invalid','Manager','Fixture','correct')<>'sent' then raise exception 'expiry fixture failed';end if;
 update public.nv_trial_challenge set expires_at=now()-interval '1 second' where id=expired_ch;
 a:=public.nv_trial_claim(expired_ch,'correct');if a->>'state'<>'invalid' then raise exception 'expired challenge accepted';end if;

 update public.nv_clients set status='active',stage='work',provisioned_at=now(),starts_at=now(),ends_at=now()+interval '7 days' where id=slot;
 if (public.nv_trial_pool_metrics()->>'active')::int<>1 then raise exception 'active metric failed';end if;
 update public.nv_clients set ends_at=now()-interval '1 minute' where id=slot;
 if (public.nv_trial_pool_metrics()->>'expired')::int<>1 then raise exception 'expired metric failed';end if;
 -- Paid transition snapshot using the actual tables and date calculation.
 insert into public.nv_requests(id,code,token,owner_code,client_id,name,company,email,phone,mode,kind,input,quote,status,approved_at,paid_at,linked_at)
 values(rid,'RQ-TEST-0001',repeat('a',64),'CL-TEST',slot,'Manager','Fixture',em,'000','rent','baseline','{"users":4,"assets":100,"months":12,"host":"cloud"}','{"total":1000}','won',now(),now(),now());
 insert into public.nv_quotes(id,no,request_id,ver,status,valid_until,input,quote,buyer,seller,hash)
 values(qid,'QT-TEST-1',rid,1,'ordered',current_date+7,'{"users":4,"assets":100,"months":12,"host":"cloud"}','{"total":1000}','{}','{}','fixture');
 insert into public.nv_invoices(id,no,client_id,request_id,token,seller,buyer,lines,subtotal,vat_pct,vat,total,paid,status,qr,hash)
 values(vid,'INV-TEST-1',slot,rid,'fixture-invoice','{}','{}','[]',1000,0,0,1000,500,'partial','fixture','fixture');
 update public.nv_requests set quote_id=qid,invoice_id=vid where id=rid;
 failed:=false;
 begin perform public.nv_trial_upgrade_snapshot(rid,slot);exception when others then if sqlerrm='full payment not verified' then failed:=true;else raise;end if;end;
 if not failed then raise exception 'partial invoice accepted';end if;
 update public.nv_invoices set status='paid',paid=1000,total=1001 where id=vid;
 failed:=false;
 begin perform public.nv_trial_upgrade_snapshot(rid,slot);exception when others then if sqlerrm='full payment not verified' then failed:=true;else raise;end if;end;
 if not failed then raise exception 'mismatched invoice accepted';end if;
 update public.nv_invoices set total=1000 where id=vid;
 a:=public.nv_trial_upgrade_snapshot(rid,slot);
 if a->>'invoice_id'<>vid::text or a->>'quote_id'<>qid::text or a->'input'->>'assets'<>'100' or a->'dates'->>'ends_at' is null then raise exception 'valid snapshot failed %',a;end if;
 update public.nv_invoices set status='credited' where id=vid;
 failed:=false;
 begin perform public.nv_trial_upgrade_snapshot(rid,slot);exception when others then if sqlerrm='full payment not verified' then failed:=true;else raise;end if;end;
 if not failed then raise exception 'credited invoice accepted';end if;
 update public.nv_clients set plan='custom',ends_at=now()+interval '12 months' where id=slot;
 insert into public.nv_audit(table_name,operation,row_id,new_data) values('nv_clients','TRIAL_UPGRADED',slot::text,jsonb_build_object('invoice_id',vid));
 if (public.nv_trial_pool_metrics()->>'upgraded')::int<>1 then raise exception 'verified conversion metric failed';end if;
end $$;
rollback;
