// NV141: the Solvix logo on quotations / invoices and the read-only quotation page #quote/<token>. The nv_price_public / quote / request RPCs run on a REAL local PostgreSQL (database f125ui =
// template s122 + migrations 088–090 + the platform owner, made fresh each run), visitors as the anon role, the platform owner as authenticated.
// Everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV141_DB||'f141ui',TPL=process.env.NV141_TPL||'s122',OWN='00000000-0000-0000-0000-0000000141b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
const runF=f=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
for(const f of ['088_pricing.sql','089_protected_templates.sql','090_price_requests.sql','091_request_page.sql','092_request_quote_pay.sql','093_request_provision.sql','094_pricing_open.sql','095_trial_pool.sql','096_trial_upgrade.sql','097_asset_pricing.sql','098_after_sales.sql','099_quote_view.sql'])execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg(DB,`insert into auth.users(id,email) values ('${OWN}','sys@x.com') on conflict do nothing; insert into nv_staff(user_id,email,name,role) values ('${OWN}','sys@x.com','مالك المنصة','sysadmin') on conflict do nothing; update nv_staff set platform=true where user_id='${OWN}';`);
const q=sql=>pg(DB,sql);const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
const ANON=/^nv_(price_public|price_quote|request_new|request_view|request_page|quote_public)$/;
function pgRpc(fn,args){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  const pre=ANON.test(fn)?'set role anon;':`set role authenticated; select set_config('request.jwt.claim.sub','${OWN}',false) is null;`;
  try{const out=q(`${pre} select to_jsonb(${call});`).split('\n').pop();return {data:JSON.parse(out),error:null}}
  catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&/^nv_(price_public|price_quote|request_new|request_view|request_page|requests_list|request_set|quote_public)$/.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args))}if(s.op==='fn')calls.push('fn:'+s.name+':'+(s.body&&s.body.kind));return handle(j)};
const sv=i=>+q(`select nv_price_calc(nv_price_cur(),'${JSON.stringify(i).replace(/'/g,"''")}')->>'total'`);

q(`insert into nv_requests(id,code,token,owner_code,name,email,phone,mode,kind,input,typed,quote) values('00000000-0000-0000-0000-000000141a01','RQ-2099-0141',repeat('a',64),'CL-0141','عميل','c141@x.com','0551112233','service','baseline','{"mode":"service","assets":10}','{"mode":"service","assets":10}','{"total":100}');
 insert into nv_quotes(no,request_id,ver,valid_until,input,quote,buyer,seller,hash) values('QT-2099-0141','00000000-0000-0000-0000-000000141a01',1,current_date+30,'{"mode":"service","kind":"baseline","assets":10,"levels":4}','{"total":5750,"sub":5000,"after":5000,"vat":750,"vat_pct":15,"lines":[{"k":"assets","l":"الأصول","q":10,"unit":8,"amount":80}]}','{"name":"عميل","company":"جهة الاختبار","email":"c141@x.com","phone":"0551112233"}','{"name":"Solvix"}',repeat('b',64));`);
const VT=q(`select view_token from nv_quotes where no='QT-2099-0141'`);
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({viewport:{width:1280,height:950}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push(e.message));
 await a.goto(U+'#quote/'+VT);await a.waitForSelector('[data-qt141]',{timeout:20000});
 ok(calls.includes('nv_quote_public'),'the page reads the quotation through nv_quote_public (anon)');
 ok((await a.getAttribute('[data-qt141]','data-qt141'))==='QT-2099-0141'&&/5,750/.test(await a.textContent('[data-qt141]')),'the quotation number and its frozen total are shown');
 ok(await a.$eval('[data-qt141] img.lg141',i=>i.complete&&i.naturalWidth>0),'the Solvix logo heads the quotation');
 ok(!(await a.$('[data-qt141] .hd h1')),'the seller «Solvix» is not repeated as text next to the logo');
 ok(/للقراءة فقط/.test(await a.textContent('[data-ro141]')),'the page says it is read only');
 ok((await a.$$('.ct76 input, .ct76 textarea, .ct76 select')).length===0&&(await a.$$('.ct76 button')).length===1,'nothing can be edited: no input, only the print button');
 ok(!/c141@x\.com|0551112233/.test(await a.textContent('.ct76')),'the client e-mail and phone are not shown on the public page');
 ok(await a.$eval('[data-qt141] [data-qr127] svg',s=>!!s),'the QR is drawn');
 const qh=await a.evaluate(async vt=>await qr141({vt}),VT);ok(qh.includes('<svg')&&/امسح للاطلاع/.test(qh),'the QR carries the read-only link with its caption');
 const link=await a.evaluate(vt=>location.origin+location.pathname+'#quote/'+vt,VT);
 const mods=await a.evaluate(async t=>{await needQR();const q=qrcode(0,'L');q.addData(t);q.make();return q.getModuleCount()},link);ok(mods>0&&mods<=45,'the read-only link is a small QR that phones read easily ('+mods+' modules)');
 const inv=await a.evaluate(()=>inv78Doc({no:'INV-1',seller:{name:'شركة البائع',vat_no:'300000000000003'},buyer:{name:'x'},lines:[],vat_pct:15,kind:'invoice'},''));
 ok(inv.includes('class="lg141"')&&inv.includes('<h1>شركة البائع</h1>'),'the tax invoice also carries the Solvix logo, with the seller name beside it');
 await a.goto(U+'#quote/'+'c'.repeat(64));await a.waitForFunction(()=>/غير صحيح/.test(document.querySelector('.ct76')?.textContent||''),null,{timeout:15000});ok(true,'an unknown link shows «الرابط غير صحيح»');
 await a.setViewportSize({width:390,height:844});await a.goto(U+'#quote/'+VT);await a.waitForSelector('[data-qt141]');await a.waitForTimeout(600);
 ok(await a.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'the read-only page fits a phone');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close()})();
