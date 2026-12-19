// NV132: «رحلة العملاء» — the board of stages (requests + clients), the numbers, late marks, search, links, Excel, and the strip on «لوحة التحكم». Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const fs=require('fs');const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];const M=require('./mock-server.js')();
const ago=d=>new Date(Date.now()-d*864e5).toISOString();
const REQS=[
 {id:'r1',code:'RQ-2026-0001',owner_code:'CL-0101',name:'أحمد',company:'شركة الأفق',status:'new',created_at:ago(1),total:5000},
 {id:'r2',code:'RQ-2026-0002',owner_code:'CL-0102',name:'سارة',company:'مدارس النور',status:'contacted',created_at:ago(9),total:8000},
 {id:'r3',code:'RQ-2026-0003',owner_code:'CL-0103',name:'خالد',company:'مستشفى الشفاء',status:'new',created_at:ago(6),ready_at:ago(2),total:9000},
 {id:'r4',code:'RQ-2026-0004',owner_code:'CL-0104',name:'منى',company:'جامعة الريادة',status:'quoted',created_at:ago(12),ready_at:ago(10),handled_at:ago(10),qt:{no:'QT-2026-0004',status:'issued',total:12000},total:12000},
 {id:'r5',code:'RQ-2026-0005',owner_code:'CL-0105',name:'فهد',company:'مجمع الواحة',status:'ordered',created_at:ago(20),ordered_at:ago(3),inv:{no:'INV-2026-00005',status:'issued'},total:7000},
 {id:'r6',code:'RQ-2026-0006',owner_code:'CL-0106',name:'ليلى',company:'شركة البيان',status:'paid',created_at:ago(15),paid_at:ago(5),total:6000},
 {id:'r7',code:'RQ-2026-0007',owner_code:'CL-0107',name:'عمر',company:'الملغاة',status:'cancelled',created_at:ago(2),total:1},
 {id:'r8',code:'RQ-2026-0008',owner_code:'CL-0201',name:'نورة',company:'العميل القائم',status:'paid',created_at:ago(30),paid_at:ago(20),approved_at:ago(19),linked_at:ago(19),client_id:'c-live',total:4000}];
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 let reqCalls=0;
 await ctx.exposeFunction('__mockCall',j=>{const s=JSON.parse(j);if(s.fn==='nv_leads_list')return JSON.stringify({data:[],error:null});if(s.fn==='nv_requests_list'){reqCalls++;const who=M.users['sys@x.com'];return JSON.stringify(s.user&&s.user.id===who.id?{data:REQS,error:null}:{data:null,error:{message:'only the platform owner'}})}return M.handle(j)});
 await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 M.clients.push(
  {id:'c-live',name:'العميل القائم',code:'CL-0201',status:'active',created_at:ago(19),provisioned_at:ago(18),stage:'work',usage:{assets:0,schools:4,schools_done:0,last_seen:null}},
  {id:'c-new',name:'عميل يدوي',code:'CL-0202',status:'active',created_at:ago(1),provisioned_at:null,usage:{}},
  {id:'c-work',name:'شركة المسار',code:'CL-0203',status:'active',created_at:ago(60),provisioned_at:ago(55),stage:'work',usage:{assets:1500,schools:10,schools_done:4,last_asset:ago(1)}},
  {id:'c-idle',name:'شركة متوقفة',code:'CL-0204',status:'active',created_at:ago(90),provisioned_at:ago(80),stage:'work',usage:{assets:300,schools:5,schools_done:1,last_asset:ago(30)}},
  {id:'c-done',name:'شركة منتهية',code:'CL-0205',status:'active',created_at:ago(200),provisioned_at:ago(190),stage:'closed',closed_at:ago(10),usage:{assets:900,schools:3,schools_done:3}});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 await a.goto(U+'#login');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin');await a.waitForSelector('#j132s [data-kpi=j132s]',{timeout:20000});
 const sv=(await a.getAttribute('#j132s [data-kpi=j132s]','data-val')).split(',').map(Number);
 // req r1,r2 | files r3 | quote r4 | order r5 | paid r6 | setup c-new (no request) | start c-live (r8 merged) | work c-work,c-idle | done c-done
 ok(sv.join(',')==='0,0,2,1,1,1,1,1,0,0,1,2,1,0,1','the dashboard strip counts every stage: '+sv.join(','));
 ok(/متأخر/.test(await a.textContent('#j132s [data-j132sl]')),'the strip names the late ones');
 ok(!!(await a.$('#j132s [data-j132st=req] .lt')),'a late badge on «طلب سعر» (RQ-0002 waited 9 days)');
 ok(await a.$eval('a[href="#admin/journey"][data-g], a[href="#admin/journey"]',e=>e.closest('[data-g]')?.dataset.g==='plat'),'the page link is in the sales group');
 ok(await a.evaluate(()=>{const l=[...document.querySelectorAll('[data-g=plat] a[href^="#admin/"]')];return l[0]&&l[0].getAttribute('href')==='#admin/journey'}),'it is the first item of the group');
 await a.click('#j132s [data-j132st=work]');await a.waitForSelector('#j132 [data-kpi=j132]',{timeout:20000});
 ok(/st=work/.test(await a.evaluate(()=>location.hash)),'a stage in the strip opens the board at that stage');
 const k=(await a.getAttribute('[data-kpi=j132]','data-val')).split(',');
 // active = 11 cards − 1 done = 10; week = r1,r3? (r3 created 6 days ago) + r7 cancelled excluded → r1,r3 = 2; conversion: 7 non-cancelled, paid r6,r8 → 29%; avg days (10, 10) = 10
 ok(k[0]==='10'&&k[1]==='2'&&k[2]==='29'&&k[3]==='10','the numbers: active, this week, conversion %, days to pay = '+k.slice(0,4).join(','));
 const late=+k[4];ok(late>=4,'late count '+late+' (RQ-0002, RQ-0004, RQ-0006, CL-0204 idle, …)');
 ok(!!(await a.$('[data-j132c=lost] [data-j132i="r:r7"]')),'a cancelled request is in the closed column');
 ok(!(await a.$('[data-j132i="r:r8"]'))&&!!(await a.$('[data-j132c=start] [data-j132i="c:c-live"]')),'a request whose client space exists shows once, as the client');
 ok(!!(await a.$('[data-j132c=order] [data-j132i="r:r5"]'))&&/بانتظار الدفع/.test(await a.textContent('[data-j132i="r:r5"]')),'an ordered request sits in «العقد والطلب» with its unpaid invoice');
 ok(!!(await a.$('[data-j132c=quote] [data-j132i="r:r4"]'))&&/QT-2026-0004/.test(await a.textContent('[data-j132i="r:r4"]')),'a quoted request shows its quotation');
 ok((await a.getAttribute('[data-j132i="r:r2"]','data-lv'))==='r'&&(await a.getAttribute('[data-j132i="r:r1"]','data-lv'))==='g','late cards are red, fresh ones green');
 ok((await a.getAttribute('[data-j132i="c:c-idle"]','data-lv'))==='r'&&(await a.getAttribute('[data-j132i="c:c-work"]','data-lv'))==='g','a client with no activity for 30 days is red in «العمل جارٍ»');
 ok(await a.$eval('[data-j132i="c:c-work"] .p i',e=>e.style.width==='40%'),'the buildings progress bar (4 of 10)');
 ok(!!(await a.$('[data-j132c=done] [data-j132i="c:c-done"]')),'a closed client is in «التسليم»');
 const order=await a.$$eval('[data-j132c]',L=>L.map(x=>x.dataset.j132c).join(','));ok(order==='lead,contact,req,files,quote,order,paid,setup,trial,trialexpired,start,work,done,wonlead,lost','all columns in order');
 await a.click('#j132late');await a.waitForTimeout(100);ok(!(await a.$('[data-j132i][data-lv=g]'))&&(await a.$$('[data-j132i]')).length===late,'«المتأخرون فقط» shows only the late');
 await a.click('#j132late');await a.fill('#j132q','الأفق');await a.waitForTimeout(400);ok((await a.$$('[data-j132i]')).length===1,'search finds a card by company name');
 await a.fill('#j132q','CL-0203');await a.waitForTimeout(400);ok((await a.$$('[data-j132i]')).length===1,'search by owner / client code');await a.fill('#j132q','');await a.waitForTimeout(400);
 const [dl]=await Promise.all([a.waitForEvent('download',{timeout:20000}),a.click('#j132x')]);ok(dl.suggestedFilename()==='customer-journey.xlsx','Excel export');
 await a.click('[data-j132i="c:c-work"]');await a.waitForFunction(()=>location.hash==='#admin/clients/c-work',null,{timeout:10000});ok(true,'a client card opens the client page');
 await a.evaluate(()=>location.hash='#admin/journey');await a.waitForSelector('[data-j132i="r:r4"]');await a.click('[data-j132i="r:r4"]');
 await a.waitForFunction(()=>location.hash==='#admin/requests',null,{timeout:10000});ok(await a.evaluate(()=>RQ125.q==='RQ-2026-0004'),'a request card opens the requests page filtered on its number');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 // a manager of a client project (not the platform) sees neither the strip nor the page
 const c2=await br.newContext({ignoreHTTPSErrors:true});await c2.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await c2.exposeFunction('__mockCall',j=>M.handle(j));await c2.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await c2.addInitScript({path:B+'/mock-client.js'});
 const o=await c2.newPage();await o.goto(U+'#login');await o.waitForSelector('#em');await o.fill('#em','admin@x.com');await o.fill('#pw','adminpass');await o.click('button[type=submit]');await o.waitForSelector('.app-sidebar',{timeout:60000});
 await o.evaluate(()=>location.hash='#admin');await o.waitForSelector('.nv-ph');await o.waitForTimeout(800);
 ok(!(await o.$('#j132s'))&&!(await o.$('a[href="#admin/journey"]')),'an owner of a client project sees no strip and no link');
 await o.evaluate(()=>location.hash='#admin/journey');await o.waitForTimeout(600);ok(!(await o.$('#j132'))&&/لفريق المنصة/.test(await o.textContent('body')),'opening the page directly says it is for the platform team');
 await br.close()})().catch(e=>{console.error(e);process.exit(1)});
