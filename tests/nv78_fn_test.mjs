// node tests/nv78_fn_test.mjs — the solvix-pay Edge Function with mocked RPCs, gateway (Moyasar) and mail (no network).
import assert from 'node:assert/strict';
import fs from 'node:fs';
let passed=0;const test=async(n,fn)=>{await fn();passed++;console.log('PASS '+n)};
globalThis.__noServe=true;
const src=fs.readFileSync(new URL('../supabase/functions/solvix-pay/handler.js',import.meta.url),'utf8').replace("import {createClient} from 'jsr:@supabase/supabase-js@2';",'');
const {makeHandler,methodOf,MOYASAR}=await import('data:text/javascript;base64,'+Buffer.from(src).toString('base64'));
const TOKEN='c'.repeat(64);
const inv={id:'i-1',no:'INV-2027-00001',kind:'invoice',status:'issued',total:1150,paid:0,gid:null,url:null,pay_amount:null,pay_at:null,seller:'شركة البائع',buyer:'عميل',gateway:true};
const paid=new Map(),calls=[];
const remaining=()=>inv.status==='credited'?0:inv.total-inv.paid;
const central={rpc:async(fn,a)=>{calls.push(fn);
 if(fn==='nv_inv_pay_get'){if(a.p_token!==TOKEN)return {error:{message:'invalid link'}};return {data:{...inv,remaining:remaining()}}}
 if(fn==='nv_inv_pay_link'){inv.gid=a.p_gid;inv.url=a.p_url;inv.pay_amount=a.p_amount;inv.pay_at=new Date().toISOString();return {data:null}}
 if(fn==='nv_inv_gateway_paid'){if(paid.has(a.p_payment))return {data:{ok:true,dup:true}};paid.set(a.p_payment,a);inv.paid+=a.p_amount;inv.status=inv.paid>=inv.total?'paid':'partial';return {data:{ok:true,dup:false}}}
 if(fn==='nv_inv_by_gid')return {data:a.p_gid===inv.gid?{id:inv.id,token:TOKEN,no:inv.no}:null};
 if(fn==='nv_inv_mail_get')return {data:a.p_id==='i-1'?{id:'i-1',no:inv.no,kind:'invoice',token:TOKEN,total:1150,vat:150,paid:0,due_date:'2027-01-10',seller:'شركة البائع',email:'boss@client.test',cc:['fin@client.test'],name:'عميل',contact:'مدير'}:null};
 if(fn==='nv_inv_sent'){inv.sent=true;return {data:null}}
 throw Error('unexpected rpc '+fn)},
 auth:{getUser:async()=>({data:{user:null}})}};
const userClient=auth=>({auth:{getUser:async()=>({data:{user:auth?{id:'u'}:null}})},rpc:async fn=>{assert.equal(fn,'nv_me');return {data:{sys:auth==='Bearer owner'||auth==='Bearer admin2',platform:auth==='Bearer owner'}}}});
const gwInv=new Map(),mails=[];let gwCreates=0,gwAuth=null;
const fetchImpl=async(url,o={})=>{
 if(url==='https://api.resend.com/emails'){mails.push(JSON.parse(o.body));return new Response(JSON.stringify({id:'m'}),{status:200})}
 if(url.startsWith(MOYASAR)){gwAuth=o.headers.Authorization;
  if(url===MOYASAR+'/invoices'&&o.method==='POST'){gwCreates++;const b=JSON.parse(o.body);const id='gw-'+gwCreates;gwInv.set(id,{id,status:'initiated',amount:b.amount,body:b,payments:[]});return new Response(JSON.stringify({id,url:'https://pay.example/'+id,status:'initiated'}),{status:201})}
  const m=url.match(/\/invoices\/(.+)$/);if(m&&gwInv.has(decodeURIComponent(m[1])))return new Response(JSON.stringify(gwInv.get(decodeURIComponent(m[1]))),{status:200});
  return new Response(JSON.stringify({message:'not found'}),{status:404})}
 throw Error('unexpected fetch '+url)};
