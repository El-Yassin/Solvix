<style id="nv-nv77">
.p77-k{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:10px;margin-bottom:14px}
.p77-k>div{background:var(--bs-body-bg);border:1px solid var(--bs-border-color);border-radius:12px;padding:10px 12px}
.p77-k span{display:block;font-size:.76rem;color:var(--bs-secondary-color)}.p77-k b{font-size:1.35rem;font-variant-numeric:tabular-nums}
.p77-bar{height:8px;border-radius:4px;background:var(--bs-tertiary-bg);overflow:hidden}.p77-bar i{display:block;height:100%;background:#0ca30c}
.p77-so{display:inline-block;font-size:.72rem;border-radius:999px;padding:1px 9px;font-weight:700}
.p77-so.approved{background:#dcfce7;color:#15803d}.p77-so.rejected{background:#fee2e2;color:#b42318}.p77-so.wait{background:#fef3c7;color:#92400e}.p77-so.none{background:#e2e8f0;color:#475569}
.p77-t td,.p77-t th{vertical-align:middle;font-size:.86rem}.p77-t td.nm{min-width:170px}
.rep77 .nv73-c,.rep77 .nv73-b,.rep77 .nv73-ok{display:none!important}
.h77-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(210px,1fr));gap:6px 14px}.h77-grid label{display:flex;gap:8px;align-items:center;font-size:.9rem}
</style>
<script id="nv-nv77">
/* NV77 — phase 4 + the owner's requests (migration 059):
   (1) «ممثل العميل» (staff role client): the database lets him read only the sent assets / buildings / projects of the projects set for him;
       in the app he works like a read-only user with a short sidebar (portal, buildings, assets, map, reports, analysis) and the portal page
       #admin/portal (progress per project and building, sign-off of completed buildings / projects when the contract includes it).
   (2) the platform owner: «إدارة المنصة» (companies, subscriptions, contracts, client requests) only for Admins with the platform flag,
       delegated from «إدارة النظام» (platOn() in admin.js).
   (3) pages per person: the system Admin hides admin pages for any account (nv_staff.hide); hidden pages leave the sidebar and do not open.
       This is a display rule; what a person may change or delete stays governed by the permissions table. */
{const _s=Cloud.setMe;Cloud.setMe=async function(me,uid){const cl=!!(me&&me.role==='client');this.rep77=cl;this.platform=me&&('platform' in me)?!!me.platform:undefined;
  this.hide=me&&Array.isArray(me.hide)?me.hide:[];this.projects=cl?(me.projects||null):null;return _s.call(this,cl?{...me,role:'reader'}:me,uid)}}
{const _as=afterSignIn;afterSignIn=function(me,em){return _as.call(this,me&&me.role==='client'?{...me,role:'reader'}:me,em)}}
const PAGES77=[['dashboard','لوحة التحكم'],['tasks','مهامي'],['projects','المشاريع'],['schools','المباني'],['map','خريطة المباني'],['employees','المستخدمون'],['asset-types','بيانات المشروع (الدليل والقوائم والنماذج)'],['survey','خطة الحصر وفرق المباني'],['inventory44','خطط الجرد والمطابقة والنقل'],
  ['live','المتابعة المباشرة'],['collections','أعمال الحصر'],['production','الإنتاج اليومي والغرف'],['review','مراجعة الصور وملصقات QR'],['quality','جودة البيانات'],['exceptions','سجل تعذّر الوصول'],['conflicts','تعارضات المزامنة'],['approvals','اعتماد الحصر'],
  ['reports','التقارير'],['analytics','تحليل الأصول'],['data','البيانات والنسخ'],['portal','بوابة العميل (التسليم)'],['guide','دليل المنصة'],['releases','الإصدارات والفحص'],['trash','سلة المحذوفات']];
