<style id="nv-nv83">
.e83{border:1px solid var(--bs-border-color);border-radius:16px;padding:16px;background:var(--bs-body-bg)}
.e83 h4{font-size:1rem;margin:0 0 6px}
.e83-paths{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:12px}
.e83-paths .p{border:1px solid var(--bs-border-color);border-radius:14px;padding:14px;position:relative}
.e83-paths .p.on{border:2px solid #2563eb;background:rgba(37,99,235,.05)}
.e83-paths .p b{display:block;margin-bottom:4px}.e83-paths .p p{margin:0;font-size:.85rem;color:var(--bs-secondary-color)}
.e83-st{display:inline-block;border-radius:999px;padding:2px 10px;font-size:.78rem;font-weight:700}
.e83-st.work{background:#dcfce7;color:#166534}.e83-st.view{background:#e0f2fe;color:#075985}.e83-st.closed{background:#fee2e2;color:#991b1b}
.e83-closed{max-width:620px;margin:40px auto;text-align:center}.e83-closed .ic{font-size:46px}
</style>
<script id="nv-nv83">
/* NV83 — end of a project (migration 063). Every client has a stage set by the platform owner (client form / profile) or the system Admin:
   work (normal), view (read-only viewing rental until «انتهاء الاشتراك» + grace, renewed by request, then it closes by itself) and
   closed (handed over: only the system Admin sees the data). The handover package (full Excel with photos, photo ZIP, summary report,
   asset register) is downloaded from «الاشتراك والاستخدام» / «إدارة النظام» and recorded with nv_handover_mark. */
const ST83={work:'تشغيل',view:'عرض فقط (إيجار شهري)',closed:'مُغلق بعد التسليم'};
const stage83=()=>{const s=window.Cloud&&Cloud.on&&Cloud.sub;if(!s)return 'work';if(s.closed)return 'closed';return s.stage||'work'};
const day83=x=>x?new Date(x).toLocaleDateString('ar-SA-u-ca-gregory-nu-latn',{day:'numeric',month:'long',year:'numeric'}):'—';
/* the subscription banner knows the two new stages */
{const _sb83=subBanner;subBanner=function(){const st=stage83(),s=Cloud.sub||{};
  if(st==='view'){const link=isSys()?' <a href="#admin/system" class="alert-link">إدارة الاشتراك</a>':' <button type="button" class="btn btn-sm btn-light border ms-2" data-renew><i class="bi bi-send me-1"></i>طلب تمديد فترة العرض</button>';
    return `<div class="alert alert-info py-2 small" data-sub="view"><i class="bi bi-eye me-1"></i><b>انتهى العمل في المشروع — المنصة متاحة للعرض والتصدير فقط${s.ends_at?' حتى '+day83(s.ends_at):''}.</b> لا يمكن الإضافة أو التعديل.${link}</div>`}
  if(st==='closed')return isSys()?`<div class="alert alert-danger py-2 small" data-sub="closed"><i class="bi bi-archive me-1"></i><b>المشروع مُغلق بعد التسليم.</b> لا يراه أحد غيرك (مدير النظام). البيانات محفوظة حتى يُحذف الاشتراك.</div>`:'';
  return _sb83.apply(this,arguments)}}
/* a closed project: every page of a non-Admin shows one notice (the database already returns no data) */
function closedBox83(){const s=Cloud.sub||{};return `<div class="e83-closed card"><div class="card-body"><div class="ic">📦</div><h3>انتهى المشروع وتم تسليمه</h3>
  <p class="text-muted">أُغلق هذا المشروع على المنصة بعد تسليم ملفات الحصر${s.closed_note?': '+esc(s.closed_note):'.'} لم تعد البيانات متاحة للعرض.</p>
  <p class="small text-muted">لإعادة فتحه للعرض فقط لفترة محددة (إيجار شهري) اطلب ذلك من مزوّد الخدمة.</p>
  ${!isSys()&&staffRole()!=='client'?'<button type="button" class="btn btn-primary btn-sm" data-renew><i class="bi bi-send me-1"></i>طلب فتح المنصة للعرض</button>':''}</div></div>`}
function gate83(seg){if(!(window.Cloud&&Cloud.on&&Cloud.role)||stage83()!=='closed'||isSys())return false;if(['login','forgot','reset-password','home','contract','invoice'].includes(seg[0])||(seg[0]==='admin'&&seg[1]==='login'))return false;
  destroyCharts();if(Cloud.role==='tech'){fieldLayout('');return true}adminShell('dashboard','انتهى المشروع',closedBox83());return true}
{const _fl83=fieldLayout;fieldLayout=function(inner){if(stage83()==='closed')return _fl83.call(this,`<div class="max-w-xl mx-auto mt-10 bg-white rounded-2xl shadow p-6 text-center" data-sub="closed"><div class="text-5xl mb-3">📦</div><h2 class="text-xl font-bold mb-2">انتهى المشروع وتم تسليمه</h2><p class="text-gray-600">أُغلق هذا المشروع على المنصة. شكراً لعملك.</p></div>`);
  if(stage83()==='view')inner=`<div class="max-w-4xl mx-auto mt-3 px-3"><div class="rounded-xl bg-sky-50 border border-sky-200 text-sky-900 text-sm p-3" data-sub="view">👁️ انتهى العمل في المشروع — المنصة للعرض فقط، ولا يمكن تسجيل أصول جديدة.</div></div>`+inner;
  return _fl83.call(this,inner)}}
/* the handover package — the same exports the platform already has, gathered in one card */
function handoverCard83(){const s=Cloud.sub||{};const sent=S.collections.filter(c=>c.type_id&&c.submitted_at);
  return `<div class="card mt-3" id="ho83"><div class="card-header"><h3 class="card-title mb-0">📦 حزمة التسليم في نهاية المشروع</h3></div><div class="card-body">
   <p class="small text-muted mb-2">ملفات الحصر التي تُسلَّم للعميل قبل إغلاق المشروع أو تحويله للعرض فقط (${nf(sent.length)} سجل أصل مرسل). نزّلها كلها ثم اضغط «تأكيد استلام الحزمة».</p>
   <div class="d-flex flex-wrap gap-2">${can('export')?`<button class="btn btn-sm btn-outline-primary" data-ho83="full"><i class="bi bi-file-earmark-excel me-1"></i>Excel كامل بالصور و QR</button>
    <button class="btn btn-sm btn-outline-primary" data-ho83="reg"><i class="bi bi-table me-1"></i>سجل الأصول (Excel)</button>
    <button class="btn btn-sm btn-outline-primary" data-ho83="zip"><i class="bi bi-file-zip me-1"></i>كل الصور (ZIP)</button>`:''}
    <button class="btn btn-sm btn-outline-primary" data-ho83="rep"><i class="bi bi-printer me-1"></i>تقرير حالة الحصر (PDF)</button>
    ${can('export')||isSys()?'<button class="btn btn-sm btn-success" data-ho83="done"><i class="bi bi-check2-circle me-1"></i>تأكيد استلام الحزمة</button>':''}</div>
   <div class="small mt-2" id="ho83msg">${s.handover_at?'✅ سُجّل استلام الحزمة في '+day83(s.handover_at):''}</div></div></div>`}
function bindHandover83(){$$('[data-ho83]').forEach(b=>b.onclick=async()=>{const k=b.dataset.ho83,sent=S.collections.filter(c=>c.type_id&&c.submitted_at),nm='حزمة التسليم '+new Date().toISOString().slice(0,10);
  if(k==='full')return exportFull(sent,nm);if(k==='reg')return exportCollections(sent,nm);if(k==='zip')return exportPhotosZip(sent);if(k==='rep')return window.r68Print?r68Print('status'):toast('صفحة التقارير غير متاحة.');
  if(k==='done'){if(!confirm('تأكيد أن ملفات الحصر سُلّمت للعميل؟ يُسجَّل ذلك في سجل الاشتراك.'))return;b.disabled=true;
   try{Cloud.chk(await (await Cloud.sb()).rpc('nv_handover_mark',{p:{assets:sent.length,schools:new Set(sent.map(c=>c.school_id)).size}}));if(Cloud.sub)Cloud.sub.handover_at=new Date().toISOString();$('#ho83msg').textContent='✅ سُجّل استلام الحزمة الآن.';toast('سُجّل استلام حزمة التسليم.')}
   catch(e){toast(/nv_handover_mark|schema cache/.test(e.message)?'شغّل solvix_setup.sql المحدَّث (ترقية 063) لتسجيل الاستلام.':e.message,6000);b.disabled=false}}})}
{const _vs83=vSubscription;vSubscription=async function(){await _vs83.apply(this,arguments);const box=$('#subBox');if(!box||$('#ho83'))return;
  box.insertAdjacentHTML('beforeend',`<div class="card mt-3"><div class="card-body small">مرحلة المشروع: <span class="e83-st ${stage83()}">${ST83[stage83()]}</span></div></div>`+handoverCard83());bindHandover83()}}
{const _vy83=vSystem;vSystem=async function(){const h=location.hash;const r=await _vy83.apply(this,arguments);if(location.hash!==h||!Cloud.on)return r;const end=$('#subEnd');if(!end||$('#e83Sys'))return r;
  const s=Cloud.sub||{},st=s.stage||'work';
  end.closest('form').insertAdjacentHTML('afterend',`<div class="e83 mt-3" id="e83Sys"><h4>مرحلة المشروع <span class="e83-st ${stage83()}">${ST83[stage83()]}</span></h4>
   <div class="row g-2 align-items-end"><div class="col-md-4"><label class="form-label small mb-0" for="e83s">المرحلة</label><select class="form-select form-select-sm" id="e83s">${Object.entries(ST83).map(([k,l])=>`<option value="${k}" ${st===k?'selected':''}>${l}</option>`).join('')}</select></div>
   <div class="col-md-6"><label class="form-label small mb-0" for="e83n">ملاحظة الإغلاق (تظهر للمستخدمين)</label><input class="form-control form-control-sm" id="e83n" maxlength="500" value="${esc(s.closed_note||'')}"></div>
   <div class="col-md-2"><button type="button" class="btn btn-sm btn-primary w-100" id="e83go">تطبيق</button></div></div>
   <div class="form-text">«عرض فقط»: لا إضافة ولا تعديل، ويبقى العرض والتصدير حتى «انتهاء الاشتراك» + أيام السماح ثم يُغلق تلقائياً. «مُغلق»: لا يرى البيانات إلا مدير النظام.</div></div>`+handoverCard83());
  bindHandover83();
  $('#e83go').onclick=async()=>{const v=$('#e83s').value;if(v==='closed'&&!confirm('إغلاق المشروع؟ لن يرى أحد البيانات غيرك حتى تعيد فتحه.'))return;if(v==='view'&&!(Cloud.sub||{}).ends_at&&!confirm('لا يوجد تاريخ انتهاء: سيبقى العرض مفتوحاً بلا نهاية. متابعة؟'))return;
   try{Cloud.chk(await (await Cloud.sb()).rpc('nv_sub_save',{p:{stage:v,closed_note:$('#e83n').value.trim()},p_action:'stage'}));await Cloud.refreshMe?.();if(Cloud.sub){Cloud.sub.stage=v;Cloud.sub.closed_note=$('#e83n').value.trim()}toast('حُدّثت مرحلة المشروع.');route()}
   catch(e){toast(e.message,6000)}};return r}}
/* the platform owner: stage in the client form and an «نهاية المشروع» card in the profile */
{const _vc83=vClients;vClients=async function(){await _vc83.apply(this,arguments);const f=$('#clientForm');if(!f||$('#cl_stage'))return;
  let list=[];try{list=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]}catch(e){}
  const host=$('#cl_logos81')||f.querySelector('.row');host.insertAdjacentHTML('beforebegin',`<div class="col-md-4"><label class="form-label small fw-bold" for="cl_stage">مرحلة المشروع</label><select class="form-select" id="cl_stage">${Object.entries(ST83).map(([k,l])=>`<option value="${k}">${l}</option>`).join('')}</select></div>
   <div class="col-md-8"><label class="form-label small fw-bold" for="cl_closed_note">ملاحظة نهاية المشروع</label><input class="form-control" id="cl_closed_note" maxlength="500" placeholder="مثلاً: سُلّمت ملفات الحصر بتاريخ …"></div>`);
  const fill=c=>{$('#cl_stage').value=(c&&c.stage)||'work';$('#cl_closed_note').value=(c&&c.closed_note)||''};
  $$('[data-client-edit]').forEach(b=>b.addEventListener('click',()=>fill(list.find(x=>x.id===b.dataset.clientEdit))));$('#clientReset')?.addEventListener('click',()=>fill(null))}}
{const _ca83=clientAction;clientAction=async function(action,values={}){if((action==='create'||action==='save')&&values.client&&$('#cl_stage')){
   const st=$('#cl_stage').value;if(st==='closed'&&action==='save'&&!confirm('إغلاق مشروع هذا العميل؟ لن يرى مستخدموه البيانات بعد الآن.'))throw new Error('أُلغي.');
   values={...values,client:{...values.client,stage:st,closed_note:$('#cl_closed_note').value.trim()}}}return _ca83.call(this,action,values)}}
if(typeof tabSum82==='function'){const _ts83=tabSum82;tabSum82=function(){_ts83.apply(this,arguments);const c=C82.c,st=c.stage||'work',box=$('#c82b');if(!box)return;
  box.insertAdjacentHTML('beforeend',`<div class="e83 mt-3"><h4>نهاية المشروع — المرحلة الحالية: <span class="e83-st ${st}">${ST83[st]}</span></h4>
   <div class="e83-paths mt-2"><div class="p ${st==='closed'?'on':''}"><b>📦 تسليم الملفات وإغلاق المشروع</b><p>مدير المشروع لدى العميل ينزّل «حزمة التسليم» من صفحة الاشتراك (Excel كامل بالصور، كل الصور ZIP، تقرير الحالة) ويؤكد الاستلام، ثم يُغلق المشروع فلا يراه أحد غير مدير النظام. البيانات تبقى حتى تحذف الاشتراك.</p></div>
    <div class="p ${st==='view'?'on':''}"><b>👁️ فتح المنصة للعرض فقط (إيجار شهري)</b><p>لا إضافة ولا تعديل؛ العرض والتصدير حتى تاريخ «انتهاء الاشتراك» ثم يُغلق تلقائياً. التجديد بطلب من العميل، وتصدر فاتورته الشهرية من «الفواتير والمدفوعات».</p></div></div>
   ${c.closed_note?`<div class="small mt-2">ملاحظة: ${esc(c.closed_note)}</div>`:''}<div class="small text-muted mt-2">غيّر المرحلة من «تعديل الاشتراك والشعارات» ← «مرحلة المشروع».</div></div>`)}}
</script>
