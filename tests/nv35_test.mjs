// node tests/nv35_test.mjs (Node 24+). No network or live Supabase is used.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {fileURLToPath} from 'node:url';
import * as H from '../supabase/functions/client-manager/shared.js';
let passed=0;const test=async(name,fn)=>{await fn();passed++;console.log('PASS '+name)};
const db={nv_clients:[],nv_audit:[],nv_contracts:[],nv_trial_pool:[],nv_trial_challenge:[]},backends=new Map(),mail=[],env={SUPABASE_URL:'https://provider.supabase.co',SUPABASE_ANON_KEY:'sb_publishable_provider',SUPABASE_SERVICE_ROLE_KEY:'sb_secret_provider',CLIENTS_ENCRYPTION_KEY:Buffer.alloc(32,7).toString('base64'),RESEND_API_KEY:'test-only',MAIL_FROM:'test@test.invalid',CRON_SECRET:'test-cron'};
let failMail=false,handler;
const clone=x=>structuredClone(x);
function query(tables,table){let action='select',payload,filters=[],limit=Infinity;const q={
 select(){return q},insert(p){action='insert';payload=p;return q},update(p){action='update';payload=p;return q},upsert(p){action='upsert';payload=p;return q},
 eq(k,v){filters.push(r=>r[k]===v);return q},neq(k,v){filters.push(r=>r[k]!==v);return q},or(s){if(s.includes('last_reminder_check')){const cutoff=s.split('last_reminder_check.lt.')[1];filters.push(r=>!r.last_reminder_check||r.last_reminder_check<cutoff)}return q},
 order(){return q},limit(n){limit=n;return q},then(ok,bad){try{
  const rows=tables[table]??(tables[table]=[]);let selected=rows.filter(r=>filters.every(fn=>fn(r))).slice(0,limit);
  if(action==='insert'){for(const p of Array.isArray(payload)?payload:[payload]){if(table==='nv_clients'&&rows.some(r=>r.project_url===p.project_url))return Promise.resolve({error:{message:'duplicate project_url'}}).then(ok,bad);const n={status:'provisioning',mail_status:'pending',remote_user_id:null,cc:[],created_at:new Date().toISOString(),...(table==='nv_projects'||table==='nv_client_projects'?{id:'id-'+(rows.length+1)+'-'+table.length}:{}),...clone(p)};if(table==='nv_projects'&&n.kind&&tables.__lockKind){}rows.push(n)}selected=table==='nv_projects'?clone(rows.slice(-1)):[]}
  if(action==='update'&&tables.__old059&&table==='nv_subscription'&&('max_client' in payload||'signoff' in payload))return Promise.resolve({error:{message:"Could not find the 'max_client' column of 'nv_subscription' in the schema cache"}}).then(ok,bad);
  if(action==='update'&&tables.__old&&table==='nv_subscription'&&('modules' in payload||'max_projects' in payload))return Promise.resolve({error:{message:"Could not find the 'max_projects' column of 'nv_subscription' in the schema cache"}}).then(ok,bad);
  if(action==='update')for(const row of selected)Object.assign(row,clone(payload));
  if(action==='upsert'){const found=rows.find(r=>r.user_id===payload.user_id);if(found)Object.assign(found,payload);else rows.push(clone(payload));selected=[]}
  return Promise.resolve({data:clone(selected),error:null}).then(ok,bad);
 }catch(e){return Promise.reject(e).then(ok,bad)}}};return q}
function backend(url){if(!backends.has(url)){const tables={nv_staff:[],nv_subscription:[{id:1}],nv_employees:[],nv_collections:[],nv_settings:[{id:1,data:{}}]},users=new Map();let due=null,claimed=false,marked=false;
 backends.set(url,{tables,users,setDue:v=>{due=v;claimed=false;marked=false},client:{from:t=>query(tables,t),rpc:async(fn,a)=>{
  if(fn==='nv_public_settings')return {data:{schema_version:38}};
  if(fn==='nv_usage_snapshot')return tables.__old?{error:{message:'Could not find the function public.nv_usage_snapshot'}}:{data:{schema:'057',schools:7,assets:120,sub:clone(tables.nv_subscription[0])}};
  if(fn==='nv_sub_reminder_due')return {data:marked?null:clone(due)};
  if(fn==='nv_sub_reminder_claim'){const result=!claimed;claimed=true;return {data:result}}
  if(fn==='nv_sub_reminder_mark'){marked=true;return {data:null}}
  if(fn==='nv_delete_user'){const u=users.get(a.p_user);if(!u)return {error:{message:'user not found'}};users.delete(a.p_user);tables.nv_staff=tables.nv_staff.filter(r=>r.user_id!==a.p_user);for(const e of tables.nv_employees)if(e.user_id===a.p_user){e.archived=true;e.user_id=null}return {data:{ok:true}}}
  throw Error('Unexpected remote RPC '+fn)
 },auth:{admin:{listUsers:async()=>({data:{users:[...users.values()].map(({password,...u})=>clone(u))}}),
  createUser:async input=>{if([...users.values()].some(u=>u.email===input.email))return {error:{message:'email already exists'}};const u={id:crypto.randomUUID(),...clone(input)};users.set(u.id,u);return {data:{user:clone(u)}}},
  updateUserById:async(id,p)=>{const u=users.get(id);if(!u)return {error:{message:'user not found'}};Object.assign(u,clone(p));return {data:{user:clone(u)}}}}}}})}return backends.get(url)}
