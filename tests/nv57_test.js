// NV57: «حذف الاشتراك وكل بياناته» — button in the subscription card, typed confirmation, server reset, photos removed, page cleared.
// nv_project_reset is answered here like migration 052 (the SQL itself is tested in tests/nv57.sql).
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const calls=[];const handle=M.handle;
M.handle=j=>{const s=JSON.parse(j);
  if(s.op==='rpc'&&s.fn==='nv_project_reset'){calls.push(s.args);const need=(M.sub.customer||'').trim()||'حذف';if((s.args.p_confirm||'').trim()!==need)return JSON.stringify({data:null,error:{message:'confirmation does not match'}});
    const n={schools:M.db.nv_schools.length,assets:M.db.nv_collections.filter(c=>c.type_id).length,field:M.db.nv_employees.length,staff:M.db.nv_staff.filter(x=>x.role!=='sysadmin').length};
    M.db.nv_collections.length=0;M.db.nv_schools.length=0;M.db.nv_employees.length=0;for(let i=M.db.nv_staff.length-1;i>=0;i--)if(M.db.nv_staff[i].role!=='sysadmin')M.db.nv_staff.splice(i,1);
    Object.assign(M.sub,{customer:'',ends_at:null,max_schools:null});if(s.args.p_settings)Object.assign(M.db.nv_settings[0].data,{app_name:'Solvix',logo:null});return JSON.stringify({data:Object.assign(n,{ok:true}),error:null})}
  return handle(j)};
(async()=>{
 const br=await chromium.launch();const errs=[];
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1280,height:900}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts|[abc]\.tile)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream','access-control-allow-origin':'*'}})}catch(e){await r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript({path:B+'/mock-client.js'});
 const p=await ctx.newPage();p.on('pageerror',e=>errs.push('PAGEERR '+e.message));let dlg=[];p.on('dialog',d=>{dlg.push(d.message());d.accept()});
 const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 await p.goto(U+'#admin');await p.waitForSelector('#em');await p.fill('#em','sys@x.com');await p.fill('#pw','syspass');await p.click('button[type=submit]');await p.waitForSelector('#initCloud');
 await p.click('#initCloud');await p.waitForSelector('.alert-success',{timeout:60000});
 // a customer with 2 buildings, 1 supervisor and 3 assets with photos
 await p.evaluate(async()=>{const demo=seedLists({});S.schools=demo.schools.slice(0,2);S.employees=demo.employees.slice(0,1);reindex();save('schools');save('employees');await Cloud.sync();
   const T=S.types.find(t=>t.code);for(let i=0;i<3;i++){const c=newCollection(S.employees[0].id,S.schools[i%2].id,null,{floor:'الأرضي',room_number:'1'});const k=uid();await IDB.put('photos',k,new Blob([new Uint8Array([255,216,255,i])],{type:'image/jpeg'}));
     Object.assign(c,{category_id:T.cat,type_id:T.id,quantity:1,asset_image:k,submitted_at:new Date().toISOString()});S.collections.push(c)}save('collections');await Cloud.sync()});
 Object.assign(M.sub,{customer:'Land Sterling',ends_at:new Date(Date.now()-864e5).toISOString(),grace_days:0,max_schools:50});
 ok(M.db.nv_collections.length===3&&Object.keys(M.files).length===3,'fixture: 3 assets and 3 photos in the cloud');
 await p.goto(U+'#admin/system');await p.waitForSelector('#projReset');ok(await p.$eval('#projReset',b=>b.previousElementSibling&&b.previousElementSibling.id==='subEnd'),'button next to «إنهاء الاشتراك الآن»');
 await p.click('#projReset');await p.waitForSelector('#resetDlg');const t=await p.textContent('#resetDlg');
 ok(/Land Sterling/.test(t)&&/2 مبنى و3 أصل/.test(t)&&/1 مشرف ميدان/.test(t),'dialog: customer and what will be deleted');
 ok(await p.$eval('#rsGo',b=>b.disabled),'delete disabled until the confirmation is typed');
 await p.fill('#rsTxt','حذف');ok(await p.$eval('#rsGo',b=>b.disabled),'«حذف» is not enough when the customer has a name');
 await p.click('#rsNo');ok(!(await p.$('#resetDlg')),'cancel closes without deleting');ok(M.db.nv_collections.length===3,'nothing deleted after cancel');
 await p.click('#projReset');await p.waitForSelector('#resetDlg');await p.fill('#rsTxt','Land Sterling');ok(!(await p.$eval('#rsGo',b=>b.disabled)),'the customer name enables the button');
 await p.click('#rsGo');await p.waitForSelector('.alert-success',{timeout:30000});
 ok(calls.length===1&&calls[0].p_confirm==='Land Sterling'&&calls[0].p_settings===true,'server reset called once with the name and «settings»');
 ok(M.db.nv_collections.length===0&&M.db.nv_schools.length===0&&M.db.nv_employees.length===0,'buildings, assets and supervisors deleted');
 ok(Object.keys(M.files).length===0,'the photos are removed from storage');
 const fl=await p.textContent('.alert-success');ok(/حذف الاشتراك وكل بياناته/.test(fl)&&/2 مبنى، 3 أصل/.test(fl)&&/3 صورة/.test(fl),'summary: '+fl.trim().slice(0,120));
 ok(await p.evaluate(async()=>S.collections.length===0&&S.schools.length===0&&(await IDB.keys('photos')).length===0),'the copies on this device are cleared');
 await p.waitForSelector('#projReset');await p.click('#projReset');await p.waitForSelector('#resetDlg');ok(/اكتب: حذف/.test(await p.textContent('#resetDlg')),'with no customer name the confirmation word is «حذف»');await p.click('#rsNo');
 ok(!errs.length,'no page errors '+errs.join(' | '));
 await br.close();
})().catch(e=>{console.error(e);process.exit(1)});
