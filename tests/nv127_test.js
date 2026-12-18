// NV127: save with reminders, the formal quotation, the order (direct payment or contract) and the payment, on the request page.
// The request / quotation / contract / invoice RPCs run on a REAL local PostgreSQL (database f127ui = template s122 + migrations 088–092,
// made fresh each run), visitors as the anon role, the platform owner as authenticated. Everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV127_DB||'f127ui',TPL=process.env.NV127_TPL||'s122',OWN='00000000-0000-0000-0000-0000000127b1';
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
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:950}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 const open=async t=>{await a.goto(U+'#req/'+t);await a.reload();await a.waitForSelector('#rq127 h3',{timeout:20000});await a.waitForTimeout(300)};
 await open(R.token);
 ok(!!(await a.$('#q127Issue'))&&await a.isEnabled('#q127Issue')&&!(await a.$('[data-q127q]')),'the files are complete: «إصدار عرض السعر الرسمي» is enabled, no quotation yet');
 ok(await a.$eval('#q127R',e=>e.checked),'reminders are on by default');
 await a.uncheck('#q127R');await a.click('#q127Save');await a.waitForFunction(()=>/أوقفنا التذكير/.test(document.querySelector('#q127SM')?.textContent||''),null,{timeout:10000});
 ok(q(`select remind::text||'|'||(saved_at is not null)::text from nv_requests where code='${R.code}'`)==='false|true','saving with the box unticked stops the reminders');
 await a.fill('#pc_assets','2500');await a.waitForTimeout(300);
 ok(/احفظ تعديلاتك أولاً/.test(await a.textContent('#rq127'))&&!(await a.isEnabled('#q127Issue')),'unsaved changes: the quotation waits for «حفظ»');
 await a.fill('#pc_assets','2000');await a.waitForTimeout(300);
 await a.click('#q127Issue');await a.waitForSelector('[data-q127q]',{timeout:15000});
 const QN=await a.getAttribute('[data-q127q]','data-q127q');
 ok(/^QT-\d{4}-0001$/.test(QN)&&(await a.getAttribute('[data-q127q]','data-st'))==='issued','a quotation '+QN+' is issued and shown as valid');
 ok(!!(await a.$('#q127F'))&&await a.$eval('[name=q127m][value=direct]',e=>e.disabled)&&await a.$eval('[name=q127m][value=contract]',e=>e.checked),'the order form opens; without the seller tax data only the contract is offered');
 const [pop]=await Promise.all([a.waitForEvent('popup'),a.click(`[data-q127p="${QN}"]`)]);await pop.waitForSelector('[data-qt127]',{timeout:15000});
 const ptx=await pop.textContent('[data-qt127]');const qt=+q(`select quote->>'total' from nv_quotes where no='${QN}'`);
 ok(ptx.includes(QN)&&ptx.includes(R.code)&&ptx.includes(R.owner_code)&&ptx.includes('جهة أحمد')&&ptx.includes('عرض سعر')&&ptx.includes(q(`select hash from nv_quotes where no='${QN}'`)),'the printable quotation has its number, the request and owner codes, the buyer and the fingerprint');
 ok(ptx.replace(/[٬,]/g,'').includes(qt.toFixed(2).replace(/\.00$/,''))||ptx.includes(qt.toLocaleString('en-US',{minimumFractionDigits:2})),'and the quotation total '+qt);
 ok(!!(await pop.$('[data-qr127] svg')),'with a QR code');await pop.close();
 // direct payment
 q(`update nv_billing set seller_ar='مزوّد Solvix',vat_no='300000000000003',due_days=7 where id=1`);await open(R.token);
 await a.check('[name=q127m][value=direct]');await a.waitForTimeout(200);
 ok(/الدفع المباشر بموجبه/.test(await a.textContent('#q127F')),'choosing direct payment changes the acceptance text');
 await a.fill('#q127L','شركة أحمد المحدودة');await a.fill('#q127V','311111111111113');await a.click('#q127Go');
 ok(/أكّد قراءة/.test(await a.textContent('#q127QM')),'the acceptance box is required');
 await a.check('#q127K');await a.click('#q127Go');await a.waitForFunction(()=>location.hash.startsWith('#invoice/'),null,{timeout:15000});
 const itok=(await a.evaluate(()=>location.hash)).slice(9);
 ok(q(`select i.no ~ '^INV-' and i.total=(select (quote->>'total')::numeric from nv_quotes where no='${QN}') and i.buyer->>'name'='شركة أحمد المحدودة' and not i.simplified from nv_invoices i where token='${itok}'`)==='t','the page goes to the tax invoice of the quotation total, issued to the legal name with his VAT number');
 await open(R.token);
 ok((await a.getAttribute('[data-q127o]','data-q127o'))==='direct'&&!!(await a.$('[data-q127i]'))&&!(await a.$('[data-q127u]'))&&!(await a.$('#q127Issue')),'back on the request page: «ادفع الفاتورة», no going back once invoiced');
 ok(await a.$eval('#rqPName',e=>e.disabled),'an ordered request is read only');
 q(`select nv_inv_gateway_paid((select id from nv_invoices where token='${itok}'),'pay1',(select total from nv_invoices where token='${itok}'),'mada')`);
 await open(R.token);ok(!!(await a.$('[data-q127paid]'))&&/تم الدفع/.test(await a.textContent('[data-q127paid]')),'after payment the page says it is paid');
 // contract
 await open(R2.token);await a.click('#q127Issue');await a.waitForSelector('#q127F',{timeout:15000});
 await a.check('#q127K');await a.click('#q127Go');await a.waitForFunction(()=>location.hash.startsWith('#contract/'),null,{timeout:15000});
 await a.waitForSelector('.ct76 h1',{timeout:15000});
 ok(/جهة سارة/.test(await a.textContent('.ct76'))&&!!(await a.$('#ct76Form')),'contract: the page goes to the contract with the customer name, ready to accept');
 await open(R2.token);
 ok(!!(await a.$('[data-q127c]'))&&!!(await a.$('[data-q127u]')),'back on the request: «افتح العقد واقبله» and «العودة لتعديل الطلب»');
 await a.click('[data-q127u]');await a.waitForSelector('#q127Issue',{timeout:15000});
 ok(q(`select status from nv_requests where code='${R2.code}'`)==='quoted'&&q(`select status from nv_contracts where request_id=(select id from nv_requests where code='${R2.code}')`)==='void','going back cancels the contract and the request is editable again');
 // the team page
 await a.goto(U+'#login');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/requests');await a.waitForSelector('[data-rq127]',{timeout:20000});
 const tm=await a.textContent('#rq125T');ok(tm.includes(QN)&&/مدفوعة/.test(tm)&&/التذكير متوقف/.test(tm),'the team list shows the quotation, the paid invoice and the stopped reminders');
 ok(await a.$eval(`#rq125T tr[data-rqrow] [data-rq127="paid"]`,e=>!!e).catch(()=>false),'the paid request is marked');
 ok(!(await a.$$eval('#rq125T select[data-rqst]:not([disabled]) option[value=paid]',x=>x.length)),'the team cannot set «paid» by hand');
 await a.setViewportSize({width:390,height:844});await open(R2.token);await a.waitForTimeout(400);ok(await a.evaluate(()=>document.documentElement.scrollWidth<=392),'the request page with the quotation step fits a phone');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close();pg('postgres',`drop database if exists ${DB}`)})().catch(e=>{console.error(e);process.exit(1)});
