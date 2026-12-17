// NV112: the job titles of «إضافة مستخدم» follow the site's team page, one entry each, in two groups. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/employees?add=1');await a.waitForSelector('#u_role');
 const opts=await a.$$eval('#u_role option',x=>x.map(o=>o.textContent.trim()));
 ok(new Set(opts).size===opts.length,'no title twice: '+opts.join('، '));
 ok(!opts.includes('مشرف ميدان')&&!opts.includes('مشرف')&&!opts.includes('مدقق')&&!opts.includes('Admin'),'the old duplicate-looking titles are gone');
 const team=['مدير المشروع','المشرف','قائد الفريق','المُقيِّم (المسّاح الميداني)','ضمان الجودة الفنية'];ok(team.every((t,i)=>opts.indexOf(t)===i),'team titles first, in the order of the site team page');
 ok(opts.includes('مدير النظام'),'system admin is «مدير النظام» like the site');
 const groups=await a.$$eval('#u_role optgroup',x=>x.map(g=>g.label));ok(groups[0]==='فريق العمل'&&groups[1]==='جهة العميل (عرض فقط)','two groups: team and client side');
 ok(await a.$eval('#u_role',s=>s.value)==='field','the field assessor stays the default choice');
 await a.selectOption('#u_role','auditor');ok((await a.textContent('#u_hint')).includes('ضمان الجودة الفنية'),'the hint uses the new title');
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close();
})();
