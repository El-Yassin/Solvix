// NV88: the project reference copy in the browser — take a sealed copy of the register, import the customer's Excel register as a copy,
// verify the hash, start a matching session on the copy, and check that a validation session changes nothing in the register.
// The reference / inventory / reconciliation RPCs run on a REAL local PostgreSQL (database r88ui = solvix_setup.sql + tests/nv66_ui_fixture.sql
// + tests/nv88_ui_fixture.sql) as the signed-in user; everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const DB=process.env.NV88_DB||'r88ui';const PG=['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-tAq','-v','ON_ERROR_STOP=1'];
const q=sql=>execFileSync('psql',[...PG,'-c',sql],{encoding:'utf8'}).trim();
const UID={'u-sys':'00000000-0000-0000-0000-0000000066a1'};const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
function pgRpc(fn,args,user){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  const sql=`set role authenticated; select set_config('request.jwt.claim.sub','${UID[user&&user.id]||''}',false) is null; select ${s.r==='void'?call+' is null':'to_jsonb('+call+')'};`;
  try{const out=q(sql).split('\n').pop();return {data:s.r==='void'?null:JSON.parse(out),error:null}}catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&/^nv_(inventory_|recon_|project_ref)/.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args,s.user))}return handle(j)};
for(const t of ['nv_schools','nv_categories','nv_types','nv_rooms','nv_employees','nv_projects','nv_project_buildings']){M.db[t]=M.db[t]||[];M.db[t].push(...JSON.parse(q(`select coalesce(jsonb_agg(to_jsonb(x)),'[]') from public.${t} x`)))}
M.db.nv_collections.length=0;M.db.nv_collections.push(...JSON.parse(q(`select coalesce(jsonb_agg(to_jsonb(x)-'search'),'[]') from public.nv_collections x`)));
const reg=()=>q(`select md5(string_agg(to_jsonb(c)::text,'' order by id)) from nv_collections c`);
fs.writeFileSync('/tmp/nv88_ref.csv','﻿Building Identifier,Floor,Room Number,Category,Asset Type,Serial Number,Asset Number\nB66,الأرضي,1,التكييف,مكيف سبليت,X-1,OWN-1\nB66,الأرضي,1,التكييف,مكيف سبليت,X-2,OWN-2\nB66,الأول,2,التكييف,مكيف سبليت,X-3,OWN-3\n');
fs.writeFileSync('/tmp/nv88_bad.csv','﻿Building Identifier,Floor,Room Number,Asset Number\nNOPE,الأرضي,1,Z-1\nB66,,1,Z-2\n');
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:900},acceptDownloads:true});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||''}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));const alerts=[];
 p.on('dialog',d=>{alerts.push(d.message());if(d.type()==='prompt')return d.accept(/تاريخ/.test(d.message())?'2026-11-30':'لم تعد لازمة');d.accept()});
 const reg0=reg();
 await p.goto(U+'#login');await p.waitForSelector('#pw');await p.fill('#em','sys@x.com');await p.fill('#pw','syspass');await p.click('button[type=submit]');await p.waitForSelector('.app-sidebar');
 await p.goto(U+'#admin/projects');await p.waitForSelector('[data-p88="p88u"]');
 ok(!(await p.$('[data-p74card] [data-p88]:not([data-p88="p88u"])')),'only validation / reconciliation projects have «النسخة المرجعية»');
 await p.click('[data-p88="p88u"]');await p.waitForSelector('#p88Dlg [data-kpi=p88]');
 ok(await p.getAttribute('#p88Dlg [data-kpi=p88]','data-val')==='0,0','no copy yet');
 // 1) a sealed copy of the register
 await p.click('#p88take');await p.waitForFunction(()=>(document.querySelector('#p88Dlg [data-kpi=p88]')||{}).dataset?.val==='1,11',null,{timeout:20000});
 ok(q(`select status||'|'||n||'|'||length(sha256)||'|'||source from nv_project_refs where project_id='p88u' and no=1`)==='sealed|11|64|register','the copy of the 11 submitted assets is sealed in the database with its SHA-256');
 ok(/مختومة/.test(await p.textContent('#p88Dlg tbody'))&&reg()===reg0,'the list shows it sealed; the register did not change');
 await p.click('#p88Dlg [data-p88v]');await p.waitForSelector('#p88Dlg [data-p88ok]');ok(await p.getAttribute('#p88Dlg [data-p88ok]','data-p88ok')==='1','«تحقّق» confirms the stored hash');
 const [dl]=await Promise.all([p.waitForEvent('download'),p.click('#p88Dlg [data-p88x]')]);const xb=fs.readFileSync(await dl.path());ok(xb.length>1000&&xb.slice(0,2).toString()==='PK','the copy exports to Excel');
 // 2) the customer's register: a file with errors is refused whole
 alerts.length=0;let [fc]=await Promise.all([p.waitForEvent('filechooser'),p.click('#p88imp')]);await fc.setFiles('/tmp/nv88_bad.csv');
 await p.waitForFunction(()=>true);await p.waitForTimeout(800);
 ok(alerts.some(a=>/لم تُنشأ النسخة/.test(a)&&/ليس ضمن مباني المشروع/.test(a)&&/الدور ورقم الغرفة/.test(a)),'a file with errors is refused with the line numbers (same checks as the register import)');
 ok(q(`select count(*) from nv_project_refs where project_id='p88u'`)==='1','nothing was created from the bad file');
 // a good file → preview → date → sealed
 [fc]=await Promise.all([p.waitForEvent('filechooser'),p.click('#p88imp')]);await fc.setFiles('/tmp/nv88_ref.csv');await p.waitForSelector('#imp66');
 ok(/نسخة مرجعية/.test(await p.textContent('#imp66 .l44-note'))&&/لا يُضاف شيء إلى سجل الأصول/.test(await p.textContent('#imp66 .l44-note')),'the import preview says it creates a reference copy, not register rows');
 await p.click('#imp66-ok');await p.waitForFunction(()=>(document.querySelector('#p88Dlg [data-kpi=p88]')||{}).dataset?.val==='2,14',null,{timeout:20000});
 ok(q(`select status||'|'||n||'|'||as_of||'|'||file_name from nv_project_refs where project_id='p88u' and no=2`)==='sealed|3|2026-11-30|nv88_ref.csv','the customer copy is sealed with its date and file name');
 ok(reg()===reg0&&q(`select count(*) from nv_collections where tag like 'OWN-%'`)==='0','importing the customer copy added nothing to the register');
 const r2=q(`select id from nv_project_refs where project_id='p88u' and no=2`);
 // 3) a matching session on the customer copy
 await p.keyboard.press('Escape');await p.goto(U+'#admin/inventory44');await p.waitForSelector('#l44-new-recon');await p.click('#l44-new-recon');await p.waitForSelector('dialog [name=ref_id] option[value="'+r2+'"]',{state:'attached'});
 ok((await p.$$eval('dialog [name=ref_id] option',o=>o.length))===3,'the plan offers the project’s two sealed copies (or the current register)');
 await p.fill('dialog [name=name]','تدقيق 88');await p.fill('dialog [name=due_date]','2026-12-31');await p.selectOption('dialog [name=ref_id]',r2);
 ok(await p.$eval('dialog [name=recon]',x=>x.checked)&&/لا تغيّر السجل/.test(await p.textContent('#p88-hint')),'choosing a copy makes it a matching session and says it is an audit');
 await p.selectOption('dialog [name=building_id]','s66');await p.selectOption('dialog [name=owner_id]','fe66');
 await p.click('dialog button[type=submit]');await p.waitForSelector('[data-recon="1"] [data-l44-start]');
 ok(q(`select project_id||'|'||ref_id from nv_inventory_plans where name='تدقيق 88'`)==='p88u|'+r2,'the plan is saved on the project and the copy');
 await p.click('[data-recon="1"] [data-l44-start]');await p.waitForSelector('[data-kpi=recon]');await p.waitForSelector('[data-p88ban]');
 ok(await p.getAttribute('[data-p88ban]','data-p88ban')==='audit'&&/REF-2/.test(await p.textContent('[data-p88ban]')),'the session names the copy and says it is an audit session');
 ok(q(`select jsonb_array_length(expected) from nv_inventory_cycles where name='تدقيق 88'`)==='3','the session expects the 3 rows of the customer copy, not the 11 register assets');
 // the customer's own asset numbers are read; OWN-2 is found in another room
 await p.fill('#l44-scan-form [name=floor]','الأرضي');await p.fill('#l44-scan-form [name=room_number]','1');await p.fill('#r66-code','OWN-1');await p.click('#l44-scan-form button[type=submit]');
 await p.waitForFunction(()=>+document.querySelector('[data-kpi=recon]').dataset.val.split(',')[0]===1,null,{timeout:20000});ok(true,'the customer’s asset number is matched in the copy');
 await p.fill('#l44-scan-form [name=room_number]','9');await p.fill('#r66-code','OWN-3');await p.click('#l44-scan-form button[type=submit]');
 await p.waitForFunction(()=>+document.querySelector('[data-kpi=recon]').dataset.val.split(',')[1]===1,null,{timeout:20000});ok(true,'a row found in another room is «موقع مختلف»');
 await p.click('tr[data-st=moved] [data-r66settle]');await p.waitForSelector('dialog [name=action]');
 const acts=await p.$$eval('dialog [name=action] option',o=>o.map(x=>x.value));ok(!acts.includes('update_location')&&acts.includes('keep_open'),'an audit session offers no «تحديث الموقع» (only a recorded decision)');
 await p.fill('dialog [name=note]','يُرفع للمالك');await p.click('dialog button[type=submit]');await p.waitForSelector('dialog [name=action]',{state:'detached'});
 ok(q(`select count(*) from nv_recon_settlements s join nv_inventory_cycles c on c.id=s.cycle_id where c.name='تدقيق 88' and s.action='keep_open'`)==='1','the decision is recorded');
 ok(reg()===reg0,'ACCEPTANCE (a): after the whole audit the register is exactly as before');
 // 4) a used copy cannot be deleted
 await p.goto(U+'#admin/projects');await p.waitForSelector('[data-p88="p88u"]');await p.click('[data-p88="p88u"]');await p.waitForSelector('#p88Dlg [data-kpi=p88]');
 ok(!(await p.$(`#p88Dlg tr[data-p88row="${r2}"] [data-p88d]`)),'a copy used by a session has no delete button');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
