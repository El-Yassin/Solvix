// NV114: one place for the approval cycle — the old «مسار اعتماد الجرد» page opens the stepper on the default path, and its
// form (stages, final conditions, versions) lives in a folded box there. Mock Supabase (fixture of nv102 / nv111).
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1400,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept(d.type()==='prompt'?'سبب':undefined));
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 M.db.nv_projects=[{id:'pA',code:'PA',name:'مشروع أ',status:'active',kind:'baseline',delivery_status:'not_started'}];
 M.db.nv_schools.push({id:'sA',ident:'A102',moe:'',name:'مبنى أ',status:'active',project_id:'pA'},{id:'sB',ident:'B102',moe:'',name:'مبنى ب',status:'active',project_id:'pA'});
 M.db.nv_employees.push({id:'e102',number:'10201',name:'مقيم'});
 M.db.nv_staff.push({user_id:'u-tl',email:'tl@x.com',name:'قائد أول',role:'leader',active:true},{user_id:'u-sv',email:'sv@x.com',name:'مشرف أول',role:'supervisor',active:true},{user_id:'u-ap',email:'ap@x.com',name:'معتمد أول',role:'manager',active:true},{user_id:'u-x',email:'x@x.com',name:'معتمد المبنى',role:'manager',active:true});
 M.db.nv_approval_paths.forEach(p=>p.active=false);M.db.nv_approval_paths.push({id:'gen',version:5,name:'العام',active:true,requirements:{},stages:[{id:'a',name:'مراجعة',roles:['owner'],users:[]}]});
 const T=M.db.nv_types[0],now=new Date().toISOString();
 for(const [id,sid] of [['kA','sA'],['kB','sB']]){M.db.nv_collections.push({id,no:8000+M.db.nv_collections.length,school_id:sid,employee_id:'e102',type_id:T.id,category_id:T.cat,quantity:1,submitted_at:now,floor:'1',room_number:'1',notes:''});M.db.nv_approval_runs.push({asset_id:id,path_id:'gen',stage_index:0,status:'pending',revision:1,last_note:'',updated_at:now})}
 await a.reload();await a.waitForSelector('.app-sidebar',{timeout:60000});await a.evaluate(()=>Cloud.pull());await a.waitForFunction(()=>S.schools.some(s=>s.id==='sA')&&(S.projects||[]).length===1,null,{timeout:30000});
 await a.evaluate(async()=>{V99.proj='pA';V99.ppl=null;await rpc99('nv_survey_save',{p_project:'pA',p_rows:[{school_id:'sA',leader_id:'u-tl',supervisor_id:'u-sv',approver_id:'u-ap',assess:[{emp:'e102',cats:[]}]},{school_id:'sB',leader_id:'u-tl',supervisor_id:'u-sv',approver_id:'u-ap',assess:[{emp:'e102',cats:[]}]}],p_replace:false})});
 await a.evaluate(()=>location.hash='#admin/settings');await a.waitForSelector('.nv-set-tabs a[href="#admin/approval-path"]');
 ok((await a.textContent('.nv-set-tabs a[href="#admin/approval-path"]')).includes('دورة الاعتماد'),'settings tab renamed «دورة الاعتماد»');
 await a.click('.nv-set-tabs a[href="#admin/approval-path"]');await a.waitForSelector('#s111w [data-kpi=s111]');
 ok(/t=appr/.test(await a.evaluate(()=>location.hash))&&await a.$eval('#v100P',s=>s.value)==='none','the old page opens the stepper on the default path');
 ok((await a.$eval('#v100P option[value=none]',o=>o.textContent))==='المسار الافتراضي (المباني بلا مشروع)','the default path is named in the project select');
 ok(!(await a.isVisible('#pathForm')),'the old form is folded');
 await a.click('details.g114>summary');await a.waitForSelector('#g114 #pathForm');
 ok(await a.isVisible('#gate_photos')&&await a.isVisible('#stageAdd'),'stages and final-approval conditions are edited there');
 await a.click('#stageAdd');await a.check('#gate_serial');await a.click('#pathForm button[type=submit]');await a.waitForFunction(()=>/حُفظ الإصدار/.test(document.querySelector('#pathResult').textContent),null,{timeout:10000});
 ok(M.db.nv_approval_paths.some(p=>p.active&&!p.project_id&&p.stages.length===2&&p.requirements.serial),'saving creates a new version of the default path');
 await a.evaluate(()=>location.hash='#admin/survey?t=appr&p=pA');await a.waitForSelector('#s111w [data-kpi=s111]');ok(!(await a.$('details.g114')),'a project does not show the default-path box');
 await a.evaluate(()=>location.hash='#admin/approval-path?form=1');await a.waitForSelector('#pathForm');ok(true,'the old full page still opens with ?form=1');
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close();
})();
