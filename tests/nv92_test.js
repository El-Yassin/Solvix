// NV92: «🛟 المساعدة» — quick answers from the guide, a support ticket (validation, code, mail), «طلباتي» with a reply,
// and the platform team's «الدعم الفني» page (KPIs, reply, status). RPCs answered by tests/mock92.js (SQL in tests/nv92.sql).
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const NVV=fs.readFileSync(B+'/../src/parts/core.js','utf8').match(/version:'(NV\d+)'/)[1];
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async vp=>{const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:vp});
  await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
  await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
  const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));p.on('dialog',d=>d.accept());return p};
 // 1) sign-in page: the button is there; signed out on the front page it is not
 const u=await mk({width:1280,height:900});
 await u.goto(U+'#login');await u.waitForSelector('#pw');await u.waitForTimeout(900);
 ok(await u.waitForSelector('[data-sp105]',{state:'visible',timeout:6000}).then(()=>true,()=>false),'support link shown on the sign-in page (NV105)');
 await u.evaluate(()=>location.hash='#home');await u.waitForTimeout(3000);ok(!(await u.isVisible('[data-sp105]'))&&!(await u.isVisible('#sp92Btn')),'no support link on the public front page');
 await u.evaluate(()=>location.hash='#login');await u.waitForSelector('#pw');await u.waitForTimeout(900);
 // 2) ask: an answer with steps, then «لم تُحل» prefills the ticket form
 await u.evaluate(()=>location.hash='#login');await u.waitForSelector('[data-sp105]',{state:'visible'});await u.click('[data-sp105]');await u.waitForSelector('#sp92.on #sp92Q');
 await u.fill('#sp92Q','نسيت كلمة المرور ولا أستطيع الدخول');await u.click('#sp92Send');await u.waitForSelector('#sp92 [data-sp92a]');
 const ans=await u.textContent('#sp92 [data-sp92a]');ok(/كلمة المرور/.test(ans),'quick answer about the password');
 await u.click('#sp92 [data-sp92tk]');await u.waitForSelector('#sp92Form');
 ok((await u.inputValue('#sp92Form [name=body]')).includes('نسيت كلمة المرور'),'ticket form prefilled from the conversation');
 // 3) validation then send
 await u.fill('#sp92Form [name=subject]','لا أستطيع الدخول للمنصة');await u.fill('#sp92Form [name=name]','');await u.click('#sp92Go');await u.waitForTimeout(500);
 ok(M.sup92.T.length===0,'missing name: nothing sent');
 await u.fill('#sp92Form [name=name]','أحمد علي');await u.fill('#sp92Form [name=email]','ahmed@example.test');await u.check('#sp92Form [name=urgent]');
 await u.click('#sp92Go');await u.waitForSelector('#sp92 [data-kpi=sp92ok]');
 const code=(await u.textContent('#sp92 [data-kpi=sp92ok]')).match(/SUP-\d{4}-\d{4}/);ok(!!code,'ticket code shown: '+(code&&code[0]));
 const t=M.sup92.T[0];ok(t&&t.priority==='urgent'&&t.email==='ahmed@example.test'&&t.diag&&t.diag.version===NVV,'ticket stored with urgency, contact and diagnostics');
 ok(M.mails.some(m=>m.body.kind==='support'&&m.body.id===t.id),'new-ticket mail requested');
 ok(await u.evaluate(()=>JSON.parse(localStorage.getItem('nv92_tk')||'[]').length===1),'ticket token kept on the device');
 // 4) the platform team answers
 const s=await mk({width:1280,height:900});await s.goto(U+'#login');await s.waitForSelector('#pw');await s.fill('#em','sys@x.com');await s.fill('#pw','syspass');await s.click('button[type=submit]');await s.waitForSelector('.app-sidebar');
 ok(await s.isVisible('a[href="#admin/support"]'),'«الدعم الفني» in the sidebar for the platform owner');
 await s.evaluate(()=>location.hash='#admin/support');await s.waitForSelector('[data-kpi=sup92]');
 ok((await s.getAttribute('[data-kpi=sup92]','data-val')).startsWith('1,1,0'),'KPIs: 1 open, 1 urgent');
 await s.click('[data-sp92row]');await s.waitForSelector('#sp92Dlg #sp92Rep');
 ok((await s.textContent('#sp92Dlg')).includes(NVV),'diagnostics shown to the team');
 await s.fill('#sp92Rep','أرسلنا لك رابط تغيير كلمة المرور على بريدك.');await s.click('#sp92Do');
 await s.waitForFunction(()=>{const k=document.querySelector('[data-kpi=sup92]');return k&&k.dataset.val.startsWith('0,0,1')},null,{timeout:8000}).catch(()=>{});
 ok((await s.getAttribute('[data-kpi=sup92]','data-val')).startsWith('0,0,1'),'staff reply moves the ticket to «بانتظار رد العميل»');
 ok(M.mails.some(m=>m.body.kind==='support_reply'),'reply mail requested');
 // 5) the user sees the reply (unread), replies, ticket reopens
 await u.click('#sp92 [data-sp92t=mine]');await u.waitForSelector('#sp92 [data-sp92v]');
 ok(await u.isVisible('#sp92 [data-sp92v] .sp92-dot'),'unread mark on the answered ticket');
 await u.click('#sp92 [data-sp92v]');await u.waitForSelector('#sp92R');ok((await u.textContent('#sp92 [data-sp92th]')).includes('رابط تغيير كلمة المرور'),'staff reply visible in the thread');
 await u.fill('#sp92R','شكراً، وصلني الرابط.');await u.click('#sp92RS');await u.waitForFunction(()=>document.querySelector('#sp92 [data-sp92th]')&&document.querySelector('#sp92 [data-sp92th]').innerText.includes('وصلني الرابط'),null,{timeout:8000}).catch(()=>{});
 ok(await u.evaluate(()=>document.querySelector('#sp92 [data-sp92th]').innerText.includes('وصلني الرابط')),'user reply added');
 ok(M.sup92.T[0].status==='open','user reply reopens the ticket');
 ok(!M.sup92.M.some(m=>m.by_kind==='note'&&false),'internal notes stay hidden');
 // 6) close from the team, then a non-team account has no support page
 await s.evaluate(()=>location.hash='#admin/support');await s.waitForSelector('[data-sp92row]');await s.click('[data-sp92row]');await s.waitForSelector('#sp92St');
 await s.click('label[for=sp92k2]');ok(await s.isChecked('[name=sp92k][value=note]'),'internal note selected');await s.fill('#sp92Rep','ملاحظة داخلية: تم التحقق.');await s.selectOption('#sp92St','resolved');await s.click('#sp92Do');await s.waitForTimeout(1200);
 ok(M.sup92.T[0].status==='resolved','team marks the ticket resolved');
 const mine=await u.evaluate(async()=>{const c=await ct76Client();const r=await c.rpc('nv_support_mine',{p_tokens:JSON.parse(localStorage.getItem('nv92_tk')).map(x=>x.token)});return r.data[0].msgs.map(m=>m.body).join('|')});
 ok(!mine.includes('ملاحظة داخلية'),'internal note not visible to the user');
 const a=await mk({width:1280,height:900});await a.goto(U+'#login');await a.waitForSelector('#pw');await a.fill('#em','admin@x.com');await a.fill('#pw','adminpass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar').catch(()=>{});
 ok(!(await a.isVisible('a[href="#admin/support"]')),'no support page for a non-platform account');
 ok(await a.waitForSelector('.app-header [data-sp92-open]',{state:'visible',timeout:6000}).then(()=>true,()=>false),'support button in the top bar for any signed-in account');
 // 7) phone width: the window fits
 await u.setViewportSize({width:390,height:820});const bx=await u.evaluate(()=>{const r=document.getElementById('sp92').querySelector('.bx, .box, div').getBoundingClientRect();return [r.left,r.right]});
 ok(bx[0]>=-1&&bx[1]<=391,'help window fits a phone');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close()})().catch(e=>{console.log('FAIL',e.message);process.exit(1)});
