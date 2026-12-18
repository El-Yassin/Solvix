<style id="nv-nv122">
#pm122 .pm-list{max-height:70vh;overflow-y:auto}
#pm122 .pm-g{font-size:.75rem;color:#64748b;font-weight:700;padding:.55rem .9rem .2rem;border-top:1px solid #eef2f7}
#pm122 .pm-it{display:flex;align-items:center;gap:.4rem;padding:.45rem .9rem;cursor:pointer;border-inline-start:3px solid transparent}
#pm122 .pm-it:hover{background:#f1f5ff}
#pm122 .pm-it.on{background:#eaf1ff;border-inline-start-color:#2563eb;font-weight:700}
#pm122 .pm-it.arch{opacity:.55}
#pm122 .pm-view{overflow:auto;background:#fff;border:1px solid #e2e8f0;border-radius:.6rem;min-height:340px;padding:12px;text-align:center}
#pm122 .pm-view svg{height:auto;max-width:none}
#pm122dlg{position:fixed;inset:0;background:rgba(15,23,42,.55);z-index:2100;display:flex;align-items:center;justify-content:center;padding:12px}
#pm122dlg .box{background:#fff;border-radius:14px;width:min(1180px,100%);max-height:94vh;overflow:auto;padding:16px}
#pm122dlg textarea{font-family:ui-monospace,Menlo,Consolas,monospace;font-size:13px;min-height:340px;direction:ltr;text-align:left}
#pm122dlg .pv{overflow:auto;border:1px solid #e2e8f0;border-radius:.5rem;min-height:340px;max-height:60vh;padding:8px;text-align:center}
#pm122dlg .pv svg{height:auto;max-width:100%}
[data-bs-theme=dark] #pm122 .pm-it:hover,[data-bs-theme=dark] #pm122 .pm-it.on{background:#1e293b}
</style>
<script id="nv-nv122">
/* NV122 — «خريطة المنصة» (#admin/pmap): flowcharts of the whole platform for the platform owner only.
   The charts live in the platform project's database (migration 087: nv_plat_maps, nv_pmap_* RPCs that require nv_platform()),
   never in this file — index.html is public. Drawn with Mermaid 10.9.1 (jsdelivr, lazy). Edit = new version, restore = new version. */
const PM122_LIB='https://cdn.jsdelivr.net/npm/mermaid@10.9.1/dist/mermaid.min.js';
const PM122G={plan:'المقترحات والخطط',sales:'البيع وإنشاء المشاريع',prep:'التحضير',field:'الميدان',review:'المراجعة والاعتماد',inv:'الجرد والمطابقة',deliver:'التسليم',system:'النظام',other:'أخرى'};
const PM122={list:null,cur:'',q:'',arch:false,zoom:1,n:0};
const pm122Can=()=>!!(window.Cloud&&Cloud.on&&typeof isSys==='function'&&isSys()&&Cloud.platform!==false&&(typeof land58On!=='function'||land58On()||!SOLVIX_CFG.url));
window.pm122Can=pm122Can;
PAGE_META.pmap=['bi-diagram-3','مخططات تدفق لكل أجزاء المنصة — تظهر لمالك المنصة فقط'];
async function pm122Lib(){if(window.mermaid)return window.mermaid;await loadScript(PM122_LIB);
  window.mermaid.initialize({startOnLoad:false,securityLevel:'strict',theme:'default',flowchart:{htmlLabels:true,curve:'basis',useMaxWidth:false},themeVariables:{fontFamily:'Cairo, Tahoma, sans-serif',fontSize:'15px'}});return window.mermaid}
/* render one chart; returns svg text or throws with Mermaid's message */
async function pm122Svg(text){const m=await pm122Lib();const id='pm122r'+(++PM122.n);
  try{await m.parse(text);const r=await m.render(id,text);return r.svg}
  finally{document.querySelectorAll('#d'+id+',#'+id).forEach(e=>{if(!e.closest('#pm122,#pm122dlg'))e.remove()})}}
function pm122Err(e){const m=String(e&&e.message||e||'');
  if(/not available here|nv_pmap|schema cache|Could not find/.test(m))return 'شغّل solvix_setup.sql المحدَّث (الترحيل 087) في مشروع المنصة الرئيسي.';
  if(/only the platform owner/.test(m))return 'هذه الصفحة لمالك المنصة فقط.';
  if(/version conflict/.test(m))return 'عُدّل المخطط من جهاز آخر بعد فتحك له — أعد فتحه ثم عدّل.';
  if(/title required/.test(m))return 'اكتب عنوان المخطط.';if(/chart text required/.test(m))return 'نص المخطط فارغ.';return m}
