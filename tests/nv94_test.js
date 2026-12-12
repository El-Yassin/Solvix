// NV94: «اتفاق المشروع مع المالك» — six steps, asset scope (field form lists only those types), owner data, agreement,
// the printable document, and a template file saved / loaded. Cloud part on the mock, field part offline. SQL in tests/nv94.sql.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const route=async ctx=>ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js|tile/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900},acceptDownloads:true});await route(ctx);
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.type()==='prompt'?d.accept('م. أحمد'):d.accept());
 await a.goto(U+'#login');await a.waitForSelector('#pw');await a.fill('#em','admin@x.com');await a.fill('#pw','adminpass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar');
 // types in the mock catalog (one per category is enough)
 await a.evaluate(()=>{if(S.types.length<4){for(const [cat,ar,en] of [['k1','تكييف','HVAC'],['k2','كهرباء','Electrical']])if(!get('categories',cat)){S.categories.push({id:cat,ar,en});}
   for(const [id,cat,ar,code] of [['t1','k1','وحدة سبليت','100000000001'],['t2','k1','مكيف شباك','100000000002'],['t3','k2','لوحة توزيع','200000000001'],['t4','k2','مولد','200000000002']])if(!get('types',id))S.types.push({id,cat,ar,en:'',code,l2:'',l3:''});save('categories');save('types')}});
 ok(!(await a.$('.app-sidebar a[href="#admin/template"]')),'NV97: no sidebar item of its own');await a.evaluate(()=>location.hash='#admin/projects');await a.waitForSelector('#t97Tabs [data-t97=template]');await a.click('#t97Tabs [data-t97=template]');
 await a.waitForSelector('#t94 [data-t94="scope"]');ok(await a.evaluate(()=>location.hash==='#admin/template')&&await a.$eval('.app-sidebar a[href="#admin/projects"]',e=>e.classList.contains('active'))&&await a.$eval('#t97Tabs [data-t97=template]',e=>e.classList.contains('active')),'NV97: the agreement opens as a tab of «المشاريع» (sidebar «المشاريع» active)');
 ok(await a.locator('#t94 section[data-t94]').count()===6,'six steps');
 ok((await a.getAttribute('[data-kpi=t94]','data-val'))==='0,6','nothing agreed yet');
 ok(await a.isDisabled('#t94Agree'),'«اعتماد الاتفاق» waits for all six');
 // scope: drop the second category
 const T=await a.evaluate(()=>ctTypes94().map(x=>({id:x.id,cat:x.cat})));const cat2=T[T.length-1].cat;const nIn=T.filter(x=>x.cat!==cat2).length;
 await a.evaluate(c=>{const d=document.querySelector(`[data-t94c="${c}"]`);d.open=true},cat2);await a.uncheck(`[data-t94cat="${cat2}"]`);
 ok(await a.evaluate(c=>[...document.querySelectorAll(`[data-t94c="${c}"] [data-t94t]`)].every(x=>!x.checked),cat2),'unticking a category unticks its items');
 await a.click('#t94SSave');await a.waitForFunction(n=>(document.querySelector('[data-kpi=t94scope]')||{}).dataset?.val?.startsWith(n+','),nIn,{timeout:8000});
 const sc=(M.db.nv_settings[0].data.tpl||{}).scope;ok(sc&&sc.types.length===nIn,'scope saved on the server ('+(sc&&sc.types.length)+' of '+T.length+')');
 // owner
 await a.fill('[data-t94o=name]','وزارة التعليم — قسم المرافق');await a.fill('[data-t94o=rep]','م. أحمد');await a.fill('[data-t94o=ref]','CT-2026-001');await a.click('#t94OSave');
 await a.waitForFunction(()=>/وزارة التعليم/.test((document.querySelector('[data-t94s="owner"]')||{}).textContent||''),null,{timeout:8000});
 ok(((M.db.nv_settings[0].data.tpl||{}).owner||{}).ref==='CT-2026-001','owner data saved');
 // agreement marks
 for(const k of ['approver','levels','scope','kind','owner','other']){await a.check(`[data-t94ok="${k}"]`);await a.waitForFunction(k=>document.querySelector(`[data-t94="${k}"]`)?.classList.contains('ok'),k,{timeout:8000})}
 ok((await a.getAttribute('[data-kpi=t94]','data-val'))==='6,6','all six marked «تم الاتفاق»');
 await a.click('#t94Agree');await a.waitForFunction(()=>/اعتُمد الاتفاق/.test(document.querySelector('[data-kpi=t94]').textContent),null,{timeout:8000});
 ok(((M.db.nv_settings[0].data.tpl||{}).agreed_by)==='م. أحمد','agreement approved with the name');
 // the document
 const [w]=await Promise.all([ctx.waitForEvent('page'),a.click('#t94Print')]);await w.waitForLoadState('domcontentloaded');const doc=await w.evaluate(()=>document.body.innerText);await w.close();
 ok(doc.includes('اتفاق مشروع حصر الأصول')&&doc.includes('وزارة التعليم')&&doc.includes('CT-2026-001')&&doc.includes('الأصول المشمولة')&&doc.includes('عن الجهة المالكة'),'agreement document with owner, scope and signatures');
 // template file: save, change, load back
 const [dl]=await Promise.all([a.waitForEvent('download'),a.click('#t94Exp')]);const f=await dl.path();const J=JSON.parse(fs.readFileSync(f,'utf8'));
 ok(J.solvix_template===1&&Array.isArray(J.scope_codes)&&J.scope_codes.length===nIn&&J.approval&&J.approval.stages.every(s=>!s.users.length),'template file: scope by codes, approval by roles only');
 await a.evaluate(async()=>{S.settings.tpl=Object.assign({},S.settings.tpl);delete S.settings.tpl.scope;await saveNow('settings');await Cloud.sync()});
 await a.evaluate(()=>vTpl94());await a.waitForSelector('[data-kpi=t94scope]');ok((await a.getAttribute('[data-kpi=t94scope]','data-val'))===`${T.length},${T.length}`,'scope cleared before loading');
 await a.setInputFiles('#t94File',f);await a.waitForFunction(n=>(document.querySelector('[data-kpi=t94scope]')||{}).dataset?.val?.startsWith(n+','),nIn,{timeout:10000}).catch(()=>{});
 ok((await a.getAttribute('[data-kpi=t94scope]','data-val'))===`${nIn},${T.length}`,'template loaded: scope restored');
 // the projects page points to the agreement
 await a.evaluate(()=>location.hash='#admin/projects');await a.waitForSelector('#t97Tabs [data-kpi=t97]',{timeout:8000}).catch(()=>{});ok(await a.$eval('#t97Tabs [data-t97=projects]',e=>e.classList.contains('active'))&&/\d,6/.test(await a.getAttribute('#t97Tabs [data-kpi=t97]','data-val')||''),'projects page: the agreement tab with its progress');
 // the field form lists only the types in scope (offline mode)
 const c2=await br.newContext({viewport:{width:430,height:900}});await route(c2);const p=await c2.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());
 await p.goto(U+'?local#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 const pick=await p.evaluate(()=>{const T=ctTypes94(),cat=T[0].cat,ids=T.filter(x=>x.cat===cat).map(x=>x.id);S.settings.tpl={scope:{types:ids}};save('settings');return {cat,n:ids.length,cats:new Set(T.map(x=>x.cat)).size}});
 const num=await p.evaluate(()=>S.employees[0].number);
 await p.goto(U+'?local#login');await p.waitForSelector('#employee-id, #screen-data');if(await p.$('#employee-id')){await p.fill('#employee-id',num);await p.click('button[type=submit]')}await p.waitForSelector('#screen-data');await p.click('#homeStart');
 await p.waitForSelector('#q');await p.fill('#q',await p.evaluate(()=>S.schools[5].moe));await p.waitForSelector('#res li');await p.click('#res li >> nth=0');if(await p.$('#school-image'))await p.setInputFiles('#school-image',B+'/a.png');await p.click('#next');
 await p.waitForSelector('#floor-select');await p.selectOption('#floor-select','الأرضي');await p.selectOption('#room-number','1');await p.selectOption('#room-name',await p.$eval('#room-name',s=>[...s.options].find(o=>o.dataset.nameEn==='Class').value));await p.click('#submit-btn');await p.waitForSelector('#a_category_id');
 const opts=await p.$$eval('#a_category_id option',o=>o.map(x=>x.value).filter(Boolean));
 ok(pick.cats>1&&opts.length===1&&opts[0]===pick.cat,`field form: only the category in scope (${opts.length} of ${pick.cats})`);
 const ids=await p.evaluate(()=>S.settings.tpl.scope.types);await p.selectOption('#a_category_id',pick.cat);
 for(const k of ['l2','l3','l4','l5']){await p.waitForTimeout(250);const v=await p.evaluate(k=>{const s=document.querySelector('#a_'+k);if(!s||s.disabled)return null;const o=[...s.options].find(o=>o.value);return o?o.value:null},k);if(v!=null)await p.selectOption('#a_'+k,v)}
 await p.waitForTimeout(250);const tv=await p.$$eval('#a_type_id option',o=>o.map(x=>x.value).filter(Boolean));
 ok(tv.length>0&&tv.every(v=>ids.includes(v)),'field form: asset items only from the scope ('+tv.length+')');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close()})().catch(e=>{console.log('FAIL',e.message);process.exit(1)});
