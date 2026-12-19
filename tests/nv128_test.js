// NV128: a paid request → the platform owner approves it, creates the client and its database (client-manager mocked), the project and the buildings follow; the client page shows his space.
// The request / quotation / contract / invoice RPCs run on a REAL local PostgreSQL (database f128ui = template s122 + migrations 088–093,
// made fresh each run), visitors as the anon role, the platform owner as authenticated. Everything else uses the mock. Server on port 8766.
const {chromium}=(()=>{try{return require('playwright')}catch(e){return require('/opt/node-tools/node_modules/playwright')}})();
const {execFileSync}=require('child_process');const fs=require('fs');const B=__dirname,U='http://localhost:8766/index.html';const M=require('./mock-server.js')();
const SITE=fs.readFileSync(B+'/../src/parts/cloud.js','utf8').match(/const SOLVIX_CFG=(\{[^}]+\})/)[1];
const DB=process.env.NV128_DB||'f128ui',TPL=process.env.NV128_TPL||'s122',OWN='00000000-0000-0000-0000-0000000128b1';
const pg=(db,sql)=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',db,'-tAq','-v','ON_ERROR_STOP=1','-c',sql],{encoding:'utf8'}).trim();
const runF=f=>execFileSync('psql',['-h','/tmp/nvpg','-p','5544','-U','postgres','-d',DB,'-q','-v','ON_ERROR_STOP=1','-f',B+'/../migrations/'+f],{stdio:'ignore'});
pg('postgres',`drop database if exists ${DB}`);pg('postgres',`create database ${DB} template ${TPL}`);
for(const f of ['088_pricing.sql','089_protected_templates.sql','090_price_requests.sql','091_request_page.sql','092_request_quote_pay.sql','093_request_provision.sql','101_project_code.sql'])runF(f);
pg(DB,`insert into auth.users(id,email) values ('${OWN}','sys@x.com') on conflict do nothing; insert into nv_staff(user_id,email,name,role) values ('${OWN}','sys@x.com','مالك المنصة','sysadmin') on conflict do nothing; update nv_staff set platform=true where user_id='${OWN}'; update nv_billing set seller_ar='مزوّد Solvix',vat_no='300000000000003' where id=1;`);
const q=sql=>pg(DB,sql);const SIG={};
const lit=(v,t)=>v===null||v===undefined?'NULL':t==='jsonb'?`'${JSON.stringify(v).replace(/'/g,"''")}'::jsonb`:`'${String(v).replace(/'/g,"''")}'::${t}`;
const ANON=/^nv_(price_public|price_quote|request_new|request_view|request_page|request_update|request_upload|request_file_del|request_deal|request_save|request_quote|request_quote_get|request_order|request_unorder|contract_view|inv_view|request_space)$/;
const ALL=/^nv_(price_public|price_quote|request_new|request_view|request_page|request_update|request_upload|request_file_del|request_deal|request_save|request_quote|request_quote_get|request_order|request_unorder|contract_view|inv_view|requests_list|request_set|request_file_get|request_space|request_draft|request_approve|request_client_link|request_buildings|request_done|cproj_save|cproj_list)$/;
function pgRpc(fn,args){if(!SIG[fn]){const [n,t,r]=q(`select array_to_string(proargnames,','),array_to_string(proargtypes::regtype[],','),prorettype::regtype from pg_proc where proname='${fn}' limit 1`).split('|');SIG[fn]={n:n.split(','),t:t.split(','),r}}
  const s=SIG[fn],call=`public.${fn}(${Object.entries(args||{}).filter(([k])=>s.n.includes(k)).map(([k,v])=>`${k}=>${lit(v,s.t[s.n.indexOf(k)])}`).join(',')})`;
  const pre=ANON.test(fn)?'set role anon;':`set role authenticated; select set_config('request.jwt.claim.sub','${OWN}',false) is null;`;
  try{const out=q(`${pre} select to_jsonb(${call});`).split('\n').pop();return {data:JSON.parse(out),error:null}}
  catch(e){const m=String(e.stderr||e.message).match(/ERROR:\s+([^\n]*)/);return {data:null,error:{message:m?m[1]:String(e.message)}}}}
