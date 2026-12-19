// NV125: the public price calculator and price requests. The nv_price_public / quote / request RPCs run on a REAL local PostgreSQL (database f125ui =
// template s122 + migrations 088–090 + the platform owner, made fresh each run), visitors as the anon role, the platform owner as authenticated.
// Everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV125_DB||'f125ui',TPL=process.env.NV125_TPL||'s122',OWN='00000000-0000-0000-0000-0000000125b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
const runF=f=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
for(const f of ['088_pricing.sql','089_protected_templates.sql','090_price_requests.sql','091_request_page.sql','092_request_quote_pay.sql','093_request_provision.sql','094_pricing_open.sql','095_trial_pool.sql','096_trial_upgrade.sql','097_asset_pricing.sql','098_after_sales.sql'])execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg(DB,`insert into auth.users(id,email) values ('${OWN}','sys@x.com') on conflict do nothing; insert into nv_staff(user_id,email,name,role) values ('${OWN}','sys@x.com','مالك المنصة','sysadmin') on conflict do nothing; update nv_staff set platform=true where user_id='${OWN}';`);
const q=sql=>pg(DB,sql);const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
const ANON=/^nv_(price_public|price_quote|request_new|request_view|request_page)$/;
function pgRpc(fn,args){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  const pre=ANON.test(fn)?'set role anon;':`set role authenticated; select set_config('request.jwt.claim.sub','${OWN}',false) is null;`;
  try{const out=q(`${pre} select to_jsonb(${call});`).split('\n').pop();return {data:JSON.parse(out),error:null}}
  catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&/^nv_(price_public|price_quote|request_new|request_view|request_page|requests_list|request_set)$/.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args))}if(s.op==='fn')calls.push('fn:'+s.name+':'+(s.body&&s.body.kind));return handle(j)};
