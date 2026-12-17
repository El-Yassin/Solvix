// NV102: approval stages as blocks — on the approvals page, the 4-stage start of a project with its owners, a building's own person
// per block (route tab and the plan table). Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1400,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 // NV111 folds the old stage cards into «متقدم» and hides the block chain behind the stepper: show them for these older checks
 await ctx.addInitScript(()=>{new MutationObserver(()=>document.querySelectorAll('details.s111-adv:not([open])').forEach(d=>d.open=true)).observe(document,{subtree:true,childList:true});document.addEventListener('DOMContentLoaded',()=>{const s=document.createElement('style');s.textContent='.sx36-card .b102-chain{display:flex!important}';document.head.append(s)})});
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
 // 4 blocks at the start of the project
 await a.evaluate(()=>location.hash='#admin/survey?t=appr&p=pA');await a.waitForSelector('#b102Four');await a.click('#b102Four');await a.waitForSelector('#f102Go');
 ok(await a.locator('#f102R [data-r]').count()===4,'«⚡ ابدأ بأربع مراحل» proposes 4 blocks');
 await a.selectOption('#f102R [data-r="2"] [data-fs]','users');await a.selectOption('#f102R [data-r="2"] [data-fp]','u-x');await a.fill('#f102R [data-r="2"] [data-fn]','تدقيق الجودة');
 await a.click('#f102Add');ok(await a.locator('#f102R [data-r]').count()===5,'«+ مرحلة» adds a block');await a.click('#f102R [data-r="3"] [data-fx]');ok(await a.locator('#f102R [data-r]').count()===4,'«−» removes a block');
 await a.click('#f102Go');await a.waitForFunction(()=>V100.d&&V100.d.own&&V100.d.stages.length===4,null,{timeout:10000});
 const kv=await a.getAttribute('[data-kpi=v100]','data-val');ok(kv==='leader:2,supervisor:0,users:0,approver:0'&&kv.includes('supervisor:')&&kv.includes('users:')&&kv.includes('approver:'),'the project now has 4 blocks with their owners — '+kv);
 ok(await a.locator('#v100 .v100-st .b102-t').count()===4,'the route tab shows the stages as blocks with icons');
 ok(M.db.nv_approval_runs.find(r=>r.asset_id==='kA').path_id!=='gen'&&M.db.nv_approval_runs.find(r=>r.asset_id==='kA').stage_index===0,'waiting assets move to the project blocks and start at the first block');
 // approvals page: chain of blocks
 await a.evaluate(()=>location.hash='#admin/approvals?state=pending');await a.waitForSelector('.b102-chain');
 ok(await a.locator('.b102-chain').count()===2,'every waiting asset shows its route as blocks');
 const ch=a.locator('[data-b102=kA]');ok(await ch.locator('.b102-b').count()===4&&await ch.locator('.b102-b.cur').count()===1&&await ch.locator('.b102-ar').count()===3,'4 blocks, the current one glowing, arrows between');
 ok((await ch.textContent()).includes('قائد أول')&&(await ch.textContent()).includes('معتمد المبنى')&&(await ch.textContent()).includes('معتمد أول'),'each block shows its owner (plan people and the chosen person)');
 // a building's own person
 await a.evaluate(()=>location.hash='#admin/survey?t=appr&p=pA');await a.waitForSelector('#b102Bld');await a.click('#b102Bld');await a.waitForSelector('#b102Go');
 await a.selectOption('#b102s','sA');const last=await a.$$eval('[data-b102st]',l=>l[l.length-1].dataset.b102st);await a.selectOption(`[data-b102st="${last}"]`,'u-x');await a.click('#b102Go');await a.waitForTimeout(300);
 ok(/السبب/.test(await a.evaluate(()=>[...document.querySelectorAll('.nv-toast')].map(x=>x.textContent).join(' '))),'a reason is required');
 await a.fill('#b102x','مبنى استثنائي');await a.click('#b102Go');await a.waitForSelector('#b102dlg',{state:'detached'});await a.waitForTimeout(500);
 ok((await a.textContent('#v100')).includes('1 مبنى له مسؤول خاص'),'the block counts the building with its own person');
 await a.evaluate(()=>location.hash='#admin/approvals?state=pending');await a.waitForSelector('[data-b102=kA]');
 ok(await a.locator('[data-b102=kA] .b102-o.own').count()===1&&(await a.locator('[data-b102=kA] .b102-o.own').textContent()).includes('معتمد المبنى'),'the building\'s own person shows on its asset\'s last block');
 ok(!(await a.locator('[data-b102=kB] .b102-o.own').count()),'the other building keeps the project rule');
 // plan table ✅
 await a.evaluate(()=>location.hash='#admin/survey');await a.waitForSelector('[data-b102b=sB]');await a.click('[data-b102b=sB]');await a.waitForSelector('#b102s');ok((await a.$eval('#b102s',s=>s.value))==='sB','✅ in the plan table opens the building\'s blocks');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.log('FAIL',e.message);process.exitCode=1;process.exit(1)});
