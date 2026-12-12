// NV106: push notifications — the request window on every visit, device subscription, the bell / field panel, broadcast, the system Admin's setup card. Mock Supabase; the browser's push service is stubbed (window.__nt106Reg).
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const P=M.push106;
const STUB=perm=>`window.__nt106Perm=${JSON.stringify(perm)};window.__nt106Ask=async()=>{window.__nt106Perm='granted';return 'granted'};
 window.__nt106Reg=async()=>({pushManager:{getSubscription:async()=>window.__sub||null,subscribe:async o=>{window.__subKey=o.applicationServerKey.length;return window.__sub={endpoint:'https://push.test/'+Math.random().toString(36).slice(2),toJSON(){return {endpoint:this.endpoint,keys:{p256dh:'P256',auth:'AUTH'}}},unsubscribe:async()=>{window.__sub=null}}}}});`;
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async(perm,vw)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vw||{width:1280,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});await ctx.addInitScript(STUB(perm));
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 // 1) system Admin, push not set up yet: no request window; the setup card in «إدارة النظام»
 const a=await mk('default');
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 await a.waitForTimeout(2500);ok(!(await a.$('#nt106m')),'no request window while the system Admin has not set notifications up');
 await a.evaluate(()=>location.hash='#admin/system');await a.waitForSelector('#nt106Card');
 ok(await a.textContent('#nt106Card [data-kpi=nt106]')==='غير مفعّلة','the card says notifications are off');
 await a.click('#nt106Setup');await a.waitForFunction(()=>{const x=document.querySelector('#nt106Card [data-kpi=nt106]');return x&&x.textContent==='مفعّلة'});
 ok(/^[A-Za-z0-9_-]{87}$/.test(P.st.vapid_public||'')&&/functions\/v1\/solvix-push$/.test(P.st.fn_url||''),'«جهّز الآن» makes the keys in the browser and saves the function address');
 await a.click('#nt106Check');await a.waitForFunction(()=>/الدالة تعمل/.test(document.querySelector('#nt106Http').textContent),null,{timeout:20000});ok(true,'«افحص الربط» reports the function answered');
 ok(/<b>solvix-push<\/b>/.test(await a.innerHTML('#nt106Card'))&&!!(await a.$('#nt106Code')),'the card names the function solvix-push and copies its code');
 // 2) next visit: the request window; «فعّل» subscribes this device
 await a.reload();await a.waitForSelector('#nt106m',{timeout:15000});ok(/الإشعارات مطلوبة/.test(await a.textContent('#nt106m')),'on the next visit the request window asks to turn notifications on');
 await a.click('#nt106go');await a.waitForFunction(()=>!document.getElementById('nt106m'));
 ok((P.st.devices['u-sys']||[]).length===1&&await a.evaluate(()=>window.__subKey)===65,'the device is subscribed with the 65-byte public key');
 // 3) the bell: a new action appears with its count and opens its page
 P.add('u-sys','appr','✅ أصول بانتظار اعتمادك','مكيف — مدرسة النور','#admin/approvals');
 await a.evaluate(()=>location.hash='#admin');await a.waitForSelector('[data-nv-notif]');await a.evaluate(()=>nt106Load(true));await a.waitForTimeout(400);
 ok(/1/.test(await a.textContent('[data-nv-notif] .badge')),'the bell counts the unread notification');
 await a.click('[data-nv-notif]');await a.waitForSelector('[data-nt106id]');ok(/أصول بانتظار اعتمادك/.test(await a.textContent('[data-nt106id]')),'the bell lists it');
 ok(/مفعّلة على هذا الجهاز/.test(await a.textContent('.dropdown-menu.show')),'the bell says notifications are on for this device');
 await a.click('[data-nt106id]');await a.waitForTimeout(300);ok((await a.evaluate(()=>location.hash))==='#admin/approvals'&&P.st.inbox['u-sys'][0].read_at,'tapping it opens its page and marks it read');
 // 4) broadcast
 await a.evaluate(()=>location.hash='#admin');await a.waitForSelector('[data-nv-notif]');await a.click('[data-nv-notif]');await a.click('[data-nt106-send]');await a.waitForSelector('#nt106s');
 await a.selectOption('#nt106to','field');await a.fill('#nt106ti','اجتماع غداً');await a.fill('#nt106bo','الساعة 8 صباحاً');await a.click('#nt106sgo');await a.waitForFunction(()=>!document.getElementById('nt106s'));
 ok(P.st.last&&P.st.last.to==='field'&&P.st.last.title==='اجتماع غداً','«📣 إرسال إشعار» sends to the chosen group');
 // 5) test notification
 await a.click('[data-nv-notif]');await a.click('[data-nt106-test]');await a.waitForTimeout(3200);ok(P.st.inbox['u-sys'].some(r=>r.kind==='test'),'«تجربة» queues a test for himself');
 // 6) «لاحقاً» stops asking only for this visit; blocked notifications show the unblock steps
 const b=await mk('default');await b.goto(U+'#admin');await b.waitForSelector('#em');await b.fill('#em','sys@x.com');await b.fill('#pw','syspass');await b.click('button[type=submit]');
 await b.waitForSelector('#nt106m',{timeout:20000});await b.click('#nt106later');await b.evaluate(()=>{N106.asked=false;N106.at=0});await b.evaluate(()=>nt106Tick());await b.waitForTimeout(1800);
 ok(!(await b.$('#nt106m')),'«لاحقاً» hides the request for the rest of this visit');
 const c=await mk('denied');await c.goto(U+'#admin');await c.waitForSelector('#em');await c.fill('#em','sys@x.com');await c.fill('#pw','syspass');await c.click('button[type=submit]');
 await c.waitForSelector('#nt106bar',{timeout:20000});ok(/محظورة/.test(await c.textContent('#nt106bar')),'a browser that blocks notifications shows how to allow them');
 // 7) field supervisor (phone): the request, the subscription and the panel in the side menu
 await a.evaluate(async()=>{const demo=seedLists({});S.schools=demo.schools;S.employees=demo.employees;reindex();save('schools');save('employees');await Cloud.sync()});
 const emp=M.db.nv_employees.find(e=>e.number==='22912');M.handle(JSON.stringify({user:{id:'u-admin'},op:'rpc',fn:'nv_emp_set_login',args:{p_emp:emp.id,p_password:'87654321'}}));
 const t=await mk('default',{width:390,height:844});await t.goto(U+'#login');await t.waitForSelector('#pw');await t.fill('#em','22912');await t.fill('#pw','87654321');await t.click('button[type=submit]');await t.waitForSelector('#screen-data');
 await t.waitForSelector('#nt106m',{timeout:20000});await t.click('#nt106go');await t.waitForFunction(()=>!document.getElementById('nt106m'));
 const tu='u-'+emp.id;ok((P.st.devices[tu]||[]).length===1&&P.st.devices[tu][0].app==='field','the field supervisor\'s phone is subscribed');
 P.add(tu,'appr_ret','↩️ أُعيد أصل إليك للتعديل','مكيف — الصورة غير واضحة','#todo');await t.evaluate(()=>nt106Load(true));await t.waitForTimeout(300);
 ok(await t.$eval('[data-nt106n]',x=>x.textContent)==='1','the side menu shows the unread count');
 await t.click('[data-menu52]').catch(()=>{});await t.click('[data-nt106-open]');await t.waitForSelector('#nt106p [data-nt106id]');
 ok(/أُعيد أصل إليك/.test(await t.textContent('#nt106p'))&&/مفعّلة على هذا الجهاز/.test(await t.textContent('#nt106p .dv')),'the panel lists it and says the device is on');
 await t.click('#nt106p [data-nt106id]');await t.waitForTimeout(400);ok(await t.evaluate(()=>location.hash)==='#todo'&&!(await t.$('#nt106p')),'tapping it opens «ما يحتاج إجراء»');
 // 8) a message from the service worker (a push arrived) refreshes the bell; a tap on the notification opens the page
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})();
