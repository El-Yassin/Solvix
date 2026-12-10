// NV85: Solvix installable on phones — manifest, icons, Chrome installability (CDP), install sheet for iPhone / Android, customer project start address
const {chromium,devices}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();const fs=require('fs');fs.mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,ORIG='http://localhost:8766/',U=ORIG+'index.html';
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const route=async ctx=>ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain'}})}catch(e){await r.abort()}});
 // ---- files
 const man=await (await fetch(ORIG+'manifest.webmanifest')).json();ok(man.display==='standalone'&&man.start_url==='./'&&man.icons.length===3&&man.icons.some(i=>i.purpose==='maskable'),'manifest: standalone, start ./, 3 icons incl. maskable');
 for(const f of ['icons/icon-192.png','icons/icon-512.png','icons/maskable-512.png','icons/apple-touch-icon.png']){const r=await fetch(ORIG+f);ok(r.ok&&(await r.arrayBuffer()).byteLength>2000,'icon '+f)}
 // ---- Chrome says the app is installable (manifest + service worker)
 {const ctx=await br.newContext();await route(ctx);await ctx.addInitScript(()=>{try{localStorage.setItem('nv56_sw_test','1')}catch(e){}});const p=await ctx.newPage();p.on('pageerror',e=>errs.push(e.message));
  await p.goto(U+'#login');await p.waitForTimeout(1500);await p.evaluate(()=>navigator.serviceWorker&&navigator.serviceWorker.ready);await p.reload();await p.waitForTimeout(1500);
  const cdp=await ctx.newCDPSession(p);const r=await cdp.send('Page.getInstallabilityErrors');ok(r.installabilityErrors.length===0,'Chrome: installable ('+JSON.stringify(r.installabilityErrors.map(x=>x.errorId))+')');
  const am=await cdp.send('Page.getAppManifest');ok(/Solvix/.test(am.data||'')&&!(am.errors||[]).length,'Chrome reads the manifest without errors');
  ok(await p.$eval('link[rel=apple-touch-icon]',x=>x.getAttribute('href'))==='icons/apple-touch-icon.png'&&await p.$eval('meta[name=apple-mobile-web-app-capable]',x=>x.content)==='yes','iPhone home-screen tags');
  await ctx.close()}
 // ---- iPhone: the bar and the steps sheet
 {const ctx=await br.newContext({...devices['iPhone 13']});await route(ctx);const p=await ctx.newPage();p.on('pageerror',e=>errs.push(e.message));
  await p.goto(U+'#login');await p.waitForSelector('#nv85Bar',{timeout:15000});ok(true,'iPhone: «ثبّت تطبيق Solvix» bar');
  await p.click('#nv85Bar [data-nv85="go"]');await p.waitForSelector('#nv85Ov');const t=await p.textContent('#nv85Ov');ok(/إضافة إلى الشاشة الرئيسية/.test(t)&&/آيفون/.test(t),'iPhone: Share → Add to Home Screen steps');
  await p.screenshot({path:B+'/shots/85-iphone.png'});
  await p.click('[data-nv85t="and"]');ok(/تثبيت التطبيق/.test(await p.textContent('#nv85Ov [data-nv85b]')),'Android tab');
  await p.click('[data-nv85="cl"]');ok(!await p.$('#nv85Ov'),'sheet closes');
  await p.click('#nv85Bar [data-nv85="x"]');ok(!await p.$('#nv85Bar'),'✕ hides the bar');await p.reload();await p.waitForTimeout(2500);ok(!await p.$('#nv85Bar'),'…and it stays hidden');
  await ctx.close()}
 // ---- a customer's project link keeps its project in the installed app
 {const ctx=await br.newContext({...devices['Pixel 7']});await route(ctx);const p=await ctx.newPage();p.on('pageerror',e=>errs.push(e.message));
  const proj=Buffer.from(JSON.stringify({url:'https://abc.supabase.co',key:'sb_publishable_test'})).toString('base64');
  await p.goto(U+'?project='+encodeURIComponent(proj)+'#login');await p.waitForTimeout(1500);
  const href=await p.$eval('#nv85-manifest',x=>x.href);const m=JSON.parse(decodeURIComponent(href.split(',')[1]));
  ok(m.start_url.includes('?project=')&&m.start_url.startsWith(ORIG)&&m.icons[0].src.startsWith(ORIG),'customer link: manifest start address keeps ?project=');
  await ctx.close()}
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
