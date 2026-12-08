// NV74: projects inside one client database — create / edit / delete, move buildings, project picker narrows the pages, field hides paused projects (offline mode)
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();require('fs').mkdirSync(__dirname+'/shots',{recursive:true});
const B=__dirname,U='http://localhost:8766/index.html?local';
(async()=>{
 const br=await chromium.launch();const ctx=await br.newContext({viewport:{width:1366,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push('PAGEERR '+e.message));const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 p.on('dialog',d=>d.accept());
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','a@b.com');await p.fill('#pw','123456');await p.fill('#pw2','123456');await p.click('button[type=submit]');await p.waitForSelector('.nvd [data-kpi=bar]');
 ok(!(await p.$('[data-p74]')),'no project picker before any project');
 await p.click('.sidebar-menu a[href="#admin/projects"]');await p.waitForSelector('#p74Box #p74New2');ok(true,'empty state with «مشروع جديد»');
 const mk=async(code,name,st)=>{await p.click('#p74New,#p74New2');await p.waitForSelector('#p74Form.show #pf_code');await p.fill('#pf_code',code);await p.fill('#pf_name',name);if(st)await p.selectOption('#pf_status',st);await p.click('#pf_save');await p.waitForSelector('#p74Form',{state:'detached'});await p.waitForSelector(`[data-p74card] .code:text("${code}")`)};
 await mk('QSM-1','مدارس القصيم');ok(await p.$$eval('[data-p74card]',x=>x.length)===1,'project 1 created');
 await p.click('#p74New');await p.waitForSelector('#p74Form.show #pf_code');await p.fill('#pf_code','qsm-1');await p.fill('#pf_name','x');await p.click('#pf_save');await p.waitForSelector('#pf_err:not(.d-none)');ok((await p.textContent('#pf_err')).includes('رمز المشروع مستخدم'),'duplicate code refused (case-insensitive)');
 await p.fill('#pf_code','QSM-2');await p.fill('#pf_starts_on','2027-02-01');await p.fill('#pf_ends_on','2027-01-01');await p.click('#pf_save');await p.waitForFunction(()=>document.querySelector('#pf_err').textContent.includes('النهاية قبل'));ok(true,'end before start refused');
 await p.fill('#pf_ends_on','');await p.fill('#pf_name','مباني بريدة');await p.click('#pf_save');await p.waitForSelector('#p74Form',{state:'detached'});await p.waitForFunction(()=>document.querySelectorAll('[data-p74card]').length===2);ok(true,'project 2 created');
 ok(await p.$('[data-kpi=p74none]')!==null&&+(await p.getAttribute('[data-kpi=p74none]','data-val'))===2170,'2170 buildings without a project');
 // move 30 buildings of the smallest city to project 1 through the bulk action
 await p.goto(U+'#admin/schools');await p.waitForSelector('#nvt-schools tbody tr');ok(await p.$('#nvt-schools [data-f="proj"]')!==null,'buildings table has a project filter');
 const city=await p.evaluate(()=>{const m={};for(const s of S.schools)m[s.city]=(m[s.city]||0)+1;return Object.entries(m).sort((a,b)=>a[1]-b[1]).filter(x=>x[1]>=25)[0][0]});await p.selectOption('#nvt-schools [data-f="city"]',city);const n=+(await p.textContent('#nvt-schools [data-nvt="count"]')).split(' ')[0];
 await p.check('#nvt-schools [data-nvt="all"]');await p.click('#nvt-schools [data-nvb="proj"]');await p.waitForSelector('#p74Dlg.show #p74Sel');
 const p1=await p.evaluate(()=>P74.all().find(x=>x.code==='QSM-1').id);await p.selectOption('#p74Sel',p1);await p.click('#p74Ok');await p.waitForFunction(id=>S.schools.filter(s=>s.project_id===id).length>0,p1);
 ok(await p.evaluate(([id,n])=>S.schools.filter(s=>s.project_id===id).length===n,[p1,n]),`moved ${n} buildings to QSM-1`);
 // picker
 await p.goto(U+'#admin/projects');await p.waitForSelector('[data-p74]');ok(true,'project picker appears in the top bar');
 ok((await p.getAttribute(`[data-p74card="${p1}"] [data-kpi=p74]`,'data-val')).startsWith(n+','),'card counts the buildings');
 await p.click(`[data-p74card="${p1}"] [data-p74go][data-to="#admin/schools"]`);await p.waitForSelector('#nvt-schools tbody tr');ok((await p.textContent('#nvt-schools [data-nvt="count"]'))===`${n} من ${n}`,'«المباني» of the project shows only its buildings');
 ok(await p.$eval('[data-p74]',s=>s.value)===p1,'picker shows the chosen project');
 await p.goto(U+'#admin');await p.waitForSelector('.nvd [data-kpi=bar]');const bar=await p.getAttribute('.nvd [data-kpi=bar]','data-val');ok(bar.split(',').map(Number).reduce((a,b)=>a+b,0)===n,'dashboard bar counts only the project buildings: '+bar);
 await p.selectOption('[data-p74]','');await p.waitForFunction(()=>{const b=document.querySelector('.nvd [data-kpi=bar]');return b&&b.dataset.val.split(',').map(Number).reduce((a,c)=>a+c,0)===2170});ok(true,'«كل المشاريع» = all 2170');
 await p.selectOption('[data-p74]','none');await p.waitForFunction(n=>{const b=document.querySelector('.nvd [data-kpi=bar]');return b&&b.dataset.val.split(',').map(Number).reduce((a,c)=>a+c,0)===2170-n},n);ok(true,'«بدون مشروع» = the rest');await p.selectOption('[data-p74]','');
 // building form has the project select; new building while a project is chosen joins it
 await p.evaluate(id=>P74.set(id),p1);await p.goto(U+'#admin/schools/create');await p.waitForSelector('[name=project_id],#f_project_id');const sel=await p.$('[name=project_id]')?'[name=project_id]':'#f_project_id';ok(await p.$eval(sel,s=>s.value)===p1,'new building form defaults to the chosen project');
 // field: a paused project hides its buildings
 const sid=await p.evaluate(id=>S.schools.find(s=>s.project_id===id&&s.status==='active').id,p1);
 ok(await p.evaluate(id=>fieldOpen74(get('schools',id)),sid),'active project: building open in the field');
 await p.evaluate(id=>{P74.get(id).status='paused'},p1);ok(await p.evaluate(id=>!fieldOpen74(get('schools',id)),sid),'paused project: building hidden in the field');await p.evaluate(id=>{P74.get(id).status='active'},p1);
 // delete: refused with buildings, allowed when empty
 await p.goto(U+'#admin/projects');await p.waitForSelector('[data-p74card]');ok(!(await p.$(`[data-p74del="${p1}"]`)),'no delete button on a project with buildings');
 const p2=await p.evaluate(()=>P74.all().find(x=>x.code==='QSM-2').id);await p.click(`[data-p74del="${p2}"]`);await p.waitForFunction(()=>document.querySelectorAll('[data-p74card]').length===1);ok(true,'empty project deleted');
 ok(await p.evaluate(()=>P74.delP(P74.all()[0].id).then(()=>false,e=>/project has buildings/.test(e.message))),'P74.delP refuses a project with buildings');
 await p.screenshot({path:B+'/shots/nv74_projects.png'});
 ok(errs.length===0,'no page errors '+errs.join(' | '));await br.close()})();
