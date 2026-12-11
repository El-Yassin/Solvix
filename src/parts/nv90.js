<script id="nv-nv90">
/* NV90 — classification levels per customer (1 to 6) with their own names.
   S.settings.catalog = {levels:[{ar,en}]} (synced in nv_settings.data.catalog, checked by nv_catalog_ok).
   Level 1 = the category, the last level = the asset description, the levels between = nv_types.l2 … l5.
   Changing the number never deletes data: a hidden level keeps its values and comes back when it is shown again. */
const CAT90_MAX=6;
function cat90Used(){/* how many types hold a value in each stored level key */const o={};for(const k of ['l2','l3','l4','l5'])o[k]=S.types.filter(t=>t[k]).length;return o}
function cat90Panel(){const N=catCfg90();
  return `<div id="cat90P" class="border-bottom px-3 py-3 d-none" style="background:#f8fafc">
   <div class="d-flex flex-wrap align-items-center gap-2 mb-2"><b><i class="bi bi-layers me-1 text-primary"></i>مستويات تصنيف الأصول لهذا العميل</b>
    <label class="small ms-3">عدد المستويات <select class="form-select form-select-sm d-inline-block" id="cat90N" style="width:auto">${Array.from({length:CAT90_MAX},(_,i)=>`<option ${i+1===N.length?'selected':''}>${i+1}</option>`).join('')}</select></label>
    <span class="small text-muted">المستوى الأول = الفئة، والأخير = وصف الأصل الذي يختاره المشرف.</span></div>
   <div id="cat90Rows"></div>
   <div class="small mt-2" id="cat90Prev"></div><div class="small text-danger mt-1" id="cat90Warn"></div>
   <div class="d-flex gap-2 mt-2"><button class="btn btn-sm btn-primary" id="cat90Save"><i class="bi bi-check2 me-1"></i>حفظ المستويات</button><button class="btn btn-sm btn-outline-secondary" id="cat90Def">الافتراضي (4 مستويات)</button><button class="btn btn-sm btn-link" id="cat90X">إغلاق</button></div></div>`}
function cat90Bind(){let L=catCfg90().map(x=>({ar:x.ar,en:x.en||''}));
  const def=i=>i<3?CAT90_DEF[i]:{ar:'المستوى '+['الأول','الثاني','الثالث','الرابع','الخامس','السادس'][i],en:'Level '+(i+1)};
  const rows=()=>{$('#cat90Rows').innerHTML=L.map((x,i)=>`<div class="row g-2 mb-1 align-items-center"><div class="col-auto small text-muted" style="width:90px">${i===0&&L.length>1?'1 (الفئة)':i===L.length-1?(i+1)+' (الأصل)':i+1}</div>
     <div class="col"><input class="form-control form-control-sm" data-c90="ar" data-i="${i}" maxlength="60" value="${esc(x.ar)}" placeholder="الاسم بالعربية"></div>
     <div class="col"><input class="form-control form-control-sm" dir="ltr" data-c90="en" data-i="${i}" maxlength="60" value="${esc(x.en)}" placeholder="English name"></div></div>`).join('');
    $$('[data-c90]').forEach(el=>el.oninput=()=>{L[+el.dataset.i][el.dataset.c90]=el.value;prev()});prev()};
  const prev=()=>{$('#cat90Prev').innerHTML='المسار في نموذج المشرف: <b>'+L.map(x=>esc(x.ar||'—')).join(' › ')+'</b>';
    const n=L.length,u=cat90Used(),hid=['l2','l3','l4','l5'].filter((k,i)=>i+2>n-1&&u[k]);
    $('#cat90Warn').textContent=(n===1?'مستوى واحد: لن يُطلب اختيار فئة، والأصول الجديدة تُضاف إلى فئة «عام». ':'')+(hid.length?`عند الحفظ تُخفى قيم ${hid.map(k=>u[k]+' أصلاً في المستوى '+(+k.slice(1))).join('، ')} ولا تُحذف؛ تعود إذا زدت عدد المستويات.`:'')};
  $('#cat90N').onchange=e=>{const n=+e.target.value;const last=L[L.length-1];L=Array.from({length:n},(_,i)=>i===n-1?last:(i<L.length-1?L[i]:def(i)));rows()};
  $('#cat90Def').onclick=()=>{L=CAT90_DEF.map(x=>({ar:x.ar,en:x.en}));$('#cat90N').value='4';rows()};
  $('#cat90X').onclick=()=>$('#cat90P').classList.add('d-none');
  $('#cat90Save').onclick=async()=>{const lv=L.map(x=>({ar:String(x.ar||'').trim(),en:String(x.en||'').trim()}));
    if(lv.some(x=>!x.ar))return alert('اكتب اسم كل مستوى بالعربية.');if(new Set(lv.map(x=>norm(x.ar))).size<lv.length)return alert('اسما مستويين متطابقان.');
    if(lv.length<catN90()&&!confirm('تقليل عدد المستويات يخفي قيم المستويات المحذوفة في الدليل ونموذج المشرف والتقارير (لا تُحذف). متابعة؟'))return;
    S.settings.catalog={levels:lv};await saveNow('settings');if(Cloud.on&&Cloud.err)return alert('لم تُحفظ في قاعدة البيانات: '+(Cloud.err.message||Cloud.err));
    catState.f={};setAFlash(`تم حفظ ${lv.length} مستوى للتصنيف: ${lv.map(x=>x.ar).join(' › ')}.`);vCatalog()};
  rows()}
