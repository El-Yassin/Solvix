-- NV123 (migration 088): the price table and the one price function on the server.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000123a1','sys123@x.com'),('00000000-0000-0000-0000-0000000123a2','adm123@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000123a1','sys123@x.com','مالك المنصة','sysadmin'),('00000000-0000-0000-0000-0000000123a2','adm123@x.com','','sysadmin') on conflict do nothing;
update nv_staff set platform=(user_id='00000000-0000-0000-0000-0000000123a1') where user_id in ('00000000-0000-0000-0000-0000000123a1','00000000-0000-0000-0000-0000000123a2');
-- NV130 changed the example table (no term / yearly discounts, a yearly rise, per-user AI, one-time setup). These checks keep the NV123
-- numbers: pg_temp.d() = the example table with the NV123 values and the NV130 additions switched off (works before and after NV130).
create or replace function pg_temp.d() returns jsonb language sql as $$ select jsonb_set(jsonb_set(jsonb_set(jsonb_set(jsonb_set(jsonb_set(
  nv_price_default(),'{rent,yearly}','10'),'{rent,terms}','[{"min":6,"pct":5},{"min":12,"pct":10},{"min":24,"pct":15}]'),'{rent,rise}','0'),
  '{rent,svc}','{"setup_mult":0,"setup_min":0,"training":0,"custom":0,"tagging":0,"whitelabel":0}'),
  '{rent,modules,ai}',coalesce(nv_price_default()->'rent'->'modules'->'ai','{}')||'{"month":300,"per":"org"}'),'{rent,host}','{"onprem_mult":2,"onprem_min_year":0,"enterprise_assets":0}') $$;
