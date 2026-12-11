// NV90: classification levels per customer (1 to 6) — catalog page, type form, export / import, field form (offline mode)
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html?local';
(async()=>{
 const br=await chromium.launch();const ctx=await br.newContext({viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 const heads=()=>p.$$eval('thead .nvc-sort',t=>t.map(x=>x.textContent.trim()).join('|'));
 const setLevels=async names=>{await p.goto(U+'#admin/asset-types');await p.waitForSelector('#cat90Btn');await p.click('#cat90Btn');await p.selectOption('#cat90N',String(names.length));
   for(let i=0;i<names.length;i++)await p.fill(`[data-c90="ar"][data-i="${i}"]`,names[i]);await p.click('#cat90Save');await p.waitForSelector('.alert-success');await p.waitForSelector('#nvcBody tr')};
 // default: 4 levels, unchanged headers
 await p.goto(U+'#admin/asset-types');await p.waitForSelector('#cat90Bar');
 ok(await p.getAttribute('[data-kpi=cat90]','data-val')==='4','default 4 levels');
 ok(await heads()==='الكود|المستوى الأول|المستوى الثاني|المستوى الثالث|وصف الأصل الموحد|الاسم بالإنجليزية|التصنيف|الاستخدام','default headers unchanged');
 ok(await p.evaluate(()=>!catSet90()&&EXPORT_HEAD.length===EXPORT_COLS.length),'export columns unchanged by default');
 // the projects page shows the agreed levels and opens the settings
 await p.goto(U+'#admin/projects');await p.waitForSelector('#cat90Proj');ok(await p.getAttribute('[data-kpi=cat90p]','data-val')==='4'&&(await p.textContent('#cat90Proj')).includes('لم تُضبط بعد'),'projects page: levels card (default)');
 await p.click('#cat90Proj a');await p.waitForSelector('#cat90P:not(.d-none)');ok(true,'«ضبط المستويات» opens the levels panel');
 // six levels
 await setLevels(['النظام','المجموعة','الفرع','النوع','الفئة الدقيقة','الأصل']);
 ok(await p.getAttribute('[data-kpi=cat90]','data-val')==='6','six levels saved');
 ok(await heads()==='الكود|النظام|المجموعة|الفرع|النوع|الفئة الدقيقة|الأصل|الاسم بالإنجليزية|التصنيف|الاستخدام','six level columns');
 ok(await p.evaluate(()=>EXPORT_HEAD.slice(-2).join()==='Level 4,Level 5'),'register export adds Level 4 / Level 5');
 await p.goto(U+'#admin/asset-types/create');await p.waitForSelector('#l5');
 ok(await p.$eval('label[for=l5]',l=>l.textContent.includes('الفئة الدقيقة')),'type form: level names');
 await p.fill('#l1','أنظمة تجريبية');await p.fill('#l2','مجموعة أ');await p.fill('#l3','فرع ب');await p.fill('#l4','نوع ج');await p.fill('#l5','دقيق د');await p.fill('#ar','أصل سداسي');await p.fill('#code','109090909001');await p.click('button:has-text("حفظ")');await p.waitForSelector('.alert-success');
 ok(await p.evaluate(()=>{const t=S.types.find(x=>x.code==='109090909001');return !!t&&t.l4==='نوع ج'&&t.l5==='دقيق د'&&get('categories',t.cat).ar==='أنظمة تجريبية'}),'six-level type saved with l4 / l5');
 ok(await p.evaluate(()=>typeLevels(S.types.find(x=>x.code==='109090909001')))==='أنظمة تجريبية › مجموعة أ › فرع ب › نوع ج › دقيق د › أصل سداسي','typeLevels shows the six levels');
 await p.goto(U+'#admin/asset-types');await p.waitForSelector('#nvcBody tr');await p.selectOption('[data-f="l1"]','أنظمة تجريبية');await p.selectOption('[data-f="l4"]','نوع ج');
 ok((await p.textContent('#nvcCount')).startsWith('1 من'),'level 4 filter');await p.screenshot({path:B+'/shots/90-catalog-6.png'});
 // export with six levels: header row follows the levels and imports back
 await p.evaluate(()=>needXLSX());
 const xh=await p.evaluate(()=>new Promise(res=>{const w=window.writeXlsx;window.writeXlsx=(sh)=>{window.writeXlsx=w;res(sh[0][1][0].join('|'))};catExport(catRows().slice(0,2),'t')}));
 ok(xh==='النظام|المجموعة|الفرع|النوع|الفئة الدقيقة|الأصل|كود الأصل كله|حرج / غير حرج|الاسم بالإنجليزية|الاستخدام','export header: '+xh);
 const imp=await p.evaluate(()=>{const r=catalogInto(S,[['أنظمة تجريبية','مجموعة أ','فرع ب','نوع ج','دقيق هـ','أصل مستورد','109090909002','حرج']],6);const t=S.types.find(x=>x.code==='109090909002');return r.add+'|'+(t&&t.l5)+'|'+(t&&t.critical)});
 ok(imp==='1|دقيق هـ|true','import with six levels');
 // field form: six-level chain
 await p.evaluate(()=>save('types'));
 const num=await p.evaluate(()=>S.employees[0].number);
 const field=async()=>{await p.goto(U+'#login');await p.waitForSelector('#employee-id, #screen-data');if(await p.$('#employee-id')){await p.fill('#employee-id',num);await p.click('button[type=submit]')}await p.waitForSelector('#screen-data');await p.click('#homeStart');
   await p.waitForSelector('#q');await p.fill('#q',await p.evaluate(()=>S.schools[7].moe));await p.waitForSelector('#res li');await p.click('#res li >> nth=0');if(await p.$('#school-image'))await p.setInputFiles('#school-image',B+'/a.png');await p.click('#next');
   await p.waitForSelector('#floor-select');await p.selectOption('#floor-select','الأرضي');await p.selectOption('#room-number','1');await p.selectOption('#room-name',await p.$eval('#room-name',s=>[...s.options].find(o=>o.dataset.nameEn==='Class').value));await p.click('#submit-btn');await p.waitForSelector('#a_type_id')};
 await field();
 ok(await p.$eval('label[for=a_category_id]',l=>l.textContent.includes('النظام')),'field: level 1 named «النظام»');
 ok((await p.$$('#a_l2,#a_l3,#a_l4,#a_l5')).length===4,'field: four middle selects');
 await p.selectOption('#a_category_id',await p.evaluate(()=>S.categories.find(c=>c.ar==='أنظمة تجريبية').id));
 await p.selectOption('#a_l2','مجموعة أ');await p.selectOption('#a_l3','فرع ب');await p.selectOption('#a_l4','نوع ج');
 ok(await p.$eval('#a_type_id',s=>s.disabled),'asset locked until level 5');
 const l5=await p.$$eval('#a_l5 option',o=>o.map(x=>x.value).filter(Boolean).join('|'));ok(l5==='دقيق د|دقيق هـ','level 5 options: '+l5);
 await p.selectOption('#a_l5','دقيق د');const ty=await p.$$eval('#a_type_id option',o=>o.filter(x=>x.value).map(x=>x.textContent.trim()).join('|'));ok(ty==='أصل سداسي','asset after level 5: '+ty);
 // a built-in 4-level branch: missing deeper levels list the assets directly
 await p.selectOption('#a_category_id',await p.evaluate(()=>S.categories.find(c=>c.ar==='معدات التوزيع والتكييف').id));await p.selectOption('#a_l2','معدات التدفئة والتهوية');await p.selectOption('#a_l3','وحدات تكييف الهواء');
 ok(await p.$eval('#a_l4',s=>s.disabled)&&(await p.$$eval('#a_type_id option',o=>o.filter(x=>x.value).length))===11,'a branch without level 4 lists its assets');
 await p.screenshot({path:B+'/shots/90-field-6.png'});
 // two levels: category + asset
 await p.goto(U+'#admin');await p.waitForSelector('#em, .nvd, .app-wrapper').catch(()=>{});if(await p.$('#em')){await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd')}
 await setLevels(['النظام','الأصل']);
 ok(await heads()==='الكود|النظام|الأصل|الاسم بالإنجليزية|التصنيف|الاستخدام','two level columns');
 await p.goto(U+'#admin/projects');await p.waitForSelector('#cat90Proj');ok(await p.getAttribute('[data-kpi=cat90p]','data-val')==='2'&&(await p.textContent('#cat90Proj')).includes('النظام › الأصل'),'projects page follows the saved levels');
 ok(await p.evaluate(()=>S.types.find(x=>x.code==='109090909001').l4==='نوع ج'),'reducing levels keeps the hidden values');
 await field();ok((await p.$$('#a_l2')).length===0,'field: no middle level');
 await p.selectOption('#a_category_id',await p.evaluate(()=>S.categories.find(c=>c.ar==='معدات التوزيع والتكييف').id));
 const n2=await p.$$eval('#a_type_id option',o=>o.filter(x=>x.value).length);ok(n2===await p.evaluate(()=>S.types.filter(t=>t.code&&get('categories',t.cat).ar==='معدات التوزيع والتكييف').length)&&n2>11,'two levels: every asset of the category ('+n2+')');
 // one level: no category, every asset, the category follows the asset
 await p.goto(U+'#admin');await p.waitForSelector('#em, .nvd').catch(()=>{});if(await p.$('#em')){await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd')}
 await setLevels(['الأصل']);
 ok(await heads()==='الكود|الأصل|الاسم بالإنجليزية|التصنيف|الاستخدام','one level column');
 await p.goto(U+'#admin/asset-types/create');await p.waitForSelector('#ar');ok(!(await p.$('#l1')),'type form: no category with one level');
 await p.fill('#ar','أصل بمستوى واحد');await p.fill('#code','109090909003');await p.click('button:has-text("حفظ")');await p.waitForSelector('.alert-success');
 ok(await p.evaluate(()=>{const t=S.types.find(x=>x.code==='109090909003');return !!t&&get('categories',t.cat).ar==='عام'}),'one level: new asset in «عام»');
 ok(await p.evaluate(()=>{const r=catalogInto(S,[['أصل من ملف','109090909004','غير حرج']],1);const t=S.types.find(x=>x.code==='109090909004');return r.add===1&&get('categories',t.cat).ar==='عام'}),'one-level import');
 await p.evaluate(()=>save('types'));
 await field();ok(await p.$eval('#a_category_id',s=>!!s.closest('[hidden]')),'field: category hidden');
 const n1=await p.$$eval('#a_type_id option',o=>o.filter(x=>x.value).length);ok(n1===await p.evaluate(()=>S.types.filter(t=>t.code).length),'one level: every asset listed ('+n1+')');
 const tid=await p.evaluate(()=>S.types.find(x=>x.code==='109090909001').id);await p.selectOption('#a_type_id',tid);
 ok(await p.$eval('#a_category_id',s=>s.value)===await p.evaluate(id=>get('types',id).cat,tid),'the category follows the asset');
 await p.screenshot({path:B+'/shots/90-field-1.png'});
 // a bad setting is ignored (back to 4)
 ok(await p.evaluate(()=>{S.settings.catalog={levels:[]};const n=catN90();S.settings.catalog={levels:Array.from({length:7},(_,i)=>({ar:'x'+i}))};const m=catN90();delete S.settings.catalog;return n+','+m})==='4,4','invalid settings fall back to 4');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