async function pm122Rpc(fn,args){const c=await Cloud.sb();const {data,error}=await c.rpc(fn,args||{});if(error)throw error;return data}
async function vPMap122(id){
  if(!pm122Can())return adminShell('pmap','خريطة المنصة',emptyBox('bi-eye-slash','هذه الصفحة لمالك المنصة فقط','تُفتح من حساب مالك المنصة على الموقع الرئيسي.',`<a class="btn btn-primary" href="#admin">العودة</a>`));
  const h=location.hash;if(id)PM122.cur=decodeURIComponent(id);
  adminShell('pmap','خريطة المنصة',`<div id="pm122">${skel(360)}</div>`);
  try{PM122.list=await pm122Rpc('nv_pmap_list')}
  catch(e){if(location.hash===h&&$('#pm122'))$('#pm122').innerHTML=`<div class="alert alert-warning">${esc(pm122Err(e))}</div>`;return}
  if(location.hash!==h)return;
  if(!PM122.list.find(m=>m.id===PM122.cur))PM122.cur=(PM122.list.find(m=>!m.archived)||PM122.list[0]||{}).id||'';
  pm122Draw()}
window.vPMap122=vPMap122;
const pm122Norm=s=>String(s||'').toLowerCase().replace(/[أإآ]/g,'ا').replace(/ة/g,'ه').replace(/ى/g,'ي').replace(/[\u064B-\u0652]/g,'');
function pm122Draw(){const box=$('#pm122');if(!box)return;const L=PM122.list||[],q=pm122Norm(PM122.q);
  const shown=L.filter(m=>(PM122.arch||!m.archived)&&(!q||pm122Norm(m.title+' '+m.body+' '+(m.note||'')).includes(q)));
  const groups=[];for(const m of shown){if(!groups.includes(m.grp))groups.push(m.grp)}
  const cur=L.find(m=>m.id===PM122.cur);
  box.innerHTML=`<div class="row g-3" data-kpi="pm122" data-val="${L.filter(m=>!m.archived).length},${L.filter(m=>m.archived).length},${L.filter(m=>m.edited).length}">
   <div class="col-lg-3"><div class="card shadow-sm border-0"><div class="card-header bg-white">
     <button class="btn btn-primary btn-sm w-100 mb-2" id="pm122new"><i class="bi bi-plus-lg me-1"></i>مخطط جديد</button>
     <input class="form-control form-control-sm" id="pm122q" placeholder="بحث في العناوين والمخططات…" value="${esc(PM122.q)}">
     <label class="form-check small mt-2 mb-0"><input class="form-check-input" type="checkbox" id="pm122a" ${PM122.arch?'checked':''}> إظهار المؤرشفة</label></div>
    <div class="pm-list">${shown.length?groups.map(g=>`<div class="pm-g">${esc(PM122G[g]||g)}</div>`+shown.filter(m=>m.grp===g).map(m=>`<div class="pm-it${m.id===PM122.cur?' on':''}${m.archived?' arch':''}" data-pm122="${esc(m.id)}"><i class="bi bi-diagram-3 text-primary"></i><span class="me-auto">${esc(m.title)}</span><span class="badge text-bg-light">v${m.ver}</span></div>`).join('')).join(''):`<div class="p-3 small text-muted">لا توجد نتائج.</div>`}</div></div></div>
   <div class="col-lg-9">${cur?`<div class="card shadow-sm border-0"><div class="card-header bg-white d-flex flex-wrap gap-2 align-items-center">
     <h5 class="mb-0 me-auto" id="pm122t">${esc(cur.title)}${cur.archived?' <span class="badge text-bg-secondary">مؤرشف</span>':''}</h5>
     <div class="btn-group btn-group-sm"><button class="btn btn-outline-secondary" data-pmz="-1" title="تصغير"><i class="bi bi-zoom-out"></i></button><button class="btn btn-outline-secondary" data-pmz="0" title="الحجم الأصلي">${Math.round(PM122.zoom*100)}%</button><button class="btn btn-outline-secondary" data-pmz="1" title="تكبير"><i class="bi bi-zoom-in"></i></button></div>
     <button class="btn btn-sm btn-outline-primary" id="pm122edit"><i class="bi bi-pencil me-1"></i>تعديل</button>
     <button class="btn btn-sm btn-outline-secondary" id="pm122vers"><i class="bi bi-clock-history me-1"></i>الإصدارات</button>
     <button class="btn btn-sm btn-outline-secondary" id="pm122print"><i class="bi bi-printer me-1"></i>طباعة / PDF</button>
     <button class="btn btn-sm btn-outline-${cur.archived?'success':'danger'}" id="pm122arch">${cur.archived?'<i class="bi bi-arrow-counterclockwise me-1"></i>إرجاع':'<i class="bi bi-archive me-1"></i>أرشفة'}</button></div>
    <div class="card-body"><div class="pm-view" id="pm122view">${skel(300)}</div>
     ${cur.note?`<div class="alert alert-info small mt-3 mb-0" id="pm122note"><i class="bi bi-info-circle me-1"></i>${esc(cur.note)}</div>`:''}
     <div class="small text-muted mt-2">الإصدار ${cur.ver}${cur.updated_name?' · '+esc(cur.updated_name):''}${cur.updated_at?' · '+new Date(cur.updated_at).toLocaleString('ar-SA-u-ca-gregory'):''}${cur.builtin&&!cur.edited?' · مخطط مدمج يُحدَّث مع إصدارات المنصة':''}${cur.builtin&&cur.edited?' · عدّلته: لن تستبدله تحديثات المنصة':''}</div></div></div>`
    :`<div class="card shadow-sm border-0"><div class="card-body">${emptyBox('bi-diagram-3','لا توجد مخططات','أضف أول مخطط من «مخطط جديد».')}</div></div>`}</div></div>`;
  box.querySelector('#pm122q').oninput=e=>{PM122.q=e.target.value;const p=e.target.selectionStart;pm122Draw();const i=$('#pm122q');if(i){i.focus();i.setSelectionRange(p,p)}};
  box.querySelector('#pm122a').onchange=e=>{PM122.arch=e.target.checked;pm122Draw()};
  box.querySelector('#pm122new').onclick=()=>pm122Edit(null);
  box.querySelectorAll('[data-pm122]').forEach(el=>el.onclick=()=>{PM122.cur=el.dataset.pm122;history.replaceState(null,'','#admin/pmap/'+encodeURIComponent(PM122.cur));pm122Draw()});
  if(!cur)return;
  box.querySelectorAll('[data-pmz]').forEach(b=>b.onclick=()=>{const d=+b.dataset.pmz;PM122.zoom=d?Math.min(3,Math.max(.3,Math.round((PM122.zoom+d*.2)*10)/10)):1;pm122Draw()});
  box.querySelector('#pm122edit').onclick=()=>pm122Edit(cur);
  box.querySelector('#pm122vers').onclick=()=>pm122Vers(cur);
  box.querySelector('#pm122print').onclick=()=>pm122Print(cur);
  box.querySelector('#pm122arch').onclick=async()=>{if(!cur.archived&&!confirm('أرشفة «'+cur.title+'»؟ يبقى محفوظاً ويظهر عند «إظهار المؤرشفة».'))return;
    try{await pm122Rpc('nv_pmap_archive',{p_id:cur.id,p_on:!cur.archived});cur.archived=!cur.archived;toast(cur.archived?'✓ أُرشف':'✓ أُرجع');pm122Draw()}catch(e){toast(pm122Err(e),5000)}};
  const v=box.querySelector('#pm122view'),id=cur.id;
  pm122Svg(cur.body).then(svg=>{if(PM122.cur!==id||!v.isConnected)return;v.innerHTML=svg;pm122Zoom(v)})
    .catch(e=>{if(v.isConnected)v.innerHTML=`<div class="alert alert-danger text-start small" dir="auto" data-pm122err>تعذّر رسم المخطط: ${esc(String(e&&e.message||e).slice(0,400))}</div>`})}
