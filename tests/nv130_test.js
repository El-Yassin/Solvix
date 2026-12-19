// NV130: the price calculator in the open-pricing style (unit prices, per-user features, add-on groups, services, hosting and term,
// quote panel, PDF, sales) and the floating «تواصل معنا» tab. Real local PostgreSQL (f130ui = s122 + 088–094), visitors as anon.
// The request / quotation / contract / invoice RPCs run on a REAL local PostgreSQL (database f127ui = template s122 + migrations 088–092,
// made fresh each run), visitors as the anon role, the platform owner as authenticated. Everything else uses the mock. Server on port 8766.
const {chromium,devices}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV130_DB||'f130ui',TPL=process.env.NV130_TPL||'s122',OWN='00000000-0000-0000-0000-0000000127b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
const runF=f=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
for(const f of ['088_pricing.sql','089_protected_templates.sql','090_price_requests.sql','091_request_page.sql','092_request_quote_pay.sql','093_request_provision.sql','094_pricing_open.sql','095_trial_pool.sql','096_trial_upgrade.sql','097_asset_pricing.sql','098_after_sales.sql'])execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg(DB,`insert into auth.users(id,email) values ('${OWN}','sys@x.com') on conflict do nothing; insert into nv_staff(user_id,email,name,role) values ('${OWN}','sys@x.com','مالك المنصة','sysadmin') on conflict do nothing; update nv_staff set platform=true where user_id='${OWN}'; update nv_billing set seller_ar='',vat_no='' where id=1;`);
const q=sql=>pg(DB,sql);const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
const ANON=/^nv_(price_public|price_quote|request_new|request_view|request_page|request_update|request_upload|request_file_del|request_deal|request_save|request_quote|request_quote_get|request_order|request_unorder|contract_view|inv_view)$/;
const ALL=/^nv_(price_public|price_quote|request_new|request_view|request_page|request_update|request_upload|request_file_del|request_deal|request_save|request_quote|request_quote_get|request_order|request_unorder|contract_view|inv_view|requests_list|request_set|request_file_get)$/;
function pgRpc(fn,args){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  const pre=ANON.test(fn)?'set role anon;':`set role authenticated; select set_config('request.jwt.claim.sub','${OWN}',false) is null;`;
  try{const out=q(`${pre} select to_jsonb(${call});`).split('\n').pop();return {data:JSON.parse(out),error:null}}
  catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&ALL.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args))}return handle(j)};
// two rental requests with their good buildings file (made on the server, as the page would)
const mk=(name,mail,phone)=>{const R=JSON.parse(q(`set role anon; select nv_request_new('{"name":"${name}","company":"جهة ${name}","email":"${mail}","phone":"${phone}","input":{"mode":"rent","assets":2000,"months":12,"users":3}}')`).split('\n').pop());
  q(`select nv_request_upload('${R.token}','buildings',(select jsonb_build_object('meta',jsonb_build_object('id',d->>'id','ver',(d->>'ver')::int,'fp',d->>'fp','req','${R.code}'),'sheet',d->>'sheet',
    'headers',(select jsonb_agg(c->'h' order by n) from jsonb_array_elements(d->'cols') with ordinality x(c,n)),'rows','[["B1","مدرسة 1","","بريدة","","","كبير","نعم"]]'::jsonb,'file','b.xlsx') from (select nv_xtpl_def('buildings') d) x))`);return R};
