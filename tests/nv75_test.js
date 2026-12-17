// NV75: parts of the platform per client (hidden pages, subscription card) and the provider owner dashboard on the clients page — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];
 const mk=async(vw)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vw||{width:1280,height:900}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.type()==='prompt'?d.accept(/إنهاء/.test(d.message())?'إنهاء':d.defaultValue()):d.accept());return {ctx,p}};
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const signIn=async(p,em,pw,sel)=>{await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector(sel)};
 const S1=await mk();const a=S1.p;await signIn(a,'sys@x.com','syspass','#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 // ---- client side: no modules list = every part
 const S2=await mk();const o=S2.p;await signIn(o,'admin@x.com','adminpass','.app-sidebar');
 const has=async h=>!!(await o.$(`.sidebar-menu a[href="${h}"]`));
 ok(await has('#admin/reports')&&await has('#admin/live')&&await has('#admin/projects'),'no parts list: every page is in the sidebar');
 // ---- the provider turns reports and live off
 M.sub.modules={ai:true,recon:true,live:false,reports:false,analytics:true,map:true,projects:true};
 await o.goto(U+'#admin');await o.reload();await o.waitForSelector('.app-sidebar');await o.waitForFunction(()=>Cloud.sub&&Cloud.sub.modules);await o.evaluate(()=>route());await o.waitForSelector('.app-sidebar');
 ok(!(await has('#admin/reports'))&&!(await has('#admin/live'))&&await has('#admin/projects')&&await has('#admin/map'),'reports and live leave the sidebar, the others stay');
 await o.evaluate(()=>location.hash='#admin/reports');await o.waitForFunction(()=>(document.querySelector('.app-main')||{}).textContent?.includes('غير مشمول في اشتراككم'));ok(true,'#admin/reports shows «غير مشمول في اشتراككم»');
 await o.evaluate(()=>location.hash='#admin/live');await o.waitForFunction(()=>(document.querySelector('.app-main')||{}).textContent?.includes('المتابعة المباشرة» غير مشمول'));ok(true,'#admin/live is closed too');
 await o.evaluate(()=>location.hash='#admin/projects');await o.waitForSelector('#p74Box');ok(true,'a part that is on still opens');
 await o.evaluate(()=>location.hash='#admin/subscription');await o.waitForSelector('[data-kpi=mods75]');const mv=await o.getAttribute('[data-kpi=mods75]','data-val');ok(mv==='ai,recon,analytics,map,projects','subscription page lists the parts on: '+mv);
 ok(await o.evaluate(()=>!modOn('reports')&&modOn('ai')&&!modOn('zzz')),'modOn follows the list (unknown key = off)');
 M.sub.modules={...M.sub.modules,projects:false};await o.reload();await o.waitForFunction(()=>Cloud.sub&&Cloud.sub.modules&&Cloud.sub.modules.projects===false);
 ok(await o.evaluate(()=>{localStorage.setItem(P74.key(),'x');return P74.cur()===''&&p74Switch()===''}),'projects off: no project picker and no project filter');
 M.sub.modules=null;
 // ---- provider: owner dashboard
 const day=864e5,iso=d=>new Date(Date.now()+d*day).toISOString();
 M.clients.push(
  {id:'11111111-1111-1111-1111-111111111111',name:'عميل أ',contact_name:'أحمد',email:'a@client.test',cc:[],portal_url:'https://portal.example/index.html',plan:'yearly',status:'active',mail_status:'sent',ends_at:iso(200),grace_days:7,max_schools:100,max_assets:5000,max_field:10,max_staff:3,max_projects:2,modules:null,
   __usage:{schools:40,schools_done:10,assets:1200,assets_30:300,assets_7:80,field:4,staff:2,projects:1,active_7:3,last_asset:iso(0),last_seen:iso(0),sub:{}}},
  {id:'22222222-2222-2222-2222-222222222222',name:'عميل ب',contact_name:'سعد',email:'b@client.test',cc:[],portal_url:'https://portal.example/index.html',plan:'half',status:'active',mail_status:'sent',ends_at:iso(12),grace_days:7,max_schools:50,max_assets:1000,max_field:5,max_staff:2,max_projects:null,modules:{ai:false,recon:true},
   __usage:{schools:48,assets:990,assets_30:0,field:5,staff:1,projects:0,active_7:0,last_asset:iso(-40),last_seen:iso(-30),sub:{}}},
  {id:'33333333-3333-3333-3333-333333333333',name:'عميل ج',contact_name:'خالد',email:'c@client.test',cc:[],portal_url:'https://portal.example/index.html',plan:'trial',status:'active',mail_status:'sent',ends_at:iso(-20),grace_days:7,max_schools:null,max_field:null,max_staff:null,max_assets:null,modules:null});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('#d75');
 const kv=async()=>(await a.getAttribute('[data-kpi=owner75]','data-val'));ok(await kv()==='3,2,1,1,0,0,0','before the first usage read: 3 clients, 2 active, 1 expiring, 1 expired: '+await kv());
 await a.click('#d75Refresh');await a.waitForFunction(()=>document.querySelector('#d75')&&!/لم يُحدَّث بعد/.test(document.querySelector('#d75').textContent));
 ok(M.mails.some(m=>m.fn==='client-manager'&&m.body.action==='usage'),'refresh calls client-manager «usage»');
 ok(await kv()==='3,2,1,1,1,1,1','after usage: near the limit 1 (B), idle 1 (B), connection error 1 (C): '+await kv());
 const rowTxt=id=>a.textContent(`#d75T tr[data-d75row="${id}"]`);
 ok((await rowTxt('22222222-2222-2222-2222-222222222222')).includes('قرب الحد'),'client B is flagged near its limits');
 ok(/1,200|1200|١٬٢٠٠/.test(await rowTxt('11111111-1111-1111-1111-111111111111')),'client A shows its assets');
 await a.click('[data-d75f="expiring"]');ok(await a.$$eval('#d75T tbody tr[data-d75row]',r=>r.length)===1,'filter «ينتهي خلال 30 يوماً» = 1 row');
 await a.click('[data-d75f="all"]');await a.fill('#d75Q','c@client');await a.waitForFunction(()=>document.querySelectorAll('#d75T tbody tr[data-d75row]').length===1);ok(true,'search by e-mail');
 await a.fill('#d75Q','');await a.waitForFunction(()=>document.querySelectorAll('#d75T tbody tr[data-d75row]').length===3);
 // edit client B: the form shows its project limit and parts, saving sends them
 await a.evaluate(()=>{const b=document.querySelector('[data-client-edit="22222222-2222-2222-2222-222222222222"]');b&&b.click()});await a.waitForFunction(()=>document.querySelector('#cl_id').value.startsWith('2222'));
 ok(await a.evaluate(()=>!document.querySelector('#cl_mod_all').checked&&document.querySelector('[data-clmod=recon]').checked&&!document.querySelector('[data-clmod=ai]').checked&&!document.querySelector('[data-clmod=map]').checked),'the parts of client B are shown');
 await a.fill('#cl_max_projects','4');await a.check('[data-clmod=map]');await a.click('#clientSave');
 await a.waitForFunction(()=>!document.querySelector('#cl_id')||document.querySelector('#cl_id').value==='');
 const B2=M.clients.find(c=>c.id.startsWith('2222'));ok(B2.max_projects===4&&B2.modules.map===true&&B2.modules.ai===false&&B2.modules.recon===true,'saved: project limit 4 and parts '+JSON.stringify(B2.modules));
 await a.waitForSelector('#d75');await a.click('#cl_mod_all');await a.click('#cl_mod_all');ok(await a.evaluate(()=>[...document.querySelectorAll('[data-clmod]')].every(x=>x.disabled&&x.checked)),'«كل الأجزاء» ticks and locks every part');
 await a.evaluate(()=>scrollTo(0,0));await a.screenshot({path:B+'/shots/nv75_owner.png'});
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close()})();
