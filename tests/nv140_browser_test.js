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
  for(const p of ['migrations/098_after_sales.sql','tests/nv140.sql']){await db.exec(fs.readFileSync(path.join(root,p),'utf8'));console.log('PASS '+p)}
  assert.deepEqual((await db.query('select public.nv_price_quote($1::jsonb) v',[rentInput])).rows[0].v,rentBefore);
  await db.exec(`insert into public.nv_price_cfg(id,cfg) values(1,jsonb_set(jsonb_set(public.nv_price_default(),'{addons,premium_support,on}','true'),'{addons,premium_support,price}','100')) on conflict (id) do update set cfg=excluded.cfg`);
  await new Promise(r=>server.listen(0,'127.0.0.1',r));
  browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||await require('@sparticuz/chromium').executablePath(),args:['--no-sandbox']});
  const ctx=await browser.newContext({viewport:{width:1280,height:900}}),errors=[];
  await ctx.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:')?r.continue():r.abort());
  await ctx.exposeFunction('__mockCall',async j=>{const x=JSON.parse(j);if(x.fn==='nv_price_public'||x.fn==='nv_price_quote'){try{const q=x.fn==='nv_price_public'?await db.query('select public.nv_price_public() v'):await db.query('select public.nv_price_quote($1::jsonb) v',[JSON.stringify(x.args.i)]);return JSON.stringify({data:q.rows[0].v,error:null})}catch(e){return JSON.stringify({data:null,error:{message:e.message}})}}if(x.fn==='nv_price_get'){const cfg=(await db.query('select public.nv_price_default() v')).rows[0].v;return JSON.stringify({data:{cfg,default:cfg,ver:0,vers:[]},error:null})}
    if(x.fn==='nv_price_try'){try{const q=await db.query('select public.nv_price_calc($1::jsonb,$2::jsonb) v',[JSON.stringify(x.args.p_cfg),JSON.stringify(x.args.p_input)]);return JSON.stringify({data:q.rows[0].v,error:null})}catch(e){return JSON.stringify({data:null,error:{message:e.message}})}}return M.handle(j)});
  await ctx.addInitScript(`localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${site}))`);await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errors.push(e.message));await p.goto('http://127.0.0.1:'+server.address().port+'/index.html#home/price',{waitUntil:'domcontentloaded'});
  await p.locator('[data-pcmode=service]').click();await p.locator('#pc_assets').fill('1000');
  await p.locator('#pc125Res [data-k=assets]').waitFor();let before=await p.locator('#pc125Res [data-kpi=pc125]').getAttribute('data-val');
  await p.locator('[data-after140=view]').click();await p.locator('[data-after-summary140]').waitFor();
  assert.equal(await p.locator('#pc125Res [data-kpi=pc125]').getAttribute('data-val'),before);
  await p.locator('[data-after140=full]').click();await p.locator('[data-aftermod140=ai]').check();
  await p.locator('[data-after-summary140]').getByText('المساعد الذكي',{exact:false}).waitFor();
  assert.equal(await p.locator('#pc125Res [data-kpi=pc125]').getAttribute('data-val'),before);
  await p.locator('[data-addon140=premium_support]').check();
  await p.locator('[data-after-summary140]').getByText('الدعم الفني المميز',{exact:false}).waitFor();
  assert.equal(await p.locator('#pc125Res [data-kpi=pc125]').getAttribute('data-val'),before);
  await p.setViewportSize({width:390,height:844});assert.equal(await p.locator('#pc125Steps').evaluate(e=>e.scrollWidth<=e.clientWidth+2),true);
  await p.setViewportSize({width:1280,height:900});
  await p.locator('[data-pcmode=rent]').click();await p.locator('#pc125Res [data-k="addon:premium_support"]').waitFor();
  assert.equal(await p.locator('[data-after-summary140]').count(),0);
  await p.goto('http://127.0.0.1:'+server.address().port+'/index.html#login');await p.locator('#em').fill('sys@x.com');await p.locator('#pw').fill('syspass');await p.locator('button[type=submit]').click();await p.locator('.app-sidebar').waitFor();await p.goto('http://127.0.0.1:'+server.address().port+'/index.html#admin/pricing');
  await p.locator('[data-pr123t=addons]').click();await p.locator('[data-add140]').waitFor();assert.equal(await p.locator('#pr123Tab input[type=checkbox]').first().isChecked(),false);
  assert.deepEqual(errors,[]);console.log('PASS NV140: deferred display, unchanged current price, shared rental addon, mobile, admin controls');
 }finally{if(browser)await browser.close();server.close();await db.close()}
})().catch(e=>{console.error(e.message,e.where||'');process.exitCode=1;server.close()});
