// NV101: approval stages per project — «+» adds a stage, «−» removes one, ✏️ renames, waiting assets keep their place, the stages show
// on the project cards and on the plan tab, «↩️» goes back to the general path. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1400,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 // NV111 folds the old stage cards into «متقدم» and hides the block chain behind the stepper: show them for these older checks
 await ctx.addInitScript(()=>{new MutationObserver(()=>document.querySelectorAll('details.s111-adv:not([open])').forEach(d=>d.open=true)).observe(document,{subtree:true,childList:true});document.addEventListener('DOMContentLoaded',()=>{const s=document.createElement('style');s.textContent='.sx36-card .b102-chain{display:flex!important}';document.head.append(s)})});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));let ans=[];a.on('dialog',d=>d.type()==='prompt'?d.accept(ans.shift()||''):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 M.db.nv_projects=[{id:'pA',code:'PA',name:'مشروع أ',status:'active',kind:'baseline',delivery_status:'not_started'},{id:'pB',code:'PB',name:'مشروع ب',status:'active',kind:'baseline',delivery_status:'not_started'}];
 M.db.nv_schools.push({id:'sA',ident:'A101',moe:'',name:'مبنى أ',status:'active',project_id:'pA'},{id:'sB',ident:'B101',moe:'',name:'مبنى ب',status:'active',project_id:'pB'});
 M.db.nv_employees.push({id:'e101',number:'10101',name:'مقيم'});M.db.nv_staff.push({user_id:'u-q',email:'q@x.com',name:'مدقق الجودة',role:'manager',active:true});
 M.db.nv_approval_paths.forEach(p=>p.active=false);M.db.nv_approval_paths.push({id:'gen',version:5,name:'العام',active:true,requirements:{},stages:[{id:'a',name:'مراجعة',roles:['owner'],users:[]},{id:'z',name:'نهائي',roles:['owner','manager'],users:[]}]});
 const T=M.db.nv_types[0],now=new Date().toISOString();
 for(const [id,sid,st] of [['kA1','sA',0],['kA2','sA',1],['kB1','sB',1]]){M.db.nv_collections.push({id,no:7000+M.db.nv_collections.length,school_id:sid,employee_id:'e101',type_id:T.id,category_id:T.cat,quantity:1,submitted_at:now,floor:'1',room_number:'1',notes:''});M.db.nv_approval_runs.push({asset_id:id,path_id:'gen',stage_index:st,status:'pending',revision:1,last_note:'',updated_at:now})}
 await a.reload();await a.waitForSelector('.app-sidebar',{timeout:60000});await a.evaluate(()=>Cloud.pull());await a.waitForFunction(()=>S.schools.some(s=>s.id==='sA')&&(S.projects||[]).length===2,null,{timeout:30000});
 await a.evaluate(()=>location.hash='#admin/survey?t=appr&p=pA');await a.waitForSelector('#v101Head');
 ok((await a.$eval('#v100P',s=>s.value))==='pA','«?p=» opens the route of that project');
 ok((await a.textContent('#v101Head')).includes('يتبع المسار العام')&&await a.locator('[data-v101add]').count()===3&&await a.locator('[data-v101rm]').count()===2,'a project on the general path shows «+» before / between / after and «−» on each stage');
 // + a stage between the two
 await a.click('[data-v101add="1"]');await a.waitForSelector('#a101Go');await a.fill('#a101n','مراجعة الجودة');await a.fill('#a101Q','الجودة');await a.check('[data-a101u=u-q]');await a.fill('#a101x','طلب المالك');await a.click('#a101Go');
 await a.waitForFunction(()=>V100.d&&V100.d.own&&V100.d.stages.length===3,null,{timeout:10000});
 let kv=await a.getAttribute('[data-kpi=v100]','data-val');ok(kv==='path:1,users:0,approver:1','the project now has 3 stages, the new one owned by the chosen person — '+kv);
 ok((await a.textContent('#v101Head')).includes('مراحل خاصة بهذا المشروع'),'the project is marked as having its own stages');
 ok(M.db.nv_approval_runs.find(r=>r.asset_id==='kA2').stage_index===2&&M.db.nv_approval_runs.find(r=>r.asset_id==='kA1').stage_index===0,'waiting assets keep their stage (the final one moved to place 3)');
 ok(M.db.nv_approval_runs.find(r=>r.asset_id==='kB1').path_id==='gen','another project stays on the general path');
 // ✏️ rename, − remove the final stage
 ans=['الاعتماد النهائي للمالك','تسمية'];await a.click('[data-v101ren=z]');await a.waitForFunction(()=>V100.d.stages.some(s=>s.name==='الاعتماد النهائي للمالك'),null,{timeout:10000});ok(true,'✏️ renames a stage');
 ans=['دمج المراحل'];await a.click('[data-v101rm=z]');await a.waitForFunction(()=>V100.d.stages.length===2,null,{timeout:10000});
 ok(M.db.nv_approval_runs.find(r=>r.asset_id==='kA2').stage_index===1&&(await a.$$eval('.v100-st',l=>l[l.length-1].textContent)).includes('مراجعة الجودة'),'removing the last stage sends its waiting asset to the stage that is now last');
 // project cards and plan tab
 await a.evaluate(()=>location.hash='#admin/projects');await a.waitForSelector('[data-p74card=pA] [data-v101r]',{timeout:15000});
 ok((await a.textContent('[data-p74card=pA] [data-v101r]')).includes('مراجعة الجودة')&&(await a.textContent('[data-p74card=pA] [data-v101r]')).includes('خاصة بالمشروع'),'the project card shows its own stages');
 ok((await a.textContent('[data-p74card=pB] [data-v101r]')).includes('المسار العام'),'the other project card shows the general path');
 await a.click('[data-p74card=pA] [data-v101r] a');await a.waitForSelector('#v101Head');ok((await a.$eval('#v100P',s=>s.value))==='pA','✏️ on the card opens that project\'s route');
 await a.click('[data-v100t=plan]');await a.waitForSelector('#v99T');await a.evaluate(()=>{V99.proj='pA';load99()});await a.waitForSelector('#v101Plan',{timeout:10000});ok((await a.textContent('#v101Plan')).includes('مراجعة الجودة'),'the plan tab shows the project\'s stages');
 // back to the general path
 await a.evaluate(()=>location.hash='#admin/survey?t=appr&p=pA');await a.waitForSelector('#v101Reset');ans=['رجوع'];await a.click('#v101Reset');await a.waitForFunction(()=>V100.d&&!V100.d.own,null,{timeout:10000});
 ok(M.db.nv_approval_runs.filter(r=>r.asset_id[1]==='A').every(r=>r.path_id==='gen'),'«↩️ الرجوع للمسار العام» moves the project\'s waiting assets back');
 // buildings without a project: no + / −
 await a.selectOption('#v100P','none');await a.waitForFunction(()=>V100.d&&$('#v101Head'),null,{timeout:10000});ok(await a.locator('[data-v101add]').count()===0,'buildings without a project follow the general path (no + / −)');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.log('FAIL',e.message);process.exitCode=1;process.exit(1)});