const calls=[];const handle=M.handle;
const CM=[];
M.handle=j=>{const s=JSON.parse(j);
  if(s.op==='rpc'&&ALL.test(s.fn)){calls.push(s.fn);return JSON.stringify(pgRpc(s.fn,s.args))}
  if(s.op==='fn'&&s.name==='client-manager'){const b=s.body||{};CM.push(b);
    if(b.action==='create'){const c=b.client,id='00000000-0000-0000-0000-'+String(Date.now()).slice(-12);
      q(`insert into nv_clients(id,name,contact_name,email,project_url,publishable_key,credential_cipher,portal_url,plan,status,max_assets) values ('${id}','${c.name.replace(/'/g,"''")}','${c.contact_name.replace(/'/g,"''")}','${c.email}','${c.project_url}','${c.publishable_key}','{}','${c.portal_url}','custom','active',${c.max_assets||'null'})`);
      if(b.request_id)q(`set role service_role; select nv_request_client_link_svc('${b.request_id}','${id}')`);
      return JSON.stringify({data:{ok:true,client_id:id,sent:true,password:'Pw-128-xyz',login_email:c.email,login_url:'https://x/#login'},error:null})}
    if(b.action==='project_push'){q(`update nv_client_projects set remote_id=gen_random_uuid(),sync_status='ok' where id='${b.project_id}'`);return JSON.stringify({data:{ok:true,remote_id:'rp-1'},error:null})}
    if(b.action==='schools_import')return JSON.stringify({data:{ok:true,added:b.rows.length,updated:0,errors:[]},error:null})}
  return handle(j)};
const R=JSON.parse(q(`set role anon; select nv_request_new('{"name":"خالد","company":"شركة خالد","email":"k128@x.com","phone":"0551234567","input":{"mode":"rent","assets":3000,"months":12,"users":4}}')`).split('\n').pop());
q(`select nv_request_upload('${R.token}','buildings',(select jsonb_build_object('meta',jsonb_build_object('id',d->>'id','ver',(d->>'ver')::int,'fp',d->>'fp','req','${R.code}'),'sheet',d->>'sheet',
  'headers',(select jsonb_agg(c->'h' order by n) from jsonb_array_elements(d->'cols') with ordinality x(c,n)),'rows','[["B1","مدرسة 1","1001","بريدة","","","كبير","نعم"],["B2","مدرسة 2","","عنيزة","","","وسط","لا"]]'::jsonb,'file','b.xlsx') from (select nv_xtpl_def('buildings') d) x))`);
