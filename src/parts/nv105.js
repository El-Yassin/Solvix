<style id="nv-nv105-css">
/* NV105: no floating help button over the pages — «الدعم الفني» lives in the top bar, the field menu and under the sign-in form */
#sp92Btn{display:none!important}
.sp105-n:empty{display:none}.sp105-n{background:#ef4444;color:#fff;border-radius:999px;font-size:11px;min-width:18px;height:18px;line-height:18px;text-align:center;padding:0 5px;margin-inline-start:4px;display:inline-block}
.sp105-a{display:block;text-align:center;margin-top:14px;font-size:13.5px;font-weight:700;color:#2563eb;text-decoration:none}
body.ft93-x-help [data-sp92-open]{display:none!important}
#cr105{position:fixed;inset:0;z-index:3000;background:rgba(15,23,42,.55);display:flex;align-items:center;justify-content:center;padding:16px}
#cr105 .cr-c{background:#fff;border-radius:16px;max-width:620px;width:100%;max-height:94vh;overflow:auto;box-shadow:0 20px 60px rgba(0,0,0,.3)}
#cr105 .cr-h{background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed);color:#fff;padding:14px 18px;font-weight:800}
#cr105 .cr-b{padding:16px 18px}
#cr105 pre{white-space:pre-wrap;font:14px/1.7 Cairo,Tahoma,sans-serif;background:#f8fafc;border:1px solid #e2e8f0;border-radius:10px;padding:12px;margin:0 0 12px;direction:rtl}
#cr105 .cr-r{display:flex;gap:8px;align-items:center;flex-wrap:wrap;margin:8px 0}
#cr105 .cr-r input{flex:1;min-width:200px;direction:ltr}
#cr105 .cr-f{display:flex;gap:8px;justify-content:flex-end;padding:0 18px 16px}
</style>
<script id="nv-nv105">
/* ---------- the unread count follows the new places ---------- */
{const _b=window.sp92Badge;if(_b)window.sp92Badge=sp92Badge=function(n){_b.apply(this,arguments);document.querySelectorAll('[data-sp92n]').forEach(x=>x.textContent=n||'')}}
/* sign-in pages: a link under the form instead of the floating button */
function sp105Auth(){const f=document.querySelector('.sx-auth form');if(!f||f.parentElement.querySelector('[data-sp105]'))return;
  f.insertAdjacentHTML('afterend','<a href="javascript:void 0" class="sp105-a" data-sp105 data-sp92-open="">🛟 الدعم الفني — تواجه مشكلة في الدخول؟</a>')}
setInterval(sp105Auth,800);addEventListener('hashchange',()=>setTimeout(sp105Auth,150));
/* ---------- NV105: send a new user his sign-in details (WhatsApp / any e-mail) with one fixed welcome message ---------- */
function cr105Link(){return location.origin+location.pathname+location.search+'#login'}
function cr105Text(u){const app=(S.settings&&S.settings.app_name)||'Solvix';
 return `مرحباً ${u.name}،\n\nأهلاً بك في منصة ${app} لحصر الأصول وتوثيقها. تم إنشاء حسابك بصفة: ${u.role}.\n\nرابط الدخول:\n${cr105Link()}\n\nالبريد الإلكتروني: ${u.email}\nكلمة المرور المؤقتة: ${u.pw}\n\nخطوات البدء:\n1) افتح الرابط وسجّل الدخول بالبريد وكلمة المرور.\n2) غيّر كلمة المرور من القائمة ← «تغيير كلمة المرور».\n3) على الجوال: من «تثبيت التطبيق» تضيف المنصة إلى الشاشة الرئيسية.\n\nلأي استفسار استخدم «الدعم الفني» داخل المنصة.\nنتمنى لك عملاً موفقاً.`}
function cr105Phone(v){let d=String(v||'').replace(/[٠-٩]/g,x=>'٠١٢٣٤٥٦٧٨٩'.indexOf(x)).replace(/\D/g,'');if(d.startsWith('00'))d=d.slice(2);if(/^05\d{8}$/.test(d))d='966'+d.slice(1);else if(/^5\d{8}$/.test(d))d='966'+d;return d.length>=9?d:''}
function cr105(u){if(!u||!u.pw)return;document.getElementById('cr105')?.remove();const txt=cr105Text(u),subj=`بيانات دخولك إلى ${(S.settings&&S.settings.app_name)||'Solvix'}`;
 const d=document.createElement('div');d.id='cr105';
 d.innerHTML=`<div class="cr-c" role="dialog" aria-modal="true"><div class="cr-h">📨 إرسال بيانات الدخول إلى ${esc(u.name)}</div><div class="cr-b">
  <pre id="cr105T">${esc(txt)}</pre>
  <div class="cr-r"><input class="form-control" id="cr105P" inputmode="tel" placeholder="رقم الجوال (اختياري) مثل 05xxxxxxxx"><a class="btn btn-success" id="cr105W" target="_blank" rel="noopener">💬 واتساب</a></div>
  <div class="cr-r"><input class="form-control" id="cr105E" type="email" value="${esc(u.email)}" placeholder="أي بريد إلكتروني"><a class="btn btn-primary" id="cr105M">✉️ تطبيق البريد</a><a class="btn btn-outline-primary" id="cr105G" target="_blank" rel="noopener">Gmail</a></div>
  <div class="small text-muted">الرسالة تُفتح جاهزة في واتساب أو في بريدك لترسلها بنفسك إلى أي رقم أو عنوان. كلمة المرور لا تُحفظ في المنصة — أرسلها الآن.</div>
 </div><div class="cr-f"><button type="button" class="btn btn-outline-secondary" id="cr105C">📋 نسخ الرسالة</button><button type="button" class="btn btn-light" id="cr105X">إغلاق</button></div></div>`;
 document.body.appendChild(d);const q=s=>d.querySelector(s);
 const upd=()=>{const ph=cr105Phone(q('#cr105P').value),em=q('#cr105E').value.trim();
  q('#cr105W').href='https://wa.me/'+(ph||'')+'?text='+encodeURIComponent(txt);
  q('#cr105M').href='mailto:'+encodeURIComponent(em)+'?subject='+encodeURIComponent(subj)+'&body='+encodeURIComponent(txt);
  q('#cr105G').href='https://mail.google.com/mail/?view=cm&fs=1&to='+encodeURIComponent(em)+'&su='+encodeURIComponent(subj)+'&body='+encodeURIComponent(txt)};
 q('#cr105P').oninput=upd;q('#cr105E').oninput=upd;upd();
 q('#cr105C').onclick=async e=>{try{await navigator.clipboard.writeText(txt);e.target.textContent='✅ نُسخت'}catch{prompt('انسخ الرسالة:',txt)}};
 q('#cr105X').onclick=()=>d.remove()}
window.cr105=cr105;
</script>