function pm122Zoom(v){const s=v.querySelector('svg');if(!s)return;const vb=s.viewBox&&s.viewBox.baseVal;const w=vb&&vb.width||s.getBoundingClientRect().width;
  if(w){s.style.width=Math.round(w*PM122.zoom)+'px';s.removeAttribute('height')}}
function pm122Dlg(html){$('#pm122dlg')?.remove();const d=document.createElement('div');d.id='pm122dlg';d.innerHTML=`<div class="box" role="dialog" aria-modal="true">${html}</div>`;
  document.body.appendChild(d);const close=()=>d.remove();d.addEventListener('keydown',e=>{if(e.key==='Escape')close()});d.querySelectorAll('[data-pmx]').forEach(b=>b.onclick=close);return d}
function pm122Edit(m){const grps=[...new Set([...Object.keys(PM122G),...(PM122.list||[]).map(x=>x.grp)])];
  const d=pm122Dlg(`<div class="d-flex align-items-center mb-2"><h5 class="mb-0 me-auto">${m?'تعديل المخطط':'مخطط جديد'}</h5><button class="btn-close" data-pmx aria-label="إغلاق"></button></div>
   <div class="row g-2 mb-2"><div class="col-md-6"><label class="form-label small mb-0">العنوان</label><input class="form-control" id="pmT" maxlength="120" value="${esc(m?m.title:'')}"></div>
    <div class="col-md-4"><label class="form-label small mb-0">المجموعة</label><select class="form-select" id="pmG">${grps.map(g=>`<option value="${esc(g)}" ${(m?m.grp:'other')===g?'selected':''}>${esc(PM122G[g]||g)}</option>`).join('')}</select></div>
    <div class="col-md-2"><label class="form-label small mb-0">الترتيب</label><input class="form-control" id="pmO" type="number" value="${m?m.ord:100}"></div></div>
   <div class="row g-2"><div class="col-lg-6"><label class="form-label small mb-0">نص المخطط (Mermaid)</label><textarea class="form-control" id="pmB" spellcheck="false">${esc(m?m.body:'flowchart TD\n  A["البداية"] --> B{"قرار؟"}\n  B -->|"نعم"| C["خطوة"]\n  B -->|"لا"| D["خطوة أخرى"]')}</textarea>
     <div class="small text-muted mt-1">كل سطر: <code dir="ltr">A["نص"] --> B["نص"]</code> · قرار: <code dir="ltr">B{"سؤال؟"}</code> · سهم بتسمية: <code dir="ltr">--&gt;|"نعم"|</code></div></div>
    <div class="col-lg-6"><label class="form-label small mb-0">المعاينة</label><div class="pv" id="pmP"></div><div class="small text-danger mt-1" id="pmE"></div></div></div>
   <label class="form-label small mb-0 mt-2">ملاحظة (اختياري)</label><textarea class="form-control" id="pmN" rows="2" maxlength="4000" style="min-height:0;direction:rtl;text-align:right;font-family:inherit">${esc(m&&m.note||'')}</textarea>
   <div class="d-flex gap-2 mt-3"><button class="btn btn-primary" id="pmSave"><i class="bi bi-check2 me-1"></i>حفظ كإصدار جديد</button><button class="btn btn-outline-secondary" data-pmx>إلغاء</button><span class="small text-danger align-self-center" id="pmS"></span></div>`);
  let t=0,seq=0;const prev=()=>{clearTimeout(t);t=setTimeout(async()=>{const my=++seq;const txt=d.querySelector('#pmB').value;
    try{const svg=await pm122Svg(txt);if(my!==seq)return;d.querySelector('#pmP').innerHTML=svg;d.querySelector('#pmE').textContent=''}
    catch(e){if(my===seq)d.querySelector('#pmE').textContent='خطأ في المخطط: '+String(e&&e.message||e).split('\n').slice(0,3).join(' ')}},450)};
  d.querySelector('#pmB').oninput=prev;prev();
  d.querySelector('#pmSave').onclick=async()=>{const b=d.querySelector('#pmSave'),s=d.querySelector('#pmS');s.textContent='';const body=d.querySelector('#pmB').value;
    try{await pm122Svg(body)}catch(e){if(!confirm('المخطط فيه خطأ ولن يُرسم. حفظه رغم ذلك؟'))return}
    b.disabled=true;
    try{const p={title:d.querySelector('#pmT').value,grp:d.querySelector('#pmG').value,ord:+d.querySelector('#pmO').value||100,body,note:d.querySelector('#pmN').value};
      if(m){p.id=m.id;p.base=m.ver}
      const r=await pm122Rpc('nv_pmap_save',{p});d.remove();toast(r&&r.same?'لا تغيير':'✓ حُفظ الإصدار '+(r&&r.ver||''));PM122.cur=r&&r.id||PM122.cur;
      location.hash==='#admin/pmap/'+encodeURIComponent(PM122.cur)?vPMap122(PM122.cur):location.hash='#admin/pmap/'+encodeURIComponent(PM122.cur)}
    catch(e){s.textContent=pm122Err(e);b.disabled=false}};
  setTimeout(()=>d.querySelector('#pmT').focus(),50)}
