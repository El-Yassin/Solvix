<style id="nv-nv102-css">
.b102-chain{display:flex;align-items:flex-start;overflow-x:auto;padding:12px 4px 6px;margin:6px 0 4px}
.b102-b{flex:0 0 auto;width:124px;text-align:center}
.b102-t{width:64px;height:64px;margin:0 auto 6px;border-radius:18px;background:linear-gradient(180deg,#fff,#eef4ff);border:1px solid #dbe5f5;box-shadow:0 6px 16px rgba(37,99,235,.12);display:flex;align-items:center;justify-content:center;font-size:28px;position:relative}
.b102-b.done .b102-t::after{content:'✓';position:absolute;bottom:-6px;inset-inline-start:-6px;width:22px;height:22px;border-radius:50%;background:#16a34a;color:#fff;font-size:13px;line-height:22px;font-weight:700;box-shadow:0 0 0 2px #fff}
.b102-b.cur .b102-t{background:linear-gradient(180deg,#fff7ed,#ffedd5);border-color:#fdba74;box-shadow:0 0 0 4px #fed7aa,0 0 26px rgba(251,146,60,.65)}
.b102-b.ret .b102-t{background:#fef2f2;border-color:#fca5a5;box-shadow:0 0 0 4px #fecaca,0 0 22px rgba(239,68,68,.45)}
.b102-b.next{opacity:.55}
.b102-n{font-weight:700;font-size:13px;color:#0f172a;line-height:1.3}
.b102-o{font-size:11.5px;color:#64748b;margin-top:2px;line-height:1.3}
.b102-o.own{color:#7c3aed}
.b102-ar{flex:0 0 46px;height:64px;display:flex;align-items:center;position:relative}
.b102-ar::before{content:'';height:4px;width:100%;border-radius:4px;background:linear-gradient(270deg,#bfdbfe,#2563eb)}
.b102-ar::after{content:'';position:absolute;left:-6px;top:25px;border:7px solid transparent;border-right-color:#2563eb}
.b102-ar.done::before{background:linear-gradient(270deg,#86efac,#16a34a)}.b102-ar.done::after{border-right-color:#16a34a}
#v100 .v100-st{text-align:center;border-radius:18px;box-shadow:0 6px 18px rgba(15,23,42,.06)}
#v100 .v100-st .b102-t{margin-top:4px}
#v100 .v100-src{text-align:start}
#v100 .b102-x{font-size:12px;color:#7c3aed;margin-top:4px}
#b102dlg .b102-row{display:grid;grid-template-columns:34px 1.3fr 1.2fr 1.3fr 30px;gap:6px;align-items:center;margin-bottom:8px}
#b102dlg .b102-row .no{width:30px;height:30px;border-radius:50%;background:linear-gradient(135deg,#2563eb,#7c3aed);color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700}
@media(max-width:700px){#b102dlg .b102-row{grid-template-columns:30px 1fr;}#b102dlg .b102-row>*:nth-child(n+3){grid-column:2}}
</style>
<script id="nv-nv102">
/* NV102 (migration 077): approval stages as connected blocks.
   - «اعتماد الجرد»: every asset card shows its route as blocks (done ✓ / current glowing / returned red / next faded), each with its owner.
   - Route tab: blocks with icons; «⚡ ابدأ بأربع مراحل» names the 4 blocks and their owners at the start of a project (+ / − rows);
     «🏢 مسؤول خاص لمبنى» sets a building's own person per block (nv_bld_appr_set; wins over the project rule for that building only).
   - Plan table: ✅ per building opens the same building dialog. */
const IC102={leader:'👷',supervisor:'🧑‍💼',approver:'✅',users:'👤',building:'🏢',path:'🛡️'};
const SRC102={leader:'قائد الفريق من الخطة',supervisor:'المشرف من الخطة',approver:'المعتمِد من الخطة',users:'شخص محدد للمشروع',path:'حسب الأدوار (مالك / مدير المشروع)'};
/* the building's own person wins (device rule, same as the server) */
(function(){const o=window.owner100;if(typeof o!=='function')return;window.owner100=owner100=function(r,path){const c=S.collections.find(x=>x.id===r.asset_id);const st=path&&path.stages&&path.stages[r.stage_index];
  if(c&&st){const s=get('schools',c.school_id)||{},pr=c.project_id||s.project_id||'';const b=(R100.bld||[]).find(x=>x.p===pr&&x.s===c.school_id&&x.st===st.id);if(b)return {src:'building',users:b.users}}return o.apply(this,arguments)}})();
(function(){const o=window.who100;if(typeof o!=='function')return;window.who100=who100=function(r,path){const w=owner100(r,path);if(w.src==='building')return 'مسؤول خاص بهذا المبنى: '+w.users.map(u=>R100.names[u]||'—').join('، ');return o.apply(this,arguments)}})();
function ownTxt102(w,st){if(w.src==='path')return [...(st.roles||[]).map(x=>ROLE_L[x]||x),...(st.users||[]).map(u=>R100.names[u]||'')].filter(Boolean).slice(0,2).join('، ')||'—';return w.users.map(u=>R100.names[u]||'—').join('، ')}
function chain102(r,path){if(!r||!path||!path.stages)return '';const n=path.stages.length,ap=r.status==='approved';
  return `<div class="b102-chain" data-b102="${esc(r.asset_id)}" data-val="${ap?n:r.stage_index},${n},${esc(r.status)}">${path.stages.map((st,i)=>{const w=owner100({...r,stage_index:i},path);
    const k=ap||i<r.stage_index?'done':i===r.stage_index?(r.status==='returned'?'ret':'cur'):'next';
    return `${i?`<div class="b102-ar ${ap||i<=r.stage_index?'done':''}"></div>`:''}<div class="b102-b ${k}" title="${esc(st.name)}"><div class="b102-t">${IC102[w.src]||'🛡️'}</div><div class="b102-n">${esc(st.name)}</div><div class="b102-o ${w.src==='building'?'own':''}">${esc(ownTxt102(w,st))}</div></div>`}).join('')}</div>`}
window.chain102=chain102;
(function(){const va=window.vApprovals;if(typeof va!=='function')return;window.vApprovals=vApprovals=async function(){const res=await va.apply(this,arguments);try{deco102a()}catch(e){console.warn(e)}return res}})();
function deco102a(){const paths=new Map((S.approval_paths||[]).map(p=>[p.id,p])),runs=new Map((S.approvals||[]).map(r=>[r.asset_id,r]));
  $$('.sx36-card').forEach(card=>{if(card.querySelector('.b102-chain'))return;const a=card.querySelector('a[href^="#admin/collections/"]');if(!a)return;const id=decodeURIComponent(a.getAttribute('href').split('/').pop());const r=runs.get(id);if(!r)return;
    const m=card.querySelector('.sx36-muted');const html=chain102(r,paths.get(r.path_id));if(m)m.insertAdjacentHTML('afterend',html);else card.insertAdjacentHTML('afterbegin',html)})}
/* ---------- route tab ---------- */
(function(){const dr=window.draw100;if(typeof dr!=='function')return;window.draw100=draw100=function(){const r=dr.apply(this,arguments);try{deco102r()}catch(e){console.warn(e)}return r}})();
function deco102r(){const d=V100.d,box=$('#v100');if(!d||!box||!d.stages)return;
  box.querySelectorAll('.v100-st').forEach((c,i)=>{const s=d.stages[i];if(!s||c.querySelector('.b102-t'))return;c.insertAdjacentHTML('afterbegin',`<div class="b102-t">${IC102[s.src]||'🛡️'}</div>`);
    if(s.bld){const p=c.querySelector('.v100-pend');if(p)p.insertAdjacentHTML('beforebegin',`<div class="b102-x">🏢 ${s.bld} مبنى له مسؤول خاص في هذه المرحلة</div>`)}});
  const h=$('#v101Head');if(!h||$('#b102Bld'))return;const proj=pkey99()!=='';
  h.insertAdjacentHTML('beforeend',`${d.can&&proj&&!d.own?'<button class="btn btn-sm btn-primary" id="b102Four">⚡ ابدأ بأربع مراحل وحدد مسؤوليها</button>':''}${(window.can&&can('edit'))?'<button class="btn btn-sm btn-outline-primary" id="b102Bld">🏢 مسؤول خاص لمبنى</button>':''}`);
  if($('#b102Four'))$('#b102Four').onclick=()=>four102();if($('#b102Bld'))$('#b102Bld').onclick=()=>bld102()}
function accSel102(v,attr){return `<select class="form-select form-select-sm" ${attr}><option value="">— اختر شخصاً —</option>${acc99().map(a=>`<option value="${esc(a.id)}" ${v===a.id?'selected':''}>${esc(a.name)} · ${esc(a.sub)}</option>`).join('')}</select>`}
const FOUR102=[['مراجعة قائد الفريق','leader'],['مراجعة المشرف','supervisor'],['تدقيق الجودة','path'],['الاعتماد النهائي','approver']];
function four102(){let rows=FOUR102.map(([n,s])=>({n,s,u:''}));
  const row=(r,i)=>`<div class="b102-row" data-r="${i}"><span class="no">${i+1}</span><input class="form-control form-control-sm" data-fn value="${esc(r.n)}" maxlength="120" placeholder="اسم المرحلة">
    <select class="form-select form-select-sm" data-fs>${Object.entries(SRC102).map(([k,l])=>`<option value="${k}" ${r.s===k?'selected':''}>${esc(l)}</option>`).join('')}</select>
    <div data-fu ${r.s==='users'?'':'hidden'}>${accSel102(r.u,'data-fp')}</div><button type="button" class="btn btn-sm btn-outline-danger" data-fx title="حذف">−</button></div>`;
  const d=dlg99('⚡ مراحل اعتماد المشروع ومسؤولوها',`<p class="small text-muted">أربع مراحل مقترحة — غيّر الأسماء والمسؤولين، أو أضف واحذف. «من الخطة» = الشخص المحدد لكل مبنى في خطة الحصر (وإن لم يُحدَّد تبقى للمالك / مدير المشروع).</p>
   <div id="f102R"></div><button type="button" class="btn btn-sm btn-outline-primary mb-2" id="f102Add">+ مرحلة</button>
   <label class="form-label">السبب (إلزامي)</label><input class="form-control" id="f102x" value="بداية المشروع">`,`<button class="btn btn-primary" id="f102Go">اعتماد المراحل</button>`);d.id='b102dlg';
  const read=()=>{rows=[...d.querySelectorAll('[data-r]')].map(w=>({n:w.querySelector('[data-fn]').value,s:w.querySelector('[data-fs]').value,u:(w.querySelector('[data-fp]')||{}).value||''}))};
  const draw=()=>{$('#f102R').innerHTML=rows.map(row).join('');d.querySelectorAll('[data-fs]').forEach(s=>s.onchange=()=>{read();draw()});d.querySelectorAll('[data-fx]').forEach(b=>b.onclick=()=>{read();if(rows.length<2)return toast('مرحلة واحدة على الأقل.');rows.splice(+b.closest('[data-r]').dataset.r,1);draw()})};draw();
  $('#f102Add').onclick=()=>{read();if(rows.length>=8)return toast('8 مراحل كحد أقصى.');rows.splice(rows.length-1,0,{n:'',s:'users',u:''});draw()};
  $('#f102Go').onclick=async()=>{read();if(rows.some(r=>!r.n.trim()))return toast('اكتب اسم كل مرحلة.');if(rows.some(r=>r.s==='users'&&!r.u))return toast('اختر الشخص للمراحل «شخص محدد».');
    const st=rows.map((r,i)=>({id:'b'+i+Date.now().toString(36),name:r.n.trim(),roles:r.s==='users'?[]:r.s==='path'?['owner','manager','coordinator','auditor']:['owner','manager'],users:[],owner:r.s==='users'?{src:'users',users:[r.u]}:{src:r.s}}));
    if(await path101(st,$('#f102x').value,'اعتُمدت مراحل المشروع.'))d.close()}}
/* a building's own person per block */
async function bld102(sid){if(!V100.d||V100.d.__p!==pkey99()){try{V100.d=await rpc99('nv_appr_route_get',{p_project:pkey99()});V100.d.__p=pkey99()}catch(e){return toast(err99(e),5000)}}
  if(!V99.ppl)try{V99.ppl=await rpc99('nv_survey_people')}catch(e){}
  let L=[];try{L=await rpc99('nv_bld_appr_list',{p_project:pkey99()})}catch(e){return toast(/nv_bld|schema cache|Could not find/.test(e.message||'')?'شغّل solvix_setup.sql المحدَّث (الترحيل 077) في قاعدة المشروع.':err99(e),6000)}
  const B=sch99().slice().sort((a,b)=>String(a.name).localeCompare(String(b.name),'ar')),S2=V100.d.stages;
  const d=dlg99('🏢 مسؤول خاص لمبنى',`<div class="row g-2 mb-2"><div class="col-md-5"><input class="form-control form-control-sm" id="b102q" placeholder="بحث عن مبنى…"></div><div class="col-md-7"><select class="form-select form-select-sm" id="b102s">${B.map(s=>`<option value="${esc(s.id)}" data-n="${esc(n99(s.name+' '+(s.ident||'')+' '+(s.moe||'')))}" ${s.id===sid?'selected':''}>${esc(s.name)} · ${esc(s.moe||s.ident||'')}${L.some(x=>x.school===s.id)?' ★':''}</option>`).join('')}</select></div></div>
   <div id="b102B"></div><label class="form-label mt-2">السبب (إلزامي)</label><input class="form-control" id="b102x"><div class="small text-muted mt-2">يتغيّر المسؤول لهذا المبنى فقط، وتنتقل إليه الأصول المنتظرة في تلك المرحلة. «حسب المشروع» = يرجع لقاعدة المشروع.</div>`,`<button class="btn btn-primary" id="b102Go">حفظ</button>`);d.id='b102dlg';
  const proj=sid2=>{const p=(R100.plan||[]).find(x=>x.p===pkey99()&&x.s===sid2)||{};return p};
  const draw=()=>{const s=$('#b102s').value,P=proj(s);$('#b102B').innerHTML=`<div class="b102-chain" style="justify-content:flex-start">${S2.map((st,i)=>{const o=L.find(x=>x.school===s&&x.stage===st.id);
      const def=ROLE100[st.src]?(P[st.src]?accName99(P[st.src]):'— ('+ROLE100[st.src]+' غير محدد) —'):st.src==='users'?st.users.map(accName99).join('، '):'الأدوار';
      return `${i?'<div class="b102-ar"></div>':''}<div class="b102-b ${o?'cur':''}" style="width:170px"><div class="b102-t">${o?'🏢':IC102[st.src]||'🛡️'}</div><div class="b102-n">${esc(st.name)}</div><div class="b102-o">المشروع: ${esc(def)}</div>
        <select class="form-select form-select-sm mt-1" data-b102st="${esc(st.id)}" data-was="${esc(o?o.users[0]:'')}"><option value="">حسب المشروع</option>${acc99().map(a=>`<option value="${esc(a.id)}" ${o&&o.users[0]===a.id?'selected':''}>${esc(a.name)}</option>`).join('')}</select></div>`}).join('')}</div>`};
  $('#b102s').onchange=draw;$('#b102q').oninput=e=>{const q=n99(e.target.value);const o=[...$('#b102s').options].find(x=>!q||x.dataset.n.includes(q));[...$('#b102s').options].forEach(x=>x.hidden=!!q&&!x.dataset.n.includes(q));if(o&&o.value!==$('#b102s').value){$('#b102s').value=o.value;draw()}};draw();
  $('#b102Go').onclick=async()=>{const s=$('#b102s').value,ch=[...d.querySelectorAll('[data-b102st]')].filter(x=>x.value!==x.dataset.was);if(!ch.length)return toast('لم يتغيّر شيء.');
    try{for(const x of ch)await rpc99('nv_bld_appr_set',{p_project:pkey99(),p_school:s,p_stage:x.dataset.b102st,p_users:x.value?[x.value]:null,p_reason:$('#b102x').value});d.close();toast('حُفظ مسؤولو المبنى.');R100.at=0;if($('#v100'))load100()}
    catch(e){toast(/reason required/.test(e.message||'')?'اكتب السبب.':err99(e),5000)}}}
window.bld102=bld102;
/* ✅ per building in the plan table */
(function(){const dr=window.draw99;if(typeof dr!=='function')return;window.draw99=draw99=function(){const r=dr.apply(this,arguments);if(Cloud.on&&window.can&&can('edit'))$$('#v99T tr[data-v99row]:not([data-out]) [data-v99e]').forEach(b=>{if(b.nextElementSibling&&b.nextElementSibling.dataset.b102b)return;
  b.insertAdjacentHTML('afterend',`<button class="btn btn-sm btn-outline-secondary ms-1" title="مسؤولو مراحل الاعتماد لهذا المبنى" data-b102b="${esc(b.dataset.v99e)}">✅</button>`);b.nextElementSibling.onclick=async()=>{await loadR100(true);bld102(b.dataset.v99e)}});return r}})();
</script>
