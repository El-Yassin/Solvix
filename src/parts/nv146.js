<style id="nv146-css">
#mc146{position:fixed;inset:0;z-index:2100;background:#0f172a99;display:grid;place-items:center;padding:16px}
#mc146 .bx{background:#fff;border-radius:16px;max-width:720px;width:100%;max-height:92vh;overflow:auto;padding:22px;direction:rtl;font-family:Cairo,Tahoma,sans-serif;color:#0f172a;box-shadow:0 20px 60px #0006}
#mc146 h3{margin:0 0 4px;font-size:20px}
#mc146 .sub{color:#64748b;font-size:13px;margin-bottom:12px}
#mc146 table{width:100%;border-collapse:collapse;font-size:14px;margin:8px 0}
#mc146 td{border-bottom:1px solid #e2e8f0;padding:8px 6px;vertical-align:top}
#mc146 td:first-child{color:#475569;width:40%}
#mc146 .is{border-radius:12px;padding:12px 14px;margin:8px 0;line-height:1.8;font-size:14px}
#mc146 .is.bad{background:#fef2f2;border:1px solid #fecaca}
#mc146 .is.wrn{background:#fffbeb;border:1px solid #fde68a}
#mc146 .is.good{background:#ecfdf5;border:1px solid #a7f3d0}
#mc146 .is b{display:block;margin-bottom:2px}
#mc146 .is ol{margin:4px 0 0;padding-inline-start:20px}
#mc146 .act{display:flex;gap:8px;flex-wrap:wrap;margin-top:14px}
#mc146 .act button{font:inherit;font-weight:700;border-radius:10px;padding:9px 16px;cursor:pointer;border:1px solid #cbd5e1;background:#fff}
#mc146 .act .pri{background:#2563eb;border-color:#2563eb;color:#fff}
#mc146 .res{margin-top:10px}
#mc146 code{direction:ltr;unicode-bidi:embed;background:#f1f5f9;border-radius:5px;padding:1px 5px;font-size:12px}
</style>
<script id="nv146">
/* NV146: mail check. Asks the Edge Function «solvix-mail» (kind diag) what is set and why mail cannot leave,
   explains each cause with the fix, then sends a test mail and translates the provider's answer. */
