// NV105: credentials dialog after adding a user, dashboard / tasks first in the sidebar, «الدعم الفني» moved off the page, «سجل تعذّر الوصول». Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.type()==='prompt'?d.accept('x'):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 // sidebar: dashboard and tasks first
 const first=await a.$$eval('.app-sidebar .sidebar-menu > li',L=>L.slice(0,2).map(li=>li.textContent.trim()));
 ok(/لوحة التحكم/.test(first[0])&&/مهامي/.test(first[1]),'«لوحة التحكم» and «مهامي» are the first two items: '+first.join(' | '));
 ok(!!(await a.$('.app-sidebar a[href="#admin/exceptions"]'))&&/سجل تعذّر الوصول/.test(await a.textContent('.app-sidebar a[href="#admin/exceptions"]')),'«سجل تعذّر الوصول» in the sidebar');
 // support
 await a.waitForTimeout(800);
 ok(await a.evaluate(()=>{const b=document.getElementById('sp92Btn');return !b||getComputedStyle(b).display==='none'}),'no floating help button');
 ok(/الدعم الفني/.test(await a.textContent('.app-header [data-sp92-open]')),'«الدعم الفني» in the top bar');
 await a.click('.app-header [data-sp92-open]');await a.waitForSelector('#sp92.on');ok(true,'it opens the support window');
 await a.evaluate(()=>document.getElementById('sp92').classList.remove('on'));
 // add a user → the credentials dialog
 await a.evaluate(()=>location.hash='#admin/employees?add=1');await a.waitForSelector('#fu');
 await a.selectOption('#u_role','coordinator');await a.fill('#u_name','نورة');await a.fill('#u_email','noura@x.com');const pw=await a.inputValue('#u_pw');
 await a.click('#fu button.btn-primary');await a.waitForSelector('#cr105');
 const T=await a.textContent('#cr105T');
 ok(T.includes('مرحباً نورة')&&T.includes('noura@x.com')&&T.includes(pw)&&/#login/.test(T)&&/تغيير كلمة المرور/.test(T),'fixed welcome text with link, e-mail, password and steps');
 await a.fill('#cr105P','0551234567');const wa=await a.getAttribute('#cr105W','href');
 ok(wa.startsWith('https://wa.me/966551234567?text=')&&decodeURIComponent(wa).includes(pw),'WhatsApp to the typed number (05… → 966…)');
 await a.fill('#cr105E','someone@else.com');const mt=await a.getAttribute('#cr105M','href'),gm=await a.getAttribute('#cr105G','href');
 ok(mt.startsWith('mailto:someone%40else.com?subject=')&&decodeURIComponent(mt).includes(pw),'e-mail to any address');
 ok(gm.includes('mail.google.com')&&gm.includes('someone%40else.com'),'Gmail compose link');
 await a.click('#cr105X');ok(!(await a.$('#cr105')),'closing removes it');
 ok(!(await a.evaluate(()=>JSON.stringify(localStorage)+JSON.stringify(sessionStorage))).includes(pw),'the password is not stored in the browser');
 // sign-in page: a link under the form
 const p2=await ctx.newPage();await p2.goto(U+'#admin/login');await p2.waitForSelector('.sx-auth form');await p2.waitForSelector('[data-sp105]',{timeout:5000}).catch(()=>{});
 ok(/الدعم الفني/.test(await p2.textContent('[data-sp105]').catch(()=>'')),'sign-in page: «الدعم الفني» link under the form');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})();
