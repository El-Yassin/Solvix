// NV108: password reset by a 6-digit code, a failed sign-in that names its case, the «connected to» line, and a new password from the users page opening the send-credentials window. Mock Supabase; client-manager's public actions are answered here.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const sent=[];let code='482915',reset=null;
const h0=M.handle;M.handle=j=>{const s=JSON.parse(j);
 if(s.op==='fn'&&s.name==='client-manager'&&['login_check','pw_send','pw_reset'].includes((s.body||{}).action)){const b=s.body;sent.push(b);let d;
  if(b.action==='login_check')d=b.email==='known@x.com'?{ok:true,state:'ok',project:'شركة الاختبار'}:b.email==='stop@x.com'?{ok:true,state:'stopped',project:'شركة الاختبار'}:{ok:true,state:'none',project:'شركة الاختبار',others:[{name:'شركة الرواد',code:'CL-0107'}]};
  else if(b.action==='pw_send')d=b.email==='known@x.com'?{ok:true,sent:true,minutes:15}:{ok:false,state:'none',project:'شركة الاختبار',others:[]};
  else{if(b.code!==code)d={ok:false,error:'wrong code',left:3};else{reset=b.password;M.users['known@x.com']={id:'u-known',pw:b.password,kind:'admin'};d={ok:true}}}
  return JSON.stringify({data:d,error:null})}
 return h0(j)};
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async(vw)=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vw||{width:390,height:844}});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.type()==='prompt'?d.accept(d.defaultValue()||'Xy-1234567'):d.accept());return p};
 const t=await mk();await t.goto(U+'#login');await t.waitForSelector('#pw');
 // 5) connected-to line
 await t.waitForSelector('[data-c108]');ok(/متصل بمشروع/.test(await t.textContent('[data-c108]'))&&/test-solvix/.test(await t.textContent('[data-c108]')),'the sign-in page says which project it connects to');
 // 3) failed sign-in names its case
 const fail=async(em)=>{await t.fill('#em',em);await t.fill('#pw','wrong-pass1');await t.click('button[type=submit]');await t.waitForFunction(n=>document.querySelectorAll('.sx-auth .alert, .sx-auth [role=alert], .sx-err').length&&!document.querySelector('.sx-go[disabled]'),null,{timeout:15000}).catch(()=>{});await t.waitForTimeout(400);return t.textContent('.sx-auth')};
 let txt=await fail('known@x.com');ok(/كلمة المرور غير صحيحة لهذا الحساب في مشروع «شركة الاختبار»/.test(txt),'an existing account: «wrong password in project …»');
 txt=await fail('other@x.com');ok(/لا يوجد حساب بهذا البريد في مشروع «شركة الاختبار»/.test(txt)&&/شركة الرواد/.test(txt)&&/CL-0107/.test(txt),'no account here: names the company that has the e-mail and its code');
 txt=await fail('stop@x.com');ok(/الحساب موقوف/.test(txt),'a stopped account says so');
 ok(sent.filter(x=>x.action==='login_check').every(x=>x.project_url==='https://test-solvix.supabase.co'),'the check is made against the project this page uses');
 // 1) reset by code
 await t.evaluate(()=>location.hash='#forgot');await t.waitForSelector('#em');ok(/رمز من 6 أرقام/.test(await t.textContent('.sx-auth')),'«نسيت كلمة المرور» now sends a 6-digit code');
 await t.fill('#em','ghost@x.com');await t.click('button[type=submit]');await t.waitForFunction(()=>/لا يوجد حساب/.test(document.body.textContent),null,{timeout:10000});ok(true,'an unknown e-mail is told there is no account');
 await t.fill('#em','known@x.com');await t.click('button[type=submit]');await t.waitForSelector('#c108',{timeout:10000});ok(/صالح 15 دقيقة/.test(await t.textContent('.sx-auth')),'step 2 asks for the code and the new password');
 await t.fill('#c108','111111');await t.fill('#pw','New-pass-108');await t.fill('#pw2','New-pass-108');await t.click('button[type=submit]');await t.waitForFunction(()=>/الرمز غير صحيح/.test(document.body.textContent),null,{timeout:10000});ok(/بقيت 3/.test(await t.textContent('.sx-auth')),'a wrong code is refused with the tries left');
 await t.fill('#c108','٤٨٢٩١٥');await t.fill('#pw','New-pass-108');await t.fill('#pw2','New-pass-10');await t.click('button[type=submit]');await t.waitForFunction(()=>/غير متطابقتين/.test(document.body.textContent),null,{timeout:10000});ok(true,'the two passwords must match');
 await t.fill('#c108','٤٨٢٩١٥');await t.fill('#pw','New-pass-108');await t.fill('#pw2','New-pass-108');await t.click('button[type=submit]');
 await t.waitForSelector('.app-sidebar, #screen-data',{timeout:30000});ok(reset==='New-pass-108','the right code (Arabic digits too) sets the password and signs in at once');
 // 4) new password from the users page → send-credentials window with a link to this project
 const a=await mk({width:1280,height:900});await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','admin@x.com');await a.fill('#pw','adminpass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 await a.evaluate(async()=>{const demo=seedLists({});S.employees=demo.employees.slice(0,3);reindex();save('employees');await Cloud.sync()});
 await a.evaluate(()=>location.hash='#admin/employees');await a.waitForSelector('[data-setpw]',{timeout:20000});await a.click('[data-setpw] >> nth=0');
 await a.waitForSelector('#cr105',{timeout:15000});const ctext=await a.textContent('#cr105');
 ok(/مشرف ميدان/.test(ctext)&&/project=/.test(ctext),'a new field password opens the send window; its link opens this company project');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})();
