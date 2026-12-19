// NV78 — invoices: e-mail the link to the client, and pay by card / mada / Apple Pay / STC Pay through the gateway (Moyasar).
// Deploy on the provider project ONLY, WITHOUT JWT verification (the customer opens the invoice link without an account):
//   supabase functions deploy solvix-pay --no-verify-jwt
// Actions (POST JSON):
//   {action:'send', invoice_id, base}  — platform owner (Authorization: his session); e-mails the private link to the client (+ CC)
//   {action:'link', token}             — public; creates (or reuses for 24 h) the gateway's hosted payment page for what is still due
//   {action:'verify', token}           — public; reads the gateway invoice from the gateway API and records each paid payment once
//   Moyasar webhook (body has secret_token) — checked against MOYASAR_WEBHOOK_SECRET, then verified against the API the same way.
// A payment is never taken from the browser or the webhook body: only what the gateway API itself reports as paid is recorded.
// Secrets: MOYASAR_SECRET_KEY (sk_live_… / sk_test_…), MOYASAR_WEBHOOK_SECRET, RESEND_API_KEY, MAIL_FROM, SITE_URL (optional: the
// only base allowed for links), standard SUPABASE_URL / SUPABASE_ANON_KEY / SUPABASE_SERVICE_ROLE_KEY.
import {createClient} from 'jsr:@supabase/supabase-js@2';
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization,apikey,content-type,x-client-info','Access-Control-Allow-Methods':'POST,OPTIONS'};
const json=(x,status=200)=>new Response(JSON.stringify(x),{status,headers:{...cors,'Content-Type':'application/json'}});
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const clean=e=>String(e?.message||e).replace(/sk_(live|test)_[A-Za-z0-9]+/g,'[secret]').replace(/sb_secret_[A-Za-z0-9_-]+/g,'[secret]').replace(/eyJ[A-Za-z0-9_.-]{30,}/g,'[token]').slice(0,300);
const PUBLIC=['invalid link','invoice paid','gateway off','gateway not configured','invoice credited','gateway error','only the platform owner','mail not configured','invalid base'];
const money=v=>Number(v||0).toLocaleString('en-US',{minimumFractionDigits:2,maximumFractionDigits:2});
export const MOYASAR='https://api.moyasar.com/v1';
// the gateway source → our payment method
export function methodOf(p){const s=p?.source||{},t=String(s.type||'').toLowerCase(),co=String(s.company||'').toLowerCase();
 if(t==='applepay')return 'applepay';if(t==='stcpay')return 'stcpay';if(co==='mada')return 'mada';return 'card'}
