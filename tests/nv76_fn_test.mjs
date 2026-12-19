// node tests/nv76_fn_test.mjs — the solvix-contract Edge Function with mocked RPCs, mail and client-manager (no network).
import assert from 'node:assert/strict';
import fs from 'node:fs';
let passed=0;const test=async(n,fn)=>{await fn();passed++;console.log('PASS '+n)};
globalThis.__noServe=true;
const src=fs.readFileSync(new URL('../supabase/functions/solvix-contract/handler.js',import.meta.url),'utf8').replace("import {createClient} from 'jsr:@supabase/supabase-js@2';",'');
const {makeHandler,recordHtml}=await import('data:text/javascript;base64,'+Buffer.from(src).toString('base64'));
const TOKEN='a'.repeat(64),HASH='f'.repeat(64);
const state={status:'sent',code:null,tries:0,activated:null,activateErr:null,calls:[]};
const central={rpc:async(fn,a)=>{state.calls.push(fn);
 if(fn==='nv_contract_otp'){if(a.p_token!==TOKEN)return {error:{message:'invalid link'}};if(state.status!=='sent')return {error:{message:'contract not open'}};state.code='123456';return {data:{code:'123456',email:'saad@client.test',name:'سعد',no:'CT-2027-0001'}}}
 if(fn==='nv_contract_accept'){if(state.status!=='sent')return {error:{message:'contract not open'}};if(a.p_hash!==HASH)return {error:{message:'text changed'}};if(a.p_code!==state.code){state.tries++;return {data:{ok:false,error:'invalid code',left:4-state.tries}}}
  state.status='accepted';state.ip=a.p_ip;state.ua=a.p_ua;return {data:{ok:true,id:'c-1',no:'CT-2027-0001',status:'accepted',signer_email:'saad@client.test',accepted_at:'2027-01-01T08:00:00Z',accepted_name:a.p_name,accepted_capacity:a.p_capacity,accepted_ip:a.p_ip,accepted_hash:HASH,request_id:state.req||null,terms:{total:'11500.00'},text_ar:'نص <b>العقد</b>',text_en:'Text'}}}
 if(fn==='nv_request_contract_done'){state.done=(state.done||0)+1;return {data:{invoice:'e'.repeat(64),no:'INV-2027-00001'}}}
 if(fn==='nv_contract_activated'){state.activateErr=a.p_error;return {data:null}}
 throw Error('unexpected rpc '+fn)}};
const mails=[],cm=[];let cmFail=false,mailFail=false;
const fetchImpl=async(url,o)=>{const b=JSON.parse(o.body);
 if(url==='https://api.resend.com/emails'){if(mailFail)return new Response(JSON.stringify({message:'down'}),{status:503});mails.push(b);return new Response(JSON.stringify({id:'m'+mails.length}),{status:200})}
 if(url==='https://prov.supabase.co/functions/v1/client-manager'){cm.push({body:b,secret:o.headers['x-cron-secret']});if(cmFail)throw Error('network');return new Response(JSON.stringify({ok:true,activated:true}),{status:200})}
 throw Error('unexpected fetch '+url)};
const env={SUPABASE_URL:'https://prov.supabase.co',SUPABASE_SERVICE_ROLE_KEY:'sb_secret_test',SUPABASE_ANON_KEY:'sb_publishable_test',RESEND_API_KEY:'k',MAIL_FROM:'Solvix <x@y.z>',CRON_SECRET:'cron-1',SUPPORT_EMAIL:'support@prov.test'};
const handler=makeHandler(env,()=>central,fetchImpl);
const call=async(body,headers={})=>{const r=await handler(new Request('https://x/solvix-contract',{method:'POST',headers:{'content-type':'application/json',...headers},body:JSON.stringify(body)}));return {status:r.status,...await r.json()}};
await test('a malformed link is refused before any database call',async()=>{const n=state.calls.length;const r=await call({action:'otp',token:'abc'});assert.equal(r.ok,false);assert.equal(r.error,'invalid link');assert.equal(state.calls.length,n)});
await test('the code goes by e-mail to the signatory only; the page sees a masked address',async()=>{const r=await call({action:'otp',token:TOKEN});assert.equal(r.ok,true);assert.equal(r.to,'s***@client.test');assert.deepEqual(mails.at(-1).to,['saad@client.test']);assert.ok(mails.at(-1).html.includes('123456'));assert.ok(!JSON.stringify(r).includes('123456'))});
await test('a wrong code is refused with the attempts left',async()=>{const r=await call({action:'accept',token:TOKEN,code:'000000',name:'سعد المدير',hash:HASH});assert.equal(r.ok,false);assert.equal(r.error,'invalid code');assert.equal(r.left,3)});
await test('a different text fingerprint is refused',async()=>{const r=await call({action:'accept',token:TOKEN,code:'123456',name:'سعد المدير',hash:'0'.repeat(64)});assert.equal(r.ok,false);assert.equal(r.error,'text changed')});
await test('acceptance records the IP and browser, mails the record (copy to support) and activates through client-manager with the cron secret',async()=>{
 const r=await call({action:'accept',token:TOKEN,code:'123456',name:'سعد المدير',capacity:'المدير العام',hash:HASH},{'x-forwarded-for':'5.6.7.8, 10.0.0.1','user-agent':'TestBrowser'});
 assert.equal(r.ok,true);assert.equal(r.activated,true);assert.equal(r.mailed,true);assert.equal(r.accepted.name,'سعد المدير');assert.equal(state.ip,'5.6.7.8');assert.equal(state.ua,'TestBrowser');
 const m=mails.at(-1);assert.deepEqual(m.to,['saad@client.test']);assert.deepEqual(m.cc,['support@prov.test']);assert.ok(m.html.includes(HASH));assert.ok(m.html.includes('&lt;b&gt;'),'the text is escaped in the mail');
 assert.deepEqual(cm.at(-1),{body:{action:'contract_activate',contract_id:'c-1'},secret:'cron-1'})});
