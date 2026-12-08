// NV72: admin sidebar grouped by project phase (preparation / survey and audit / delivery / system), folding groups (offline mode)
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html?local';
(async()=>{
 const br=await chromium.launch();const ctx=await br.newContext({viewport:{width:1366,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push('PAGEERR '+e.message));const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 const grp=()=>p.$$eval('.sidebar-menu [data-nv72]',x=>x.map(h=>h.dataset.nv72+':'+h.textContent.trim()).join('|'));
 ok(await grp()==='prep:1التحضير للمشروع|work:2الحصر والتدقيق|deliver:3التسليم|sys:النظام','four groups in phase order');
 const items=k=>p.$$eval(`.sidebar-menu li[data-g="${k}"] > a.nav-link p`,x=>x.map(e=>e.firstChild.textContent.trim()).join('|'));
 ok(await items('prep')==='المباني|المستخدمون|بيانات المشروع|خطط الجرد والمطابقة والنقل','preparation: buildings, users, project data, plans');
 ok(await items('work')==='المتابعة المباشرة|أعمال الجرد|الإنتاج اليومي والغرف|مراجعة الصور|ملصقات QR|جودة البيانات|سجل الاستثناءات|تعارضات المزامنة|اعتماد الجرد','survey and audit: work, review, QR labels, approval');
 ok(await items('deliver')==='التقارير|تحليل الأصول|البيانات والنسخ','delivery: reports, analysis, data');
 ok(await p.$$eval('.sidebar-menu a.nav-link[href^="#admin"]',a=>new Set(a.map(x=>x.getAttribute('href'))).size===a.length),'no page listed twice');
 // fold / unfold
 await p.click('[data-nv72="work"]');await p.waitForFunction(()=>!document.querySelector('.sidebar-menu li[data-g="work"]'));ok(await p.$eval('[data-nv72="work"]',h=>h.classList.contains('shut')&&h.getAttribute('aria-expanded')==='false'),'a group folds');
 await p.reload();await p.waitForSelector('[data-nv72="work"].shut');ok(true,'folded group remembered after reload');
 await p.evaluate(()=>location.hash='#admin/review');await p.waitForSelector('.sidebar-menu li[data-g="work"] a.active');ok(true,'the open page keeps its group open');
 await p.evaluate(()=>location.hash='#admin/review?st=nolabel');await p.waitForFunction(()=>document.querySelector('.sidebar-menu a.active')?.textContent.includes('ملصقات QR'));ok(true,'«ملصقات QR» opens the unconfirmed-label review');
 await p.evaluate(()=>location.hash='#admin/asset-types');await p.waitForSelector('.sidebar-menu li[data-g="prep"] a.active');ok((await p.textContent('.sidebar-menu a.active')).includes('بيانات المشروع'),'catalog page highlights «بيانات المشروع»');
 await p.evaluate(()=>location.hash='#admin/system');await p.waitForSelector('.sidebar-menu a.active');ok((await p.textContent('.sidebar-menu a.active')).includes('الإعدادات'),'system settings under «النظام»');
 await p.click('[data-nv72="work"]');await p.waitForSelector('.sidebar-menu li[data-g="work"]');ok(true,'unfold again');
 await p.screenshot({path:B+'/shots/72-sidebar.png'});
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