const vCatalog89=vCatalog;
vCatalog=function(){vCatalog89();const ro=Cloud.on&&(Cloud.role==='reader'||!can('settings'));const h=$('.nvc-card .card-header');if(!h)return;
  const N=catCfg90();const info=document.createElement('div');info.className='px-3 py-2 border-bottom small d-flex flex-wrap align-items-center gap-2';info.id='cat90Bar';info.style.background='#f1f5f9';
  info.innerHTML=`<i class="bi bi-layers text-primary"></i>التصنيف: <b data-kpi="cat90" data-val="${N.length}">${N.length} ${N.length===1?'مستوى':N.length===2?'مستويان':'مستويات'}</b> <span class="text-muted">${N.map(x=>esc(x.ar)).join(' › ')}</span>${ro?'':`<button class="btn btn-xs btn-outline-primary ms-auto" id="cat90Btn"><i class="bi bi-gear me-1"></i>تعديل المستويات</button>`}`;
  h.after(info);if(ro)return;info.insertAdjacentHTML('afterend',cat90Panel());
  $('#cat90Btn').onclick=()=>{$('#cat90P').classList.toggle('d-none');if(!$('#cat90P').classList.contains('d-none'))cat90Bind()};
  /* #admin/asset-types?levels=1 (from the projects page) opens the panel at once */
  if(qp().get('levels')==='1'){$('#cat90Btn').click();$('#cat90P').scrollIntoView({block:'center'})}};
/* the levels are agreed with the customer at the start: shown on «المشاريع» (first page of project preparation) */
function cat90Card(){const N=catCfg90(),ed=!Cloud.on||(Cloud.role!=='reader'&&can('settings'));
  return `<div class="card border-0 shadow-sm mb-3" id="cat90Proj"><div class="card-body py-2 d-flex flex-wrap align-items-center gap-2">
   <i class="bi bi-layers text-primary fs-5"></i><b>مستويات تصنيف الأصول المتفق عليها مع العميل:</b>
   <span data-kpi="cat90p" data-val="${N.length}">${N.length} ${N.length===1?'مستوى':N.length===2?'مستويان':'مستويات'}</span>
   <span class="text-muted small">${N.map(x=>esc(x.ar)).join(' › ')}</span>${catSet90()?'':'<span class="badge text-bg-warning">الافتراضي — لم تُضبط بعد</span>'}
   ${ed?'<a class="btn btn-sm btn-outline-primary ms-auto" href="#admin/asset-types?levels=1"><i class="bi bi-gear me-1"></i>ضبط المستويات</a>':''}</div>
   <div class="card-footer bg-white small text-muted py-1">تُضبط مرة لكل عميل قبل بدء الحصر، ويمكن تغييرها أثناء المشروع؛ تقليلها يخفي القيم ولا يحذفها.</div></div>`}
{const _vp=vProjects74;vProjects74=async function(){const h=location.hash;const r=await _vp.apply(this,arguments);if(location.hash!==h)return r;
  const box=$('#p74Box');if(box&&!$('#cat90Proj'))box.insertAdjacentHTML('beforebegin',cat90Card());return r}}
</script>