const R=mk('أحمد','a127@x.com','0551234567'),R2=mk('سارة','s127@x.com','0561234567');
const OUT=process.env.NV130_SHOTS||'';
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mkc=async o=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,...o});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));return p};
 const shot=async(p,n)=>{if(OUT)await p.screenshot({path:OUT+'/'+n+'.png',fullPage:true})};
 const srv=i=>pgRpc('nv_price_quote',{i}).data;
 const a=await mkc({viewport:{width:1366,height:950}});
 await a.goto(U+'#home/price');await a.reload();await a.waitForSelector('[data-pcmode=rent]',{timeout:20000});
 await a.click('[data-pcmode=rent]');await a.waitForSelector('#pc_users');await a.waitForSelector('[data-kpi=pc130m]',{timeout:10000});
 const txt=await a.textContent('#pc125Steps');
 ok(/40 ر\.س\s*\/مستخدم\/شهر/.test(txt)&&/200 ر\.س\s*\/شهر/.test(txt)&&/560 ر\.س\s*\/جلسة/.test(txt),'every unit price is shown in riyals (per user, per month, per session)');
 ok((await a.$$eval('.grp130 h4',l=>l.map(x=>x.textContent))).length>=3,'add-ons are grouped in boxes');
 ok(!!(await a.$('[data-host=onprem]'))&&!!(await a.$('[data-term="24"]'))&&!!(await a.$('[data-bill=year]')),'hosting cards, term and billing pills');
 await a.$eval('[data-sl130]',s=>{s.value='5';s.dispatchEvent(new Event('input',{bubbles:true}))});await a.waitForTimeout(150);
 ok(await a.inputValue('#pc_assets')==='1000'&&/1,000 أصل/.test(await a.textContent('[data-ln130=assets]')),'the slider sets the asset count and the register line follows');
 ok(await a.$eval('[data-pmu=ai]',x=>x.disabled),'a per-user feature not chosen: its stepper is off');
 await a.check('[data-pcm=ai]');await a.click('[data-pmu=ai] ~ [data-sp="1"]').catch(()=>{});
 const aiRow=await a.$('[data-pmu=ai]');await aiRow.fill('3');await aiRow.dispatchEvent('input');
 await a.check('[data-pcm=map]');await a.click('#pc_training ~ [data-sp="1"]');await a.click('#pc_training ~ [data-sp="1"]');
 await a.waitForFunction(()=>/3 مستخدم/.test(document.querySelector('#pc125Res tr[data-k="mod:ai"]')?.textContent||'')&&!!document.querySelector('#pc125Res tr[data-k=training]'),null,{timeout:8000}).catch(()=>{});
 let I=await a.evaluate(()=>JSON.parse(JSON.stringify(PC125.i)));let S=srv(I);
 ok(S&&+(await a.getAttribute('[data-kpi=pc130m]','data-val'))===+S.monthly,'the big monthly price is the server\'s ('+S.monthly+' ر.س)');
 const lines=await a.$$eval('#pc125Res tr[data-k]',l=>l.map(x=>x.dataset.k+'='+x.textContent));
 ok(lines.some(x=>/^mod:ai=.*3 مستخدم.*120/.test(x))&&lines.some(x=>/^mod:map=.*100/.test(x)),'per-user feature 3 users × 40 and the fixed add-on per month');
 ok(lines.some(x=>/^setup=/.test(x))&&lines.some(x=>/^training=.*1,120/.test(x)),'one-time: setup and 2 training sessions');
 ok(/الاشتراك/.test(await a.textContent('#pc125Res'))&&/لمرة واحدة/.test(await a.textContent('#pc125Res')),'the panel separates the subscription from the one-time costs');
 await a.click('[data-term="24"]');await a.waitForTimeout(900);
 ok(await a.inputValue('#pc_months')==='24'&&!!(await a.$('#pc125Res tr[data-k=rise]')),'two years: the yearly rise line appears');
 await a.click('[data-host=onprem]');await a.waitForTimeout(900);ok(!!(await a.$('#pc125Res tr[data-k=onprem]')),'on your servers: its line');
 await shot(a,'d_rent');
 const [pop]=await Promise.all([a.waitForEvent('popup'),a.click('[data-pdf130]')]);await pop.waitForLoadState();const pt=await pop.textContent('body');
 ok(/عرض سعر استرشادي/.test(pt)&&pt.includes(await a.textContent('[data-ref130]'))&&/ريال سعودي/.test(pt),'«تنزيل العرض (PDF)»: a printable quote with its reference, in riyals');await pop.close();
 await a.click('[data-host=enterprise]');await a.waitForTimeout(900);ok(!!(await a.$('[data-ctc130]')),'enterprise: «السعر يُتفق عليه معكم»');
 await a.click('[data-sales130]');await a.waitForTimeout(1500);ok(await a.$eval('#pc125Req',e=>{const r=e.getBoundingClientRect();return r.top<innerHeight&&r.bottom>0}),'«تحدث مع المبيعات» without WhatsApp opens the request form');
 // service mode
 // NV139: the service is priced per asset; buildings carry no fee
 await a.click('[data-pcmode=service]');await a.waitForSelector('#pc_assets');await a.fill('#pc_assets','500');await a.waitForTimeout(1200);
 I=await a.evaluate(()=>JSON.parse(JSON.stringify(window.pc125In?pc125In():PC125.i)));S=srv(I);
 ok(+I.assets===500&&/بدون رسوم/.test(await a.textContent('#pc125Steps'))&&+(await a.getAttribute('[data-kpi=pc125]','data-val'))===+S.total,'service: priced by assets, buildings without a fee, the server total');
 await shot(a,'d_service');
 // contact tab
 await a.goto(U+'#home');await a.waitForSelector('#ct130',{timeout:5000});await a.click('#ct130');await a.waitForSelector('#ct130p');
 ok(!!(await a.$('#ct130p [data-ct130=price]'))&&!!(await a.$('#ct130p [data-ct130=req]')),'«تواصل معنا»: a panel with the calculator and the request');
 await a.keyboard.press('Escape');ok(!(await a.$('#ct130p')),'Escape closes it');
 await a.goto(U+'#req/'+R.token);await a.reload();await a.waitForSelector('#rq127 h3',{timeout:20000});await a.waitForTimeout(1000);ok(!(await a.$('#ct130')),'no contact tab on the private request page');
 ok(!!(await a.$('[data-kpi=pc130m]')),'the request page uses the new quote panel');
 await a.close();
 // phone
 const m=await mkc({viewport:{width:390,height:844},isMobile:true,hasTouch:true});
 await m.goto(U+'#home/price');await m.reload();await m.waitForSelector('[data-pcmode=rent]',{timeout:20000});await m.click('[data-pcmode=rent]');await m.waitForSelector('[data-kpi=pc130m]',{timeout:10000});await m.waitForTimeout(500);
 const w=await m.evaluate(()=>[document.documentElement.scrollWidth,innerWidth]);ok(w[0]<=w[1]+1,'phone: no sideways scroll ('+w.join('/')+')');
 ok(/شهرياً/.test(await m.textContent('[data-pc125bar]')),'phone: the bottom bar shows the monthly price');
 await shot(m,'m_rent');await m.close();
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close();process.exit()})();
