// NV84: job titles, the matrix by title, projects per person, the team leader's field account and mode switch, the platform team — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const rpc=(user,fn,args)=>JSON.parse(M.handle(JSON.stringify({user:{id:user},op:'rpc',fn,args})));
(async()=>{
 const br=await chromium.launch();const errs=[];
 const mk=async()=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept(d.type()==='prompt'?(d.message().includes('الرقم الوظيفي')?'L-84':'leaderpass84'):undefined));return p};
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const signIn=async(p,em,pw,sel)=>{await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector(sel,{timeout:60000})};
 const a=await mk();await signIn(a,'sys@x.com','syspass','#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 // two projects
 M.db.nv_projects=M.db.nv_projects||[];for(const [c,n] of [['P1','مشروع 1'],['P2','مشروع 2']])M.db.nv_projects.push({id:'p'+c,code:c,name:n,status:'active',created_at:new Date().toISOString()});
 // ---- the add-user form lists the new titles and the projects
 await a.evaluate(()=>location.hash='#admin/employees?add=1');await a.waitForSelector('#u_role');
 const roles=await a.$$eval('#u_role option',x=>x.map(o=>o.textContent));ok(['المشرف','ضمان الجودة الفنية','قائد الفريق','ممثل الجهة المالكة','ممثل الاستشاري','مدير المشروع','منسق المشروع'].every(t=>roles.includes(t)),'add user: the job titles '+roles.join('، '));
 await a.selectOption('#u_role','auditor');await a.waitForTimeout(200);ok(!!await a.$('#u_proj84:not(.d-none)')&&(await a.$$('[data-up84]')).length>=2,'add user: choose his projects');
 await a.fill('#u_name','مدقق 84');await a.fill('#u_email','aud84@x.com');await a.fill('#u_pw','auditor84');await a.uncheck('#u_pall');
 const p1=await a.$eval('[data-up84]',x=>x.dataset.up84);await a.check(`[data-up84="${p1}"]`);await a.click('#fu button.btn-primary');
 await a.waitForFunction(()=>/تمت إضافة/.test(document.body.textContent),null,{timeout:20000});await a.waitForTimeout(1200);await a.evaluate(()=>document.getElementById('cr105X')&&document.getElementById('cr105X').click());
 const st=M.db.nv_staff.find(x=>x.email==='aud84@x.com');ok(st&&st.role==='auditor'&&JSON.stringify(st.projects)===JSON.stringify([p1]),'the auditor is created on project 1 only');
 // ---- the matrix
 await a.waitForSelector('#m84T');ok((await a.$$('#m84T tr[data-m84]')).length===10,'matrix: 10 titles');
 const audRow='#m84T tr[data-m84="auditor"]';ok(await a.$eval(audRow+' input[data-k="review"]',x=>x.checked)&&!await a.$eval(audRow+' input[data-k="edit"]',x=>x.checked),'matrix: auditor = view / review / export');
 ok(await a.$eval('#m84T tr[data-m84="owner_rep"] input[data-k="edit"]',x=>x.disabled),'matrix: a representative cannot get edit');
 await a.uncheck(audRow+' input[data-k="review"]');await a.click(`[data-m84s="auditor"]`);await a.waitForSelector(audRow+' .cu');
 const me=rpc('u-aud84@x.com','nv_me',{});ok(!(me.data.perms||[]).includes('review'),'the saved matrix changes the auditor\'s permissions');
 await a.click('[data-m84r="auditor"]');await a.waitForFunction(()=>!document.querySelector('#m84T tr[data-m84="auditor"] .cu'));ok(true,'reset to the default');
 // ---- projects button on every account
 ok(!!await a.$(`[data-cproj="u-aud84@x.com"]`)&&(await a.textContent(`[data-cproj="u-aud84@x.com"]`)).includes('1'),'users table: «المشاريع: 1» on the auditor');
 // ---- team leader: field account with the same e-mail, then the switch
 rpc('u-sys','nv_staff_create',{p_email:'ld84@x.com',p_password:'leaderpass84',p_name:'قائد 84',p_role:'leader'});
 await a.evaluate(()=>vEmployees());await a.waitForSelector('[data-f84="u-ld84@x.com"]');await a.click('[data-f84="u-ld84@x.com"]');
 await a.waitForFunction(()=>(window.S&&S.employees||[]).some(e=>e.email==='ld84@x.com'&&e.number==='L-84'),null,{timeout:20000}).catch(()=>{});await a.waitForTimeout(1500);
 const le=M.db.nv_employees.find(e=>e.email==='ld84@x.com');ok(le&&le.user_id==='u-ld84@x.com','the leader\'s field account is linked to his own sign-in');
 const l=await mk();await signIn(l,'ld84@x.com','leaderpass84','.app-sidebar');await l.waitForSelector('#mode84');ok((await l.textContent('#mode84')).includes('تطبيق الميدان'),'leader in the admin pages: «🧭 تطبيق الميدان»');
 await l.click('#mode84');await l.waitForFunction(()=>window.Cloud&&Cloud.role==='tech'&&/employee-data/.test(location.hash),null,{timeout:30000});ok(true,'leader switches to the field app');
 await l.waitForFunction(()=>/المراجعة/.test(document.querySelector('#mode84')?.textContent||''),null,{timeout:10000}).catch(()=>{});ok((await l.textContent('#mode84')).includes('المراجعة'),'in the field: «🧾 المراجعة» brings him back');
 await l.click('#mode84');await l.waitForFunction(()=>Cloud.role==='admin'&&/^#admin/.test(location.hash),null,{timeout:30000});ok(true,'back to review');
 await l.screenshot({path:B+'/shots/84-leader.png'});
 // ---- platform team: the platform owner gives pages / clients
 rpc('u-sys','nv_staff_create',{p_email:'team84@x.com',p_password:'teampass84',p_name:'فريق 84',p_role:'reader'});
 await a.evaluate(()=>location.hash='#admin/system');await a.waitForSelector('#pt84T');ok(!!await a.$('#pt84T tr[data-pt84="u-team84@x.com"]'),'«فريق المنصة» lists the accounts');
 const tr='#pt84T tr[data-pt84="u-team84@x.com"]';await a.selectOption(tr+' [data-pk="billing"]','view');await a.selectOption(tr+' [data-pk="leads"]','edit');await a.click(tr+' [data-pts]');await a.waitForTimeout(600);
 const pt=rpc('u-team84@x.com','nv_me',{}).data.plat;ok(pt&&pt.pages.billing==='view'&&pt.pages.leads==='edit'&&!pt.pages.clients,'pages saved: billing view, leads edit');
 const t=await mk();await signIn(t,'team84@x.com','teampass84','.app-sidebar');await t.waitForTimeout(500);
 const nav=await t.$$eval('.app-sidebar a',x=>x.map(y=>y.getAttribute('href')));ok(nav.includes('#admin/billing')&&nav.includes('#admin/leads')&&!nav.includes('#admin/clients'),'the team member sees only his platform pages');
 await t.evaluate(()=>location.hash='#admin/clients');await t.waitForTimeout(800);ok((await t.textContent('main')).includes('غير متاحة لحسابك'),'a platform page not given does not open');
 await t.screenshot({path:B+'/shots/84-team.png'});
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