const env={SUPABASE_URL:'https://prov.supabase.co',SUPABASE_SERVICE_ROLE_KEY:'sb_secret_test',SUPABASE_ANON_KEY:'sb_publishable_test',MOYASAR_SECRET_KEY:'sk_test_abc',MOYASAR_WEBHOOK_SECRET:'wh-1',RESEND_API_KEY:'k',MAIL_FROM:'Solvix <x@y.z>'};
const make=e=>makeHandler(e,(url,key,opt)=>key===env.SUPABASE_SERVICE_ROLE_KEY?central:userClient(opt?.global?.headers?.Authorization),fetchImpl);
let handler=make(env);
const call=async(body,headers={})=>{const r=await handler(new Request('https://x/solvix-pay',{method:'POST',headers:{'content-type':'application/json',...headers},body:JSON.stringify(body)}));return {status:r.status,...await r.json()}};
const BASE='https://site.example/Solvix/';
await test('a malformed link is refused before any database call',async()=>{const n=calls.length;const r=await call({action:'link',token:'x'});assert.equal(r.error,'invalid link');assert.equal(calls.length,n)});
await test('the gateway source maps to the payment method',()=>{assert.equal(methodOf({source:{type:'creditcard',company:'mada'}}),'mada');assert.equal(methodOf({source:{type:'applepay'}}),'applepay');assert.equal(methodOf({source:{type:'stcpay'}}),'stcpay');assert.equal(methodOf({source:{type:'creditcard',company:'visa'}}),'card')});
await test('pay link: a hosted payment page for what is due (halalas), back to the invoice page, secret key only on the server',async()=>{
 const r=await call({action:'link',token:TOKEN,base:BASE+'#old'});assert.equal(r.ok,true);assert.equal(r.url,'https://pay.example/gw-1');
 const g=gwInv.get('gw-1');assert.equal(g.amount,115000);assert.equal(g.body.currency,'SAR');assert.equal(g.body.success_url,BASE+'#invoice/'+TOKEN);assert.equal(gwAuth,'Basic '+btoa('sk_test_abc:'));assert.equal(inv.gid,'gw-1')});
await test('the same page is reused while the amount is unchanged (no new gateway invoice per click)',async()=>{const r=await call({action:'link',token:TOKEN,base:BASE});assert.equal(r.reused,true);assert.equal(gwCreates,1)});
await test('verify before payment records nothing',async()=>{const r=await call({action:'verify',token:TOKEN});assert.equal(r.ok,true);assert.equal(r.added,0);assert.equal(inv.paid,0)});
await test('verify records what the gateway API reports as paid, once',async()=>{
 gwInv.get('gw-1').status='paid';gwInv.get('gw-1').payments=[{id:'pay-1',status:'paid',amount:115000,currency:'SAR',source:{type:'creditcard',company:'mada'}},{id:'pay-x',status:'failed',amount:115000,currency:'SAR',source:{}}];
 const r=await call({action:'verify',token:TOKEN});assert.equal(r.added,1);assert.equal(inv.paid,1150);assert.equal(paid.get('pay-1').p_method,'mada');
 const r2=await call({action:'verify',token:TOKEN});assert.equal(r2.added,0);assert.equal(inv.paid,1150)});
await test('a paid invoice gets no new payment page',async()=>{const r=await call({action:'link',token:TOKEN,base:BASE});assert.equal(r.ok,false);assert.equal(r.error,'invoice paid')});
await test('a webhook with a wrong secret is refused; a right one is still checked against the gateway API',async()=>{
 const bad=await call({secret_token:'nope',type:'payment_paid',data:{invoice_id:'gw-1',amount:999999}});assert.equal(bad.status,403);
 inv.paid=0;inv.status='issued';paid.clear();
 const ok=await call({secret_token:'wh-1',type:'payment_paid',data:{invoice_id:'gw-1',amount:1}});assert.equal(ok.ok,true);assert.equal(ok.added,1);assert.equal(inv.paid,1150,'the amount comes from the API, not the webhook body');
 const unknown=await call({secret_token:'wh-1',type:'payment_paid',data:{invoice_id:'gw-zzz'}});assert.equal(unknown.ignored,true)});
await test('gateway off or not configured',async()=>{inv.paid=0;inv.status='issued';inv.gateway=false;assert.equal((await call({action:'link',token:TOKEN,base:BASE})).error,'gateway off');inv.gateway=true;
 handler=make({...env,MOYASAR_SECRET_KEY:''});inv.url=null;assert.equal((await call({action:'link',token:TOKEN,base:BASE})).error,'gateway not configured');handler=make(env)});
await test('a link back to a non-https site is refused',async()=>{inv.url=null;assert.equal((await call({action:'link',token:TOKEN,base:'javascript:alert(1)'})).error,'invalid base')});
await test('send: only the platform owner e-mails the private link to the client with CC',async()=>{
 assert.equal((await call({action:'send',invoice_id:'i-1',base:BASE})).status,403);
 assert.equal((await call({action:'send',invoice_id:'i-1',base:BASE},{Authorization:'Bearer admin2'})).error,'only the platform owner');
 const r=await call({action:'send',invoice_id:'i-1',base:BASE},{Authorization:'Bearer owner'});assert.equal(r.ok,true);
 const m=mails.at(-1);assert.deepEqual(m.to,['boss@client.test']);assert.deepEqual(m.cc,['fin@client.test']);assert.ok(m.html.includes(BASE+'#invoice/'+TOKEN));assert.ok(m.subject.includes('INV-2027-00001'));assert.equal(inv.sent,true)});
await test('SITE_URL, when set, is the only base for links',async()=>{handler=make({...env,SITE_URL:'https://only.example/app/'});const r=await call({action:'send',invoice_id:'i-1',base:'https://evil.example/'},{Authorization:'Bearer owner'});assert.equal(r.ok,true);assert.ok(mails.at(-1).html.includes('https://only.example/app/#invoice/'));assert.ok(!mails.at(-1).html.includes('evil'));handler=make(env)});
console.log(`\n${passed} passed`);
