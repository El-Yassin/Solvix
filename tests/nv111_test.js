// NV111: the approval cycle as one stepper — route tab (project / building scope, + add, × remove, change a person, deadline) and the
// stepper with times on «اعتماد الجرد» cards. Mock Supabase (same fixture as nv102_test).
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
 const ans=[];a.removeAllListeners('dialog');a.on('dialog',d=>d.accept(d.type()==='prompt'?(ans.length?ans.shift():'سبب'):undefined));
 await a.evaluate(()=>location.hash='#admin/survey?t=appr&p=pA');await a.waitForSelector('#s111w [data-kpi=s111]');
 ok(await a.locator('#s111w .s111-s').count()===1&&!(await a.isVisible('.v100-flow')),'the route tab shows only the stepper (the old cards folded in «متقدم»)');
 ok((await a.textContent('#s111w .s111-s')).includes('المهلة 2 يوم'),'each stage shows its deadline (default 2 days)');
 // + add a person on the project
 await a.click('#s111w [data-s111add]');await a.waitForSelector('#s111pk [data-s111u]');await a.fill('#s111q','معتمد أول');await a.click('#s111pk [data-s111u="u-ap"]');
 await a.waitForFunction(()=>(document.querySelector('#s111w [data-kpi=s111]')||{}).dataset?.val==='1',null,{timeout:10000});
 ok((await a.textContent('#s111w')).includes('معتمد أول'),'«+» adds a person who approves the stage');
 await a.click('#s111w [data-s111add]');await a.waitForSelector('#s111pk [data-s111u="u-x"]');await a.click('#s111pk [data-s111u="u-x"]');
 await a.waitForFunction(()=>document.querySelector('#s111w [data-kpi=s111]')?.dataset.val==='2',null,{timeout:10000});ok(true,'a second person in the same stage');
 // change a person by clicking his name
 await a.click('#s111w [data-s111c$="|u-ap"]');await a.waitForSelector('#s111pk [data-s111u="u-sv"]');await a.click('#s111pk [data-s111u="u-sv"]');
 await a.waitForFunction(()=>/مشرف أول/.test(document.querySelector('#s111w').textContent)&&!/معتمد أول/.test(document.querySelector('#s111w').textContent),null,{timeout:10000});ok(true,'a click on a name changes the person');
 // × remove
 await a.click('#s111w [data-s111x$="|u-x"]');await a.waitForFunction(()=>document.querySelector('#s111w [data-kpi=s111]')?.dataset.val==='1',null,{timeout:10000});ok(true,'× removes a person');
 // deadline
 ans.push('3');await a.click('#s111w [data-s111d]');await a.waitForFunction(()=>/المهلة 3 يوم/.test(document.querySelector('#s111w').textContent),null,{timeout:10000});ok(true,'the deadline is edited from its chip');
 // building scope: a person for one building only
 await a.click('[data-s111sc=b]');await a.waitForSelector('#s111b');await a.selectOption('#s111b','sB');await a.waitForSelector('#s111w [data-kpi=s111]');
 ok((await a.textContent('#s111w')).includes('حسب المشروع'),'a building first shows the project rule');
 await a.click('#s111w [data-s111add]');await a.waitForSelector('#s111pk [data-s111u="u-x"]');await a.click('#s111pk [data-s111u="u-x"]');
 await a.waitForFunction(()=>/خاص بهذا المبنى/.test(document.querySelector('#s111w').textContent),null,{timeout:10000});ok(true,'«+» in building scope adds a person for that building only');
 ok(await a.evaluate(()=>{const d=JSON.stringify(V100.d.stages[0].users);return d.includes('u-sv')&&!d.includes('u-x')}),'the project rule is unchanged');
 // approvals page
 await a.evaluate(()=>location.hash='#admin/approvals?state=pending');await a.waitForSelector('[data-s111a=kA]');
 ok(await a.locator('.sx36-card .s111').count()===2&&!(await a.isVisible('.b102-chain')),'every waiting asset card shows the stepper only');
 const tA=await a.textContent('[data-s111a=kA]'),tB=await a.textContent('[data-s111a=kB]');
 ok(/متبقٍ/.test(tA)&&tA.includes('مشرف أول'),'current stage: time left and who approves — '+tA.slice(0,80));
 ok(tB.includes('معتمد المبنى')&&!tB.includes('مشرف أول'),'building B shows its own person');
 await a.setViewportSize({width:390,height:844});await a.waitForTimeout(300);ok(await a.evaluate(()=>[...document.querySelectorAll('.s111')].every(e=>{const r=e.getBoundingClientRect();return r.right<=innerWidth+2&&r.left>=-2})),'phone: the stepper stays inside the screen and scrolls in its own box');
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close();
})();
