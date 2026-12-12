// NV96: «العقود وقوالبها» is its own page (#admin/contracts): every contract, filters, search, a new contract through a client picker,
// the templates tab inside the page, and the old address — never the clients page. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.type()==='prompt'?d.accept('طلب العميل تعديل البنود'):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const day=864e5,iso=d=>new Date(Date.now()+d*day).toISOString();
 const C1='51111111-1111-1111-1111-111111111111',C2='52222222-2222-2222-2222-222222222222';
 const cl=(id,name,email)=>({id,name,contact_name:'سعد',email,cc:[],portal_url:'https://portal.example/index.html',plan:'yearly',status:'active',mail_status:'sent',starts_at:iso(0),ends_at:iso(365),grace_days:7,max_schools:80,max_assets:20000,max_field:8,max_staff:3,max_projects:null,modules:null,project_url:'https://c.supabase.co',publishable_key:'sb_publishable_x'});
 M.clients.push(cl(C1,'شركة الرواد للمرافق','saad@client.test'),cl(C2,'مؤسسة النخبة','n@client.test'));
 const k=(no,cid,status,x)=>({id:'c96-'+no,no,client_id:cid,kind:'licence',status,token:'t'.repeat(63)+no.slice(-1),signer_name:'سعد',signer_email:'saad@client.test',terms:{total:11500},created_at:iso(-3),expires_at:status==='expired'?iso(-1):iso(10),...x});
 M.ct.contracts.push(k('CT-2026-0001',C1,'sent'),k('CT-2026-0002',C1,'accepted',{accepted_at:iso(-1),accepted_name:'سعد',activated_at:iso(-1)}),k('CT-2026-0003',C2,'void',{void_reason:'تعديل'}));
 await a.evaluate(()=>location.hash='#admin/contracts');await a.waitForSelector('#c96T');
 ok(!(await a.$('#clientForm'))&&!(await a.$('#clientBox')),'the page holds no clients form or list');
 ok(await a.$eval('a[href="#admin/contracts"]',e=>e.classList.contains('active')),'sidebar item «العقود وقوالبها» is active');
 ok(await a.$eval('[data-kpi=c96]',e=>e.dataset.val)==='3,1,1,0,1','cards: all, waiting, accepted, expired, void = '+await a.$eval('[data-kpi=c96]',e=>e.dataset.val));
 ok((await a.$$('#c96T [data-c96row]')).length===3&&/مؤسسة النخبة/.test(await a.textContent('#c96T'))&&/شركة الرواد/.test(await a.textContent('#c96T')),'every client\'s contracts with the client name');
 await a.click('[data-c96f=sent]');ok((await a.$$('#c96T [data-c96row]')).length===1&&await a.$eval('#c96T [data-c96row]',e=>e.dataset.st)==='sent','filter «بانتظار القبول»');
 ok(!!(await a.$('#c96T [data-ct76link]'))&&!!(await a.$('#c96T [data-c96void]')),'a waiting contract shows its link and «إلغاء العقد»');
 await a.click('[data-c96f=all]');await a.fill('#c96Q','النخبة');await a.waitForFunction(()=>document.querySelectorAll('#c96T [data-c96row]').length===1);ok(await a.$eval('#c96Q',e=>document.activeElement===e),'search narrows the list and keeps the focus');
 await a.fill('#c96Q','');await a.waitForFunction(()=>document.querySelectorAll('#c96T [data-c96row]').length===3);
 await a.click('[data-c96void="c96-CT-2026-0001"]');await a.waitForFunction(()=>document.querySelector('[data-kpi=c96]')?.dataset.val==='3,0,1,0,2');ok(M.ct.contracts.find(x=>x.no==='CT-2026-0001').status==='void','void with a reason');
 // new contract: pick the client, then the contract window
 await a.click('#c96New');await a.waitForSelector('#c96PickDlg [data-c96p]');await a.fill('#c96PQ','الرواد');ok((await a.$$('#c96PickDlg [data-c96p]')).length===1,'the client picker searches by name');
 await a.click(`[data-c96p="${C1}"]`);await a.waitForSelector('#ct76Dlg #ct_fee');ok(await a.inputValue('#ct_smail')==='saad@client.test','the NV76 contract form opens for the chosen client');
 await a.fill('#ct_fee','5000');await a.click('#ct_go');await a.waitForSelector('#ct76Dlg #ct_out [data-ct76link]');
 await a.evaluate(()=>bootstrap.Modal.getInstance(document.getElementById('ct76Dlg')).hide());await a.waitForFunction(()=>document.querySelectorAll('#c96T [data-c96row]').length===4);ok(true,'the list is read again when the window closes (4 contracts)');
 // templates tab
 await a.click('[data-c96t=tpl]');await a.waitForSelector('#c96 #tp_title');ok(await a.evaluate(()=>location.hash==='#admin/contracts?t=tpl'&&!document.getElementById('ct76Tpl')),'templates open inside the page, not in a window');
 await a.fill('#tp_title','اتفاقية ترخيص — نسخة الصفحة');await a.click('#tp_save');await a.waitForFunction(()=>/الإصدار 2/.test(document.body.textContent));ok(M.ct.templates.filter(t=>t.code==='licence').length===2&&!!(await a.$('#c96 #tp_title')),'saving a template makes a new version and stays on the page');
 // old address
 await a.evaluate(()=>location.hash='#admin/clients?ct=tpl');await a.waitForFunction(()=>location.hash==='#admin/contracts?t=tpl');await a.waitForSelector('#c96 #tp_title');ok(true,'the old address opens the new page');
 ok(!errs.length,'no page errors'+(errs.length?' '+errs.join(' | '):''));await br.close()})().catch(e=>{console.error(e);process.exit(1)});
