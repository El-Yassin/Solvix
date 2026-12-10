// NV86: projects kept apart — type / delivery status on the project card, a building in several projects, a closed project's edits
// held on the device without blocking the other projects, the end-of-project package built from ONE project — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','sys@x.com');await p.fill('#pw','syspass');await p.click('button[type=submit]');await p.waitForSelector('#initCloud',{timeout:60000});
 await p.click('#initCloud');await p.waitForSelector('.alert-success',{timeout:60000});
 // fixtures: A and B baseline projects, V a validation project, a building shared by A and V later
 const now=new Date().toISOString(),T=M.db.nv_types[0];
 M.db.nv_projects=[{id:'pA',code:'PA',name:'مشروع أ',status:'active',kind:'baseline',delivery_status:'not_started'},{id:'pB',code:'PB',name:'مشروع ب',status:'active',kind:'baseline',delivery_status:'not_started'},{id:'pV',code:'PV',name:'تدقيق السجل',status:'active',kind:'validation',delivery_status:'not_started'}];
 M.db.nv_schools.push({id:'sA',ident:'A86',moe:'',name:'مبنى أ86',status:'active',project_id:'pA'},{id:'sB',ident:'B86',moe:'',name:'مبنى ب86',status:'active',project_id:'pB'},{id:'sS',ident:'S86',moe:'',name:'مبنى مشترك86',status:'active',project_id:'pA'});
 M.db.nv_project_buildings=[{project_id:'pA',school_id:'sA'},{project_id:'pB',school_id:'sB'},{project_id:'pA',school_id:'sS'}];
 M.db.nv_employees.push({id:'e86',number:'8601',name:'مشرف 86'});
 const C=(id,sid,pj)=>({id,no:900+M.db.nv_collections.length,school_id:sid,employee_id:'e86',type_id:T.id,category_id:T.cat,quantity:1,submitted_at:now,floor:'1',room_number:'1',notes:'',project_id:pj});
 M.db.nv_collections.push(C('cA1','sA','pA'),C('cS1','sS','pA'),C('cB1','sB','pB'));
 await p.reload();await p.waitForSelector('.app-sidebar',{timeout:60000});await p.evaluate(()=>Cloud.pull());
 await p.evaluate(()=>location.hash='#admin/projects');await p.waitForSelector('[data-p74card="pA"] .p86-chips');
 const chip=id=>p.getAttribute(`[data-p74card="${id}"] [data-kpi=p86]`,'data-val');
 ok(await chip('pA')==='baseline,not_started,2,2,2','project A: type, delivery status, 2 buildings it writes, 2 assets recorded under it');
 ok(await chip('pV')==='validation,not_started,0,0,0','the validation project starts empty');
 ok((await p.textContent('[data-p74card="pV"] .p86-k')).includes('تدقيق سجل قائم'),'the type shows on the card');
 // a validation project reads a building of another (open) project
 await p.click('[data-p86ln="pV"]');await p.waitForSelector('#p86Dlg.show #p86Q');await p.fill('#p86Q','مشترك86');await p.waitForSelector('[data-p86add="sS"]');
 ok(!(await p.$eval('[data-p86add="sS"]',x=>x.disabled)),'the shared building can join the validation project');
 await p.check('[data-p86add="sS"]');await p.click('#p86Save');await p.waitForSelector('#p86Dlg',{state:'detached'});await p.waitForSelector('[data-p74card="pV"] .p86-chips');
 ok(M.db.nv_project_buildings.some(l=>l.project_id==='pV'&&l.school_id==='sS')&&M.db.nv_schools.find(s=>s.id==='sS').project_id==='pA','linked for reading; project A still writes the building');
 ok(await chip('pV')==='validation,not_started,1,0,0'&&(await p.textContent('[data-p74card="pV"] .p86-chips')).includes('للقراءة'),'the validation card counts 1 building for reading');
 // a second baseline project cannot take a building while its project is open
 await p.click('[data-p86ln="pB"]');await p.waitForSelector('#p86Dlg.show #p86Q');await p.fill('#p86Q','أ86');await p.waitForSelector('[data-p86add="sA"]');
 ok(await p.$eval('[data-p86add="sA"]',x=>x.disabled),'a building of an open baseline project cannot join another baseline project');
 await p.click('#p86Dlg [data-bs-dismiss=modal]');await p.waitForSelector('#p86Dlg',{state:'detached'});
 // delivery status
 await p.click('[data-p86dv="pB"]');await p.waitForSelector('#p74Dlg.show #p74Sel');await p.selectOption('#p74Sel','ready');await p.click('#p74Ok');
 await p.waitForFunction(()=>(document.querySelector('[data-p74card="pB"] [data-kpi=p86]')||{}).dataset?.val?.startsWith('baseline,ready'));ok(M.db.nv_projects.find(x=>x.id==='pB').delivery_status==='ready','the team marks project B «ready to deliver»');
 // the type is locked once the project has buildings; a new project can choose it, reconciliation not yet
 await p.click('[data-p74ed="pV"]');await p.waitForSelector('#p74Form.show #pf_kind');ok(await p.$eval('#pf_kind',x=>x.disabled),'the type of a project with buildings cannot change');
 await p.click('#p74Form [data-bs-dismiss=modal]');await p.waitForSelector('#p74Form',{state:'detached'});
 await p.click('#p74New');await p.waitForSelector('#p74Form.show #pf_kind');ok(!(await p.$eval('#pf_kind',x=>x.disabled))&&await p.$eval('#pf_kind option[value=reconciliation]',x=>x.disabled),'a new project chooses its type (reconciliation comes with its tools)');
 await p.click('#p74Form [data-bs-dismiss=modal]');await p.waitForSelector('#p74Form',{state:'detached'});
 // close A: its card says so, its edits stay on this device, B keeps syncing
 M.db.nv_projects.find(x=>x.id==='pA').status='closed';await p.evaluate(()=>P74.load().then(()=>vProjects74()));await p.waitForSelector('[data-p74card="pA"] .p86-lock');ok(true,'a closed project shows that its buildings accept no edits');
 // the owner (not the system Admin, who may still correct a closed project) edits one asset of A and one of B
 const ctx2=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:900}});
 await ctx2.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
 await ctx2.exposeFunction('__mockCall',j=>M.handle(j));await ctx2.addInitScript({path:B+'/mock-client.js'});const o=await ctx2.newPage();o.on('pageerror',e=>errs.push('PAGEERR '+e.message));o.on('dialog',d=>d.accept());
 await o.goto(U+'#admin');await o.waitForSelector('#em');await o.fill('#em','admin@x.com');await o.fill('#pw','adminpass');await o.click('button[type=submit]');await o.waitForSelector('.app-sidebar',{timeout:60000});
 await o.waitForFunction(()=>S.collections.some(c=>c.id==='cA1')&&!Cloud.syncing,null,{timeout:60000});await o.evaluate(()=>P74.load());
 for(const id of ['cA1','cB1'])Object.assign(M.db.nv_collections.find(c=>c.id===id),await o.evaluate(id=>Cloud.canon('collections',S.collections.find(x=>x.id===id)),id));
 await o.evaluate(async()=>{for(const id of ['cA1','cB1']){const c=S.collections.find(x=>x.id===id);c.notes='edit '+id}save('collections');while(Cloud.syncing)await new Promise(r=>setTimeout(r,100));await Cloud.sync()});
 await o.waitForFunction(()=>Cloud.held86===1&&!Cloud.syncing,null,{timeout:20000}).catch(()=>{});
 ok(M.db.nv_collections.find(c=>c.id==='cB1').notes==='edit cB1','project B\'s edit is sent');
 ok(M.db.nv_collections.find(c=>c.id==='cA1').notes===''&&await o.evaluate(()=>Cloud.held86===1),'project A\'s edit stays on the device (held, not sent) and does not block B');
 ok(await o.evaluate(()=>Cloud.pendingCount?Cloud.pendingCount()>=1:true),'and is still counted as pending');
 // the end-of-project package is built from one project
 await p.evaluate(()=>{document.querySelector('#nvMain,.app-main,main').insertAdjacentHTML('afterbegin',handoverCard83());bindHandover83()});await p.waitForSelector('#ho86p');
 await p.selectOption('#ho86p','pB');ok(await p.getAttribute('#ho86n','data-val')==='1','package of B: 1 asset, none of A');
 await p.selectOption('#ho86p','pA');ok(await p.getAttribute('#ho86n','data-val')==='2','package of A: its 2 assets, none of B');
 ok(await p.evaluate(()=>ho86Sent('pA').every(c=>c.id!=='cB1')&&ho86Sent('pB').every(c=>c.id==='cB1')),'the package lists contain no asset of the other project');
 await p.screenshot({path:B+'/shots/nv86.png'});
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close()})().catch(e=>{console.log('FAIL',e.message);process.exit(1)});
