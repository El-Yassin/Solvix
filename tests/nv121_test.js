// NV121: sidebar opened by job title, planned buildings first in the field, «الإجراء التالي» on the dashboard — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1360,height:900},acceptDownloads:true});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));let answer='';a.on('dialog',d=>d.type()==='prompt'?d.accept(answer):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 // (1) sidebar by title: the system Admin sees prep / deliver folded the first time
 await a.waitForSelector('.app-sidebar [data-nv72=work]');
 ok(await a.$('[data-nv72=prep].shut')&&await a.$('[data-nv72=deliver].shut')&&!(await a.$('[data-nv72=work].shut')),'system Admin: «الحصر والتدقيق» open, preparation and delivery folded the first time');
 await a.click('[data-nv72=prep]');await a.waitForSelector('[data-nv72=prep]:not(.shut)');await a.reload();await a.waitForSelector('[data-nv72=prep]');
 ok(!(await a.$('[data-nv72=prep].shut')),'what he opens himself stays open (the title default is applied only once)');
 // (3) next action: hide «ابدأ هنا» then the card shows
 await a.evaluate(()=>location.hash='#admin');await a.waitForSelector('.nv-ph');
 if(await a.$('#s116 [data-s116x]')){await a.click('#s116 [data-s116x]')}
 await a.evaluate(()=>{location.hash='#admin/x';setTimeout(()=>location.hash='#admin',50)});await a.waitForSelector('#n121',{timeout:15000});
 ok(/الإجراء التالي/.test(await a.textContent('#n121')),'«⏭️ الإجراء التالي» shows once «ابدأ هنا» is hidden');
 ok(!!(await a.$('#n121 a[href="#admin/approvals"]')),'it links to the approvals');
 // (2) field: planned buildings first
 for(let i=1;i<=3;i++)M.db.nv_schools.push({id:'s121'+i,ident:'S121-'+i,moe:'121'+i,name:'مبنى 121-'+i,city:'بريدة',status:'active'});
 M.db.nv_employees.push({id:'e1211',number:'12101',name:'مقيم 121',user_id:'u-T121'});M.users['t121@x.com']={id:'u-T121',pw:'techpass',kind:'tech'};
 await a.evaluate(()=>Cloud.pull());await a.waitForFunction(()=>S.schools.some(s=>s.id==='s1212')&&S.employees.some(e=>e.id==='e1211'),null,{timeout:20000});
 await a.evaluate(async()=>{await rpc99('nv_survey_save',{p_project:null,p_rows:[{school_id:'s1212',wave:'1',start_on:'2026-12-01',end_on:'2027-06-01',approver_id:'u-sys',assess:[{emp:'e1211',cats:[]}]},{school_id:'s1213',wave:'1',start_on:'2027-02-01',end_on:'2027-06-01',approver_id:'u-sys',assess:[{emp:'e1211',cats:[]}]}],p_replace:false})});
 const ctx2=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:420,height:880}});await ctx2.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,r=>r.abort());
 await ctx2.exposeFunction('__mockCall',j=>M.handle(j));await ctx2.addInitScript({path:B+'/mock-client.js'});const f=await ctx2.newPage();f.on('pageerror',e=>errs.push('FIELD '+e.message));f.on('dialog',d=>d.accept());
 await f.goto(U+'#login');await f.waitForSelector('#em');await f.fill('#em','t121@x.com');await f.fill('#pw','techpass');await f.click('button[type=submit]');await f.waitForSelector('#screen-data',{timeout:30000});
 await f.waitForSelector('#f99Home',{timeout:15000});await f.evaluate(()=>location.hash='#school');await f.waitForSelector('#p121',{timeout:15000});
 ok(await f.getAttribute('#p121','data-kpi')==='p121'&&await f.getAttribute('#p121','data-val')==='2','his two planned buildings are listed first');
 const order=await f.$$eval('[data-p121]',L=>L.map(x=>x.dataset.p121));ok(order.join(',')==='s1212,s1213','ordered by start date: '+order.join(','));
 ok(!!(await f.$('[data-p121="s1212"].now'))&&!(await f.$('[data-p121="s1213"].now')),'the building whose dates are running now is marked');
 await f.click('[data-p121="s1212"]');await f.waitForFunction(()=>{const s=document.querySelector('#sel');return s&&s.style.display!=='none'&&/121-2/.test(s.textContent)},null,{timeout:8000}).then(()=>ok(true,'one tap selects the building'),()=>ok(false,'one tap selects the building'));
 ok(!(await f.evaluate(()=>document.querySelector('#next').disabled)),'«التالي» is enabled');
 await f.screenshot({path:B+'/shots/nv121_field.png',fullPage:true});
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
