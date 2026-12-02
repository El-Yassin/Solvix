// NV65: upload errors in the heartbeat and «المتابعة المباشرة», the customer-request mail trigger, the weekly report card, link previews.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const fns=[],pings=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j),a=s.args||{};const R=(data,error)=>JSON.stringify({data:data===undefined?null:data,error:error?{message:error}:null});
  if(s.op==='fn'){fns.push({name:s.name,body:s.body,signed:!!(s.user&&s.user.id)})}
  if(s.op==='rpc'&&s.fn==='nv_lead_new')return R({ok:true,id:'11111111-2222-3333-4444-555555555555'});
  if(s.op==='rpc'&&s.fn==='nv_presence_ping'){pings.push(a.p);return R(null)}
  if(s.op==='rpc'&&s.fn==='nv_presence_list')return R({now:new Date().toISOString(),items:[
    {emp:'e1',name:'أحمد الميداني',number:'D901',login:true,at:new Date(Date.now()-60e3).toISOString(),pending:1,version:'NV60',err:'submitted inventory cannot be reverted to a draft; return it for correction',err_since:new Date(Date.now()-2*3600e3).toISOString(),today:3},
    {emp:'e2',name:'خالد',number:'D902',login:true,at:new Date(Date.now()-120e3).toISOString(),pending:0,version:'NV65',err:null,today:5}]});
  return handle(j)};
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async(vp,site)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vp});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));if(site)await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);
  await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 // link previews
 const html=fs.readFileSync(B+'/../index.html','utf8');
 ok(/property="og:image" content="https:\/\/rakizorafm\.github\.io\/Solvix\/og\.jpg"/.test(html)&&/twitter:card" content="summary_large_image"/.test(html)&&fs.existsSync(B+'/../og.jpg'),'link preview tags + og.jpg (1200×630)');
 // (2) a visitor's request triggers the mail
 const v=await mk({width:390,height:844},true);await v.goto(U+'#home/request');await v.waitForSelector('#lp58Form');
 await v.fill('#lp58Name','سالم');await v.fill('#lp58Phone','0501234567');await v.click('#lp58Send');await v.waitForSelector('#lp58Done');await v.waitForTimeout(400);
 ok(fns.some(f=>f.name==='solvix-mail'&&f.body.kind==='lead'&&f.body.id==='11111111-2222-3333-4444-555555555555'&&!f.signed),'a new request asks solvix-mail to mail it (visitor, not signed in)');
 // (3) the weekly report card (system Admin)
 const s=await mk({width:1280,height:900},true);await s.goto(U+'#login');await s.waitForSelector('#pw');await s.fill('#em','sys@x.com');await s.fill('#pw','syspass');await s.click('button[type=submit]');await s.waitForSelector('.app-sidebar');
 ok(!fns.some(f=>f.body&&f.body.kind==='weekly'),'no daily weekly call while the report is off');
 await s.goto(U+'#admin/settings');await s.waitForSelector('#rp65Card');
 await s.check('#rp_on');await s.selectOption('#rp_day','4');await s.fill('#rp_to','bad');await s.click('#f button[type=submit]');await s.waitForTimeout(300);
 ok(!(M.db.nv_settings[0].data.report),'a wrong e-mail is refused before saving');
 await s.fill('#rp_to','Extra@X.com, b@y.com');await s.click('#f button[type=submit]');await s.waitForSelector('.alert-success');
 const rp=M.db.nv_settings[0].data.report||{};ok(rp.weekly===true&&rp.day===4&&rp.to==='extra@x.com, b@y.com','the weekly report settings are saved in the database');
 await s.waitForSelector('#rpNow');await s.click('#rpNow');await s.waitForFunction(()=>/أُرسل إلى/.test(document.querySelector('#rpMsg').textContent));
 ok(fns.some(f=>f.body&&f.body.kind==='weekly_now'&&f.signed),'«أرسل التقرير الآن» calls solvix-mail (weekly_now)');
 await s.evaluate(()=>{for(const k of Object.keys(localStorage))if(k.startsWith('nv65_wk_'))localStorage.removeItem(k);weekly65();weekly65()});await s.waitForTimeout(500);
 ok(fns.filter(f=>f.body&&f.body.kind==='weekly').length===1,'a management device asks once a day for the weekly report');
 // (1) the upload error on the live page
 await s.goto(U+'#admin/live');await s.waitForSelector('[data-err56="e1"]');const al=await s.textContent('[data-err56="e1"]');
 ok(/أحمد الميداني/.test(al)&&/لا يستطيع رفع البيانات/.test(al)&&/2 س/.test(al)&&/reverted to a draft/.test(al)&&/تحديث الآن/.test(al),'live page: who cannot upload, since when, the error and what to do');
 ok(await s.$eval('#l56T tr[data-emp="e1"]',r=>/تعذر الرفع/.test(r.textContent))&&!(await s.$('[data-err56="e2"]')),'a «تعذر الرفع» badge on that supervisor only');
 // the heartbeat carries this phone's last upload error (network errors are not reported)
 const hb=await s.evaluate(async()=>{const role=Cloud.role,err=Cloud.err,se=sess().emp;Cloud.role='tech';S.employees.push({id:'e65t',number:'6599',name:'t'});reindex();setSess({emp:'e65t'});
   try{Cloud.err=new Error('submitted inventory cannot be reverted to a draft');await ping56(true);Cloud.err=new TypeError('Failed to fetch');P56.last=0;await ping56(true)}finally{Cloud.role=role;Cloud.err=err;S.employees=S.employees.filter(e=>e.id!=='e65t');reindex();setSess({emp:se})}});
 ok(pings.length>=2&&/reverted to a draft/.test(pings[pings.length-2].err)&&pings[pings.length-1].err==='','the heartbeat sends the upload error, not a network error');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close()})().catch(e=>{console.error(e);process.exit(1)});
