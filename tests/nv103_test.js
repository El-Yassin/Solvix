// NV103: after «إعادة إرسال الدخول» the platform owner sees the client sign-in details once (copy / WhatsApp), even when the mail fails. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.type()==='prompt'?d.accept('x'):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const day=864e5,iso=d=>new Date(Date.now()+d*day).toISOString();
 const C1='51111111-1111-1111-1111-111111111111',C2='52222222-2222-2222-2222-222222222222';
 const cl=(id,name,email)=>({id,name,contact_name:'سعد',email,cc:[],portal_url:'https://portal.example/index.html',plan:'yearly',status:'active',mail_status:'sent',starts_at:iso(0),ends_at:iso(365),grace_days:7,max_schools:80,max_assets:20000,max_field:8,max_staff:3,max_projects:null,modules:null,project_url:'https://c.supabase.co',publishable_key:'sb_publishable_x'});
 M.clients.push(cl(C1,'شركة الرواد للمرافق','saad@client.test'));Object.assign(M.clients[0],{remote_user_id:'u1',provisioned_at:iso(-1),mail_status:'error',project_url:'https://abc.supabase.co',publishable_key:'sb_publishable_x'});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector(`[data-client-resend="${C1}"]`);
 await a.click(`[data-client-resend="${C1}"]`);await a.waitForSelector('#pw103');
 ok(await a.textContent('#pw103 [data-pw=password]')==='Tq7-pass-103','the new password is shown once');
 ok(await a.textContent('#pw103 [data-pw=email]')==='saad@client.test'&&/supabase|Solvix|project=/.test(await a.textContent('#pw103 [data-pw=url]')),'the login e-mail and link are shown');
 ok(/لم يُرسل البريد/.test(await a.textContent('#pw103')),'a failed mail is explained');
 const wa=await a.getAttribute('#pw103 [data-pw103=wa]','href');ok(/^https:\/\/wa\.me\/\?text=/.test(wa)&&decodeURIComponent(wa).includes('Tq7-pass-103'),'WhatsApp button carries the details');
 await a.click('#pw103 [data-pw103=close]');ok(!(await a.$('#pw103')),'closing removes it (nothing kept on the page)');
 ok(!(await a.evaluate(()=>JSON.stringify(localStorage)+JSON.stringify(sessionStorage))).includes('Tq7-pass-103'),'the password is not stored in the browser');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})();
