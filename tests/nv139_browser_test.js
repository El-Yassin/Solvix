const assert=require('node:assert/strict'),fs=require('node:fs'),http=require('node:http'),path=require('node:path');
const {chromium}=require('playwright'),{PGlite}=require('@electric-sql/pglite'),{pgcrypto}=require('@electric-sql/pglite/contrib/pgcrypto');
const B=__dirname,root=path.resolve(B,'..'),site=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1],M=require('./mock-server.js')();
const server=http.createServer((req,res)=>{res.setHeader('Content-Type','text/html; charset=utf-8');res.end(fs.readFileSync(path.join(root,'index.html')))});
(async()=>{let browser;const db=new PGlite({extensions:{pgcrypto}});
 try {
  for(const p of ['tests/supabase_stub.sql','solvix_setup.sql','migrations/095_trial_pool.sql','migrations/096_trial_upgrade.sql']){await db.exec(fs.readFileSync(path.join(root,p),'utf8'));console.log('PASS '+p)}
  const rentInput=JSON.stringify({mode:'rent',kind:'baseline',levels:4,assets:1000,users:8,months:12,billing:'year'});
  const rentBefore=(await db.query('select public.nv_price_quote($1::jsonb) v',[rentInput])).rows[0].v;
  for(const p of ['migrations/097_asset_pricing.sql','tests/nv139.sql']){await db.exec(fs.readFileSync(path.join(root,p),'utf8'));console.log('PASS '+p)}
  assert.deepEqual((await db.query('select public.nv_price_quote($1::jsonb) v',[rentInput])).rows[0].v,rentBefore,'SaaS pricing must be identical before and after migration');
  console.log('PASS unchanged SaaS rental quote');
  await new Promise(r=>server.listen(0,'127.0.0.1',r));
  browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||await require('@sparticuz/chromium').executablePath(),args:['--no-sandbox']});
  const ctx=await browser.newContext({viewport:{width:1280,height:900}}),errors=[];
  await ctx.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:')?r.continue():r.abort());
  await ctx.exposeFunction('__mockCall',async j=>{const x=JSON.parse(j);if(x.fn==='nv_price_public'||x.fn==='nv_price_quote'){try{const q=x.fn==='nv_price_public'?await db.query('select public.nv_price_public() v'):await db.query('select public.nv_price_quote($1::jsonb) v',[JSON.stringify(x.args.i)]);return JSON.stringify({data:q.rows[0].v,error:null})}catch(e){return JSON.stringify({data:null,error:{message:e.message}})}}if(x.fn==='nv_price_get'){const cfg=(await db.query('select public.nv_price_default() v')).rows[0].v;return JSON.stringify({data:{cfg,default:cfg,ver:0,vers:[]},error:null})}
    if(x.fn==='nv_price_try'){try{const q=await db.query('select public.nv_price_calc($1::jsonb,$2::jsonb) v',[JSON.stringify(x.args.p_cfg),JSON.stringify(x.args.p_input)]);return JSON.stringify({data:q.rows[0].v,error:null})}catch(e){return JSON.stringify({data:null,error:{message:e.message}})}}return M.handle(j)});
  await ctx.addInitScript(`localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${site}))`);await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errors.push(e.message));await p.goto('http://127.0.0.1:'+server.address().port+'/index.html#home',{waitUntil:'domcontentloaded'});
  await p.locator('#journey58 a[href="#home/price?mode=rent"]').click();await p.locator('[data-pcmode=rent][aria-checked=true]').waitFor();
  await p.locator('#lp58Nav a[data-lp58=home]').click();
  await p.locator('#journey58 a[href="#home/price?mode=service"]').click();await p.locator('[data-pcmode=service][aria-checked=true]').waitFor();
  console.log('PASS NV143: live SQL-backed calculator opens in correct mode from each homepage path');
  await p.locator('[data-pcmode=service]').click();await p.locator('#pc_assets').fill('1000');
  await p.locator('#pc125Res [data-k=assets]').waitFor();let before=await p.locator('#pc125Res [data-kpi=pc125]').getAttribute('data-val');
  assert.equal(await p.locator('[data-pcb]').count(),0);
  await p.locator('#pc_bcount').fill('100');await p.waitForTimeout(600);assert.equal(await p.locator('#pc125Res [data-kpi=pc125]').getAttribute('data-val'),before);
  await p.locator('[data-estmode139]').check();
  await p.locator('[data-est139=estimate_rooms]').fill('20');await p.locator('[data-est139=estimate_per_room]').fill('4');await p.locator('[data-est139=estimate_shared]').fill('10');assert.equal(await p.locator('#pc_assets').inputValue(),'90');assert.ok(await p.locator('#pc_assets').isDisabled());
  await p.locator('#pc125Res .wr').filter({hasText:'السعر استرشادي'}).waitFor();
  await p.setViewportSize({width:390,height:844});assert.equal(await p.locator('#pc125Steps').evaluate(e=>e.scrollWidth<=e.clientWidth+2),true,'estimate mobile layout');await p.setViewportSize({width:1280,height:900});
  await p.locator('[data-estmode139]').uncheck();assert.ok(await p.locator('#pc_assets').isEnabled());
  await p.locator('[data-pcmode=rent]').click();assert.equal(await p.locator('#pc_bcount').count(),0);await p.locator('#pc125Res [data-k=base]').waitFor();
  await p.setViewportSize({width:390,height:844});assert.equal(await p.locator('#pc125Steps').evaluate(e=>e.scrollWidth<=e.clientWidth+2),true);
  await p.setViewportSize({width:1280,height:900});await p.goto('http://127.0.0.1:'+server.address().port+'/index.html#login');await p.locator('#em').fill('sys@x.com');await p.locator('#pw').fill('syspass');await p.locator('button[type=submit]').click();await p.locator('.app-sidebar').waitFor();await p.goto('http://127.0.0.1:'+server.address().port+'/index.html#admin/pricing');
  await p.locator('[data-pr123t=service]').click();await p.getByText('زيارة الموقع الجغرافي',{exact:true}).waitFor();assert.equal(await p.locator('[data-addsize]').count(),0);assert.equal(await p.locator(`[data-p='["service","site_visit"]']`).inputValue(),'0');
  assert.deepEqual(errors,[]);console.log('PASS NV139: real SQL quote, buildings not charged, estimator, switching rent, mobile');
 }finally{if(browser)await browser.close();server.close();await db.close()}
})().catch(e=>{console.error(e.message,e.where||'');process.exitCode=1;server.close()});