async function pm122Vers(m){const d=pm122Dlg(`<div class="d-flex align-items-center mb-2"><h5 class="mb-0 me-auto">إصدارات «${esc(m.title)}»</h5><button class="btn-close" data-pmx aria-label="إغلاق"></button></div><div id="pmVl">${skel(160)}</div><div class="pv mt-2" id="pmVp" hidden></div>`);
  let V;try{V=await pm122Rpc('nv_pmap_versions',{p_id:m.id})}catch(e){d.querySelector('#pmVl').innerHTML=`<div class="alert alert-warning">${esc(pm122Err(e))}</div>`;return}
  d.querySelector('#pmVl').innerHTML=`<div class="table-responsive"><table class="table table-sm align-middle mb-0"><thead><tr><th>الإصدار</th><th>العنوان</th><th>التاريخ</th><th>بواسطة</th><th></th></tr></thead><tbody>${V.map(v=>`<tr data-pmvrow="${v.ver}"><td>v${v.ver}${v.ver===m.ver?' <span class="badge text-bg-success">الحالي</span>':''}</td><td>${esc(v.title)}</td><td class="small">${new Date(v.at).toLocaleString('ar-SA-u-ca-gregory')}</td><td class="small">${esc(v.by_name||'—')}</td>
   <td class="text-nowrap"><button class="btn btn-sm btn-outline-secondary" data-pmv="${v.ver}">عرض</button>${v.ver!==m.ver?` <button class="btn btn-sm btn-outline-primary" data-pmr="${v.ver}">استرجاع</button>`:''}</td></tr>`).join('')}</tbody></table></div>`;
  d.querySelectorAll('[data-pmv]').forEach(b=>b.onclick=async()=>{const v=V.find(x=>x.ver===+b.dataset.pmv),p=d.querySelector('#pmVp');p.hidden=false;p.innerHTML=skel(200);
    try{p.innerHTML=await pm122Svg(v.body)}catch(e){p.innerHTML=`<div class="text-danger small">${esc(String(e.message||e).slice(0,300))}</div>`}});
  d.querySelectorAll('[data-pmr]').forEach(b=>b.onclick=async()=>{if(!confirm('استرجاع الإصدار '+b.dataset.pmr+'؟ يُحفظ كإصدار جديد ولا يُحذف شيء.'))return;b.disabled=true;
    try{const r=await pm122Rpc('nv_pmap_restore',{p_id:m.id,p_ver:+b.dataset.pmr});d.remove();toast('✓ استُرجع كإصدار '+(r&&r.ver||''));vPMap122(m.id)}catch(e){toast(pm122Err(e),5000);b.disabled=false}})}
