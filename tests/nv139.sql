begin;
do $$
declare c jsonb:=public.nv_price_default(); i jsonb:='{"mode":"service","kind":"baseline","levels":4,"assets":1000}'; a jsonb; b jsonb; q jsonb; failed boolean;
begin
 a:=public.nv_price_calc(c,i||'{"building_count":1,"site_count":1}');
 b:=public.nv_price_calc(c,i||'{"building_count":100,"site_count":1,"buildings":{"كبير":100},"far":100}');
 if a->>'total'<>b->>'total' or a->>'sub'<>'8000.00' then raise exception 'building fee or incorrect asset fee % %',a,b;end if;
 if exists(select 1 from jsonb_array_elements(b->'lines') x where x->>'k' like 'bld:%' or x->>'k'='far') then raise exception 'building fee returned';end if;
 c:=jsonb_set(c,'{service}',c->'service'||'{"project_setup":200,"site_visit":50,"remote_visit":100,"asset_vol":[{"min":1000,"pct":10}]}');
 a:=public.nv_price_calc(c,i||'{"site_count":2,"remote_sites":1,"building_count":50}');
 if (a->>'sub')::numeric<>8400 or (a->'discounts'->0->>'amount')::numeric<>800 then raise exception 'itemized charges or discount wrong %',a;end if;
 i:=public.nv_req_input('{"mode":"service","estimated":true,"assets":9999999,"estimate_rooms":20,"estimate_per_room":4,"estimate_shared":10}');
 if (i->>'assets')::int<>90 then raise exception 'estimate incorrect %',i;end if;
 q:=public.nv_price_calc(public.nv_price_default(),i);
 if jsonb_array_length(q->'warnings')=0 or (q->'lines'->0->>'q')::int<>90 then raise exception 'estimate quote missing %',q;end if;
 failed:=false;begin perform public.nv_price_calc(c,'{"mode":"service","assets":0,"buildings":{"كبير":3}}');exception when others then if sqlerrm='positive asset count required' then failed:=true;else raise;end if;end;
 if not failed then raise exception 'zero assets quoted';end if;
 failed:=false;begin perform public.nv_price_calc(c,'{"mode":"service","assets":2,"site_count":1,"remote_sites":2}');exception when others then if sqlerrm='remote sites exceed site count' then failed:=true;else raise;end if;end;
 if not failed then raise exception 'invalid remote quantity';end if;
 if public.nv_price_cfg_ok(c) is not null then raise exception 'invalid config %',public.nv_price_cfg_ok(c);end if;
 if public.nv_price_cfg_ok(jsonb_set(c,'{service,site_visit}','-5')) is null then raise exception 'negative site fee accepted';end if;
 if coalesce((public.nv_price_public()->>'asset_pricing')::bool,false)<>true then raise exception 'public rollout flag missing';end if;
 if exists(select 1 from public.nv_xtpl t, jsonb_array_elements(t.cols) x where t.id='buildings' and x->>'k'='size' and (x->>'req')::boolean) then raise exception 'size still mandatory';end if;
end $$;
do $$
declare rid uuid:=gen_random_uuid(); t text:=repeat('b',64); i jsonb; q jsonb; failed boolean:=false;
begin
 i:=public.nv_req_input('{"mode":"service","estimated":true,"estimate_rooms":100,"estimate_per_room":10}');
 q:=public.nv_price_calc(public.nv_price_default(),i);
 insert into public.nv_requests(id,code,token,owner_code,name,email,phone,mode,kind,input,typed,quote)
 values(rid,'RQ-ESTIMATE-TEST',t,'CL-TEST','Fixture','fixture@example.invalid','0500000000','service','baseline',i,i,q);
 begin perform public.nv_request_quote(t);
 exception when others then if sqlerrm='confirm asset count before formal quote' then failed:=true;else raise;end if;end;
 if not failed or exists(select 1 from public.nv_quotes where request_id=rid) then raise exception 'estimate formally quoted';end if;
end $$;
rollback;
