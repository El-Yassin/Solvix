// NV81: logos of the client, its consultant and the project owner — settings card, client form, printed reports and the Excel cover — against the mock Supabase
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs'),zlib=require('zlib');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const png=(r,g,b,w=40,h=20)=>{const raw=Buffer.concat(Array.from({length:h},()=>Buffer.concat([Buffer.from([0]),Buffer.alloc(w*3).map((_,i)=>[r,g,b][i%3])])));
 const crc=buf=>{let c,crc=0xffffffff;for(const x of buf){c=(crc^x)&0xff;for(let k=0;k<8;k++)c=c&1?0xedb88320^(c>>>1):c>>>1;crc=(crc>>>8)^c}return (crc^0xffffffff)>>>0};
 const ch=(t,d)=>{const l=Buffer.alloc(4);l.writeUInt32BE(d.length);const td=Buffer.concat([Buffer.from(t),d]);const c=Buffer.alloc(4);c.writeUInt32BE(crc(td));return Buffer.concat([l,td,c])};
 const ih=Buffer.alloc(13);ih.writeUInt32BE(w,0);ih.writeUInt32BE(h,4);ih[8]=8;ih[9]=2;return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',ih),ch('IDAT',zlib.deflateSync(raw)),ch('IEND',Buffer.alloc(0))])};
(async()=>{
 const br=await chromium.launch();const errs=[];
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 // ---- settings card
 await a.evaluate(()=>location.hash='#admin/settings');await a.waitForSelector('#lg81Card');ok(await a.$$eval('#lg81Card [data-l81f]',x=>x.length)===3,'settings: one picker each for the owner, the consultant and the client');
 await a.setInputFiles('#lg81Card [data-l81f="owner"]',{name:'o.png',mimeType:'image/png',buffer:png(200,30,30)});await a.waitForSelector('#lg81Card [data-l81pv="owner"] img');
 await a.setInputFiles('#lg81Card [data-l81f="client"]',{name:'c.png',mimeType:'image/png',buffer:png(30,60,200)});await a.waitForSelector('#lg81Card [data-l81pv="client"] img');
 await a.fill('#lg81Card [data-l81n="owner"]','وزارة التعليم');await a.click('#lg81Save');
 await a.waitForFunction(()=>S.settings.logos&&S.settings.logos.owner&&S.settings.logos.client&&!S.settings.logos.consultant);ok(true,'saved locally: owner + client, no consultant');
 await a.evaluate(()=>Cloud.sync());await a.waitForTimeout(800);const st=M.db.nv_settings[0].data;
 ok(st.logos&&/^data:image\/png;base64,/.test(st.logos.owner)&&st.logos.names.owner==='وزارة التعليم'&&st.logos.consultant===null,'sent to the database settings key «logos» with the owner name');
 // ---- report header strip
 const strip=await a.evaluate(()=>{const d=document.createElement('div');d.innerHTML=logosHtml81();return [...d.querySelectorAll('figure')].map(f=>f.textContent.trim())});
 ok(strip.length===2&&strip[0].includes('وزارة التعليم')&&strip[1].includes('العميل'),'header strip: only the available logos (owner first, then the client)');
 const sid=await a.evaluate(()=>{if(!S.schools.length){S.schools.push({id:'s81',name:'مدرسة الشعارات',ident:'S81',active:true});reindex()}return S.schools[0].id});
 if(sid){const [w]=await Promise.all([a.waitForEvent('popup'),a.evaluate(id=>buildingReport48(id),sid)]);await w.waitForSelector('.lg81',{timeout:20000});ok(await w.$$eval('.lg81 img',x=>x.length)===2,'building report: logo strip on top');await w.close()}
 else ok(true,'(no building in the mock — building report skipped)');
 await a.evaluate(()=>location.hash='#admin/reports');await a.waitForSelector('#r68Out,[data-r68p],.r68',{timeout:20000}).catch(()=>{});
 const [w2]=await Promise.all([a.waitForEvent('popup'),a.evaluate(()=>r68Print('status'))]);await w2.waitForSelector('.lg81',{timeout:20000});ok(await w2.$$eval('.lg81 img',x=>x.length)===2,'reports page print: logo strip on top');await w2.close();
 ok(await a.evaluate(()=>B43.register([]).includes('lg81')),'labels register: logo strip on top');
 // ---- Excel cover
 const cov=await a.evaluate(async()=>{await needExcelJS();const wb=new ExcelJS.Workbook();await cover81(wb,'سجل الأصول',12);wb.addWorksheet('البيانات');const buf=await wb.xlsx.writeBuffer();const r=new ExcelJS.Workbook();await r.xlsx.load(buf);return {names:r.worksheets.map(w=>w.name),imgs:r.worksheets[0].getImages().length,t:r.worksheets[0].getCell('B11').value}});
 ok(cov.names[0]==='الغلاف'&&cov.names[1]==='البيانات'&&cov.imgs===2&&cov.t==='سجل الأصول','full Excel: a first sheet «الغلاف» with the two logos and the title');
 // ---- client form (platform owner)
 const CID='81818181-8181-8181-8181-818181818181';M.clients.push({id:CID,name:'شركة الاختبار',contact_name:'سعد',email:'s@t.test',cc:[],portal_url:'https://p.example/index.html',project_url:'https://t81.supabase.co',plan:'yearly',status:'active',mail_status:'sent',provisioned_at:new Date().toISOString(),starts_at:new Date().toISOString(),ends_at:new Date(Date.now()+3e10).toISOString(),grace_days:7,logos:{owner:null,client:null,consultant:null,names:{}}});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('#c143def');await a.evaluate(()=>document.getElementById('c143def').open=true);await a.waitForSelector('#cl_logos81');ok(await a.$$eval('#cl_logos81 [data-l81f]',x=>x.length)===3,'client form: three logo pickers');
 await a.click(`[data-client-edit="${CID}"]`);await a.waitForTimeout(300);
 await a.setInputFiles('#cl_logos81 [data-l81f="consultant"]',{name:'k.png',mimeType:'image/png',buffer:png(30,160,60)});await a.waitForSelector('#cl_logos81 [data-l81pv="consultant"] img');await a.fill('#cl_logos81 [data-l81n="consultant"]','مكتب الاستشارات');
 M.mails.length=0;await a.click('#clientSave');await a.waitForFunction(()=>/حُفظ|تم/.test(document.querySelector('#clientResult')?.textContent||''),null,{timeout:20000}).catch(()=>{});
 const sv=M.mails.find(m=>m.fn==='client-manager'&&m.body.action==='save');ok(sv&&sv.body.client.logos&&/^data:image\/png/.test(sv.body.client.logos.consultant)&&sv.body.client.logos.names.consultant==='مكتب الاستشارات','save sends the logos with the client (client-manager writes them into the client database)');
 M.mails.length=0;await a.click(`[data-client-edit="${CID}"]`);await a.waitForTimeout(300);await a.click('#clientSave');await a.waitForTimeout(1200);
 const sv2=M.mails.find(m=>m.fn==='client-manager'&&m.body.action==='save');ok(sv2&&sv2.body.client.logos===undefined,'unchanged logos are not sent (the client’s own copy is kept)');
 await a.screenshot({path:B+'/shots/81-client-logos.png',fullPage:false});
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