export function mailHtml(r,link){
 return `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9"><p>السادة ${esc(r.name)}،</p>
 <p>${r.kind==='credit'?'صدر لكم إشعار دائن':'صدرت لكم فاتورة ضريبية'} رقم <b>${esc(r.no)}</b> من ${esc(r.seller)}.</p>
 <table cellpadding="6" style="border-collapse:collapse;border:1px solid #ddd"><tr><td>الإجمالي شامل الضريبة</td><td><b>${esc(money(r.total))} ريال</b></td></tr>
 <tr><td>منها ضريبة القيمة المضافة</td><td>${esc(money(r.vat))} ريال</td></tr>${r.kind==='credit'?'':`<tr><td>تاريخ الاستحقاق</td><td>${esc(r.due_date||'—')}</td></tr><tr><td>المتبقي</td><td>${esc(money(Number(r.total)-Number(r.paid)))} ريال</td></tr>`}</table>
 <p><a href="${esc(link)}" style="display:inline-block;background:#2563eb;color:#fff;padding:10px 18px;border-radius:10px;text-decoration:none">عرض ${r.kind==='credit'?'الإشعار':'الفاتورة'} وطباعتها${r.kind==='credit'?'':' والدفع'}</a></p>
 <p style="color:#666;font-size:12px">الرابط خاص بكم؛ لا تشاركوه. يمكن طباعة الفاتورة أو حفظها PDF من الصفحة نفسها.</p></div>`;
}
export function makeHandler(env,createClientImpl,fetchImpl){
 return async req=>{
  if(req.method==='OPTIONS')return new Response('ok',{headers:cors});if(req.method!=='POST')return json({error:'POST only'},405);
  let body;try{const raw=await req.text();if(raw.length>8000)return json({ok:false,error:'request too large'},413);body=JSON.parse(raw)}catch{return json({ok:false,error:'bad request'},400)}
  const central=createClientImpl(env.SUPABASE_URL,env.SUPABASE_SERVICE_ROLE_KEY,{auth:{persistSession:false,autoRefreshToken:false}});
  const rpc=async(fn,args)=>{const {data,error}=await central.rpc(fn,args);if(error)throw Error(error.message);return data};
  const gw=async(path,opt={})=>{
   if(!env.MOYASAR_SECRET_KEY)throw Error('gateway not configured');
   const r=await fetchImpl(MOYASAR+path,{...opt,headers:{Authorization:'Basic '+btoa(env.MOYASAR_SECRET_KEY+':'),'Content-Type':'application/json',...(opt.headers||{})}});
   const d=await r.json().catch(()=>({}));if(!r.ok)throw Error('gateway error: '+(d.message||r.status));return d;
  };
  // record every payment the gateway reports as paid for this gateway invoice (idempotent on the gateway payment id)
  const settle=async(invId,gid)=>{
   const g=await gw('/invoices/'+encodeURIComponent(gid));let added=0;
   for(const p of g.payments||[]){if(p.status!=='paid'||!(Number(p.amount)>0)||String(p.currency||'SAR').toUpperCase()!=='SAR')continue;
    const r=await rpc('nv_inv_gateway_paid',{p_id:invId,p_payment:String(p.id),p_amount:Number(p.amount)/100,p_method:methodOf(p)});if(!r.dup)added++}
   return {status:g.status,added};
  };
  try{
   // ---- gateway webhook: never trusted by itself ----
   if(body&&body.secret_token!==undefined){
    if(!env.MOYASAR_WEBHOOK_SECRET||String(body.secret_token)!==env.MOYASAR_WEBHOOK_SECRET)return json({ok:false,error:'not allowed'},403);
    const gid=String(body.data?.invoice_id||'');if(!gid)return json({ok:true,ignored:true});
    const inv=await rpc('nv_inv_by_gid',{p_gid:gid});if(!inv)return json({ok:true,ignored:true});
    return json({ok:true,...await settle(inv.id,gid)});
   }
   if(body.action==='send'){
    const sb=createClientImpl(env.SUPABASE_URL,env.SUPABASE_ANON_KEY,{global:{headers:{Authorization:req.headers.get('Authorization')||''}},auth:{persistSession:false}});
    const {data:u}=await sb.auth.getUser();if(!u?.user)return json({ok:false,error:'not allowed'},403);
    const {data:me}=await sb.rpc('nv_me');if(!me?.sys||me.platform===false)return json({ok:false,error:'only the platform owner'},403);
    let base=String(env.SITE_URL||body.base||'').split('#')[0];
    if(!/^https:\/\/[^\s"'<>]+$/.test(base)&&!/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?\//.test(base))throw Error('invalid base');
    const r=await rpc('nv_inv_mail_get',{p_id:String(body.invoice_id||'')});if(!r)throw Error('invalid link');
    const link=base+'#invoice/'+r.token,cc=(r.cc||[]).filter(x=>x&&x!==r.email);
    await sendMail(env,fetchImpl,{to:[r.email],cc,subject:`${r.kind==='credit'?'إشعار دائن':'فاتورة ضريبية'} ${r.no} — ${r.seller}`,html:mailHtml(r,link)});
    await rpc('nv_inv_sent',{p_id:r.id});return json({ok:true,to:r.email,cc});
   }
   const token=String(body.token||'');if(!/^[0-9a-f]{64}$/.test(token))return json({ok:false,error:'invalid link'},400);
   const inv=await rpc('nv_inv_pay_get',{p_token:token});
   if(body.action==='link'){
    if(!inv.gateway)throw Error('gateway off');if(inv.kind!=='invoice'||inv.status==='credited')throw Error('invoice credited');
    if(!(Number(inv.remaining)>0))throw Error('invoice paid');
    const fresh=inv.url&&inv.gid&&Number(inv.pay_amount)===Number(inv.remaining)&&inv.pay_at&&Date.now()-new Date(inv.pay_at).getTime()<24*3600e3;
    if(fresh)return json({ok:true,url:inv.url,reused:true});
    let back=String(env.SITE_URL||body.base||'').split('#')[0];if(!/^https:\/\//.test(back)&&!/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?\//.test(back))throw Error('invalid base');
    back+='#invoice/'+token;
    const g=await gw('/invoices',{method:'POST',body:JSON.stringify({amount:Math.round(Number(inv.remaining)*100),currency:'SAR',description:`${inv.seller} — ${inv.no}`.slice(0,250),
     success_url:back,back_url:back,metadata:{invoice_no:inv.no}})});
    if(!g.id||!g.url)throw Error('gateway error: no payment page');
    await rpc('nv_inv_pay_link',{p_id:inv.id,p_gid:String(g.id),p_url:String(g.url),p_amount:Number(inv.remaining)});
    return json({ok:true,url:g.url});
   }
   if(body.action==='verify'){
    if(!inv.gid)return json({ok:true,status:'none',added:0});
    return json({ok:true,...await settle(inv.id,inv.gid)});
   }
   return json({ok:false,error:'unknown action'},400);
  }catch(e){const m=clean(e);return json({ok:false,error:PUBLIC.find(x=>m.includes(x))||(/mail/.test(m)?'mail failed':'failed')},400)}
 };
}
if(typeof Deno!=='undefined'&&Deno.serve&&!globalThis.__noServe)Deno.serve(makeHandler(Deno.env.toObject(),createClient,fetch));
// NV146: Brevo first; if it fails and a Resend key is also set, Resend is tried before giving up.
async function sendMail(env,fetchImpl,m){
 if(env.BREVO_API_KEY&&env.RESEND_API_KEY){
  try{return await sendMail0(env,fetchImpl,m)}catch(e){
   try{return await sendMail0({...env,BREVO_API_KEY:''},fetchImpl,m)}catch(e2){throw Error(String(e?.message||e)+' | Resend: '+String(e2?.message||e2))}}
 }
 return sendMail0(env,fetchImpl,m);
}
// NV103: one sender for every mail — Brevo (free plan; BREVO_API_KEY, the MAIL_FROM address verified in Brevo → Senders) when set, else Resend.
async function sendMail0(env,fetchImpl,m){
 const from=String(env.MAIL_FROM||'').trim();if(!from)throw Error('mail not configured: MAIL_FROM');
 const cc=(m.cc||[]).filter(x=>x&&!(m.to||[]).includes(x)),att=m.attachments||[];
 if(env.BREVO_API_KEY){
  const x=from.match(/^(.*?)\s*<([^<>\s]+@[^<>\s]+)>$/),sender=x?{name:x[1].replace(/^"|"$/g,'').trim()||'Solvix',email:x[2]}:{name:'Solvix',email:from};
  const r=await fetchImpl(env.BREVO_URL||'https://api.brevo.com/v3/smtp/email',{method:'POST',headers:{'api-key':env.BREVO_API_KEY,'Content-Type':'application/json',accept:'application/json'},
   body:JSON.stringify({sender,to:m.to.map(email=>({email})),...(cc.length?{cc:cc.map(email=>({email}))}:{}),subject:m.subject,htmlContent:m.html,...(att.length?{attachment:att.map(a=>({name:a.filename,content:a.content}))}:{})})});
  const d=await r.json().catch(()=>({}));if(!r.ok)throw Error('Brevo: '+(d.message||d.code||r.status));return d.messageId||'brevo';
 }
 if(!env.RESEND_API_KEY)throw Error('mail not configured: BREVO_API_KEY or RESEND_API_KEY');
 const r=await fetchImpl(env.RESEND_URL||'https://api.resend.com/emails',{method:'POST',headers:{Authorization:`Bearer ${env.RESEND_API_KEY}`,'Content-Type':'application/json'},
  body:JSON.stringify({from,to:m.to,...(cc.length?{cc}:{}),subject:m.subject,html:m.html,...(att.length?{attachments:att}:{})})});
 const d=await r.json().catch(()=>({}));if(!r.ok)throw Error(d.message||'mail delivery failed');return d.id;
}