function pm122Print(m){const v=$('#pm122view svg');if(!v){toast('انتظر حتى يُرسم المخطط');return}
  const s=v.cloneNode(true);s.style.width='100%';s.style.maxWidth='100%';s.removeAttribute('height');
  const w=window.open('','_blank');if(!w){toast('اسمح بالنوافذ المنبثقة للطباعة');return}
  w.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>${esc(m.title)}</title><link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;700&display=swap" rel="stylesheet"><style>@page{size:A4 landscape;margin:12mm}body{font-family:Cairo,Tahoma,sans-serif;margin:0;color:#0f172a}h1{font-size:20px;margin:0 0 4px}.m{font-size:12px;color:#64748b;margin-bottom:10px}.n{font-size:13px;border-inline-start:3px solid #2563eb;padding:4px 10px;margin-top:10px}svg{display:block;margin:0 auto}</style></head><body><h1>${esc(m.title)}</h1><div class="m">خريطة المنصة · الإصدار ${m.ver} · ${new Date().toLocaleDateString('ar-SA-u-ca-gregory')}</div>${s.outerHTML}${m.note?`<div class="n">${esc(m.note)}</div>`:''}<script>document.fonts.ready.then(()=>setTimeout(()=>print(),300))<\/script></body></html>`);w.document.close()}
</script>