const ALIAS77={template:'projects','asset-categories':'asset-types','asset-conditions':'asset-types','room-names':'asset-types','site-form':'asset-types','asset-fields':'asset-types',label:'asset-types','room-templates':'asset-types','approval-path':'asset-types',users:'employees',piece44:'inventory44'};
const CLIENT77=['portal','schools','collections','map','reports','analytics'];
function key77(h){const m=String(h||'').replace(/^#/,'').split('?')[0].split('/');return m[0]!=='admin'?'':(m[1]||'dashboard')}
function hidden77(k){k=ALIAS77[k]||k;if(!window.Cloud||!Cloud.on||isSys()||!k)return false;if(Cloud.rep77)return !CLIENT77.includes(k);return (Cloud.hide||[]).includes(k)}
PAGE_META.portal=['bi-clipboard-data','تقدم مشاريعك واعتماد التسليم'];
{const _n=navItem;navItem=function(href){if(window.Cloud&&Cloud.rep77&&href==='#admin')return _n('#admin/portal','bi-clipboard-data','بوابة العميل',key77(location.hash)==='portal');
  if(!(window.Cloud&&Cloud.rep77)&&href==='#admin/approvals'&&Cloud.on&&Cloud.sub&&Cloud.sub.signoff&&!hidden77('portal')){/* management also reaches the sign-off records */return _n.apply(this,arguments)+_n('#admin/portal','bi-clipboard-data','اعتماد التسليم من العميل',key77(location.hash)==='portal')}
  if(window.Cloud&&Cloud.rep77&&/\/create\b/.test(href))return '';
  return hidden77(key77(href))?'':_n.apply(this,arguments)}}
{const _t=navTree;navTree=function(icon,label,open,items){return (items||[]).filter(Boolean).length?_t.apply(this,arguments):''}}
{const _a=adminShell;adminShell=function(active,title,content){const k=key77(location.hash);
  if(window.Cloud&&Cloud.on&&Cloud.rep77&&k==='dashboard'){setTimeout(()=>go('#admin/portal'),0);return _a.call(this,active,title,`<div hidden>${content}</div>${skel(120)}`)}
  if(hidden77(k))return _a.call(this,active,title,`<div hidden data-h77>${content}</div>`+emptyBox('bi-eye-slash','هذه الصفحة غير متاحة لحسابك','يحدد مدير النظام الصفحات التي تظهر لكل مستخدم. تواصل معه إن احتجت إليها.',`<a class="btn btn-primary" href="${Cloud.rep77?'#admin/portal':'#admin'}">العودة</a>`));
  if(window.Cloud&&Cloud.rep77){/* database upgrade notices are for the provider's team, not the client */const d=Cloud.dbOld;Cloud.dbOld=null;try{return _a.apply(this,arguments)}finally{Cloud.dbOld=d}}
  return _a.apply(this,arguments)}}
{const _a2=adminShell;adminShell=function(){const r=_a2.apply(this,arguments);document.body.classList.toggle('rep77',!!(window.Cloud&&Cloud.rep77));return r}}
/* a client representative never sees edit buttons: he has no edit permission anyway (server), the app treats him as read only */
{const _c=can;can=function(p){if(window.Cloud&&Cloud.on&&Cloud.rep77)return p==='view'||p==='export';return _c.apply(this,arguments)}}

/* ---------- the portal ---------- */
const SO77={approved:'معتمد',rejected:'مرفوض — يحتاج معالجة',wait:'جاهز للاعتماد',none:'قيد التنفيذ'};
async function so77Load(){try{const r=await (await Cloud.sb()).rpc('nv_signoff_list');if(r.error)throw Error(r.error.message);return r.data||{rows:[]}}catch(e){return {error:e.message,rows:[]}}}
function so77Last(rows,kind,ref){return (rows||[]).find(x=>x.kind===kind&&x.ref===ref)||null}
async function vPortal77(){if(!(Cloud.on&&(Cloud.rep77||can('view'))))return go('#admin');const h=location.hash;
  if(!$('#p77Box'))adminShell('portal','بوابة العميل',`<div id="p77Box">${skel(220)}</div>`);await P74.load();const so=await so77Load();if(location.hash!==h||!$('#p77Box'))return;
  const st=schoolStats(),projs=P74.all(),sch=S.schools.filter(s=>s.status==='active'),sent=S.collections.filter(c=>c.submitted_at&&c.type_id);
  const per=L=>{const n=L.length,done=L.filter(s=>s.completed_at).length,ids=new Set(L.map(s=>s.id)),a=sent.filter(c=>ids.has(c.school_id));
    return {n,done,pct:n?Math.round(done/n*100):0,assets:a.reduce((x,c)=>x+(+c.quantity||1),0),rec:a.length,photo:a.filter(c=>c.asset_image).length,label:a.filter(c=>c.label_check==='ok').length}};
  const T=per(sch),en=!!so.enabled,canSign=en&&Cloud.rep77&&so.can;
  /* NV143: sign-off is decided per project (its own value, else the contract) */
  const dflt=so.default!==undefined?!!so.default:en,enOf=pid=>{const p=pid&&P74.get(pid),v=so.projects&&pid&&so.projects[pid];return typeof v==='boolean'?v:p&&typeof p.signoff==='boolean'?p.signoff:dflt},canOf=pid=>enOf(pid)&&canSign;
  const stOf=(kind,ref,ready)=>{const x=so77Last(so.rows,kind,ref);return x?x.decision:ready?'wait':'none'};
  const chip=(k,x)=>`<span class="p77-so ${k}" ${x?`title="${esc((x.by_name||'')+' — '+ymdhms(x.at)+(x.note?' — '+x.note:''))}"`:''}>${SO77[k]}</span>`;
  const groups=[...projs.map(p=>({p,L:sch.filter(s=>s.project_id===p.id)})).filter(g=>g.L.length),...(sch.some(s=>!s.project_id||!P74.get(s.project_id))?[{p:null,L:sch.filter(s=>!s.project_id||!P74.get(s.project_id))}]:[])];
  const row=s=>{const x=st.get(s.id),k=stOf('building',s.id,!!s.completed_at),last=so77Last(so.rows,'building',s.id),a=sent.filter(c=>c.school_id===s.id);
    return `<tr data-p77b="${esc(s.id)}" data-st="${k}"><td class="nm"><b>${esc(s.name)}</b><div class="small text-muted">${esc(s.ident||'')}</div></td><td>${esc(SCH_ST[schoolState(s,x)]||'')}</td><td class="num">${nf(a.reduce((y,c)=>y+(+c.quantity||1),0))}</td>
     <td class="num">${nf(a.filter(c=>c.asset_image).length)}</td><td>${s.completed_at?esc(fmtYmd(s.completed_at)):'—'}</td><td>${enOf(s.project_id)?chip(k,last):'—'}${last&&last.decision==='rejected'&&last.note?`<div class="small text-danger">${esc(last.note)}</div>`:''}</td>
     <td class="text-nowrap"><a class="btn btn-sm btn-outline-primary" href="#admin/collections/building/${encodeURIComponent(s.id)}">الأصول</a> <button type="button" class="btn btn-sm btn-outline-secondary" data-p77rep="${esc(s.id)}">تقرير</button>
     ${canOf(s.project_id)&&s.completed_at&&k!=='approved'?`<button type="button" class="btn btn-sm btn-success" data-p77ok="building:${esc(s.id)}">اعتماد</button> <button type="button" class="btn btn-sm btn-outline-danger" data-p77no="building:${esc(s.id)}">رفض</button>`:''}</td></tr>`};
  $('#p77Box').innerHTML=`${Cloud.rep77?`<div class="alert alert-info py-2 small"><i class="bi bi-person-badge me-1"></i>حساب ممثل العميل: تعرض الصفحة ${Cloud.projects&&Cloud.projects.length?'مشاريعك المحددة فقط':'كل مشاريعك'} للقراءة${en?'، ويمكنك اعتماد تسليم المباني والمشاريع المكتملة':''}.</div>`:''}
   ${so.error?`<div class="alert alert-warning small">سجل الاعتماد غير متاح: ${esc(so.error)} — شغّل solvix_setup.sql المحدَّث (ترقية 059).</div>`:''}
   <div class="p77-k" data-kpi="portal77" data-val="${T.n},${T.done},${T.pct},${T.rec}"><div><span>المباني</span><b>${nf(T.n)}</b></div><div><span>المكتملة</span><b>${nf(T.done)}</b></div><div><span>نسبة الإنجاز</span><b>${T.pct}%</b><div class="p77-bar"><i style="width:${T.pct}%"></i></div></div>
    <div><span>الأصول المحصورة</span><b>${nf(T.assets)}</b></div><div><span>سجلات بصورة</span><b>${nf(T.photo)}</b></div><div><span>ملصقات مؤكدة</span><b>${nf(T.label)}</b></div>
    ${en?`<div><span>مبانٍ معتمدة</span><b>${nf(sch.filter(s=>stOf('building',s.id,!!s.completed_at)==='approved').length)}</b></div>`:''}</div>
   ${groups.map(({p,L})=>{const g=per(L),ready=!!p&&g.n>0&&g.done===g.n,k=p?stOf('project',p.id,ready):'none',last=p&&so77Last(so.rows,'project',p.id);
     return `<div class="card mb-3" data-p77p="${esc(p?p.id:'')}"><div class="card-header d-flex flex-wrap gap-2 align-items-center"><h3 class="card-title mb-0 me-auto">${p?esc(p.code+' — '+p.name):'مبانٍ بلا مشروع'}</h3>
      <span class="small text-muted">${nf(g.done)} / ${nf(g.n)} مبنى · ${nf(g.assets)} أصل</span><div class="p77-bar" style="width:120px"><i style="width:${g.pct}%"></i></div><b>${g.pct}%</b>
      ${p&&enOf(p.id)?chip(k,last):''}${p&&canOf(p.id)&&ready&&k!=='approved'?`<button type="button" class="btn btn-sm btn-success" data-p77ok="project:${esc(p.id)}">اعتماد تسليم المشروع</button> <button type="button" class="btn btn-sm btn-outline-danger" data-p77no="project:${esc(p.id)}">رفض</button>`:''}</div>
      <div class="table-responsive"><table class="table table-sm table-hover mb-0 p77-t"><thead><tr><th>المبنى</th><th>الحالة</th><th>الأصول</th><th>بصورة</th><th>اكتمل</th><th>اعتماد العميل</th><th></th></tr></thead><tbody>${L.map(row).join('')}</tbody></table></div></div>`}).join('')||emptyBox('bi-buildings','لا توجد مبانٍ بعد','ستظهر المباني هنا عند بدء الحصر في مشاريعك.')}
   ${en&&so.rows.length?`<div class="card"><div class="card-header"><h3 class="card-title">سجل الاعتماد</h3></div><div class="table-responsive"><table class="table table-sm mb-0" id="p77Log"><thead><tr><th>الوقت</th><th>النوع</th><th>القرار</th><th>بواسطة</th><th>الأصول</th><th>ملاحظة</th></tr></thead><tbody>
    ${so.rows.map(x=>`<tr><td class="small text-nowrap">${esc(ymdhms(x.at))}</td><td>${x.kind==='project'?'مشروع':'مبنى'}: ${esc((x.snapshot||{}).name||x.ref)}</td><td>${chip(x.decision)}</td><td>${esc(x.by_name||'')}</td><td class="num">${nf((x.snapshot||{}).assets||0)}</td><td class="small">${esc(x.note||'')}</td></tr>`).join('')}</tbody></table></div></div>`:''}`;
  $$('[data-p77rep]').forEach(b=>b.onclick=()=>buildingReport48(b.dataset.p77rep));
  const act=async(spec,dec)=>{const [kind,ref]=spec.split(':');let note='';
    if(dec==='rejected'){note=prompt('سبب الرفض (يظهر للفريق لمعالجته):');if(note==null)return;if(note.trim().length<3)return toast('اكتب سبب الرفض.',4000)}
    else{const q=prompt(kind==='project'?'اعتماد تسليم المشروع كاملاً. ملاحظة (اختيارية):':'اعتماد تسليم هذا المبنى. ملاحظة (اختيارية):','');if(q==null)return;note=q}
    try{const r=await (await Cloud.sb()).rpc('nv_signoff_act',{p_kind:kind,p_ref:ref,p_decision:dec,p_note:note});if(r.error)throw Error(r.error.message);if(dec==='rejected'&&r.data&&r.data.id)(await Cloud.sb()).functions.invoke('solvix-mail',{body:{kind:'signoff',id:r.data.id}}).catch(()=>{});toast(dec==='approved'?'تم الاعتماد.':'سُجّل الرفض وسيُبلَّغ الفريق.',4000);vPortal77()}
    catch(e){toast(so77Err(e.message),7000)}};
  $$('[data-p77ok]').forEach(b=>b.onclick=()=>act(b.dataset.p77ok,'approved'));$$('[data-p77no]').forEach(b=>b.onclick=()=>act(b.dataset.p77no,'rejected'))}
const so77Err=m=>({'sign-off not in contract':'اعتماد التسليم غير مشمول في العقد.','building not completed':'المبنى لم يكتمل بعد.','project not completed':'لم تكتمل كل مباني المشروع.','reason required':'اكتب سبب الرفض.','subscription ended':'انتهى الاشتراك.'})[Object.keys({'sign-off not in contract':1,'building not completed':1,'project not completed':1,'reason required':1,'subscription ended':1}).find(k=>String(m).includes(k))]||m;

/* ---------- users page: the client representative's projects ---------- */
{const _l=loadStaff;loadStaff=async function(){await _l.apply(this,arguments);const box=$('#staffBox');if(!box||!canUsers())return;
  let rows=[];try{rows=Cloud.chk(await (await Cloud.sb()).from('nv_staff').select('user_id,role,projects,name'))||[]}catch(e){return}await P74.load();
  for(const u of rows.filter(r=>r.role==='client')){const sel=box.querySelector(`[data-role="${CSS.escape(u.user_id)}"]`);if(!sel)continue;const td=sel.closest('tr').lastElementChild;if(td.querySelector('[data-cproj]'))continue;
    const n=u.projects&&u.projects.length;td.insertAdjacentHTML('afterbegin',`<button type="button" class="btn btn-sm btn-outline-primary me-1" data-cproj="${esc(u.user_id)}" title="المشاريع التي يراها">المشاريع: ${n?nf(n):'الكل'}</button>`)}
  $$('[data-cproj]',box).forEach(b=>b.onclick=()=>{const u=rows.find(r=>r.user_id===b.dataset.cproj);cproj77(u)})}}
function cproj77(u){const all=P74.all(),cur=new Set(u.projects||[]);document.getElementById('cp77')?.remove();
  document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="cp77" tabindex="-1"><div class="modal-dialog modal-dialog-centered"><div class="modal-content"><div class="modal-header"><h5 class="modal-title">مشاريع ${esc(u.name||'')}</h5><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="إغلاق"></button></div>
   <div class="modal-body"><label class="d-flex gap-2 mb-2 fw-bold"><input type="checkbox" id="cp_all" ${cur.size?'':'checked'}> كل المشاريع (وما يُضاف لاحقاً)</label><div class="h77-grid">${all.map(p=>`<label><input type="checkbox" data-cp="${esc(p.id)}" ${cur.has(p.id)?'checked':''} ${cur.size?'':'disabled'}> ${esc(p.code+' — '+p.name)}</label>`).join('')||'<span class="text-muted small">لا توجد مشاريع؛ سيرى كل المباني.</span>'}</div>
   <p class="small text-muted mt-2 mb-0">${u.role==='client'||u.role==='owner_rep'||u.role==='consultant_rep'?'يرى الأصول المرسلة فقط في مباني هذه المشاريع، للقراءة.':'لا يرى ولا يعدّل إلا مباني هذه المشاريع وأصولها.'}</p></div><div class="modal-footer"><button class="btn btn-primary" id="cp_save">حفظ</button></div></div></div></div>`);
  const el=document.getElementById('cp77'),m=bootstrap.Modal.getOrCreateInstance(el);el.addEventListener('hidden.bs.modal',()=>el.remove(),{once:true});
  const all0=el.querySelector('#cp_all');all0.onchange=()=>$$('[data-cp]',el).forEach(x=>{x.disabled=all0.checked;if(all0.checked)x.checked=false});
  el.querySelector('#cp_save').onclick=async()=>{const ids=all0.checked?null:$$('[data-cp]',el).filter(x=>x.checked).map(x=>x.dataset.cp);if(ids&&!ids.length)return toast('اختر مشروعاً واحداً على الأقل، أو «كل المشاريع».',4000);
    try{Cloud.chk(await (await Cloud.sb()).rpc('nv_staff_projects',{p_user:u.user_id,p_projects:ids}));m.hide();toast('تم حفظ المشاريع.');vEmployees()}catch(e){toast(e.message,6000)}};m.show()}

/* ---------- «إدارة النظام»: pages per person, and the platform owner switch ---------- */
{const _v=vSystem;vSystem=async function(){await _v.apply(this,arguments);if(!isSys()||!Cloud.on||!$('[data-pane="staff"]'))return;
  let staff=[];try{staff=Cloud.chk(await (await Cloud.sb()).rpc('nv_staff_list'))||[]}catch(e){return}
  // pages: a button per management account in the permissions table
  const rows=$$('[data-pane="staff"] tbody tr');
  for(const tr of rows){const x=tr.querySelector('[data-pw="s"][data-id]');if(!x||tr.querySelector('[data-h77u]'))continue;const u=staff.find(s=>s.user_id===x.dataset.id);if(!u)continue;const n=(u.hide||[]).length;
    tr.lastElementChild.insertAdjacentHTML('beforeend',`<button type="button" class="btn btn-sm ${n?'btn-warning':'btn-outline-secondary'} ms-1" data-h77u="${esc(u.user_id)}" title="الصفحات التي تظهر له">👁️ الصفحات${n?` (${nf(n)} مخفية)`:''}</button>`)}
  $$('[data-h77u]').forEach(b=>b.onclick=()=>hide77Dlg(staff.find(s=>s.user_id===b.dataset.h77u)));
  // platform owner: on the platform's own project, for the platform owner
  if(platOn()&&Cloud.platform){for(const cb of $$('[data-adm]')){const u=staff.find(s=>s.user_id===cb.dataset.adm);if(!u||cb.parentElement.parentElement.querySelector('[data-plat]'))continue;
      cb.closest('td,div').insertAdjacentHTML('afterend',`<label class="small d-inline-flex gap-1 align-items-center ms-2" title="يرى «إدارة المنصة»: الشركات والاشتراكات والعقود وطلبات العملاء"><input type="checkbox" data-plat="${esc(u.user_id)}" ${u.platform?'checked':''}> مالك المنصة</label>`)}
    $$('[data-plat]').forEach(x=>x.onchange=async()=>{try{Cloud.chk(await (await Cloud.sb()).rpc('nv_platform_set',{p_user:x.dataset.plat,p_on:x.checked}));toast(x.checked?'أصبح يرى «إدارة المنصة».':'لم يعد يرى «إدارة المنصة».')}
      catch(e){x.checked=!x.checked;toast(/at least one/.test(e.message)?'يجب أن يبقى مالك واحد للمنصة على الأقل.':/Admin first/.test(e.message)?'اجعل الحساب Admin أولاً.':e.message,6000)}})}}}
function hide77Dlg(u){if(!u)return;const cur=new Set(u.hide||[]);document.getElementById('h77')?.remove();
  document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="h77" tabindex="-1"><div class="modal-dialog modal-lg modal-dialog-centered"><div class="modal-content"><div class="modal-header"><h5 class="modal-title">الصفحات التي يراها ${esc(u.name||u.email)}</h5><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="إغلاق"></button></div>
   <div class="modal-body"><p class="small text-muted">✔ = تظهر له. الصفحة المخفية تختفي من قائمته ولا تفتح له. ما يستطيع تعديله أو حذفه يبقى حسب جدول الصلاحيات.</p>
   <div class="d-flex gap-2 mb-2"><button type="button" class="btn btn-sm btn-outline-secondary" data-h77a="1">إظهار الكل</button><button type="button" class="btn btn-sm btn-outline-secondary" data-h77a="0">إخفاء الكل</button></div>
   <div class="h77-grid">${PAGES77.map(([k,l])=>`<label><input type="checkbox" data-h77="${k}" ${cur.has(k)?'':'checked'}> ${esc(l)}</label>`).join('')}</div></div>
   <div class="modal-footer"><button class="btn btn-primary" id="h77Save">حفظ</button></div></div></div></div>`);
  const el=document.getElementById('h77'),m=bootstrap.Modal.getOrCreateInstance(el);el.addEventListener('hidden.bs.modal',()=>el.remove(),{once:true});
  $$('[data-h77a]',el).forEach(b=>b.onclick=()=>$$('[data-h77]',el).forEach(x=>x.checked=b.dataset.h77a==='1'));
  el.querySelector('#h77Save').onclick=async()=>{const hide=$$('[data-h77]',el).filter(x=>!x.checked).map(x=>x.dataset.h77);
    try{Cloud.chk(await (await Cloud.sb()).rpc('nv_staff_hide',{p_user:u.user_id,p_hide:hide.length?hide:null}));m.hide();toast(hide.length?`تم — ${nf(hide.length)} صفحة مخفية عنه.`:'تم — تظهر له كل الصفحات.');vSystem()}catch(e){toast(e.message,6000)}};m.show()}

/* ---------- provider: client accounts and sign-off in the client's subscription and contract ---------- */
{const _vc=vClients;vClients=async function(){await _vc.apply(this,arguments);const f=$('#clientForm');if(!f||$('#cl_max_client'))return;
  const anchor=$('#cl_max_projects');if(!anchor)return;const col=anchor.closest('[class^="col"]');
  col.insertAdjacentHTML('afterend',`<div class="col-md-4"><label class="form-label small fw-bold" for="cl_max_client">حسابات ممثلي العميل</label><input class="form-control" id="cl_max_client" type="number" min="0" step="1" placeholder="بلا حد"></div>
   <div class="col-md-4 d-flex align-items-end"><label class="small"><input type="checkbox" id="cl_signoff"> العميل يعتمد تسليم المباني والمشاريع</label></div>`);
  let list=[];try{list=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]}catch(e){}
  $$('[data-client-edit]').forEach(b=>b.addEventListener('click',()=>{const c=list.find(x=>x.id===b.dataset.clientEdit)||{};$('#cl_max_client').value=c.max_client??'';$('#cl_signoff').checked=!!c.signoff}))}}
{const _ca=clientAction;clientAction=async function(action,values={}){if((action==='create'||action==='save')&&values.client&&$('#cl_max_client')){const v=$('#cl_max_client').value.trim();values={...values,client:{...values.client,max_client:v,signoff:$('#cl_signoff').checked}}}return _ca.call(this,action,values)}}
</script>
