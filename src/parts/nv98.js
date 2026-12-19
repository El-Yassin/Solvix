<style id="nv-nv98-css">
#pp98 .pp-k{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:10px;margin-bottom:12px}
#pp98 .pp-k button{border:1px solid #e2e8f0;border-radius:12px;background:#fff;padding:10px 12px;text-align:start}
#pp98 .pp-k button.on{border-color:#2563eb;box-shadow:0 0 0 2px #bfdbfe}
#pp98 .pp-k b{display:block;font-size:22px}#pp98 .pp-k span{color:#64748b;font-size:13px}
#pp98 .pp-f{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-bottom:10px}
#pp98 .pp-f .form-select,#pp98 .pp-f .form-control{max-width:240px}
.pp-chip{display:inline-block;border-radius:999px;padding:1px 9px;font-size:12px;font-weight:700;background:#f1f5f9;color:#334155;white-space:nowrap}
.pp-chip.code{background:#eef2ff;color:#3730a3;direction:ltr}.pp-chip.baseline{background:#dbeafe;color:#1e40af}.pp-chip.validation{background:#ede9fe;color:#5b21b6}.pp-chip.reconciliation{background:#fef3c7;color:#92400e}
.pp-chip.active,.pp-chip.ok{background:#dcfce7;color:#166534}.pp-chip.paused,.pp-chip.pending{background:#fef9c3;color:#854d0e}.pp-chip.closed{background:#e2e8f0;color:#475569}.pp-chip.error{background:#fee2e2;color:#991b1b}
#pp98 .pp-head{display:flex;gap:12px;align-items:flex-start;flex-wrap:wrap}#pp98 .pp-head h2{font-size:1.35rem;margin:0 0 4px}
#pp98 .pp-tabs{display:flex;gap:6px;margin:14px 0}#pp98 .pp-tabs button{border:1px solid #cbd5e1;background:#fff;border-radius:999px;padding:6px 16px;font-weight:700}
#pp98 .pp-tabs button.on{background:linear-gradient(90deg,#2563eb,#7c3aed);border-color:transparent;color:#fff}
#pp98 .pa-st{border:1px solid #e2e8f0;border-radius:14px;background:#fff;margin-bottom:12px}
#pp98 .pa-st>.hd{display:flex;gap:10px;align-items:center;padding:10px 14px;border-bottom:1px solid #f1f5f9;flex-wrap:wrap}
#pp98 .pa-st>.hd .no{width:28px;height:28px;border-radius:50%;display:grid;place-items:center;background:#e0e7ff;color:#3730a3;font-weight:800}
#pp98 .pa-st.done>.hd .no{background:#16a34a;color:#fff}#pp98 .pa-st>.bd{padding:12px 14px}
#pp98 .pa-bar{height:9px;border-radius:9px;background:#e2e8f0;overflow:hidden;flex:1 1 200px}#pp98 .pa-bar i{display:block;height:100%;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
#pp98 .pa-logos{display:flex;gap:14px;flex-wrap:wrap}#pp98 .pa-logos img{max-height:46px;max-width:140px}
.pn98-kinds{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:8px}.pn98-kinds label{border:1px solid #cbd5e1;border-radius:12px;padding:8px 10px;cursor:pointer}
.pn98-kinds label:has(input:checked){border-color:#2563eb;background:#eff6ff}
.c98-code{direction:ltr;margin-inline-start:6px}
</style>
<script id="nv-nv98">
/* NV98: projects belong to the platform owner's sales group. Every owner (= a client contracting with the platform, nv_clients) has a code;
   a project is created for a registered owner, with its data, its kind and its agreement (six items), in the platform registry
   (nv_client_projects, migration 073) and pushed into the owner's own database by client-manager (project_push). */
const PP98={list:[],clients:[],f:{c:'',k:'',s:'',q:'',st:'all'},tab:'data',seq:0};
PAGE_META.pprojects=['bi-kanban','كل مشاريع الملاك: المالك وكوده، نوع المشروع، حالته، واتفاقه'];
PAGE_META.clients=['bi-buildings','ملف كل عميل (مالك) متعاقد: بياناته، كوده، اشتراكه، عقوده، مشاريعه وفواتيره'];
const KIND98={baseline:['حصر أولي','حصر الأصول وبناء السجل لأول مرة — يكتب في سجل الأصول'],validation:['تدقيق','التحقق من سجل قائم دون تغييره'],reconciliation:['مطابقة','مطابقة الميدان مع السجل واعتماد الفروقات']};
const ST98={active:'نشط',paused:'موقوف',closed:'مغلق'},SY98={ok:'في قاعدة المالك',pending:'لم يُرسل بعد',error:'تعذّر الإرسال'};
const AGR98=[['approver','من يعتمد الحصر','bi-person-check'],['levels','مستويات الحصر','bi-diagram-3'],['scope','الأصول المشمولة','bi-boxes'],['kind','نوع المشروع','bi-kanban'],['owner','المالك والشعارات','bi-building'],['other','البيانات الأخرى','bi-card-text']];
const ERR98={'project code is fixed':'رمز المشروع ثابت ولا يمكن تغييره.','owner required':'اختر المالك أولاً.','invalid project code':'رمز المشروع: حروف إنجليزية وأرقام و - _ . فقط (حتى 40).','project name required':'اكتب اسم المشروع.','project code in use for this owner':'رمز المشروع مستخدم لنفس المالك.','end before start':'تاريخ النهاية قبل البداية.','agreement approved: kind locked':'الاتفاق معتمد؛ لا يتغير نوع المشروع إلا بعد تعديل الاتفاق.','agreement incomplete':'علّم البنود الستة «تم الاتفاق» أولاً.','approver name required':'اكتب اسم المعتمد.','invalid owner code':'كود المالك: حروف إنجليزية وأرقام و - _ (2 إلى 20).','owner code in use':'كود المالك مستخدم لمالك آخر.','only the platform owner':'هذا الإجراء لمالك المنصة أو من أعطاه صلاحية التعديل على العملاء.','invalid agreement':'بيانات الاتفاق غير صحيحة.'};
const err98=m=>{m=String(m||'');const k=Object.keys(ERR98).find(x=>m.includes(x));return k?ERR98[k]:/nv_cproj|nv_client_projects|schema cache|Could not find/.test(m)?'شغّل solvix_setup.sql المحدَّث (الترحيل 073) في مشروع المنصة.':m};
async function rpc98(fn,args){const r=await (await Cloud.sb()).rpc(fn,args||{});if(r.error)throw Error(r.error.message);return r.data}
const own98=r=>`${esc(r.client_name||'—')} <span class="pp-chip code">${esc(r.client_code||'—')}</span>`;
const agrN98=a=>AGR98.filter(([k])=>a&&a.ok&&a.ok[k]).length;
const agrTxt98=a=>a&&a.agreed_at?'<span class="pp-chip ok">معتمد</span>':`<span class="pp-chip">${agrN98(a)} / 6</span>`;
async function load98(){const [l,c]=await Promise.all([rpc98('nv_cproj_list'),rpc98('nv_clients_list')]);PP98.list=l||[];PP98.clients=(c||[]).filter(x=>x.status!=='deleted');return PP98.list}
const cl98=id=>PP98.clients.find(x=>x.id===id)||{};
async function push98(r,quiet){const c=cl98(r.client_id);if(!c.provisioned_at){if(!quiet)toast('قاعدة المالك لم تُجهَّز بعد؛ يُرسل المشروع إليها بعد التجهيز من «العملاء».',7000);return null}
  try{const x=await clientAction('project_push',{client_id:r.client_id,project_id:r.id});if(x.warning)toast(x.warning,8000);else if(!quiet)toast('أُرسل المشروع إلى قاعدة المالك.');return x}catch(e){toast('تعذّر الإرسال إلى قاعدة المالك: '+e.message,9000);return null}}
async function vPProj98(id){if(!platOn())return go('#admin');if(id)return vPP98(id);const seq=++PP98.seq,q=new URLSearchParams(location.hash.split('?')[1]||'');if(q.has('c'))PP98.f.c=q.get('c');
  adminShell('pprojects','المشاريع',`<div id="pp98"><div class="card"><div class="card-body" id="pp98B">${skel(260)}</div></div></div>`);
  if(!Cloud.on){$('#pp98B').innerHTML=emptyBox('bi-cloud-slash','المشاريع تحتاج الاتصال السحابي','افتح المنصة على مشروع المنصة في Supabase.','');return}
  try{await load98()}catch(e){if(seq===PP98.seq&&$('#pp98B'))$('#pp98B').innerHTML=`<div class="alert alert-warning">${esc(err98(e.message))}</div>`;return}
  if(seq===PP98.seq)draw98()}
function draw98(){const box=$('#pp98B');if(!box)return;const L=PP98.list,F=PP98.f,q=F.q.trim().toLowerCase();
  const base=L.filter(r=>(!F.c||r.client_id===F.c)&&(!F.k||r.kind===F.k)&&(!q||[r.code,r.name,r.client_name,r.client_code].join(' ').toLowerCase().includes(q)));
  const KP=[['all','كل المشاريع',()=>true],['active','نشطة',r=>r.status==='active'],['paused','موقوفة',r=>r.status==='paused'],['closed','مغلقة',r=>r.status==='closed'],['agreed','اتفاقها معتمد',r=>!!(r.agreement||{}).agreed_at],['error','تعذّر إرسالها',r=>r.sync_status==='error']];
  const fn=(KP.find(x=>x[0]===F.st)||KP[0])[2],rows=base.filter(fn),owners=PP98.clients.slice().sort((a,b)=>String(a.name).localeCompare(String(b.name),'ar'));
  box.innerHTML=`<div class="pp-k" data-kpi="pp98" data-val="${KP.map(k=>base.filter(k[2]).length).join(',')}">${KP.map(([k,l,f])=>`<button type="button" data-pp98st="${k}" class="${F.st===k?'on':''}"><b>${nf(base.filter(f).length)}</b><span>${l}</span></button>`).join('')}</div>
   <div class="pp-f"><select class="form-select form-select-sm" id="pp98C"><option value="">كل الملاك</option>${owners.map(c=>`<option value="${esc(c.id)}" ${F.c===c.id?'selected':''}>${esc(c.name)} — ${esc(c.code||'')} (${nf(L.filter(r=>r.client_id===c.id).length)})</option>`).join('')}</select>
    <select class="form-select form-select-sm" id="pp98K"><option value="">كل الأنواع</option>${Object.entries(KIND98).map(([k,[l]])=>`<option value="${k}" ${F.k===k?'selected':''}>${l}</option>`).join('')}</select>
    <input class="form-control form-control-sm" id="pp98Q" placeholder="بحث بالرمز أو الاسم أو المالك أو كوده" value="${esc(F.q)}"><span class="small text-muted">${nf(rows.length)} مشروع</span>
    <div class="ms-auto d-flex gap-2"><button type="button" class="btn btn-outline-secondary btn-sm" id="pp98Sync" title="يقرأ المشاريع التي أُنشئت داخل قواعد الملاك"><i class="bi bi-arrow-repeat"></i> مزامنة من قواعد الملاك</button><button type="button" class="btn btn-primary btn-sm" id="pp98New"><i class="bi bi-plus-lg"></i> مشروع جديد</button></div></div>
   ${rows.length?`<div class="table-responsive"><table class="table table-sm align-middle" id="pp98T"><thead><tr><th>المشروع</th><th>المالك وكوده</th><th>النوع</th><th>الحالة</th><th>المدة</th><th>الاتفاق</th><th>قاعدة المالك</th><th></th></tr></thead><tbody>
    ${rows.map(r=>`<tr data-pp98row="${esc(r.id)}" data-client="${esc(r.client_id)}"><td><b>${esc(r.name)}</b><div class="small text-muted" dir="ltr">${esc(r.code)}</div></td>
     <td><a href="#" data-pp98own="${esc(r.client_id)}" title="مشاريع هذا المالك فقط">${own98(r)}</a></td><td><span class="pp-chip ${esc(r.kind)}">${esc((KIND98[r.kind]||[r.kind])[0])}</span></td>
     <td><span class="pp-chip ${esc(r.status)}">${esc(ST98[r.status]||r.status)}</span></td><td class="small">${esc(r.starts_on||'—')}${r.ends_on?' ← '+esc(r.ends_on):''}</td><td>${agrTxt98(r.agreement)}</td>
     <td><span class="pp-chip ${esc(r.sync_status)}" title="${esc(r.sync_error||'')}">${esc(SY98[r.sync_status]||r.sync_status)}</span></td><td><a class="btn btn-sm btn-outline-primary" href="#admin/pprojects/${esc(r.id)}">فتح</a></td></tr>`).join('')}</tbody></table></div>`
   :emptyBox('bi-kanban',L.length?'لا مشاريع بهذه التصفية':'لا توجد مشاريع بعد','أنشئ مشروعاً لمالك مسجّل من «مشروع جديد»، أو اقرأ مشاريع قواعد الملاك من «مزامنة».','')}`;
  $$('[data-pp98st]',box).forEach(b=>b.onclick=()=>{F.st=b.dataset.pp98st;draw98()});
  $('#pp98C').onchange=e=>{F.c=e.target.value;draw98()};$('#pp98K').onchange=e=>{F.k=e.target.value;draw98()};
  const qi=$('#pp98Q');qi.oninput=()=>{F.q=qi.value;const p=qi.selectionStart;draw98();const n=$('#pp98Q');n.focus();n.setSelectionRange(p,p)};
  $$('[data-pp98own]',box).forEach(a=>a.onclick=e=>{e.preventDefault();F.c=a.dataset.pp98own;draw98()});
  $('#pp98New').onclick=()=>new98(F.c);$('#pp98Sync').onclick=()=>sync98($('#pp98Sync'))}
async function sync98(btn){const ready=PP98.clients.filter(c=>c.provisioned_at);if(!ready.length){toast('لا يوجد مالك قاعدته مجهّزة.');return}
  btn.disabled=true;let add=0,up=0,bad=[];for(const c of ready){btn.innerHTML=`<span class="spinner-border spinner-border-sm"></span> ${esc(c.name)}`;try{const r=await clientAction('projects_sync',{client_id:c.id});add+=r.added||0;up+=r.updated||0}catch(e){bad.push(c.name+': '+e.message)}}
  toast(`المزامنة: ${nf(add)} مشروع جديد، ${nf(up)} محدَّث${bad.length?' — تعذّر: '+bad.join('، '):''}`,bad.length?10000:5000);try{await load98()}catch(e){}draw98()}
/* new project: a registered owner first */
function new98(pre){const owners=PP98.clients.slice().sort((a,b)=>String(a.name).localeCompare(String(b.name),'ar'));
  if(!owners.length){toast('سجّل المالك أولاً من «العملاء».',6000);return}
  const {el,m}=ct76Modal('pn98Dlg','➕ مشروع جديد',`<form id="pn98F" class="row g-2" novalidate>
   <div class="col-12"><label class="form-label small fw-bold" for="pn_cq">المالك (العميل المتعاقد) *</label><div class="d-flex gap-2"><input class="form-control form-control-sm" id="pn_cq" placeholder="بحث بالاسم أو الكود" style="max-width:220px">
    <select class="form-select form-select-sm" id="pn_c" required><option value="">— اختر المالك —</option>${owners.map(c=>`<option value="${esc(c.id)}" ${pre===c.id?'selected':''}>${esc(c.name)} — ${esc(c.code||'')}</option>`).join('')}</select></div></div>
   <div class="col-md-4"><label class="form-label small fw-bold" for="pn_code">رمز المشروع (تلقائي)</label><input class="form-control form-control-sm bg-light" id="pn_code" dir="ltr" readonly tabindex="-1" placeholder="يُحدَّد بعد اختيار المالك" title="يُعطى تلقائياً من كود المالك ولا يمكن تغييره"><div class="form-text" data-pn147>يتكوّن من كود المالك ورقم المشروع، ولا يتغيّر بعد الحفظ.</div></div>
   <div class="col-md-8"><label class="form-label small fw-bold" for="pn_name">اسم المشروع *</label><input class="form-control form-control-sm" id="pn_name" maxlength="160" required></div>
   <div class="col-12"><div class="small fw-bold mb-1">نوع المشروع *</div><div class="pn98-kinds">${Object.entries(KIND98).map(([k,[l,d]],i)=>`<label><input type="radio" name="pn_kind" value="${k}" ${i===0?'checked':''}> <b>${l}</b><div class="small text-muted">${d}</div></label>`).join('')}</div></div>
   <div class="col-md-4"><label class="form-label small fw-bold" for="pn_s">البداية</label><input class="form-control form-control-sm" type="date" id="pn_s"></div>
   <div class="col-md-4"><label class="form-label small fw-bold" for="pn_e">النهاية</label><input class="form-control form-control-sm" type="date" id="pn_e"></div>
   <div class="col-12"><label class="form-label small fw-bold" for="pn_n">ملاحظات</label><textarea class="form-control form-control-sm" id="pn_n" rows="2" maxlength="4000"></textarea></div>
   <div class="col-12"><div class="alert alert-danger py-2 small d-none" id="pn_err"></div><button class="btn btn-primary btn-sm" id="pn_go">إنشاء المشروع ثم إدخال الاتفاق</button></div></form>`,'','modal-lg');
  const sel=el.querySelector('#pn_c');el.querySelector('#pn_cq').oninput=e=>{const q=e.target.value.trim().toLowerCase();[...sel.options].forEach((o,i)=>{if(i)o.hidden=!!q&&!o.textContent.toLowerCase().includes(q)})};
  const pv147=async()=>{const i=el.querySelector('#pn_code');i.value='';if(!sel.value)return;const id=sel.value;
    try{const c=await rpc98('nv_cproj_code_preview',{p_client:id});if(sel.value===id)i.value=c||''}catch(e){const o=owners.find(x=>x.id===id);if(sel.value===id)i.value=o&&o.code?o.code+'-P..':''}};
  sel.addEventListener('change',pv147);pv147();
  el.querySelector('#pn98F').onsubmit=async e=>{e.preventDefault();const v=k=>el.querySelector('#pn_'+k).value.trim(),er=el.querySelector('#pn_err'),b=el.querySelector('#pn_go');er.classList.add('d-none');
    if(!sel.value||!v('name')){er.textContent='اختر المالك واكتب اسم المشروع.';er.classList.remove('d-none');return}
    b.disabled=true;try{const r=await rpc98('nv_cproj_save',{p:{client_id:sel.value,name:v('name'),kind:el.querySelector('[name=pn_kind]:checked').value,starts_on:v('s')||null,ends_on:v('e')||null,notes:v('n')}});
      toast(`أُنشئ المشروع ${r.code} للمالك ${r.client_name}.`);await push98(r,true);el.addEventListener('hidden.bs.modal',()=>go(`#admin/pprojects/${r.id}?t=agr`),{once:true});m.hide()}
    catch(x){er.textContent=err98(x.message);er.classList.remove('d-none');b.disabled=false}}}
/* one project: its data, kind and agreement */
async function vPP98(id){const seq=++PP98.seq;PP98.tab=/[?&]t=agr/.test(location.hash)?'agr':PP98.tab==='agr'&&PP98.cur===id?'agr':'data';PP98.cur=id;
  adminShell('pprojects','المشروع',`<div id="pp98"><div id="pp98P">${skel(300)}</div></div>`);
  try{await load98()}catch(e){if(seq===PP98.seq&&$('#pp98P'))$('#pp98P').innerHTML=`<div class="alert alert-warning">${esc(err98(e.message))}</div>`;return}
  if(seq!==PP98.seq)return;const r=PP98.list.find(x=>x.id===id);
  if(!r){$('#pp98P').innerHTML=emptyBox('bi-kanban','المشروع غير موجود','ربما الرابط غير صحيح أو ليس لديك هذا المالك.','<a class="btn btn-primary btn-sm" href="#admin/pprojects">كل المشاريع</a>');return}
  drawP98(r)}
function drawP98(r){const a=r.agreement||{},n=agrN98(a);
  $('#pp98P').innerHTML=`<div class="mb-2"><a href="#admin/pprojects" class="small"><i class="bi bi-arrow-right me-1"></i>كل المشاريع</a> · <a href="#admin/pprojects?c=${esc(r.client_id)}" class="small">مشاريع ${esc(r.client_name||'')}</a></div>
   <div class="card"><div class="card-body"><div class="pp-head"><div class="flex-grow-1"><h2>${esc(r.name)} <span class="pp-chip code">${esc(r.code)}</span></h2>
    <div class="small">المالك: <a href="#admin/clients/${esc(r.client_id)}">${own98(r)}</a> · <span class="pp-chip ${esc(r.kind)}">${esc((KIND98[r.kind]||[r.kind])[0])}</span> <span class="pp-chip ${esc(r.status)}">${esc(ST98[r.status]||r.status)}</span> · الاتفاق ${agrTxt98(a)}</div>
    <div class="small mt-1">قاعدة المالك: <span class="pp-chip ${esc(r.sync_status)}" data-kpi="pp98sync" data-val="${esc(r.sync_status)}">${esc(SY98[r.sync_status]||r.sync_status)}</span>${r.sync_error?` <span class="text-danger">${esc(r.sync_error)}</span>`:''}</div></div>
    <button type="button" class="btn btn-sm btn-outline-success" id="pp98Push"><i class="bi bi-send me-1"></i>إرسال إلى قاعدة المالك</button></div>
   <div class="pp-tabs"><button type="button" data-pp98t="data" class="${PP98.tab==='data'?'on':''}">📋 بيانات المشروع ونوعه</button><button type="button" data-pp98t="agr" class="${PP98.tab==='agr'?'on':''}">📝 اتفاق المشروع (${a.agreed_at?'معتمد':n+' / 6'})</button></div>
   <div id="pp98Tab"></div></div></div>`;
  $$('[data-pp98t]').forEach(b=>b.onclick=()=>{PP98.tab=b.dataset.pp98t;drawP98(r)});
  $('#pp98Push').onclick=async()=>{const b=$('#pp98Push');b.disabled=true;await push98(r);await load98().catch(()=>{});const x=PP98.list.find(y=>y.id===r.id);if(x)drawP98(x)};
  (PP98.tab==='agr'?tabAgr98:tabData98)(r)}
function tabData98(r){const locked=!!(r.agreement||{}).agreed_at,box=$('#pp98Tab');
  box.innerHTML=`<form id="pd98F" class="row g-2" novalidate>
   <div class="col-md-4"><label class="form-label small fw-bold" for="pd_code">رمز المشروع</label><input class="form-control form-control-sm bg-light" id="pd_code" dir="ltr" readonly tabindex="-1" value="${esc(r.code)}" title="رمز المشروع ثابت ولا يمكن تغييره"></div>
   <div class="col-md-8"><label class="form-label small fw-bold" for="pd_name">اسم المشروع</label><input class="form-control form-control-sm" id="pd_name" maxlength="160" value="${esc(r.name)}"></div>
   <div class="col-md-6"><label class="form-label small fw-bold">المالك</label><div class="form-control form-control-sm bg-light">${own98(r)}</div><div class="small text-muted">لا يتغير مالك المشروع بعد إنشائه.</div></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="pd_st">الحالة</label><select class="form-select form-select-sm" id="pd_st">${Object.entries(ST98).map(([k,l])=>`<option value="${k}" ${r.status===k?'selected':''}>${l}</option>`).join('')}</select></div>
   <div class="col-12"><div class="small fw-bold mb-1">نوع المشروع ${locked?'<span class="text-muted fw-normal">— مقفل لأن الاتفاق معتمد</span>':''}</div><div class="pn98-kinds">${Object.entries(KIND98).map(([k,[l,d]])=>`<label><input type="radio" name="pd_kind" value="${k}" ${r.kind===k?'checked':''} ${locked?'disabled':''}> <b>${l}</b><div class="small text-muted">${d}</div></label>`).join('')}</div></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="pd_s">البداية</label><input class="form-control form-control-sm" type="date" id="pd_s" value="${esc(r.starts_on||'')}"></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="pd_e">النهاية</label><input class="form-control form-control-sm" type="date" id="pd_e" value="${esc(r.ends_on||'')}"></div>
   <div class="col-12"><label class="form-label small fw-bold" for="pd_n">ملاحظات</label><textarea class="form-control form-control-sm" id="pd_n" rows="3" maxlength="4000">${esc(r.notes||'')}</textarea></div>
   <div class="col-12"><div class="alert alert-danger py-2 small d-none" id="pd_err"></div><button class="btn btn-primary btn-sm" id="pd_go">💾 حفظ بيانات المشروع</button></div></form>`;
  box.querySelector('#pd98F').onsubmit=async e=>{e.preventDefault();const v=k=>box.querySelector('#pd_'+k).value.trim(),er=box.querySelector('#pd_err'),b=box.querySelector('#pd_go');er.classList.add('d-none');b.disabled=true;
    try{const x=await rpc98('nv_cproj_save',{p:{id:r.id,name:v('name'),kind:(box.querySelector('[name=pd_kind]:checked')||{}).value||r.kind,status:v('st'),starts_on:v('s')||null,ends_on:v('e')||null,notes:v('n')}});
      toast('حُفظ المشروع.');await push98(x,true);await load98().catch(()=>{});drawP98(PP98.list.find(y=>y.id===r.id)||x)}catch(x){er.textContent=err98(x.message);er.classList.remove('d-none');b.disabled=false}}}
function tabAgr98(r){const a=JSON.parse(JSON.stringify(r.agreement||{})),c=cl98(r.client_id),L=c.logos||{},box=$('#pp98Tab');a.ok=a.ok||{};
  const g=(s,k)=>esc(((a[s]||{})[k])??''),inp=(s,k,l,t,col,ex)=>`<div class="col-md-${col||6}"><label class="form-label small mb-0">${l}</label><input class="form-control form-control-sm" data-pa="${s}.${k}" type="${t||'text'}" value="${g(s,k)}" ${ex||''}></div>`,
   ta=(s,k,l,ph)=>`<div class="col-12"><label class="form-label small mb-0">${l}</label><textarea class="form-control form-control-sm" rows="3" data-pa="${s}.${k}" placeholder="${esc(ph||'')}">${g(s,k)}</textarea></div>`;
  const body={
   approver:`<div class="row g-2">${inp('approver','name','اسم المعتمد من جهة المالك')}${inp('approver','title','صفته')}${inp('approver','org','الجهة','text',6)}${inp('approver','email','البريد','email',3,'dir="ltr"')}${inp('approver','phone','الجوال','tel',3,'dir="ltr"')}
    <div class="col-md-6"><label class="form-label small mb-0">طريقة الاعتماد</label><select class="form-select form-select-sm" data-pa="approver.method">${['اعتماد إلكتروني في المنصة','توقيع ورقي على التقرير','موافقة بالبريد الإلكتروني'].map(x=>`<option ${g('approver','method')===x?'selected':''}>${x}</option>`).join('')}</select></div>${ta('approver','note','ملاحظات على الاعتماد')}</div>`,
   levels:`<div class="row g-2"><div class="col-md-3"><label class="form-label small mb-0">عدد المستويات</label><select class="form-select form-select-sm" data-pa="levels.n">${[1,2,3,4,5,6].map(i=>`<option ${String((a.levels||{}).n||4)===String(i)?'selected':''}>${i}</option>`).join('')}</select></div>
    ${inp('levels','names','أسماء المستويات بالترتيب','text',9,'placeholder="الفئة / النظام / النوع / الأصل"')}${ta('levels','note','ملاحظات')}</div>`,
   scope:`<div class="row g-2">${ta('scope','incl','الأصول والفئات المشمولة (سطر لكل فئة أو صنف)','التكييف\nالكهرباء\nأنظمة الحريق')}${ta('scope','excl','غير المشمول','الأثاث المكتبي')}${ta('scope','note','ملاحظات')}</div>`,
   kind:`<div class="mb-2">نوع المشروع: <span class="pp-chip ${esc(r.kind)}">${esc((KIND98[r.kind]||[r.kind])[0])}</span> <span class="small text-muted">${esc((KIND98[r.kind]||['',''])[1])} — يتغير من تبويب «بيانات المشروع ونوعه».</span></div>
    <label class="form-label small mb-0">وصف ما سيُنفَّذ في هذا المشروع</label><textarea class="form-control form-control-sm" rows="3" data-pa="kind_note">${esc(a.kind_note||'')}</textarea>`,
   owner:`<div class="mb-2">المالك: ${own98(r)}${c.contact_name?` · ${esc(c.contact_name)}`:''}${c.email?` · <span dir="ltr">${esc(c.email)}</span>`:''}</div>
    <div class="row g-2">${inp('owner','rep','ممثل المالك في المشروع')}${inp('owner','title','صفته')}${inp('owner','phone','جواله','tel',3,'dir="ltr"')}${inp('owner','email','بريده','email',3,'dir="ltr"')}${inp('owner','ref','رقم العقد / أمر الشراء','text',3)}${inp('owner','consultant','الاستشاري','text',3)}</div>
    <div class="mt-2 small fw-bold">الشعارات</div>${['client','consultant','owner'].some(k=>L[k])?`<div class="pa-logos">${['client','consultant','owner'].filter(k=>L[k]).map(k=>`<img src="${esc(L[k])}" alt="">`).join('')}</div>`:'<div class="small text-muted">لا شعارات بعد — تُضاف من ملف العميل ← «تعديل الاشتراك والشعارات».</div>'}`,
   other:`<div class="row g-2">${inp('other','buildings','عدد المباني المتوقع','number',3,'min="0"')}${inp('other','visits','مدة كل زيارة / الإنتاجية المتوقعة','text',9)}${ta('other','deliverables','المخرجات المطلوبة','سجل الأصول بالصور\nتقرير لكل مبنى\nملصقات QR')}${ta('other','notes','بيانات وملاحظات أخرى')}</div>`};
  box.innerHTML=`<div class="d-flex align-items-center gap-2 flex-wrap mb-3"><b data-kpi="pp98agr" data-val="${agrN98(a)},6">${agrN98(a)} من 6 بنود متفق عليها</b><div class="pa-bar"><i style="width:${Math.round(agrN98(a)/6*100)}%"></i></div>
    ${a.agreed_at?`<span class="pp-chip ok">معتمد ${esc(fmtYmd(a.agreed_at))} — ${esc(a.agreed_by||'')}</span>`:''}</div>
   ${AGR98.map(([k,l,ic],i)=>`<section class="pa-st ${a.ok[k]?'done':''}" data-pa98="${k}"><div class="hd"><span class="no">${a.ok[k]?'✓':i+1}</span><b><i class="bi ${ic} me-1"></i>${l}</b>
     <label class="ms-auto small"><input type="checkbox" data-pok="${k}" ${a.ok[k]?'checked':''}> تم الاتفاق مع المالك</label></div><div class="bd">${body[k]}</div></section>`).join('')}
   <div class="d-flex gap-2 flex-wrap"><button type="button" class="btn btn-primary btn-sm" id="pa98Save">💾 حفظ الاتفاق</button><button type="button" class="btn btn-success btn-sm" id="pa98Agree" ${agrN98(a)<6?'disabled':''}>✅ اعتماد الاتفاق</button>
    <button type="button" class="btn btn-outline-secondary btn-sm" id="pa98Print">🖨️ وثيقة الاتفاق</button><span class="small text-muted align-self-center">أي تعديل بعد الاعتماد يعيد الاتفاق إلى «غير معتمد».</span></div>`;
  const read=()=>{const o={ok:{}};$$('[data-pok]',box).forEach(x=>{if(x.checked)o.ok[x.dataset.pok]=true});
    $$('[data-pa]',box).forEach(x=>{const [s,k]=x.dataset.pa.split('.'),v=x.value.trim();if(!k){if(v)o[s]=v;return}if(v===''||v==null)return;(o[s]=o[s]||{})[k]=x.type==='number'?Number(v):v});
    if(a.agreed_at){o.agreed_at=a.agreed_at;o.agreed_by=a.agreed_by}return o};
  $$('[data-pok]',box).forEach(x=>x.onchange=()=>{const n=$$('[data-pok]',box).filter(y=>y.checked).length;$('#pa98Agree').disabled=n<6;x.closest('.pa-st').classList.toggle('done',x.checked)});
  const save=async(agree,name)=>{const o=read(),cmp=JSON.stringify,base={...(r.agreement||{})};
    const x=await rpc98('nv_cproj_agreement',{p_id:r.id,p_agreement:o,p_agree:!!agree,p_name:name||null});if(!agree&&base.agreed_at&&!(x.agreement||{}).agreed_at)toast('عُدّل الاتفاق فعاد «غير معتمد» — اعتمده من جديد.',7000);
    await push98(x,true);await load98().catch(()=>{});drawP98(PP98.list.find(y=>y.id===r.id)||x);return x};
  $('#pa98Save').onclick=async()=>{const b=$('#pa98Save');b.disabled=true;try{await save(false);toast('حُفظ الاتفاق.')}catch(e){toast(err98(e.message),8000);b.disabled=false}};
  $('#pa98Agree').onclick=async()=>{const nm=prompt('اسم من اعتمد الاتفاق (عن المالك):',(read().approver||{}).name||'');if(!nm)return;try{await save(true,nm);toast('اعتُمد اتفاق المشروع.')}catch(e){toast(err98(e.message),8000)}};
  $('#pa98Print').onclick=()=>print98(r,read(),c)}
function print98(r,a,c){const L=c.logos||{},w=window.open('','_blank');if(!w){toast('اسمح بالنوافذ المنبثقة للطباعة.');return}
  const kv=(o,M)=>M.filter(([k])=>o&&o[k]!=null&&o[k]!=='').map(([k,l])=>`<tr><th>${l}</th><td>${esc(String(o[k])).replace(/\n/g,'<br>')}</td></tr>`).join('')||'<tr><td colspan="2" class="mt">—</td></tr>';
  const sec=[['approver',kv(a.approver,[['name','الاسم'],['title','الصفة'],['org','الجهة'],['email','البريد'],['phone','الجوال'],['method','طريقة الاعتماد'],['note','ملاحظات']])],
   ['levels',kv(a.levels,[['n','عدد المستويات'],['names','الأسماء'],['note','ملاحظات']])],['scope',kv(a.scope,[['incl','المشمول'],['excl','غير المشمول'],['note','ملاحظات']])],
   ['kind',`<tr><th>النوع</th><td>${esc((KIND98[r.kind]||[r.kind])[0])} — ${esc((KIND98[r.kind]||['',''])[1])}</td></tr>${a.kind_note?`<tr><th>الوصف</th><td>${esc(a.kind_note).replace(/\n/g,'<br>')}</td></tr>`:''}`],
   ['owner',`<tr><th>المالك</th><td>${esc(r.client_name||'')} (${esc(r.client_code||'')})</td></tr>`+kv(a.owner,[['rep','الممثل'],['title','الصفة'],['phone','الجوال'],['email','البريد'],['ref','رقم العقد'],['consultant','الاستشاري']])],
   ['other',kv(a.other,[['buildings','عدد المباني'],['visits','الإنتاجية'],['deliverables','المخرجات'],['notes','ملاحظات']])]];
  w.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>اتفاق المشروع ${esc(r.code)}</title><link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;700&display=swap" rel="stylesheet">
   <style>body{font-family:Cairo,Tahoma,sans-serif;color:#0f172a;margin:0}.pg{max-width:190mm;margin:0 auto;padding:12mm 0}h1{font-size:21px;margin:8px 0 2px}h2{font-size:15px;margin:16px 0 6px;border-bottom:2px solid #2563eb;padding-bottom:3px}
   table{width:100%;border-collapse:collapse;font-size:13px}th,td{border:1px solid #cbd5e1;padding:5px 8px;text-align:start;vertical-align:top}th{width:32%;background:#f8fafc}.mt{color:#64748b}.lg{display:flex;justify-content:space-between;align-items:center;gap:10px}.lg img{max-height:54px;max-width:150px}
   .sig{display:grid;grid-template-columns:1fr 1fr;gap:30px;margin-top:30px}.sig div{border-top:1px solid #0f172a;padding-top:6px;text-align:center;font-size:13px}.ok{color:#166534}@page{size:A4;margin:10mm}</style></head><body><div class="pg">
   <div class="lg">${['client','consultant','owner'].map(k=>L[k]?`<img src="${esc(L[k])}" alt="">`:'<span></span>').join('')}</div>
   <h1>اتفاق المشروع: ${esc(r.name)}</h1><div class="mt">رمز المشروع ${esc(r.code)} · المالك ${esc(r.client_name||'')} (${esc(r.client_code||'')}) · ${esc(r.starts_on||'')}${r.ends_on?' ← '+esc(r.ends_on):''}</div>
   ${sec.map(([k,h],i)=>`<h2>${i+1}. ${AGR98.find(x=>x[0]===k)[1]} ${a.ok&&a.ok[k]?'<span class="ok">✓ متفق عليه</span>':''}</h2><table>${h}</table>`).join('')}
   ${a.agreed_at?`<p class="ok"><b>اعتُمد الاتفاق في ${esc(fmtYmd(a.agreed_at))} — ${esc(a.agreed_by||'')}</b></p>`:''}
   <div class="sig"><div>عن المالك<br>${esc((a.owner||{}).rep||'')}</div><div>عن مقدّم الخدمة</div></div></div><script>document.fonts.ready.then(()=>setTimeout(()=>print(),300))<\/script></body></html>`);w.document.close()}
/* the owner (client) profile: code and its projects */
async function pp98ClientTab(c,box){box.innerHTML=skel(120);try{await load98()}catch(e){box.innerHTML=`<div class="alert alert-warning">${esc(err98(e.message))}</div>`;return}
  const L=PP98.list.filter(r=>r.client_id===c.id);
  box.innerHTML=`<div class="card"><div class="card-header d-flex align-items-center flex-wrap gap-2"><h3 class="card-title mb-0">مشاريع ${esc(c.name)} (${nf(L.length)})</h3>
   <a class="btn btn-sm btn-outline-secondary ms-auto" href="#admin/pprojects?c=${esc(c.id)}">في صفحة المشاريع</a><button type="button" class="btn btn-sm btn-primary" id="c98New"><i class="bi bi-plus-lg"></i> مشروع جديد لهذا المالك</button></div>
   ${L.length?`<div class="table-responsive"><table class="table table-sm align-middle mb-0" id="c98T"><thead><tr><th>المشروع</th><th>النوع</th><th>الحالة</th><th>الاتفاق</th><th></th></tr></thead><tbody>${L.map(r=>`<tr data-c98p="${esc(r.id)}"><td><b>${esc(r.name)}</b> <span class="pp-chip code">${esc(r.code)}</span></td><td><span class="pp-chip ${esc(r.kind)}">${esc((KIND98[r.kind]||[r.kind])[0])}</span></td><td><span class="pp-chip ${esc(r.status)}">${esc(ST98[r.status]||r.status)}</span></td><td>${agrTxt98(r.agreement)}</td><td><a class="btn btn-sm btn-outline-primary" href="#admin/pprojects/${esc(r.id)}">فتح</a></td></tr>`).join('')}</tbody></table></div>`
   :`<div class="card-body">${emptyBox('bi-kanban','لا مشاريع لهذا المالك بعد','أنشئ أول مشروع له.','')}</div>`}</div>`;
  $('#c98New').onclick=()=>new98(c.id)}
async function c98Code(c){const v=prompt(`كود المالك «${c.name}» (حروف إنجليزية وأرقام و - _):`,c.code||'');if(v==null)return null;try{const x=await rpc98('nv_client_set_code',{p_client:c.id,p_code:v});c.code=x;toast('حُفظ كود المالك '+x);return x}catch(e){toast(err98(e.message),7000);return null}}
window.vPProj98=vPProj98;window.pp98ClientTab=pp98ClientTab;window.c98Code=c98Code;
/* clients list: the owner code on every card */
{const _vc=vClients;vClients=async function(){const r=await _vc.apply(this,arguments);if(!$('#clientBox'))return r;
  let list=[];try{list=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]}catch(e){return r}
  for(const c of list){const eb=document.querySelector(`[data-client-edit="${c.id}"]`);const h=eb&&eb.closest('.card-body')?.querySelector('h5');if(!h||h.querySelector('[data-ccode]'))continue;
    h.insertAdjacentHTML('beforeend',` <span class="pp-chip code c98-code" data-ccode="${esc(c.id)}">${esc(c.code||'—')}</span>`)}
  return r}}
</script>
