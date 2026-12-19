// NV58: the public front page (site connection, visitor not signed in), «اطلب عرضاً» → nv_lead_new, WhatsApp after sending,
// «طلبات العملاء» for the system Admin, the contact settings card, and a customer project link that still opens the sign-in page.
// nv_lead_new / nv_leads_list / nv_lead_set are answered here like migration 053 (the SQL itself is tested in tests/nv58.sql).
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const leads=[];const handle=M.handle;let rpcUser=null;
M.handle=j=>{const s=JSON.parse(j),a=s.args||{};const R=(data,error)=>JSON.stringify({data:data===undefined?null:data,error:error?{message:error}:null});
  if(s.op==='rpc'&&s.fn==='nv_lead_new'){const p=a.p||{};if(p.website)return R({ok:true});if(!p.name||p.name.trim().length<2)return R(null,'name required');const ph=String(p.phone||'').replace(/[^0-9+]/g,'');if(ph.replace(/\D/g,'').length<7)return R(null,'phone required');
    if(leads.filter(l=>l.phone===ph).length>=3)return R(null,'too many requests');const l={id:'l'+(leads.length+1),created_at:new Date().toISOString(),name:p.name.trim(),company:p.company||'',phone:ph,email:(p.email||'').toLowerCase(),city:p.city||'',buildings:p.buildings?+p.buildings:null,assets:p.assets?+p.assets:null,message:p.message||'',source:String(p.source||'site').slice(0,40),status:'new',note:''};leads.push(l);return R({ok:true,id:l.id})}
  if(s.op==='rpc'&&s.fn==='nv_leads_list'){if((s.user&&s.user.id)!=='u-sys')return R(null,'only the system Admin');return R(leads.slice().reverse())}
  if(s.op==='rpc'&&s.fn==='nv_lead_set'){if((s.user&&s.user.id)!=='u-sys')return R(null,'only the system Admin');const l=leads.find(x=>x.id===a.p_id);if(!l)return R(null,'request not found');Object.assign(l,{status:a.p_status,note:a.p_note,handled_at:new Date().toISOString()});return R(null)}
  return handle(j)};
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async(vp,site)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vp});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));
  if(site)await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);
  await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 M.db.nv_settings[0].data.contact={company:'Solvix',whatsapp:'966512345678',phone:'+966 11 000 0000',email:'sales@solvix.test'};
 // 1) a visitor on a phone
 const v=await mk({width:390,height:844},true);await v.goto(U);await v.waitForSelector('.lp58 h1',{timeout:30000});
 ok(/مصوَّر ومرقَّم وموثَّق/.test(await v.textContent('.lp58 h1')),'the front page opens at the site address');
 ok(await v.$eval('#lp58Nav a.on',a=>a.textContent.trim()==='الرئيسية'&&a.getAttribute('href')==='#home'),'tab «الرئيسية» is first and active');
 ok(await v.$$eval('#lp58Nav a',a=>a.length===12&&a.slice(0,3).every(x=>{const r=x.getBoundingClientRect();return r.width>0&&r.top<140&&r.left>=0&&r.right<=innerWidth})),'phone: the tab strip is visible under the logo without a menu');
 ok(await v.$$eval('.lp58 .vs li',x=>x.length)===10&&await v.$$eval('.lp58 .ex',x=>x.length)===10,'home: «قبل / بعد» and «استكشف المنصة» cards');
 ok(!(await v.$('.lp58 .f'))&&!(await v.$('.lp58 .steps'))&&!(await v.$('.lp58 .who'))&&!(await v.$('.lp58 details')),'home does not repeat the sub-pages');
 ok(await v.$$eval('.lp58 .ex',a=>a.map(x=>x.getAttribute('href')).join())==='#home/features,#home/how,#home/projects,#home/tour,#home/who,#home/team,#home/faq,#home/price,#home/demo,#home/signup','explore cards lead to each page');
 const body=await v.$eval('.lp58',e=>e.textContent+' '+e.outerHTML.replace(/data:[^"']+/g,''));ok(!/rakizora|ركيزورا|راكيزورا|شلفا|shalfa/i.test(body+await v.title()),'no mention of any other company');
 ok(await v.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'no horizontal scroll at 390 px');
 ok(await v.$$eval('.lp58 img:not(.brand img):not(.fl)',im=>im.length>=2&&im.every(i=>/^data:image\/jpeg/.test(i.src))),'screenshots are inside the page (offline)');
 const tab=async(k,t)=>{await v.click(`#lp58Nav a[data-lp58=${k}]`);await v.waitForSelector(`.lp58[data-page=${k}]`);return v.evaluate(()=>location.hash)};
 ok(await tab('features')==='#home/features'&&await v.$$eval('.lp58 .f',x=>x.length)===10&&await v.$$eval('.lp58 .fg',x=>x.length)===3&&await v.$eval('#lp58Nav a.on',a=>a.dataset.lp58==='features'),'«المميزات» opens its own page #home/features (10 features, tab active)');
 ok(await tab('how')==='#home/how'&&await v.$$eval('.lp58 .steps li',x=>x.length)===5,'«كيف يعمل» → #home/how');
 ok(await tab('tour')==='#home/tour'&&await v.$$eval('.lp58 .show',x=>x.length)===3,'«جولة في المنصة» → #home/tour');
 ok(await tab('who')==='#home/who'&&await v.$$eval('.lp58 .who article',x=>x.length)===6,'«لمن» → #home/who');
 ok(await tab('faq')==='#home/faq'&&await v.$eval('#lp58Nav a.on',a=>{const r=a.getBoundingClientRect();return r.left>=0&&r.right<=innerWidth})&&await v.$$eval('.lp58 details',x=>x.length)===7,'«الأسئلة الشائعة» → #home/faq');
 await v.goBack();await v.waitForSelector('.lp58[data-page=who]');ok(true,'browser back returns to the previous tab');
 await v.goto(U+'#home/tour');await v.waitForSelector('.lp58[data-page=tour]');ok(/جولة في المنصة/.test(await v.title()),'a tab address opens directly (title follows)');
 ok(await tab('request')==='#home/request','«اطلب عرضاً» → #home/request');
 ok(/wa\.me\/966512345678/.test(await v.getAttribute('[data-lp58-wa]','href')),'contact block: WhatsApp from the settings');
 await v.click('#lp58Nav a[data-lp58=home]');await v.waitForSelector('.lp58[data-page=home]');ok(await v.evaluate(()=>location.hash)==='#home','«الرئيسية» → #home');
 await v.click('.hero .ctas button');await v.waitForTimeout(400);ok(await v.$eval('#journey58',e=>{const r=e.getBoundingClientRect();return r.top<innerHeight&&r.bottom>0}),'«اختر طريقة البدء» scrolls to the three paths');
 await v.click('#journey58 a[href="#home/request?path=enterprise"]');await v.waitForSelector('.lp58[data-page=request]');await v.waitForSelector('#lp58Form');ok((await v.$eval('#lp58Path',e=>e.value))==='enterprise','the enterprise path preselects «اجتماع المؤسسات»');
 await v.click('#lp58Send');ok(/اكتب اسمك/.test(await v.textContent('#lp58Msg2'))&&leads.length===0,'name required, nothing sent');
 await v.fill('#lp58Name','سالم الغامدي');await v.fill('#lp58Phone','12');await v.click('#lp58Send');ok(/رقم جوال/.test(await v.textContent('#lp58Msg2')),'phone checked');
 await v.fill('#lp58Phone','0501234567');await v.fill('#lp58Company','جهة الاختبار');await v.fill('#lp58Email','Salem@Test.com');await v.fill('#lp58City','جدة');await v.fill('#lp58Bld','25');await v.fill('#lp58Msg','حصر أصول 25 مبنى');
 await v.click('#lp58Send');await v.waitForSelector('#lp58Done');
 ok(leads.length===1&&leads[0].name==='سالم الغامدي'&&leads[0].phone==='0501234567'&&leads[0].buildings===25&&leads[0].company==='جهة الاختبار'&&leads[0].source==='enterprise','the request is saved in the database with its path');
 const wa=await v.getAttribute('#lp58Wa','href');ok(/^https:\/\/wa\.me\/966512345678\?text=/.test(wa)&&/%D8%B3%D8%A7%D9%84%D9%85/.test(wa),'after sending: WhatsApp button with the request text');
 await v.click('#lp58Done a[href="#login"]');await v.waitForSelector('#pw');ok(true,'«دخول العملاء» opens the sign-in page');
 ok(await v.getAttribute('.sx-brand','href')==='#home','the sign-in logo leads back to the front page');
 ok(await v.$eval('.sx-hero62 img',i=>i.complete&&i.naturalWidth===1000&&/^data:image\/jpeg/.test(i.src))&&!(await v.$('.sx-hero h1')),'sign-in page: the product image replaces the drawn hero');
 ok(!(await v.$('.sx-nav')),'the sign-in page has no tabs (الرئيسية، عن النظام…)');
 // 2) the system Admin
 const s=await mk({width:1280,height:900},true);await s.goto(U+'#login');await s.waitForSelector('#pw');await s.fill('#em','sys@x.com');await s.fill('#pw','syspass');await s.click('button[type=submit]');await s.waitForSelector('.app-sidebar');
 await s.goto(U);await s.waitForSelector('.app-sidebar');ok(!(await s.$('.lp58')),'signed in: the bare address goes to the platform, not the front page');
 await s.waitForFunction(()=>{const b=document.querySelector('a[href="#admin/leads"] [data-l58n]');return b&&b.textContent==='1'},null,{timeout:15000}).then(()=>ok(true,'sidebar «طلبات العملاء» with 1 new'),()=>ok(false,'sidebar «طلبات العملاء» with 1 new'));
 await s.goto(U+'#admin/leads');await s.waitForSelector('[data-kpi=leads]');ok(await s.getAttribute('[data-kpi=leads]','data-val')==='1,1,0,0,0','leads page: counts by status');
 ok(/salem@test.com/.test(await s.textContent('#l58Body'))&&/wa\.me\/966501234567/.test(await s.getAttribute('[data-l58row] .bi-whatsapp >> xpath=..','href')),'contact links (phone 05… → 9665…)');
 await s.selectOption('[data-l58s]','contacted');await s.fill('[data-l58note]','اتصلنا وحددنا موعد عرض');await s.click('[data-l58save]');
 await s.waitForFunction(()=>document.querySelector('[data-kpi=leads]').dataset.val==='1,0,1,0,0');ok(leads[0].status==='contacted'&&leads[0].note==='اتصلنا وحددنا موعد عرض','status and note saved');
 await s.click('[data-l58st=new]');ok(/لا توجد طلبات بهذا الفلتر/.test(await s.textContent('#l58Body')),'status filter');
 await s.goto(U+'#admin/settings');await s.waitForSelector('#lp58Card');ok(await s.inputValue('#lp58_wa')==='966512345678','settings card shows the contact details');
 await s.fill('#lp58_wa','00966598765432');await s.fill('#lp58_email','hello@solvix.test');await s.click('#f button[type=submit]');await s.waitForSelector('.alert-success');
 const c=M.db.nv_settings[0].data.contact||{};ok(c.whatsapp==='966598765432'&&c.email==='hello@solvix.test','contact saved in the database (leading zeros removed)');
 await s.goto(U+'#home/request');await s.waitForSelector('.lp58');ok(/966598765432/.test(await s.getAttribute('[data-lp58-wa]','href')),'#home previews the front page with the new number');
 // 3) the owner does not see the requests
 const o=await mk({width:1280,height:900},true);await o.goto(U+'#login');await o.waitForSelector('#pw');await o.fill('#em','admin@x.com');await o.fill('#pw','adminpass');await o.click('button[type=submit]');await o.waitForSelector('.app-sidebar');
 ok(!(await o.$('a[href="#admin/leads"]')),'the owner has no «طلبات العملاء»');await o.goto(U+'#admin/leads');await o.waitForTimeout(800);ok(!(await o.$('[data-kpi=leads]')),'the owner cannot open the page');
 // 4) a customer project opened with its own connection still starts at the sign-in page
 const k=await mk({width:390,height:844},false);await k.goto(U);await k.waitForSelector('#pw',{timeout:30000});ok(!(await k.$('.lp58')),'customer project: sign-in page, no front page');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
