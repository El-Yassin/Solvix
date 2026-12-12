// NV68: «التقارير» page — scope filters, building-status report (preview, Excel, print), building report with photos + QR,
// maintenance / labels / supervisors / categories / exceptions reports, asset register (offline mode)
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html?local';
(async()=>{
 const br=await chromium.launch();const ctx=await br.newContext({acceptDownloads:true,viewport:{width:1366,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.addInitScript(()=>{window.print=()=>{window.__printed=1}});
 const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const xl=async dl=>p.evaluate(async b=>{await needXLSX();const wb=XLSX.read(Uint8Array.from(atob(b),c=>c.charCodeAt(0)),{type:'array'});const o={};for(const n of wb.SheetNames)o[n]=XLSX.utils.sheet_to_json(wb.Sheets[n],{header:1});return o},require('fs').readFileSync(await dl.path()).toString('base64'));
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 // data: 4 buildings in two cities (one completed), an own select field, assets with photos, one weak critical, labels, one exception
 const D=await p.evaluate(async()=>{const sc=S.schools.slice(0,4);S.settings.site={fields:{},extra:[{k:'ty',l:'نوع المبنى',t:'select',opts:'إداري, سكني',req:false}]};save('settings');
  for(const s of S.schools)s.city='مدينة أخرى';
  Object.assign(sc[0],{city:'بريدة',completed_at:now(),extra:{ty:'إداري'}});Object.assign(sc[1],{city:'بريدة',extra:{ty:'سكني'}});Object.assign(sc[2],{city:'عنيزة'});Object.assign(sc[3],{city:'عنيزة'});save('schools');
  const cv=document.createElement('canvas');cv.width=cv.height=40;const g=cv.getContext('2d');g.fillStyle='#2563eb';g.fillRect(0,0,40,40);const blob=await new Promise(r=>cv.toBlob(r,'image/jpeg'));
  await IDB.put('photos','p68a',blob);await IDB.put('photos','p68b',blob);
  const t=S.types.find(x=>x.critical)||S.types[0],t2=S.types.find(x=>!x.critical&&x.id!==t.id),weak=S.conditions.find(c=>isWeak(c.id)),good=S.conditions.find(c=>!isWeak(c.id));
  const e0=S.employees[0].id,e1=S.employees[1].id;
  const mk=(s,e,o)=>Object.assign(newCollection(e,s.id,null,{}),{category_id:t2.cat,type_id:t2.id,quantity:1,price:100,condition_id:good.id,submitted_at:now(),floor:'1',room_number:'101'},o);
  S.collections.push(mk(sc[0],e0,{asset_image:'p68a',school_image:'p68b',category_id:t.cat,type_id:t.id,condition_id:weak.id,quantity:2,price:50,label_printed_at:now(),label_at:now(),label_check:'ok'}),
   mk(sc[0],e0,{label_printed_at:now()}),mk(sc[1],e1,{exc_kind:'access',exc_reason:'مغلق',label_check:'fail',label_note:'سطح رطب'}),mk(sc[2],e1,{}));save('collections');reindex();
  return {ids:sc.map(s=>s.id),names:sc.map(s=>s.name),e1:S.employees[1].name,e1id:e1,total:S.schools.length}});
 // ---- page + sidebar
 await p.evaluate(()=>location.hash='#admin/reports');await p.waitForSelector('.r68 [data-kpi="r68scope"]');
 ok(!!await p.$('a[href="#admin/reports"].active'),'sidebar item «التقارير» active');
 ok(await p.$eval('[data-kpi="r68scope"]',e=>e.dataset.val)===D.total+',4','scope: every building, 4 sent assets');
 ok(await p.$$eval('.r68-card',x=>x.length)===8,'8 report cards (building report, 6 reports, asset register)');
 // ---- scope: city filter
 await p.selectOption('#r68f-city','بريدة');await p.waitForFunction(()=>document.querySelector('[data-kpi="r68scope"]').dataset.val==='2,3');ok(true,'city filter: 2 buildings, 3 assets');
 ok((await p.textContent('.r68-cnt')).includes('المحافظة: بريدة'),'scope text names the filter');
 await p.selectOption('#r68f-x-ty','سكني');await p.waitForFunction(()=>document.querySelector('[data-kpi="r68scope"]').dataset.val==='1,1');ok(true,'own select field filter');
 await p.selectOption('#r68f-x-ty','');await p.waitForSelector('#r68-st');await p.selectOption('#r68-st','completed');await p.waitForFunction(()=>document.querySelector('[data-kpi="r68scope"]').dataset.val==='1,2');ok(true,'inventory state filter');
 await p.reload();await p.waitForSelector('.r68 [data-kpi="r68scope"]');ok(await p.$eval('[data-kpi="r68scope"]',e=>e.dataset.val)==='1,2','scope remembered after reload');
 await p.click('#r68Clear');await p.waitForFunction(t=>document.querySelector('[data-kpi="r68scope"]').dataset.val===t+',4',D.total);ok(true,'clear filters');
 await p.selectOption('#r68f-city','بريدة');await p.waitForFunction(()=>document.querySelector('[data-kpi="r68scope"]').dataset.val==='2,3');
 // ---- status report preview
 await p.selectOption('#r68-grp','x:ty');await p.click('[data-r68v="status"]');await p.waitForSelector('[data-kpi="r68-status"]');
 const prev=await p.textContent('#r68Out');ok(prev.includes('حسب نوع المبنى')&&prev.includes('إداري')&&prev.includes('سكني'),'preview grouped by the own field');
 ok(!!await p.$(`#r68Out a[href="#admin/collections/building/${encodeURIComponent(D.ids[0])}"]`),'preview: building name links to its page');
 await p.screenshot({path:B+'/shots/r68-page.png',fullPage:true});
 // ---- status Excel
 const [d1]=await Promise.all([p.waitForEvent('download'),p.click('[data-r68x="status"]')]);const w1=await xl(d1);
 ok(Object.keys(w1).join('|')==='الملخص|حسب نوع المبنى|المباني','status Excel: three sheets');
 const sum=w1['الملخص'];ok(sum.some(r=>r[0]==='النطاق'&&String(r[1]).includes('بريدة'))&&sum.some(r=>r[0]==='المباني'&&r[1]==='2')&&sum.some(r=>r[0]==='مكتملة'&&r[1]==='1'),'summary sheet: scope + 2 buildings, 1 completed');
 const bl=w1['المباني'],hi=bl[0];const row0=bl.find(r=>r[2]===D.names[0]);
 ok(!!row0&&row0[hi.indexOf('حالة الجرد')]==='مكتملة'&&row0[hi.indexOf('أصول مرسلة')]===2&&row0[hi.indexOf('الوحدات')]===3&&row0[hi.indexOf('القيمة (ريال)')]===200&&row0[hi.indexOf('ملصقات مؤكدة')]===1&&row0[hi.indexOf('نوع المبنى')]==='إداري','buildings sheet: state, assets, units, value, labels, own field');
 // ---- status print
 const [pw]=await Promise.all([ctx.waitForEvent('page'),p.click('[data-r68p="status"]')]);await pw.waitForSelector('.kpis',{timeout:30000});const pt=await pw.textContent('body');
 ok(pt.includes('تقرير حالة الجرد للمباني')&&pt.includes('النطاق: المحافظة: بريدة')&&pt.includes(D.names[1])&&await pw.$$eval('.bar',x=>x.length)===2,'print: title, scope, buildings, area bars');await pw.close();
 // ---- other reports
 const sheet=async k=>{const [d]=await Promise.all([p.waitForEvent('download'),p.click(`[data-r68x="${k}"]`)]);return xl(d)};
 const m=await sheet('maint');ok(m['الأصول'].length===2&&m['الأصول'][1][3]==='حرج'&&m['حسب المبنى'][1][0]===D.names[0],'maintenance: 1 weak critical asset, by building');
 const l=await sheet('labels');const lr=l['حسب المبنى'];const lh=lr[0];const lb0=lr.find(r=>r[0]===D.names[0]),lb1=lr.find(r=>r[0]===D.names[1]);
 ok(lb0[lh.indexOf('طُبع')]===2&&lb0[lh.indexOf('مؤكد اللصق')]===1&&lb1[lh.indexOf('تعذّر اللصق')]===1&&lb1[lh.indexOf('لم يُطبع')]===0,'labels: printed / confirmed / failed per building');
 const e=await sheet('emps');ok(e['المشرفون'].length===3&&e['المشرفون'].some(r=>r[0]===D.e1&&r[4]===1),'supervisors: two people, sent count');
 const c=await sheet('cats');ok(c['حسب الفئة الرئيسية'].length>=2,'categories report');
 const x=await sheet('exc');ok(x['تعذّر الوصول'].length===2&&x['تعذّر الوصول'][1][2].includes('تعذّر الوصول')&&x['تعذّر الوصول'][1][3].includes('مغلق'),'exceptions: kind + reason');
 // supervisor filter narrows the assets too
 await p.selectOption('#r68-emp',D.e1id);await p.waitForFunction(()=>document.querySelector('[data-kpi="r68scope"]').dataset.val==='1,1');
 const e2=await sheet('emps');ok(e2['المشرفون'].length===2&&e2['المشرفون'][1][0]===D.e1,'supervisor filter: only his assets');
 await p.selectOption('#r68-emp','');await p.waitForFunction(()=>document.querySelector('[data-kpi="r68scope"]').dataset.val==='2,3');
 // ---- asset register
 const [ar]=await Promise.all([p.waitForEvent('download'),p.click('[data-r68a="xl"]')]);const a1=await xl(ar);ok(Object.values(a1)[0].length===4,'asset register Excel: 3 assets of the scope');
 // ---- building report
 await p.click('[data-r68b="full"]');await p.waitForTimeout(300);ok((await p.textContent('.nv-toast').catch(()=>''))?.includes('اختر المبنى'),'building report asks for a building');
 await p.selectOption('#r68-b',D.ids[0]);await p.waitForFunction(()=>document.querySelector('#r68-binfo').textContent.includes('مكتملة'));ok((await p.textContent('#r68-binfo')).includes('2 أصل'),'building info: state + 2 sent assets');
 const [fr]=await Promise.all([ctx.waitForEvent('page'),p.click('[data-r68b="full"]')]);await fr.waitForSelector('.ac.full',{timeout:40000});
 ok(await fr.$$eval('.ac.full',x=>x.length)===2&&await fr.$$eval('.ac.full figure.qr svg',x=>x.length)===2&&(await fr.textContent('body')).includes('التقرير الشامل'),'full building report: every asset with its QR');await fr.close();
 const [zp]=await Promise.all([p.waitForEvent('download'),p.click('[data-r68b="zip"]')]);ok(/\.zip$/.test(zp.suggestedFilename()),'building photos ZIP');
 const [lp]=await Promise.all([ctx.waitForEvent('page'),p.click('[data-r68b="lbl"]')]);await lp.waitForLoadState();ok(true,'labels print window');await lp.close();
 await p.click('[data-r68b="open"]');await p.waitForSelector('section.b43');ok(true,'open the building page');
 // ---- phone width
 await p.setViewportSize({width:390,height:820});await p.evaluate(()=>location.hash='#admin/reports');await p.waitForSelector('.r68-grid');
 ok(await p.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+1),'phone: no sideways page scroll');await p.screenshot({path:B+'/shots/r68-phone.png',fullPage:true});
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})();
