// NV124: «القوالب المحمية» — the locked Excel files and the server check. The nv_xtpl_* RPCs run on a REAL local PostgreSQL (database f124ui =
// solvix_setup.sql + the platform owner, made fresh each run), so every verdict comes from nv_xtpl_check itself.
// Everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV124_DB||'f124ui',TPL=process.env.NV124_TPL||'s122',OWN='00000000-0000-0000-0000-0000000124b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/088_pricing.sql'],{stdio:'ignore'});execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/089_protected_templates.sql'],{stdio:'ignore'});
pg(DB,`insert into auth.users(id,email) values ('${OWN}','sys@x.com') on conflict do nothing; insert into nv_staff(user_id,email,name,role) values ('${OWN}','sys@x.com','مالك المنصة','sysadmin') on conflict do nothing; update nv_staff set platform=true where user_id='${OWN}';`);
const q=sql=>pg(DB,sql);const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
function pgRpc(fn,args){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  try{const out=q(`set role authenticated; select set_config('request.jwt.claim.sub','${OWN}',false) is null; select to_jsonb(${call});`).split('\n').pop();return {data:JSON.parse(out),error:null}}
  catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);if(s.op==='rpc'&&/^nv_xtpl_/.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args))}return handle(j)};
const SP=require('os').tmpdir()+'/nv124_'+process.pid;fs.mkdirSync(SP,{recursive:true});
const unz=(f,p)=>{try{return execFileSync('unzip',['-p',f,p],{encoding:'utf8'})}catch(e){return ''}};
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:950},acceptDownloads:true});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 await a.goto(U+'#login');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('a[href="#admin/xtemplates"]',{timeout:20000});ok(true,'«القوالب المحمية» is in the sales group for the platform owner');
 await a.click('a[href="#admin/xtemplates"]');await a.waitForSelector('[data-kpi=xt124]');
 ok((await a.getAttribute('[data-kpi=xt124]','data-val'))==='3,3','three built-in templates are listed (buildings, assets, users)');
 ok(calls.includes('nv_xtpl_list'),'the list comes from the server');
 // the downloaded file is locked
 const [dl]=await Promise.all([a.waitForEvent('download'),a.click('[data-xtdl=buildings]')]);const F=SP+'/b.xlsx';await dl.saveAs(F);
 ok(dl.suggestedFilename()==='solvix-buildings-v1.xlsx','the file is named after the template and its version');
 const wbx=unz(F,'xl/workbook.xml'),s1=unz(F,'xl/worksheets/sheet1.xml');
 ok(/state="veryHidden"/.test(wbx)&&/name="_solvix"/.test(wbx),'the template sheet «_solvix» is very hidden (cannot be shown from Excel)');
 ok(/<sheetProtection[^>]*sheet="1"/.test(s1)&&!/insertColumns="0"|deleteColumns="0"|formatColumns="0"/.test(s1)&&/insertRows="0"/.test(s1),'the data sheet is protected: columns cannot be inserted or deleted');
 ok(/hashValue=/.test(s1),'the sheet has a password (random, never shown)');
 ok((s1.match(/<dataValidation /g)||[]).length>=8&&/(&apos;|')_solvix(&apos;|')!\$C\$1:\$C\$3/.test(s1),'each column has a data validation; lists come from the hidden sheet');
 ok(/rightToLeft="1"/.test(s1),'the sheet is right to left');
 // helper: fill the downloaded template in the page with ExcelJS and return it
 const fill=async(name,fn)=>{const b64=fs.readFileSync(F).toString('base64');
  const out=await a.evaluate(async([b64,src])=>{await needExcelJS();const wb=new ExcelJS.Workbook();await wb.xlsx.load(Uint8Array.from(atob(b64),c=>c.charCodeAt(0)));(0,eval)('('+src+')')(wb);
   const u=new Uint8Array(await wb.xlsx.writeBuffer());let s='';for(const x of u)s+=String.fromCharCode(x);return btoa(s)},[b64,fn.toString()]);
  const p=SP+'/'+name;fs.writeFileSync(p,Buffer.from(out,'base64'));return p};
 const check=async p=>{await a.evaluate(()=>{const r=document.querySelector('#xt124res');if(r)r.innerHTML=''});await a.setInputFiles('#xt124file',p);await a.waitForSelector('[data-kpi=xt124res]',{timeout:20000});return (await a.getAttribute('[data-kpi=xt124res]','data-val')).split(',')};
 const good=await fill('good.xlsx',wb=>{const ws=wb.getWorksheet('المباني');ws.getRow(2).values=['B1','مدرسة 1','٧٧','بريدة','','','كبير','نعم',26.3,43.9,2,1200,'أحمد','0551234567',''];ws.getRow(3).values=['B2','مدرسة 2','','عنيزة','','','صغير','لا'];});
 let v=await check(good);ok(v.join()==='ok,2,0','a correctly filled file passes ('+v+')');
 ok(/كبير 1/.test(await a.textContent('#xt124res'))&&/نعم 1/.test(await a.textContent('#xt124res')),'sizes and far buildings are counted (for the price)');
 const ren=await fill('ren.xlsx',wb=>{wb.getWorksheet('المباني').getCell('B1').value='الاسم'});
 v=await check(ren);ok(v[0]==='modified'&&/العمود 2 «الاسم»/.test(await a.textContent('#xt124res')),'a renamed column is refused as a modified template');
 const del=await fill('del.xlsx',wb=>{const ws=wb.getWorksheet('المباني');ws.spliceColumns(3,1)});
 v=await check(del);ok(v[0]==='modified','a deleted column is refused');
 const sh=await fill('sheet.xlsx',wb=>{wb.getWorksheet('المباني').name='Sheet1'});
 v=await check(sh);ok(v[0]==='modified','a renamed sheet is refused');
 const plain=SP+'/plain.xlsx';{const b=await a.evaluate(async()=>{await needXLSX();const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,XLSX.utils.aoa_to_sheet([['معرّف المبنى','اسم المبنى'],['B1','x']]),'المباني');return XLSX.write(wb,{type:'base64',bookType:'xlsx'})});fs.writeFileSync(plain,Buffer.from(b,'base64'))}
 v=await check(plain);ok(v[0]==='not_template','a file not downloaded from the platform is refused');
 const bad=await fill('bad.xlsx',wb=>{const ws=wb.getWorksheet('المباني');ws.getRow(2).values=['B1','','','بريدة','','','ضخم','','',''];ws.getRow(3).values=['B1','م','','بريدة','','','وسط','','',''];ws.getRow(4).values=['B3','م','','بريدة','','','وسط','','','','','','','123']});
 v=await check(bad);ok(v[0]==='ok'&&+v[1]===3&&+v[2]===4,'row errors are found: required, list value, repeated id, phone ('+v+')');
 ok((await a.$$('[data-xterr]')).length===4&&/مكرر \(سبق في السطر 2\)/.test(await a.textContent('#xt124res')),'each error names its row and column');
 // assets refer to the last good buildings file
 await check(good);
 const [dl2]=await Promise.all([a.waitForEvent('download'),a.click('[data-xtdl=assets]')]);const FA=SP+'/a.xlsx';await dl2.saveAs(FA);
 const b64a=fs.readFileSync(FA).toString('base64');
 const as=SP+'/as.xlsx';fs.writeFileSync(as,Buffer.from(await a.evaluate(async b64=>{await needExcelJS();const wb=new ExcelJS.Workbook();await wb.xlsx.load(Uint8Array.from(atob(b64),c=>c.charCodeAt(0)));const ws=wb.getWorksheet('سجل الأصول');
  ws.getRow(2).values=['B1','1','101','','تكييف','مكيف','','T1','','','','',1];ws.getRow(3).values=['B9','1','102','','تكييف','مكيف','','T2','','','','',1];
  const u=new Uint8Array(await wb.xlsx.writeBuffer());let s='';for(const x of u)s+=String.fromCharCode(x);return btoa(s)},b64a),'base64'));
 v=await check(as);ok(v.join()==='ok,2,1'&&/المبنى غير موجود في ملف المباني/.test(await a.textContent('#xt124res')),'an asset in a building missing from the checked buildings file is reported');
 // changing the columns makes a new version; the old file is refused from then on
 await a.click('[data-xted=buildings]');await a.waitForSelector('#xt124d');await a.click('#x_add');
 await a.fill('#x_cols tr:last-child [data-c=k]','notes');await a.fill('#x_cols tr:last-child [data-c=h]','ملاحظات');await a.click('#x_save');
 await a.waitForFunction(()=>!document.querySelector('#xt124d'),null,{timeout:15000});
 ok(q(`select ver||'|'||jsonb_array_length(cols) from nv_xtpl where id='buildings'`)==='2|16','saving a new column stores version 2 in the database');
 v=await check(good);ok(v[0]==='old_version'&&/الإصدار الحالي \(2\)/.test(await a.textContent('#xt124res')),'the file of version 1 is now refused as an old version');
 const [dl3]=await Promise.all([a.waitForEvent('download'),a.click('[data-xtdl=buildings]')]);ok(dl3.suggestedFilename()==='solvix-buildings-v2.xlsx','the new download is version 2');
 await a.click('[data-xtv=buildings]');await a.waitForSelector('[data-xtver]');ok((await a.$$('[data-xtver]')).length===2,'both versions are listed');
 await a.click('.modal [data-x]');
 // a bad definition is refused by the server checker
 await a.click('[data-xted=users]');await a.waitForSelector('#xt124d');await a.fill('#x_cols tr:first-child [data-c=k]','email');await a.click('#x_save');await a.waitForTimeout(800);
 ok(/cols\.\d\.k/.test(await a.textContent('#x_msg')),'a repeated column key is refused by the server');await a.click('#xt124d [data-x]');
 // phone width
 await a.setViewportSize({width:390,height:844});await a.waitForTimeout(400);ok(await a.evaluate(()=>document.documentElement.scrollWidth<=392),'no sideways scroll on a phone');
 // not for others
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close();fs.rmSync(SP,{recursive:true,force:true});pg('postgres',`drop database if exists ${DB}`)})().catch(e=>{console.error(e);process.exit(1)});
