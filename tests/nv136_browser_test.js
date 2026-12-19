// Local browser acceptance test: no real signup, emails, or external network.
const assert=require('node:assert/strict'),fs=require('node:fs'),http=require('node:http'),path=require('node:path');
const {chromium}=require('playwright');
const B=__dirname,site=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1],M=require('./mock-server.js')();
const server=http.createServer((req,res)=>{res.setHeader('Content-Type','text/html; charset=utf-8');res.end(fs.readFileSync(path.join(B,'../index.html')))});
(async()=>{
 await new Promise(r=>server.listen(0,'127.0.0.1',r));let browser;
 try {
  browser=await chromium.launch({...process.env.CHROMIUM_PATH?{executablePath:process.env.CHROMIUM_PATH}:{},args:['--no-sandbox']});
  const ctx=await browser.newContext({viewport:{width:390,height:844}}),calls=[],errors=[];let available=false;
  await ctx.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:')?r.continue():r.abort());
  await ctx.exposeFunction('__mockCall',j=>{const x=JSON.parse(j);
   if(x.op==='fn'&&x.name==='client-manager'){const b=x.body;calls.push(b);
    let result;if(b.action==='trial_start')result=available?{ok:true,id:'fixture-otp'}:{ok:false,state:'unavailable',error:'لا توجد مساحة جاهزة'};
    else if(b.action==='trial_finish')result=b.code==='123456'?{ok:true,login_url:'https://example.invalid/#login'}:{ok:false,state:'invalid',error:'رمز غير صحيح'};
    else throw new Error('unexpected action '+b.action);
    return JSON.stringify({data:result,error:null});
   }return M.handle(j);
  });
  await ctx.addInitScript(`localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${site}))`);await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errors.push(e.message));
  await p.goto('http://127.0.0.1:'+server.address().port+'/index.html#home/signup',{waitUntil:'domcontentloaded'});
  const form=p.locator('#t136form');await form.waitFor();
  const fill=async()=>{await form.locator('[name=name]').fill('Trial Manager');await form.locator('[name=company]').fill('Fixture Company');await form.locator('[name=email]').fill('fixture@example.invalid')};
  await fill();await form.locator('button[type=submit]').click();await p.getByText('لا توجد مساحة جاهزة',{exact:true}).waitFor();
  assert.equal(await p.locator('#trial136 a[href="#home/request?path=saas-trial"]').isVisible(),true);
  available=true;await form.locator('button[type=submit]').click();await form.locator('[name=code]').waitFor();
  await p.locator('#t136again').click();await form.locator('[name=email]').waitFor();await fill();await form.locator('button[type=submit]').click();await form.locator('[name=code]').waitFor();
  await form.locator('[name=code]').fill('123455');await form.locator('[name=password]').fill('FixturePassword12!');await form.locator('button[type=submit]').click();
  await p.getByText('رمز غير صحيح',{exact:true}).waitFor();await form.locator('[name=code]').fill('123456');await form.locator('button[type=submit]').click();
  await p.getByText('تم تفعيل تجربتك',{exact:true}).waitFor();assert.equal(await p.locator('#trial136 a').getAttribute('href'),'https://example.invalid/#login');
  assert.deepEqual(calls.map(x=>x.action),['trial_start','trial_start','trial_start','trial_finish','trial_finish']);
  assert.ok(calls.slice(0,3).every(x=>!x.password));assert.equal(calls[4].id,'fixture-otp');
  assert.ok(await p.locator('#trial136').evaluate(e=>e.scrollWidth<=e.clientWidth+2),'mobile signup must not overflow');
  assert.equal(await p.evaluate(()=>JSON.stringify(localStorage).includes('FixturePassword12!')),false);
  assert.deepEqual(errors,[]);console.log('PASS NV136: fallback, OTP/resend, wrong code, successful signup, login link, mobile, no password persisted');
 }finally{if(browser)await browser.close();server.close()}
})().catch(e=>{console.error(e);process.exitCode=1;server.close()});
