-- NV130 (migration 094): open prices — per-user modules, one-time services, hosting, yearly rise, the public projection.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise exception 'unexpected: %',sqlerrm; end $$;
create or replace function pg_temp.ln(j jsonb,k text) returns jsonb language sql as $$ select x from jsonb_array_elements(j->'lines') x where x->>'k'=k limit 1 $$;
select pg_temp.ok(nv_price_cfg_ok(nv_price_default()) is null,'the NV130 example table is valid');
-- a table saved before NV130 (no svc / host / rise) still prices, with the default values filled
create temp table old as select (nv_price_default() #- '{rent,svc}' #- '{rent,host}' #- '{rent,rise}') c;
select pg_temp.ok((select nv_price_cfg_ok(c) is null from old),'a table without the NV130 keys is still valid');
select pg_temp.ok((select pg_temp.ln(nv_price_calc(c,'{"mode":"rent","assets":500,"months":12}'),'setup') is not null from old),'…and its quote gets the default setup line');
create temp table q as select nv_price_calc(nv_price_default(),'{"mode":"rent","assets":500,"users":5,"months":12,"modules":["ai","map"],"mod_users":{"ai":3},"training":2,"custom_days":1,"tagging":true,"whitelabel":true}') j;
select pg_temp.ok((select (pg_temp.ln(j,'mod:ai')->>'amount')::numeric=3*40*12 and (pg_temp.ln(j,'mod:ai')->>'users')::int=3 from q),'a per-user feature: 3 users × 40 × 12 months');
select pg_temp.ok((select (pg_temp.ln(j,'mod:map')->>'amount')::numeric=100*12 and pg_temp.ln(j,'mod:map')->>'g'='sub' from q),'a fixed add-on: 100 a month, in the subscription');
select pg_temp.ok((select (j->>'monthly')::numeric=500+750+120+100 from q),'monthly = base 500 + 500 assets × 1.5 + AI 120 + map 100 = 1 470');
select pg_temp.ok((select (pg_temp.ln(j,'setup')->>'amount')::numeric=greatest(3750,3*1470) and pg_temp.ln(j,'setup')->>'g'='once' from q),'setup = max(3 × monthly, 3 750), one-time');
select pg_temp.ok((select (pg_temp.ln(j,'training')->>'amount')::numeric=1120 and (pg_temp.ln(j,'custom')->>'amount')::numeric=1875 from q),'training 2 × 560, customisation 1 × 1 875');
select pg_temp.ok((select (pg_temp.ln(j,'tagging')->>'amount')::numeric=500*4 and (pg_temp.ln(j,'whitelabel')->>'amount')::numeric=11250 from q),'tagging done for you 500 × 4, white label 11 250');
select pg_temp.ok((select (j->>'once')::numeric=(select sum((x->>'amount')::numeric) from jsonb_array_elements(j->'lines') x where x->>'g'='once') from q),'once = the sum of the one-time lines');
select pg_temp.ok((select (j->>'year1')::numeric=round((j->>'monthly')::numeric*12+(j->>'once')::numeric,2) from q),'first year = 12 × monthly + one-time');
select pg_temp.ok((select bool_and(x ? 'g') from q, jsonb_array_elements(j->'lines') x),'every line says subscription or one-time');
-- hosting
create temp table op as select nv_price_calc(nv_price_default(),'{"mode":"rent","assets":500,"months":12,"host":"onprem"}') j;
select pg_temp.ok((select (pg_temp.ln(j,'onprem')->>'amount')::numeric=(500+750)*12 and (pg_temp.ln(j,'onprem_min')->>'amount')::numeric=67500-(500+750)*12*2 from op),'on your servers: × 2, raised to the 67 500 yearly minimum');
select pg_temp.ok((select (j->>'monthly')::numeric=67500/12.0 from op),'…monthly follows the minimum');
select pg_temp.ok((nv_price_calc(nv_price_default(),'{"mode":"rent","assets":20000,"months":12}')->>'contact')::boolean and (nv_price_calc(nv_price_default(),'{"mode":"rent","assets":100,"months":12,"host":"enterprise"}')->>'contact')::boolean,'enterprise (chosen, or above 10 000 assets): priced with the client');
select pg_temp.ok(pg_temp.fails($q$select nv_price_calc(nv_price_default(),'{"mode":"rent","host":"moon"}')$q$,'invalid host'),'an unknown hosting is refused');
-- term and rise
create temp table t3 as select nv_price_calc(nv_price_default(),'{"mode":"rent","assets":500,"months":36}') j;
select pg_temp.ok((select (pg_temp.ln(j,'rise')->>'amount')::numeric=round(1250*36*((12+12*1.05+12*1.05^2)/36-1),2) from t3),'three years: the rise line = years 2 and 3 at +5% and +10.25%');
select pg_temp.ok(pg_temp.ln(nv_price_calc(nv_price_default(),'{"mode":"rent","assets":500,"months":12}'),'rise') is null,'one year: no rise');
select pg_temp.ok((select (x->>'base')::numeric=(select sum((y->>'amount')::numeric) from jsonb_array_elements(j->'lines') y where y->>'g'='sub')
  from (select nv_price_calc(jsonb_set(nv_price_default(),'{rent,terms}','[{"min":12,"pct":10}]'),'{"mode":"rent","assets":500,"months":12,"training":3}') j) z, jsonb_array_elements(j->'discounts') x),'a term discount applies to the subscription only, never to one-time services');
-- the checker
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{rent,modules,ai,per}','"team"'))='rent.modules.ai','a module priced per «team» is refused');
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{rent,rise}','150'))='rent.rise','a rise above 100% is refused');
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{rent,host,onprem_mult}','0.5'))='rent.host.onprem_mult','on-premise cheaper than the cloud is refused');
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{rent,svc,training}','-1'))='rent.svc.training','a negative service price is refused');
-- the visitor's input
create temp table ri as select nv_req_input('{"mode":"rent","host":"onprem","mod_users":{"ai":4,"BAD KEY":3,"map":0},"training":9999,"custom_days":2,"tagging":true,"whitelabel":"yes","junk":1}') j;
select pg_temp.ok((select j->>'host'='onprem' and j->'mod_users'='{"ai":4}' and (j->>'training')::int=500 and (j->>'custom_days')::int=2 and (j->>'tagging')::boolean and not (j->>'whitelabel')::boolean and not j ? 'junk' from ri),'the clean input keeps the NV130 keys, clamps them and drops the rest');
-- the public projection (anon)
set role anon;
select pg_temp.ok((nv_price_public()->'rent'->'svc'->>'training')::numeric=560 and nv_price_public()->'modules'->'ai'->>'per'='user' and (nv_price_public()->'modules'->'map'->>'month')::numeric=100,'visitors see every unit price (open pricing)');
select pg_temp.ok((nv_price_quote('{"mode":"rent","assets":500,"months":12,"modules":["ai"],"mod_users":{"ai":2}}')->>'monthly')::numeric=500+750+80,'the live quote prices a per-user feature for the chosen users');
select pg_temp.ok(pg_temp.fails($q$select nv_price_calc(nv_price_default(),'{}')$q$,'permission denied'),'the price function itself stays closed to visitors');
reset role;
