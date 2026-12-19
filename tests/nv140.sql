begin;
do $$
declare c jsonb:=public.nv_price_default(); i jsonb:='{"mode":"service","kind":"baseline","levels":4,"assets":1000}'; a jsonb;b jsonb;fail boolean:=false;
begin
 if public.nv_price_cfg_ok(c) is not null then raise exception 'invalid default configuration';end if;
 a:=public.nv_price_calc(c,i); b:=public.nv_price_calc(c,i||'{"after_access":"view","after_months":12}');
 if a->'total'<>b->'total' or (b->'after_sales'->>'total')::numeric<>4140 or b->'after_sales'->>'payable_now'<>'false' then raise exception 'view not separate %',b;end if;
 b:=public.nv_price_calc(c,i||'{"after_access":"full","after_months":12,"after_users":5,"after_modules":["ai"],"view_months":12}');
 if a->'total'<>b->'total' or (b->'after_sales'->>'monthly')::numeric<>2200 or exists(select from jsonb_array_elements(b->'lines') l where l->>'k'='view') then raise exception 'full double billed %',b;end if;
 if (select count(*) from jsonb_array_elements(b->'after_sales'->'lines') l where l->>'k'='mod:ai')<>1 then raise exception 'AI missing or duplicate';end if;
 begin perform public.nv_price_calc(c,i||'{"addons":{"premium_support":1}}');exception when others then if sqlerrm like 'addon unavailable:%' then fail:=true;else raise;end if;end;
 if not fail then raise exception 'inactive addon sold';end if;
 c:=jsonb_set(jsonb_set(c,'{addons,premium_support,on}','true'),'{addons,premium_support,price}','100');
 c:=jsonb_set(jsonb_set(c,'{addons,field_audit,on}','true'),'{addons,field_audit,price}','500');
 if public.nv_price_cfg_ok(c) is not null then raise exception 'valid configured addon rejected %',public.nv_price_cfg_ok(c);end if;
 b:=public.nv_price_calc(c,public.nv_req_input(i||'{"after_access":"view","after_months":12,"training":2,"addons":{"premium_support":1,"field_audit":2}}'));
 if (b->>'after')::numeric<>10120 or (b->'after_sales'->>'total')::numeric<>5520 then raise exception 'addon amounts wrong %',b;end if;
 b:=public.nv_price_calc(c,'{"mode":"rent","assets":1000,"months":12,"addons":{"premium_support":1,"field_audit":2}}');
 if (select count(*) from jsonb_array_elements(b->'lines') l where l->>'k'='addon:premium_support' and (l->>'amount')::numeric=1200)<>1 then raise exception 'rent recurring addon wrong %',b;end if;
 if public.nv_price_cfg_ok(jsonb_set(c,'{addons,premium_support,price}','0')) is null then raise exception 'enabled unpriced item accepted';end if;
 if public.nv_price_cfg_ok(jsonb_set(c,'{addons,premium_support,price}','-1')) is null then raise exception 'negative price accepted';end if;
 if public.nv_price_public()->>'after_sales_v140'<>'true' then raise exception 'public flag missing';end if;
 if exists(select 1 from jsonb_object_keys(public.nv_price_public()->'addons')) then raise exception 'disabled addons publicly exposed';end if;
end $$;
-- Freeze a synthetic request quote with no required-file fixtures; production template settings are not changed.
do $$
declare r jsonb;q jsonb;i jsonb;
begin
 update public.nv_xtpl set active=false;
 i:='{"mode":"service","assets":1000,"after_access":"full","after_months":12,"after_users":5}';
 r:=public.nv_request_new(jsonb_build_object('name','Local Fixture','email','nv140@example.invalid','phone','0501234567','input',i));
 q:=public.nv_request_quote(r->>'token');
 if q->'quote'->>'total' is distinct from r->'quote'->>'total' or q->'quote'->'after_sales'->>'payable_now' is distinct from 'false' then raise exception 'formal quote lost after sales or changed amount %',q;end if;
 if not exists (select 1 from public.nv_quotes where no=q->>'no' and quote ? 'after_sales') then raise exception 'after sales snapshot missing';end if;
end $$;
rollback;