const MI146={
 no_from:['لم يُضبط عنوان المُرسِل MAIL_FROM','في Supabase ← Edge Functions ← Secrets أضف MAIL_FROM بصيغة: Solvix <noreply@نطاقك> بعنوان موثَّق لدى مزوّد البريد.'],
 bad_from:['عنوان المُرسِل MAIL_FROM غير صحيح','اكتبه بصيغة: Solvix <noreply@example.com> أو عنواناً فقط.'],
 no_key:['لا يوجد مفتاح لمزوّد البريد','أضف في Secrets المفتاح BREVO_API_KEY (من Brevo ← SMTP & API ← API Keys) أو RESEND_API_KEY.'],
 brevo_key_invalid:['مفتاح Brevo غير صحيح أو محذوف','أنشئ مفتاحاً جديداً من Brevo ← SMTP & API ← API Keys (يبدأ بـ xkeysib-) وضعه في BREVO_API_KEY.'],
 brevo_ip_blocked:['Brevo يرفض الإرسال من خوادم Supabase (حظر عناوين IP)','Brevo ← Security ← Authorised IPs ← أوقف «IP blocking» (عناوين Supabase تتغيّر، فلا يمكن إضافتها واحداً واحداً).'],
 brevo_not_activated:['حساب Brevo غير مفعّل لإرسال الرسائل','هذا هو سبب توقف البريد عادةً: Brevo يراجع الحسابات الجديدة قبل السماح بالإرسال. افتح Brevo ← Help ← Contact support واطلب تفعيل «Transactional emails / SMTP»، وأكمل بيانات الشركة والموقع في الحساب. بعد التفعيل يعمل الإرسال دون أي تعديل في المنصة.'],
 brevo_sender_missing:['عنوان المُرسِل غير مضاف في Brevo','Brevo ← Senders, Domains & Dedicated IPs ← Senders ← Add a sender بنفس عنوان MAIL_FROM، ثم افتح رسالة التأكيد التي تصلك.'],
 brevo_sender_inactive:['عنوان المُرسِل مضاف في Brevo لكنه غير مؤكَّد','افتح رسالة التأكيد من Brevo على هذا العنوان، أو أعد إرسالها من صفحة Senders.'],
 brevo_unreachable:['تعذّر الوصول إلى Brevo','أعد المحاولة بعد قليل؛ إن تكرر فراجع حالة خدمة Brevo.'],
 resend_key_invalid:['مفتاح Resend غير صحيح','أنشئ مفتاحاً من Resend ← API Keys وضعه في RESEND_API_KEY.'],
 resend_domain_missing:['نطاق عنوان المُرسِل غير مضاف في Resend','Resend يرسل فقط من نطاق تملكه وتوثّقه: Resend ← Domains ← Add Domain، ثم أضف سجلات DNS التي يعرضها. لا يمكن الإرسال من Gmail عبر Resend.'],
 resend_domain_unverified:['نطاق المُرسِل لم يُوثَّق بعد في Resend','أكمل سجلات DNS في Resend ← Domains حتى تصبح الحالة Verified.'],
 resend_unreachable:['تعذّر الوصول إلى Resend','أعد المحاولة بعد قليل.'],
 resend_restricted:['مفتاح Resend للإرسال فقط','لا يمكن فحص النطاق به، لكنه صالح للإرسال. سيظهر السبب الحقيقي عند إرسال رسالة تجريبية.'],
 free_from:['عنوان المُرسِل بريد مجاني (Gmail أو غيره)','يعمل مع Brevo بعد توثيقه، لكن الرسائل قد تذهب إلى «غير المرغوب». الأفضل عنوان على نطاق شركتك.'],
 free_from_resend:['Resend لا يرسل من بريد مجاني','استخدم عنواناً على نطاق تملكه وموثَّق في Resend، أو استخدم Brevo.'],
 no_cron:['لم يُضبط CRON_SECRET','تذكيرات الاشتراك والتقرير الأسبوعي الآلية لن تعمل حتى يُضاف (اختياري لبقية الرسائل).']
};
function mailWhy146(m){m=String(m||'');
 if(/MAIL_FROM/.test(m)&&/not (configured|set)/.test(m))return 'لم يُضبط عنوان المُرسِل MAIL_FROM أو مفتاح مزوّد البريد في Supabase ← Edge Functions ← Secrets.';
 if(/not yet activated|not activated|account.*(suspend|review|blocked)/i.test(m))return MI146.brevo_not_activated[0]+'. '+MI146.brevo_not_activated[1];
 if(/unrecogni[sz]ed ip|authori[sz]ed ip/i.test(m))return MI146.brevo_ip_blocked[0]+'. '+MI146.brevo_ip_blocked[1];
 if(/sender.*(not|in)valid|not a valid sender|sender .*not (verified|validated)/i.test(m))return MI146.brevo_sender_missing[0]+'. '+MI146.brevo_sender_missing[1];
 if(/key not found|api key is invalid|unauthori[sz]ed|invalid api key/i.test(m))return 'مفتاح مزوّد البريد غير صحيح. أنشئ مفتاحاً جديداً وضعه في Secrets.';
 if(/domain is not verified|verify a domain|testing emails to your own/i.test(m))return MI146.resend_domain_missing[0]+'. '+MI146.resend_domain_missing[1];
 if(/no recipients/i.test(m))return 'لا يوجد مستلمون: اكتب «بريد المستلمين» في الإعدادات العامة واحفظ.';
 if(/wait 10 minutes/i.test(m))return 'أُرسلت رسالة قبل أقل من 10 دقائق؛ انتظر قليلاً ثم أعد المحاولة.';
 if(/not allowed/i.test(m))return 'حسابك لا يملك صلاحية «الإعدادات» لإرسال رسالة تجريبية.';
 if(/Failed to send a request|FunctionsFetchError|Failed to fetch|not found|404/i.test(m))return 'دالة البريد solvix-mail غير منشورة في هذا المشروع على Supabase. انشرها من Edge Functions ثم أعد المحاولة.';
 return 'تعذّر الإرسال: '+m}
