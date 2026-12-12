<script id="nv-nv65">
/* NV65 — alerts and reports (migration 054, Edge Function solvix-mail).
   1) upload errors in «المتابعة المباشرة»: the heartbeat (ping56) carries the last upload error (err65), the live page lists every
      supervisor whose phone cannot upload, since when and why (explained in Arabic by errText65);
   2) a new customer request from the front page triggers the solvix-mail kind "lead" (the server mails it once to the Admins + contact e-mail);
   3) the weekly progress report: settings card «التقرير الأسبوعي بالبريد» (S.settings.report {weekly, day, to}), «أرسل التقرير الآن»
      (kind "weekly_now"), and a daily call from a management device (kind "weekly", the server sends only when due). */
window.SCHEMA_EXPECT=(window.SCHEMA_EXPECT||[]).concat([{m:'054',name:'تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي'}]);
/* (1) the last upload error of this phone (network problems are not reported: the phone is simply offline) */
function err65(){try{const e=Cloud.err;if(!e)return '';const m=String(e.message||e);if(/fetch|network|Load failed|timeout|offline|ERR_/i.test(m))return '';return m.slice(0,300)}catch(e){return ''}}
function errText65(m){m=String(m||'');
  if(/reverted to a draft/i.test(m))return 'أصل مُرسل فُرّغ على الجوال — يُصلح تلقائياً بعد «تحديث الآن» إلى NV63 أو أحدث.';
  if(/subscription|read only|اشتراك/i.test(m))return 'الاشتراك منتهٍ: النظام للقراءة فقط حتى التجديد.';
  if(/JWT|expired|refresh token|not signed/i.test(m))return 'انتهت جلسة الدخول على الجوال — يسجل المشرف الدخول من جديد.';
  if(/schema cache|Could not find|does not exist/i.test(m))return 'قاعدة البيانات تحتاج تحديثاً (شغّل آخر ملف ترقية).';
  if(/42501|not allowed|row-level|permission/i.test(m))return 'صلاحية مرفوضة لهذا المشرف على هذا السجل.';
  if(/SOLVIX_CONFLICT/i.test(m))return 'تعارض مع تعديل آخر — يفتح المشرف «تعارضات المزامنة».';
  if(/limit/i.test(m))return 'تجاوز حد الاشتراك (عدد الأصول أو المباني).';
  return ''}
/* (3) settings card */
const DAYS65=['الأحد','الإثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت'];
function report65(){const r=S.settings.report||{};return {weekly:!!r.weekly,day:Number.isInteger(+r.day)&&+r.day>=0&&+r.day<=6?+r.day:0,to:String(r.to||'')}}
{const _vSettings65=vSettings;vSettings=function(){const h=location.hash;const r=_vSettings65.apply(this,arguments);
  if(location.hash!==h||!$('#aiCard')||$('#rp65Card'))return r;const c=report65();
  ($('#lp58Card')||$('#aiCard')).insertAdjacentHTML('afterend',`<div class="mb-3 p-3 border rounded-3 bg-body-tertiary" id="rp65Card"><b class="d-block mb-1"><i class="bi bi-envelope-paper me-1 text-primary"></i>التقرير الأسبوعي بالبريد</b>
   <div class="form-text mt-0 mb-2">ملخص أسبوعي لمالك المشروع ومدير المشروع: نسبة إنجاز المباني، أصول الأسبوع مقارنة بالسابق، تعذّر الوصول، ما ينتظر المراجعة، وإنتاج كل مشرف. يُرسل عبر خدمة البريد (solvix-mail) مرة واحدة في اليوم المختار.</div>
   <div class="row g-2 align-items-end"><div class="col-md-4"><div class="form-check"><input class="form-check-input" type="checkbox" id="rp_on" ${c.weekly?'checked':''}><label class="form-check-label small" for="rp_on">إرسال التقرير أسبوعياً</label></div></div>
    <div class="col-md-3"><label class="form-label small mb-0" for="rp_day">يوم الإرسال</label><select id="rp_day" class="form-select form-select-sm">${DAYS65.map((d,i)=>`<option value="${i}" ${c.day===i?'selected':''}>${d}</option>`).join('')}</select></div>
    <div class="col-md-5"><label class="form-label small mb-0" for="rp_to">إرسال أيضاً إلى (اختياري)</label><input id="rp_to" class="form-control form-control-sm" dir="ltr" maxlength="400" placeholder="a@x.com, b@y.com" value="${esc(c.to)}"></div></div>
   ${Cloud.on?'<button type="button" class="btn btn-sm btn-outline-primary mt-2" id="rpNow"><i class="bi bi-send me-1"></i>أرسل التقرير الآن</button><span class="small ms-2" id="rpMsg"></span>':''}</div>`);
  if($('#rpNow'))$('#rpNow').onclick=async()=>{const b=$('#rpNow'),m=$('#rpMsg');b.disabled=true;m.className='small ms-2 text-muted';m.textContent='جارٍ الإرسال…';
    try{const cl=await Cloud.sb();const {data,error}=await cl.functions.invoke('solvix-mail',{body:{kind:'weekly_now'}});let msg=data&&data.error;
      if(error){try{const j=await error.context.json();msg=j.error}catch(e){msg=msg||error.message}}
      if(msg)throw new Error(msg);m.className='small ms-2 text-success';m.textContent='أُرسل إلى: '+((data.to||[]).join('، '))}
    catch(e){const t=e.message||String(e);m.className='small ms-2 text-danger';m.textContent=/wait 10/.test(t)?'أُرسل قبل قليل — أعد المحاولة بعد 10 دقائق.':/no recipients/.test(t)?'لا يوجد مستلم: أضف بريد مالك المشروع أو «إرسال أيضاً إلى».':/RESEND|MAIL_FROM|Failed to send|not found|404/i.test(t)?'خدمة البريد غير منشورة أو غير مضبوطة (solvix-mail).':'تعذر الإرسال: '+t}
    finally{b.disabled=false}};
  const f=$('#f'),prev=f.onsubmit;f.onsubmit=e=>{const to=$('#rp_to').value.split(/[,;\s]+/).map(x=>x.trim().toLowerCase()).filter(Boolean);
    if(to.some(x=>!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(x))){e.preventDefault();return alert('بريد غير صحيح في «إرسال أيضاً إلى».')}
    const n={weekly:$('#rp_on').checked,day:+$('#rp_day').value,to:to.join(', ')};if(n.weekly||S.settings.report)S.settings.report=n;return prev.call(f,e)};return r}}
/* once a day from a management device: the server sends this week's report only when it is due */
function weekly65(){try{if(!Cloud.on||!Cloud.role||Cloud.role==='tech'||!report65().weekly)return;const k='nv65_wk_'+Cloud.scope()+'_'+new Date().toISOString().slice(0,10);
  if(localStorage.getItem(k))return;localStorage.setItem(k,'1');Cloud.sb().then(c=>c.functions.invoke('solvix-mail',{body:{kind:'weekly'}})).catch(()=>{})}catch(e){}}
setTimeout(weekly65,9000);
</script>
