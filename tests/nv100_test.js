// NV100: the approval route of each project — the tab on the survey page, the plan approver owning the final stage by default,
// changing a stage owner for the whole project, swapping a plan role, the owner shown on the approvals page. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1360,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 // NV111 folds the old stage cards into «متقدم» and hides the block chain behind the stepper: show them for these older checks
 await ctx.addInitScript(()=>{new MutationObserver(()=>document.querySelectorAll('details.s111-adv:not([open])').forEach(d=>d.open=true)).observe(document,{subtree:true,childList:true});document.addEventListener('DOMContentLoaded',()=>{const s=document.createElement('style');s.textContent='.sx36-card .b102-chain{display:flex!important}';document.head.append(s)})});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 for(let i=1;i<=3;i++)M.db.nv_schools.push({id:'s10'+i,ident:'S100-'+i,moe:'10'+i,name:'مبنى 100-'+i,city:'بريدة',status:'active'});
 M.db.nv_employees.push({id:'e1001',number:'10001',name:'مقيم 100'});
 M.db.nv_staff.push({user_id:'u-tl',email:'tl@x.com',name:'قائد أول',role:'leader',active:true},{user_id:'u-ap',email:'ap@x.com',name:'معتمد أول',role:'manager',active:true},{user_id:'u-ap2',email:'ap2@x.com',name:'معتمد بديل',role:'manager',active:true});
 M.db.nv_approval_paths.forEach(p=>p.active=false);M.db.nv_approval_paths.push({id:'path-100',version:7,name:'مسار المشروع',active:true,requirements:{},stages:[{id:'tl',name:'مراجعة القائد',roles:['owner'],users:[]},{id:'final',name:'الاعتماد النهائي',roles:['owner','manager'],users:[]}]});
 const T=M.db.nv_types[0],now=new Date().toISOString();
 for(const [id,sid,st] of [['k1','s101',1],['k2','s102',1],['k3','s101',0]]){M.db.nv_collections.push({id,no:5000+M.db.nv_collections.length,school_id:sid,employee_id:'e1001',type_id:T.id,category_id:T.cat,quantity:1,submitted_at:now,floor:'1',room_number:'1',notes:''});M.db.nv_approval_runs.push({asset_id:id,path_id:'path-100',stage_index:st,status:'pending',revision:1,last_note:'',updated_at:now})}
 await a.reload();await a.waitForSelector('.app-sidebar',{timeout:60000});await a.evaluate(()=>Cloud.pull());await a.waitForFunction(()=>S.schools.length>=3&&S.categories.length>3,null,{timeout:30000});
 await a.evaluate(async()=>{V99.proj='none';V99.ppl=null;await rpc99('nv_survey_save',{p_project:null,p_rows:[{school_id:'s101',leader_id:'u-tl',approver_id:'u-ap',assess:[{emp:'e1001',cats:[]}]}],p_replace:false})});
 await a.evaluate(()=>location.hash='#admin/survey');await a.waitForSelector('#v100Tabs');ok(await a.locator('[data-v100t]').count()===2,'the survey page has two tabs: team and buildings / approval route');
 await a.click('[data-v100t=appr]');await a.waitForSelector('[data-kpi=v100]');
 let kv=await a.getAttribute('[data-kpi=v100]','data-val');ok(kv==='path:1,approver:2','default route: stage 1 by the path (1 waiting), final stage by the plan approver (2 waiting) — '+kv);
 ok((await a.textContent('[data-v100s=final]')).includes('معتمد أول'),'the final stage lists the plan approver');
 ok(/مبنى بلا المعتمِد/.test(await a.textContent('[data-v100s=final]')),'buildings without a plan approver are counted');
 // approvals page shows the owner of each pending asset
 await a.evaluate(()=>location.hash='#admin/approvals?state=pending');await a.waitForSelector('.sx36-owner');
 let own=await a.$$eval('.sx36-owner',l=>l.map(x=>x.textContent).join(' | '));ok(own.includes('المعتمِد في الخطة: معتمد أول'),'the approvals page shows the plan approver as the owner');
 ok(own.includes('لا يوجد المعتمِد في الخطة'),'a building without one falls back to the path, and says so');
 ok(await a.evaluate(()=>{const P=S.approval_paths.find(p=>p.id==='path-100');const r=S.approvals.find(r=>r.asset_id==='k1');return owner100(r,P).users[0]==='u-ap'&&owner100(S.approvals.find(r=>r.asset_id==='k3'),P).src==='path'}),'the device rule (appr100) gives the asset to the plan approver');
 ok(await a.locator('a[href="#admin/survey?t=appr"]').count()>=1,'the approvals page links to the route of each project');
 // change the final stage to chosen people for the whole project
 await a.evaluate(()=>location.hash='#admin/survey?t=appr');await a.waitForSelector('[data-v100e=final]');await a.click('[data-v100e=final]');await a.waitForSelector('#v100Go');
 await a.check('[name=v100src][value=users]');ok(await a.isVisible('#v100U'),'choosing «أشخاص محددون» shows the people list');
 await a.fill('#v100Q','بديل');ok(await a.locator('#v100U label:visible').count()===1,'the people list searches');
 await a.check('[data-v100u=u-ap2]');await a.click('#v100Go');await a.waitForTimeout(300);ok(/السبب/.test(await a.textContent('#v100M')),'a reason is required');
 await a.fill('#v100R','قرار إدارة المشروع');await a.click('#v100Go');await a.waitForSelector('#v100dlg',{state:'detached'});await a.waitForTimeout(400);
 kv=await a.getAttribute('[data-kpi=v100]','data-val');ok(kv==='path:1,users:2','the final stage is now owned by chosen people');
 ok((await a.textContent('[data-v100s=final]')).includes('معتمد بديل'),'the new person shows on the stage');
 ok((await a.textContent('#v100')).includes('قرار إدارة المشروع'),'the change and its reason are in the log');
 ok(await a.evaluate(async()=>{await loadR100(true);const P=S.approval_paths.find(p=>p.id==='path-100');return owner100(S.approvals.find(r=>r.asset_id==='k1'),P).users[0]==='u-ap2'&&owner100(S.approvals.find(r=>r.asset_id==='k2'),P).users[0]==='u-ap2'}),'every pending asset of the final stage moves to the new person at once');
 // back to the default, then swap the plan approver in every building
 await a.click('[data-v100e=final]');await a.waitForSelector('#v100Def');await a.fill('#v100R','رجوع');await a.click('#v100Def');await a.waitForSelector('#v100dlg',{state:'detached'});await a.waitForTimeout(400);
 ok((await a.getAttribute('[data-kpi=v100]','data-val'))==='path:1,approver:2','«الافتراضي» gives the final stage back to the plan approver');
 await a.click('[data-v100w=final]');await a.waitForSelector('#w100Go');await a.selectOption('#w100f','u-ap');await a.selectOption('#w100t','u-ap2');await a.fill('#w100r','إجازة');await a.click('#w100Go');
 await a.waitForSelector('#v99dlg',{state:'detached'});await a.waitForTimeout(400);ok((await a.textContent('[data-v100s=final]')).includes('معتمد بديل')&&!(await a.textContent('[data-v100s=final]')).includes('معتمد أول'),'«استبدال شخص» changes the plan approver in every building');
 // stage 1 to the team leader
 await a.click('[data-v100e=tl]');await a.waitForSelector('#v100Go');await a.check('[name=v100src][value=leader]');await a.fill('#v100R','القائد يراجع');await a.click('#v100Go');await a.waitForSelector('#v100dlg',{state:'detached'});await a.waitForTimeout(400);
 ok((await a.textContent('[data-v100s=tl]')).includes('قائد أول'),'stage 1 can be given to the plan\'s team leader');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.log('FAIL',e.message);process.exitCode=1;process.exit(1)});
