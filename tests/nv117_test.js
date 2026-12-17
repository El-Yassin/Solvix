// NV117: UX phase 2 — data tables as cards on phones (with «📋 جدول»), the page name in the top bar, the unified wording
// («الحصر» / «الجرد الدوري»), sidebar tooltips, and the client journey on the owner's page. Mock Supabase + local mode.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const route=async ctx=>ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 // local mode, admin on a phone
 const c1=await br.newContext({viewport:{width:390,height:844}});await route(c1);const p=await c1.newPage();p.on('pageerror',e=>errs.push(e.message));p.on('dialog',d=>d.accept());
 await p.goto(U+'?local#admin');await p.waitForSelector('#em');await p.fill('#em','admin@test.com');await p.fill('#pw','secret1');if(await p.$('#pw2'))await p.fill('#pw2','secret1');await p.click('button[type=submit]');await p.waitForSelector('.app-sidebar',{timeout:60000});
 await p.goto(U+'?local#admin/schools');await p.waitForSelector('#nvt-schools tbody tr td');await p.waitForTimeout(400);
 ok(await p.$eval('#nvt-schools',e=>e.classList.contains('nv117c')),'buildings table in card mode on a phone');
 ok(await p.$eval('#nvt-schools thead',e=>getComputedStyle(e).display==='none'),'the header row is hidden in card mode');
 ok(await p.$eval('#nvt-schools tbody tr:first-child td:nth-child(2)',e=>!!e.dataset.l),'each cell carries its column name');
 ok(await p.evaluate(()=>document.documentElement.scrollWidth<=390),'no sideways scroll on the page');
 ok((await p.textContent('[data-nv117t]')).trim()==='المباني','the page name in the top bar');
 await p.click('#nvt-schools [data-nv117sw]');await p.waitForTimeout(300);ok(await p.$eval('#nvt-schools',e=>!e.classList.contains('nv117c')),'«📋 جدول» brings the table back');
 await p.click('#nvt-schools [data-nv117sw]');await p.waitForTimeout(300);ok(await p.$eval('#nvt-schools',e=>e.classList.contains('nv117c')),'and «🗂️ بطاقات» the cards');
 await p.setViewportSize({width:1366,height:900});await p.waitForTimeout(300);ok(await p.$eval('#nvt-schools thead',e=>getComputedStyle(e).display!=='none'),'a desktop keeps the table');
 const nav=await p.$$eval('.app-sidebar a.nav-link',a=>a.map(x=>x.textContent.trim()+'|'+(x.title||'')));
 ok(nav.some(x=>x.startsWith('أعمال الحصر'))&&nav.some(x=>x.startsWith('اعتماد الحصر'))&&!nav.some(x=>/أعمال الجرد|اعتماد الجرد/.test(x)),'sidebar says «الحصر» for collecting');
 ok(nav.some(x=>x==='خطة الحصر والفرق|خطة الحصر والفرق')&&nav.some(x=>x.startsWith('الجرد الدوري والمطابقة')),'shorter labels with a tooltip');
 // field wording
 const c2=await br.newContext({viewport:{width:390,height:844}});await route(c2);const t=await c2.newPage();t.on('pageerror',e=>errs.push(e.message));
 await t.goto(U+'?local');await t.waitForSelector('#employee-id');await t.fill('#employee-id','22912');await t.click('button[type=submit]');await t.waitForSelector('#screen-data');
 const side=await t.textContent('#nv52Side');ok(side.includes('حصر أصل جديد')&&!side.includes('جرد أصل جديد'),'field menu: «حصر أصل جديد»');
 // client journey (platform owner, mock)
 const c3=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});await route(c3);await c3.exposeFunction('__mockCall',j=>M.handle(j));await c3.addInitScript({path:B+'/mock-client.js'});
 const a=await c3.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const CID='11011011-0110-0110-0110-011011011011',iso=d=>new Date(Date.now()+d*864e5).toISOString();
 M.clients.push({id:CID,name:'Solvix Test122026',code:'CL-0110',contact_name:'مالك الاختبار',email:'solvix2030@x.com',cc:[],portal_url:'https://p.example/index.html',project_url:'https://t110.supabase.co',publishable_key:'sb_publishable_t110',plan:'yearly',status:'active',mail_status:'sent',provisioned_at:iso(-5),remote_user_id:'11111111-0000-0000-0000-000000000110',starts_at:iso(-5),ends_at:iso(24),max_schools:20,max_staff:3,max_field:10,max_assets:10000,created_at:iso(-5),usage:{schools:1,assets:0}});
 await a.evaluate(id=>location.hash='#admin/clients/'+id,CID);await a.waitForSelector('[data-kpi=j117]',{timeout:20000});
 const j=await a.$eval('[data-kpi=j117]',e=>e.dataset.val);ok(/^\d,6$/.test(j)&&+j[0]>=3,'client journey: '+j+' steps done (client, project ready, owner signed in)');
 ok(await a.$eval('[data-s111s="pr"]',e=>e.classList.contains('done'))&&await a.$eval('[data-s111s="in"]',e=>e.classList.contains('done')),'«تجهيز المشروع» and «أول دخول للمالك» are done');
 ok(!!await a.$('[data-o110="owner"]'),'the owner page itself is still there');
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close()})();
