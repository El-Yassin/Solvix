// Local browser test of active/expired trial journey and platform-only access.
const assert=require('node:assert/strict'),fs=require('node:fs'),http=require('node:http'),path=require('node:path');
const {chromium}=require('playwright');
const B=__dirname,site=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1],M=require('./mock-server.js')();
const server=http.createServer((req,res)=>{res.setHeader('Content-Type','text/html; charset=utf-8');res.end(fs.readFileSync(path.join(B,'../index.html')))});
const day=n=>new Date(Date.now()+n*864e5).toISOString();
M.clients.push(
 {id:'trial-active',name:'Trial Active Fixture',code:'CL-TRIAL-1',status:'active',plan:'trial',stage:'work',created_at:day(-2),provisioned_at:day(-2),ends_at:day(5),usage:{assets:4}},
 {id:'trial-expired',name:'Trial Expired Fixture',code:'CL-TRIAL-2',status:'active',plan:'trial',stage:'work',created_at:day(-9),provisioned_at:day(-9),ends_at:day(-2),usage:{assets:6}});
(async()=>{await new Promise(r=>server.listen(0,'127.0.0.1',r));let browser;
 try{browser=await chromium.launch({...process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:{},args:['--no-sandbox']});
  const url='http://127.0.0.1:'+server.address().port+'/index.html',errors=[];
  async function session(email,password){const ctx=await browser.newContext({viewport:{width:1280,height:900}});
   await ctx.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:')?r.continue():r.abort());
   await ctx.exposeFunction('__mockCall',j=>{const s=JSON.parse(j);if(['nv_leads_list','nv_requests_list'].includes(s.fn))return JSON.stringify({data:[],error:null});return M.handle(j)});
   await ctx.addInitScript(`localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${site}))`);await ctx.addInitScript({path:B+'/mock-client.js'});
   const p=await ctx.newPage();p.on('pageerror',e=>errors.push(e.message));await p.goto(url+'#login',{waitUntil:'domcontentloaded'});
   await p.locator('#em').fill(email);await p.locator('#pw').fill(password);await p.locator('button[type=submit]').click();
   await p.locator('.app-sidebar').waitFor({timeout:20000});await p.goto(url+'#admin/journey');return p}
  const p=await session('sys@x.com','syspass');
  const active=p.locator('[data-j132c=trial] [data-j132i="c:trial-active"]'),expired=p.locator('[data-j132c=trialexpired] [data-j132i="c:trial-expired"]');
  await active.waitFor();await expired.waitFor();assert.equal(await expired.getAttribute('data-lv'),'r');assert.equal(await active.getAttribute('data-lv'),'g');
  await p.locator('#j132late').click();assert.equal(await active.count(),0);assert.equal(await expired.count(),1);
  const o=await session('admin@x.com','adminpass');await o.getByText('لفريق المنصة',{exact:false}).first().waitFor();assert.equal(await o.locator('#j132').count(),0);
  assert.deepEqual(errors,[]);console.log('PASS NV138: trial cards, expiry color, late filter, platform-only access');
 }finally{if(browser)await browser.close();server.close()}
})().catch(e=>{console.error(e);process.exitCode=1;server.close()});