const QT=JSON.parse(q(`set role anon; select nv_request_quote('${R.token}')`).split('\n').pop());
q(`set role anon; select nv_request_order('${R.token}','{"mode":"direct","quote_no":"${QT.no}","accept":true,"signer":{"name":"خالد علي"},"buyer":{"legal":"شركة خالد المحدودة","vat_no":"311111111111113"}}')`);
q(`select nv_inv_gateway_paid((select invoice_id from nv_requests where code='${R.code}'),'p128',(select total from nv_invoices where id=(select invoice_id from nv_requests where code='${R.code}')),'card')`);
(async()=>{
 const br=await chromium.launch();const errs=[];const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)process.exitCode=1};
 const ctx=await br.newContext({ignoreHTTPSErrors:true,viewport:{width:1366,height:950}});
 await ctx.route(/^https:\/\/(cdnjs|cdn\.jsdelivr|fonts)/,async r=>{if(/supabase-js/.test(r.request().url()))return r.abort();try{const res=await fetch(r.request().url());await r.fulfill({status:res.status,body:Buffer.from(await res.arrayBuffer()),headers:{'content-type':res.headers.get('content-type')||'application/octet-stream'}})}catch(e){r.abort()}});
 await ctx.exposeFunction('__mockCall',j=>M.handle(j));await ctx.addInitScript(`try{localStorage.setItem('solvix_cloud_cfg',JSON.stringify(${SITE}))}catch(e){}`);await ctx.addInitScript({path:B+'/mock-client.js'});
 const a=await ctx.newPage();a.on('pageerror',e=>errs.push('PAGEERR '+e.message));a.on('dialog',d=>d.accept());
 const open=async t=>{await a.goto(U+'#req/'+t);await a.reload();await a.waitForSelector('#rq127 h3',{timeout:20000});await a.waitForTimeout(600)};
 await open(R.token);
 ok((await a.getAttribute('[data-sp128]','data-sp128'))==='wait'&&!(await a.$('#q127Save')),'the client page after payment: «we are reviewing», no save card');
 await a.goto(U+'#login');await a.waitForSelector('#em');await a.fill('#em','sys@x.com');await a.fill('#pw','syspass');await a.click('button[type=submit]');await a.waitForSelector('.app-sidebar',{timeout:60000});
 await a.evaluate(()=>location.hash='#admin/requests');await a.waitForSelector('[data-pv128]',{timeout:20000});
 ok(/موافقة وتجهيز المساحة/.test(await a.textContent('[data-pv128]')),'a paid request shows «موافقة وتجهيز المساحة» to the platform owner');
 await a.click('[data-pv128]');await a.waitForSelector('#pv128ok',{timeout:15000});
 ok((await a.getAttribute('[data-kpi=pv128]','data-val'))==='1'&&(await a.textContent('#pv128b')).includes(R.owner_code),'step 1: approval, with the request and owner codes');
 await a.fill('#pv128n','موافق');await a.click('#pv128ok');await a.waitForSelector('#pv128go',{timeout:15000});
 ok(q(`select approve_note from nv_requests where code='${R.code}'`)==='موافق','the approval is recorded with its note');
 const val=k=>a.$eval(`#pv128b [data-pv=${k}]`,e=>e.value);
 ok((await val('name'))==='شركة خالد المحدودة'&&(await val('email'))==='k128@x.com'&&(await val('max_assets'))==='3000'&&(await val('max_schools'))==='2'&&(await val('max_staff'))==='4','step 2: the client draft from the request (legal name, e-mail, assets, buildings, users)');
 await a.click('#pv128go');ok(/أدخل عنوان مشروع العميل/.test(await a.textContent('#pv128l')),'the new database address and keys are required');
 await a.fill('[data-pv=project_url]','https://k128.supabase.co');await a.fill('[data-pv=publishable_key]','sb_publishable_k128k128k128k128k128k128k128');await a.fill('#pv128sk','sb_secret_k128k128k128k128k128k128k128');
 await a.click('#pv128go');await a.waitForSelector('#pv128pj',{timeout:20000});
 const cr=CM.find(x=>x.action==='create');
 ok(cr&&cr.request_id&&cr.service_key==='sb_secret_k128k128k128k128k128k128k128'&&cr.client.plan==='custom'&&cr.client.max_assets==='3000','client-manager «create» gets the client, the secret key and the request');
 ok(q(`select c.code=r.owner_code and r.status='won' from nv_requests r join nv_clients c on c.id=r.client_id where r.code='${R.code}'`)==='t','the client is linked and keeps the owner code');
 await a.waitForTimeout(400);ok(!!(await a.$('#pw103')),'the login password is shown once to the owner');
 await a.evaluate(()=>{const m=document.querySelector('#pw103');m&&m.remove();document.querySelectorAll('.modal-backdrop').forEach((x,i,l)=>{if(i<l.length-1)x.remove()})});
 ok(await a.$eval('#pv128pc',e=>e.readOnly),'step 3: the project code is given by the server (NV147)');
 await a.click('#pv128pj');await a.waitForSelector('[data-pv128done]',{timeout:20000});
 const si=CM.filter(x=>x.action==='schools_import');
 ok(si.length===1&&si[0].rows.length===2&&si[0].rows[0].ident==='B1'&&si[0].project_id==='rp-1','the buildings of the file go to the client database, in the new project');
 ok(q(`select p.kind='baseline' and p.code like (select code from nv_clients where id=r.client_id)||'-P%' and r.provisioned_at is not null from nv_requests r join nv_client_projects p on p.id=r.cproj_id where r.code='${R.code}'`)==='t','the project is registered and the preparation recorded');
 ok((await a.getAttribute('[data-kpi=pv128]','data-val'))==='4','the dialog ends on «تم»');
 await open(R.token);
 ok((await a.getAttribute('[data-sp128]','data-sp128'))==='ready'&&/k\*\*\*@x\.com/.test(await a.textContent('[data-sp128]'))&&/\?project=.+#login$/.test(await a.getAttribute('[data-sp128l]','href')),'the client page: «مساحتك جاهزة» with the link to his space (e-mail masked)');
 ok(errs.length===0,'no page errors'+(errs.length?': '+errs.join(' | '):''));
 await br.close();pg('postgres',`drop database if exists ${DB}`)})().catch(e=>{console.error(e);process.exit(1)});