async function mail146Call(body){const c=await Cloud.sb();const {data,error}=await c.functions.invoke('solvix-mail',{body});
 if(error){let msg=error.message||String(error);try{const j=await error.context.json();if(j&&j.error)msg=j.error}catch(e){}throw Error(msg)}return data}
function mail146Row(l,v,ok){return '<tr><td>'+esc(l)+'</td><td>'+(ok===true?'✅ ':ok===false?'❌ ':'')+v+'</td></tr>'}
function mail146Draw(d){
 const host=(()=>{try{return new URL(Cloud.cfg().url).host}catch(e){return ''}})(),site=typeof land58On==='function'&&land58On();
 const b=d.brevo,r=d.resend,R=[];
 R.push(mail146Row('المشروع',esc(host)+(site?' — مشروع الموقع (العقود، الفواتير، رموز الدخول، طلبات الأسعار)':' — مشروع العميل (تقارير المباني والتذكيرات)')));
 R.push(mail146Row('عنوان المُرسِل MAIL_FROM',d.from?'<code>'+esc(d.from)+'</code>':'غير مضبوط',!!d.from&&d.from_ok));
 R.push(mail146Row('مزوّد البريد',d.provider==='brevo'?'Brevo'+(d.fallback?' (و Resend احتياطي)':''):d.provider==='resend'?'Resend':'لا يوجد',!!d.provider));
 if(b){R.push(mail146Row('مفتاح Brevo',b.status===200?'صحيح — الحساب '+esc(b.account||'')+(b.plan?' ('+esc(b.plan)+')':''):'مرفوض: '+esc(b.err||b.status),b.status===200));
  if(b.status===200){R.push(mail146Row('تفعيل الإرسال في Brevo',b.relay===false?'غير مفعّل':b.relay?'مفعّل':'غير معروف',b.relay===false?false:b.relay?true:undefined));
   R.push(mail146Row('المُرسِل في Brevo',b.sender==='active'?'موثَّق':b.sender==='inactive'?'مضاف وغير مؤكَّد':'غير مضاف'+((b.senders||[]).length?' (المضاف: '+esc(b.senders.map(s=>s.email).join('، '))+')':''),b.sender==='active'))}}
 if(r){R.push(mail146Row('مفتاح Resend',r.status===200?'صحيح':r.restricted?'للإرسال فقط':'مرفوض: '+esc(r.err||r.status),r.status===200||r.restricted?true:false));
  if(r.status===200)R.push(mail146Row('نطاق المُرسِل في Resend',esc(d.domain||'')+' — '+(r.domain==='verified'?'موثَّق':r.domain==='missing'?'غير مضاف':esc(r.domain)),r.domain==='verified'))}
 R.push(mail146Row('التذكيرات الآلية CRON_SECRET',d.cron?'مضبوط':'غير مضبوط',d.cron?true:undefined));
 const iss=(d.issues||[]).map(k=>MI146[k]?'<div class="is bad"><b>❌ '+esc(MI146[k][0])+'</b>'+esc(MI146[k][1])+'</div>':'').join('');
 const wr=(d.warn||[]).map(k=>MI146[k]?'<div class="is wrn"><b>⚠️ '+esc(MI146[k][0])+'</b>'+esc(MI146[k][1])+'</div>':'').join('');
 return '<table>'+R.join('')+'</table>'+(d.ok?'<div class="is good"><b>✅ الإعدادات سليمة</b>أرسل رسالة تجريبية للتأكد من الوصول.</div>':iss)+wr}
