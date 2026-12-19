<style id="nv-nv143">
#c143tabs{display:flex;flex-wrap:wrap;gap:6px;align-items:center;margin:0 0 14px;padding:6px;border:1px solid var(--bs-border-color);border-radius:14px;background:var(--bs-body-bg)}
#c143tabs button,#c143tabs a{all:unset;cursor:pointer;padding:7px 14px;border-radius:10px;font-weight:700;font-size:.9rem;color:#334155;white-space:nowrap}
#c143tabs button:hover,#c143tabs a:hover{background:#eff6ff;color:#1d4ed8}
#c143tabs button.on{background:linear-gradient(90deg,#2563eb,#7c3aed);color:#fff}
#c143tabs button b{display:inline-block;min-width:20px;margin-inline-start:6px;padding:0 6px;border-radius:999px;background:rgba(15,23,42,.08);font-size:.75rem;text-align:center}
#c143tabs button.on b{background:rgba(255,255,255,.25)}
#c143tabs .sep{flex:1}#c143tabs a{font-weight:600;font-size:.85rem;color:#475569;border:1px dashed #cbd5e1}
[data-bs-theme=dark] #c143tabs button,[data-bs-theme=dark] #c143tabs a{color:#cbd5e1}
#clientBox [data-c143]:not(.c143on){display:none!important}
.c143-def{border:1px dashed #cbd5e1;border-radius:12px;padding:8px 12px;background:#f8fafc}.c143-def>summary{cursor:pointer;font-weight:700;font-size:.9rem}
[data-bs-theme=dark] .c143-def{background:transparent}
.b143 .opt{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:8px}
.b143 .opt label{border:1px solid #cbd5e1;border-radius:12px;padding:10px;cursor:pointer;display:block}
.b143 .opt label:has(input:checked){border-color:#2563eb;box-shadow:0 0 0 2px rgba(37,99,235,.15);background:#eff6ff}
[data-bs-theme=dark] .b143 .opt label:has(input:checked){background:transparent}
.b143 h4{font-size:1rem;font-weight:800;margin:4px 0 6px}
</style>
<script id="nv-nv143">
/* NV143 — the owner pages:
   1) «العملاء» (#admin/clients) is split into tabs: owners dashboard, the owners' cards, add / edit an owner, self-service trial
      slots, plus shortcuts to the owner's projects, contracts and invoices. The existing sections are moved, not rebuilt.
   2) report logos and the client's handover sign-off belong to each PROJECT (migration 100): tab «🖼️ الشعارات واعتماد التسليم»
      on the project page (#admin/pprojects/<id>) → nv_cproj_brand, then «project_push» copies them to the owner's database.
      The owner's logos / sign-off in the client form become the defaults (folded box) for projects without their own.
   3) client database: logos81() follows the project (the report's building / the chosen project), the portal decides
      sign-off per project (nv_signoff_list.projects / nv_projects.signoff). */
const C143={tab:lsGet('nv143_tab','dash')};
const C143T=[['dash','📊 لوحة المُلّاك'],['list','🏢 المُلّاك'],['form','➕ إضافة / تعديل مالك'],['pool','🧪 مساحات التجربة'],['all','📄 كل الأقسام']];
function c143Tabs(){const box=$('#clientBox');if(!box||$('#c143tabs'))return;const kids=[...box.children];
  const put=(el,k)=>{if(el&&!el.dataset.c143)el.dataset.c143=k};
  put($('#d75'),'dash');put(kids.find(x=>x.dataset&&x.dataset.pool136),'pool');
  const form=$('#clientForm')&&$('#clientForm').closest('.card');if(form){put(form,'form');const pr=form.previousElementSibling;if(pr&&pr.classList.contains('alert-info'))put(pr,'form')}
  const head=$('#clientReminders')&&$('#clientReminders').closest('.d-flex');if(head){put(head,'list');put(head.nextElementSibling,'list')}
  kids.forEach(x=>{if(!x.dataset.c143)put(x,'list')});
  const has=k=>kids.some(x=>x.dataset.c143===k),n=$$('[data-client-edit]').length;
  if(C143.tab!=='all'&&!has(C143.tab))C143.tab='dash';
  box.insertAdjacentHTML('afterbegin',`<div id="c143tabs" role="tablist">${C143T.filter(([k])=>k==='all'||has(k)).map(([k,l])=>`<button type="button" role="tab" data-c143t="${k}">${l}${k==='list'?`<b>${nf(n)}</b>`:''}</button>`).join('')}
   <span class="sep"></span><a href="#admin/pprojects" data-c143go="pp">📁 المشاريع</a><a href="#admin/contracts" data-c143go="ct">📝 العقود</a><a href="#admin/billing" data-c143go="bl">💳 الفواتير</a></div>`);
  $$('[data-c143t]').forEach(b=>b.onclick=()=>c143Show(b.dataset.c143t));
  // an edit / a new-owner draft opens the form tab
  box.addEventListener('click',e=>{if(e.target.closest('[data-client-edit]')&&C143.tab!=='all')c143Show('form',true)},true);
  if(C143.tab!=='all'&&$('#cl_name')&&$('#cl_name').value&&$('#cl_plan')&&$('#cl_plan').value==='trial'&&!$('#cl_id').value)C143.tab='form';
  c143Show(C143.tab,false,true)}
function c143Show(k,scroll,init){C143.tab=k;if(k!=='form')lsSet('nv143_tab',k);
  $$('[data-c143t]').forEach(b=>{const on=b.dataset.c143t===k;b.classList.toggle('on',on);b.setAttribute('aria-selected',on)});
  $$('#clientBox [data-c143]').forEach(x=>x.classList.toggle('c143on',k==='all'||x.dataset.c143===k));
  if(scroll)setTimeout(()=>{const t=$('#c143tabs');if(t)t.scrollIntoView({block:'start',behavior:'smooth'})},30)}
/* the owner's own logos / sign-off: folded defaults inside the form */
function c143Defaults(){const f=$('#clientForm');if(!f||$('#c143def'))return;const sg=$('#cl_signoff'),lg=$('#cl_logos81');if(!sg&&!lg)return;
  const row=(sg||lg).closest('.row');const d=document.createElement('details');d.id='c143def';d.className='col-12 c143-def';
  d.innerHTML=`<summary>⚙️ القيم الافتراضية للمالك — الشعارات واعتماد التسليم</summary><div class="small text-muted my-2">تُضبط الشعارات واعتماد العميل للتسليم <b>لكل مشروع</b> من صفحة المشروع ← تبويب «🖼️ الشعارات واعتماد التسليم». القيم هنا تُستخدم فقط للمشاريع التي لم تُضبط لها قيم وللمباني بلا مشروع.</div><div class="row g-3"></div>`;
  const anchor=(lg||sg.closest('[class^="col"]'));anchor.parentNode.insertBefore(d,anchor);const inner=d.querySelector('.row');
  if(sg)inner.appendChild(sg.closest('[class^="col"]'));if(lg)inner.appendChild(lg)}
{const _vc143=vClients;vClients=async function(){const r=await _vc143.apply(this,arguments);if(location.hash.split('?')[0]!=='#admin/clients'||!$('#clientBox'))return r;
  c143Defaults();c143Tabs();return r}}
/* ---------- project page: logos and handover sign-off ---------- */
const SO143={default:'يتبع عقد المالك',on:'العميل يعتمد التسليم',off:'بدون اعتماد العميل'};
{const _d143=drawP98;drawP98=function(r){const t=PP98.tab;if(t==='brand')PP98.tab='data';_d143(r);PP98.tab=t;
  const tabs=$('#pp98P .pp-tabs');if(!tabs)return;const has=!!(r.logos&&(r.logos.client||r.logos.consultant||r.logos.owner)),sv=r.signoff===true?'on':r.signoff===false?'off':'default';
  tabs.insertAdjacentHTML('beforeend',`<button type="button" data-pp98t="brand" class="${t==='brand'?'on':''}">🖼️ الشعارات واعتماد التسليم${has||sv!=='default'?' ✓':''}</button>`);
  $$('#pp98P [data-pp98t]').forEach(b=>b.onclick=()=>{PP98.tab=b.dataset.pp98t;drawP98(r)});
  if(t==='brand'){tabs.querySelectorAll('[data-pp98t]').forEach(b=>b.classList.toggle('on',b.dataset.pp98t==='brand'));brand143(r)}}}
function brand143(r){const box=$('#pp98Tab');if(!box)return;const c=cl98(r.client_id),st=JSON.parse(JSON.stringify(r.logos||{})),cl=c.logos||{};
  const ownHas=!!(cl.client||cl.consultant||cl.owner),sv=r.signoff===true?'on':r.signoff===false?'off':'default',dflt=c.signoff?'مشمول في عقده':'غير مشمول في عقده';
  box.innerHTML=`<div class="b143" id="b143">
   <h4>🖼️ شعارات تقارير هذا المشروع</h4>
   <div class="small text-muted mb-2">تظهر أعلى كل تقارير المشروع: تقرير المبنى، صفحة التقارير، كشف الملصقات، شهادة التسليم، وغلاف ملف Excel. إن تُركت فارغة تُستخدم شعارات المالك العامة${ownHas?' (له شعارات محفوظة)':' (لا توجد له شعارات محفوظة)'}.</div>
   ${logoFields81(st)}
   <h4 class="mt-3">🖊️ اعتماد العميل لتسليم المباني والمشروع</h4>
   <div class="opt" data-kpi="b143so" data-val="${sv}">${Object.entries(SO143).map(([k,l])=>`<label><input type="radio" name="b143so" value="${k}" ${sv===k?'checked':''}> <b>${l}</b><div class="small text-muted">${k==='default'?'الآن: '+dflt:k==='on'?'يعتمد ممثل العميل كل مبنى مكتمل والمشروع كاملاً من بوابة العميل.':'لا تظهر أزرار الاعتماد لممثل العميل في هذا المشروع.'}</div></label>`).join('')}</div>
   <div class="alert alert-danger py-2 small d-none mt-2" id="b143err"></div>
   <div class="d-flex gap-2 align-items-center mt-3"><button type="button" class="btn btn-primary btn-sm" id="b143save">💾 حفظ وإرسال إلى قاعدة المالك</button><span class="small" id="b143msg"></span></div></div>`;
  const msg=$('#b143msg');bindLogos81(box,st,()=>{msg.textContent='تغييرات غير محفوظة';msg.className='small text-warning'});
  $('#b143save').onclick=async()=>{const b=$('#b143save'),er=$('#b143err');er.classList.add('d-none');b.disabled=true;
    try{const v=logosClean81(st),any=v.client||v.consultant||v.owner,so=(box.querySelector('[name=b143so]:checked')||{}).value||'default';
      const x=await rpc98('nv_cproj_brand',{p_id:r.id,p_logos:any?v:null,p_signoff:so});toast('حُفظت شعارات المشروع واعتماد التسليم.');
      await push98(x,true);await load98().catch(()=>{});PP98.tab='brand';drawP98(PP98.list.find(y=>y.id===r.id)||x)}
    catch(e){er.textContent=/nv_cproj_brand|schema cache|Could not find/.test(e.message)?'شغّل solvix_setup.sql المحدَّث (الترحيل 100) في مشروع المنصة.':err98(e.message);er.classList.remove('d-none');b.disabled=false}}}
/* ---------- client database: logos of the report's project ---------- */
function projLogos143(pid){if(!pid||pid==='none'||typeof P74==='undefined')return null;const p=P74.get(pid),L=p&&p.logos;return L&&(L.client||L.consultant||L.owner)?L:null}
{const _l143=logos81;logos81=function(src){if(src&&Object.prototype.hasOwnProperty.call(src,'__p'))src=projLogos143(src.__p);else if(!src)src=projLogos143(typeof P74!=='undefined'?P74.cur():'');return _l143(src)}}
</script>
