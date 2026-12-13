// NV109: only the system Admin (platform owner) sees the application-logo upload; others see a lock note. SQL in tests/nv109.sql.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const route=async ctx=>ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 const mk=async()=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});await route(ctx);
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);
  await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 const signIn=async(p,em,pw)=>{await p.goto(U+'#login');await p.waitForSelector('#pw');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector('.app-sidebar')};
 const a=await mk();await signIn(a,'admin@x.com','adminpass');await a.evaluate(()=>location.hash='#admin/settings');await a.waitForSelector('#logo109');
 ok(await a.isVisible('[data-logo109="lock"]'),'a customer account sees «شعار Solvix يغيّره مالك المنصة فقط»');
 ok(!(await a.$('#application_logo')),'and no upload box');
 const before=JSON.stringify(M.db.nv_settings[0].data.logo||null);await a.click('#f button[type=submit]');await a.waitForTimeout(1200);
 ok(JSON.stringify(M.db.nv_settings[0].data.logo||null)===before,'saving the other settings leaves the logo as it was');
 const s=await mk();await signIn(s,'sys@x.com','syspass');await s.evaluate(()=>location.hash='#admin/settings');await s.waitForSelector('#logo109');
 ok(await s.isVisible('#application_logo')&&!(await s.$('[data-logo109="lock"]')),'the system Admin sees the upload box');
 ok(errs.length===0,'no page errors '+errs.join(' | '));
 await br.close();
})();
