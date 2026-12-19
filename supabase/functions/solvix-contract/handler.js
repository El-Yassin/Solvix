// NV76 — public contract acceptance. Deploy on the provider project ONLY, WITHOUT JWT verification (the signatory has no account):
//   supabase functions deploy solvix-contract --no-verify-jwt
// Actions (POST JSON): {action:'otp', token} → e-mails a 6-digit code to the signatory; {action:'accept', token, code, name, capacity, hash}.
// The token (64 hex, private link) is the only key; codes are stored hashed, 5 a hour, 5 tries each, 10 minutes (migration 058).
// After acceptance: a confirmation e-mail with the record, then client-manager «contract_activate» (header x-cron-secret) applies the terms.
// Secrets: RESEND_API_KEY, MAIL_FROM, CRON_SECRET, SUPPORT_EMAIL (optional copy of every acceptance), standard SUPABASE_URL / SUPABASE_ANON_KEY / SUPABASE_SERVICE_ROLE_KEY.
import {createClient} from 'jsr:@supabase/supabase-js@2';
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization,apikey,content-type,x-client-info','Access-Control-Allow-Methods':'POST,OPTIONS'};
const json=(x,status=200)=>new Response(JSON.stringify(x),{status,headers:{...cors,'Content-Type':'application/json'}});
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const clean=e=>String(e?.message||e).replace(/sb_secret_[A-Za-z0-9_-]+/g,'[secret]').replace(/eyJ[A-Za-z0-9_.-]{30,}/g,'[token]').slice(0,300);
const PUBLIC=['invalid link','contract not open','contract expired','too many codes','code expired','too many attempts','text changed','signer name required'];
const riyadh=x=>new Date(x).toLocaleString('ar-SA-u-ca-gregory-nu-latn',{timeZone:'Asia/Riyadh',dateStyle:'long',timeStyle:'short'});
export function recordHtml(r){
 return `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9"><h2>تم قبول العقد ${esc(r.no)}</h2>
 <table cellpadding="6" style="border-collapse:collapse;border:1px solid #ddd">
 <tr><td>الموقّع</td><td>${esc(r.accepted_name)}${r.accepted_capacity?' — '+esc(r.accepted_capacity):''}</td></tr>
 <tr><td>البريد المُتحقَّق منه</td><td dir="ltr">${esc(r.signer_email)}</td></tr>
 <tr><td>وقت القبول (الرياض)</td><td>${esc(riyadh(r.accepted_at))}</td></tr>
 <tr><td>عنوان الجهاز</td><td dir="ltr">${esc(r.accepted_ip||'—')}</td></tr>
 <tr><td>بصمة النص (SHA-256)</td><td dir="ltr" style="font-family:monospace;font-size:12px">${esc(r.accepted_hash)}</td></tr>
 <tr><td>الإجمالي شامل الضريبة</td><td>${esc(r.terms?.total)} ريال</td></tr></table>
 <h3>النص المقبول</h3><div style="white-space:pre-wrap;border:1px solid #eee;padding:10px">${esc(r.text_ar)}</div>
 ${r.text_en?`<div dir="ltr" style="white-space:pre-wrap;border:1px solid #eee;padding:10px;margin-top:8px;font-family:Arial">${esc(r.text_en)}</div>`:''}
 <p style="color:#666;font-size:12px">احتفظ بهذه الرسالة؛ هي سجل القبول الإلكتروني. يمكن فتح العقد في أي وقت من الرابط نفسه وطباعته.</p></div>`;
}
export function makeHandler(env,createClientImpl,fetchImpl){
 return async req=>{
  if(req.method==='OPTIONS')return new Response('ok',{headers:cors});if(req.method!=='POST')return json({error:'POST only'},405);
  let body;try{const raw=await req.text();if(raw.length>4000)return json({ok:false,error:'request too large'},413);body=JSON.parse(raw)}catch{return json({ok:false,error:'bad request'},400)}
  const token=String(body.token||'');if(!/^[0-9a-f]{64}$/.test(token))return json({ok:false,error:'invalid link'},400);
  const central=createClientImpl(env.SUPABASE_URL,env.SUPABASE_SERVICE_ROLE_KEY,{auth:{persistSession:false,autoRefreshToken:false}});
  const rpc=async(fn,args)=>{const {data,error}=await central.rpc(fn,args);if(error)throw Error(error.message);return data};
  const mail=(to,subject,html,cc=[])=>sendMail(env,fetchImpl,{to,cc,subject,html});
  try{
   if(body.action==='otp'){
    const r=await rpc('nv_contract_otp',{p_token:token});
    await mail([r.email],`Solvix — رمز قبول العقد ${r.no}`,`<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9"><p>مرحباً ${esc(r.name)}،</p><p>رمز قبول العقد ${esc(r.no)}:</p><p style="font-size:28px;letter-spacing:6px;font-weight:bold" dir="ltr">${esc(r.code)}</p><p>صالح لمدة 10 دقائق. لا تشاركه مع أحد؛ إدخاله يعني توقيعك الإلكتروني على العقد.</p></div>`);
    return json({ok:true,to:String(r.email).replace(/^(.).*(@.*)$/,'$1***$2')});
   }
   if(body.action==='accept'){
    const ip=String(req.headers.get('cf-connecting-ip')||req.headers.get('x-forwarded-for')||req.headers.get('x-real-ip')||'').split(',')[0].trim();
    const ua=String(req.headers.get('user-agent')||'');
    const r=await rpc('nv_contract_accept',{p_token:token,p_code:String(body.code||'').trim(),p_name:String(body.name||''),p_capacity:String(body.capacity||''),p_hash:String(body.hash||''),p_ip:ip,p_ua:ua});
    if(!r.ok)return json({ok:false,error:r.error,left:r.left});
    let mailed=true;try{await mail([r.signer_email],`Solvix — تأكيد قبول العقد ${r.no}`,recordHtml(r),env.SUPPORT_EMAIL?[env.SUPPORT_EMAIL]:[])}catch(e){mailed=false}
    // NV127: a contract made from a client's price request is paid first — its invoice is issued now; the space is prepared after payment (NV128)
    if(r.request_id){let invoice=null,warning=null;try{const d=await rpc('nv_request_contract_done',{p_contract:r.id});invoice=d&&d.invoice}catch(e){warning='تم القبول، وسيصلك رابط الفاتورة من مزوّد الخدمة.'}
     return json({ok:true,accepted:{at:r.accepted_at,name:r.accepted_name,capacity:r.accepted_capacity,hash:r.accepted_hash},mailed,activated:false,invoice,...(warning?{warning}:{})})}
    let activated=false,warning=null;
    try{
     const res=await fetchImpl(`${env.SUPABASE_URL}/functions/v1/client-manager`,{method:'POST',headers:{'Content-Type':'application/json','x-cron-secret':env.CRON_SECRET||'',apikey:env.SUPABASE_ANON_KEY||'',Authorization:`Bearer ${env.SUPABASE_ANON_KEY||''}`},body:JSON.stringify({action:'contract_activate',contract_id:r.id})});
     const d=await res.json().catch(()=>({}));activated=!!d.ok;if(!d.ok)warning=d.error||'activation failed';
    }catch(e){warning=clean(e);await central.rpc('nv_contract_activated',{p_id:r.id,p_error:warning})}
    return json({ok:true,accepted:{at:r.accepted_at,name:r.accepted_name,capacity:r.accepted_capacity,hash:r.accepted_hash},mailed,activated,...(warning?{warning:'تم القبول، وسيكمل مزوّد الخدمة التفعيل.'}:{})});
   }
   return json({ok:false,error:'unknown action'},400);
  }catch(e){const m=clean(e);const pub=PUBLIC.find(x=>m.includes(x));if(!pub)console.error('solvix-contract:',m);
   return json({ok:false,error:pub||mailWhy(m)||'failed'},400)}
 };
}
if(typeof Deno!=='undefined'&&Deno.serve&&!globalThis.__noServe)Deno.serve(makeHandler(Deno.env.toObject(),createClient,fetch));
// NV142: a short, secret-free reason for a mail failure (the full text goes to the function log)
function mailWhy(m){m=String(m||'');
 if(/mail not configured/i.test(m))return 'mail not configured';
 if(/not yet activated|account is (not|under|being)|under review|account (has been )?suspended|account is blocked/i.test(m))return 'mail account not active';
 if(/unrecogni[sz]ed IP|authori[sz]ed IP|IP address/i.test(m))return 'mail ip blocked';
 if(/sender|not verified|verify a domain|domain is not verified|testing emails|own email/i.test(m))return 'mail sender not verified';
 if(/api[- ]?key|unauthori[sz]ed|key not found|invalid key/i.test(m))return 'mail key invalid';
 if(/Brevo|Resend|mail|delivery/i.test(m))return 'mail failed';
 return null}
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
