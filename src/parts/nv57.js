<script id="nv-nv57">
/* NV57 — «حذف الاشتراك وكل بياناته» in the subscription card of «إدارة النظام» (system Admin only, cloud only).
   1) everything waiting on this device is sent first (Cloud.sync), so nothing deleted comes back;
   2) nv_project_reset(confirm, settings) (migration 052) deletes the data in one transaction;
   3) the photos in the bucket nv-photos are removed through the storage API (all unreferenced now), 100 at a time;
   4) the copies on this device are cleared and the page reloads. The typed confirmation is the customer's name (or «حذف» when it is empty). */
window.SCHEMA_EXPECT=(window.SCHEMA_EXPECT||[]).concat([{m:'052',name:'حذف الاشتراك وكل بياناته'}]);
async function photosPurge57(say){const c=await Cloud.sb(),B=c.storage.from('nv-photos');let removed=0,failed=0,round=0;
  if(typeof B.list!=='function'||typeof B.remove!=='function')return {removed,failed,skipped:true};
  while(round++<200){const {data,error}=await B.list('',{limit:1000,offset:0,sortBy:{column:'name',order:'asc'}});if(error)throw new Error(error.message);
    const names=(data||[]).map(o=>o.name).filter(n=>n&&!n.endsWith('/')&&n!=='.emptyFolderPlaceholder');if(!names.length)break;
    let gone=0;for(let i=0;i<names.length;i+=100){const part=names.slice(i,i+100);const r=await B.remove(part);if(r.error){failed+=part.length}else{const n=(r.data||[]).length||part.length;removed+=n;gone+=n}say&&say(`حذف الصور… ${removed}`)}
    if(!gone)break}
  return {removed,failed}}
function resetDialog57(usage,customer){const need=(customer||'').trim()||'حذف';
  const root=document.createElement('div');root.className='modal d-block';root.style.background='rgba(15,23,42,.55)';root.id='resetDlg';
  root.innerHTML=`<div class="modal-dialog modal-dialog-centered"><div class="modal-content" dir="rtl"><div class="modal-header bg-danger text-white"><h5 class="modal-title"><i class="bi bi-trash3 me-2"></i>حذف الاشتراك وكل بياناته</h5></div>
   <div class="modal-body"><p class="mb-2">سيُحذف نهائياً من هذا المشروع${customer?` (<b>${esc(customer)}</b>)`:''}:</p>
    <ul class="small mb-2"><li>${num(usage.schools)} مبنى و${num(usage.assets)} أصل بصورها وتاريخها (المراجعة، الاعتماد، دورات الجرد، الغرف، الملصقات، تعذّر الوصول، سلة المحذوفات)</li>
     <li>${num(usage.field)} مشرف ميدان و${num(usage.staff)} حساب إدارة مع حسابات دخولهم (تبقى حسابات مدير النظام)</li><li>بيانات الاشتراك وسجله وحدوده</li></ul>
    <div class="form-check mb-2"><input class="form-check-input" type="checkbox" id="rsSet" checked><label class="form-check-label small" for="rsSet">إعادة إعدادات العميل للوضع الافتراضي أيضاً (الاسم، الشعار، البريد، نموذج المباني، قوالب الغرف، نصوص الملصق وشعاره وصيغة الرقم)</label></div>
    <p class="small text-muted mb-2">يبقى: دليل الأصول، أسماء الغرف، حالات الأصول، مسار الاعتماد، إعدادات المنصة (المساعد الذكي، مسافة التصوير)، وسجل التدقيق.</p>
    <div class="alert alert-warning py-2 small mb-2">لا يمكن التراجع عن الحذف. خذ نسخة احتياطية أولاً من «البيانات والنسخ».</div>
    <label class="form-label small mb-1" for="rsTxt">للتأكيد اكتب: <b>${esc(need)}</b></label><input class="form-control" id="rsTxt" autocomplete="off" dir="auto">
    <div id="rsMsg" class="small mt-2"></div></div>
   <div class="modal-footer"><button type="button" class="btn btn-light" id="rsNo">إلغاء</button><button type="button" class="btn btn-danger" id="rsGo" disabled><i class="bi bi-trash3 me-1"></i>حذف نهائياً</button></div></div></div>`;
  document.body.appendChild(root);const close=()=>root.remove();
  root.querySelector('#rsNo').onclick=close;const txt=root.querySelector('#rsTxt'),go=root.querySelector('#rsGo'),msg=root.querySelector('#rsMsg');
  txt.oninput=()=>{go.disabled=txt.value.trim()!==need};txt.focus();
  go.onclick=async()=>{go.disabled=true;root.querySelector('#rsNo').disabled=true;txt.disabled=true;const say=t=>{msg.textContent=t};
    try{say('إرسال ما على هذا الجهاز أولاً…');await Cloud.sync();if(Cloud.pendingCount&&Cloud.pendingCount())throw new Error('توجد تعديلات لم تُرسل من هذا الجهاز — أعد المحاولة بعد اكتمال الإرسال.');
      say('حذف البيانات من قاعدة البيانات…');const c=await Cloud.sb();const r=Cloud.chk(await c.rpc('nv_project_reset',{p_confirm:txt.value.trim(),p_settings:root.querySelector('#rsSet').checked}));
      let ph={removed:0,failed:0};try{ph=await photosPurge57(say)}catch(e){ph.error=e.message}
      say('تنظيف النسخة على هذا الجهاز…');try{await IDB.clear('photos');Cloud.uploaded.clear()}catch(e){}
      try{for(const k of Object.keys(localStorage))if(/^(nv_label_q_|nv51_room|nv56_dl_|nv52_pend_since_|nv_mail_queue)/.test(k))localStorage.removeItem(k)}catch(e){}
      await Cloud.pull().catch(()=>{});
      setAFlash(`تم حذف الاشتراك وكل بياناته: ${num(r.schools)} مبنى، ${num(r.assets)} أصل، ${num(r.field)} مشرف ميدان، ${num(r.staff)} حساب إدارة، ${num(ph.removed)} صورة${ph.failed?` (تعذر حذف ${ph.failed} صورة — أعد المحاولة لاحقاً)`:''}${ph.error?` (الصور: ${ph.error})`:''}.`);
      close();if(location.hash==='#admin/system')route();else location.hash='#admin/system'}
    catch(e){const m=e.message||String(e);say(/nv_project_reset|schema cache|does not exist|Could not find/.test(m)?'قاعدة البيانات تحتاج تحديث NV57: شغّل migrations/052_project_reset.sql ثم أعد المحاولة.':/confirmation/.test(m)?'نص التأكيد غير مطابق.':'تعذر الحذف: '+m);msg.className='small mt-2 text-danger';
      go.disabled=false;root.querySelector('#rsNo').disabled=false;txt.disabled=false}}}
{const _vSystem57=vSystem;vSystem=async function(){const h=location.hash;const r=await _vSystem57.apply(this,arguments);
  if(location.hash!==h||!isSys()||!Cloud.on)return r;const end=$('#subEnd');if(!end||$('#projReset'))return r;
  end.insertAdjacentHTML('afterend','<button type="button" class="btn btn-danger" id="projReset"><i class="bi bi-trash3 me-1"></i>حذف الاشتراك وكل بياناته</button>');
  $('#projReset').onclick=async()=>{let s=null;try{s=Cloud.chk(await (await Cloud.sb()).rpc('nv_sub_get'))}catch(e){return alert(e.message)}const u=(s&&s.usage)||{};
    resetDialog57({schools:u.schools||0,assets:u.assets||0,field:u.field||0,staff:u.staff||0},s&&s.customer)};return r}}
</script>
