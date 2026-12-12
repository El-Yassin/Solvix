// NV76: contracts accepted electronically — provider templates / contracts on the clients page and the public #contract/<token> page — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];
 const mk=async(vw)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vw||{width:1280,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.type()==='prompt'?d.accept('العميل طلب تعديل البنود'):d.accept());return {ctx,p}};
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const signIn=async(p,em,pw,sel)=>{await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector(sel)};
 const S1=await mk();const a=S1.p;await signIn(a,'sys@x.com','syspass','#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const day=864e5,iso=d=>new Date(Date.now()+d*day).toISOString();
 const CID='44444444-4444-4444-4444-444444444444';
 M.clients.push({id:CID,name:'شركة الرواد للمرافق',contact_name:'سعد',email:'saad@client.test',cc:[],portal_url:'https://portal.example/index.html',plan:'yearly',status:'contract',mail_status:'pending',starts_at:iso(0),ends_at:iso(365),grace_days:7,max_schools:80,max_assets:20000,max_field:8,max_staff:3,max_projects:null,modules:null,project_url:'https://c.supabase.co',publishable_key:'sb_publishable_x'});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector(`[data-ct76="${CID}"]`);
 ok(/بانتظار إنشاء العقد/.test(await a.textContent(`[data-ct76line="${CID}"]`)),'a client saved before its contract shows «بانتظار إنشاء العقد»');
 ok(!!(await a.$('#cl_defer'))&&!!(await a.$('#ct76TplBtn')),'clients page: «انتظار قبول العقد» option and the templates button');
 // ---- create with «defer» sends defer:true
 await a.fill('#cl_name','عميل مؤجل');await a.fill('#cl_contact_name','ماجد');await a.fill('#cl_email','m@client.test');await a.fill('#cl_ends_at','2027-12-31');await a.fill('#cl_project_url','https://d.supabase.co');await a.fill('#cl_publishable_key','sb_publishable_y');await a.fill('#cl_service_key','sb_secret_y');
 await a.check('#cl_defer');await a.click('#clientSave');await a.waitForFunction(()=>/بانتظار قبول العقد/.test(document.body.textContent));
 const cr=M.mails.filter(m=>m.fn==='client-manager'&&m.body.action==='create').pop();ok(cr&&cr.body.defer===true,'create with the option sends defer:true to client-manager');
 // ---- templates: a save makes a new version
 await a.waitForSelector('#ct76TplBtn');await a.click('#ct76TplBtn');await a.waitForSelector('#c96 #tp_title');ok(await a.evaluate(()=>location.hash)==='#admin/contracts?t=tpl'&&!(await a.$('#clientForm')),'NV96: the templates button opens the contracts page (no clients page)');ok(await a.inputValue('#tp_code')==='licence'&&await a.$eval('#tp_code',e=>e.readOnly),'template editor opens on the active template (code locked)');
 await a.fill('#tp_title','اتفاقية ترخيص — الإصدار المعدّل');await a.click('#tp_save');await a.waitForFunction(()=>/الإصدار 2/.test(document.body.textContent));
 const tv=M.ct.templates.filter(t=>t.code==='licence');ok(tv.length===2&&tv[1].active&&!tv[0].active&&tv[1].version===2,'saving creates version 2 and stops version 1');
 await a.evaluate(()=>location.hash='#admin/clients');
 // ---- new contract
 await a.click(`[data-ct76="${CID}"]`);await a.waitForSelector('#ct_fee');
 ok(await a.inputValue('#ct_sname')==='سعد'&&await a.inputValue('#ct_smail')==='saad@client.test'&&await a.inputValue('#ct_max_schools')==='80','new contract form is prefilled from the client');
 await a.fill('#ct_fee','10000');await a.fill('#ct_scap','المدير العام');await a.fill('#ct_smob','0501234567');await a.selectOption('#ct_pm','sadad');
 ok(/1,500\.00/.test(await a.textContent('#ct_tot'))&&/11,500\.00/.test(await a.textContent('#ct_tot')),'live VAT 15 % and total: '+await a.textContent('#ct_tot'));
 await a.click('#ct_go');await a.waitForSelector('#ct76Dlg #ct_out [data-ct76link]');
 const K=M.ct.contracts[0];ok(K&&K.terms.total===11500&&K.terms.vat===1500&&K.terms.payment_method==='sadad'&&K.signer_email==='saad@client.test'&&K.terms.max_schools===80,'contract stored with the order form '+JSON.stringify({total:K&&K.terms.total,pm:K&&K.terms.payment_method}));
 const link=await a.inputValue('#ct76Dlg #ct_out [data-ct76link]');ok(link.endsWith('#contract/'+K.token),'the private link is shown to copy / send');
 ok(await a.$eval('#ct76Dlg a[href^="https://wa.me/"]',e=>e.href.includes('966501234567')),'WhatsApp goes to the signatory mobile');
 ok((await a.$$('#ct76T [data-ct76row]')).length===1&&/بانتظار القبول/.test(await a.textContent('#ct76T')),'the contract list shows it waiting for acceptance');
 await a.screenshot({path:B+'/shots/nv76_admin.png'});
 // ---- public page (no account)
 const S2=await mk({width:390,height:844});const o=S2.p;
 await o.goto(U+'#contract/'+'0'.repeat(64));await o.waitForFunction(()=>/غير صالح/.test(document.body.textContent));ok(true,'an unknown link says the link is not valid');
 await o.goto(U+'#contract/'+K.token);await o.waitForSelector('[data-kpi=ct76][data-val=sent]');
 const txt=await o.textContent('.ct76');ok(txt.includes('شركة الرواد للمرافق')&&txt.includes('11,500.00')&&txt.includes('سداد')&&txt.includes(K.text_hash),'public page: customer, total, payment method and the text fingerprint');
 ok(!!K.viewed_at,'opening the page records «فُتح»');
 await o.click('[data-ct76l=en]');ok(await o.isVisible('[data-doc=en]')&&!(await o.isVisible('[data-doc=ar]'))&&/Total incl\. VAT/.test(await o.textContent('[data-doc=en]')),'English tab shows the English text and order form');await o.click('[data-ct76l=ar]');
 ok(await o.$eval('#ct76Otp',b=>b.disabled),'the code cannot be requested before ticking «قرأت العقد»');
 await o.check('#ct76K');await o.click('#ct76Otp');await o.waitForSelector('#ct76Step2:not([hidden])');ok(/s\*\*\*@client\.test/.test(await o.textContent('#ct76Msg')),'the page shows the masked address the code went to');
 await o.fill('#ct76Code','000000');await o.click('#ct76Ok');await o.waitForFunction(()=>/الرمز غير صحيح/.test(document.querySelector('#ct76Msg').textContent));ok(/المتبقية: 3/.test(await o.textContent('#ct76Msg')),'a wrong code is refused with the attempts left');
 await o.fill('#ct76Code','١٢٣٤٥٦');await o.click('#ct76Ok');await o.waitForSelector('#ct76Rec');
 ok(K.status==='accepted'&&K.accepted_name==='سعد'&&K.accepted_capacity==='المدير العام'&&K.accepted_hash===K.text_hash,'accepted with the name, capacity and fingerprint (Arabic digits accepted)');
 ok(M.clients.find(c=>c.id===CID).status==='active','the subscription is activated after acceptance');
 ok(!(await o.$('#ct76Form'))&&/تم التفعيل/.test(await o.textContent('#ct76Rec')),'the page now shows the acceptance record, no form');
 await o.screenshot({path:B+'/shots/nv76_public.png',fullPage:true});
 ok(await o.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+1),'no sideways scroll at phone width');
 await o.reload();await o.waitForSelector('#ct76Rec');ok(true,'reopening the link shows the record');
 // ---- provider sees acceptance; a second contract is voided
 await a.evaluate(()=>bootstrap.Modal.getInstance(document.getElementById('ct76Dlg')).hide());await a.waitForFunction(()=>!document.getElementById('ct76Dlg'));
 await a.evaluate(()=>vClients());await a.waitForSelector(`[data-ct76line="${CID}"]`);ok(/مقبول/.test(await a.textContent(`[data-ct76line="${CID}"]`)),'client card shows the contract accepted');
 await a.click(`[data-ct76="${CID}"]`);await a.waitForSelector('#ct_fee');await a.fill('#ct_fee','500');await a.click('#ct_go');await a.waitForFunction(()=>document.querySelectorAll('#ct76T [data-ct76row]').length===2);
 const K2=M.ct.contracts[1];await a.click(`[data-ct76void="${K2.id}"]`);await a.waitForFunction(id=>document.querySelector(`[data-ct76row="${id}"]`)?.dataset.st==='void',K2.id);
 ok(K2.status==='void'&&K2.void_reason==='العميل طلب تعديل البنود','void with a reason');
 await o.goto(U+'#contract/'+K2.token);await o.waitForSelector('[data-kpi=ct76][data-val=void]');ok(!(await o.$('#ct76Form')),'a voided contract cannot be accepted');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
