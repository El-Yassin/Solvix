<style id="nv-nv103-css">
#pw103{position:fixed;inset:0;z-index:3000;background:rgba(15,23,42,.55);display:flex;align-items:center;justify-content:center;padding:16px}
#pw103 .pw-c{background:#fff;border-radius:16px;max-width:520px;width:100%;box-shadow:0 20px 60px rgba(0,0,0,.3);overflow:hidden}
#pw103 .pw-h{background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed);color:#fff;padding:14px 18px;font-weight:800}
#pw103 .pw-b{padding:16px 18px}
#pw103 .pw-r{display:flex;gap:8px;align-items:center;margin:8px 0}
#pw103 .pw-r b{min-width:96px;font-size:13px;color:#475569}
#pw103 .pw-v{flex:1;direction:ltr;text-align:left;font-family:ui-monospace,Menlo,Consolas,monospace;background:#f1f5f9;border:1px solid #e2e8f0;border-radius:8px;padding:7px 10px;word-break:break-all;font-size:14px}
#pw103 .pw-v.pw{font-size:18px;font-weight:800;letter-spacing:1px;color:#0f172a}
#pw103 .pw-w{background:#fff7ed;border:1px solid #fed7aa;color:#9a3412;border-radius:10px;padding:8px 10px;font-size:13px;margin-top:10px}
#pw103 .pw-f{display:flex;flex-wrap:wrap;gap:8px;padding:0 18px 16px}
</style>
<script id="nv-nv103">
/* NV103: the client's sign-in details are shown once to the platform owner after provisioning / «إعادة إرسال الدخول»,
   so the client can start even when the e-mail did not go out. The password is never stored by the page. */
function pw103(r){
 if(!r||!r.password)return false;
 document.getElementById('pw103')?.remove();
 const mail=r.sent===false?`<div class="pw-w">⚠️ لم يُرسل البريد: ${esc(r.error||'')}<br>أرسل البيانات للعميل بنفسك من الأزرار بالأسفل.</div>`:'<div class="pw-w" style="background:#f0fdf4;border-color:#bbf7d0;color:#166534">✅ أُرسلت البيانات إلى بريد العميل أيضاً.</div>';
 const txt=`بيانات دخول Solvix\nالرابط: ${r.login_url||''}\nالبريد: ${r.login_email||''}\nكلمة المرور: ${r.password}\nيرجى تغيير كلمة المرور بعد أول دخول (القائمة ← تغيير كلمة المرور).`;
 const d=document.createElement('div');d.id='pw103';
 d.innerHTML=`<div class="pw-c" role="dialog" aria-modal="true"><div class="pw-h">🔑 بيانات دخول العميل</div><div class="pw-b">
  <div class="pw-r"><b>رابط الدخول</b><div class="pw-v" data-pw="url">${esc(r.login_url||'')}</div></div>
  <div class="pw-r"><b>البريد</b><div class="pw-v" data-pw="email">${esc(r.login_email||'')}</div></div>
  <div class="pw-r"><b>كلمة المرور</b><div class="pw-v pw" data-pw="password">${esc(r.password)}</div></div>
  ${mail}
  <div class="pw-w" style="background:#f8fafc;border-color:#e2e8f0;color:#334155">تظهر كلمة المرور هنا مرة واحدة فقط ولا تُحفظ في المنصة. لو ضاعت اضغط «إعادة إرسال الدخول وتغيير كلمة المرور» لإنشاء كلمة جديدة.</div>
 </div><div class="pw-f"><button type="button" class="btn btn-primary" data-pw103="copy">📋 نسخ البيانات</button>
  <a class="btn btn-success" target="_blank" rel="noopener" data-pw103="wa" href="https://wa.me/?text=${encodeURIComponent(txt)}">💬 إرسال واتساب</a>
  <button type="button" class="btn btn-outline-secondary" data-pw103="close">إغلاق</button></div></div>`;
 document.body.appendChild(d);
 d.querySelector('[data-pw103=copy]').onclick=async e=>{try{await navigator.clipboard.writeText(txt);e.target.textContent='✅ تم النسخ'}catch{prompt('انسخ البيانات:',txt)}};
 d.querySelector('[data-pw103=close]').onclick=()=>d.remove();
 return true;
}
window.pw103=pw103;
</script>
