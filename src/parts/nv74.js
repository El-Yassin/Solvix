<style id="nv-nv74">
.p74-sw{display:flex;align-items:center;gap:6px;margin-inline-start:.5rem}
.p74-sw select{max-width:240px;font-weight:700;border-color:#c7d2fe;background-color:#eef2ff;color:#1e3a8a}
.p74-sw select.on{background-color:#2563eb;color:#fff;border-color:#2563eb}
.p74-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(320px,1fr));gap:14px}
.p74-card{background:var(--bs-body-bg);border:1px solid var(--bs-border-color);border-radius:16px;padding:16px;position:relative;overflow:hidden;display:flex;flex-direction:column;gap:8px}
.p74-card:before{content:"";position:absolute;inset:0 0 auto 0;height:4px;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
.p74-card.closed{opacity:.75}.p74-card.closed:before{background:#94a3b8}.p74-card.paused:before{background:#eda100}
.p74-card .hd{display:flex;align-items:flex-start;gap:10px}.p74-card .hd h3{font-size:1.05rem;margin:0;flex:1}
.p74-card .code{font-family:monospace;font-size:.78rem;color:#1d4ed8;background:#eef2ff;border-radius:6px;padding:1px 6px}
.p74-st{font-size:.75rem;padding:2px 10px;border-radius:999px;font-weight:700;white-space:nowrap}
.p74-st.active{background:#dcfce7;color:#15803d}.p74-st.paused{background:#fef3c7;color:#a16207}.p74-st.closed{background:#e2e8f0;color:#475569}
.p74-card .meta{font-size:.82rem;color:var(--bs-secondary-color);display:flex;flex-wrap:wrap;gap:4px 14px}
.p74-k{display:grid;grid-template-columns:repeat(4,1fr);gap:6px}.p74-k div{border:1px solid var(--bs-border-color);border-radius:10px;padding:4px 8px}
.p74-k span{display:block;font-size:.72rem;color:var(--bs-secondary-color)}.p74-k b{font-size:1.05rem;font-variant-numeric:tabular-nums}
.p74-bar{display:flex;height:8px;border-radius:5px;overflow:hidden;background:var(--bs-tertiary-bg)}.p74-bar i{display:block;height:100%}
.p74-card .btns{display:flex;flex-wrap:wrap;gap:6px;margin-top:auto}.p74-card .btns .btn{font-size:.8rem}
.p74-none{border:1px dashed var(--bs-border-color);border-radius:16px;padding:14px;display:flex;align-items:center;gap:12px;flex-wrap:wrap}
@media (max-width:575px){.p74-sw select{max-width:150px}.p74-k{grid-template-columns:repeat(2,1fr)}}
</style>
<script id="nv-nv74">
/* NV74 — «المشاريع» (#admin/projects, first item of the preparation phase): one client database can run several projects.
   Projects: nv_projects (migration 056) through nv_project_save / nv_project_delete; offline mode keeps them in S.settings.projects74.
   A building belongs to one project (nv_schools.project_id, synced like any building field). The top-bar picker (p74Switch) chooses
   the project every admin page reads (P74.sch / P74.coll in core.js); buildings move between projects from the buildings table
   (bulk «نقل إلى مشروع») or the building form; buildings imported while a project is chosen join it. */
PAGE_META.projects=['bi-kanban','مشاريع هذا العميل: لكل مشروع مبانيه وفرقه وأصوله وتقاريره'];
const P74_ST={active:'نشط',paused:'متوقف مؤقتاً',closed:'مغلق'};
function p74Err(m){m=String(m||'');if(/project code exists/.test(m))return 'رمز المشروع مستخدم لمشروع آخر.';if(/project has buildings/.test(m))return 'لا يمكن حذف مشروع فيه مبانٍ — انقل مبانيه أو أغلق المشروع بدلاً من الحذف.';
  if(/subscription limit reached: projects/.test(m))return 'بلغت حد المشاريع المفتوحة في باقتك — أغلق مشروعاً منتهياً أو اطلب زيادة الباقة.';if(/end before start/.test(m))return 'تاريخ النهاية قبل تاريخ البداية.';
  if(/not allowed|42501/.test(m))return 'لا تملك صلاحية تعديل المشاريع.';return m}
/* save / delete (cloud through the RPCs, offline in the settings) */
P74.saveP=async function(p){if(Cloud.on){const c=await Cloud.sb();Cloud.chk(await c.rpc('nv_project_save',{p}));await this.load();return}
  const L=(S.settings.projects74=S.settings.projects74||[]);if(L.some(x=>x.id!==p.id&&String(x.code).trim().toLowerCase()===String(p.code).trim().toLowerCase()))throw Error('project code exists');
  if(p.starts_on&&p.ends_on&&p.ends_on<p.starts_on)throw Error('end before start');
  const o=L.find(x=>x.id===p.id);if(o)Object.assign(o,p,{updated_at:now()});else L.push(Object.assign({status:'active',client:'',notes:''},p,{id:'p'+uid(),created_at:now(),updated_at:now()}));save('settings')};
P74.delP=async function(id){if(S.schools.some(s=>s.project_id===id))throw Error('project has buildings');
  if(Cloud.on){const c=await Cloud.sb();Cloud.chk(await c.rpc('nv_project_delete',{p_id:id}));await this.load()}else{S.settings.projects74=(S.settings.projects74||[]).filter(x=>x.id!==id);save('settings')}
  if(this.cur()===id)this.set('')};
/* the project picker in the admin top bar */
function p74Switch(){const L=P74.all();if(!L.length)return '';const c=P74.cur(),none=S.schools.some(s=>!s.project_id);
  const o=(v,l)=>`<option value="${esc(v)}" ${c===v?'selected':''}>${esc(l)}</option>`;
  return `<div class="p74-sw"><i class="bi bi-kanban text-primary d-none d-md-inline" aria-hidden="true"></i><select class="form-select form-select-sm ${c?'on':''}" data-p74 aria-label="المشروع المعروض">${o('','كل المشاريع')}${L.filter(p=>p.status!=='closed').map(p=>o(p.id,p.code+' — '+p.name)).join('')}${L.some(p=>p.status==='closed')?`<optgroup label="مشاريع مغلقة">${L.filter(p=>p.status==='closed').map(p=>o(p.id,p.code+' — '+p.name)).join('')}</optgroup>`:''}${none?o('none','بدون مشروع'):''}</select></div>`}
document.addEventListener('change',e=>{const s=e.target.closest&&e.target.closest('[data-p74]');if(!s)return;P74.set(s.value);toast(s.value?'تعرض المنصة الآن: '+(s.value==='none'?'المباني بدون مشروع':P74.name(s.value)):'تعرض المنصة الآن كل المشاريع');route()});
/* a small dialog with one select (Bootstrap modal built on demand) */
function p74Pick(title,text,opts,okLabel){return new Promise(res=>{const id='p74Dlg';document.getElementById(id)?.remove();
  document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="${id}" tabindex="-1"><div class="modal-dialog modal-dialog-centered"><div class="modal-content"><div class="modal-header"><h5 class="modal-title">${esc(title)}</h5><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="إغلاق"></button></div>
   <div class="modal-body"><p class="small text-secondary">${esc(text)}</p><select class="form-select" id="p74Sel">${opts.map(([v,l])=>`<option value="${esc(v)}">${esc(l)}</option>`).join('')}</select></div>
   <div class="modal-footer"><button type="button" class="btn btn-light" data-bs-dismiss="modal">إلغاء</button><button type="button" class="btn btn-primary" id="p74Ok">${esc(okLabel||'حفظ')}</button></div></div></div></div>`);
  const el=document.getElementById(id),m=bootstrap.Modal.getOrCreateInstance(el);let v=null;el.querySelector('#p74Ok').onclick=()=>{v=el.querySelector('#p74Sel').value;m.hide()};
  el.addEventListener('hidden.bs.modal',()=>{el.remove();res(v)},{once:true});m.show()})}
async function p74Move(ids){if(Cloud.on&&P74.old)return alert(isSys()?'قاعدة البيانات تحتاج ترقية المشاريع: شغّل migrations/056_projects.sql (أو solvix_setup.sql كاملاً) في Supabase ← SQL Editor.':'ميزة المشاريع غير مفعّلة بعد في قاعدة بياناتكم — تواصل مع مدير النظام لتحديثها.'),false;
  const L=P74.all();if(!L.length)return alert('أضف مشروعاً أولاً من صفحة «المشاريع».'),false;
  const c=P74.cur();const v=await p74Pick('نقل '+nf(ids.length)+' مبنى إلى مشروع','تنتقل المباني بكل أصولها وصورها وتقاريرها إلى المشروع المختار.',[...L.filter(p=>p.status!=='closed').map(p=>[p.id,p.code+' — '+p.name]),...L.filter(p=>p.status==='closed').map(p=>[p.id,p.code+' — '+p.name+' (مغلق)']),['','— بدون مشروع —']].sort((a,b)=>(b[0]===c)-(a[0]===c)),'نقل');
  if(v===null)return false;const set=new Set(ids);let n=0;for(const s of S.schools)if(set.has(s.id)&&(s.project_id||'')!==v){s.project_id=v||null;n++}
  if(n){save('schools');toast(`نُقل ${nf(n)} مبنى إلى ${v?P74.name(v):'بدون مشروع'}.`,4000)}else toast('المباني المحددة في هذا المشروع أصلاً.');return true}
/* buildings imported while a project is chosen join that project */
{const _imp=importSchoolsFile;importSchoolsFile=function(cb){const before=new Set(S.schools.map(s=>s.id)),pc=P74.cur();
  return _imp.call(this,function(){if(pc&&pc!=='none'&&P74.get(pc)){const nw=S.schools.filter(s=>!before.has(s.id)&&!s.project_id);if(nw.length){for(const s of nw)s.project_id=pc;save('schools');toast(`رُبط ${nf(nw.length)} مبنى مستورد بالمشروع ${P74.name(pc)}.`,5000)}}return cb&&cb.apply(this,arguments)})}}
/* the project form */
function p74Form(p){p=p||{};const id='p74Form';document.getElementById(id)?.remove();const f=(k,l,t,extra)=>`<div class="col-md-6"><label class="form-label small fw-bold" for="pf_${k}">${l}</label><input class="form-control" id="pf_${k}" type="${t||'text'}" value="${esc(p[k]||'')}" ${extra||''}></div>`;
  document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="${id}" tabindex="-1"><div class="modal-dialog modal-lg modal-dialog-centered"><form class="modal-content" novalidate><div class="modal-header"><h5 class="modal-title">${p.id?'تعديل المشروع':'مشروع جديد'}</h5><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="إغلاق"></button></div>
   <div class="modal-body"><div class="row g-3">${f('code','رمز المشروع *','text','required maxlength="40" dir="ltr" placeholder="QSM-2027"'+(p.owner_code?' readonly title="رمز مشروع من المنصة: ثابت ولا يمكن تغييره"':''))}${f('name','اسم المشروع *','text','required maxlength="160"')}${f('client','الجهة المالكة / العميل النهائي')}
    <div class="col-md-6"><label class="form-label small fw-bold" for="pf_status">الحالة</label><select class="form-select" id="pf_status">${Object.entries(P74_ST).map(([k,l])=>`<option value="${k}" ${(p.status||'active')===k?'selected':''}>${l}</option>`).join('')}</select></div>
    ${f('starts_on','تاريخ البداية','date')}${f('ends_on','تاريخ النهاية','date')}
    <div class="col-12"><label class="form-label small fw-bold" for="pf_notes">ملاحظات (نطاق العمل، رقم العقد…)</label><textarea class="form-control" id="pf_notes" rows="2">${esc(p.notes||'')}</textarea></div></div>
    <div class="alert alert-danger py-2 small mt-3 d-none" id="pf_err"></div><p class="small text-secondary mb-0 mt-2">المشروع «المتوقف» أو «المغلق» تختفي مبانيه من تطبيق الميدان، وتبقى بياناته وتقاريره كما هي.</p></div>
   <div class="modal-footer"><button type="button" class="btn btn-light" data-bs-dismiss="modal">إلغاء</button><button class="btn btn-primary" id="pf_save">حفظ</button></div></form></div></div>`);
  const el=document.getElementById(id),m=bootstrap.Modal.getOrCreateInstance(el);
  el.querySelector('form').onsubmit=async e=>{e.preventDefault();const v=k=>el.querySelector('#pf_'+k).value.trim();const q={code:v('code'),name:v('name'),client:v('client'),status:v('status'),starts_on:v('starts_on'),ends_on:v('ends_on'),notes:el.querySelector('#pf_notes').value};if(p.id)q.id=p.id;
    const err=el.querySelector('#pf_err');if(!q.code||!q.name){err.textContent='اكتب رمز المشروع واسمه.';err.classList.remove('d-none');return}
    const b=el.querySelector('#pf_save');b.disabled=true;try{await P74.saveP(q);m.hide();toast(p.id?'تم تحديث المشروع.':'تمت إضافة المشروع.');vProjects74()}catch(x){err.textContent=p74Err(x.message);err.classList.remove('d-none');b.disabled=false}};
  el.addEventListener('hidden.bs.modal',()=>el.remove(),{once:true});m.show();setTimeout(()=>el.querySelector('#pf_code').focus(),300)}
async function vProjects74(){if(Cloud.on&&!can('view'))return go('#admin');const h=location.hash;
  if(!$('#p74Box'))adminShell('projects','المشاريع',`<div id="p74Box">${skel(200)}</div>`);if(Cloud.on)await P74.load();if(location.hash!==h||!$('#p74Box'))return;
  const L=P74.all().slice().sort((a,b)=>({active:0,paused:1,closed:2}[a.status]-{active:0,paused:1,closed:2}[b.status])||String(a.code).localeCompare(String(b.code))),ed=!Cloud.on||can('edit'),sst=schoolStats();
  const by=new Map();for(const s of S.schools){const k=s.project_id||'';const x=by.get(k)||{b:0,done:0,prog:0,ids:new Set()};x.b++;x.ids.add(s.id);const st=schoolState(s,sst.get(s.id));if(st==='completed')x.done++;else if(st==='in_progress')x.prog++;by.set(k,x)}
  const sent=new Map();for(const c of S.collections)if(c.type_id&&c.submitted_at){const s=get('schools',c.school_id);const k=(s&&s.project_id)||'';const x=sent.get(k)||{n:0,q:0};x.n++;x.q+=num(c.quantity);sent.set(k,x)}
  const days=p=>{if(!p.ends_on||p.status==='closed')return '';const d=Math.ceil((new Date(p.ends_on+'T23:59:59').getTime()-Date.now())/864e5);return d<0?`<span class="text-danger">متأخر ${nf(-d)} يوم عن النهاية</span>`:`متبقٍ ${nf(d)} يوم`};
  const card=p=>{const x=by.get(p.id)||{b:0,done:0,prog:0},z=sent.get(p.id)||{n:0,q:0},pc=x.b?Math.round(x.done/x.b*100):0,w=n=>x.b?n/x.b*100:0;
    return `<article class="p74-card ${p.status}" data-p74card="${esc(p.id)}"><div class="hd"><div style="flex:1"><span class="code">${esc(p.code)}</span><h3 class="mt-1">${esc(p.name)}</h3></div><span class="p74-st ${p.status}">${P74_ST[p.status]||p.status}</span></div>
     <div class="meta">${p.client?`<span><i class="bi bi-building-check"></i> ${esc(p.client)}</span>`:''}${p.starts_on||p.ends_on?`<span><i class="bi bi-calendar-range"></i> ${esc(p.starts_on||'…')} ← ${esc(p.ends_on||'…')}</span>`:''}${days(p)?`<span>${days(p)}</span>`:''}</div>
     <div class="p74-k" data-kpi="p74" data-val="${x.b},${x.done},${z.n}"><div><span>المباني</span><b>${nf(x.b)}</b></div><div><span>مكتملة</span><b>${nf(x.done)}</b></div><div><span>الإنجاز</span><b>${pc}%</b></div><div><span>أصول مرسلة</span><b>${nf(z.n)}</b></div></div>
     <div class="p74-bar" title="مكتملة ${x.done} · قيد التنفيذ ${x.prog} · لم تبدأ ${x.b-x.done-x.prog}"><i style="width:${w(x.done)}%;background:#0ca30c"></i><i style="width:${w(x.prog)}%;background:#2a78d6"></i></div>
     ${p.notes?`<div class="small text-secondary">${esc(p.notes)}</div>`:''}
     <div class="btns"><button class="btn btn-sm btn-primary" data-p74go="${esc(p.id)}" data-to="#admin"><i class="bi bi-speedometer2"></i> لوحة المشروع</button><button class="btn btn-sm btn-outline-primary" data-p74go="${esc(p.id)}" data-to="#admin/schools"><i class="bi bi-building"></i> المباني</button><button class="btn btn-sm btn-outline-secondary" data-p74go="${esc(p.id)}" data-to="#admin/reports"><i class="bi bi-file-earmark-bar-graph"></i> التقارير</button>
      ${ed?`<button class="btn btn-sm btn-outline-secondary" data-p74ed="${esc(p.id)}"><i class="bi bi-pencil"></i> تعديل</button>${!x.b&&(!Cloud.on||can('delete'))?`<button class="btn btn-sm btn-outline-danger" data-p74del="${esc(p.id)}"><i class="bi bi-trash"></i></button>`:''}`:''}</div></article>`};
  const un=by.get('')||{b:0},open=L.filter(p=>p.status!=='closed').length,lim=Cloud.on&&Cloud.sub?Cloud.sub.max_projects:null;
  $('#p74Box').innerHTML=`${Cloud.on&&P74.old?'<div class="alert alert-warning"><i class="bi bi-database-exclamation me-1"></i>'+(isSys()?'قاعدة البيانات تحتاج ترقية المشاريع: شغّل <code>migrations/056_projects.sql</code> (أو <code>solvix_setup.sql</code> كاملاً) في Supabase ← SQL Editor.':'ميزة المشاريع غير مفعّلة بعد في قاعدة بياناتكم — تواصل مع مدير النظام لتحديثها.')+'</div>':''}
   <div class="d-flex flex-wrap align-items-center gap-2 mb-3"><div class="small text-secondary" data-kpi="p74open" data-val="${open}">${nf(L.length)} مشروع — ${nf(open)} مفتوح${lim!=null?` من ${nf(lim)} في باقتك`:''}</div>${ed&&!(Cloud.on&&P74.old)?'<button class="btn btn-primary btn-sm ms-auto" id="p74New"><i class="bi bi-plus-lg me-1"></i>مشروع جديد</button>':''}</div>
   ${L.length?`<div class="p74-grid">${L.map(card).join('')}</div>`:emptyBox('bi-kanban','لا توجد مشاريع بعد','المشروع يجمع مجموعة من المباني بفرقها وأصولها وتقاريرها. أضف مشروعك الأول ثم انقل إليه المباني من جدول المباني.',ed&&!(Cloud.on&&P74.old)?'<button class="btn btn-primary" id="p74New2"><i class="bi bi-plus-lg me-1"></i>مشروع جديد</button>':'')}
   ${L.length&&un.b?`<div class="p74-none mt-3" data-kpi="p74none" data-val="${un.b}"><i class="bi bi-exclamation-circle text-warning fs-4"></i><div class="flex-fill"><b>${nf(un.b)} مبنى بدون مشروع</b><div class="small text-secondary">اختر هذه المباني في جدول المباني ثم «نقل إلى مشروع».</div></div><button class="btn btn-sm btn-outline-primary" data-p74go="none" data-to="#admin/schools">عرض المباني بدون مشروع</button></div>`:''}`;
  for(const b of $$('#p74New,#p74New2'))b.onclick=()=>p74Form();
  $$('[data-p74ed]').forEach(b=>b.onclick=()=>p74Form(P74.get(b.dataset.p74ed)));
  $$('[data-p74go]').forEach(b=>b.onclick=()=>{P74.set(b.dataset.p74go);go(b.dataset.to)});
  $$('[data-p74del]').forEach(b=>b.onclick=async()=>{const p=P74.get(b.dataset.p74del);if(!p||!confirm(`حذف المشروع «${p.name}»؟ (لا توجد فيه مبانٍ)`))return;try{await P74.delP(p.id);toast('تم حذف المشروع.');vProjects74()}catch(x){alert(p74Err(x.message))}})}
</script>