-- the calculation (pure)
select pg_temp.ok(nv_price_cfg_ok(nv_price_default()) is null,'the example table is valid');
create temp table r as select nv_price_calc(pg_temp.d(),'{"mode":"rent","assets":3000,"users":8,"modules":["ai","x"],"months":12,"billing":"year","labels":100}') j;
select pg_temp.ok((select (j->>'sub')::numeric from r)=54850,'rent: base 6000 + 3000 assets × 1.2 × 12 + 3 extra users + AI + 100 labels = 54 850');
select pg_temp.ok((select (j->'lines'->1->>'unit')::numeric from r)=14.4,'rent: 3000 assets fall in the second tier (1.2 a month × 12)');
select pg_temp.ok((select (j->'discounts'->0->>'amount')::numeric=5460 and (j->'discounts'->1->>'amount')::numeric=4914 from r),'rent: 10% for 12 months on everything but labels, then 10% for paying the year (on what is left)');
select pg_temp.ok((select (j->>'after')::numeric=44476 and (j->>'vat')::numeric=6671.40 and (j->>'total')::numeric=51147.40 from r),'rent: after discounts 44 476, VAT 15% 6 671.40, total 51 147.40');
select pg_temp.ok((select j->'warnings'->>0 from r)='وحدة غير متاحة: x','an unknown module is a warning, not a price');
select pg_temp.ok((nv_price_calc(pg_temp.d(),'{"mode":"rent","assets":3000,"months":12,"levels":6}')->'lines'->1->>'unit')::numeric=17.28,'6 classification levels cost 20% more per asset');
select pg_temp.ok((nv_price_calc(pg_temp.d(),'{"mode":"rent","assets":3000,"months":12,"kind":"reconciliation"}')->'lines'->1->>'unit')::numeric=18.72,'reconciliation multiplies the asset price (×1.3)');
select pg_temp.ok((nv_price_calc(pg_temp.d(),'{"mode":"rent","assets":50000,"months":3}')->'lines'->1->>'unit')::numeric=1.8,'above every tier the open tier is used (0.6 × 3 months)');
create temp table s as select nv_price_calc(pg_temp.d(),'{"mode":"service","kind":"validation","levels":5,"assets":20000,"buildings":{"كبير":40,"وسط":60,"صغير":20},"far":10,"labels":20000,"reports":"full","view_months":6}') j;
select pg_temp.ok((select (j->>'buildings')::int=120 and (j->>'sub')::numeric=235730 from s),'service: buildings by size + assets + far + reports + viewing + labels = 235 730');
select pg_temp.ok((select (x->>'unit')::numeric from s, jsonb_array_elements(j->'lines') x where x->>'k'='bld:كبير')=900,'service: a large building in a validation project = 1500 × 0.6');
select pg_temp.ok((select (x->>'unit')::numeric from s, jsonb_array_elements(j->'lines') x where x->>'k'='far')=93,'service: far surcharge = 15% of the average building price');
select pg_temp.ok((select (j->'discounts'->0->>'amount')::numeric from s)=9046.50,'service: 5% volume discount (≥ 100 buildings) on buildings + assets + far only');
select pg_temp.ok((nv_price_calc(pg_temp.d(),'{"mode":"service","buildings":{"صغير":1}}')->>'after')::numeric=5000 and (nv_price_calc(pg_temp.d(),'{"mode":"service","buildings":{"صغير":1}}')->>'min_applied')::boolean,'a small order is raised to the minimum (5 000)');
select pg_temp.ok(pg_temp.fails($q$select nv_price_calc(pg_temp.d(),'{"mode":"service"}')$q$,'buildings or assets required'),'service needs buildings or assets');
select pg_temp.ok(pg_temp.fails($q$select nv_price_calc(pg_temp.d(),'{"mode":"service","buildings":{"ضخم":2}}')$q$,'invalid size'),'an unknown building size is refused');
select pg_temp.ok(pg_temp.fails($q$select nv_price_calc(jsonb_set(pg_temp.d(),'{kinds,reconciliation,on}','false'),'{"mode":"rent","kind":"reconciliation"}')$q$,'kind not offered'),'a project kind that is turned off cannot be priced');
select pg_temp.ok((nv_price_calc(pg_temp.d(),'{"mode":"rent","assets":-5,"months":999,"users":"x"}')->>'months')::int=60,'bad inputs are clamped (months ≤ 60, assets ≥ 0)');
-- the checker
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{vat}','150'))='vat','VAT above 100 is refused');
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{rent,tiers}','[{"upto":0,"price":1},{"upto":500,"price":2}]')) like 'rent.tiers.1%','the open tier must be the last');
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{rent,tiers}','[{"upto":500,"price":1},{"upto":100,"price":2},{"upto":0,"price":1}]')) like 'rent.tiers.2%','tiers must ascend');
select pg_temp.ok(nv_price_cfg_ok(jsonb_set(nv_price_default(),'{service,bld,كبير}','-1'))='service.bld.كبير','a negative building price is refused');
-- the owner's RPCs
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000123a1',false);
select pg_temp.ok((nv_price_get()->>'ver')::int=0 and nv_price_get()->'cfg'=nv_price_default(),'before any save the owner sees the example table (version 0)');
select pg_temp.ok(pg_temp.fails($q$select * from nv_price_cfg$q$,'permission denied'),'the table is not readable directly');
select pg_temp.ok((nv_price_set(jsonb_set(nv_price_default(),'{min_total}','8000'),0,'أول جدول')->>'ver')::int=1,'saving makes version 1');
select pg_temp.ok(pg_temp.fails($q$select nv_price_set(nv_price_default(),0)$q$,'version conflict'),'saving from an old version is refused');
select pg_temp.ok(pg_temp.fails($q$select nv_price_set(jsonb_set(nv_price_default(),'{vat}','-1'),1)$q$,'invalid price table: vat'),'an invalid table is refused with its place');
select pg_temp.ok((nv_price_try('{"mode":"service","buildings":{"صغير":1}}')->>'after')::numeric=8000,'«جرّب سعراً» uses the saved table');
select pg_temp.ok((nv_price_try('{"mode":"service","buildings":{"صغير":1}}',nv_price_default())->>'after')::numeric=5000,'… or the table being edited');
select pg_temp.ok((nv_price_set(nv_price_default(),1)->>'ver')::int=2,'a second save makes version 2');
select pg_temp.ok(jsonb_array_length(nv_price_get()->'vers')=2,'both versions are listed');
select pg_temp.ok((nv_price_version(1)->>'min_total')::numeric=8000,'an old version can be read back');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000123a2',false);
select pg_temp.ok(pg_temp.fails($q$select nv_price_get()$q$,'only the platform owner'),'another Admin cannot read the prices');
select pg_temp.ok(pg_temp.fails($q$select nv_price_try('{}')$q$,'only the platform owner'),'… nor price');
select pg_temp.ok(pg_temp.fails($q$select nv_price_calc(nv_price_default(),'{}')$q$,'permission denied'),'the calculation itself is not callable by users');
reset role;
select pg_temp.ok(pg_temp.fails($q$set role anon; select nv_price_get()$q$,'permission denied'),'anon cannot call it');
reset role;
\i migrations/088_pricing.sql
select pg_temp.ok((select ver from nv_price_cfg)=2,'a re-run of the file keeps the saved table');
delete from nv_price_vers; delete from nv_price_cfg;
