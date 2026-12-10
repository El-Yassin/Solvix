// NV66: «مطابقة الحصر الميداني مع سجل الأصول» in the browser. The inventory / reconciliation RPCs run on a REAL local PostgreSQL
// (database r66ui built from solvix_setup.sql + tests/nv66_ui_fixture.sql) as the signed-in user; everything else uses the mock.
// Run: create the database first (see the release checks), server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const DB=process.env.NV66_DB||'r66ui';const PG=['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-tAq','-v','ON_ERROR_STOP=1'];
const q=sql=>execFileSync('psql',[...PG,'-c',sql],{encoding:'utf8'}).trim();
const UID={'u-sys':'00000000-0000-0000-0000-0000000066a1'};const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
function pgRpc(fn,args,user){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  const sql=`set role authenticated; select set_config('request.jwt.claim.sub','${UID[user&&user.id]||''}',false) is null; select ${s.r==='void'?call+' is null':'to_jsonb('+call+')'};`;
  try{const out=q(sql).split('\n').pop();return {data:s.r==='void'?null:JSON.parse(out),error:null}}catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&/^nv_(inventory_|recon_)/.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args,s.user))}return handle(j)};
// the client sees the same lists and register as the database
for(const t of ['nv_schools','nv_categories','nv_types','nv_rooms','nv_employees'])M.db[t].push(...JSON.parse(q(`select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.${t} x`)));
const sync=()=>{M.db.nv_collections.length=0;M.db.nv_collections.push(...JSON.parse(q(`select coalesce(jsonb_agg(to_jsonb(x)-'search'),'[]') from public.nv_collections x`)))};sync();
const no=i=>'101'+String(M.db.nv_collections.find(c=>c.id==='c66-'+i).no).padStart(8,'0');
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:900},acceptDownloads:true});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept('محضر إغلاق الجلسة'));
 const kpi=async()=>(await p.getAttribute('[data-kpi=recon]','data-val')).split(',').map(Number);// matched,moved,unregistered,not_found,review,not_checked,exceptions,open
 const waitK=async(i,v)=>p.waitForFunction(([i,v])=>{const e=document.querySelector('[data-kpi=recon]');return e&&+e.dataset.val.split(',')[i]===v},[i,v],{timeout:20000});
 await p.goto(U+'#login');await p.waitForSelector('#pw');await p.fill('#em','sys@x.com');await p.fill('#pw','syspass');await p.click('button[type=submit]');await p.waitForSelector('.app-sidebar');
 // 1) a reconciliation session for building + category
 await p.goto(U+'#admin/inventory44');await p.waitForSelector('#l44-new-recon');await p.click('#l44-new-recon');await p.waitForSelector('dialog [name=recon]');
 ok(await p.$eval('dialog [name=recon]',x=>x.checked),'«جلسة مطابقة جديدة» opens the NV44 plan form with the session option on');
 await p.fill('dialog [name=name]','مطابقة التكييف');await p.fill('dialog [name=due_date]','2026-12-31');await p.selectOption('dialog [name=building_id]','s66');await p.selectOption('dialog [name=owner_id]','fe66');await p.selectOption('dialog [name=category_id]','k66');
 await p.click('dialog button[type=submit]');await p.waitForSelector('[data-recon="1"] [data-l44-start]');
 ok(q(`select recon::text||'|'||category_id from nv_inventory_plans where name='مطابقة التكييف'`)==='true|k66','the plan is saved as a reconciliation session for the air-conditioning category');
 await p.click('[data-recon="1"] [data-l44-start]');await p.waitForSelector('[data-kpi=recon]');
 ok((await kpi()).join()==='0,0,0,0,0,10,0,0','the session opens with a snapshot of 10 assets, all «لم يُفحص»');
 ok(/مشروع الاختبار/.test(await p.textContent('.l44-tools'))&&/التكييف/.test(await p.textContent('.l44-tools')),'header: project, building, category, snapshot');
 // 2) field results: 8 codes in their rooms + 1 asset without a code
 for(let i=1;i<=8;i++){await p.fill('#l44-scan-form [name=floor]',i<=5?'الأرضي':'الأول');await p.fill('#l44-scan-form [name=room_number]',i<=5?'1':'2');await p.fill('#r66-code',no(i));await p.click('#l44-scan-form button[type=submit]');await waitK(0,i)}
 ok((await kpi())[0]===8,'8 codes read → 8 «مطابق»');
 await p.click('#r66-nocode');await p.waitForSelector('dialog [name=serial]');await p.fill('dialog [name=floor]','الأرضي');await p.fill('dialog [name=room_number]','1');
 await p.fill('dialog [name=serial]','NEW-77');await p.selectOption('dialog [name=type_id]','t66');await p.fill('dialog [name=brand]','Carrier');
 await p.setInputFiles('dialog [name=photo]',B+'/a.png');await p.click('dialog button[type=submit]');await waitK(2,1);
 ok((await kpi()).join()==='8,0,1,0,0,2,1,1','before the room is finished: 8 matched, 1 not registered, 2 «لم يُفحص»');
 await p.selectOption('[data-r87room="الأول|2"]','done');await waitK(3,2);
 const k=await kpi();ok(k[0]===8&&k[2]===1&&k[3]===2&&k[6]===3,'acceptance: register 10, field 9 → 8 matched + 1 not registered + 2 not found = 3 exceptions');
 await p.click('[data-r66f=not_found]');ok(await p.$$eval('#r66-rows tr',r=>r.length===2&&r.every(x=>x.dataset.st==='not_found')),'the «لم يُعثر عليه» card filters the table to the 2 assets');
 await p.click('[data-r66f=not_found]');
 // 3) the same QR in another room → review, not merged
 await p.fill('#l44-scan-form [name=room_number]','9');await p.fill('#r66-code',no(1));await p.click('#l44-scan-form button[type=submit]');await waitK(4,1);
 ok(/رمز مكرر/.test(await p.textContent('#l44-feedback'))&&(await kpi())[0]===8,'the same QR in a second room goes to «يحتاج مراجعة» and is not merged');
 await p.fill('#r66-q','NEW-77');ok(await p.$$eval('#r66-rows tr',r=>r.length===1&&r[0].dataset.st==='unregistered'),'search finds the field entry by its serial');await p.fill('#r66-q','');await p.dispatchEvent('#r66-q','input');
 // 4) settlements: a rejection keeps the register, an approval adds the asset (logged)
 const reg0=q(`select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c`);
 await p.click('tr[data-st=not_found] [data-r66settle]');await p.waitForSelector('dialog [name=action]');
 ok(await p.$$eval('dialog [name=action] option',o=>o.map(x=>x.value).filter(Boolean).join())==='confirm_missing,keep_open','«لم يُعثر عليه» offers: confirm not found (no delete) or keep open — never delete');
 await p.selectOption('dialog [name=decision]','rejected');await p.fill('dialog [name=note]','سيُبحث عنه مرة أخرى');await p.click('dialog button[type=submit]');await p.waitForSelector('.r66-set b.no');
 ok(q(`select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c`)===reg0,'a rejected settlement leaves the register as it was');
 await p.click('tr[data-st=unregistered] [data-r66settle]');await p.waitForSelector('dialog [name=action]');
 ok(await p.$eval('dialog [name=action]',s=>s.value)==='add_asset','«غير مسجل» proposes «إضافة الأصل للسجل»');
 await p.fill('dialog [name=note]','مكيف جديد معتمد بعد المعاينة');await p.click('dialog button[type=submit]');await waitK(7,3);
 ok(q(`select count(*) from nv_collections where serial='NEW-77' and submitted_at is not null and no is not null`)==='1','approved: the asset is added to the register with a new number');
 const hist=await p.textContent('.r66-box:last-of-type');ok(/إضافة الأصل للسجل/.test(hist)&&/معتمدة/.test(hist)&&/مرفوضة/.test(hist)&&/System|sys@x\.com/.test(hist),'the settlement log shows who approved / rejected, when and what changed');
 ok(q(`select count(*) from nv_recon_entries where photo like 'rc-%'`)==='1','the field photo is stored with the entry');
 // 5) export: open exceptions + settlements
 const [dl]=await Promise.all([p.waitForEvent('download'),p.click('#r66-export')]);const xb=fs.readFileSync(await dl.path());ok(xb.length>1000&&xb.slice(0,2).toString()==='PK','Excel export (xlsx workbook) of the open exceptions and the settlements');
 // 6) the Excel import of a reference register now has a preview before anything is added
 const n0=M.db.nv_collections.length;await p.goto(U+'#admin/data');await p.waitForSelector('#ic');
 fs.writeFileSync('/tmp/nv66_import.csv','\ufeffEmployee #,Building Identifier,Room Name,Category,Asset Type,Floor,Room Number,Serial Number,Asset Number\n6601,B66,فصل,التكييف,مكيف سبليت,الثاني,5,IMP-1,AC-101\n6601,B66,فصل,التكييف,مكيف سبليت,الثاني,5,IMP-2,AC-102\n');
 const [fc]=await Promise.all([p.waitForEvent('filechooser'),p.click('#ic')]);await fc.setFiles('/tmp/nv66_import.csv');await p.waitForSelector('#imp66');
 ok(/سيُضاف\s*2/.test(await p.textContent('#imp66'))&&await p.$$eval('#imp66 .r66-prev tbody tr',r=>r.length===2),'the import shows a preview of the 2 rows before adding anything');
 await p.click('#imp66-no');await p.waitForTimeout(400);ok(M.db.nv_collections.length===n0,'cancelling the preview adds nothing');
 await p.waitForSelector('#ic');const [fc2]=await Promise.all([p.waitForEvent('filechooser'),p.click('#ic')]);await fc2.setFiles('/tmp/nv66_import.csv');await p.waitForSelector('#imp66');await p.click('#imp66-ok');
 await p.waitForFunction(n=>S.collections.filter(c=>c.serial&&/^IMP-/.test(c.serial)).length===2,n0);ok(true,'approving the preview imports the 2 rows');
 await p.goto(U+'#admin/inventory44');await p.waitForSelector('[data-recon="1"]');await p.screenshot({path:process.env.SHOT_DIR?process.env.SHOT_DIR+'/r66-list.png':'/tmp/r66-list.png'});
 const cy=q(`select id from nv_inventory_cycles where name='مطابقة التكييف'`);await p.goto(U+'#admin/inventory44/'+cy);await p.waitForSelector('[data-kpi=recon]');await p.waitForTimeout(500);
 if(process.env.SHOT_DIR)await p.screenshot({path:process.env.SHOT_DIR+'/r66-session.png',fullPage:true});
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close()})().catch(e=>{console.error(e);process.exit(1)});
