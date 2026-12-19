// NV123: «التسعير» — the price table and «جرّب سعراً». The nv_price_* RPCs run on a REAL local PostgreSQL (database f123ui =
// solvix_setup.sql + the platform owner, made fresh each run), so the page shows prices computed by the server function itself.
// Everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV123_DB||'f123ui',TPL=process.env.NV123_TPL||'s122',OWN='00000000-0000-0000-0000-0000000123b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
for(const f of ['088_pricing.sql','089_protected_templates.sql','090_price_requests.sql','091_request_page.sql','092_request_quote_pay.sql','093_request_provision.sql','094_pricing_open.sql','095_trial_pool.sql','096_trial_upgrade.sql','097_asset_pricing.sql','098_after_sales.sql'])execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg(DB,`insert into auth.users(id,email) values ('${OWN}','sys@x.com') on conflict do nothing; insert into nv_staff(user_id,email,name,role) values ('${OWN}','sys@x.com','مالك المنصة','sysadmin') on conflict do nothing; update nv_staff set platform=true where user_id='${OWN}';`);
const q=sql=>pg(DB,sql);const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
function pgRpc(fn,args){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  try{const out=q(`set role authenticated; select set_config('request.jwt.claim.sub','${OWN}',false) is null; select to_jsonb(${call});`).split('\n').pop();return {data:JSON.parse(out),error:null}}
  catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&/^nv_price_/.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args))}return handle(j)};
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:950}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));const prompts=[];a.on('dialog',d=>{if(d.type()==='prompt')d.accept(prompts.shift()??'');else d.accept()});
 await a.goto(U+'#login');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('a[href="#admin/pricing"]',{timeout:20000});ok(true,'«التسعير» is in the «النظام» group for the platform owner');
 await a.click('a[href="#admin/pricing"]');await a.waitForSelector('[data-kpi=pr123]');
 ok((await a.getAttribute('[data-kpi=pr123]','data-val'))==='0,0'&&/قيم مثال/.test(await a.textContent('#pr123')),'nothing saved yet: the example values are shown (version 0)');
 const tot=async()=>{await a.waitForFunction(()=>document.querySelector('[data-kpi=pr123res]')||document.querySelector('[data-pr123err]'),null,{timeout:15000});return await a.$eval('[data-kpi=pr123res]',e=>+e.dataset.val).catch(()=>null)};
 const settle=async()=>{await a.waitForTimeout(500);await a.waitForFunction(()=>!document.querySelector('#pr123Res .nv-sk-in'),null,{timeout:15000});await a.waitForTimeout(300)};
 // service (NV139): 5000 assets, baseline, 4 levels, one site (the panel's defaults); buildings are not charged
 await settle();const t0=await tot();
 const exp0=JSON.parse(q(`select nv_price_calc(nv_price_default(),'{"mode":"service","kind":"baseline","levels":4,"assets":5000,"labels":0,"building_count":0,"site_count":1,"remote_sites":0,"reports":"","view_months":0}')`)).total;
 ok(Math.abs(t0-exp0)<0.01,'the panel shows the server price ('+t0+' = '+exp0+')');
 ok(calls.includes('nv_price_try'),'the price comes from nv_price_try (no price computed in the browser)');
 await a.selectOption('#t_lv','6');await settle();const t1=await tot();ok(t1>t0,'6 classification levels raise the price ('+t0+' → '+t1+')');
 await a.fill('#t_assets','3000');await settle();const t2=await tot();ok(t2<t1,'fewer assets lower it ('+t2+')');
 await a.selectOption('#t_rep','full');await settle();ok(!!(await a.$('#pr123Res tr[data-k="rep:full"]')),'choosing the full reports adds its line');
 await a.selectOption('#t_kind','validation');await settle();const t3=await tot();ok(t3<t2+3000,'validation costs less than baseline');
 // edit the table: the try panel follows the unsaved table
 await a.click('[data-pr123t=service]');await a.waitForSelector('[data-p=\'["service","asset"]\']');
 await a.fill('[data-p=\'["service","asset"]\']','20');await settle();const t4=await tot();ok(t4>t3,'editing the asset price changes «جرّب سعراً» before saving ('+t3+' → '+t4+')');
 ok((await a.getAttribute('[data-kpi=pr123]','data-val'))==='0,1'&&await a.isVisible('#pr123D'),'the page marks unsaved changes');
 // rent
 await a.click('label[for=t_m_rent]');await a.waitForSelector('#t_months');await a.fill('#t_assets','3000');await a.fill('#t_users','8');await a.check('[data-tm=ai]');await a.selectOption('#t_bill','year');await a.selectOption('#t_lv','4');await a.selectOption('#t_kind','baseline');await a.fill('#t_labels','100');
 await settle();const t5=await tot();const exp5=JSON.parse(q(`select nv_price_calc(nv_price_default(),'{"mode":"rent","kind":"baseline","levels":4,"assets":3000,"labels":100,"users":8,"modules":["ai"],"months":12,"billing":"year"}')`)).total;ok(Math.abs(t5-exp5)<0.01,'rent example: 3000 assets, 8 users, AI, 12 months yearly, 100 labels = the server price ('+t5+' = '+exp5+')');
 ok(!(await a.$('#pr123Res tr[data-d=term]'))&&!(await a.$('#pr123Res tr[data-d=yearly]')),'the current table has no term / yearly discount, so none is shown (NV130)');
 await a.click('[data-pr123t=rent]');await a.waitForSelector('[data-tier="1"]');await a.fill('[data-tier="1"] td:nth-child(2) input','2');await settle();const t6=await tot();ok(t6>t5,'raising the 1000–5000 tier price raises the rent ('+t6+')');
 // an invalid table is reported by the server with its place
 await a.click('[data-pr123t=common]');await a.waitForSelector('[data-kind=validation]');await a.fill('#pr123Tab input[data-p*="vat"]','150');await settle();
 ok(/قيمة غير صحيحة في الجدول: vat/.test(await a.textContent('#pr123Res')),'VAT 150 is refused by the server checker');
 await a.fill('#pr123Tab input[data-p*="vat"]','15');await settle();
 // save → version 1 stored in the database
 prompts.push('أول جدول');await a.click('#pr123Save');await a.waitForFunction(()=>(document.querySelector('[data-kpi=pr123]')?.dataset.val||'')==='1,0',null,{timeout:15000});
 ok(q(`select ver||'|'||(cfg->'service'->>'asset')||'|'||(cfg->'rent'->'tiers'->1->>'price') from nv_price_cfg`)==='1|20|2','saving stores version 1 with the edits in the database');
 ok(q(`select note from nv_price_vers where ver=1`)==='أول جدول','the version keeps its note');
 // stale save refused
 q(`update nv_price_cfg set ver=7`);await a.click('[data-pr123t=common]');await a.fill('[data-kind=baseline] input[type=number]','1.1');prompts.push('');await a.click('#pr123Save');await a.waitForSelector('#pr123Msg:not([hidden])');
 ok(/جهاز آخر/.test(await a.textContent('#pr123Msg')),'a save from an old version is refused in Arabic');q(`update nv_price_cfg set ver=1`);
 await a.click('#pr123Reset');await a.waitForFunction(()=>(document.querySelector('[data-kpi=pr123]')?.dataset.val||'')==='1,0');ok(true,'«تراجع» returns to the saved table');
 // versions → load an old one
 await a.click('[data-pr123t=vers]');await a.waitForSelector('[data-prv="1"]');ok((await a.$$('[data-prv]')).length===1,'the versions tab lists version 1');
 await a.click('#pr123Def');await a.waitForFunction(()=>(document.querySelector('[data-kpi=pr123]')?.dataset.val||'').endsWith(',1'));await a.click('[data-pr123t=service]');
 ok((await a.$eval('[data-p=\'["service","asset"]\']',e=>e.value))==='8','«قيم المثال» loads the example table (unsaved)');
 await a.click('[data-pr123t=vers]');await a.click('[data-pv="1"]');await a.waitForSelector('[data-pr123t=service].nav-link');await a.waitForTimeout(400);await a.click('[data-pr123t=service]');await a.waitForSelector('[data-p=\'["service","asset"]\']');ok((await a.$eval('[data-p=\'["service","asset"]\']',e=>e.value))==='20','loading version 1 puts its values back for editing');
 await a.screenshot({path:B+'/shots/nv123_pricing.png',fullPage:true});
 // phone width: nothing wider than the screen
 await a.setViewportSize({width:390,height:844});await a.waitForTimeout(400);
 ok(await a.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+1),'no sideways scroll on a phone');
 await a.setViewportSize({width:1366,height:950});
 // not the platform owner → no link, no page
 await a.evaluate(()=>{Cloud.platform=false;location.hash='#admin/clients'});await a.waitForTimeout(700);await a.evaluate(()=>location.hash='#admin/pricing');await a.waitForSelector('.nv-empty');
 ok(/لمالك المنصة فقط/.test(await a.textContent('.nv-empty'))&&!(await a.$('a[href="#admin/pricing"]')),'an Admin who is not the platform owner sees neither the link nor the page');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
