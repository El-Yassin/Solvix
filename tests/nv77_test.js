// NV77: client representative + portal sign-off, pages per person, the platform owner group — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];
 const mk=async(vw)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vw||{width:1280,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.type()==='prompt'?d.accept(/الرفض/.test(d.message())?'نقص في الصور':''):d.accept());return {ctx,p}};
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const signIn=async(p,em,pw,sel)=>{await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector(sel)};
 const S1=await mk();const a=S1.p;await signIn(a,'sys@x.com','syspass','#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 // fixtures: two projects, three buildings, sent assets
 const now=new Date().toISOString(),T=M.db.nv_types[0];
 M.db.nv_projects=[{id:'p1',code:'P1',name:'مشروع الشمال',status:'active'},{id:'p2',code:'P2',name:'مشروع الجنوب',status:'active'}];
 M.db.nv_schools.push({id:'sA1',ident:'A1',moe:'',name:'مبنى أ1',status:'active',project_id:'p1',completed_at:now},{id:'sA2',ident:'A2',moe:'',name:'مبنى أ2',status:'active',project_id:'p1',completed_at:null},{id:'sB1',ident:'B1',moe:'',name:'مبنى ب1',status:'active',project_id:'p2',completed_at:now});
 M.db.nv_employees.push({id:'e77',number:'7701',name:'مشرف 77'});
 M.db.nv_collections.push({id:'c1',no:1,school_id:'sA1',employee_id:'e77',type_id:T.id,category_id:T.cat,quantity:2,submitted_at:now,asset_image:'k1',floor:'1',room_number:'1'},{id:'c2',no:2,school_id:'sB1',employee_id:'e77',type_id:T.id,category_id:T.cat,quantity:1,submitted_at:now,floor:'1',room_number:'1'},{id:'c3',no:3,school_id:'sA2',employee_id:'e77',floor:'1',room_number:'2'});
 M.sub.signoff=true;M.sub.max_client=2;
 // ---- the platform owner sees «إدارة المنصة»; a second Admin does not
 await a.evaluate(()=>location.hash='#admin/system');await a.waitForSelector('[data-pane="staff"]');
 ok(!!(await a.$('[data-g=plat] a[href="#admin/clients"]')),'the platform owner has the separate «إدارة المنصة» group');
 M.users['sys2@x.com']={id:'u-sys2',pw:'sys2pass',kind:'sysadmin'};M.db.nv_staff.push({user_id:'u-sys2',email:'sys2@x.com',name:'أدمن ثان',role:'sysadmin',active:true,created_at:now});
 const S3=await mk();const z=S3.p;await signIn(z,'sys2@x.com','sys2pass','.app-sidebar');
 ok(!(await z.$('a[href="#admin/clients"]'))&&!(await z.$('[data-g=plat]')),'another Admin does not see companies / subscriptions');
 await z.evaluate(()=>location.hash='#admin/clients');await z.waitForFunction(()=>location.hash==='#admin');ok(true,'and #admin/clients sends him back');
 // ---- delegation
 await a.evaluate(()=>vSystem());await a.waitForSelector('[data-plat="u-sys2"]');await a.check('[data-plat="u-sys2"]');await a.waitForFunction(()=>true);await new Promise(r=>setTimeout(r,400));
 ok(M.plat77.has('u-sys2'),'the owner delegates the platform to the second Admin');
 await z.reload();await z.waitForSelector('.app-sidebar');await z.waitForSelector('[data-g=plat] a[href="#admin/clients"]');ok(true,'after delegation he sees «إدارة المنصة»');
 await a.uncheck('[data-plat="u-sys2"]');await new Promise(r=>setTimeout(r,400));ok(!M.plat77.has('u-sys2'),'and the owner takes it back');
 // ---- pages per person
 M.users['coord@x.com']={id:'u-coord',pw:'coordpass',kind:'coordinator'};M.db.nv_staff.push({user_id:'u-coord',email:'coord@x.com',name:'منسق المشروع',role:'coordinator',active:true,created_at:now});
 await a.evaluate(()=>vSystem());await a.waitForSelector('[data-h77u="u-coord"]');await a.click('[data-h77u="u-coord"]');await a.waitForSelector('#h77 [data-h77="reports"]');
 await a.uncheck('#h77 [data-h77="reports"]');await a.uncheck('#h77 [data-h77="map"]');await a.click('#h77Save');await a.waitForFunction(()=>!document.getElementById('h77'));
 ok(JSON.stringify(M.db.nv_staff.find(x=>x.user_id==='u-coord').hide)==='["map","reports"]','the Admin hides «الخريطة» and «التقارير» for the coordinator');
 await a.waitForSelector('[data-h77u="u-coord"].btn-warning');ok(/2 مخفية/.test(await a.textContent('[data-h77u="u-coord"]')),'the button shows how many pages are hidden');
 const S4=await mk();const c=S4.p;await signIn(c,'coord@x.com','coordpass','.app-sidebar');
 ok(!(await c.$('.sidebar-menu a[href="#admin/reports"]'))&&!(await c.$('.sidebar-menu a[href="#admin/map"]'))&&!!(await c.$('.sidebar-menu a[href="#admin/collections"]')),'his sidebar has no reports / map, the rest stays');
 await c.evaluate(()=>location.hash='#admin/reports');await c.waitForFunction(()=>/غير متاحة لحسابك/.test(document.querySelector('.app-main').textContent));ok(!(await c.isVisible('#r68Out')),'opening the hidden page by its address shows «غير متاحة»');
 // ---- the owner adds a client representative and gives him project P1
 const S2=await mk();const o=S2.p;await signIn(o,'admin@x.com','adminpass','.app-sidebar');
 await o.evaluate(()=>location.hash='#admin/employees?add=1');await o.waitForSelector('#u_role');await o.selectOption('#u_role','client');
 ok(/ممثل العميل/.test(await o.textContent('#u_hint')),'the role «ممثل العميل» is offered with its explanation');
 await o.fill('#u_name','ممثل الجهة');await o.fill('#u_email','cli@x.com');await o.fill('#u_pw','clientpass1');await o.click('#fu button.btn-primary');
 await o.waitForSelector('[data-cproj="u-cli@x.com"]');if(await o.$('#cr105X'))await o.click('#cr105X');ok(M.db.nv_staff.some(x=>x.email==='cli@x.com'&&x.role==='client'),'the client representative is created');
 await o.click('[data-cproj="u-cli@x.com"]');await o.waitForSelector('#cp77 #cp_all');await o.uncheck('#cp_all');await o.check('#cp77 [data-cp="p1"]');await o.click('#cp_save');await o.waitForFunction(()=>!document.getElementById('cp77'));
 ok(JSON.stringify(M.db.nv_staff.find(x=>x.email==='cli@x.com').projects)==='["p1"]','his project is set to P1');
 // ---- the client representative
 const S5=await mk();const r=S5.p;await signIn(r,'cli@x.com','clientpass1','#p77Box [data-kpi=portal77]');
 ok(r.url().endsWith('#admin/portal'),'he lands on «بوابة العميل»');
 ok(await r.getAttribute('[data-kpi=portal77]','data-val')==='2,1,50,1','portal: 2 buildings of P1, 1 completed, 50 %, 1 sent record (P2 hidden): '+await r.getAttribute('[data-kpi=portal77]','data-val'));
 const nav=await r.$$eval('.sidebar-menu a.nav-link[href^="#admin"]',L=>L.map(a=>a.getAttribute('href')));
 ok(nav.includes('#admin/portal')&&nav.includes('#admin/reports')&&!nav.includes('#admin/live')&&!nav.includes('#admin/employees')&&!nav.includes('#admin/data')&&!nav.includes('#admin/clients')&&!nav.includes('#admin/schools/create'),'short sidebar: '+nav.join(' '));
 ok(!(await r.$('[data-p77b="sB1"]'))&&!!(await r.$('[data-p77b="sA1"][data-st=wait]'))&&!!(await r.$('[data-p77b="sA2"][data-st=none]')),'only his buildings; the completed one is ready for sign-off');
 ok(!(await r.$('[data-p77ok="building:sA2"]'))&&!(await r.$('[data-p77ok="project:p1"]')),'no sign-off for an unfinished building or project');
 await r.click('[data-p77ok="building:sA1"]');await r.waitForSelector('[data-p77b="sA1"][data-st=approved]');
 ok(M.so77.length===1&&M.so77[0].decision==='approved'&&M.so77[0].ref==='sA1','he approves the completed building');
 ok(!(await r.$('[data-p77ok="building:sA1"]')),'an approved building has no more buttons');
 // NV143: sign-off per project — the project's own value wins over the contract
 {const P1=M.db.nv_projects.find(x=>x.id==='p1'),A2=M.db.nv_schools.find(x=>x.id==='sA2');M.sub.signoff=false;P1.signoff=true;A2.completed_at=new Date().toISOString();
  await r.evaluate(async()=>{S.projects=undefined;await Cloud.pull().catch(()=>{});await P74.load();await vPortal77()});await r.waitForSelector('[data-p77b="sA2"]');
  ok(!!(await r.$('[data-p77ok="building:sA2"]')),'NV143: contract off but project P1 on → the building can be signed off');
  P1.signoff=false;M.sub.signoff=true;await r.evaluate(async()=>{S.projects=undefined;await Cloud.pull().catch(()=>{});await P74.load();await vPortal77()});await r.waitForSelector('[data-p77b="sA2"]');
  ok(!(await r.$('[data-p77ok="building:sA2"]'))&&!(await r.$('[data-p77ok="project:p1"]')),'NV143: contract on but project P1 off → no sign-off buttons');
  delete P1.signoff;A2.completed_at=null;await r.evaluate(async()=>{S.projects=undefined;await Cloud.pull().catch(()=>{});await P74.load();await vPortal77()});await r.waitForSelector('[data-p77b="sA2"]')}
 ok(await r.evaluate(()=>[...document.querySelectorAll('.nv73-c,.nv73-b,.nv73-ok')].every(e=>getComputedStyle(e).display==='none')),'the team counters are hidden for the client');
 ok(!!(await r.$('#p77Log'))&&/معتمد/.test(await r.textContent('#p77Log')),'the sign-off log shows it');
 // NV118: a rejection asks solvix-mail to mail the team
 M.db.nv_schools.push({id:'sA3',ident:'A3',moe:'',name:'مبنى أ3',status:'active',project_id:'p1',completed_at:new Date().toISOString()});await r.reload();await r.waitForSelector('[data-p77no="building:sA3"]');
 await r.click('[data-p77no="building:sA3"]');await r.waitForSelector('[data-p77b="sA3"][data-st=rejected]');await new Promise(x=>setTimeout(x,400));
 ok(M.mails.some(m=>m.fn==='solvix-mail'&&m.body&&m.body.kind==='signoff'&&m.body.id===M.so77[M.so77.length-1].id),'NV118: the rejection asks solvix-mail to mail the team');
 await r.screenshot({path:B+'/shots/nv77_portal.png',fullPage:true});
 await r.evaluate(()=>location.hash='#admin/live');await r.waitForFunction(()=>/غير متاحة لحسابك/.test(document.querySelector('.app-main').textContent));ok(true,'pages outside the portal are closed');
 await r.evaluate(()=>location.hash='#admin/collections');await r.waitForSelector('.app-main');await new Promise(x=>setTimeout(x,800));ok(!(await r.$('.app-main [href$="/edit"]'))&&!/غير متاحة/.test(await r.textContent('.app-main')),'the assets page opens read only');
 ok(!/تحتاج تحديثاً/.test(await r.textContent('.app-main')),'no database notice for the client');await r.screenshot({path:B+'/shots/nv77_assets.png',fullPage:true});
 // ---- management sees the client's decision
 await o.evaluate(()=>location.hash='#admin/portal');await o.waitForSelector('[data-p77b="sA1"][data-st=approved]');ok(!(await o.$('[data-p77ok]')),'management sees the sign-offs but cannot sign for the client');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
