// NV110: the owner page — one click in the owners table opens #admin/clients/<id> on «👤 المالك والتحكم»: owner data, project link,
// the client project's accounts (admin / title / state / last sign-in), a new password shown once, stop / enable, title change. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const prompts=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>{if(d.type()==='prompt')d.accept(prompts.shift()??'');else d.accept()});
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const CID='11011011-0110-0110-0110-011011011011',iso=d=>new Date(Date.now()+d*864e5).toISOString();
 M.clients.push({id:CID,name:'Solvix Test122026',code:'CL-0110',contact_name:'مالك الاختبار',email:'solvix2030@x.com',cc:[],portal_url:'https://p.example/index.html',project_url:'https://t110.supabase.co',publishable_key:'sb_publishable_t110',plan:'yearly',status:'active',mail_status:'sent',provisioned_at:iso(-5),remote_user_id:'11111111-0000-0000-0000-000000000110',starts_at:iso(-5),ends_at:iso(24),max_schools:20,max_staff:3,max_field:10,max_assets:10000,created_at:iso(-5),usage:{schools:1,assets:0}});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector(`#d75T tr[data-d75row="${CID}"]`);
 await a.click(`#d75T tr[data-d75row="${CID}"] td.nm`);await a.waitForSelector('[data-o110="owner"]');
 ok(await a.evaluate(()=>location.hash)===`#admin/clients/${CID}`,'one click on the owner in the table opens his page');
 const own=await a.textContent('[data-o110="owner"]');ok(own.includes('مالك الاختبار')&&own.includes('solvix2030@x.com')&&own.includes('CL-0110'),'owner card: name, e-mail, company code');
 const lk=await a.textContent('[data-o110="link"]');ok(lk.includes('?project=')&&lk.includes('CL-0110'),'project link and company code');
 ok(await a.$$eval('#o110T tbody tr',r=>r.length)===3,'the client project accounts are listed (owner, manager, field supervisor)');
 ok((await a.textContent('#o110T')).includes('المالك الأساسي')&&(await a.textContent('#o110T')).includes('مدير المشروع'),'who is the admin there is marked');
 ok(!(await a.$('[data-o110act="11111111-0000-0000-0000-000000000110"]')),'the main owner cannot be stopped from here');
 prompts.push('');await a.click('#o110T [data-o110pw="22222222-0000-0000-0000-000000000110"]');await a.waitForSelector('#pw110');
 ok((await a.textContent('[data-pw110=password]')).includes('Gen-110-pass'),'new password shown once in a send dialog');
 const pw=M.mails.filter(m=>m.body.action==='user_pw').pop();ok(pw&&pw.body.user_id==='22222222-0000-0000-0000-000000000110'&&pw.body.client_id===CID,'user_pw sent for that account of that client');
 await a.click('#pw110X');
 prompts.push('MyOwn-110!');await a.click('[data-o110="owner"] [data-o110pw]');await a.waitForSelector('#pw110');ok((await a.textContent('[data-pw110=password]')).includes('MyOwn-110!'),'a chosen password for the owner');await a.click('#pw110X');
 await a.click('[data-o110act="22222222-0000-0000-0000-000000000110"]');await a.waitForFunction(()=>document.querySelector('tr[data-o110u="22222222-0000-0000-0000-000000000110"]')?.classList.contains('off'));ok(true,'stop a management account');
 await a.selectOption('[data-o110role="22222222-0000-0000-0000-000000000110"]','coordinator');await a.waitForFunction(()=>document.querySelector('[data-o110role="22222222-0000-0000-0000-000000000110"]')?.value==='coordinator'&&!document.querySelector('[data-o110role="22222222-0000-0000-0000-000000000110"]').disabled);
 ok(M.clients.find(c=>c.id===CID).__team.find(u=>u.role==='coordinator'),'title changed');
 ok((await a.textContent('[data-o110="ctl"]')).includes('تعديل الاشتراك والأجزاء'),'the control card explains where each setting lives');
 await a.click('[data-o110edit]');await a.waitForFunction(id=>document.querySelector('#cl_id')&&document.querySelector('#cl_id').value===id,CID,{timeout:8000}).then(()=>ok(true,'«تعديل الاشتراك والأجزاء» opens the subscription form of this client'),()=>ok(false,'edit form'));
 await a.setViewportSize({width:390,height:844});await a.evaluate(id=>location.hash='#admin/clients/'+id,CID);await a.waitForSelector('[data-o110="owner"]');
 ok(await a.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+2),'no sideways scroll on a phone');
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close();
})();
