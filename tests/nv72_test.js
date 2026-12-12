// NV72: admin sidebar grouped by project phase (preparation / survey and audit / delivery / system), folding groups (offline mode)
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html?local';
(async()=>{
 const br=await chromium.launch();const ctx=await br.newContext({viewport:{width:1366,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push('PAGEERR '+e.message));const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 const grp=()=>p.$$eval('.sidebar-menu [data-nv72]',x=>x.map(h=>h.dataset.nv72+':'+[...h.childNodes].filter(n=>n.nodeType===3).map(n=>n.textContent).join('').trim()).join('|'));
 ok(await grp()==='prep:التحضير للمشروع|work:الحصر والتدقيق|deliver:التسليم|sys:النظام','four groups in phase order');
 const items=k=>p.$$eval(`.sidebar-menu li[data-g="${k}"] > a.nav-link p`,x=>x.map(e=>e.firstChild.textContent.trim()).join('|'));
 ok(await items('prep')==='المشاريع|المباني|المستخدمون|بيانات المشروع|خطة الحصر وفرق المباني|خطط الجرد والمطابقة والنقل','preparation: projects (with the owner agreement as its tab), buildings, users, project data, survey plan, plans');
 ok(await items('work')==='لوحة التحكم|مهامي|المتابعة المباشرة|أعمال الجرد|الإنتاج اليومي والغرف|مراجعة الصور|ملصقات QR|جودة البيانات|سجل الاستثناءات|تعارضات المزامنة|اعتماد الجرد','survey and audit: dashboard, tasks, work, review, QR labels, approval');
 ok(await items('deliver')==='التقارير|تحليل الأصول|البيانات والنسخ','delivery: reports, analysis, data');
 ok(await p.$$eval('.sidebar-menu a.nav-link[href^="#admin"]',a=>new Set(a.map(x=>x.getAttribute('href'))).size===a.length),'no page listed twice');
 // fold / unfold (the dashboard lives in «الحصر والتدقيق» since NV79, so leave it first)
 await p.evaluate(()=>location.hash='#admin/reports');await p.waitForSelector('.sidebar-menu li[data-g="deliver"] a.active');
 await p.click('[data-nv72="work"]');await p.waitForFunction(()=>!document.querySelector('.sidebar-menu li[data-g="work"]'));ok(await p.$eval('[data-nv72="work"]',h=>h.classList.contains('shut')&&h.getAttribute('aria-expanded')==='false'),'a group folds');
 await p.reload();await p.waitForSelector('[data-nv72="work"].shut');ok(true,'folded group remembered after reload');
 await p.evaluate(()=>location.hash='#admin/review');await p.waitForSelector('.sidebar-menu li[data-g="work"] a.active');ok(true,'the open page keeps its group open');
 await p.evaluate(()=>location.hash='#admin/review?st=nolabel');await p.waitForFunction(()=>document.querySelector('.sidebar-menu a.active')?.textContent.includes('ملصقات QR'));ok(true,'«ملصقات QR» opens the unconfirmed-label review');
 await p.evaluate(()=>location.hash='#admin/asset-types');await p.waitForSelector('.sidebar-menu li[data-g="prep"] a.active');ok((await p.textContent('.sidebar-menu a.active')).includes('بيانات المشروع'),'catalog page highlights «بيانات المشروع»');
 await p.evaluate(()=>location.hash='#admin/system');await p.waitForSelector('.sidebar-menu a.active');ok((await p.textContent('.sidebar-menu a.active')).includes('الإعدادات'),'system settings under «النظام»');
 await p.click('[data-nv72="work"]');await p.waitForSelector('.sidebar-menu li[data-g="work"]');ok(true,'unfold again');
 await p.screenshot({path:B+'/shots/72-sidebar.png'});
 // ---- NV73: counters and the finished-phase mark
 await p.evaluate(()=>location.hash='#admin');await p.waitForSelector('[data-nv72="prep"]');
 const st=()=>p.evaluate(()=>{const g=k=>{const h=document.querySelector(`[data-nv72="${k}"]`);return {ok:!!h.querySelector('.nv73-ok'),n:(h.querySelector('.nv73-c')||{}).textContent||''}};return {prep:g('prep'),work:g('work')}});
 let S0=await st();ok(S0.prep.ok&&!S0.prep.n,'preparation ✓ when buildings, users and catalog exist and nothing is missing');ok(!S0.work.ok,'survey phase not finished yet');
 await p.evaluate(()=>{S.settings.site={fields:{},extra:[{k:'ty',l:'نوع المبنى',t:'text',req:true}]};save('settings');S.schools[0].extra={ty:'x'};save('schools');route()});
 await p.waitForFunction(()=>document.querySelector('[data-nv73="prep"]'));S0=await st();ok(!S0.prep.ok&&S0.prep.n===(n=>n>999?'999+':n.toLocaleString('en-US'))((await p.evaluate(()=>S.schools.length))-1),'required field empty → counter on «التحضير» and no ✓');
 ok(await p.$eval('[data-nv72="prep"] .nv73-c',e=>e.title.includes('ينقصه بيانات')),'counter explains itself');
 await p.evaluate(()=>{S.settings.site={fields:{},extra:[]};save('settings');const t=S.types[0],e=S.employees[0].id;
  for(const s of S.schools.slice(0,2))S.collections.push(Object.assign(newCollection(e,s.id,null,{}),{category_id:t.cat,type_id:t.id,quantity:1,submitted_at:now()}));save('collections');reindex();route()});
 await p.waitForFunction(()=>document.querySelector('[data-nv73="work"]'));S0=await st();ok(S0.work.n==='4','survey counter = 2 photos to review + 2 labels not confirmed');
 ok(await p.$$eval('.sidebar-menu li[data-g="work"] .nv73-b',x=>x.length)===1,'«ملصقات QR» shows its own count');
 await p.evaluate(()=>{for(const c of S.collections){if(c.submitted_at){c.review_status='ok';c.label_at=now();c.label_check='ok'}}save('collections');for(const s of S.schools)s.completed_at=now();save('schools');route()});
 await p.waitForFunction(()=>document.querySelector('[data-nv72="work"] .nv73-ok'));ok(!(await p.$('[data-nv73="work"]')),'every building done and reviewed → ✓ on «الحصر والتدقيق», no counter');
 ok(await p.$eval('[data-nv72="work"]',h=>h.classList.contains('nv73-done')),'finished phase header turns green');
 await p.screenshot({path:B+'/shots/73-sidebar.png'});
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
