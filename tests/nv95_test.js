// NV95: the installed app (display-mode standalone) opens on the customer sign-in page, never on the product front page;
// the browser still shows the front page at the bare address.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const STANDALONE=`(()=>{const mm=window.matchMedia.bind(window);window.matchMedia=q=>/display-mode:\\s*standalone/.test(q)?{matches:true,media:q,addListener(){},removeListener(){},addEventListener(){},removeEventListener(){}}:mm(q)})()`;
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async(app,ios)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:390,height:844}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));
  await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);
  if(app)await ctx.addInitScript(STANDALONE);
  if(ios)await ctx.addInitScript(`Object.defineProperty(navigator,'standalone',{get:()=>true})`);
  await ctx.addInitScript({path:B+'/mock-client.js'});const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 const signIn=p=>p.waitForSelector('.sx-auth input[type=password]',{timeout:30000}).then(()=>true,()=>false);
 // 1) a browser visitor: front page (unchanged)
 const b=await mk(false);await b.goto(U);ok(!!(await b.waitForSelector('.lp58 h1',{timeout:30000}).catch(()=>null)),'browser: the bare address shows the product front page');
 // 2) installed app (Android / desktop): sign-in, no front page
 const a=await mk(true);await a.goto(U);ok(await signIn(a)&&!(await a.$('.lp58')),'installed app: opens on the customer sign-in page, not the front page');
 ok(await a.evaluate(()=>{const l=document.querySelector('.sx-brand');return !l||l.getAttribute('href')!=='#home'}),'installed app: the sign-in logo does not lead to the front page');
 await a.goto(U+'#login');ok(await signIn(a)&&!(await a.$('.lp58')),'installed app: #login stays on the sign-in page');
 // 3) iPhone home-screen app (navigator.standalone)
 const i=await mk(false,true);await i.goto(U);ok(await signIn(i)&&!(await i.$('.lp58')),'iPhone home-screen app: opens on the sign-in page');
 // 4) the manifest still starts at the app address
 const man=JSON.parse(fs.readFileSync(B+'/../manifest.webmanifest','utf8'));ok(man.start_url==='./'&&man.display==='standalone','manifest: standalone, start_url ./');
 ok(!errs.length,'no page errors'+(errs.length?' '+errs.join(' | '):''));await br.close()})().catch(e=>{console.error(e);process.exit(1)});
