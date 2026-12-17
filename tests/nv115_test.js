// NV115: every person's own permissions from «المستخدمون» (by the owner, not only the system Admin) and the WhatsApp message
// after a new password / a change of role / of permissions / of an assessor's data. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async()=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1360,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.type()==='prompt'?d.accept(d.defaultValue()||'NewPass115'):d.accept());return p};
 const s=await mk();
 await s.goto(U+'#admin');await s.waitForSelector('#em');await s.fill('#em','sys@x.com');await s.fill('#pw','syspass');await s.click('button[type=submit]');await s.waitForSelector('#initCloud');await s.click('#initCloud');await s.waitForSelector('.alert-success',{timeout:60000});
 M.db.nv_staff.push({user_id:'u-crd',email:'crd@x.com',name:'منسق أول',role:'coordinator',active:true,created_at:'2026-02-01'},{user_id:'u-mgr',email:'mgr@x.com',name:'مدير أول',role:'manager',active:true,created_at:'2026-02-02'});
 M.users['crd@x.com']={id:'u-crd',pw:'crdpass11',kind:'coordinator'};
 M.db.nv_employees.push({id:'e115',number:'11501',name:'مقيم 115',email:'e115@x.com'});
 // the owner (not the system Admin)
 const a=await mk();await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','admin@x.com');await a.fill('#pw','adminpass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/employees');await a.waitForSelector('[data-p115s="u-crd"]',{timeout:20000});
 ok(!(await a.$('[data-p115s="u-admin"]')),'no button on his own row');
 ok((await a.textContent('#m84Box p.small')).includes('🔑 الصلاحيات'),'the matrix note points to the per-person button');
 await a.click('[data-p115s="u-crd"]');await a.waitForSelector('#p115 [data-k="settings"]');
 ok(await a.$eval('#p115 [data-k="settings"]',x=>!x.checked)&&await a.$eval('#p115 [data-k="delete"]',x=>x.checked),'defaults come from the coordinator title');
 ok(await a.$eval('#p115 [data-k="view"]',x=>x.disabled),'«العرض» cannot be removed');
 await a.click('#p115 [data-k="settings"]');await a.click('#p115 [data-k="delete"]');
 ok(await a.$eval('[data-kpi=p115]',x=>x.dataset.val)==='2','two permissions differ from the title');
 ok(await a.$eval('[data-k115="settings"]',x=>x.classList.contains('chg')&&x.textContent.includes('مُضافة')),'an added one is marked');
 await a.click('#p115 [data-save]');await a.waitForSelector('#cr105',{timeout:15000});
 const u=M.db.nv_staff.find(x=>x.user_id==='u-crd');ok(JSON.stringify(u.perms)==='{"settings":true,"delete":false}','saved as an override of the title only: '+JSON.stringify(u.perms));
 const t1=await a.textContent('#cr105T');ok(t1.includes('أُضيفت لك صلاحية: الإعدادات')&&t1.includes('أُزيلت منك صلاحية: الحذف')&&t1.includes('كما هي'),'the WhatsApp message lists the change, password unchanged');
 await a.fill('#cr105P','0551234567');const h=await a.getAttribute('#cr105W','href');ok(h.startsWith('https://wa.me/966551234567?text=')&&decodeURIComponent(h).includes('أُضيفت لك'),'WhatsApp link to that number with the text');
 await a.evaluate(()=>document.querySelector('#cr105W').addEventListener('click',e=>e.preventDefault(),{capture:true}));await a.click('#cr105W');await a.click('#cr105X');
 await a.waitForSelector('[data-p115s="u-crd"].btn-warning',{timeout:10000});ok((await a.textContent('[data-p115s="u-crd"]')).includes('2'),'the row shows «2 مخصّصة»');
 // back to the title's defaults
 await a.click('[data-p115s="u-crd"]');await a.waitForSelector('#p115 [data-def]');await a.click('#p115 [data-def]');await a.click('#p115 [data-save]');await a.waitForTimeout(800);
 ok(M.db.nv_staff.find(x=>x.user_id==='u-crd').perms==null,'«الرجوع لافتراضي المسمى» clears the override');
 if(await a.$('#cr105X'))await a.click('#cr105X');
 // a role change offers the message, and remembers the phone
 await a.selectOption('[data-role="u-crd"]','supervisor');await a.waitForSelector('#cr105',{timeout:15000});
 ok((await a.textContent('#cr105T')).includes('المسمى الوظيفي: المشرف'),'a role change opens the update message');
 ok(await a.$eval('#cr105P',x=>x.value)==='0551234567','the number used last time is filled in');await a.click('#cr105X');
 // a new password: the reset wording
 await a.click('[data-pw="u-crd"]');await a.waitForSelector('#cr105',{timeout:15000});const t2=await a.textContent('#cr105T');
 ok(t2.includes('كلمة مرور جديدة لحسابك')&&t2.includes('كلمة المرور الجديدة:')&&!t2.includes('تم إنشاء حسابك'),'a password reset says so');await a.click('#cr105X');
 // an assessor: permissions button and data change message
 await a.evaluate(()=>location.hash='#admin/employees?search=11501');await a.waitForSelector('[data-p115e="e115"]',{timeout:15000});
 await a.click('[data-p115e="e115"]');await a.waitForSelector('#p115 [data-k="gallery"]');await a.click('#p115 [data-k="gallery"]');await a.click('#p115 [data-save]');await a.waitForSelector('#cr105',{timeout:15000});
 ok(JSON.stringify(M.db.nv_employees.find(x=>x.id==='e115').perms)==='{"gallery":false}','the owner sets an assessor\'s field permission');await a.click('#cr105X');
 await a.evaluate(()=>location.hash='#admin/employees/e115/edit');await a.waitForSelector('input[name=name]');await a.fill('input[name=name]','مقيم 115 معدل');await a.click('form button[type=submit]');
 await a.waitForSelector('#cr105',{timeout:15000});ok((await a.textContent('#cr105T')).includes('الاسم: مقيم 115 معدل'),'editing an assessor offers the update message');await a.click('#cr105X');
 // the coordinator (no «إدارة المستخدمين») sees no button
 Object.assign(M.users['crd@x.com'],{pw:'crdpass11',kind:'coordinator'});M.db.nv_staff.find(x=>x.user_id==='u-crd').role='coordinator';
 const c=await mk();await c.goto(U+'#admin');await c.waitForSelector('#em');await c.fill('#em','crd@x.com');await c.fill('#pw','crdpass11');await c.click('button[type=submit]');await c.waitForSelector('.app-sidebar',{timeout:60000});
 await c.evaluate(()=>location.hash='#admin/employees');await c.waitForTimeout(2500);ok(!(await c.$('[data-p115s]'))&&!(await c.$('[data-p115e]')),'without «إدارة المستخدمين» no permissions buttons');
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close();
})();
