// NV83: end of project — stage work / view (read-only rental) / closed, the handover package, the platform owner's stage field — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];
 const mk=async()=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const signIn=async(p,em,pw,sel)=>{await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector(sel,{timeout:60000})};
 const a=await mk();await signIn(a,'sys@x.com','syspass','#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 // ---- the system Admin: stage card + handover package in «إدارة النظام»
 await a.evaluate(()=>location.hash='#admin/system');await a.waitForSelector('#e83Sys');ok(await a.$$eval('#e83s option',x=>x.map(o=>o.value).join(','))==='work,view,closed','system page: stage select work / view / closed');
 ok(!!await a.$('#ho83 [data-ho83="full"]')&&!!await a.$('#ho83 [data-ho83="done"]'),'handover package card for the Admin');
 M.sub.ends_at=new Date(Date.now()+30*864e5).toISOString();
 await a.selectOption('#e83s','view');await a.click('#e83go');await a.waitForFunction(()=>true);await a.waitForTimeout(800);ok(M.sub.stage==='view'&&M.subLog?.length!==0,'the Admin moves the project to «عرض فقط»');
 // ---- the owner in «view»: banner, no writes, handover card
 const o=await mk();await signIn(o,'admin@x.com','adminpass','.app-sidebar');
 await o.waitForSelector('[data-sub="view"]');ok((await o.textContent('[data-sub="view"]')).includes('للعرض والتصدير فقط')&&!!await o.$('[data-sub="view"] [data-renew]'),'view: banner «للعرض والتصدير فقط» with «طلب تمديد فترة العرض»');
 await o.evaluate(()=>location.hash='#admin/subscription');await o.waitForSelector('#ho83');ok((await o.textContent('#subBox')).includes('عرض فقط'),'subscription page shows the stage');
 await o.click('[data-ho83="done"]');await o.waitForFunction(()=>/سُجّل استلام/.test(document.querySelector('#ho83msg')?.textContent||''));ok(!!M.sub.handover_at,'«تأكيد استلام الحزمة» records the handover');
 // ---- closed: the owner sees one notice, the Admin sees everything with a red banner
 M.sub.stage='closed';M.sub.closed_note='سُلّمت ملفات الحصر';await o.evaluate(()=>{location.hash='#admin';location.reload()});await o.waitForSelector('.e83-closed',{timeout:60000});
 ok((await o.textContent('.e83-closed')).includes('سُلّمت ملفات الحصر'),'closed: every page of the owner shows «انتهى المشروع وتم تسليمه» with the note');
 await o.evaluate(()=>location.hash='#admin/collections');await o.waitForTimeout(600);ok(!!await o.$('.e83-closed'),'closed: other pages too');
 await o.screenshot({path:B+'/shots/83-closed.png'});
 await a.evaluate(()=>{location.hash='#admin';location.reload()});await a.waitForSelector('[data-sub="closed"]',{timeout:60000});ok(!await a.$('.e83-closed'),'closed: the Admin keeps the platform with a red banner');
 M.sub.stage='work';
 // ---- the platform owner: stage in the client form and the profile card
 const CID='83838383-8383-8383-8383-838383838383';M.clients.push({id:CID,name:'شركة النهاية',contact_name:'علي',email:'ali@end.test',cc:[],portal_url:'https://p.example/index.html',project_url:'https://t83.supabase.co',plan:'yearly',status:'active',mail_status:'sent',provisioned_at:new Date().toISOString(),starts_at:new Date().toISOString(),ends_at:new Date(Date.now()+3e10).toISOString(),grace_days:7,stage:'work'});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('#cl_stage');await a.click(`[data-client-edit="${CID}"]`);await a.waitForTimeout(300);
 await a.selectOption('#cl_stage','view');await a.fill('#cl_closed_note','إيجار عرض 3 أشهر');M.mails.length=0;await a.click('#clientSave');await a.waitForTimeout(1500);
 const sv=M.mails.find(m=>m.fn==='client-manager'&&m.body.action==='save');ok(sv&&sv.body.client.stage==='view'&&sv.body.client.closed_note==='إيجار عرض 3 أشهر','client form sends the stage and the note to client-manager');
 await a.evaluate(id=>location.hash='#admin/clients/'+id,CID);await a.waitForSelector('#c82b .e83');ok((await a.textContent('#c82b .e83')).includes('عرض فقط')&&(await a.textContent('#c82b .e83')).includes('تسليم الملفات وإغلاق المشروع'),'profile: «نهاية المشروع» explains both paths and shows the current stage');
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
