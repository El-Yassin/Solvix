// NV99: the survey plan — team per building (leader, supervisor, approver), assessors with their categories, Excel upload with
// a preview (errors block the save), replace, handover, warn / block mode; the assessor's «خطتي» and his categories in the asset form.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1360,height:900},acceptDownloads:true});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'text/plain','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));let answer='';a.on('dialog',d=>d.type()==='prompt'?d.accept(answer):d.accept());
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 for(let i=1;i<=8;i++)M.db.nv_schools.push({id:'s99'+i,ident:'S99-'+i,moe:'99'+i,name:'مبنى 99-'+i,city:'بريدة',status:'active'});
 M.db.nv_employees.push({id:'e991',number:'9901',name:'مقيم أول'},{id:'e992',number:'9902',name:'مقيم ثاني'},{id:'e993',number:'9903',name:'مقيم ثالث'});
 const E=M.db.nv_employees.filter(e=>/^e99/.test(e.id));ok(E.length===3,'three field employees');
 await a.reload();await a.waitForSelector('.app-sidebar',{timeout:60000});await a.evaluate(()=>Cloud.pull());await a.waitForFunction(()=>S.categories.length>3&&S.schools.length>=8&&S.employees.length>=3,null,{timeout:30000});
 M.db.nv_staff.push({user_id:'u-tl',email:'tl@x.com',name:'قائد أول',role:'leader',active:true},{user_id:'u-ap',email:'ap@x.com',name:'معتمد أول',role:'manager',active:true});
 await a.evaluate(()=>location.hash='#admin/survey');await a.waitForSelector('#v99T');
 ok(await a.locator('.app-sidebar a[href="#admin/survey"]').count()===1,'the sidebar has «خطة الحصر وفرق المباني» in the preparation group');
 const kv=async()=>(await a.getAttribute('[data-kpi=v99]','data-val')).split(',').map(Number);
 let k=await kv();ok(k[0]===8&&k[1]===0&&k[2]===k[0],'every building of the project starts outside the plan ('+k[0]+')');
 ok(await a.locator('.v99-scope .v99-chip').count()>=3,'the asset scope is shown');
 // bulk team for two buildings
 await a.click('#v99Add');await a.waitForSelector('tr[data-out="1"]');
 const ids=await a.$$eval('tr[data-out="1"]',t=>t.slice(0,2).map(x=>x.dataset.v99row));
 for(const id of ids)await a.check(`[data-v99s="${id}"]`);await a.click('#v99Bulk');await a.waitForSelector('#v99dlg #e99Save');
 const cats=await a.$$eval('#v99dlg [data-arow] [data-acat]',l=>l.map(x=>x.dataset.acat));
 await a.fill('#e99w','الموجة 1');await a.fill('#e99s','2027-01-03');await a.fill('#e99e','2027-01-05');
 await a.selectOption('#e99l','u-tl');await a.selectOption('#e99a','u-ap');await a.check('#e99rep');
 await a.selectOption('#v99dlg [data-arow] [data-aemp]',E[0].id);await a.check(`#v99dlg [data-arow] [data-acat="${cats[0]}"]`);
 ok(!(await a.isChecked('#v99dlg [data-arow] [data-aall]')),'ticking a category clears «كل الفئات»');
 await a.click('#e99Add');const r2='#v99dlg [data-arow]:nth-child(2)';await a.selectOption(r2+' [data-aemp]',E[1].id);await a.check(`${r2} [data-acat="${cats[0]}"]`);
 await a.click('#e99Save');await a.waitForTimeout(300);ok(/مقيّمَين/.test(await a.textContent('#e99M')),'one category for two assessors is refused before saving');
 await a.uncheck(`${r2} [data-acat="${cats[0]}"]`);await a.check(`${r2} [data-acat="${cats[1]}"]`);await a.click('#e99Save');
 await a.waitForSelector('#v99dlg',{state:'detached'});await a.waitForSelector('tr[data-v99row]:not([data-out])');
 k=await kv();ok(k[1]===2&&k[4]===2,'two buildings are in the plan with two assessors');
 ok((await a.textContent('#v99T')).includes('قائد أول')&&(await a.textContent('#v99T')).includes('معتمد أول'),'the leader and the approver show in the table');
 ok(await a.locator('tr[data-v99row] .v99-chip.w').count()>=1,'uncovered categories are flagged');
 // Excel: a bad file shows errors and cannot be saved
 const sch=await a.evaluate(()=>S.schools.slice(5,8).map(s=>[s.moe||s.ident,s.name]));
 const cn=await a.evaluate(c=>c.map(id=>get('categories',id).ar),cats.slice(0,2));
 const mk=async rows=>Buffer.from(await a.evaluate(async rows=>{await needXLSX();const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,XLSX.utils.aoa_to_sheet(rows),'x');return XLSX.write(wb,{type:'base64',bookType:'xlsx'})},rows),'base64');
 const H=await a.evaluate(()=>H99);
 const bad=[H,[sch[0][0],sch[0][1],E[0].number,cn[0],'tl@x.com','','ap@x.com','2027-01-10','2027-01-12','الموجة 2',''],[sch[0][0],sch[0][1],E[1].number,cn[0],'','','','','','',''],[sch[1][0],sch[1][1],E[2].number,'فئة لا وجود لها','','','','','','',''],['ZZZ-404','مبنى','','','','','','','','','']];
 await a.setInputFiles('#v99File',{name:'bad.xlsx',mimeType:'application/octet-stream',buffer:await mk(bad)});await a.waitForSelector('[data-kpi=v99imp]');
 let iv=(await a.getAttribute('[data-kpi=v99imp]','data-val')).split(',').map(Number);
 ok(iv[2]>=3&&!(await a.locator('#i99Go').count()),'a file with errors (category twice, unknown category, unknown building) cannot be saved — '+iv[2]+' errors');
 await a.click('#v99dlg [data-close] >> nth=0');
 const good=[H,[sch[0][0],sch[0][1],E[0].number,cn[0],'tl@x.com','','ap@x.com','2027-01-10','2027-01-12','الموجة 2',''],[sch[0][0],sch[0][1],E[1].number,cn[1],'','','','','','',''],[sch[1][0],sch[1][1],E[2].number,'','قائد أول','','','10/01/2027','','الموجة 2',''],[sch[2][0],sch[2][1],E[0].number,'الكل','','','','','','','']];
 await a.setInputFiles('#v99File',{name:'good.xlsx',mimeType:'application/octet-stream',buffer:await mk(good)});await a.waitForSelector('[data-kpi=v99imp]');
 iv=(await a.getAttribute('[data-kpi=v99imp]','data-val')).split(',').map(Number);ok(iv[0]===3&&iv[1]===4&&iv[2]===0,'a correct file: 3 buildings, 4 assessor rows, no errors');
 await a.click('#i99Go');await a.waitForSelector('#v99dlg',{state:'detached'});await a.waitForTimeout(400);k=await kv();ok(k[1]===5,'the upload adds 3 buildings to the 2 already planned');
 // export, template, print run without errors
 let dl=a.waitForEvent('download');await a.click('#v99Tpl');ok(/survey-plan\.xlsx/.test((await dl).suggestedFilename()),'the template downloads');
 dl=a.waitForEvent('download');await a.click('#v99Exp');ok(/survey-plan-/.test((await dl).suggestedFilename()),'the plan exports to Excel');
 const pop=a.waitForEvent('popup');await a.click('#v99Prn');const pw=await pop;await pw.waitForLoadState();ok((await pw.content()).includes('قائد الفريق: قائد أول'),'the team plan prints grouped by leader');await pw.close();
 // handover
 answer='';await a.click('#v99Mv');await a.waitForSelector('#m99Go');await a.selectOption('#m99f',E[2].id);await a.selectOption('#m99t',E[1].id);await a.click('#m99Go');await a.waitForTimeout(300);
 ok(/السبب/.test(await a.textContent('#m99M')),'a handover needs a reason');await a.fill('#m99r','إجازة');await a.click('#m99Go');await a.waitForSelector('#v99dlg',{state:'detached'});await a.waitForTimeout(400);
 ok(!(await a.textContent('#v99T')).includes(E[2].name),'the absent assessor has no building left');
 // replace with a file of one building
 await a.setInputFiles('#v99File',{name:'one.xlsx',mimeType:'application/octet-stream',buffer:await mk([H,[sch[2][0],sch[2][1],E[0].number,'','','','','','','','']])});await a.waitForSelector('#i99rep');
 await a.check('#i99rep');await a.click('#i99Go');await a.waitForSelector('#v99dlg',{state:'detached'});await a.waitForTimeout(400);k=await kv();ok(k[1]===1,'«استبدال الخطة» keeps only the buildings of the file');
 // mode
 await a.check('[name=v99m][value=block]');await a.waitForTimeout(300);await a.click('#v99Log');await a.waitForSelector('#v99dlg');ok((await a.textContent('#v99dlg')).includes('تغيير الوضع')&&(await a.textContent('#v99dlg')).includes('نقل عمل مقيّم'),'the log has the mode change and the handover');await a.click('#v99dlg [data-close] >> nth=0');
 await a.check('[name=v99m][value=warn]');await a.waitForTimeout(300);
 // field: plan two categories for E[0] in a building, sign in as him
 const sid=ids[0];await a.evaluate(async([sid,e0,c])=>{await rpc99('nv_survey_save',{p_project:null,p_rows:[{school_id:sid,wave:'الموجة 1',start_on:'2026-12-01',end_on:'2027-03-01',approver_id:'u-sys',assess:[{emp:e0,cats:[c]}]}],p_replace:false})},[sid,E[0].id,cats[0]]);
 M.users['t99@x.com']={id:'u-T99',pw:'techpass',kind:'tech'};M.db.nv_employees.find(e=>e.id===E[0].id).user_id='u-T99';
 const ctx2=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:420,height:880}});await ctx2.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,r=>r.abort());
 await ctx2.exposeFunction('__mockCall',j=>M.handle(j));await ctx2.addInitScript({path:B+'/mock-client.js'});const f=await ctx2.newPage();f.on('pageerror',e=>errs.push('FIELD '+e.message));f.on('dialog',d=>d.accept());
 await f.goto(U+'#login');await f.waitForSelector('#em');await f.fill('#em','t99@x.com');await f.fill('#pw','techpass');await f.click('button[type=submit]');await f.waitForSelector('#screen-data',{timeout:30000});
 await f.waitForSelector('#f99Home',{timeout:15000});ok((await f.textContent('#f99Home')).includes('خطتي')&&(await f.textContent('#f99Home')).includes(cn[0]),'the assessor sees «خطتي» with his building and category');
 await f.evaluate(()=>location.hash='#buildings');await f.waitForTimeout(600);ok((await f.textContent('#app')).includes((await f.evaluate(s=>get('schools',s).name,sid))),'the planned building is in «مبانيّ» before any asset');
 await f.waitForFunction(()=>S.rooms.length&&S.categories.length,null,{timeout:30000});
 await f.evaluate(([sid,eid])=>{const r=S.rooms[0];S.collections.push({id:'c99t',employee_id:eid,school_id:sid,floor:'1',room_number:'1',room_name_id:r.id,quantity:1,created_at:new Date().toISOString(),updated_at:new Date().toISOString()});setSess({emp:eid,school:sid,coll:'c99t'});location.hash='#asset'},[sid,E[0].id]);
 await f.waitForSelector('#cat99');const o=await f.$$eval('#a_category_id option',l=>l.map(x=>[x.value,x.textContent]));
 ok(o[1][0]===cats[0],'his category is first in the asset form');ok(o.slice(2).some(x=>/خارج فئاتك/.test(x[1])),'other categories are marked «خارج فئاتك» in warn mode');
 await f.selectOption('#a_category_id',o[2][0]);ok(await f.locator('#cat99.w').count()===1,'choosing another category shows the warning');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.log('FAIL',e.message);process.exitCode=1;process.exit(1)});
