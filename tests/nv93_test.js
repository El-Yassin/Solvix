// NV93: feature status (launched / trial / coming soon) set by the system Admin, and extra survey fields (drop lists) in the field form.
// Cloud part on the mock (tests/mock-server.js), field part in offline mode (?local) like nv91_test. SQL in tests/nv93.sql.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const route=async ctx=>ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const mk=async(vp,site)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vp||{width:1280,height:900}});await route(ctx);
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));if(site)await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);
  await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 const signIn=async(p,em,pw)=>{await p.goto(U+'#login');await p.waitForSelector('#pw');await p.fill('#em',em);await p.fill('#pw',pw);await p.click('button[type=submit]');await p.waitForSelector('.app-sidebar')};
 // 1) the system Admin sets the status
 const s=await mk(null,true);await signIn(s,'sys@x.com','syspass');await s.evaluate(()=>location.hash='#admin/system');await s.waitForSelector('#ft93Card');
 ok(await s.locator('#ft93Card tr[data-ft93]').count()>=20,'status table lists the pages and features');
 ok(await s.isChecked('#ft93_recon_proj_soon'),'reconciliation projects start as «قريباً» (as before)');
 for(const [k,v] of [['map','soon'],['reports','beta'],['help','soon'],['ocr','beta'],['recon_proj','beta']])await s.click(`label[for=ft93_${k}_${v}]`);
 await s.click('#ft93Save');await s.waitForFunction(()=>!document.querySelector('#ft93Card tr[data-ft93="map"]')||document.querySelector('#ft93_map_soon').checked,null,{timeout:8000});await s.waitForSelector('#ft93Card');
 for(let i=0;i<40&&!(M.db.nv_settings[0].data.features||{}).map;i++)await s.waitForTimeout(250);const F=M.db.nv_settings[0].data.features||{};ok(F.map==='soon'&&F.reports==='beta'&&F.help==='soon'&&F.recon_proj==='beta'&&!('projects' in F),'saved: only the changed parts ('+JSON.stringify(F)+')');
 await s.evaluate(()=>location.hash='#admin/projects');await s.waitForTimeout(600);ok(!!(await s.$('.app-sidebar a[href="#admin/map"] .ft93-s')),'system Admin still sees «خريطة المباني» with «قريباً»');
 ok(await s.isVisible('.app-sidebar a[href="#admin/reports"] .ft93-b'),'«التقارير» carries «تجريبي» in the sidebar');
 await s.evaluate(()=>location.hash='#admin/reports');await s.waitForSelector('[data-ft93ban="beta"]');ok(true,'trial notice on the reports page');
 await s.evaluate(()=>location.hash='#admin/map');await s.waitForSelector('[data-ft93ban="soon"]');ok(true,'system Admin opens a «قريباً» page with a notice');
 // 2) another account
 const a=await mk(null,true);await signIn(a,'admin@x.com','adminpass');await a.waitForTimeout(800);
 ok(!(await a.isVisible('.app-sidebar a[href="#admin/map"]')),'«قريباً» page hidden from the sidebar for others');
 await a.evaluate(()=>location.hash='#admin/map');await a.waitForFunction(()=>/هذه الصفحة قريباً/.test(document.body.innerText),null,{timeout:10000}).then(()=>ok(true,'opening its address shows «هذه الصفحة قريباً»'),()=>ok(false,'opening its address shows «هذه الصفحة قريباً»'));
 await a.waitForFunction(()=>document.body.classList.contains('ft93-x-help'),null,{timeout:5000}).catch(()=>{});ok(!(await a.isVisible('#sp92Btn')),'help button hidden while «قريباً»');
 ok(await a.evaluate(()=>getComputedStyle(document.body).getPropertyValue('--x')===''&&document.body.classList.contains('ft93-b-ocr')),'trial tag class for the nameplate reader');
 await a.evaluate(()=>location.hash='#admin/projects');await a.waitForTimeout(800);await a.evaluate(()=>p74Form({}));await a.waitForSelector('#pf_kind');
 const kinds=await a.$$eval('#pf_kind option',o=>o.map(x=>({v:x.value,d:x.disabled,t:x.textContent})));const rc=kinds.find(x=>x.v==='reconciliation');
 ok(rc&&!rc.d&&rc.t.includes('تجريبي'),'reconciliation project type opened as «تجريبي»: '+(rc&&rc.t));
 const r0=await a.evaluate(async()=>{const c=await Cloud.sb();const r=await c.rpc('nv_settings_save',{p_expected:Cloud.settingsRow(),p_data:{features:{map:'on'}}});return r.error&&r.error.message});
 ok(/not allowed/.test(r0||''),'only the system Admin may change the status');
 // 3) extra survey fields (an owner with the settings permission)
 await a.goto(U+'#admin/asset-fields');await a.reload();await a.waitForSelector('#af93Add',{state:'visible'});
 await a.click('#af93Add');await a.fill('#af93 [data-afi="0"] [data-af=l]','حالة الطلاء');await a.selectOption('#af93 [data-afi="0"] [data-af=t]','select');
 await a.fill('#af93 [data-afi="0"] [data-af=opts]','جيد\nمتقشر\nيحتاج إعادة');await a.check('#af93 [data-afi="0"] [data-af=req]');await a.fill('#af93 [data-afi="0"] [data-af=d]','انظر إلى جدار الأصل');
 await a.click('#af93Add');await a.fill('#af93 [data-afi="1"] [data-af=l]','عدد المراوح');await a.selectOption('#af93 [data-afi="1"] [data-af=t]','number');
 ok(await a.isVisible('#af93 [data-afi="0"] .pv select'),'preview shows a drop list');
 await a.click('#af93Save');await a.waitForTimeout(800);const AF=(M.db.nv_settings[0].data.afields||{}).fields||[];
 ok(AF.length===2&&AF[0].t==='select'&&AF[0].opts.length===3&&AF[0].req===true&&AF[0].k==='f1'&&AF[1].k==='f2','fields saved ('+AF.map(x=>x.k+':'+x.t).join(',')+')');
 await a.click('#af93Add');await a.selectOption('#af93 [data-afi="2"] [data-af=t]','select');await a.fill('#af93 [data-afi="2"] [data-af=l]','قائمة فارغة');await a.click('#af93Save');
 ok((await a.textContent('#af93E')).includes('خيارات'),'a drop list without options is refused');
 // 4) the public front page
 const v=await mk({width:1280,height:900},true);await v.goto(U+'#home/projects');await v.waitForSelector('.pt[data-pt="reconciliation"] [data-ft93pb]',{timeout:10000}).catch(()=>{});
 ok((await v.getAttribute('.pt[data-pt="reconciliation"] [data-ft93pb]','data-ft93pb').catch(()=>null))==='beta','front page tags the reconciliation card «تجريبي»');
 ok(!(await v.$('.pt[data-pt="baseline"] [data-ft93pb]')),'launched types carry no tag');
 // 5) the field form (offline mode)
 const ctx=await br.newContext({viewport:{width:430,height:900}});await route(ctx);const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());
 await p.goto(U+'?local#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 await p.evaluate(()=>{S.settings.afields={fields:[{k:'f1',l:'حالة الطلاء',t:'select',opts:['جيد','متقشر'],req:true,on:true,d:'انظر إلى جدار الأصل'},{k:'f2',l:'عدد المراوح',en:'Fans',t:'number',on:true},{k:'f3',l:'موقوف',t:'text',on:false}]};save('settings')});
 const num=await p.evaluate(()=>S.employees[0].number);
 await p.goto(U+'?local#login');await p.waitForSelector('#employee-id, #screen-data');if(await p.$('#employee-id')){await p.fill('#employee-id',num);await p.click('button[type=submit]')}await p.waitForSelector('#screen-data');await p.click('#homeStart');
 await p.waitForSelector('#q');await p.fill('#q',await p.evaluate(()=>S.schools[2].moe));await p.waitForSelector('#res li');await p.click('#res li >> nth=0');if(await p.$('#school-image'))await p.setInputFiles('#school-image',B+'/a.png');await p.click('#next');
 await p.waitForSelector('#floor-select');await p.selectOption('#floor-select','الأرضي');await p.selectOption('#room-number','1');await p.selectOption('#room-name',await p.$eval('#room-name',s=>[...s.options].find(o=>o.dataset.nameEn==='Class').value));await p.click('#submit-btn');await p.waitForSelector('#xf93');
 ok(await p.locator('#xf93 [data-xf]').count()===2,'field form shows the 2 active fields (the stopped one is hidden)');
 ok(await p.evaluate(()=>{const s=document.querySelector('#xf93_f1');return s.tagName==='SELECT'&&s.required&&s.options.length===3}),'drop list with its options, required');
 ok((await p.textContent('#xf93')).includes('انظر إلى جدار الأصل'),'description shown under the field');
 await p.selectOption('#xf93_f1','متقشر');await p.fill('#xf93_f2','3');await p.evaluate(()=>document.querySelector('#f').dispatchEvent(new Event('submit',{cancelable:true})));
 const xf=await p.evaluate(()=>curColl().xf);ok(xf&&xf.f1==='متقشر'&&xf.f2==='3','values kept on the asset ('+JSON.stringify(xf)+')');
 await p.screenshot({path:B+'/shots/93-field.png',fullPage:true}).catch(()=>{});
 const id=await p.evaluate(()=>{const c=curColl();Object.assign(c,{no:9301,submitted_at:now(),type_id:S.types[0].id,category_id:S.types[0].cat});save('collections');return c.id});
 const cols=await p.evaluate(()=>EXPORT_HEAD);ok(cols.includes('حالة الطلاء')&&cols.includes('Fans'),'register export has the field columns');
 await p.setViewportSize({width:1280,height:900});await p.evaluate(id=>location.hash='#admin/collections/'+id,id);await p.waitForSelector('#xf93v');
 ok((await p.textContent('#xf93v')).includes('متقشر'),'asset page shows the extra fields');
 await p.evaluate(id=>location.hash='#admin/collections/'+id+'/edit',id);await p.waitForSelector('#xf93');ok(await p.inputValue('#xf93_f2')==='3','admin edit form carries the values');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close()})().catch(e=>{console.log('FAIL',e.message);process.exit(1)});
