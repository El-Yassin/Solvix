// NV148: delete buttons for a registry project and an owner, with the refusals. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const day=864e5,iso=d=>new Date(Date.now()+d*day).toISOString();
 const C1='61111111-1111-1111-1111-111111111111',C2='62222222-2222-2222-2222-222222222222';
 const cl=(id,name,ready)=>({id,name,contact_name:'سعد',email:name.length+'@client.test',cc:[],portal_url:'https://portal.example/index.html',plan:'yearly',status:'active',mail_status:'sent',starts_at:iso(0),ends_at:iso(365),grace_days:7,max_schools:80,max_assets:20000,max_field:8,max_staff:3,max_projects:null,modules:null,project_url:'https://'+id.slice(0,4)+'.supabase.co',publishable_key:'sb_publishable_x',provisioned_at:ready?iso(-5):null,created_at:ready?iso(-9):iso(-8)});
 M.clients.push(cl(C1,'شركة الرواد للمرافق',true),cl(C2,'مؤسسة النخبة',false));
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('[data-ccode]');
 // two projects: one sent to the owner database, one never sent
 await a.evaluate(()=>location.hash='#admin/pprojects');await a.waitForSelector('#pp98New');
 for(const [c,n] of [[C1,'مشروع مرسل'],[C2,'مشروع بالخطأ']]){await a.click('#pp98New');await a.waitForSelector('#pn_c');await a.selectOption('#pn_c',c);await a.fill('#pn_name',n);await a.click('#pn_go');await a.waitForSelector('[data-pa98="approver"]');await a.evaluate(()=>location.hash='#admin/pprojects');await a.waitForSelector('#pp98T')}
 const sent=M.p98.reg.find(x=>x.name==='مشروع مرسل'),draft=M.p98.reg.find(x=>x.name==='مشروع بالخطأ');
 ok(sent.remote_id&&!draft.remote_id,'one project is in the owner database, the other only in the registry');
 await a.waitForSelector(`[data-pp148del="${draft.id}"]`);ok((await a.$$('[data-pp148del]')).length===2,'every project row has a delete button');
 await a.click(`[data-pp148del="${draft.id}"]`);await a.waitForSelector('#d148');
 ok(/لم يُرسل إلى قاعدة المالك/.test(await a.textContent('#d148')),'the window says where it is deleted from');
 await a.click('#d148go');await a.waitForSelector('#d148e',{state:'visible'});ok(/سبب الحذف/.test(await a.textContent('#d148e')),'a reason is required');
 await a.fill('#d148r','أُنشئ بالخطأ');await a.click('#d148go');await a.waitForSelector('#d148',{state:'detached'});
 await a.waitForFunction(id=>!document.querySelector(`tr[data-pp98row="${id}"]`),draft.id);ok(!M.p98.reg.includes(draft),'the unsent project is deleted');
 // the sent project holds a building in the owner database: refused, then allowed once it is empty
 M.p98.remote[C1][0].buildings=3;
 await a.click(`[data-pp148del="${sent.id}"]`);await a.waitForSelector('#d148');ok(/من سجل المنصة ومن قاعدة المالك/.test(await a.textContent('#d148')),'a sent project is deleted from the owner database too');
 await a.fill('#d148r','انتهى');await a.click('#d148go');await a.waitForSelector('#d148e',{state:'visible'});
 ok(/3 مبنى/.test(await a.textContent('#d148e'))&&M.p98.reg.includes(sent),'refused while the owner database has buildings in it');
 M.p98.remote[C1][0].buildings=0;await a.click('#d148go');await a.waitForSelector('#d148',{state:'detached'});
 ok(!M.p98.reg.includes(sent)&&!M.p98.remote[C1].length,'deleted from the registry and the owner database');
 // owners: a project blocks, then delete with the code typed
 await a.click('#pp98New');await a.waitForSelector('#pn_c');await a.selectOption('#pn_c',C2);await a.fill('#pn_name','مشروع يمنع');await a.click('#pn_go');await a.waitForSelector('[data-pa98="approver"]');
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector(`[data-c148del="${C2}"]`);
 await a.click(`[data-c148del="${C2}"]`);await a.waitForSelector('#d148 .tie');
 ok(/المشاريع/.test(await a.textContent('#d148 .tie.bad'))&&/لا يمكن حذف المالك/.test(await a.textContent('#d148')),'the owner window lists what blocks it (a project)');
 await a.fill('#d148r','عميل تجريبي');await a.fill('#d148c',M.clients.find(x=>x.id===C2).code);await a.click('#d148go');await a.waitForSelector('#d148e',{state:'visible'});
 ok(/للمالك مشاريع/.test(await a.textContent('#d148e'))&&M.clients.some(x=>x.id===C2),'not deleted while it has a project');
 await a.click('#d148x');M.p98.reg.splice(0);
 await a.click(`[data-c148del="${C2}"]`);await a.waitForSelector('#d148 .tie');await a.fill('#d148r','عميل تجريبي');await a.fill('#d148c','خطأ');await a.click('#d148go');await a.waitForSelector('#d148e',{state:'visible'});
 ok(/اكتب كود المالك/.test(await a.textContent('#d148e')),'the code must be typed exactly');
 await a.fill('#d148c',M.clients.find(x=>x.id===C2).code);await a.click('#d148go');await a.waitForSelector('#d148',{state:'detached'});
 ok(!M.clients.some(x=>x.id===C2),'the owner is deleted');
 if(process.env.SHOT){await a.click(`[data-c148del="${C1}"]`);await a.waitForSelector('#d148 .tie');await a.screenshot({path:process.env.SHOT});await a.click('#d148x')}
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close()})().catch(e=>{console.error(e);process.exit(1)});