globalThis.__mockCreateClient=(url,key,options)=>{
 if(url===env.SUPABASE_URL&&key===env.SUPABASE_SERVICE_ROLE_KEY)return {from:t=>query(db,t),rpc:async(fn,a)=>{if(fn==='nv_trial_pool_metrics')return {data:{ready:db.nv_trial_pool.filter(p=>!p.claimed_at).length,claimed:db.nv_trial_pool.filter(p=>p.claimed_at).length,upgraded:db.nv_audit.filter(x=>x.operation==='TRIAL_UPGRADED').length}};if(fn==='nv_trial_issue'){if(!db.nv_trial_pool.some(p=>!p.claimed_at))return {data:'unavailable'};db.nv_trial_challenge.push({id:a.p_id,email:a.p_email,name:a.p_name,company:a.p_company,hash:a.p_hash,tries:0});return {data:'sent'}};if(fn==='nv_trial_claim'){const c=db.nv_trial_challenge.find(x=>x.id===a.p_id);if(!c||c.used_at||c.tries++>=5||c.hash!==a.p_hash)return {data:{state:'invalid'}};if(db.nv_clients.some(x=>x.email===c.email))return {data:{state:'existing'}};const pool=db.nv_trial_pool.find(p=>!p.claimed_at);if(!pool)return {data:{state:'unavailable'}};pool.claimed_at=new Date().toISOString();c.used_at=pool.claimed_at;db.nv_clients.push({...clone(pool),name:c.company,contact_name:c.name,email:c.email,cc:[],plan:'trial',grace_days:0,stage:'work',status:'provisioning',max_projects:1});return {data:{state:'claimed',id:pool.id}}};if(fn==='nv_trial_upgrade_snapshot'){const r=db.nv_requests.find(x=>x.id===a.p_request&&x.client_id===a.p_client&&x.testPaid===true),c=db.nv_clients.find(x=>x.id===a.p_client);return r&&c?.plan==='trial'?{data:{request_id:r.id,invoice_id:'test-inv',input:{users:3,assets:200,modules:[],host:'cloud'},dates:{starts_at:'2026-12-19',ends_at:'2027-01-19'}}}:{error:{message:'trial upgrade not eligible'}}};if(fn==='nv_contract_get')return {data:clone(db.nv_contracts.find(x=>x.id===a.p_id)||null)};if(fn==='nv_contract_activated'){const x=db.nv_contracts.find(x=>x.id===a.p_id);if(x){x.activate_error=a.p_error;if(!a.p_error)x.activated_at=new Date().toISOString()}return {data:null}}if(fn==='nv_request_client_link_svc'){const q=(db.nv_requests||[]).find(x=>x.id===a.p_request);if(!q||!q.approved_at)return {error:{message:'request not approved'}};q.client_id=a.p_client;q.linked_at=new Date().toISOString();q.status='won';const c=db.nv_clients.find(x=>x.id===a.p_client);if(c)c.code=q.owner_code;return {data:{ok:true}}}assert.equal(fn,'nv_client_lock');const row=db.nv_clients.find(r=>r.id===a.p_id);if(!row||row.lock_token)return {data:null};row.lock_token=a.p_token;row.busy_until=new Date(Date.now()+600000).toISOString();return {data:clone(row)}}};
 if(url===env.SUPABASE_URL){const au=options?.global?.headers.Authorization,sys=au==='Bearer admin'||au==='Bearer admin2';return {auth:{getUser:async()=>({data:{user:{id:sys?'provider-admin':/team/.test(au||'')?'team-member':'ordinary-owner'}}})},rpc:async()=>({data:au==='Bearer team-view'?{sys:false,plat:{pages:{clients:'view'},clients:null}}:au==='Bearer team-edit'?{sys:false,plat:{pages:{clients:'edit'},clients:globalThis.__team84||null}}:{sys,platform:au==='Bearer admin'}})}}
 return backend(url).client;
};
globalThis.Deno={env:{get:k=>env[k]},serve:fn=>{handler=fn}};
const realFetch=globalThis.fetch;globalThis.fetch=async(url,options)=>{assert.equal(url,'https://api.resend.com/emails');if(failMail)return new Response(JSON.stringify({message:'simulated send failure'}),{status:503});mail.push(JSON.parse(options.body));return new Response(JSON.stringify({id:'mail-'+mail.length}),{status:200})};
const source=fs.readFileSync(new URL('../supabase/functions/client-manager/handler.js',import.meta.url),'utf8')
 .replace("import {createClient} from 'jsr:@supabase/supabase-js@2';",'const createClient=globalThis.__mockCreateClient;')
 .replace("from './shared.js'",`from '${new URL('../supabase/functions/client-manager/shared.js',import.meta.url).href}'`);
