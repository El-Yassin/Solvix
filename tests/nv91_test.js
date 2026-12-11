// NV91: the code already on an asset (QR / barcode) or a pre-printed label becomes its code; pre-printed batches (offline mode)
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html?local',TMP=require('os').tmpdir();
(async()=>{
 const br=await chromium.launch();const ctx=await br.newContext({viewport:{width:430,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const p=await ctx.newPage();const errs=[],dlg=[];let answer='';p.on('pageerror',e=>errs.push('PAGEERR '+e.message));
 p.on('dialog',d=>{dlg.push(d.message());d.type()==='prompt'?d.accept(answer):d.accept()});
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 // pre-printed labels: reserve + print
 await p.goto(U+'#admin/label');await p.waitForSelector('#pre91Card');ok((await p.textContent('#pre91ex'))==='SX-000001','example code SX-000001');
 await p.fill('#pre91n','3');let [w]=await Promise.all([ctx.waitForEvent('page'),p.click('#pre91go')]);await w.waitForFunction(()=>document.querySelectorAll('.lb').length===3,null,{timeout:20000});
 const t1=await w.evaluate(()=>document.body.innerText);ok(t1.includes('SX-000001')&&t1.includes('SX-000003'),'batch 1 printed SX-000001 … 000003');await w.close();
 [w]=await Promise.all([ctx.waitForEvent('page'),p.click('#pre91go')]);await w.waitForFunction(()=>document.querySelectorAll('.lb').length===3,null,{timeout:20000});
 const t2=await w.evaluate(()=>document.body.innerText);ok(t2.includes('SX-000004')&&!t2.includes('SX-000003'),'batch 2 continues at 000004 (no repeat)');await w.close();
 ok(await p.evaluate(()=>S.collections.every(c=>!c.label_printed_at)),'pre-printed labels mark no asset as printed');
 // images: a Code 128 barcode and a QR code
 const png=async(kind,text)=>{const b64=await p.evaluate(async([k,t])=>{if(k==='qr')await needQR();const svg=k==='qr'?qrSvg(t):code128Svg(t);const u='data:image/svg+xml;charset=utf-8,'+encodeURIComponent(svg.replace('<svg','<svg xmlns="http://www.w3.org/2000/svg"'));
   const img=new Image();await new Promise((r,j)=>{img.onload=r;img.onerror=j;img.src=u});const W=k==='qr'?420:900,H=k==='qr'?420:260,cv=document.createElement('canvas');cv.width=W+80;cv.height=H+80;const cx=cv.getContext('2d');cx.fillStyle='#fff';cx.fillRect(0,0,cv.width,cv.height);cx.drawImage(img,40,40,W,H);return cv.toDataURL('image/png').split(',')[1]},[kind,text]);
   const f=TMP+'/nv91-'+kind+'.png';fs.writeFileSync(f,Buffer.from(b64,'base64'));return f};
 const bar=await png('bar','MOE-AC-0045'),qr=await png('qr','QR-77-B');
 // field form
 const num=await p.evaluate(()=>S.employees[0].number);
 const field=async(i)=>{await p.goto(U+'#login');await p.waitForSelector('#employee-id, #screen-data');if(await p.$('#employee-id')){await p.fill('#employee-id',num);await p.click('button[type=submit]')}await p.waitForSelector('#screen-data');await p.click('#homeStart');
   await p.waitForSelector('#q');await p.fill('#q',await p.evaluate(i=>S.schools[i].moe,i));await p.waitForSelector('#res li');await p.click('#res li >> nth=0');if(await p.$('#school-image'))await p.setInputFiles('#school-image',B+'/a.png');await p.click('#next');
   await p.waitForSelector('#floor-select');await p.selectOption('#floor-select','الأرضي');await p.selectOption('#room-number','1');await p.selectOption('#room-name',await p.$eval('#room-name',s=>[...s.options].find(o=>o.dataset.nameEn==='Class').value));await p.click('#submit-btn');await p.waitForSelector('#tag91')};
 await field(3);ok(await p.isVisible('[data-t91="existing"]')&&await p.isVisible('[data-t91="pre"]'),'asset form: read / bind buttons');
 await p.click('[data-t91="existing"]');await p.waitForSelector('#nvScan');await p.setInputFiles('#nvScan [data-img]',bar);await p.waitForSelector('#tag91 [data-kpi=tag91]',{timeout:30000});
 ok(await p.getAttribute('#tag91 [data-kpi=tag91]','data-val')==='existing'&&(await p.textContent('#tag91 code'))==='MOE-AC-0045','barcode read from a photo and bound (existing)');
 const c1=await p.evaluate(()=>{const c=curColl();return {id:c.id,tag:c.tag,src:c.tag_src,ok:labelOf(c)&&labelOf(c).check}});ok(c1.tag==='MOE-AC-0045'&&c1.src==='existing'&&c1.ok==='ok','record: tag + source + label counted as confirmed');
 await p.screenshot({path:B+'/shots/91-bound.png'});
 await p.evaluate(id=>{const c=S.collections.find(x=>x.id===id);Object.assign(c,{no:4501,submitted_at:now(),type_id:S.types[0].id,category_id:S.types[0].cat});save('collections')},c1.id);
 // a second asset: the same code is refused; a QR code works; a pre-printed label by typing
 await field(4);answer='moe ac 0045';dlg.length=0;await p.click('[data-t91="pre"]');await p.waitForSelector('#nvScan');await p.click('#nvScan [data-k]');await p.waitForFunction(()=>!document.querySelector('#nvScan'));await p.waitForTimeout(400);
 ok(dlg.some(m=>m.includes('مربوط بأصل آخر'))&&!(await p.$('#tag91 [data-kpi=tag91]')),'the same code (written differently) is refused on a second asset');
 await p.click('[data-t91="existing"]');await p.waitForSelector('#nvScan');await p.setInputFiles('#nvScan [data-img]',qr);await p.waitForSelector('#tag91 [data-kpi=tag91]',{timeout:30000});
 ok((await p.textContent('#tag91 code'))==='QR-77-B','QR code read from a photo');
 dlg.length=0;await p.click('#tag91 [data-t91x]');await p.waitForFunction(()=>!document.querySelector('#tag91 [data-kpi=tag91]'));ok(await p.evaluate(()=>!curColl().tag&&!curColl().tag_src&&!curColl().label_at),'unbind clears the code and its label mark');
 answer='SX-000002';await p.click('[data-t91="pre"]');await p.waitForSelector('#nvScan');await p.click('#nvScan [data-k]');await p.waitForSelector('#tag91 [data-kpi=tag91]');
 ok(await p.getAttribute('#tag91 [data-kpi=tag91]','data-val')==='pre','pre-printed label bound by typing');
 answer='https://x.test/#a/10100000001 '+'x'.repeat(130);dlg.length=0;await p.click('[data-t91="existing"]');await p.waitForSelector('#nvScan');await p.click('#nvScan [data-k]');await p.waitForTimeout(400);
 ok(dlg.some(m=>m.includes('طويل')),'a long data code is refused');
 // lookup by the bound code opens the asset card
 await p.goto(U+'#employee-data');await p.waitForSelector('#screen-data');await p.evaluate(()=>onScanText('MOE-AC-0045'));await p.waitForSelector('#cardScan');ok((await p.textContent('main, body')).includes(await p.evaluate(id=>assetLabel(S.collections.find(x=>x.id===id)),c1.id)),'scanning the bound code opens its asset card');
 // success page: no label to print for a bound asset
 ok(await p.evaluate(id=>savedLabelCard(S.collections.find(x=>x.id===id)).includes('data-kpi="tag91c"'),c1.id),'saved asset shows its bound code instead of a label to print');
 dlg.length=0;await p.evaluate(id=>printLabels([S.collections.find(x=>x.id===id)]),c1.id);await p.waitForTimeout(300);ok(dlg.some(m=>m.includes('لا تحتاج ملصقاً جديداً')),'printing skips bound assets');
 ok(await p.evaluate(()=>EXPORT_HEAD.slice(-2).join()==='Bound Code,Bound Code Source'&&exportRow(S.collections.find(c=>c.tag==='MOE-AC-0045')).slice(-2).join()==='MOE-AC-0045,Existing on asset'),'register export: bound code columns');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
