// Pure helpers, shared by the Edge function and local tests. No secret is returned to a browser.
export const esc = (s) => String(s ?? '').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export const isMail = s => typeof s==='string' && s.length<=254 && /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(s) && !s.endsWith('@novaro.local');
export function ccList(value,primary='') {
 const list=Array.isArray(value)?value:String(value||'').split(/[,;\s،]+/);
 const result=[...new Set(list.map(x=>String(x).trim().toLowerCase()).filter(Boolean))].filter(x=>x!==primary.toLowerCase());
 if(result.length>20||result.some(x=>!isMail(x)))throw Error('تحقق من عناوين CC؛ الحد الأقصى 20 عنواناً.');return result;
}
export function projectUrl(raw) {
 const u=new URL(String(raw));
 if(u.protocol!=='https:'||u.username||u.password||u.port||!/^[-a-z0-9]+\.supabase\.co$/.test(u.hostname)||!['','/'].includes(u.pathname)||u.search||u.hash)throw Error('استخدم رابط مشروع Supabase الرسمي فقط.');
 return u.origin;
}
export function portalUrl(raw) {
 const u=new URL(String(raw));if(u.protocol!=='https:'||u.username||u.password)throw Error('رابط المنصة يجب أن يبدأ بـ HTTPS.');
 u.hash='';u.search='';return u.toString();
}
export function isPublicKey(key) {
 if(/^sb_publishable_[A-Za-z0-9_-]+$/.test(key))return true;
 try{return JSON.parse(atob(key.split('.')[1].replace(/-/g,'+').replace(/_/g,'/'))).role==='anon'}catch{return false}
}
export function isServiceKey(key) {
 if(/^sb_secret_[A-Za-z0-9_-]+$/.test(key))return true;
 try{return JSON.parse(atob(key.split('.')[1].replace(/-/g,'+').replace(/_/g,'/'))).role==='service_role'}catch{return false}
}
// parts of the platform a client may buy (NV75). null = every part (older clients); an object = only the keys set to true.
export const MODULES=['ai','recon','live','reports','analytics','map','projects'];
export function modulesInput(raw){
 if(raw==null||raw==='')return null;if(typeof raw!=='object'||Array.isArray(raw))throw Error('أجزاء المنصة غير صحيحة.');
 const x={};for(const k of MODULES)if(k in raw)x[k]=raw[k]===true;return x;
}
// NV81: logos of the client, its consultant and the project owner (data URLs of small PNG / JPEG / WebP images) and their names
export function logosInput(raw) {
 if(raw==null)return null;if(typeof raw!=='object'||Array.isArray(raw))throw Error('الشعارات غير صحيحة.');
 const out={},names={};
 for(const k of ['client','consultant','owner']){const v=raw[k];if(v==null||v===''){out[k]=null;continue}
  if(typeof v!=='string'||v.length>200000||!/^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$/.test(v))throw Error('الشعار يجب أن يكون صورة PNG أو JPEG صغيرة.');out[k]=v}
 for(const k of ['client','consultant','owner']){const v=String(raw.names?.[k]??'').trim();if(v.length>120)throw Error('اسم الجهة أطول من 120 حرفاً.');if(v)names[k]=v}
 out.names=names;return out;
}
// NV135: trial windows are calculated by the provider server, never by the browser.
export const TRIAL_DAYS=7, TRIAL_DAY_MS=86400000;
export function initialTrial(now=Date.now()) {
 return {starts_at:new Date(now).toISOString(),ends_at:new Date(now+TRIAL_DAYS*TRIAL_DAY_MS).toISOString(),grace_days:0};
}
export function trialExtension(c,days,now=Date.now()) {
 if(c.plan!=='trial'||!c.provisioned_at||c.status!=='active'||(c.stage&&c.stage!=='work'))throw Error('التمديد متاح فقط لتجربة مفعلة، وليس لاشتراك مدفوع أو مغلق.');
 if(!Number.isInteger(days)||days<1||days>90)throw Error('اختر عدد أيام التمديد من 1 إلى 90.');
 const end=Date.parse(c.ends_at||''),start=Date.parse(c.starts_at||'');
 if(!Number.isFinite(end)||!Number.isFinite(start))throw Error('التجربة الحالية بلا تواريخ صحيحة؛ راجع إعداد الاشتراك.');
 return {ends_at:new Date(Math.max(end,now)+days*TRIAL_DAY_MS).toISOString(),grace_days:0};
}
export function clientInput(raw,create=false) {
 const x={};for(const k of ['name','contact_name','email','plan'])x[k]=String(raw[k]||'').trim();x.email=x.email.toLowerCase();
 if(!x.name||!x.contact_name||x.name.length>200||x.contact_name.length>200||!isMail(x.email))throw Error('اسم العميل والمسؤول والبريد الصحيح مطلوبة.');
 if(!['trial','quarterly','half','yearly','custom'].includes(x.plan))throw Error('الباقة غير صحيحة.');
 x.cc=ccList(raw.cc,x.email);x.portal_url=portalUrl(raw.portal_url);
 for(const k of ['starts_at','ends_at']){x[k]=raw[k]?new Date(raw[k]).toISOString():null}
 if(x.starts_at&&x.ends_at&&x.ends_at<x.starts_at)throw Error('تاريخ انتهاء الاشتراك يسبق بدايته.');
 x.grace_days=Number(raw.grace_days??7);if(!Number.isInteger(x.grace_days)||x.grace_days<0||x.grace_days>90)throw Error('أيام السماح من 0 إلى 90.');
 for(const k of ['max_schools','max_field','max_staff','max_assets','max_projects','max_client']){x[k]=raw[k]===''||raw[k]==null?null:Number(raw[k]);if(x[k]!=null&&(!Number.isSafeInteger(x[k])||x[k]<0))throw Error('الحدود يجب أن تكون أعداداً صحيحة غير سالبة.');}
 x.modules=modulesInput(raw.modules);
 x.signoff=raw.signoff===true;
 if(raw.logos!==undefined)x.logos=logosInput(raw.logos);
 // NV83: stage of the project — work / view (read-only rental until ends_at) / closed (handed over)
 if(raw.stage!==undefined){x.stage=String(raw.stage||'work');if(!['work','view','closed'].includes(x.stage))throw Error('مرحلة المشروع غير صحيحة.');x.closed_note=String(raw.closed_note||'').trim().slice(0,500);
  if(x.stage==='view'&&!x.ends_at)throw Error('حدد تاريخ انتهاء فترة العرض في «انتهاء الاشتراك».');}
 if(create){x.project_url=projectUrl(raw.project_url);x.publishable_key=String(raw.publishable_key||'').trim();if(!isPublicKey(x.publishable_key))throw Error('مفتاح الربط العام غير صحيح؛ لا تضع المفتاح السري في حقل المفتاح العام.');if(x.max_staff===0)throw Error('يلزم حساب إدارة واحد على الأقل لمالك العميل.');}
 return x;
}
export function clientLink(c) {
 const u=new URL(c.portal_url);u.search='';u.hash='login';u.searchParams.set('project',btoa(JSON.stringify({url:c.project_url,key:c.publishable_key})));return u.toString();
}
const bytesTo64=a=>btoa(String.fromCharCode(...a));
const from64=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0));
async function aesKey(encoded) {const a=from64(encoded);if(a.length!==32)throw Error('CLIENTS_ENCRYPTION_KEY must encode exactly 32 bytes');return crypto.subtle.importKey('raw',a,'AES-GCM',false,['encrypt','decrypt']);}
export async function encryptCredential(secret,key,id) {
 const iv=crypto.getRandomValues(new Uint8Array(12));const data=await crypto.subtle.encrypt({name:'AES-GCM',iv,additionalData:new TextEncoder().encode(id)},await aesKey(key),new TextEncoder().encode(secret));
 return {iv:bytesTo64(iv),data:bytesTo64(new Uint8Array(data))};
}
export async function decryptCredential(cipher,key,id) {
 const data=await crypto.subtle.decrypt({name:'AES-GCM',iv:from64(cipher.iv),additionalData:new TextEncoder().encode(id)},await aesKey(key),from64(cipher.data));return new TextDecoder().decode(data);
}
export function password() {return 'Sx!'+bytesTo64(crypto.getRandomValues(new Uint8Array(18))).replace(/[+/=]/g,'A')+'9';}
const date=x=>x?new Date(x).toLocaleDateString('ar-SA-u-ca-gregory-nu-latn',{timeZone:'Asia/Riyadh'}):'غير محدد';
const cap=x=>x==null?'بلا حد':String(x);
export function subscriptionHtml(c) {
 const plans={trial:'تجريبية',quarterly:'ربع سنوية',half:'نصف سنوية',yearly:'سنوية',custom:'خاصة'};
 const days=c.starts_at&&c.ends_at?Math.ceil((new Date(c.ends_at)-new Date(c.starts_at))/864e5):null;
 const users=c.max_field==null||c.max_staff==null?null:c.max_field+c.max_staff;
 return `<table cellpadding="7" style="border-collapse:collapse;border:1px solid #ddd"><tr><td>العميل</td><td>${esc(c.name)}</td></tr><tr><td>المسؤول</td><td>${esc(c.contact_name)}</td></tr><tr><td>الباقة</td><td>${esc(plans[c.plan]||c.plan)}</td></tr><tr><td>بداية الاشتراك</td><td>${esc(date(c.starts_at))}</td></tr><tr><td>انتهاء الاشتراك</td><td>${esc(date(c.ends_at))}</td></tr><tr><td>مدة الاشتراك</td><td>${days==null?'غير محددة':days+' يوم'}</td></tr><tr><td>فترة السماح</td><td>${esc(c.grace_days)} أيام</td></tr><tr><td>إجمالي المستخدمين</td><td>${cap(users)}</td></tr><tr><td>حسابات الإدارة</td><td>${cap(c.max_staff)}</td></tr><tr><td>مشرفو الميدان</td><td>${cap(c.max_field)}</td></tr><tr><td>المباني</td><td>${cap(c.max_schools)}</td></tr><tr><td>الأصول</td><td>${cap(c.max_assets)}</td></tr></table>`;
}
export function welcomeHtml(c,pw=null) {
 return `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9"><h2>مرحباً بك في Solvix</h2><p>أهلاً ${esc(c.contact_name)}، تم تجهيز حساب ${esc(c.name)}.</p><p><a href="${esc(clientLink(c))}">الدخول إلى منصة Solvix</a></p>${pw?`<p>البريد: <b dir="ltr">${esc(c.email)}</b><br>كلمة المرور الأولية: <b dir="ltr">${esc(pw)}</b></p><p>يرجى تغيير كلمة المرور بعد تسجيل الدخول من قائمة حسابك.</p>`:'<p>أُرسلت بيانات الدخول في رسالة مستقلة إلى صاحب الحساب فقط.</p>'}${subscriptionHtml(c)}</div>`;
}
// NV146: Brevo first; if it fails and a Resend key is also set, Resend is tried before giving up.
export async function sendMail(env,fetchImpl,m){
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

// NV108: password reset codes (6 digits from the crypto RNG; stored as SHA-256 of code + salt)
export const pwCode=()=>{const a=new Uint32Array(1);crypto.getRandomValues(a);return String(a[0]%1000000).padStart(6,'0')};
export const sha256hex=async s=>[...new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s)))].map(b=>b.toString(16).padStart(2,'0')).join('');
export const pwMailHtml=(project,code,minutes)=>`<div dir="rtl" style="font-family:Tahoma,Arial,sans-serif;max-width:520px;margin:auto;color:#0f172a">
<h2 style="color:#1e3a8a">رمز استعادة كلمة المرور</h2><p>طُلب تعيين كلمة مرور جديدة لحسابك في <b>${esc(project)}</b> على منصة Solvix.</p>
<p style="font-size:32px;font-weight:bold;letter-spacing:8px;background:#eef2ff;border-radius:12px;padding:14px;text-align:center;direction:ltr">${esc(code)}</p>
<p>اكتب هذا الرمز في صفحة «استعادة كلمة المرور» مع كلمة المرور الجديدة. الرمز صالح ${minutes} دقيقة ولمرة واحدة.</p>
<p style="color:#64748b;font-size:13px">إن لم تطلب ذلك فتجاهل هذه الرسالة؛ كلمة مرورك الحالية لم تتغير.</p></div>`;
