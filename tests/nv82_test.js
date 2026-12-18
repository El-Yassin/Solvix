// NV82: the client profile (#admin/clients/<id>) — data, attached documents archive, contracts, invoices, history — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const prompts=[];
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>{if(d.type()==='prompt')d.accept(prompts.shift()??'سبب');else d.accept()});
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const CID='82828282-8282-8282-8282-828282828282',iso=d=>new Date(Date.now()+d*864e5).toISOString();
 M.clients.push({id:CID,name:'شركة الملفات',contact_name:'منى',email:'mona@files.test',cc:['fin@files.test'],portal_url:'https://p.example/index.html',project_url:'https://t82.supabase.co',plan:'yearly',status:'active',mail_status:'sent',provisioned_at:iso(-5),starts_at:iso(-5),ends_at:iso(360),grace_days:7,max_schools:50,vat_no:'300000000000003',logos:{owner:'data:image/png;base64,iVBORw0KGgo=',names:{owner:'وزارة التعليم'}}});
 M.ct.contracts.push({id:'ct-82',no:'CT-2027-0082',client_id:CID,status:'accepted',accepted_at:iso(-4),accepted_name:'منى',signer_name:'منى',signer_email:'mona@files.test',terms:{starts_at:'2027-01-01',ends_at:'2027-12-31',total:23000},token:'e'.repeat(64),expires_at:iso(10),created_at:iso(-5)});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector(`[data-c82="${CID}"]`);ok(true,'every client card has «📁 ملف العميل»');
 await a.click(`[data-c82="${CID}"]`);await a.waitForSelector('#c82 .c82-head');
 ok(await a.evaluate(()=>location.hash)===`#admin/clients/${CID}`,'the profile has its own address #admin/clients/<id>');
 ok((await a.textContent('#c82 .c82-head')).includes('شركة الملفات')&&!!await a.$('.c82-logos img'),'header: name, status and the client logos');
 await a.click('[data-c82t="sum"]');await a.waitForSelector('#c82b .c82-kv');
 ok((await a.textContent('#c82b')).includes('300000000000003')&&(await a.textContent('#c82b')).includes('fin@files.test'),'data tab: subscription, limits and tax data');
 // ---- documents
 await a.click('[data-c82t="docs"]');await a.waitForSelector('#c82up');ok(!!await a.$('#c82T .nv-empty'),'documents: empty state before the first upload');
 await a.selectOption('#c82k','contract');await a.fill('#c82t','العقد الموقّع');await a.fill('#c82n','نسخة موقعة ومختومة');
 await a.setInputFiles('#c82f',{name:'عقد التوريد 2027.pdf',mimeType:'application/pdf',buffer:Buffer.from('%PDF-1.4 test')});await a.click('#c82up');
 await a.waitForSelector('#c82T [data-c82f]');const d1=M.docs82[0];
 ok(d1&&d1.kind==='contract'&&d1.title==='العقد الموقّع'&&d1.name==='عقد التوريد 2027.pdf'&&d1.path.startsWith(CID+'/')&&/^[A-Za-z0-9._\/-]+$/.test(d1.path),'upload: stored under the client folder with a safe path; the Arabic file name is kept');
 ok(d1.path in M.files,'the file itself is in the storage bucket');
 await a.setInputFiles('#c82f',[{name:'po.pdf',mimeType:'application/pdf',buffer:Buffer.from('%PDF po')},{name:'letter.png',mimeType:'image/png',buffer:Buffer.from('png')}]);await a.selectOption('#c82k','po');await a.fill('#c82t','');await a.click('#c82up');
 await a.waitForFunction(()=>document.querySelectorAll('#c82T [data-c82f]').length===3);ok(true,'several files in one go');
 prompts.push('نسخة مكررة');await a.click(`[data-c82d="${M.docs82.find(f=>f.name==='po.pdf').id}"]`);await a.waitForFunction(()=>document.querySelectorAll('#c82T [data-c82f]').length===2);
 ok(M.docs82.length===3&&M.docs82.find(f=>f.name==='po.pdf').delete_reason==='نسخة مكررة','archive: hidden from the list, kept with its reason (never deleted)');
 await a.check('#c82arch');await a.waitForSelector('#c82T tr.c82-arch');ok((await a.textContent('#c82T tr.c82-arch')).includes('نسخة مكررة'),'«إظهار المؤرشفة» shows it with the reason');
 await a.click('#c82T tr.c82-arch [data-c82r]');await a.waitForFunction(()=>!document.querySelector('#c82T tr.c82-arch'));ok(!M.docs82.find(f=>f.name==='po.pdf').deleted_at,'restore');
 prompts.push('x');await a.click(`[data-c82d="${d1.id}"]`);await a.waitForTimeout(500);ok(!d1.deleted_at,'archiving needs a real reason');
 const [pop]=await Promise.all([a.waitForEvent('popup',{timeout:8000}).catch(()=>null),a.click(`[data-c82o="${d1.id}"]`)]);ok(!!pop,'«فتح» opens the PDF');if(pop)await pop.close();
 // ---- contracts / invoices / history
 await a.click('[data-c82t="ct"]');await a.waitForSelector('#c82b table');ok((await a.textContent('#c82b')).includes('CT-2027-0082'),'contracts tab lists the client contracts');
 await a.click('[data-c82t="bill"]');await a.waitForSelector('#c82b .card');ok((await a.textContent('#c82b')).includes('لا توجد فواتير'),'invoices tab (none yet)');
 await a.click('[data-c82t="log"]');await a.waitForSelector('#c82b table');const lg=await a.textContent('#c82b');ok(lg.includes('إضافة مستند')&&lg.includes('أرشفة مستند')&&lg.includes('استرجاع مستند'),'history: uploads, archive and restore are recorded');
 await a.screenshot({path:B+'/shots/82-client-profile.png'});
 // ---- edit from the profile
 await a.click('[data-c82a="edit"]');await a.waitForFunction(()=>location.hash==='#admin/clients');await a.waitForFunction(id=>document.querySelector('#cl_id')?.value===id,CID,{timeout:15000});ok(true,'«تعديل» opens the subscription form filled with this client');
 const v=await ctx.newPage();await v.setViewportSize({width:390,height:844});await v.goto(U+'#admin/clients/'+CID);await v.waitForSelector('#c82 .c82-head',{timeout:30000});ok(await v.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'phone: no sideways scroll');
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
