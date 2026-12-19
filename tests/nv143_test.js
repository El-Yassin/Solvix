// NV143: clients page tabs, project logos and handover sign-off (registry → owner database), reports take their project's logos. Mock Supabase.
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
 // ---- 1) clients page tabs
 await a.evaluate(()=>{localStorage.removeItem('nv143_tab');C143.tab='dash';location.hash='#admin/clients'});await a.waitForSelector('#c143tabs');
 const tabs=await a.$$eval('#c143tabs [data-c143t]',x=>x.map(e=>e.dataset.c143t).join(','));
 ok(/^dash,list,form(,pool)?,all$/.test(tabs),'tabs: dashboard, owners, add / edit'+(tabs.endsWith('pool')?', trial slots':'')+' — '+tabs);
 ok(await a.isVisible('#d75')&&!(await a.isVisible('#clientForm'))&&!(await a.isVisible('[data-client-edit]'))&&!(await a.isVisible('#clientReminders')),'the owners dashboard opens first; the form and the cards are in their tabs');
 ok(await a.$$eval('#c143tabs a',x=>x.map(e=>e.getAttribute('href')).join('|'))==='#admin/pprojects|#admin/contracts|#admin/billing','shortcuts to projects, contracts and invoices');
 await a.click('[data-c143t=list]');ok(await a.isVisible('[data-c143=list] [data-client-edit]')&&!(await a.isVisible('#d75'))&&/2/.test(await a.textContent('[data-c143t=list] b')),'«المُلّاك» shows the owner cards with their count');
 await a.click('[data-c143=list] [data-client-edit]');await a.waitForSelector('#clientForm',{state:'visible'});ok(await a.$eval('[data-c143t=form]',e=>e.classList.contains('on')),'«تعديل» opens the form tab');
 ok(await a.$eval('#c143def',d=>!d.open&&!!d.querySelector('#cl_signoff')&&!!d.querySelector('#cl_logos81')),'the owner logos / sign-off are folded as defaults for projects without their own');
 await a.click('[data-c143t=all]');ok(await a.isVisible('#d75')&&await a.isVisible('#clientForm')&&await a.isVisible('[data-c143=list] [data-client-edit]'),'«كل الأقسام» shows the whole page');
 await a.click('[data-c143t=list]');await a.reload();await a.waitForSelector('#c143tabs');ok(await a.$eval('[data-c143t=list]',e=>e.classList.contains('on')),'the last tab is remembered (the form is not)');
 // ---- 2) project page: logos and handover sign-off
 M.p98.reg.push({id:'73333333-3333-3333-3333-333333333333',client_id:C1,code:'QSM-01',name:'حصر القصيم',kind:'baseline',status:'active',starts_on:null,ends_on:null,notes:'',agreement:{},remote_id:null,sync_status:'pending',created_at:iso(0)});
 await a.evaluate(()=>location.hash='#admin/pprojects/73333333-3333-3333-3333-333333333333');await a.waitForSelector('[data-pp98t=brand]');
 await a.click('[data-pp98t=brand]');await a.waitForSelector('#b143');ok(await a.getAttribute('[data-kpi=b143so]','data-val')==='default','the project follows the owner contract by default');
 const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAYAAACp8Z5+AAAAFklEQVR4nGNkYPj/n4GBgYGJAQoYAQAT7AIBGx0ZRQAAAABJRU5ErkJggg==','base64');
 await a.setInputFiles('#b143 [data-l81f=consultant]',{name:'c.png',mimeType:'image/png',buffer:png});await a.waitForSelector('#b143 [data-l81pv=consultant] img');
 await a.fill('#b143 [data-l81n=consultant]','مكتب الاستشاري');await a.check('[name=b143so][value=on]');await a.click('#b143save');
 await a.waitForFunction(()=>document.querySelector('[data-kpi=b143so]')?.dataset.val==='on');
 const R=M.p98.reg.find(x=>x.code==='QSM-01'),RP=(M.p98.remote[C1]||[]).find(x=>x.code==='QSM-01');
 ok(/^data:image\/png;base64,/.test((R.logos||{}).consultant)&&R.logos.names.consultant==='مكتب الاستشاري'&&R.signoff===true,'saved on the project: consultant logo + name, sign-off on');
 ok(RP&&RP.signoff===true&&/^data:image/.test((RP.logos||{}).consultant),'and sent to the owner database with the project');
 ok(/✓/.test(await a.textContent('[data-pp98t=brand]')),'the tab shows the project has its own setting');
 await a.check('[name=b143so][value=default]');await a.click('#b143 [data-l81x=consultant]');await a.click('#b143save');await a.waitForFunction(()=>document.querySelector('[data-kpi=b143so]')?.dataset.val==='default');
 ok(R.logos===null&&R.signoff===null,'cleared: back to the owner logos and contract');
 // ---- 3) reports take the logos of their project
 const lg=await a.evaluate(()=>{S.settings.logos={owner:'data:image/png;base64,GENERAL'};S.projects=[{id:'pA',code:'A',name:'A',status:'active',logos:{owner:'data:image/png;base64,PROJA'}},{id:'pB',code:'B',name:'B',status:'active',logos:null}];
  const r=[logosHtml81({__p:'pA'}),logosHtml81({__p:'pB'}),logosHtml81({__p:''})].map(h=>/PROJA/.test(h)?'A':/GENERAL/.test(h)?'G':'-');P74.set('pA');r.push(/PROJA/.test(logosHtml81())?'A':'G');P74.set('');r.push(/GENERAL/.test(logosHtml81())?'G':'A');return r.join('')});
 ok(lg==='AGGAG','project A uses its logos; B and buildings without project use the general ones; the chosen project drives the other reports: '+lg);
 await a.setViewportSize({width:390,height:800});await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('#c143tabs');
 ok(await a.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+1),'tabs fit a phone width');
 ok(!errs.length,'no page errors'+(errs.length?' '+errs.join(' | '):''));await br.close()})().catch(e=>{console.error(e);process.exit(1)});
