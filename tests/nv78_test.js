// NV78: tax invoices, payments, payment plans (platform owner), the public #invoice/<token> page and the onboarding wizard — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const prompts=[];
 const mk=async(vw)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vw||{width:1280,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>{if(d.type()==='prompt'){d.accept(prompts.shift()??'سبب الاختبار')}else d.accept()});return {ctx,p}};
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const signIn=async(p,em,pw,sel)=>{await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector(sel)};
 const S1=await mk();const a=S1.p;await signIn(a,'sys@x.com','syspass','#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const day=864e5,iso=d=>new Date(Date.now()+d*day).toISOString(),ymd=d=>iso(d).slice(0,10);
 const CID='78787878-7878-7878-7878-787878787878';
 M.clients.push({id:CID,name:'شركة الأفق للمرافق',contact_name:'سعد',email:'saad@ufuq.test',cc:[],portal_url:'https://portal.example/index.html',project_url:'https://ufuq.supabase.co',plan:'yearly',status:'active',mail_status:'sent',provisioned_at:iso(-1),starts_at:iso(0),ends_at:iso(364),grace_days:7,max_schools:80});
 M.ct.contracts.push({id:'ct-78',no:'CT-2027-0078',client_id:CID,status:'accepted',accepted_at:iso(0),terms:{plan:'yearly',starts_at:ymd(0),ends_at:ymd(364),fee:12000,vat_pct:15,vat:1800,total:13800,payment_schedule:'ربع سنوي'},token:'d'.repeat(64),expires_at:iso(10),created_at:iso(-1)});
 // ---- the page lives in «إدارة المنصة»; nothing is issued before the seller VAT number
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('[data-nv72="plat"]');
 ok(await a.$eval('a[href="#admin/billing"]',e=>!!e.closest('[data-g="plat"]')),'«الفواتير والمدفوعات» is in the platform group of the sidebar');
 ok(await a.$$eval('.sidebar-menu [data-nv72]',x=>x.map(h=>h.dataset.nv72).join('|'))==='plat|prep|work|deliver|sys','NV79: the sidebar starts with «البيع وإنشاء المشاريع», then preparation');
 ok(await a.$$eval('.sidebar-menu li[data-g="plat"] > a.nav-link',x=>x.map(e=>e.getAttribute('href')).join('|'))==='#admin/leads|#admin/clients|#admin/pprojects|#admin/contracts|#admin/billing','NV79: the first group holds only leads, clients, contracts and billing');
 ok(!(await a.$('.app-content a[href="#admin/clients"].nav-link, .app-content [href="#admin/clients"]')),'NV79: clients is not a settings tab any more');
 await a.evaluate(()=>location.hash='#admin/clients?ct=tpl');await a.waitForSelector('#c96 #tp_title');ok(await a.$eval('a[href="#admin/contracts"]',e=>e.classList.contains('active'))&&await a.evaluate(()=>location.hash)==='#admin/contracts?t=tpl','NV79/NV96: «العقود وقوالبها» (also the old address) opens the contracts page on the templates and is the active item');
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('[data-nv72="plat"]');
 await a.evaluate(()=>location.hash='#admin/billing');await a.waitForSelector('[data-kpi=bill78]');
 ok(await a.$eval('#b78new',b=>b.disabled)&&/ورقمه الضريبي/.test(await a.textContent('#b78')),'without the seller data the page warns and «فاتورة جديدة» is off');
 await a.click('[data-b78t=cfg]');await a.waitForSelector('#bc_vat_no');await a.fill('#bc_seller_ar','مؤسسة البائع للتقنية');await a.fill('#bc_vat_no','12345');await a.click('#bc_save');
 await a.waitForFunction(()=>!document.querySelector('#bc_err').classList.contains('d-none'));ok(/15 رقماً/.test(await a.textContent('#bc_err')),'a wrong VAT number is explained in Arabic');
 await a.fill('#bc_vat_no','300 1234 5678 9003');await a.fill('#bc_iban','SA03 8000 0000 6080 1016 7519');await a.fill('#bc_bank','مصرف الراجحي');await a.click('#bc_save');await a.waitForFunction(()=>!document.querySelector('.alert-warning .bi-exclamation-triangle'));
 ok(M.bill.cfg.vat_no==='300123456789003'&&M.bill.cfg.iban==='SA0380000000608010167519','seller VAT number and IBAN saved without spaces');
 // ---- a tax invoice from the contract, with the buyer's VAT number
 await a.click('[data-b78t=inv]');await a.waitForSelector('#b78new:not([disabled])');await a.click('#b78new');await a.waitForSelector('#bn_c');
 await a.selectOption('#bn_c',CID);await a.selectOption('#bn_k','ct-78');
 ok(await a.inputValue('#bn_L tbody [data-l=t]')==='اشتراك Solvix — سنوية (العقد CT-2027-0078)'.replace('سنوية',await a.evaluate(()=>PLAN_L.yearly))&&await a.inputValue('#bn_L tbody [data-l=p]')==='12000','choosing the contract fills the subscription line and its fee');
 ok(/13,800\.00/.test(await a.textContent('#bn_tot')),'live totals: 12,000 + 15 % = 13,800');
 await a.fill('#bn_vat','311111111111113');await a.click('#bn_add');const rows=await a.$$('#bn_L tbody tr');await (await rows[1].$('[data-l=t]')).fill('تدريب فريق العميل');await (await rows[1].$('[data-l=q]')).fill('2');await (await rows[1].$('[data-l=p]')).fill('500');
 await a.click('#bn_go');await a.waitForSelector('[data-b78row]');const I1=M.bill.invoices[0];
 ok(I1&&I1.subtotal===13000&&I1.vat===1950&&I1.total===14950&&!I1.simplified&&I1.buyer.vat_no==='311111111111113'&&/^INV-\d{4}-00001$/.test(I1.no),'invoice issued: 13,000 + 1,950 VAT = 14,950, standard (the buyer has a VAT number) '+JSON.stringify(I1&&{t:I1.total,s:I1.simplified,no:I1.no}));
 ok(M.clients.find(c=>c.id===CID).vat_no==='311111111111113','the buyer VAT number is saved on the client');
 ok((await a.getAttribute('[data-kpi=bill78]','data-val'))==='1,14950,0,14950,0','KPIs: 1 invoice, 14,950 issued, nothing paid');
 // ---- print / PDF with the QR
 const [pop]=await Promise.all([a.context().waitForEvent('page'),a.click(`[data-b78print="${I1.id}"]`)]);await pop.waitForSelector('.inv78 .qr svg');
 const pt=await pop.textContent('.inv78');ok(/فاتورة ضريبية/.test(pt)&&!/مبسطة/.test(pt)&&pt.includes('300123456789003')&&pt.includes('311111111111113')&&pt.includes('14,950.00')&&pt.includes('SA0380000000608010167519'),'print: tax invoice with both VAT numbers, total, IBAN and the QR');
 await pop.close();
 // ---- payments: part by transfer, credit refused while paid, void, then a credit note
 await a.click(`[data-b78pay="${I1.id}"]`);await a.waitForSelector('#bp_a');await a.fill('#bp_a','5000');await a.fill('#bp_r','TRX-778');await a.click('#bp_go');
 await a.waitForFunction(id=>document.querySelector(`[data-b78row="${id}"]`)?.dataset.st==='partial',I1.id);ok(I1.paid===5000&&M.bill.payments[0].method==='bank'&&M.bill.payments[0].ref==='TRX-778','a bank transfer of 5,000 makes it «مدفوعة جزئياً»');
 ok(!(await a.$(`[data-b78cr="${I1.id}"]`)),'a part-paid invoice cannot be credited before its payment is voided');
 await a.click('[data-b78t=pay]');await a.waitForSelector('[data-b78pv]');prompts.push('حوالة مرتدة');await a.click('[data-b78pv]');await a.waitForSelector('[data-b78prow][data-st=void]');
 ok(I1.paid===0&&I1.status==='issued','voiding the payment returns the invoice to unpaid');
 await a.click('[data-b78t=inv]');await a.waitForSelector(`[data-b78cr="${I1.id}"]`);prompts.push('خطأ في عدد ساعات التدريب');await a.click(`[data-b78cr="${I1.id}"]`);
 await a.waitForFunction(id=>document.querySelector(`[data-b78row="${id}"]`)?.dataset.st==='credited',I1.id);const C1=M.bill.invoices[0];
 ok(C1.kind==='credit'&&/^CRN-\d{4}-00001$/.test(C1.no)&&C1.total===14950&&C1.ref_id===I1.id,'a credit note CRN for the same amount cancels it (the invoice is kept)');
 ok((await a.$$('[data-b78row]')).length===2,'both the invoice and the credit note are listed');
 // ---- payment plan generated from the contract
 await a.click('[data-b78t=plan]');await a.waitForSelector('#b78gen');await a.selectOption('#b78pc',CID);await a.waitForSelector('#b78gen');await a.selectOption('#b78k','ct-78');await a.selectOption('#b78f','quarterly');await a.click('#b78gen');
 await a.waitForSelector('#b78G');ok((await a.$$('#b78G tbody tr')).length===4&&(await a.getAttribute('[data-b78sum]','data-b78sum'))==='12000','quarterly plan: 4 payments that add up to the contract fee');
 await a.click('#b78psave');await a.waitForSelector('[data-b78pl]');ok(M.bill.plans.filter(p=>p.client_id===CID).length===4&&M.bill.plans[0].amount===3000,'plan saved (4 × 3,000)');
 ok(await a.$eval('[data-b78pl]',r=>r.classList.contains('b78-due')),'the first payment, due today, is highlighted');
 await a.click('[data-b78pi]');await a.waitForSelector('[data-b78pl][data-st=invoiced]');const I2=M.bill.invoices[0];
 ok(I2.total===3450&&I2.plan_id===M.bill.plans[0].id&&/^INV-\d{4}-00002$/.test(I2.no),'«إصدار فاتورتها» issues 3,000 + 15 % = 3,450 linked to the plan row');
 // ---- send by e-mail
 await a.click('[data-b78t=inv]');await a.waitForSelector(`[data-b78send="${I2.id}"]`);await a.click(`[data-b78send="${I2.id}"]`);await a.waitForFunction(()=>/أُرسلت/.test(document.body.textContent));
 const ml=M.mails.filter(m=>m.fn==='invoice-mail').pop();ok(ml&&ml.to==='saad@ufuq.test'&&ml.link.endsWith('#invoice/'+I2.token)&&!!I2.sent_at,'the private link is e-mailed to the client');
 await a.screenshot({path:B+'/shots/nv78_admin.png',fullPage:true});
 // ---- public invoice page (no account, phone width)
 M.bill.cfg.gateway=true;
 const S2=await mk({width:390,height:844});const o=S2.p;
 await o.goto(U+'#invoice/'+'0'.repeat(64));await o.waitForFunction(()=>/غير صالح/.test(document.body.textContent));ok(true,'an unknown invoice link says the link is not valid');
 await o.goto(U+'#invoice/'+I2.token);await o.waitForSelector('.inv78 .qr svg');
 const ot=await o.textContent('.ct76');ok(ot.includes('3,450.00')&&ot.includes('شركة الأفق للمرافق')&&ot.includes('SA0380000000608010167519')&&!!(await o.$('#iv78Pay')),'public page: the invoice, its QR, bank details and «ادفع الآن»');
 ok(!!I2.viewed_at,'opening the link records «فتحها العميل»');
 ok(await o.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+1),'no sideways scroll at phone width');
 await o.click('#iv78Pay');await o.waitForFunction(()=>/pay-INV/.test(location.hash));ok(M.bill.links.includes(I2.no),'«ادفع الآن» opens the gateway payment page for this invoice');
 M.bill.gwPaid[I2.token]={id:'gw-pay-1',amount:3450,method:'mada'};
 await o.goto(U+'#invoice/'+I2.token);await o.waitForSelector('.inv78 .stamp');
 ok(I2.status==='paid'&&M.bill.payments.some(p=>p.gateway_id==='gw-pay-1'&&p.method==='mada')&&!(await o.$('#iv78Pay')),'back from the gateway: the payment is verified and recorded once, the page shows «مدفوعة»');
 await o.screenshot({path:B+'/shots/nv78_public.png',fullPage:true});
 // ---- onboarding wizard on the clients page
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector(`[data-ob78="${CID}"]`);await a.click(`[data-ob78="${CID}"]`);await a.waitForSelector('[data-kpi=ob78]');
 const st=async k=>a.getAttribute(`[data-ob78s="${k}"]`,'data-done');
 ok(await st('setup')==='1'&&await st('contract')==='1'&&await st('account')==='1'&&await st('invoice')==='1'&&await st('project')==='0'&&await st('schools')==='0','wizard: setup level, accepted contract, account and first invoice done; project and buildings left');
 await a.fill('#ob_pc','UFQ-1');await a.fill('#ob_pn','مدارس القصيم');await a.click('#ob78P button');await a.waitForFunction(()=>document.querySelector('[data-ob78s=project]')?.dataset.done==='1');
 ok(M.clients.find(c=>c.id===CID).__remote.projects[0].code==='UFQ-1','the first project is created in the client database');
 const csv=B+'/shots/nv78_schools.csv';fs.writeFileSync(csv,'\ufeffBuilding Identifier,اسم المبنى,المحافظة,Latitude,Longitude\nB-101,مدرسة النخيل,بريدة,26.33,43.97\nB-102,,عنيزة,,\nB-103,مدرسة الريان,الرس,,\n');
 const [fc]=await Promise.all([a.waitForEvent('filechooser'),a.click('[data-ob78a=schools]')]);await fc.setFiles(csv);
 await a.waitForFunction(()=>/لم تُستورد|الصف/.test((document.querySelector('#ob_sr')||{}).textContent||''));
 const R=M.clients.find(c=>c.id===CID).__remote;ok(R.schools.length===2&&R.schools[0].project_id==='proj-1'&&R.schools[0].lat===26.33,'buildings file: 2 imported into the project, coordinates read');
 ok(/الصف 3/.test(await a.textContent('#ob_sr')),'the row without a name is reported with its row number');
 await a.waitForFunction(()=>document.querySelector('[data-ob78s=schools]')?.dataset.done==='1',null,{timeout:10000});
 await a.check('[data-ob78m=training]');await a.waitForFunction(()=>document.querySelector('[data-kpi=ob78]')?.dataset.val==='8,8');ok(true,'all 8 onboarding steps complete');
 await a.screenshot({path:B+'/shots/nv78_onboard.png'});
 // ---- a client owner (not the platform owner) cannot open the page
 ok(M.handle(JSON.stringify({op:'rpc',fn:'nv_billing_list',args:{},user:{id:'u-admin'}})).includes('only the platform owner'),'a client owner cannot read the invoices');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
