// NV69: public front page «فريق العمل» (#home/team) — six roles, org chart, responsibility matrix, governance principles, home strip
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html';
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const mk=async vp=>{const ctx=await br.newContext({viewport:vp});await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));return p};
 const p=await mk({width:1366,height:900});await p.goto(U+'#home');await p.waitForSelector('.lp58 h1',{timeout:30000});
 ok(await p.$$eval('#lp58Nav a',a=>a.map(x=>x.textContent.trim()).join('|'))==='الرئيسية|المميزات|كيف يعمل|جولة في المنصة|لمن|فريق العمل|الأسئلة الشائعة|اطلب عرضاً','tab «فريق العمل» before the FAQ');
 ok(await p.$$eval('.lp58 .tm-strip a',x=>x.length)===6&&!!await p.$('.lp58 .ex[href="#home/team"]'),'home: team strip with six roles + explore card');
 await p.click('#lp58Nav a[href="#home/team"]');await p.waitForSelector('.tm-card');
 ok(await p.evaluate(()=>location.hash)==='#home/team'&&await p.$eval('#lp58Nav a.on',a=>a.textContent.trim())==='فريق العمل','#home/team opens with its tab active');
 const t=await p.textContent('.lp58');
 ok(['Assessor','Team Leader','Supervisor','Technical Assurance','System Admin','Logistics Responsible'].every(x=>t.includes(x)),'all six roles named in English');
 ok(await p.$$eval('.tm-card',x=>x.length)===6&&await p.$$eval('.tm-card',x=>x.every(c=>c.querySelectorAll('li').length>=4&&c.querySelector('.gv')&&c.querySelector('.mis'))),'six cards with mission, responsibilities and a governance rule');
 ok(await p.$$eval('.tm-org .tm-node',x=>x.length)===8&&!!await p.$('.tm-node.lead[data-tm="sup"]')&&await p.$$eval('.tm-node[data-tm="tl"]',x=>x.length)===3,'org chart: supervisor at the top over three team leaders');
 ok(await p.$$eval('.tm-raci tbody tr',x=>x.length)===9&&await p.$$eval('.tm-raci tbody tr',rows=>rows.every(r=>r.querySelector('.k.a'))),'matrix: 9 activities, each with an accountable role');
 ok(await p.$$eval('.tm-pr div',x=>x.length)===5&&t.includes('فصل المهام'),'governance principles');
 ok(await p.$eval('#tm-sup',e=>e.textContent.includes('Audit Visits')&&e.textContent.includes('مجموعة من الفرق')),'supervisor: group of teams + audit visits');
 await p.click('.tm-node[data-tm="lg"]');await p.waitForTimeout(800);ok(await p.$eval('#tm-lg',e=>{const r=e.getBoundingClientRect();return r.top>=-5&&r.top<innerHeight/2}),'a role in the chart scrolls to its card');
 await p.screenshot({path:B+'/shots/69-team.png',fullPage:true});
 const v=await mk({width:390,height:844});await v.goto(U+'#home/team');await v.waitForSelector('.tm-card');
 ok(await v.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'phone: no sideways page scroll (the matrix scrolls in its own box)');
 await v.screenshot({path:B+'/shots/69-team-phone.png',fullPage:true});
 ok(!/rakizora|راكيزورا|شلفا|shalfa/i.test(t),'no mention of any other company');
 ok(!errs.length,'no page errors '+errs.join(' | '));await br.close()})();