await test('a second acceptance of the same link is refused',async()=>{const r=await call({action:'accept',token:TOKEN,code:'123456',name:'سعد المدير',hash:HASH});assert.equal(r.ok,false);assert.equal(r.error,'contract not open')});
await test('if activation cannot be reached the acceptance stands and the error is recorded for the provider',async()=>{state.status='sent';cmFail=true;mailFail=true;const r=await call({action:'accept',token:TOKEN,code:'123456',name:'سعد المدير',hash:HASH});assert.equal(r.ok,true);assert.equal(r.activated,false);assert.equal(r.mailed,false);assert.ok(r.warning);assert.equal(state.activateErr,'network');cmFail=false;mailFail=false});
await test('internal errors are not shown to the public page',async()=>{const h=makeHandler(env,()=>({rpc:async()=>({error:{message:'relation nv_contracts does not exist sb_secret_abc'}})}),fetchImpl);const r=await h(new Request('https://x',{method:'POST',body:JSON.stringify({action:'otp',token:TOKEN})}));const j=await r.json();assert.equal(j.error,'failed')});
await test('the record mail escapes names',()=>{assert.ok(!recordHtml({no:'<x>',accepted_name:'<img src=x>',terms:{}}).includes('<img'))});
await test('NV127: a contract made from a price request issues its invoice instead of preparing a subscription',async()=>{state.status='sent';state.req='rq-1';const n=cm.length;
 const r=await call({action:'accept',token:TOKEN,code:'123456',name:'سعد المدير',hash:HASH});assert.equal(r.ok,true);assert.equal(r.invoice,'e'.repeat(64));assert.equal(r.activated,false);assert.equal(state.done,1);assert.equal(cm.length,n,'client-manager is not called');state.req=null});
await test('NV142: a mail failure names its reason without secrets (no settings / blocked IP / unverified sender / bad key)',async()=>{state.status='sent';
 const run=async(e2,f2)=>{const h=makeHandler({...env,...e2},()=>central,f2||fetchImpl);const r=await h(new Request('https://x',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({action:'otp',token:TOKEN})}));return r.json()};
 const brevo=(msg,st=401)=>async(url,o)=>{if(String(url).includes('brevo'))return new Response(JSON.stringify({code:'unauthorized',message:msg}),{status:st});return fetchImpl(url,o)};
 assert.equal((await run({MAIL_FROM:''})).error,'mail not configured');
 assert.equal((await run({RESEND_API_KEY:''})).error,'mail not configured');
 assert.equal((await run({BREVO_API_KEY:'b',RESEND_API_KEY:''},brevo('We have detected you are using an unrecognised IP address 1.2.3.4. If you performed this action make sure to add the new IP address in this link'))).error,'mail ip blocked');
 assert.equal((await run({BREVO_API_KEY:'b',RESEND_API_KEY:''},brevo('Sender is not valid. Please check your sender in Senders',400))).error,'mail sender not verified');
 assert.equal((await run({BREVO_API_KEY:'b',RESEND_API_KEY:''},brevo('Key not found'))).error,'mail key invalid');
 assert.equal((await run({BREVO_API_KEY:'b',RESEND_API_KEY:''},brevo('Unable to send email. Your SMTP account is not yet activated. Please contact us at contact@brevo.com',403))).error,'mail account not active');
 const r=await run({BREVO_API_KEY:'secret-brevo-key'},brevo('We have detected you are using an unrecognised IP address'));assert.ok(!JSON.stringify(r).includes('secret-brevo-key'),'the key never reaches the page')});
console.log(passed+' NV76 function tests passed');
await test('NV146: Brevo refused but a Resend key is set → the code goes out through Resend',async()=>{state.status='sent';
 const h=makeHandler({...env,BREVO_API_KEY:'b'},()=>central,async(url,o)=>{if(String(url).includes('brevo'))return new Response(JSON.stringify({message:'Your SMTP account is not yet activated'}),{status:400});return fetchImpl(url,o)});
 const r=await (await h(new Request('https://x',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({action:'otp',token:TOKEN})}))).json();assert.equal(r.ok,true)});
