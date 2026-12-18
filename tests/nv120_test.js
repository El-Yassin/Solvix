// NV120: owner dashboard Excel + monthly usage chart on the owner page — against the mock Supabase
// the client project's accounts (admin / title / state / last sign-in), a new password shown once, stop / enable, title change. Mock Supabase.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
(async()=>{
 const br=await chromium.launch();const errs=[];const prompts=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>{if(d.type()==='prompt')d.accept(prompts.shift()??'');else d.accept()});
 await a.goto(U+'#admin');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('#initCloud');await a.click('#initCloud');await a.waitForSelector('.alert-success',{timeout:60000});
 const CID='11011011-0110-0110-0110-011011011011',iso=d=>new Date(Date.now()+d*864e5).toISOString();
 M.clients.push({id:CID,name:'Solvix Test122026',code:'CL-0110',contact_name:'مالك الاختبار',email:'solvix2030@x.com',cc:[],portal_url:'https://p.example/index.html',project_url:'https://t110.supabase.co',publishable_key:'sb_publishable_t110',plan:'yearly',status:'active',mail_status:'sent',provisioned_at:iso(-5),remote_user_id:'11111111-0000-0000-0000-000000000110',starts_at:iso(-5),ends_at:iso(24),max_schools:20,max_staff:3,max_field:10,max_assets:10000,created_at:iso(-5),usage:{schools:1,assets:0}});
 const ym=k=>{const d=new Date();d.setDate(1);d.setMonth(d.getMonth()-k);return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')};
 M.hist120.push({client_id:CID,month:ym(0),assets:150,assets_30:60,schools:12,schools_done:5,active_7:3,field:4,at:iso(0)},{client_id:CID,month:ym(2),assets:20,assets_30:20,schools:5,schools_done:0,active_7:1,field:2,at:iso(-62)});
 await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('#d75Xl');ok(true,'the owner dashboard has «تصدير Excel»');
 const [dl]=await Promise.all([a.waitForEvent('download',{timeout:30000}),a.click('#d75Xl')]);const f=await dl.path();require('fs').copyFileSync(f,B+'/shots/nv120_owner.xlsx');ok(/owner-dashboard-\d{4}-\d{2}-\d{2}\.xlsx$/.test(dl.suggestedFilename()),'file name '+dl.suggestedFilename());
 const XLSX=(()=>{try{return require('xlsx')}catch(e){return null}})();
 if(XLSX){const wb=XLSX.readFile(f);ok(wb.SheetNames.join('|')==='العملاء|الاستخدام الشهري','two sheets: '+wb.SheetNames.join('|'));
  const c=XLSX.utils.sheet_to_json(wb.Sheets['العملاء']),r=c.find(x=>x['العميل']==='Solvix Test122026');ok(r&&r['الرمز']==='CL-0110'&&r['حد المباني']===20,'the client row with its code and limits');
  const m=XLSX.utils.sheet_to_json(wb.Sheets['الاستخدام الشهري']).filter(x=>x['العميل']==='Solvix Test122026');ok(m.length===2&&m[0]['الأصول المحصورة']===150,'two months of that client, newest first')}
 else{const b=require('fs').readFileSync(f);ok(b.length>1000&&b[0]===0x50,'an xlsx file was downloaded ('+b.length+' bytes)')}
 await a.click(`#d75T tr[data-d75row="${CID}"] td.nm`);await a.waitForSelector('.u120 [data-kpi=u120]',{timeout:20000});
 const v=(await a.getAttribute('.u120 [data-kpi=u120]','data-val')).split(',');ok(v.length===12&&v[11]==='150'&&v[9]==='20'&&v[10]==='','12 months; this month 150, two months ago 20, a month without reading empty: '+v.join(','));
 ok((await a.$$('.u120 .col.none')).length===10,'months without a reading are drawn empty');
 await a.click('[data-u120k=active_7]');ok((await a.getAttribute('.u120 [data-kpi=u120]','data-val')).split(',')[11]==='3','switching to «نشطون 7 أيام» redraws');
 await a.screenshot({path:B+'/shots/nv120_owner.png',fullPage:true});
 M.hist120.length=0;await a.evaluate(()=>location.hash='#admin/clients');await a.waitForSelector('#d75Xl');await a.click(`#d75T tr[data-d75row="${CID}"] td.nm`);await a.waitForSelector('.u120 .card-body');ok(!(await a.$('.u120 [data-kpi=u120]'))&&/لا توجد قراءات/.test(await a.textContent('.u120')),'no reading yet = an empty state');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