await import('data:text/javascript;base64,'+Buffer.from(source).toString('base64'));
async function call(action,payload={},auth='admin'){const res=await handler(new Request('https://example.invalid/client-manager',{method:'POST',headers:auth==='cron'?{'x-cron-secret':'test-cron'}:{Authorization:'Bearer '+auth},body:JSON.stringify({action,...payload})}));return {status:res.status,...await res.json()}}
const make=(n='a')=>({name:'عميل '+n,contact_name:'مسؤول '+n,email:`owner-${n}@test.invalid`,cc:'copy@test.invalid',portal_url:'https://portal.example/index.html',project_url:`https://tenant-${n}.supabase.co`,publishable_key:'sb_publishable_123456789012345678901234567890',plan:'yearly',starts_at:'2026-10-01T00:00:00Z',ends_at:'2027-10-01T00:00:00Z',grace_days:7,max_staff:3,max_field:10,max_schools:20,max_assets:10000});
try{
 await test('CC validation and deduplication',()=>{assert.deepEqual(H.ccList('A@x.test, a@x.test; owner@x.test','owner@x.test'),['a@x.test']);assert.throws(()=>H.ccList('bad address'))});
 await test('reject SSRF endpoints and public/secret key confusion',()=>{for(const url of ['http://tenant.supabase.co','https://127.0.0.1','https://supabase.co.evil.test','https://tenant.supabase.co/path'])assert.throws(()=>H.projectUrl(url));assert.ok(!H.isPublicKey('sb_secret_hello'));assert.ok(!H.isServiceKey('sb_publishable_hello'))});
 await test('credential encryption is authenticated and tenant bound',async()=>{const cipher=await H.encryptCredential('private-key',env.CLIENTS_ENCRYPTION_KEY,'client-a');assert.equal(await H.decryptCredential(cipher,env.CLIENTS_ENCRYPTION_KEY,'client-a'),'private-key');assert.ok(!JSON.stringify(cipher).includes('private-key'));await assert.rejects(()=>H.decryptCredential(cipher,env.CLIENTS_ENCRYPTION_KEY,'client-b'))});
 await test('ordinary client owner cannot administer provider',async()=>{assert.equal((await call('create',{client:make()},'owner')).status,403)});
 let first,second;
 await test('create isolated client and send credentials plus separate CC summary',async()=>{const r=await call('create',{client:make(),service_key:'sb_secret_123456789012345678901234567890'});assert.equal(r.ok,true);assert.equal(r.sent,true);first=r.client_id;const c=db.nv_clients.find(c=>c.id===first),remote=backend(c.project_url);assert.equal(remote.users.size,1);assert.equal(remote.tables.nv_subscription[0].max_schools,20);assert.equal(remote.tables.nv_staff[0].role,'owner');assert.equal(mail.length,2);assert.ok(!mail[0].cc);assert.deepEqual(mail[1].cc,['copy@test.invalid']);const pw=[...remote.users.values()][0].password;assert.ok(mail[0].html.includes(pw));assert.ok(!mail[1].html.includes(pw));assert.ok(!JSON.stringify(c).includes(pw));assert.ok(!JSON.stringify(c).includes('sb_secret_123456789012345678901234567890'));assert.ok(mail[0].html.includes('عدد')||mail[0].html.includes('المستخدمين'));});
 await test('second client gets an independent backend',async()=>{const r=await call('create',{client:make('b'),service_key:'sb_secret_999999999999999999999999999999'});assert.equal(r.ok,true);second=r.client_id;assert.equal(backend('https://tenant-a.supabase.co').users.size,1);assert.equal(backend('https://tenant-b.supabase.co').users.size,1);assert.notEqual(db.nv_clients[0].remote_user_id,db.nv_clients[1].remote_user_id)});
 await test('reject reusing a backend or provider project',async()=>{assert.equal((await call('create',{client:make(),service_key:'sb_secret_123456789012345678901234567890'})).ok,false);const c=make('x');c.project_url=env.SUPABASE_URL;assert.equal((await call('create',{client:c,service_key:'sb_secret_123456789012345678901234567890'})).ok,false)});
 await test('update one subscription without affecting another client',async()=>{const changed={...make(),max_schools:55,cc:'newcopy@test.invalid'};assert.equal((await call('save',{client_id:first,client:changed})).ok,true);assert.equal(backend('https://tenant-a.supabase.co').tables.nv_subscription[0].max_schools,55);assert.equal(backend('https://tenant-b.supabase.co').tables.nv_subscription[0].max_schools,20)});
 await test('NV75: parts and project limit reach the client database, usage is stored on the provider list',async()=>{const changed={...make(),max_projects:3,modules:{ai:false,recon:true,zzz:true}};assert.equal((await call('save',{client_id:first,client:changed})).ok,true);const sub=backend('https://tenant-a.supabase.co').tables.nv_subscription[0];assert.equal(sub.max_projects,3);assert.deepEqual(sub.modules,{ai:false,recon:true});const row=db.nv_clients.find(r=>r.id===first);assert.deepEqual(row.modules,{ai:false,recon:true});assert.equal(row.usage.schema,'057');assert.equal(row.usage_error,null)});
 await test('NV75: usage action refreshes every active client and records an old client database without failing',async()=>{backend('https://tenant-b.supabase.co').tables.__old=true;const r=await call('usage');assert.equal(r.ok,true);assert.ok(r.checked>=2);const b=db.nv_clients.find(x=>x.project_url==='https://tenant-b.supabase.co');assert.match(b.usage_error,/057_modules_usage/);const s=await call('save',{client_id:b.id,client:{...make('b'),max_projects:2,modules:{ai:true}}});assert.equal(s.ok,true);assert.match(s.warning,/056_projects/);assert.equal(backend('https://tenant-b.supabase.co').tables.nv_subscription[0].max_schools,20);delete backend('https://tenant-b.supabase.co').tables.__old});
 await test('NV75: the cron secret may refresh usage but not change clients',async()=>{assert.equal((await call('usage',{},'cron')).ok,true);assert.equal((await call('save',{client_id:first,client:make()},'cron')).status,403)});
 await test('NV75: invalid parts are refused',async()=>{assert.throws(()=>H.clientInput({...make(),modules:['ai']}),/أجزاء المنصة/);assert.equal(H.clientInput({...make(),modules:''}).modules,null)});
 await test('NV76: a client created «awaiting the contract» gets no account until the contract is accepted',async()=>{const r=await call('create',{client:make('k'),service_key:'sb_secret_123456789012345678901234567890',defer:true});assert.equal(r.ok,true);assert.equal(r.deferred,true);const k=db.nv_clients.find(x=>x.id===r.client_id);assert.equal(k.status,'contract');assert.equal(backend('https://tenant-k.supabase.co').users.size,0);
  const p=await call('provision',{client_id:k.id});assert.equal(p.ok,false);assert.match(p.error,/بانتظار قبول العقد/)});
 await test('NV76: an accepted contract applies its terms and sets up the account (cron secret from solvix-contract)',async()=>{const k=db.nv_clients.find(x=>x.project_url==='https://tenant-k.supabase.co');const mailsBefore=mail.length;
  db.nv_contracts.push({id:'c-1',no:'CT-2027-0001',client_id:k.id,status:'sent',terms:{plan:'yearly',starts_at:'2027-01-01',ends_at:'2027-12-31',grace_days:10,max_schools:300,max_projects:4,modules:{ai:true}}});
  let r=await call('contract_activate',{contract_id:'c-1'},'cron');assert.equal(r.ok,false);assert.match(r.error,/not accepted/);
  db.nv_contracts[0].status='accepted';r=await call('contract_activate',{contract_id:'c-1'},'cron');assert.equal(r.ok,true);assert.equal(r.activated,true);
  const row=db.nv_clients.find(x=>x.id===k.id);assert.equal(row.status,'active');assert.equal(row.max_schools,300);assert.equal(row.contract_id,'c-1');assert.equal(row.ends_at,'2027-12-31T20:59:59.000Z');
  const sub=backend('https://tenant-k.supabase.co').tables.nv_subscription[0];assert.equal(sub.max_projects,4);assert.deepEqual(sub.modules,{ai:true});assert.equal(backend('https://tenant-k.supabase.co').users.size,1);assert.ok(mail.length>mailsBefore);assert.ok(db.nv_contracts[0].activated_at)});
 await test('NV76: a renewal contract on an existing client updates its subscription only',async()=>{const id=first;const users=backend('https://tenant-a.supabase.co').users.size;db.nv_contracts.push({id:'c-2',no:'CT-2027-0002',client_id:id,status:'accepted',terms:{plan:'half',ends_at:'2028-06-30',max_schools:999}});
  const r=await call('contract_activate',{contract_id:'c-2'});assert.equal(r.ok,true);assert.equal(backend('https://tenant-a.supabase.co').tables.nv_subscription[0].max_schools,999);assert.equal(backend('https://tenant-a.supabase.co').users.size,users)});
 await test('NV84: a platform team member with «view» reads usage but changes nothing; with «edit» only his clients',async()=>{
  assert.equal((await call('usage',{},'team-view')).ok,true);
  const r=await call('save',{client_id:first,client:{name:'x'}},'team-view');assert.equal(r.status,403);assert.match(r.error,/view only/);
  globalThis.__team84=['00000000-0000-0000-0000-000000000000'];
  const r2=await call('save',{client_id:first,client:{name:'x'}},'team-edit');assert.equal(r2.status,403);assert.match(r2.error,/client not allowed/);
  assert.equal((await call('create',{client:make('t84')},'team-edit')).status,403);
  assert.equal((await call('reminders',{},'team-edit')).status,403);globalThis.__team84=null});
 await test('NV77: an Admin without the platform permission cannot manage companies',async()=>{const r=await call('create',{client:make('z')},'admin2');assert.equal(r.status,403);assert.match(r.error,/platform owner/);assert.equal((await call('usage',{},'admin2')).status,403)});
 await test('NV77: the contract sets the client accounts and the delivery sign-off in the client database',async()=>{const id=first;db.nv_contracts.push({id:'c-3',no:'CT-2027-0003',client_id:id,status:'accepted',terms:{plan:'yearly',ends_at:'2028-12-31',portal_users:3,signoff:true}});
  const r=await call('contract_activate',{contract_id:'c-3'});assert.equal(r.ok,true);const sub=backend('https://tenant-a.supabase.co').tables.nv_subscription[0];assert.equal(sub.max_client,3);assert.equal(sub.signoff,true);
  const row=db.nv_clients.find(x=>x.id===id);assert.equal(row.max_client,3);assert.equal(row.signoff,true)});
 await test('NV77: a client database before 059 still saves the rest, with a warning',async()=>{const b=backend('https://tenant-a.supabase.co');b.tables.__old059=true;const r=await call('save',{client_id:first,client:{...make(),max_schools:77,max_client:2,signoff:true}});
  assert.equal(r.ok,true);assert.match(r.warning||'',/059/);assert.equal(b.tables.nv_subscription[0].max_schools,77);delete b.tables.__old059});
 await test('NV77: client accounts and sign-off are read from the form',()=>{const x=H.clientInput({...make(),max_client:'4',signoff:true});assert.equal(x.max_client,4);assert.equal(x.signoff,true);assert.equal(H.clientInput(make()).signoff,false)});
 await test('NV76: an ordinary account cannot activate a contract',async()=>{assert.equal((await call('contract_activate',{contract_id:'c-2'},'owner')).status,403)});
 await test('service credential rotation preserves encrypted storage',async()=>{const key='sb_secret_rotated123456789012345678901234567890';assert.equal((await call('save',{client_id:second,client:make('b'),service_key:key})).ok,true);const c=db.nv_clients.find(x=>x.id===second);assert.equal(await H.decryptCredential(c.credential_cipher,env.CLIENTS_ENCRYPTION_KEY,c.id),key);assert.ok(!JSON.stringify(c).includes(key))});
 await test('an operation cannot release another request lock',async()=>{const c=db.nv_clients.find(x=>x.id===second);c.lock_token='existing-operation';assert.equal((await call('users',{client_id:second})).ok,false);assert.equal(c.lock_token,'existing-operation');c.lock_token=null;c.busy_until=null});
 await test('deleting through one client never targets another project',async()=>{const c=db.nv_clients.find(x=>x.id===second);assert.equal((await call('delete_user',{client_id:first,user_id:c.remote_user_id})).ok,false);assert.ok(backend(c.project_url).users.has(c.remote_user_id))});
 await test('mail failure preserves created account and can retry delivery',async()=>{failMail=true;const r=await call('create',{client:make('c'),service_key:'sb_secret_888888888888888888888888888888'});assert.equal(r.ok,true);assert.equal(r.sent,false);const c=db.nv_clients.find(x=>x.id===r.client_id),old=backend(c.project_url).users.get(c.remote_user_id).password;assert.equal(c.status,'active');failMail=false;const retry=await call('resend',{client_id:c.id});assert.equal(retry.sent,true);assert.notEqual(backend(c.project_url).users.get(c.remote_user_id).password,old);assert.equal(backend(c.project_url).users.size,1)});
 await test('list and delete any remote account including sysadmin',async()=>{const c=db.nv_clients.find(x=>x.id===first),b=backend(c.project_url),id=crypto.randomUUID();b.users.set(id,{id,email:'sys@test.invalid',user_metadata:{full_name:'System'}});b.tables.nv_staff.push({user_id:id,role:'sysadmin'});b.tables.nv_collections.push({id:'asset-1',employee_id:'history'});const users=await call('users',{client_id:first});assert.ok(users.users.some(u=>u.id===id));assert.equal((await call('delete_user',{client_id:first,user_id:id})).ok,true);assert.ok(!b.users.has(id));assert.equal(b.tables.nv_collections.length,1)});
 await test('deleting client owner permits explicit account restoration',async()=>{const c=db.nv_clients.find(x=>x.id===first),old=c.remote_user_id;assert.equal((await call('delete_user',{client_id:first,user_id:old})).ok,true);assert.equal(c.remote_user_id,null);assert.equal((await call('provision',{client_id:first})).ok,true);assert.ok(c.remote_user_id);assert.notEqual(c.remote_user_id,old)});
 await test('scheduled reminders include CC and are not repeated after marking',async()=>{const c=db.nv_clients.find(x=>x.id===second);backend(c.project_url).setDue({stage:7,days:5,ends_at:c.ends_at,grace_days:7,to:[c.email],cc:['extra@test.invalid']});const before=mail.length,r=await call('reminders',{},'cron');assert.ok(r.results.some(x=>x.id===c.id&&x.sent));assert.equal(mail.length,before+1);assert.ok(mail.at(-1).cc.includes('extra@test.invalid'));for(const row of db.nv_clients)row.last_reminder_check=null;await call('reminders',{},'cron');assert.equal(mail.length,before+1)});
 await test('cron secret cannot create or delete clients',async()=>{assert.equal((await call('delete_user',{client_id:first,user_id:'x'},'cron')).status,403)});
 await test('public portal link contains only the public project configuration',()=>{const c=db.nv_clients.find(x=>x.id===first),url=new URL(H.clientLink(c)),config=JSON.parse(atob(url.searchParams.get('project')));assert.equal(config.url,c.project_url);assert.ok(H.isPublicKey(config.key));assert.ok(!H.clientLink(c).includes('credential_cipher'))});
 await test('NV135: 7 days exactly from provisioning, zero grace; owner can extend, delegate cannot',async()=>{
  const trial={...make('trial135'),plan:'trial',starts_at:'2020-01-01',ends_at:'2029-01-01',grace_days:30};
  const start=Date.now(),r=await call('create',{client:trial,service_key:'sb_secret_trial_135'});
  assert.equal(r.ok,true,JSON.stringify(r));const c=db.nv_clients.find(x=>x.id===r.client_id),sub=backend(trial.project_url).tables.nv_subscription[0];
  assert.ok(Date.parse(c.starts_at)>=start);assert.equal(Date.parse(c.ends_at)-Date.parse(c.starts_at),7*864e5);assert.equal(c.grace_days,0);
  assert.equal(sub.ends_at,c.ends_at);assert.equal(sub.grace_days,0);
  const prev=c.ends_at,st=c.starts_at;
  assert.equal((await call('trial_extend',{client_id:c.id,days:7},'team-edit')).status,403);
  assert.equal((await call('trial_extend',{client_id:c.id,days:7},'ordinary')).status,403);
  assert.equal((await call('trial_extend',{client_id:c.id,days:7},'cron')).status,403);
  assert.equal((await call('trial_extend',{client_id:c.id,days:0})).ok,false);
  assert.equal(c.ends_at,prev);
  const ext=await call('trial_extend',{client_id:c.id,days:3});assert.equal(ext.ok,true,JSON.stringify(ext));
  assert.equal(Date.parse(c.ends_at)-Date.parse(prev),3*864e5);assert.equal(sub.ends_at,c.ends_at);assert.equal(c.starts_at,st);
  assert.ok(db.nv_audit.some(a=>a.operation==='TRIAL_EXTENDED'&&a.row_id===c.id));
  sub.plan='yearly';assert.equal((await call('trial_extend',{client_id:c.id,days:7})).ok,false);assert.equal(sub.plan,'yearly');sub.plan='trial';
  const after=c.ends_at;assert.equal((await call('provision',{client_id:c.id})).ok,true);assert.equal(c.ends_at,after);
  assert.equal((await call('save',{client_id:c.id,client:trial})).ok,true);assert.equal(c.ends_at,after);assert.equal(c.grace_days,0);
  assert.equal((await call('trial_extend',{client_id:first,days:7})).ok,false);
  const expired={...c,ends_at:'2020-02-01T00:00:00Z'};assert.equal(H.trialExtension(expired,7,Date.parse('2026-12-19T00:00:00Z')).ends_at,'2026-12-26T00:00:00.000Z');
  assert.equal((await call('create',{client:{...trial,project_url:'https://tenant-othertrial.supabase.co'},service_key:'sb_secret_135'},'team-edit')).status,403);
 });
 await test('subscription template escapes supplied names',()=>{const c={...make(),name:'<img src=x onerror=alert(1)>'};assert.ok(!H.welcomeHtml(c,'Temp!123').includes('<img'));assert.ok(H.welcomeHtml(c).includes('13'));assert.ok(H.welcomeHtml(c).includes('20'))});
 await test('all generated executable scripts parse and NV35 controls exist',()=>{const html=fs.readFileSync(new URL('../index.html',import.meta.url),'utf8');for(const m of html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi))if(!/application\/json|\bsrc=/.test(m[1]))new vm.Script(m[2]);for(const text of ['nv-clients','data-user-delete','data-system-delete','data-client-resend','رقم المبنى'])assert.ok(html.includes(text));assert.ok(!/مدرسة|مدارس|مدرسه|الرقم الوزاري/.test(html.replace(/<script id="(?:nv-nv58|nv134)">[\s\S]*?<\/script>/g,'')))/* the public front page lists schools as a sector it serves */});
 await test('browser project links override defaults and isolate Auth storage',async()=>{
  const script=fs.readFileSync(new URL('../src/parts/cloud.js',import.meta.url),'utf8').replace(/<\/?script[^>]*>/g,'');const storageKeys=[];
  for(const name of ['a','b']){const c=make(name),store=new Map();store.set('solvix_cloud_cfg',JSON.stringify({url:'https://wrong.supabase.co',key:c.publishable_key}));
   const sandbox={URL,URLSearchParams,atob,btoa,escape,unescape,location:{search:new URL(H.clientLink(c)).search,hash:''},localStorage:{getItem:k=>store.get(k),setItem:(k,v)=>store.set(k,v)},window:{addEventListener(){},supabase:{createClient:(url,key,options)=>{assert.equal(url,c.project_url);storageKeys.push(options.auth.storageKey);return {}}}}};vm.createContext(sandbox);vm.runInContext(script,sandbox);const cloud=sandbox.window.Cloud;
   assert.equal(cloud.cfg().url,c.project_url);store.set('solvix_cloud_cfg','null');assert.equal(cloud.cfg().url,c.project_url);await cloud.sb();assert.equal(cloud.scope(),new URL(c.project_url).hostname);
  }assert.notEqual(storageKeys[0],storageKeys[1]);
 });
 await test('legacy spreadsheet headings still import as building data',async()=>{
  const source=fs.readFileSync(new URL('../src/parts/core.js',import.meta.url),'utf8').split('\n').find(x=>x.startsWith('async function readXlsx('));const sandbox={needXLSX:async()=>{},XLSX:{read:()=>({Sheets:{first:{}},SheetNames:['first']}),utils:{sheet_to_json:()=>[{'MOE Number':'100','اسم المدرسة':'موقع تجريبي','school_identifier':'B-1'}]}}};vm.createContext(sandbox);vm.runInContext(source,sandbox);
  const [r]=await sandbox.readXlsx({arrayBuffer:async()=>new ArrayBuffer(0)});assert.equal(r['Building Number'],'100');assert.equal(r['اسم المبنى'],'موقع تجريبي');assert.equal(r.building_identifier,'B-1');
 });
 // ---- NV78: onboarding wizard actions on the client database ----
 await test('NV78: onboarding check reads the setup level and counts of the client database',async()=>{const r=await call('onboard_check',{client_id:first});assert.equal(r.ok,true);assert.equal(r.schema,38);assert.equal(r.level,'057');assert.deepEqual(r.projects,[]);assert.equal(r.schools,0)});
 await test('NV78: the platform owner creates the first project; a duplicate code and the project limit are refused',async()=>{const be=backend('https://tenant-a.supabase.co');be.tables.nv_subscription[0].max_projects=1;
  const r=await call('project_create',{client_id:first,project:{code:'P1',name:'المشروع الأول',starts_on:'2027-01-01'}});assert.equal(r.ok,true);assert.equal(be.tables.nv_projects.length,1);assert.equal(be.tables.nv_projects[0].client,'عميل a');
  assert.match((await call('project_create',{client_id:first,project:{code:'p1',name:'آخر'}})).error,/مستخدم/);
  assert.match((await call('project_create',{client_id:first,project:{code:'P2',name:'ثانٍ'}})).error,/حد المشاريع/);
  assert.equal((await call('project_create',{client_id:first,project:{code:'P3',name:'x'}},'admin2')).status,403);
  be.tables.nv_projects[0].id='proj-1'});
 await test('NV78: buildings import adds new ones to the project, reports bad rows and fills only non-empty fields of existing ones',async()=>{const be=backend('https://tenant-a.supabase.co');be.tables.nv_subscription[0].max_schools=null;
  const r=await call('schools_import',{client_id:first,project_id:'proj-1',rows:[{row:2,ident:'B-1',name:'مدرسة 1',city:'بريدة',lat:'26.3',lng:'43.9'},{row:3,ident:'',name:'بلا رقم'},{row:4,ident:'b-1',name:'مكرر'},{row:5,ident:'B-2'},{row:6,ident:'B-3',name:'مدرسة 3',lat:'999'}]});
  assert.equal(r.ok,true);assert.equal(r.added,2);assert.equal(r.errors.length,3);assert.equal(be.tables.nv_schools.length,2);
  const b1=be.tables.nv_schools.find(x=>x.ident==='B-1');assert.equal(b1.project_id,'proj-1');assert.equal(b1.lat,26.3);assert.match(b1.id,/^w[0-9a-f]{12}$/);assert.equal(be.tables.nv_schools.find(x=>x.ident==='B-3').lat,null);
  const u=await call('schools_import',{client_id:first,rows:[{ident:'B-1',name:'',district:'الريان'}]});assert.equal(u.updated,1);assert.equal(b1.name,'مدرسة 1');assert.equal(b1.district,'الريان')});
 await test('NV78: a buildings file over the subscription limit is refused whole',async()=>{const be=backend('https://tenant-a.supabase.co');be.tables.nv_subscription[0].max_schools=3;
  const r=await call('schools_import',{client_id:first,rows:[{ident:'B-8',name:'8'},{ident:'B-9',name:'9'}]});assert.equal(r.ok,false);assert.match(r.error,/حد المباني/);assert.equal(be.tables.nv_schools.length,2)});
 await test('NV78: only a buildings chunk may be large',async()=>{const big='x'.repeat(30000);assert.equal((await call('onboard_check',{client_id:first,pad:big})).status,413);
  const be=backend('https://tenant-a.supabase.co');be.tables.nv_subscription[0].max_schools=null;const rows=Array.from({length:400},(_,i)=>({ident:'Z-'+i,name:'مبنى '+i,description:'و'.repeat(40)}));
  const r=await call('schools_import',{client_id:first,rows});assert.equal(r.ok,true);assert.equal(r.added,400);assert.equal((await call('schools_import',{client_id:first,rows:[...rows,...rows]})).ok,false)});
 await test('NV81: logos sent with a save reach the client database settings and the provider row',async()=>{const L={owner:'data:image/png;base64,iVBORw0KGgo=',names:{owner:'وزارة التعليم'}};
  assert.equal((await call('save',{client_id:first,client:{...make(),logos:L}})).ok,true);const be=backend('https://tenant-a.supabase.co');const st=(be.tables.nv_settings||[])[0]?.data?.logos;
  assert.equal(st.owner,L.owner);assert.equal(st.names.owner,'وزارة التعليم');assert.equal(st.client,null);assert.equal(db.nv_clients.find(x=>x.id===first).logos.owner,L.owner)});
 await test('NV81: a save without logos keeps the client copy; a bad logo is refused',async()=>{assert.equal((await call('save',{client_id:first,client:make()})).ok,true);assert.equal(backend('https://tenant-a.supabase.co').tables.nv_settings[0].data.logos.names.owner,'وزارة التعليم');
  const r=await call('save',{client_id:first,client:{...make(),logos:{owner:'https://x.test/a.png'}}});assert.ok(r.error||r.status>=400)});
 await test('NV83: the stage (view / closed) and its note reach the client database; view needs an end date',async()=>{
  assert.equal((await call('save',{client_id:first,client:{...make(),stage:'view',closed_note:'إيجار عرض'}})).ok,true);const sub=backend('https://tenant-a.supabase.co').tables.nv_subscription[0];
  assert.equal(sub.stage,'view');assert.equal(sub.closed_note,'إيجار عرض');assert.equal(db.nv_clients.find(x=>x.id===first).stage,'view');
  const bad=await call('save',{client_id:first,client:{...make(),stage:'paused'}});assert.ok(bad.error||bad.status>=400);
  const noEnd=await call('save',{client_id:first,client:{...make(),ends_at:'',stage:'view'}});assert.ok(noEnd.error||noEnd.status>=400);
  assert.equal((await call('save',{client_id:first,client:{...make(),stage:'work'}})).ok,true);assert.equal(backend('https://tenant-a.supabase.co').tables.nv_subscription[0].stage,'work')});
 // ---- NV98: the platform projects registry → the owner's database ----
 await test('NV98: project_create also joins the platform registry',async()=>{assert.ok((db.nv_client_projects||[]).some(r=>r.client_id===first&&r.code==='P1'&&r.sync_status==='ok'))});
 await test('NV98: project_push creates a registry project in the owner database with kind, agreement and owner code',async()=>{const be=backend('https://tenant-a.supabase.co');be.tables.nv_subscription[0].max_projects=null;
  db.nv_client_projects.push({id:'reg-1',client_id:first,code:'RYD-9',name:'حصر الرياض',kind:'validation',status:'active',starts_on:'2027-01-01',ends_on:null,notes:'ن',agreement:{agreed_by:'سعد',ok:{approver:true}},remote_id:null,sync_status:'pending'});
  const r=await call('project_push',{client_id:first,project_id:'reg-1'});assert.equal(r.ok,true,JSON.stringify(r));
  const p=be.tables.nv_projects.find(x=>x.code==='RYD-9');assert.ok(p&&p.kind==='validation'&&p.agreement.agreed_by==='سعد'&&p.owner_code===(db.nv_clients.find(c=>c.id===first).code??null));
  const g=db.nv_client_projects.find(x=>x.id==='reg-1');assert.equal(g.remote_id,p.id);assert.equal(g.sync_status,'ok');
  g.name='حصر الرياض — معدّل';const n=be.tables.nv_projects.length;assert.equal((await call('project_push',{client_id:first,project_id:'reg-1'})).ok,true);assert.equal(be.tables.nv_projects.length,n);assert.equal(be.tables.nv_projects.find(x=>x.id===p.id).name,'حصر الرياض — معدّل')});
 await test('NV143: project_push sends the project logos and its handover sign-off (null = follow the contract)',async()=>{const be=backend('https://tenant-a.supabase.co');const g=db.nv_client_projects.find(x=>x.id==='reg-1');
  g.logos={owner:'data:image/png;base64,AAAA',names:{owner:'المالك'}};g.signoff=true;assert.equal((await call('project_push',{client_id:first,project_id:'reg-1'})).ok,true);
  const p=be.tables.nv_projects.find(x=>x.code==='RYD-9');assert.equal(p.logos.owner,'data:image/png;base64,AAAA');assert.equal(p.signoff,true);
  g.logos=null;g.signoff=null;assert.equal((await call('project_push',{client_id:first,project_id:'reg-1'})).ok,true);assert.equal(be.tables.nv_projects.find(x=>x.code==='RYD-9').signoff,null)});
 await test('NV98: project_push refuses a project of another owner and records a failure on the registry row',async()=>{
  db.nv_client_projects.push({id:'reg-x',client_id:'00000000-0000-0000-0000-000000000000',code:'X',name:'x',kind:'baseline',status:'active',agreement:{},sync_status:'pending'});
  assert.match((await call('project_push',{client_id:first,project_id:'reg-x'})).error,/غير موجود/);
  const be=backend('https://tenant-a.supabase.co');be.tables.nv_subscription[0].max_projects=0;db.nv_client_projects.push({id:'reg-2',client_id:first,code:'NEW-2',name:'جديد',kind:'baseline',status:'active',agreement:{},sync_status:'pending'});
  assert.match((await call('project_push',{client_id:first,project_id:'reg-2'})).error,/حد المشاريع/);assert.equal(db.nv_client_projects.find(x=>x.id==='reg-2').sync_status,'error');be.tables.nv_subscription[0].max_projects=null});
 await test('NV98: projects_sync adds projects made inside the owner database and updates linked ones',async()=>{const be=backend('https://tenant-a.supabase.co');
  be.tables.nv_projects.push({id:'local-7',code:'LOCAL 7',name:'مشروع داخلي',kind:'baseline',status:'paused',notes:''});be.tables.nv_projects.find(x=>x.code==='RYD-9').status='closed';
  const r=await call('projects_sync',{client_id:first});assert.equal(r.ok,true);assert.ok(r.added>=1);
  assert.ok(db.nv_client_projects.some(x=>x.remote_id==='local-7'&&x.code==='LOCAL-7'&&x.status==='paused'));assert.equal(db.nv_client_projects.find(x=>x.id==='reg-1').status,'closed')});
 await test('NV98: a viewer of the platform team cannot push or sync',async()=>{assert.equal((await call('project_push',{client_id:first,project_id:'reg-1'},'admin2')).status,403)});
 await test('NV108: login_check names the case without signing in (ok / none + the project that has the e-mail)',async()=>{
  const A='https://tenant-a.supabase.co',B='https://tenant-b.supabase.co';
  let r=await call('login_check',{email:'OWNER-a@test.invalid',project_url:A},'nobody');assert.equal(r.ok,true);assert.equal(r.state,'ok');assert.equal(r.project,'عميل a');
  r=await call('login_check',{email:'ghost@test.invalid',project_url:A},'nobody');assert.equal(r.state,'none');
  r=await call('login_check',{email:'owner-a@test.invalid',project_url:B},'nobody');assert.equal(r.state,'none');assert.equal(r.others[0].name,'عميل a');
  r=await call('login_check',{email:'owner-a@test.invalid',project_url:'https://unknown.supabase.co'},'nobody');assert.equal(r.state,'project')});
 await test('NV108: a 6-digit code by mail resets the password in the client project; wrong / reused codes are refused',async()=>{
  const A='https://tenant-a.supabase.co',n0=mail.length;
  let r=await call('pw_send',{email:'owner-a@test.invalid',project_url:A},'nobody');assert.equal(r.ok,true);assert.equal(r.minutes,15);
  const m=mail[mail.length-1];assert.equal(mail.length,n0+1);assert.deepEqual(m.to,['owner-a@test.invalid']);const code=m.html.match(/>(\d{6})</)[1];
  assert.ok(!JSON.stringify(db.nv_pw_codes).includes(code),'the code is stored hashed');
  r=await call('pw_reset',{email:'owner-a@test.invalid',project_url:A,code:code==='000000'?'111111':'000000',password:'NewPass-108'},'nobody');assert.equal(r.error,'wrong code');
  r=await call('pw_reset',{email:'owner-a@test.invalid',project_url:A,code,password:'short'},'nobody');assert.equal(r.error,'weak password');
  r=await call('pw_reset',{email:'owner-a@test.invalid',project_url:A,code,password:'NewPass-108'},'nobody');assert.equal(r.ok,true);
  const u=[...backend(A).users.values()].find(x=>x.email==='owner-a@test.invalid');assert.equal(u.password,'NewPass-108');assert.equal(u.email_confirm,true);
  r=await call('pw_reset',{email:'owner-a@test.invalid',project_url:A,code,password:'Again-108x'},'nobody');assert.equal(r.error,'expired');
  r=await call('pw_send',{email:'ghost@test.invalid',project_url:A},'nobody');assert.equal(r.ok,false);assert.equal(r.state,'none')});
 await test('NV108: at most 5 codes an hour for one e-mail',async()=>{const A='https://tenant-a.supabase.co';let last;for(let i=0;i<6;i++)last=await call('pw_send',{email:'owner-a@test.invalid',project_url:A},'nobody');assert.equal(last.error,'too many attempts')});
 await test('NV110: team lists the client project accounts with role and owner mark',async()=>{const c=db.nv_clients.find(x=>x.id===first),B=backend(c.project_url);
  const m={id:crypto.randomUUID(),email:'mgr110@test.invalid',user_metadata:{full_name:'مدير 110'}};B.users.set(m.id,m);B.tables.nv_staff.push({user_id:m.id,email:m.email,name:'مدير 110',role:'manager',active:true});
  const r=await call('team',{client_id:first});assert.equal(r.ok,true);const o=r.users.find(u=>u.owner),g=r.users.find(u=>u.id===m.id);
  assert.equal(o.role,'owner');assert.equal(g.role,'manager');assert.equal(g.active,true);assert.ok(r.link);assert.ok(r.sub);assert.ok(!JSON.stringify(r).includes('password'))});
 await test('NV110: user_pw sets a new password on that account only and returns it once',async()=>{const c=db.nv_clients.find(x=>x.id===first),B=backend(c.project_url),u=[...B.users.values()].find(x=>x.email==='mgr110@test.invalid');
  const r=await call('user_pw',{client_id:first,user_id:u.id});assert.equal(r.ok,true);assert.ok(r.password.length>=8);assert.equal(B.users.get(u.id).password,r.password);assert.equal(r.login_email,'mgr110@test.invalid');
  assert.ok(!JSON.stringify(db.nv_audit.slice(-1)).includes(r.password));
  assert.equal((await call('user_pw',{client_id:first,user_id:u.id,password:'short'})).ok,false);
  assert.equal((await call('user_pw',{client_id:second,user_id:u.id})).ok,false,'another client cannot reach this account')});
 await test('NV110: user_set stops / enables and changes the title, never the main owner',async()=>{const c=db.nv_clients.find(x=>x.id===first),B=backend(c.project_url),u=[...B.users.values()].find(x=>x.email==='mgr110@test.invalid');
  assert.equal((await call('user_set',{client_id:first,user_id:u.id,active:false})).ok,true);assert.equal(B.tables.nv_staff.find(x=>x.user_id===u.id).active,false);assert.equal(B.users.get(u.id).ban_duration,'876000h');
  assert.equal((await call('user_set',{client_id:first,user_id:u.id,active:true,role:'coordinator'})).ok,true);assert.equal(B.tables.nv_staff.find(x=>x.user_id===u.id).role,'coordinator');
  assert.equal((await call('user_set',{client_id:first,user_id:u.id,role:'sysadmin'})).ok,false);
  assert.equal((await call('user_set',{client_id:first,user_id:c.remote_user_id,active:false})).ok,false);
  assert.equal((await call('user_pw',{client_id:first,user_id:u.id},'team-view')).status,403)});
 await test('NV128: a paid, approved request becomes the client (linked before provisioning); unpaid / unapproved / linked are refused',async()=>{
  db.nv_requests=[{id:'11111111-2222-3333-4444-555555555128',status:'paid',approved_at:null,owner_code:'CL-0128',linked_at:null}];const q=db.nv_requests[0];
  const mk=n=>({...make(n),email:`r128${n}@test.invalid`});
  let r=await call('create',{client:mk('r1'),service_key:'sb_secret_128128128128128128128128128128',request_id:q.id});assert.equal(r.ok,false);assert.match(r.error,/وافق/);
  q.status='ordered';q.approved_at=new Date().toISOString();r=await call('create',{client:mk('r2'),service_key:'sb_secret_128128128128128128128128128128',request_id:q.id});assert.equal(r.ok,false);assert.match(r.error,/غير مدفوع/);
  q.status='paid';r=await call('create',{client:mk('r3'),service_key:'sb_secret_128128128128128128128128128128',request_id:q.id});assert.equal(r.ok,true);assert.equal(r.sent,true);
  assert.equal(q.client_id,r.client_id);assert.equal(db.nv_clients.find(x=>x.id===r.client_id).code,'CL-0128');assert.ok(db.nv_audit.some(x=>x.operation==='CREATED'&&x.new_data.request===q.id));
  q.status='paid';r=await call('create',{client:mk('r4'),service_key:'sb_secret_128128128128128128128128128128',request_id:q.id});assert.equal(r.ok,false);assert.match(r.error,/مرتبط/);
  assert.equal((await call('create',{client:mk('r5'),service_key:'sb_secret_128128128128128128128128128128',request_id:'bad'})).ok,false)});
 await test('NV136: verified email claims a prepared slot; wrong code and replay refused; no secret or password returned',async()=>{
 const person={name:'مستخدم',company:'جهة تجريبية',email:'self136@test.invalid'};
 assert.equal((await call('trial_start',person,'ordinary')).state,'unavailable');
 const slot={project_url:'https://self136.supabase.co',portal_url:'https://portal.example/index.html',publishable_key:'sb_publishable_self136',max_assets:200,max_schools:2,max_staff:2,max_field:2};
 assert.equal((await call('trial_pool_add',{slot,service_key:'sb_secret_self136'},'team-edit')).status,403);
 assert.equal((await call('trial_pool_add',{slot,service_key:'sb_secret_self136'})).ok,true);const listed=await call('trial_pool_list');assert.equal(listed.metrics.ready,1);assert.ok(!JSON.stringify(listed).includes('credential_cipher'));assert.ok(!JSON.stringify(listed).includes('sb_secret_self136'));
 const r=await call('trial_start',person,'ordinary');assert.equal(r.ok,true);
 const code=mail.at(-1).html.match(/<strong>(\d{6})<\/strong>/)[1];assert.ok(code);assert.ok(!JSON.stringify(r).includes(code));
 const wrong=code==='000000'?'111111':'000000',password='Temp-Owner-136!';const b={id:r.id,password};
 assert.equal((await call('trial_finish',{...b,code:wrong},'ordinary')).ok,false);
 const done=await call('trial_finish',{...b,code},'ordinary');assert.equal(done.ok,true,JSON.stringify(done));
 assert.ok(done.login_url.includes('project='));assert.ok(!JSON.stringify(done).includes(password));assert.ok(!JSON.stringify(mail.at(-1)).includes(password));
 const c=db.nv_clients.find(x=>x.email===person.email);const remote=backend(slot.project_url);assert.equal(c.plan,'trial');assert.equal(Date.parse(c.ends_at)-Date.parse(c.starts_at),7*864e5);assert.equal(remote.users.get(c.remote_user_id).password,password);
 assert.equal((await call('trial_finish',{...b,code},'ordinary')).ok,false);assert.equal(db.nv_clients.filter(x=>x.email===person.email).length,1);
 });
 await test('NV137: existing trial upgrades only from provider-approved paid snapshot; no new login or database',async()=>{
 const c=db.nv_clients.find(x=>x.email==='self136@test.invalid'),B=backend(c.project_url),uid=c.remote_user_id,request_id=crypto.randomUUID();
 const q={id:request_id,client_id:c.id,testPaid:false};db.nv_requests.push(q);
 const body={client_id:c.id,request_id,field_seats:1};
 assert.equal((await call('trial_upgrade',body,'team-edit')).status,403);
 assert.equal((await call('trial_upgrade',body)).ok,false);
 q.testPaid=true;assert.equal((await call('trial_upgrade',{...body,field_seats:3})).ok,false);
 const r=await call('trial_upgrade',body);assert.equal(r.ok,true,JSON.stringify(r));assert.equal(c.plan,'custom');assert.equal(B.tables.nv_subscription[0].plan,'custom');
 assert.equal(c.remote_user_id,uid);assert.equal(B.users.size,1);assert.equal(c.max_assets,200);assert.equal(c.max_field,1);assert.equal(c.max_staff,2);assert.ok(q.provisioned_at);
 assert.equal((await call('trial_upgrade',body)).ok,false);
 });
 console.log(passed+' NV35 tests passed');
}finally{globalThis.fetch=realFetch;delete globalThis.__mockCreateClient;delete globalThis.Deno}
