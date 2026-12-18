// NV129: UX fixes after the customer-interface review — request-page steps bar, save bar only when needed, quotation readiness text, calculator order on phones,
// readable dates, install banner once per visit, «حصر» wording, technical database messages only for the system Admin. Real local PostgreSQL (f129ui) like nv127_test.
// The request / quotation / contract / invoice RPCs run on a REAL local PostgreSQL (database f127ui = template s122 + migrations 088–092,
// made fresh each run), visitors as the anon role, the platform owner as authenticated. Everything else uses the mock. Server on port 8766.
const {chromium,devices}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV129_DB||'f129ui',TPL=process.env.NV129_TPL||'s122',OWN='00000000-0000-0000-0000-0000000127b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
const runF=f=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
for(const f of ['088_pricing.sql','089_protected_templates.sql','090_price_requests.sql','091_request_page.sql','092_request_quote_pay.sql'])runF(f);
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
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mkc=async o=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,...o});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 const html=fs.readFileSync(B+'/../index.html','utf8');
 // ---- the request page on a phone
 const a=await mkc({viewport:{width:390,height:844},isMobile:true,hasTouch:true});
 await a.goto(U+'#req/'+R.token);await a.reload();await a.waitForSelector('#rq127 h3',{timeout:20000});await a.waitForSelector('[data-st129]',{timeout:8000});
 const st=await a.$$eval('[data-s129]',l=>l.map(x=>x.dataset.s129+':'+x.className));
 ok(st.join(',')==='data:done,files:done,quote:now,pay:,space:','the steps bar: data and files done, quotation is next ('+st.join(',')+')');
 ok(/أصدر عرض السعر الرسمي/.test(await a.textContent('[data-nx129]')),'«الخطوة التالية» names the next action');
 ok(/من الخطوة 7/.test(await a.textContent('[data-ready126]'))&&!/سنراجعها/.test(await a.textContent('[data-ready126]')),'files complete: the page sends the client to step 7, not «we will review and send»');
 ok(!(await a.isVisible('#rq126Bar')),'nothing changed: no save bar');
 await a.fill('#pc_assets','2500');await a.waitForTimeout(300);
 ok(await a.isVisible('#rq126Bar')&&/غير محفوظة/.test(await a.textContent('#rq126Msg')),'after an edit the save bar appears');
 await a.click('#rq126Save');await a.waitForFunction(()=>!document.querySelector('#rq126Bar.on'),null,{timeout:10000});ok(true,'after saving it hides again');
 ok(/حفظ إعداد التذكير/.test(await a.textContent('#q127Save')),'the step-7 button says what it saves');
 const y=await a.evaluate(()=>[document.querySelector('#pc125Box').getBoundingClientRect().top,document.querySelector('#rq127').getBoundingClientRect().top]);
 ok(y[0]<y[1],'on a phone the price comes before the files / quotation part');
 await a.fill('#rqPStart','2027-01-15');await a.waitForTimeout(250);
 const dh=await a.$eval('#rqPStart',x=>x.nextElementSibling&&x.nextElementSibling.classList.contains('d129')?x.nextElementSibling.textContent:'');
 ok(/يناير/.test(dh),'a readable Arabic date under the date box: '+dh);
 await a.click('[data-s129="files"] a');await a.waitForFunction(()=>Math.abs(document.querySelector('#rq126T').getBoundingClientRect().top)<120,null,{timeout:4000}).catch(()=>{});
 ok(Math.abs(await a.$eval('#rq126T',e=>e.getBoundingClientRect().top))<120,'a step of the bar scrolls to its part');
 // ---- the calculator on a phone
 await a.goto(U+'#home/price');await a.reload();await a.waitForSelector('#pc_reports',{timeout:20000});await a.waitForTimeout(500);
 const c=await a.evaluate(()=>[document.querySelector('#pc125Box').getBoundingClientRect().top,document.querySelector('#pc125Req').getBoundingClientRect().top,document.querySelector('#pc_reports').getBoundingClientRect().width]);
 ok(c[0]<c[1],'calculator: the price breakdown comes before the request form');const rw=await a.$eval('#pc_reports',x=>(x.closest('.row130')||x.parentElement).clientWidth);ok(c[2]>=rw*0.8,'the reports list uses a full row ('+Math.round(c[2])+' of '+rw+' px)');
 await a.close();
 // ---- the install banner: first page of a visit only
 {const p=await mkc({...devices['iPhone 13']});await p.goto(U+'#login');await p.waitForSelector('#nv85Bar',{timeout:15000});ok(true,'iPhone: the install banner on the first page');
  await p.goto(U+'#forgot');await p.waitForTimeout(400);await p.goto(U+'#login');await p.waitForTimeout(2200);ok(!(await p.$('#nv85Bar')),'…and not again on the next pages of the visit');
  await p.goto(U+'#req/'+R.token);await p.reload();await p.waitForTimeout(2500);ok(!(await p.$('#nv85Bar')),'never on the request page');await p.close()}
 // ---- texts
 ok(!/مبانيّ ومتابعة الجرد|لم تبدأ جرد|الأصول المجرودة|لا جرد في|سجل جرد/.test(html)&&html.includes("tx('حصر','Collect')"),'first-time collection says «حصر», not «جرد»');
 ok(html.includes('دورات الجرد'),'the periodic cycles keep «الجرد»');
 ok(/isSys\(\)\?'قاعدة البيانات تحتاج ترقية المشاريع/.test(html)&&html.includes('ميزة المشاريع غير مفعّلة بعد'),'database file names only for the system Admin; others get a plain message');
 {let bad=[];for(const m of html.matchAll(/<script(?![^>]*\b(?:src|type)=)[^>]*>([\s\S]*?)<\/script>/g)){try{new Function(m[1])}catch(e){bad.push(e.message)}}ok(!bad.length,'every inline script compiles '+bad.join(' | '))}
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close();process.exit()})();
