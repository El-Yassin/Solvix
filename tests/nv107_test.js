// NV107: a client project's account signs in from the main app (e-mail → its project, company code), the project banner / back, and «📲 رابط التطبيق» on the clients page. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const PRJ={name:'شركة الرواد',code:'CL-0107',url:'https://abc107.supabase.co',key:'sb_publishable_abc107_0123456789'};let looked=0,coded=0;
const h0=M.handle;M.handle=j=>{const s=JSON.parse(j);
 if(s.op==='rpc'&&s.fn==='nv_login_route'){looked++;if(s.args.p_email==='own107@client.test'){M.users['own107@client.test']={id:'u-own107',pw:'Own-107-pass',kind:'admin'};return JSON.stringify({data:[PRJ],error:null})}return JSON.stringify({data:[],error:null})}
 if(s.op==='rpc'&&s.fn==='nv_login_code'){coded++;return JSON.stringify({data:/^cl-0107$/i.test(s.args.p_code)?PRJ:null,error:null})}
 return h0(j)};
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async(vw)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vw||{width:390,height:844}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.type()==='prompt'?d.accept('cl-0107'):d.accept());return p};
 // 1) the owner of a new company signs in on the main app with his e-mail
 const t=await mk();await t.goto(U+'#login');await t.waitForSelector('#pw');await t.waitForSelector('[data-c107=code]');
 ok(/رمز الشركة/.test(await t.textContent('[data-c107=code]')),'the sign-in page offers «ادخل برمز الشركة»');
 await t.fill('#em','own107@client.test');await t.fill('#pw','Own-107-pass');await t.click('button[type=submit]');
 await t.waitForFunction(()=>{try{return JSON.parse(localStorage.getItem('solvix_cloud_cfg')).url==='https://abc107.supabase.co'}catch(e){return false}},null,{timeout:15000});
 ok(looked===1,'«wrong password» on the main project looks the e-mail up');
 await t.waitForLoadState('load');await t.waitForFunction(()=>!/#login$/.test(location.hash)||document.querySelector('.app-sidebar'),null,{timeout:30000}).catch(()=>{});
 await t.waitForSelector('.app-sidebar, #screen-data',{timeout:30000});ok(true,'after the reload he is signed in to his company project');
 ok(JSON.parse(await t.evaluate(()=>localStorage.getItem('nv107_proj'))).name==='شركة الرواد','the device remembers the company project');
 ok(!(await t.evaluate(()=>JSON.stringify(localStorage)+JSON.stringify(sessionStorage))).includes('Own-107-pass'),'the password is not stored');
 // 2) after sign-out the sign-in page names the project and can go back to the main site
 await t.evaluate(async()=>{await Cloud.sb().then(c=>c.auth.signOut());location.hash='#login';location.reload()});await t.waitForSelector('[data-c107=prj]',{timeout:20000});
 ok(/شركة الرواد/.test(await t.textContent('[data-c107=prj]'))&&!(await t.$('[data-c107=code]')),'the sign-in page shows the company project');
 await t.click('[data-c107-back]');await t.waitForSelector('[data-c107=code]',{timeout:20000});
 ok(!(await t.evaluate(()=>localStorage.getItem('nv107_proj'))),'«الموقع الرئيسي» returns the app to the main site');
 // 3) company code
 await t.click('[data-c107-code]');await t.waitForSelector('[data-c107=prj]',{timeout:20000});ok(coded===1&&/شركة الرواد/.test(await t.textContent('[data-c107=prj]')),'the company code opens the company project');
 // 4) an unknown account keeps the normal message
 await t.click('[data-c107-back]');await t.waitForSelector('[data-c107=code]',{timeout:20000});await t.fill('#em','nobody@x.com');await t.fill('#pw','whatever1');await t.click('button[type=submit]');
 await t.waitForFunction(()=>/غير صحيحة/.test(document.body.textContent),null,{timeout:15000});ok(looked===2&&!(await t.$('#c107Wait')),'an unknown account still gets «wrong e-mail or password»');
 // 5) platform owner: «📲 رابط التطبيق» on the clients page
 const a=await mk({width:1280,height:900});await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const C1='51071111-1111-1111-1111-111111111111';
 M.clients.push({id:C1,name:'شركة الرواد',code:'CL-0107',contact_name:'سعد',email:'own107@client.test',cc:[],portal_url:'https://portal.example/index.html',plan:'yearly',status:'active',mail_status:'sent',starts_at:new Date().toISOString(),ends_at:new Date(Date.now()+3e10).toISOString(),grace_days:7,remote_user_id:'u1',provisioned_at:new Date().toISOString(),project_url:PRJ.url,publishable_key:PRJ.key});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector(`[data-c107app="${C1}"]`,{timeout:15000});await a.click(`[data-c107app="${C1}"]`);await a.waitForSelector('#c107Dlg [data-c107l]');
 const link=await a.textContent('#c107Dlg [data-c107l]');const pj=JSON.parse(Buffer.from(decodeURIComponent(link.split('project=')[1].split('#')[0]),'base64').toString());
 ok(pj.url===PRJ.url&&pj.key===PRJ.key&&/#login$/.test(link),'the app link opens the client\'s own project');
 ok(await a.textContent('#c107Dlg [data-c107c]')==='CL-0107'&&!!(await a.$('#c107Dlg .qr svg')),'the dialog shows the company code and a QR');
 ok(decodeURIComponent(await a.getAttribute('#c107Dlg [data-c107wa]','href')).includes('CL-0107'),'WhatsApp carries the link and the code');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})();
