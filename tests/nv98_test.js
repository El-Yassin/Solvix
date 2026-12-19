// NV98: projects under the platform owner's sales group — owners with a code, every project of every owner, a new project for a registered
// owner, its data / kind / agreement, pushed to the owner's database, filters by owner, the owner profile tab. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));let answer='سعد العتيبي';a.on('dialog',d=>d.type()==='prompt'?d.accept(answer):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const day=864e5,iso=d=>new Date(Date.now()+d*day).toISOString();
 const C1='61111111-1111-1111-1111-111111111111',C2='62222222-2222-2222-2222-222222222222';
 const cl=(id,name,ready)=>({id,name,contact_name:'سعد',email:name.length+'@client.test',cc:[],portal_url:'https://portal.example/index.html',plan:'yearly',status:'active',mail_status:'sent',starts_at:iso(0),ends_at:iso(365),grace_days:7,max_schools:80,max_assets:20000,max_field:8,max_staff:3,max_projects:null,modules:null,project_url:'https://'+id.slice(0,4)+'.supabase.co',publishable_key:'sb_publishable_x',provisioned_at:ready?iso(-5):null,created_at:ready?iso(-9):iso(-8)});
 M.clients.push(cl(C1,'شركة الرواد للمرافق',true),cl(C2,'مؤسسة النخبة',false));
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('[data-ccode]');
 ok(await a.$$eval('.sidebar-menu li[data-g="plat"] > a.nav-link',x=>x.map(e=>e.getAttribute('href')).join('|'))==='#admin/leads|#admin/clients|#admin/pprojects|#admin/contracts|#admin/billing','sales group: leads, clients, projects, contracts, billing');
 ok(await a.$eval('.sidebar-menu a[href="#admin/clients"]',e=>e.textContent.trim()==='العملاء'),'«العملاء وإنشاء مشاريعهم» renamed «العملاء»');
 ok(!(await a.$('.sidebar-menu a[href="#admin/projects"]')),'no second «المشاريع» in the preparation group for the platform owner');
 ok((await a.$$eval('[data-ccode]',x=>x.map(e=>e.textContent.trim()).sort().join(',')))==='CL-0001,CL-0002','every owner card shows its code');
 // new project
 await a.evaluate(()=>location.hash='#admin/pprojects');await a.waitForSelector('#pp98New');ok(!!(await a.$('#pp98B .text-center, #pp98B'))&&/لا توجد مشاريع/.test(await a.textContent('#pp98B')),'empty projects page');
 await a.click('#pp98New');await a.waitForSelector('#pn_c');await a.fill('#pn_name','حصر مدارس الرياض');await a.click('#pn_go');
 ok(await a.isVisible('#pn_err')&&/المالك/.test(await a.textContent('#pn_err')),'a project needs a registered owner');
 await a.fill('#pn_cq','CL-0001');ok(await a.$$eval('#pn_c option',o=>o.filter(x=>x.value&&!x.hidden).length)===1,'owner search by code');
 await a.selectOption('#pn_c',C1);await a.waitForFunction(()=>document.querySelector('#pn_code').value==='CL-0001-P01');ok(await a.$eval('#pn_code',e=>e.readOnly),'NV147: the code is shown read-only from the owner code (CL-0001-P01)');await a.check('[name=pn_kind][value=validation]');await a.fill('#pn_s','2027-01-01');await a.click('#pn_go');
 await a.waitForSelector('[data-pa98="approver"]');const R=M.p98.reg[0];
 ok(R&&R.client_id===C1&&R.kind==='validation'&&R.code==='CL-0001-P01','the project is saved for the owner with its kind');
 ok(await a.evaluate(()=>/^#admin\/pprojects\/[0-9a-f-]{36}\?t=agr$/.test(location.hash))&&R.sync_status==='ok'&&M.p98.remote[C1][0].kind==='validation','opens on its agreement; pushed to the owner database');
 ok(/CL-0001/.test(await a.textContent('#pp98P .pp-head')),'the project page names the owner and its code');
 // agreement
 await a.fill('[data-pa="approver.name"]','م. خالد');await a.fill('[data-pa="scope.incl"]','التكييف\nالكهرباء');await a.fill('[data-pa="owner.rep"]','سعد');
 ok(await a.$eval('#pa98Agree',b=>b.disabled),'approve disabled until the six items are agreed');
 for(const k of ['approver','levels','scope','kind','owner'])await a.check(`[data-pok=${k}]`);await a.click('#pa98Save');await a.waitForFunction(()=>document.querySelector('[data-kpi=pp98agr]')?.dataset.val==='5,6');
 ok(R.agreement.approver.name==='م. خالد'&&R.agreement.scope.incl.includes('الكهرباء')&&!R.agreement.agreed_at,'agreement saved (5 of 6, not approved)');
 await a.check('[data-pok=other]');await a.click('#pa98Agree');await a.waitForFunction(()=>/معتمد/.test(document.querySelector('[data-kpi=pp98agr]')?.parentElement.textContent||''));
 ok(R.agreement.agreed_by==='سعد العتيبي'&&M.p98.remote[C1][0].agreement.agreed_by==='سعد العتيبي','agreement approved and pushed to the owner database');
 await a.click('[data-pp98t=data]');await a.waitForSelector('#pd98F');ok(await a.$$eval('[name=pd_kind]',x=>x.every(e=>e.disabled)),'after approval the kind cannot change');
 await a.selectOption('#pd_st','paused');await a.click('#pd_go');await a.waitForFunction(()=>/موقوف/.test(document.querySelector('#pp98P .pp-head')?.textContent||''));ok(R.status==='paused'&&M.p98.remote[C1][0].status==='paused','editing the project data is pushed too');
 // a second owner, not provisioned yet
 await a.evaluate(()=>location.hash='#admin/pprojects');await a.waitForSelector('#pp98New');await a.click('#pp98New');await a.waitForSelector('#pn_c');
 await a.selectOption('#pn_c',C2);await a.fill('#pn_name','حصر النخبة');await a.click('#pn_go');await a.waitForSelector('[data-pa98="approver"]');
 ok(M.p98.reg.find(x=>x.name==='حصر النخبة').sync_status==='pending','an owner without a database: the project waits («لم يُرسل بعد»)');
 await a.evaluate(()=>location.hash='#admin/pprojects');await a.waitForSelector('#pp98T');
 ok((await a.$$('#pp98T [data-pp98row]')).length===2&&await a.$eval('[data-kpi=pp98]',e=>e.dataset.val)==='2,1,1,0,1,0','the projects table: all owners, cards '+await a.$eval('[data-kpi=pp98]',e=>e.dataset.val));
 await a.selectOption('#pp98C',C2);await a.waitForFunction(()=>document.querySelectorAll('#pp98T [data-pp98row]').length===1);ok(await a.$eval('#pp98T [data-pp98row]',e=>e.dataset.client)==='62222222-2222-2222-2222-222222222222','filter: projects of one owner');
 await a.selectOption('#pp98C','');await a.waitForFunction(()=>document.querySelectorAll('#pp98T [data-pp98row]').length===2);await a.click(`[data-pp98own="${C1}"]`);await a.waitForFunction(()=>document.querySelectorAll('#pp98T [data-pp98row]').length===1);ok(await a.inputValue('#pp98C')===C1,'clicking an owner filters its projects');
 // sync: a project made inside the owner database
 M.p98.remote[C1].push({id:'inside-1',code:'LOCAL-7',name:'مشروع داخلي',kind:'baseline',status:'active'});await a.click('#pp98Sync');await a.waitForFunction(()=>document.querySelectorAll('#pp98T [data-pp98row]').length===2);
 ok(M.p98.reg.some(x=>x.remote_id==='inside-1'&&x.client_id===C1),'sync reads projects made inside the owner database');
 // owner profile
 await a.evaluate(c=>location.hash='#admin/clients/'+c,C1);await a.waitForSelector('[data-c82code]');ok(await a.$eval('[data-c82code]',e=>e.dataset.val)==='CL-0001','owner profile shows the code');
 answer='RWD';await a.click('[data-c82code]');await a.waitForFunction(()=>document.querySelector('[data-c82code]')?.dataset.val==='RWD');ok(M.clients.find(c=>c.id===C1).code==='RWD','the owner code is edited from the profile');
 await a.click('[data-c82t=proj]');await a.waitForSelector('#c98T');ok((await a.$$('#c98T [data-c98p]')).length===2&&/RWD/.test(await a.textContent('#c82')),'the profile lists the owner projects');
 ok(!errs.length,'no page errors'+(errs.length?' '+errs.join(' | '):''));await br.close()})().catch(e=>{console.error(e);process.exit(1)});
