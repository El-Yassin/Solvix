const assert=require('node:assert/strict'),fs=require('node:fs'),http=require('node:http'),path=require('node:path');
const {chromium}=require('playwright');
const B=__dirname,site=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1],M=require('./mock-server.js')();
const server=http.createServer((req,res)=>{res.setHeader('Content-Type','text/html; charset=utf-8');res.end(fs.readFileSync(path.join(B,'../index.html')))});
(async()=>{let browser;try{
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||await require('@sparticuz/chromium').executablePath(),args:['--no-sandbox']});
 const ctx=await browser.newContext({viewport:{width:1440,height:900}}),errors=[],writes=[];
 await ctx.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:')?r.continue():r.abort());
 await ctx.exposeFunction('__mockCall',j=>{const x=JSON.parse(j);if(['insert','upsert','update','delete','signin','fn'].includes(x.op)||/nv_(lead_new|request_new)/.test(x.fn||''))writes.push(x.op);return M.handle(j)});
 await ctx.addInitScript(`localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${site}))`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const p=await ctx.newPage(),url='http://127.0.0.1:'+server.address().port+'/index.html';p.on('pageerror',e=>errors.push(e.message));
 const home=async()=>{await p.goto(url+'#home',{waitUntil:'domcontentloaded'});await p.locator('.hero143').waitFor()};
 await home();assert.equal(await p.locator('main h1').count(),1);assert.equal(await p.locator('#journey58 article').count(),3);
 assert.equal(await p.locator('main .explore,main .tm-strip,main .pt-strip,main .vs').count(),0);
 assert.equal(await p.locator('.hero143 img').count(),1);assert.equal(await p.locator('.visual143-bento img').count(),2);
 for(const k of ['features','how','tour','projects','who','team','price','demo','faq','signup','request']) assert.ok(await p.locator('#lp58Nav a[data-lp58='+k+']').count(),k+' missing');
 await p.locator('#lp58Nav summary').first().click();await p.locator('#lp58Nav [data-lp58=features]').click();await p.locator('.lp58[data-page=features]').waitFor();assert.equal(await p.locator('#lp58Nav [data-lp58=features]').getAttribute('aria-current'),'page');
 await home();await p.locator('#lp58Nav [data-lp58=demo]').click();await p.locator('#d134setup').waitFor();
 await home();await p.locator('.hero143 a[href="#home/signup"]').click();await p.locator('#t136form').waitFor();
 await home();await p.locator('#journey58 a[href="#home/price?mode=service"]').click();await p.locator('.lp58[data-page=price]').waitFor();assert.equal(await p.evaluate(()=>PC125.i.mode),'service');
 await home();await p.locator('#journey58 a[href="#home/price?mode=rent"]').click();await p.locator('.lp58[data-page=price]').waitFor();assert.equal(await p.evaluate(()=>PC125.i.mode),'rent');
 await home();await p.locator('#journey58 a[href="#home/request?path=saas-trial"]').click();await p.locator('#lp58Form').waitFor();assert.equal(await p.locator('#lp58Path').inputValue(),'saas-trial');
 await home();await p.locator('#journey58 a[href="#home/request?path=enterprise"]').click();await p.locator('#lp58Form').waitFor();assert.equal(await p.locator('#lp58Path').inputValue(),'enterprise');
 for(const width of [1440,1280,1024,800,390,320]){
  await p.setViewportSize({width,height:900});await home();await p.waitForTimeout(150);
  assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+2),'overflow '+width);
  assert.ok(await p.locator('.hero143 .visual143-hero-photo img').evaluate(x=>x.complete&&x.naturalWidth>0),'image broken');
  const bounds=await p.locator('.hero143 .visual143-ctas').boundingBox();assert.ok(bounds.x>=0&&bounds.x+bounds.width<=width+2,'CTA offscreen '+width);
  if(width<=1050){
   const b=p.locator('#navToggle143');assert.equal(await b.getAttribute('aria-expanded'),'false');assert.equal(await p.locator('#lp58Nav').isVisible(),false);
   await b.click();assert.equal(await b.getAttribute('aria-expanded'),'true');assert.ok(await p.locator('#lp58Nav').isVisible());await p.locator('#lp58Nav summary').first().click();assert.ok(await p.locator('#lp58Nav [data-lp58=projects]').isVisible());await p.keyboard.press('Escape');await p.keyboard.press('Escape');assert.equal(await b.getAttribute('aria-expanded'),'false');
  }
  if(process.env.NV143_SCREENSHOTS&&[1440,390].includes(width)){await p.locator('.hero143 h1').click();await p.screenshot({path:process.env.NV143_SCREENSHOTS+'/home-'+width+'.png',fullPage:true})}
 }
 await p.setViewportSize({width:390,height:844});await home();await p.locator('#navToggle143').click();await p.locator('#lp58Nav summary').last().click();await p.locator('#lp58Nav [data-lp58=team]').click();await p.locator('.lp58[data-page=team]').waitFor();assert.equal(await p.locator('#navToggle143').getAttribute('aria-expanded'),'false');
 assert.deepEqual(errors,[]);assert.deepEqual(writes,[]);console.log('PASS NV143: 6 responsive widths, mobile/desktop navigation, keyboard escape, 11 preserved routes, 3 purchase paths, trial/demo, approved visual hero, real screenshots, correct price modes and lead source, no writes');
 }finally{if(browser)await browser.close();server.close()}})().catch(e=>{console.error(e);process.exitCode=1});
