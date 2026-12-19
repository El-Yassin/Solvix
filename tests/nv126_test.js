// NV126: the client's request page #req/<token>. The request RPCs run on a REAL local PostgreSQL (database f126ui =
// template s122 + migrations 088–091 + the platform owner, made fresh each run), visitors as the anon role, the platform owner as authenticated.
// Everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV126_DB||'f126ui',TPL=process.env.NV126_TPL||'s122',OWN='00000000-0000-0000-0000-0000000126b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
const runF=f=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
for(const f of ['088_pricing.sql','089_protected_templates.sql','090_price_requests.sql','091_request_page.sql','092_request_quote_pay.sql','093_request_provision.sql','094_pricing_open.sql','095_trial_pool.sql','096_trial_upgrade.sql','097_asset_pricing.sql','098_after_sales.sql'])execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg(DB,`insert into auth.users(id,email) values ('${OWN}','sys@x.com') on conflict do nothing; insert into nv_staff(user_id,email,name,role) values ('${OWN}','sys@x.com','مالك المنصة','sysadmin') on conflict do nothing; update nv_staff set platform=true where user_id='${OWN}';`);
const q=sql=>pg(DB,sql);const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
const ANON=/^nv_(price_public|price_quote|request_new|request_view|request_page|request_update|request_upload|request_file_del)$/;
function pgRpc(fn,args){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  const pre=ANON.test(fn)?'set role anon;':`set role authenticated; select set_config('request.jwt.claim.sub','${OWN}',false) is null;`;
  try{const out=q(`${pre} select to_jsonb(${call});`).split('\n').pop();return {data:JSON.parse(out),error:null}}
  catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&/^nv_(price_public|price_quote|request_new|request_view|request_page|request_update|request_upload|request_file_del|requests_list|request_set|request_file_get)$/.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args))}return handle(j)};