const sv=i=>+q(`select nv_price_calc(nv_price_cur(),'${JSON.stringify(i).replace(/'/g,"''")}')->>'total'`);
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:950},acceptDownloads:true});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 await a.goto(U+'#home');await a.waitForSelector('.lp58');
 ok(!!(await a.$('[data-lp58=price]'))&&!!(await a.$('#journey58 a[href^="#home/price"]')),'the front page has «التسعير» in the menu and price links in the start paths');
 await a.click('[data-lp58=price]');await a.waitForSelector('[data-pcmode=service]');
 const tot=async()=>{await a.waitForTimeout(450);await a.waitForFunction(()=>(document.querySelector('#pc125Res [data-kpi=pc125]')||document.querySelector('[data-pc125err]'))&&document.querySelector('#pc125Res').style.opacity!=='0.55',null,{timeout:15000});await a.waitForTimeout(150);return await a.$eval('#pc125Res [data-kpi=pc125]',e=>+e.dataset.val).catch(()=>null)};
 ok(calls.includes('nv_price_public'),'the form choices come from the server (nv_price_public)');
 const kinds=await a.$$eval('[data-pckind]',x=>x.map(e=>e.dataset.pckind).join());ok(kinds==='baseline,validation,reconciliation','the three project kinds are offered ('+kinds+')');
 // NV139: the service is priced by asset count; the page starts at 0 assets and buildings are not charged
 await a.fill('#pc_assets','1000');let t=await tot();const e0=sv(await a.evaluate(()=>window.pc125In?pc125In():PC125.i));
 ok(Math.abs(t-e0)<0.01,'the shown price is the server price ('+t+' = '+e0+')');ok(calls.includes('nv_price_quote'),'priced by nv_price_quote');
 await a.fill('#pc_assets','2000');t=await tot();ok(t>e0,'more assets raise the price ('+t+')');
 await a.click('[data-pckind=validation]');const t2=await tot();ok(t2<t,'validation costs less ('+t2+')');
 await a.selectOption('#pc_levels','6');const t3=await tot();ok(t3>t2,'6 classification levels raise it ('+t3+')');
 await a.selectOption('#pc_reports','full');const t4=await tot();ok(t4>t3&&!!(await a.$('#pc125Res tr[data-k="rep:full"]')),'full reports add their line ('+t4+')');
 await a.click('[data-pcmode=rent]');await a.waitForSelector('#pc_months');await a.click('[data-pckind=baseline]');await a.selectOption('#pc_levels','4');
 await a.fill('#pc_assets','3000');await a.fill('#pc_users','8');await a.check('[data-pcm=ai]');await a.fill('#pc_labels','100');await a.click('[data-bill=year]');
 const t5=await tot();const e5=sv(await a.evaluate(()=>window.pc125In?pc125In():PC125.i));ok(Math.abs(t5-e5)<0.01,'rent: the shown price is the server price ('+t5+' = '+e5+')');
 ok(/شهرياً/.test(await a.textContent('#pc125Res')),'the monthly figure is shown');
 await a.click('[data-pcmode=service]');await a.waitForSelector('#pc_assets');await a.fill('#pc_assets','0');
 await a.waitForFunction(()=>/أدخل عدد الأصول/.test(document.querySelector('#pc125Res')?.textContent||''),null,{timeout:15000});ok(true,'without an asset count the page asks for it in Arabic');
 await a.fill('#pc_assets','800');const t6=await tot();
 await a.fill('#rqName','محمد التجربة');await a.fill('#rqEmail','abc');await a.fill('#rqPhone','0551112223');await a.click('#rqSend');
 ok(/بريداً إلكترونياً صحيحاً/.test(await a.textContent('#rqMsg')),'a wrong e-mail is caught before sending');
 await a.fill('#rqEmail','Test125@Example.com');await a.fill('#rqCompany','جهة الاختبار');await a.click('#rqSend');await a.waitForSelector('[data-kpi=pc125done]',{timeout:15000});
 const [code,own]=(await a.getAttribute('[data-kpi=pc125done]','data-val')).split(',');
 ok(/^RQ-\d{4}-\d{4}$/.test(code)&&/^CL-\d{4}$/.test(own),'the request gets its number and a fixed owner code ('+code+' / '+own+')');
 const row=q(`select email||'|'||owner_code||'|'||(quote->>'total')||'|'||mode from nv_requests where code='${code}'`).split('|');
 ok(row[0]==='test125@example.com'&&row[1]===own&&Math.abs(+row[2]-t6)<0.01&&row[3]==='service','the server stored it with its own price (= the price shown, '+row[2]+')');
 ok(calls.includes('fn:solvix-mail:request'),'the welcome mail is asked from solvix-mail (kind request)');
 const link=await a.textContent('[data-pc125link]');ok(/#req\/[0-9a-f]{64}$/.test(link),'a private link is shown with a copy button');
 await a.evaluate(()=>{PC125.sent=null;document.querySelector('#pc125Req').innerHTML='';pc125ReqForm()});
 await a.fill('#rqName','محمد');await a.fill('#rqEmail','test125@example.com');await a.fill('#rqPhone','966551112223');await a.click('#rqSend');await a.waitForSelector('[data-kpi=pc125done]');
 const [code2,own2]=(await a.getAttribute('[data-kpi=pc125done]','data-val')).split(',');ok(code2!==code&&own2===own,'the same e-mail keeps the owner code ('+own2+')');
 await a.goto(link);await a.waitForSelector('[data-kpi=rq126]',{timeout:15000});
 ok((await a.getAttribute('[data-kpi=rq126]','data-val'))===`${code},${own},new,0/1`,'the private link opens the request with its codes and status');
 ok(q(`select (seen_at is not null)::text from nv_requests where code='${code}'`)==='true','opening the link is recorded');
 await a.goto(U+'#req/'+'0'.repeat(64));await a.waitForFunction(()=>/الرابط غير صحيح/.test(document.querySelector('#rq125')?.textContent||''),null,{timeout:15000});ok(true,'a wrong link is refused');
 await a.setViewportSize({width:390,height:844});await a.goto(U+'#home/price');await a.waitForSelector('[data-pcmode]');await a.waitForTimeout(600);
 ok(await a.evaluate(()=>document.documentElement.scrollWidth<=392),'the calculator fits a phone (no sideways scroll)');
 await a.setViewportSize({width:1366,height:950});
 await a.goto(U+'#login');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('a[href="#admin/requests"]',{timeout:20000});ok(true,'«طلبات الأسعار» is in the sales group for the platform owner');
 await a.click('a[href="#admin/requests"]');await a.waitForSelector('[data-kpi=rq125a]');
 ok((await a.getAttribute('[data-kpi=rq125a]','data-val'))==='2,2,0','both requests are listed as new');
 const id=q(`select id from nv_requests where code='${code}'`);await a.selectOption(`[data-rqst="${id}"]`,'contacted');await a.waitForFunction(()=>(document.querySelector('[data-kpi=rq125a]')?.dataset.val||'')==='2,1,0',null,{timeout:15000});
 ok(q(`select status from nv_requests where code='${code}'`)==='contacted','changing the status is stored on the server');
 await a.fill('#rq125q',code2);await a.waitForTimeout(600);ok((await a.$$('[data-rqrow]')).length===1,'search narrows the list');
 const [dl]=await Promise.all([a.waitForEvent('download'),a.click('#rq125x')]);ok(dl.suggestedFilename()==='price-requests.xlsx','Excel export');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close();pg('postgres',`drop database if exists ${DB}`)})().catch(e=>{console.error(e);process.exit(1)});
