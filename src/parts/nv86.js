<style id="nv-nv86">
.p86-chips{display:flex;flex-wrap:wrap;gap:6px}
.p86-k,.p86-d{display:inline-flex;align-items:center;gap:4px;border-radius:999px;padding:1px 10px;font-size:.78rem;font-weight:700;border:1px solid transparent}
.p86-k{background:#eef2ff;color:#3730a3;border-color:#c7d2fe}.p86-k.validation{background:#ecfeff;color:#155e75;border-color:#a5f3fc}.p86-k.reconciliation{background:#fdf4ff;color:#86198f;border-color:#f5d0fe}
.p86-d{background:#f1f5f9;color:#334155;border-color:#e2e8f0}.p86-d.ready{background:#fef9c3;color:#854d0e;border-color:#fde68a}.p86-d.submitted{background:#dbeafe;color:#1e40af;border-color:#bfdbfe}
.p86-d.accepted{background:#dcfce7;color:#166534;border-color:#bbf7d0}.p86-d.rejected{background:#fee2e2;color:#991b1b;border-color:#fecaca}
.p86-lock{font-size:.8rem;color:#92400e;background:#fffbeb;border:1px solid #fde68a;border-radius:10px;padding:6px 10px}
.p86-list{max-height:300px;overflow:auto;border:1px solid var(--bs-border-color);border-radius:10px}
.p86-list label{display:flex;gap:8px;align-items:flex-start;padding:7px 10px;border-bottom:1px solid var(--bs-border-color);margin:0;cursor:pointer}
.p86-list label:last-child{border-bottom:0}.p86-list small{color:var(--bs-secondary-color)}
[data-bs-theme=dark] .p86-k,[data-bs-theme=dark] .p86-d{filter:brightness(.9)}
</style>
<script id="nv-nv86">
/* NV86 — projects kept apart (migration 065).
   - type (baseline / validation / reconciliation), operational status and delivery status are three separate things;
   - a building may be in several projects: one project writes its register (s.project_id), any number of validation projects only read it;
   - a paused / closed project stops writes only on its own buildings (server rule; the device keeps those edits instead of blocking the others);
   - the end-of-project package is built from ONE project's assets. */
const P86_KIND={baseline:'حصر تأسيسي',validation:'تدقيق سجل قائم',reconciliation:'مطابقة وتحديث سجل'};
const P86_KIND_HINT={baseline:'نبني سجل أصول جديداً من الميدان.',validation:'يقرأ السجل المعتمد فقط ولا يعدّله. يمكن أن يشترك المبنى مع مشروع آخر.',reconciliation:'تقترح التعديلات ولا يُطبَّق شيء قبل الاعتماد.'};
const P86_DEL={not_started:'لم يبدأ التسليم',ready:'جاهز للتسليم',submitted:'قُدِّم للعميل',accepted:'اعتمده العميل',rejected:'رفضه العميل'};
function p86Kind(p){return (p&&p.kind)||'baseline'}
function p86Del(p){return (p&&p.delivery_status)||'not_started'}
/* errors */
{const _e=p74Err;p74Err=function(m){m=String(m||'');
  if(/project closed/.test(m))return 'المشروع متوقف أو مغلق — لا تُقبل تعديلات على مبانيه وأصوله. أعد تشغيله من صفحة «المشاريع» إن لزم.';
  if(/validation project cannot own/.test(m))return 'مشروع التدقيق يقرأ السجل فقط ولا يملك المبنى — يُربط المبنى به من «مباني المشروع».';
  if(/building has an open writing project/.test(m))return 'المبنى يعمل عليه مشروع حصر آخر مفتوح ('+(m.split(': ')[1]||'')+') — أغلق ذلك المشروع أولاً، أو اختر مشروع تدقيق.';
  if(/kind locked/.test(m))return 'لا يمكن تغيير نوع مشروع فيه مبانٍ أو أصول.';
  if(/delivery already accepted/.test(m))return 'اعتمد العميل هذا التسليم — لا يغيّره الفريق.';
  if(/outside your projects/.test(m))return 'هذا المشروع ليس من مشاريعك.';
  return _e(m)}}
if(typeof errText65==='function'){const _t=errText65;errText65=function(m){if(/project closed/.test(String(m||'')))return 'مشروع هذا المبنى متوقف أو مغلق — لا تُقبل تعديلات عليه حتى يُعاد تشغيله.';return _t(m)}}
/* the project form: the type */
{const _sv=P74.saveP;P74.saveP=async function(p){const k=document.querySelector('#pf_kind');if(k&&!k.disabled)p.kind=k.value;else if(p.id){const o=P74.get(p.id);if(o&&o.kind)p.kind=o.kind}
  if(!Cloud.on&&p.id){const o=P74.get(p.id);if(o&&p.status==='closed'&&o.status!=='closed')p.closed_at=now();if(p.status!=='closed')p.closed_at=null}
  return _sv.call(this,p)}}
{const _f=p74Form;p74Form=function(p){const r=_f.apply(this,arguments);const el=document.getElementById('p74Form');if(!el)return r;p=p||{};
  const k=p86Kind(p),has=!!p.id&&(S.schools.some(s=>P74.inP(s,p.id))||S.collections.some(c=>c.project_id===p.id));
  const row=el.querySelector('.modal-body .row');row.insertAdjacentHTML('afterbegin',`<div class="col-12"><label class="form-label small fw-bold" for="pf_kind">نوع المشروع</label>
   <select class="form-select" id="pf_kind" ${has?'disabled':''}>${Object.entries(P86_KIND).map(([v,l])=>`<option value="${v}" ${k===v?'selected':''} ${v==='reconciliation'&&k!==v?'disabled':''}>${l}${v==='reconciliation'&&k!==v?' — يُفعَّل مع أدوات المطابقة':''}</option>`).join('')}</select>
   <div class="form-text" id="pf_kind_h">${has?'لا يتغير نوع مشروع فيه مبانٍ أو أصول. ':''}${P86_KIND_HINT[k]}</div></div>`);
  el.querySelector('#pf_kind').onchange=e=>{el.querySelector('#pf_kind_h').textContent=P86_KIND_HINT[e.target.value]};
  const note=el.querySelector('.modal-body p.small');if(note)note.textContent='المشروع «المتوقف» أو «المغلق» لا تُقبل أي تعديلات على مبانيه وأصوله (يمنعها الخادم)، ولا يتأثر أي مشروع آخر. تبقى بياناته وتقاريره كما هي.';
  return r}}
/* delivery status (the team: not started / ready / submitted; accepted / rejected only by the client's sign-off) */
P74.delivery=async function(id,st,note){if(Cloud.on){const c=await Cloud.sb();Cloud.chk(await c.rpc('nv_project_delivery',{p_project:id,p_status:st,p_note:note||''}));await this.load();return}
  const p=(S.settings.projects74||[]).find(x=>x.id===id);if(!p)throw Error('project not found');if(p.delivery_status==='accepted')throw Error('delivery already accepted');
  Object.assign(p,{delivery_status:st,delivery_at:now(),delivery_note:note||''});save('settings')};
async function p86Delivery(p){const cur=p86Del(p);if(cur==='accepted'&&!isSys())return alert('اعتمد العميل هذا التسليم.');
  const v=await p74Pick('حالة تسليم '+p.code,'«جاهز» ثم «قُدِّم للعميل». الاعتماد أو الرفض يأتي من ممثل العميل في بوابته فقط.',[['ready',P86_DEL.ready],['submitted',P86_DEL.submitted],['not_started',P86_DEL.not_started]].sort((a,b)=>(a[0]===cur)-(b[0]===cur)),'حفظ');
  if(v===null||v===cur)return;try{await P74.delivery(p.id,v);toast('حالة التسليم: '+P86_DEL[v]);vProjects74()}catch(x){alert(p74Err(x.message))}}
/* the buildings of a project: add / remove; one writing project per building, any number of validation projects */
async function p86Links(p){if(!Cloud.on)return;if(P74.old86)return alert('قاعدة البيانات تحتاج ترقية 065: شغّل solvix_setup.sql المحدَّث في Supabase ← SQL Editor.');
  const id='p86Dlg';document.getElementById(id)?.remove();const val=p86Kind(p)==='validation';
  const mine=S.schools.filter(s=>P74.inP(s,p.id)).sort((a,b)=>String(a.name).localeCompare(String(b.name),'ar'));
  const lab=s=>{const w=s.project_id&&s.project_id!==p.id?P74.get(s.project_id):null;return `${esc(s.name||'')} <small>${esc(s.ident||s.moe||'')}${w?` · يكتبه ${esc(w.code)}${w.status==='closed'?' (مغلق)':''}`:''}${s.project_id===p.id?' · يكتبه هذا المشروع':''}</small>`};
  document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="${id}" tabindex="-1"><div class="modal-dialog modal-lg modal-dialog-centered modal-dialog-scrollable"><div class="modal-content">
   <div class="modal-header"><h5 class="modal-title">مباني المشروع ${esc(p.code)} <span class="p86-k ${p86Kind(p)}">${P86_KIND[p86Kind(p)]}</span></h5><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="إغلاق"></button></div>
   <div class="modal-body"><p class="small text-secondary">${val?'مشروع التدقيق يقرأ سجل المبنى ولا يعدّله، فيمكن ربطه بأي مبنى حتى لو كان في مشروع آخر.':'مشروع الحصر يكتب سجل المبنى. يأخذ المبنى إذا لم يكن في مشروع حصر مفتوح؛ مبنى مشروعُه مغلق ينتقل إليه وتبقى أصوله القديمة باسم المشروع المغلق.'}</p>
    <h6 class="fw-bold">في المشروع الآن (${nf(mine.length)})</h6><div class="p86-list mb-3" id="p86Cur">${mine.length?mine.map(s=>`<label><input type="checkbox" class="form-check-input" data-p86rm="${esc(s.id)}"><span>${lab(s)}</span></label>`).join(''):'<div class="p-3 small text-secondary">لا مبانٍ بعد.</div>'}</div>
    ${mine.length?'<div class="small text-secondary mb-3">حدّد ما تريد إزالته من المشروع. الأصول المسجلة باسم المشروع تبقى له.</div>':''}
    <h6 class="fw-bold">إضافة مبانٍ</h6><input class="form-control mb-2" id="p86Q" placeholder="ابحث بالاسم أو المعرّف أو الرقم الوزاري أو المدينة"><div class="p86-list" id="p86Add"></div>
    <div class="alert alert-danger py-2 small mt-3 d-none" id="p86Err"></div></div>
   <div class="modal-footer"><span class="small text-secondary me-auto" id="p86N"></span><button type="button" class="btn btn-light" data-bs-dismiss="modal">إلغاء</button><button type="button" class="btn btn-primary" id="p86Save">حفظ</button></div></div></div></div>`);
  const el=document.getElementById(id),m=bootstrap.Modal.getOrCreateInstance(el),pick=new Set();
  const cnt=()=>{el.querySelector('#p86N').textContent=`إضافة ${nf(pick.size)} · إزالة ${nf(el.querySelectorAll('[data-p86rm]:checked').length)}`};
  const draw=()=>{const q=norm(el.querySelector('#p86Q').value);const L=S.schools.filter(s=>!P74.inP(s,p.id)&&(!q||[s.name,s.ident,s.moe,s.city,s.district].some(x=>norm(x).includes(q)))).slice(0,80);
    el.querySelector('#p86Add').innerHTML=L.length?L.map(s=>{const w=s.project_id?P74.get(s.project_id):null,busy=!val&&w&&w.status!=='closed';
      return `<label${busy?' class="opacity-50"':''}><input type="checkbox" class="form-check-input" data-p86add="${esc(s.id)}" ${pick.has(s.id)?'checked':''} ${busy?'disabled':''}><span>${lab(s)}${busy?' <small class="text-danger">— في مشروع حصر مفتوح</small>':''}</span></label>`}).join(''):'<div class="p-3 small text-secondary">لا نتائج.</div>'};
  el.addEventListener('change',e=>{const a=e.target.closest('[data-p86add]');if(a){a.checked?pick.add(a.dataset.p86add):pick.delete(a.dataset.p86add)}cnt()});
  el.querySelector('#p86Q').oninput=draw;draw();cnt();
  el.querySelector('#p86Save').onclick=async()=>{const add=[...pick],rm=[...el.querySelectorAll('[data-p86rm]:checked')].map(x=>x.dataset.p86rm);if(!add.length&&!rm.length)return m.hide();
    const b=el.querySelector('#p86Save'),err=el.querySelector('#p86Err');b.disabled=true;err.classList.add('d-none');
    try{const c=await Cloud.sb();const r=Cloud.chk(await c.rpc('nv_project_link',{p_project:p.id,p_add:add,p_remove:rm}));
      await Cloud.pull().catch(()=>{});await P74.load();m.hide();const busy=(r&&r.busy)||[];
      toast(`أُضيف ${nf((r&&r.added)||0)} وأُزيل ${nf((r&&r.removed)||0)} مبنى.`+(busy.length?` لم يُضف ${nf(busy.length)} لأنها في مشروع حصر مفتوح.`:''),6000);vProjects74()}
    catch(x){err.textContent=p74Err(x.message);err.classList.remove('d-none');b.disabled=false}};
  el.addEventListener('hidden.bs.modal',()=>el.remove(),{once:true});m.show()}
/* the projects page: type, delivery status, linked buildings, lock note */
{const _vp=vProjects74;vProjects74=async function(){const h=location.hash;const r=await _vp.apply(this,arguments);if(location.hash!==h)return r;const ed=!Cloud.on||can('edit');
  for(const card of $$('[data-p74card]')){const p=P74.get(card.dataset.p74card);if(!p||card.querySelector('.p86-chips'))continue;const k=p86Kind(p),d=p86Del(p);
    const wr=S.schools.filter(s=>s.project_id===p.id).length,all=S.schools.filter(s=>P74.inP(s,p.id)).length,own=S.collections.filter(c=>c.type_id&&c.submitted_at&&P74.pj(c)===p.id).length;
    card.querySelector('.meta').insertAdjacentHTML('beforebegin',`<div class="p86-chips" data-kpi="p86" data-val="${k},${d},${all},${wr},${own}"><span class="p86-k ${k}">${P86_KIND[k]}</span><span class="p86-d ${d}" title="${esc(p.delivery_note||'')}">🚚 ${P86_DEL[d]}</span>${all>wr?`<span class="p86-d">🔗 ${nf(all-wr)} مبنى للقراءة</span>`:''}</div>`);
    if(p.status!=='active')card.querySelector('.meta').insertAdjacentHTML('afterend',`<div class="p86-lock">🔒 ${p.status==='closed'?'مغلق':'متوقف'} — لا تُقبل تعديلات على مباني هذا المشروع وأصوله. المشاريع الأخرى تعمل كالمعتاد.</div>`);
    const btns=card.querySelector('.btns');if(btns&&ed){if(Cloud.on&&!P74.old86&&p.status!=='closed')btns.insertAdjacentHTML('beforeend',`<button class="btn btn-sm btn-outline-primary" data-p86ln="${esc(p.id)}"><i class="bi bi-diagram-3"></i> مباني المشروع</button>`);
      btns.insertAdjacentHTML('beforeend',`<button class="btn btn-sm btn-outline-success" data-p86dv="${esc(p.id)}"><i class="bi bi-truck"></i> التسليم</button>`)}}
  $$('[data-p86ln]').forEach(b=>b.onclick=()=>p86Links(P74.get(b.dataset.p86ln)));
  $$('[data-p86dv]').forEach(b=>b.onclick=()=>p86Delivery(P74.get(b.dataset.p86dv)));
  return r}}
/* the end-of-project package is built from ONE project (never the assets of another project of the same client) */
function ho86Proj(){const L=P74.all();if(!L.length)return null;const c=P74.cur();return c&&c!=='none'&&P74.get(c)?c:(lsGet('ho86_p','')&&P74.get(lsGet('ho86_p',''))?lsGet('ho86_p',''):L[0].id)}
function ho86Sent(pid){const L=S.collections.filter(c=>c.type_id&&c.submitted_at);return pid?P74.collOf(pid,L):L}
{const _hc=handoverCard83;handoverCard83=function(){const html=_hc.apply(this,arguments);const pid=ho86Proj();if(!pid)return html;const L=P74.all(),n=ho86Sent(pid).length;
  const sel=`<div class="d-flex flex-wrap align-items-center gap-2 mb-2"><label class="small fw-bold" for="ho86p">مشروع الحزمة</label><select class="form-select form-select-sm" style="max-width:320px" id="ho86p">${L.map(p=>`<option value="${esc(p.id)}" ${p.id===pid?'selected':''}>${esc(p.code+' — '+p.name)} (${P86_DEL[p86Del(p)]})</option>`).join('')}</select>
   <span class="small text-secondary" id="ho86n" data-kpi="ho86" data-val="${n}">${nf(n)} أصل مرسل في هذا المشروع فقط</span></div>`;
  return html.replace('<div class="d-flex flex-wrap gap-2">',sel+'<div class="d-flex flex-wrap gap-2">')}}
{const _hb=bindHandover83;bindHandover83=function(){const s=$('#ho86p');if(!s)return _hb.apply(this,arguments);
  s.onchange=()=>{lsSet('ho86_p',s.value);const n=ho86Sent(s.value).length;const x=$('#ho86n');x.textContent=nf(n)+' أصل مرسل في هذا المشروع فقط';x.dataset.val=n};
  $$('[data-ho83]').forEach(b=>b.onclick=async()=>{const pid=$('#ho86p').value,p=P74.get(pid),k=b.dataset.ho83,sent=ho86Sent(pid),nm='حزمة التسليم '+(p?p.code+' ':'')+new Date().toISOString().slice(0,10);
    if(k==='full')return exportFull(sent,nm);if(k==='reg')return exportCollections(sent,nm);if(k==='zip')return exportPhotosZip(sent);
    if(k==='rep'){if(P74.cur()!==pid){P74.set(pid);toast('تعرض المنصة الآن المشروع '+P74.name(pid))}return window.r68Print?r68Print('status'):toast('صفحة التقارير غير متاحة.')}
    if(k==='done'){if(!confirm(`تأكيد أن ملفات المشروع ${p?p.code:''} سُلّمت للعميل؟ تصبح حالة تسليمه «قُدِّم للعميل».`))return;b.disabled=true;
      try{if(Cloud.on){const c=await Cloud.sb();Cloud.chk(await c.rpc('nv_handover_mark',{p:{project:pid,code:p&&p.code,assets:sent.length,schools:new Set(sent.map(c=>c.school_id)).size}}))}
        if(p&&p86Del(p)!=='accepted')await P74.delivery(pid,'submitted','حزمة التسليم').catch(()=>{});$('#ho83msg').textContent='✅ سُجّل تسليم حزمة المشروع '+(p?p.code:'')+' الآن.';toast('سُجّل تسليم الحزمة.')}
      catch(e){toast(/nv_handover_mark|schema cache/.test(e.message)?'شغّل solvix_setup.sql المحدَّث لتسجيل الاستلام.':p74Err(e.message),6000);b.disabled=false}}})}}
</script>