const sv=i=>+q(`select nv_price_calc(nv_price_cur(),'${JSON.stringify(i).replace(/'/g,"''")}')->>'total'`);
const R=JSON.parse(q(`set role anon; select nv_request_new('{"name":"أحمد","email":"a126@x.com","phone":"0551234567","input":{"mode":"service","kind":"validation","levels":4,"assets":500,"buildings":{"وسط":3}}}')`).split('\n').pop());
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:950},acceptDownloads:true});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 const SPD=fs.mkdtempSync(require('os').tmpdir()+'/nv126_');
 const kpi=async()=>(await a.getAttribute('[data-kpi=rq126]','data-val'));
 const tot=async()=>{await a.waitForTimeout(450);await a.waitForFunction(()=>(document.querySelector('#pc125Res [data-kpi=pc125]')||document.querySelector('[data-pc125err]'))&&document.querySelector('#pc125Res').style.opacity!=='0.55',null,{timeout:15000});await a.waitForTimeout(150);return await a.$eval('#pc125Res [data-kpi=pc125]',e=>+e.dataset.val).catch(()=>null)};
 await a.goto(U+'#req/'+R.token);await a.waitForSelector('[data-kpi=rq126]',{timeout:20000});
 ok((await kpi())===`${R.code},${R.owner_code},new,0/2`,'the request page opens with its codes, status and 0 of 2 required files');
 ok((await a.$$eval('[data-tp126]',x=>x.map(e=>e.dataset.tp126).join()))==='buildings,assets','a validation project needs the buildings file and the asset register');
 ok(await a.$eval('[data-pckind=validation]',e=>e.classList.contains('on'))&&(await a.$eval('#pc_bcount',e=>e.value))==='3','the calculator steps open with the request data');
 await a.fill('#rqPName','مدارس الشمال');await a.fill('#pc_assets','2500');ok(await a.isEnabled('#rq126Save'),'a change enables «حفظ التعديلات»');
 const t1=await tot();await a.click('#rq126Save');await a.waitForFunction(()=>document.querySelector('#rq126Save')?.disabled&&/محفوظة/.test(document.querySelector('#rq126Msg')?.textContent||''),null,{timeout:15000});
 ok(q(`select (project->>'name')||'|'||(input->>'assets')||'|'||(quote->>'total') from nv_requests where code='${R.code}'`)===`مدارس الشمال|2500|${t1.toFixed(2)}`,'saving stores the project data and the server price (= the live price '+t1+')');
 const [dl]=await Promise.all([a.waitForEvent('download'),a.click('[data-dl126=buildings]')]);const FB=SPD+'/b.xlsx';await dl.saveAs(FB);
 ok(dl.suggestedFilename()===`solvix-buildings-v1-${R.code}.xlsx`,'the template is downloaded for this request ('+dl.suggestedFilename()+')');
 const fill=async(src,name,fn)=>{const b64=fs.readFileSync(src).toString('base64');const out=await a.evaluate(async([b64,f])=>{await needExcelJS();const wb=new ExcelJS.Workbook();await wb.xlsx.load(Uint8Array.from(atob(b64),c=>c.charCodeAt(0)));(0,eval)('('+f+')')(wb);
   const u=new Uint8Array(await wb.xlsx.writeBuffer());let s='';for(const x of u)s+=String.fromCharCode(x);return btoa(s)},[b64,fn.toString()]);const p=SPD+'/'+name;fs.writeFileSync(p,Buffer.from(out,'base64'));return p};
 const up=async(tpl,file)=>{const [fc]=await Promise.all([a.waitForEvent('filechooser'),a.click(`[data-up126=${tpl}]`)]);await fc.setFiles(file);
   await a.waitForFunction(t=>{const c=document.querySelector(`[data-tp126=${t}]`);return c&&!document.querySelector('[data-up126w]')&&c.dataset.st!=='none'},tpl,{timeout:20000});await a.waitForTimeout(300);return a.getAttribute(`[data-tp126=${tpl}]`,'data-st')};
 const b1=await fill(FB,'b1.xlsx',wb=>{const ws=wb.getWorksheet('المباني');[['B1','مدرسة 1','','بريدة','','','كبير','نعم'],['B2','مدرسة 2','','بريدة','','','وسط','لا'],['B3','مدرسة 3','','عنيزة','','','صغير','']].forEach((r,i)=>ws.getRow(i+2).values=r)});
 ok((await up('buildings',b1))==='ok'&&/3 سطراً/.test(await a.textContent('[data-tp126=buildings]')),'a good buildings file is accepted');
 ok(!!(await a.$('[data-lock126=b]'))&&/لا يؤثر في السعر/.test(await a.textContent('[data-lock126=b]')),'the building count now comes from the file and is marked as not affecting the price (NV139)');
 const t2=await tot();const e2=sv(await a.evaluate(()=>window.pc125In?pc125In():PC125.i));
 ok(Math.abs(t2-e2)<0.01&&Math.abs(+q(`select quote->>'total' from nv_requests where code='${R.code}'`)-e2)<0.01,'the shown and the stored price are the server price of the file counts ('+t2+')');
 const [dl2]=await Promise.all([a.waitForEvent('download'),a.click('[data-dl126=assets]')]);const FA=SPD+'/a.xlsx';await dl2.saveAs(FA);
 const a1=await fill(FA,'a1.xlsx',wb=>{const ws=wb.getWorksheet('سجل الأصول');ws.getRow(2).values=['B1','1','101','','تكييف','مكيف','','T1','','','','',2];ws.getRow(3).values=['B9','1','102','','تكييف','مكيف','','T2','','','','',1]});
 ok((await up('assets',a1))==='bad'&&/المبنى غير موجود في ملف المباني/.test(await a.textContent('[data-tp126=assets]'))&&(await a.$$('[data-err126]')).length===1,'an asset in a building not in the buildings file is shown with its row');
 const a2=await fill(FA,'a2.xlsx',wb=>{const ws=wb.getWorksheet('سجل الأصول');ws.getRow(2).values=['B1','1','101','','تكييف','مكيف','','T1','','','','',2];ws.getRow(3).values=['B3','1','102','','تكييف','مكيف','','T2','','','','',1]});
 ok((await up('assets',a2))==='ok'&&await a.$eval('#pc_assets',e=>e.disabled&&e.value==='3'),'a good asset register sets the asset count (sum of quantities = 3)');
 ok((await kpi()).endsWith(',2/2')&&!!(await a.$('[data-ready126]')),'both required files are good: the request is ready');
 ok(q(`select (ready_at is not null)::text from nv_requests where code='${R.code}'`)==='true','the server records when the request became ready');
 const bx=await fill(FB,'bx.xlsx',wb=>{wb.getWorksheet('المباني').getCell('B1').value='الاسم'});
 ok((await up('buildings',bx))==='bad'&&/تم تعديل شكل القالب/.test(await a.textContent('[data-tp126=buildings]')),'a modified template is refused');
 ok(!(await a.$('[data-lock126=b]'))&&(await kpi()).endsWith(',1/2')&&!(await a.$('[data-ready126]')),'without a good buildings file the typed building counts return and the request is no longer ready');
 await up('buildings',b1);await a.waitForFunction(()=>/,2\/2$/.test(document.querySelector('[data-kpi=rq126]')?.dataset.val||''),null,{timeout:15000});ok(true,'uploading the buildings file again re-checks the stored asset register: ready again');
 await a.click('[data-rm126=assets]');await a.waitForFunction(()=>document.querySelector('[data-tp126=assets]')?.dataset.st==='none',null,{timeout:15000});
 ok(await a.$eval('#pc_assets',e=>!e.disabled&&e.value==='2500'),'deleting the asset register brings back the typed asset count');
 await a.setViewportSize({width:390,height:844});await a.waitForTimeout(500);ok(await a.evaluate(()=>document.documentElement.scrollWidth<=392),'the request page fits a phone');
 ok((await a.$$('.lp58 > .mbar125')).length===1,'one price bar on the phone after re-renders');
 await a.setViewportSize({width:1366,height:950});
 await a.goto(U+'#login');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/requests');await a.waitForSelector('[data-rq126f]',{timeout:20000});
 ok(/مدارس الشمال/.test(await a.textContent('#rq125T'))&&!!(await a.$('[data-rq126x$="|buildings"]')),'the team list shows the project name and the files');
 const [dl3]=await Promise.all([a.waitForEvent('download'),a.click('[data-rq126x$="|buildings"]')]);ok(dl3.suggestedFilename()===`${R.code}-buildings.xlsx`,'the team downloads the stored buildings file');
 q(`update nv_requests set status='won' where code='${R.code}'`);await a.goto(U+'#req/'+R.token);await a.waitForSelector('[data-kpi=rq126]');
 ok(!(await a.$('#rq126Save'))&&!(await a.$('[data-up126]'))&&await a.$eval('[data-pcmode=rent]',e=>e.disabled),'a closed request is shown read only');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close();pg('postgres',`drop database if exists ${DB}`)})().catch(e=>{console.error(e);process.exit(1)});