async function mailCheck146(){
 document.getElementById('mc146')?.remove();
 const o=document.createElement('div');o.id='mc146';o.innerHTML='<div class="bx" role="dialog" aria-modal="true" aria-labelledby="mc146t"><h3 id="mc146t">🩺 فحص البريد</h3><div class="sub">يفحص إعدادات إرسال البريد في هذا المشروع ويوضح سبب أي مشكلة. لا يعرض أي مفتاح.</div><div id="mc146b">⏳ جارٍ الفحص…</div><div class="res" id="mc146r"></div><div class="act"><button class="pri" id="mc146send">📨 إرسال رسالة تجريبية</button><button id="mc146again">🔄 إعادة الفحص</button><button id="mc146x">إغلاق</button></div></div>';
 document.body.appendChild(o);
 const close=()=>o.remove();o.onclick=e=>{if(e.target===o)close()};o.querySelector('#mc146x').onclick=close;
 o.addEventListener('keydown',e=>{if(e.key==='Escape')close()});
 const run=async()=>{const b=o.querySelector('#mc146b');b.innerHTML='⏳ جارٍ الفحص…';
  try{const d=await mail146Call({kind:'diag'});b.innerHTML=mail146Draw(d);o.dataset.ok=d.ok?'1':'0'}
  catch(e){const m=String(e.message||e);b.innerHTML=/unknown kind/i.test(m)?'<div class="is wrn"><b>⚠️ دالة البريد في هذا المشروع قديمة</b>انشر النسخة الجديدة من solvix-mail في Supabase ← Edge Functions ليعمل الفحص. يمكنك إرسال رسالة تجريبية الآن.</div>':'<div class="is bad"><b>❌ تعذّر الفحص</b>'+esc(mailWhy146(m))+'</div>'}};
 o.querySelector('#mc146again').onclick=run;
 o.querySelector('#mc146send').onclick=async ev=>{const bt=ev.currentTarget,r=o.querySelector('#mc146r');bt.disabled=true;r.innerHTML='⏳ جارٍ الإرسال…';
  try{const d=await mail146Call({kind:'test'});r.innerHTML='<div class="is good"><b>✅ أُرسلت الرسالة</b>إلى: '+esc(((d&&d.to)||[]).join('، '))+'. إن لم تصل خلال دقائق فراجع مجلد «غير المرغوب».</div>'}
  catch(e){r.innerHTML='<div class="is bad"><b>❌ لم تُرسل الرسالة</b>'+esc(mailWhy146(e.message||e))+'<div style="color:#64748b;font-size:12px;margin-top:4px;direction:ltr;text-align:left">'+esc(String(e.message||e))+'</div></div>'}
  finally{bt.disabled=false}};
 run();
}
window.mailCheck146=mailCheck146;
testMail=mailCheck146;
/* a card in «إدارة النظام» too */
{const _vSystem146=vSystem;vSystem=async function(){const h=location.hash;const r=await _vSystem146.apply(this,arguments);
 setTimeout(()=>{if(location.hash!==h||!isSys()||!Cloud.on||document.getElementById('mc146Card'))return;const at=document.getElementById('nt106Box')||document.getElementById('schemaBox')||document.getElementById('documentSettings45');if(!at)return;
  at.insertAdjacentHTML('beforebegin','<div class="card mb-3" id="mc146Card"><div class="card-body d-flex flex-wrap gap-2 align-items-center justify-content-between"><div><b>📧 البريد الإلكتروني</b><div class="text-secondary small">افحص سبب عدم وصول الرسائل (العقود، الفواتير، رموز الدخول، التقارير) وأرسل رسالة تجريبية.</div></div><button type="button" class="btn btn-primary btn-sm" onclick="mailCheck146()">🩺 فحص البريد</button></div></div>')},60);return r}}
</script>
