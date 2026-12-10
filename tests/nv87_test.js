// NV87: reconciliation rules in the browser — a locked room stays «لم تُفحص», a QR / serial conflict goes to review. The inventory / reconciliation RPCs run on a REAL local PostgreSQL
// (database r66ui built from solvix_setup.sql + tests/nv66_ui_fixture.sql) as the signed-in user; everything else uses the mock.
// Run: create the database first (see the release checks), server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const DB=process.env.NV87_DB||'r87ui';const PG=['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-tAq','-v','ON_ERROR_STOP=1'];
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
 await p.goto(U+'#admin/inventory44');await p.waitForSelector('#l44-new-recon');await p.click('#l44-new-recon');await p.waitForSelector('dialog [name=recon]');
 await p.fill('dialog [name=name]','مطابقة 87');await p.fill('dialog [name=due_date]','2026-12-31');await p.selectOption('dialog [name=building_id]','s66');await p.selectOption('dialog [name=owner_id]','fe66');await p.selectOption('dialog [name=category_id]','k66');
 await p.click('dialog button[type=submit]');await p.waitForSelector('[data-recon="1"] [data-l44-start]');await p.click('[data-recon="1"] [data-l44-start]');await p.waitForSelector('[data-kpi=recon]');
 const reg0=q(`select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c`);
 // 1) QR of unit 1, serial of unit 2 → review, nothing seen
 ok(!!(await p.$('#r87-serial')),'the field form has the nameplate serial (optional)');
 await p.fill('#l44-scan-form [name=floor]','الأرضي');await p.fill('#l44-scan-form [name=room_number]','1');await p.fill('#r66-code',no(1));await p.fill('#r87-serial','SN-2');await p.click('#l44-scan-form button[type=submit]');await waitK(4,1);
 ok(/تعارض/.test(await p.textContent('#l44-feedback'))&&(await kpi())[0]===0,'QR of one unit with the serial of another: «يحتاج مراجعة», nothing marked as seen');
 ok(await p.$eval('#r87-serial',x=>x.value==='')&&q(`select count(*) from nv_inventory_observations o join nv_inventory_cycles c on c.id=o.cycle_id where c.name='مطابقة 87'`)==='0','the serial box is cleared and no observation was written');
 await p.click('[data-r66f=review]');const why=await p.textContent('#r66-rows');ok(/يخص أصلاً آخر/.test(why)&&/لا نقل ولا ربط تلقائي/.test(why),'the review row explains the conflict');await p.click('[data-r66f=review]');
 // the same unit with its own serial is a normal reading
 await p.fill('#r66-code',no(2));await p.fill('#r87-serial','SN-2');await p.click('#l44-scan-form button[type=submit]');await waitK(0,1);ok(true,'QR and serial of the same unit: «مطابق»');
 // 2) lock room «الأول / 2»: its 5 assets stay «لم تُفحص», with the reason
 await p.selectOption('[data-r87room="الأول|2"]','locked');await p.waitForSelector('dialog [name=why]');
 await p.selectOption('dialog [name=why]','other');await p.fill('dialog [name=note]','مستودع مقفل لدى الحارس');await p.setInputFiles('dialog [name=photo]',B+'/a.png');await p.click('dialog button[type=submit]');
 await p.waitForSelector('[data-r87st=locked]');ok(/مستودع مقفل لدى الحارس/.test(await p.textContent('[data-r87st=locked]')),'the room shows 🔒 with the reason');
 ok(q(`select state||'|'||reason||'|'||(photo like 'rc-%')::text from nv_recon_rooms where room_number='2'`)==='locked|مستودع مقفل لدى الحارس|true','the room is saved locked with its reason and photo');
 ok(/في غرف مقفلة/.test(await p.textContent('.r66-cards')),'the «لم يُفحص» card says how many are in locked rooms');
 // 3) finish room 1 and close the session: room 1's missing units → not found; the locked room's 5 stay «لم تُفحص»
 await p.selectOption('[data-r87room="الأرضي|1"]','done');await waitK(3,3);
 await p.click('#r66-close');await p.waitForFunction(()=>/مغلق|closed/i.test((document.querySelector('.l44-tools h2')||{}).textContent||''),null,{timeout:20000});
 const k=await kpi();ok(k[3]===3&&k[5]===5,'after closing: 3 not found in the entered room, 5 «لم تُفحص» in the locked room (not «لم يُعثر عليه»): '+k.join());
 ok(q(`select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c`)===reg0,'the approved register did not change');
 await p.screenshot({path:B+'/shots/nv87.png',fullPage:true});
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close()})().catch(e=>{console.log('FAIL',e.message);process.exit(1)});
