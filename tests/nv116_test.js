// NV116: UX phase 1 — «ابدأ هنا» card, field pages within the phone width and from the top, no «Admin» link, front-page wording.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const U='http://localhost:8766/index.html';
(async()=>{const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async vp=>{const ctx=await br.newContext({viewport:vp});await ctx.route(/tile\.openstreetmap/,r=>r.abort());
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.accept());return p};
 // field app on a phone
 const t=await mk({width:390,height:844});await t.goto(U+'?local');await t.waitForSelector('#employee-id');await t.fill('#employee-id','22912');await t.click('button[type=submit]');await t.waitForSelector('#screen-data');
 ok(!(await t.$('footer a[href="#admin"]')),'no «Admin» link in the field footer');
 for(const h of ['account','todo','labels','buildings']){await t.evaluate(h=>location.hash=h,h);await t.waitForTimeout(700);
  const r=await t.evaluate(()=>({sw:document.documentElement.scrollWidth,top:Math.round(document.querySelector('section.h52').getBoundingClientRect().top)}));
  ok(r.sw<=390,`#${h} fits the phone width (${r.sw})`);ok(r.top<160,`#${h} starts at the top (${r.top}px)`)}
 await t.evaluate(()=>location.hash='');await t.click('#homeStart');await t.waitForSelector('#fdist');
 ok((await t.$eval('#fdist option',o=>o.textContent))==='كل الأحياء','district filter reads «كل الأحياء»');
 ok((await t.getAttribute('#q','placeholder'))==='ابحث باسم المبنى أو رقمه…','shorter search placeholder');
 // admin dashboard
 const a=await mk({width:1366,height:900});await a.goto(U+'?local#admin');await a.waitForSelector('#em');await a.fill('#em','admin@test.com');await a.fill('#pw','secret1');if(await a.$('#pw2'))await a.fill('#pw2','secret1');await a.click('button[type=submit]');
 await a.waitForSelector('#s116',{timeout:60000});const v=await a.$eval('#s116',e=>e.dataset.val);ok(/^\d+,6$/.test(v),'«ابدأ هنا» card with six steps: '+v);
 ok(await a.$eval('[data-s116="bld"]',e=>e.classList.contains('ok')),'buildings step is checked automatically');
 ok(await a.$eval('[data-s116="plan"]',e=>!e.classList.contains('ok')),'the survey plan waits');
 const n0=+v.split(',')[0];await a.click('[data-s116m="plan"]');await a.waitForSelector('#s116');ok(+(await a.$eval('#s116',e=>e.dataset.val)).split(',')[0]===n0+1,'a manual ✓ counts');
 await a.click('[data-s116x]');await a.waitForTimeout(300);ok(!(await a.$('#s116')),'«إخفاء» hides it');
 await a.goto(U+'?local#admin/schools');await a.goto(U+'?local#admin');await a.waitForSelector('.nv-ph');await a.waitForTimeout(500);ok(!(await a.$('#s116')),'it stays hidden');
 await a.goto(U+'?local#admin/projects');await a.waitForSelector('#s116back button',{timeout:15000});await a.click('#s116back button');await a.waitForSelector('#s116',{timeout:15000});ok(true,'«المشاريع» brings it back');
 // front page wording
 const f=await mk({width:1366,height:900});await f.goto(U+'#home');await f.waitForSelector('.lp58 h1',{timeout:40000});const txt=await f.textContent('.lp58');
 ok(!/المشرف يسجّل|إنتاج كل مشرف/.test(txt)&&/المُقيِّم/.test(txt),'front page calls the field user «المُقيِّم»');
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close()})();
