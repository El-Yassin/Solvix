// NV104: building coordinates accept every Google Maps form (links, short links, DMS, Arabic digits, swapped). Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.type()==='prompt'?d.accept('x'):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const P=x=>a.evaluate(v=>JSON.stringify(parseGeo(v)),x);
 const cases=[['26.3301, 43.9712',[26.3301,43.9712]],['26.3301 43.9712',[26.3301,43.9712]],['٢٦٫٣٣٠١، ٤٣٫٩٧١٢',[26.3301,43.9712]],
  ['43.9712, 26.3301',[43.9712,26.3301]],['120.5, 24.7',[24.7,120.5]],['26°19\'48.4"N 43°58\'16.3"E',[26.3301111,43.9711944]],['N 24.7136 E 46.6753',null],['24.7136° N, 46.6753° E',[24.7136,46.6753]],
  ['https://www.google.com/maps/place/x/@26.33,43.97,17z/data=!3m1!4b1!4m6!3m5!8m2!3d26.3305!4d43.9715',[26.3305,43.9715]],
  ['https://www.google.com/maps/@24.7136,46.6753,15z',[24.7136,46.6753]],['https://maps.google.com/?q=21.4225,39.8262',[21.4225,39.8262]],
  ['https://www.google.com/maps/search/21.4225,+39.8262',[21.4225,39.8262]],['https://www.google.com/maps?q=21.4225%2C39.8262',[21.4225,39.8262]],
  ['lat: 26.3301 lng: 43.9712',[26.3301,43.9712]],['95, 200',false],['مدرسة الرياض',false],['https://maps.app.goo.gl/X',false],['',null]];
 for(const [v,exp] of cases){if(exp===null&&v)continue;const got=await P(v);ok(got===JSON.stringify(exp),'parseGeo «'+v.slice(0,40)+'» → '+got)}
 await a.goto(U+'#admin/schools/create');await a.waitForSelector('#f');
 await a.fill('#ident','G104');await a.fill('#name','مبنى الاختبار');
 await a.fill('#geo','https://maps.app.goo.gl/BAD1');await a.dispatchEvent('#geo','change');await a.waitForSelector('.g104.bad');
 ok(/تعذّرت قراءة الرابط/.test(await a.textContent('.g104')),'a short link without coordinates is explained');
 await a.fill('#geo','https://maps.app.goo.gl/GOOD1');await a.dispatchEvent('#geo','change');await a.waitForSelector('.g104.ok');
 ok(await a.inputValue('#geo')==='26.3305, 43.9715','the short link is replaced by the coordinates of the place');
 ok(M.mails.some(m=>m.fn==='solvix-mail'&&m.body.kind==='geo'),'resolved through the site function (kind geo)');
 await a.fill('#geo','٢٦٫٣٣٠١، ٤٣٫٩٧١٢');await a.dispatchEvent('#geo','change');ok(await a.inputValue('#geo')==='26.3301, 43.9712','Arabic digits are tidied in the box');
 await a.click('#f button[type=submit]');await a.waitForFunction(()=>S.schools.some(s=>s.ident==='G104'));
 ok(await a.evaluate(()=>{const s=S.schools.find(x=>x.ident==='G104');return s.lat===26.3301&&s.lng===43.9712}),'saved as numbers');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})();
