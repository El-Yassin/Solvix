<style id="nv-nv94-css">
#t94 .t94-top{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin-bottom:14px}
#t94 .t94-pr{flex:1 1 220px;min-width:200px}#t94 .t94-pr .bar{height:9px;border-radius:9px;background:#e2e8f0;overflow:hidden}#t94 .t94-pr .bar i{display:block;height:100%;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
#t94 .t94-st{border:1px solid #e2e8f0;border-radius:14px;background:#fff;margin-bottom:12px;overflow:hidden}
#t94 .t94-st>.hd{display:flex;align-items:center;gap:10px;padding:12px 14px;border-bottom:1px solid #f1f5f9;flex-wrap:wrap}
#t94 .t94-st>.hd .n{width:30px;height:30px;border-radius:50%;display:grid;place-items:center;font-weight:800;color:#fff;background:#94a3b8;flex:none}
#t94 .t94-st.ok>.hd .n{background:#16a34a}#t94 .t94-st.warn>.hd .n{background:#f59e0b}
#t94 .t94-st>.hd h3{font-size:16px;margin:0;font-weight:800}#t94 .t94-st>.hd .sp{flex:1}
#t94 .t94-st>.bd{padding:12px 14px}#t94 .t94-st .why{font-size:12.5px;color:#64748b;margin-bottom:8px}
#t94 .chip{display:inline-block;border-radius:999px;padding:2px 9px;font-size:12px;font-weight:700;margin:2px 0 2px 4px;background:#f1f5f9;color:#334155}
#t94 .chip.g{background:#dcfce7;color:#166534}#t94 .chip.y{background:#fef3c7;color:#92400e}#t94 .chip.b{background:#dbeafe;color:#1e40af}
#t94 .lv{display:flex;flex-wrap:wrap;align-items:center;gap:4px}#t94 .lv .a{color:#94a3b8}
#t94 .sc-cat{border:1px solid #e2e8f0;border-radius:10px;margin-bottom:6px}#t94 .sc-cat>summary{display:flex;gap:8px;align-items:center;padding:7px 10px;cursor:pointer;list-style:none}
#t94 .sc-cat>summary::-webkit-details-marker{display:none}#t94 .sc-cat .ty{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:2px 12px;padding:4px 12px 10px}
#t94 .sc-cat .ty label{font-size:13px;display:flex;gap:6px;align-items:flex-start}#t94 .sc-cat .ty small{color:#94a3b8;display:block;font-size:11px}
#t94 .t94-agree{display:flex;align-items:center;gap:6px;font-weight:700;font-size:13px;white-space:nowrap}
</style>
<script id="nv-nv94">
/* NV94 — «اتفاق المشروع مع المالك»: one page that collects what is agreed with the owner when he and his project are added:
   1 who approves the survey (the approval path), 2 the classification levels (NV90 «catalog»), 3 which assets are surveyed and their
   items per level (settings.tpl.scope.types; the field form lists only these — inScope94 in core.js), 4 the project type (NV86 kind),
   5 the owner and the logos (tpl.owner + NV81 «logos»), 6 the other data (building form NV46, extra fields NV93, label, notes).
   Each step shows its state and a «تم الاتفاق» mark (tpl.ok); the agreement prints for signature, and the whole setup saves as a
   template file that can be loaded into another owner's database (levels, scope by asset code, fields, label, approval stages). */
PAGE_META.template=['bi-file-earmark-check','ما اتُّفق عليه مع المالك: من يعتمد، المستويات، الأصول المشمولة، نوع المشروع، المالك والشعارات، والبيانات الأخرى'];
const T94S=[['approver','من يعتمد الحصر'],['levels','مستويات الحصر'],['scope','الأصول المشمولة وأصنافها'],['kind','نوع المشروع'],['owner','المالك والشعارات'],['other','البيانات الأخرى']];
const tpl94=()=>{const t=S.settings&&S.settings.tpl;return t&&typeof t==='object'?t:{}};
const T94={staff:null,open:{},q:''};
async function tplSave94(patch,msg){const old=S.settings.tpl;const t=Object.assign({},tpl94(),patch);for(const k of Object.keys(t))if(t[k]===undefined)delete t[k];S.settings.tpl=t;await saveNow('settings');
  if(Cloud.on){Cloud.err=null;try{await Cloud.sync()}catch(e){Cloud.err=Cloud.err||e}if(Cloud.err){S.settings.tpl=old;const m=(Cloud.err&&Cloud.err.message)||String(Cloud.err);alert('لم يُحفظ: '+(/unknown setting|invalid project template|schema cache/.test(m)?'قاعدة البيانات تحتاج ترقية: شغّل solvix_setup.sql المحدَّث (الترحيل 072).':m));return false}}
  if(msg)setAFlash(msg);return true}
const scopeTypes94=()=>{const s=tpl94().scope;return s&&Array.isArray(s.types)?s.types:null};
const ctTypes94=()=>(isCatalog()?S.types.filter(x=>x.code):S.types);
/* the state of each step: [done, short text] */
function t94State(k){const t=tpl94(),P=(S.approval_paths||[]).find(p=>p.active&&!p.project_id);
  if(k==='approver')return P?[true,(P.stages||[]).length+' مرحلة']:[!Cloud.on,Cloud.on?'لم يُحدَّد مسار اعتماد':'بدون الخادم'];
  if(k==='levels')return [catSet90(),catSet90()?catN90()+' مستويات':'الافتراضي (4 مستويات)'];
  if(k==='scope'){const s=scopeTypes94(),n=ctTypes94().length;return s?[s.length>0,`${s.filter(id=>get('types',id)).length} من ${n} صنف`]:[n>0,n?`كل الأصناف (${n})`:'دليل الأصول فارغ']}
  if(k==='kind'){const L=window.P74?P74.all():[];return [L.length>0,L.length?L.length+' مشروع':'لا يوجد مشروع']}
  if(k==='owner'){const o=t.owner||{},lg=S.settings.logos||{};return [!!o.name,(o.name||'بدون اسم المالك')+' • '+['client','owner','consultant'].filter(x=>lg[x]).length+' شعار']}
  return [true,((S.settings.site&&S.settings.site.extra||[]).length)+' حقل مبانٍ • '+((S.settings.afields&&S.settings.afields.fields||[]).length)+' حقل أصول']}
function t94Head(k,i){const t=tpl94(),[ok,txt]=t94State(k),agreed=!!(t.ok&&t.ok[k]);
  return `<div class="hd"><span class="n">${agreed?'✓':i+1}</span><h3>${T94S[i][1]}</h3><span class="chip ${ok?'b':'y'}" data-t94s="${k}">${esc(txt)}</span><span class="sp"></span>
   ${can('settings')?`<label class="t94-agree"><input type="checkbox" class="form-check-input m-0" data-t94ok="${k}" ${agreed?'checked':''}> تم الاتفاق مع المالك</label>`:agreed?'<span class="chip g">تم الاتفاق</span>':''}</div>`}
const roleTxt94=r=>(window.ROLE_L&&ROLE_L[r])||r;
function stageTxt94(s){const who=(s.users||[]).length?(s.users||[]).map(u=>{const x=(T94.staff||[]).find(y=>y.user_id===u);return x?(x.name||x.email):'مستخدم محدد'}).join('، '):(s.roles||[]).map(roleTxt94).join(' أو ');return `<b>${esc(s.name||'')}</b> — ${esc(who||'—')}`}
function t94Body(k){const t=tpl94(),ed=can('settings');
  if(k==='approver'){const P=(S.approval_paths||[]).find(p=>p.active&&!p.project_id);return `<div class="why">من يعتمد الأصول بعد الحصر، وبأي ترتيب. لكل مرحلة دور أو شخص محدد.</div>
    ${P?`<ol class="mb-2">${(P.stages||[]).map(s=>`<li>${stageTxt94(s)}</li>`).join('')}</ol><div class="small text-muted mb-2">المسار: ${esc(P.name||'')}${P.requirements?' • شروط: '+['photos','serial','review'].filter(x=>P.requirements[x]).map(x=>({photos:'صورة الأصل',serial:'الرقم التسلسلي',review:'مراجعة الصور'})[x]).join('، '):''}</div>`:`<p class="text-muted small">${Cloud.on?'لا يوجد مسار اعتماد مفعّل.':'مسار الاعتماد يتطلب الاتصال بقاعدة البيانات.'}</p>`}
    ${ed&&Cloud.on?'<a class="btn btn-sm btn-outline-primary" href="#admin/approval-path"><i class="bi bi-signpost-split me-1"></i>تعديل مسار الاعتماد</a>':''}`}
  if(k==='levels'){const L=catCfg90();return `<div class="why">تقسيم دليل الأصول من الفئة العامة حتى وصف الأصل، كما اتُّفق مع المالك.</div>
    <div class="lv mb-2" data-kpi="t94lv" data-val="${L.length}">${L.map((x,i)=>`${i?'<span class="a">›</span>':''}<span class="chip b">${i+1}. ${esc(x.ar)}${x.en?' / '+esc(x.en):''}</span>`).join('')}</div>
    ${ed?'<a class="btn btn-sm btn-outline-primary" href="#admin/asset-types?levels=1"><i class="bi bi-diagram-3 me-1"></i>تعديل المستويات وأسمائها</a> <a class="btn btn-sm btn-outline-secondary" href="#admin/asset-types"><i class="bi bi-journal-bookmark me-1"></i>دليل الأصول</a>':''}`}
  if(k==='scope')return t94Scope();
  if(k==='kind'){const L=window.P74?P74.all():[],K=window.P86_KIND||{};return `<div class="why">نوع كل مشروع لهذا المالك: حصر وتأسيس سجل، أو تدقيق سجل قائم، أو مطابقة وتحديث سجل.</div>
    ${L.length?`<table class="table table-sm mb-2"><thead><tr><th>المشروع</th><th>النوع</th><th>الحالة</th></tr></thead><tbody>${L.map(p=>`<tr data-t94p="${esc(p.id)}"><td><b>${esc(p.code)}</b> — ${esc(p.name)}</td><td>${esc(K[p.kind||'baseline']||p.kind||'')}</td><td>${esc(({active:'نشط',paused:'متوقف',closed:'مغلق'})[p.status]||p.status||'')}</td></tr>`).join('')}</tbody></table>`:'<p class="text-muted small">لم يُنشأ مشروع بعد.</p>'}
    ${ed&&window.p74Form&&(!Cloud.on||can('edit'))?'<button class="btn btn-sm btn-outline-primary" id="t94NewP"><i class="bi bi-plus-lg me-1"></i>مشروع جديد</button> ':''}<a class="btn btn-sm btn-outline-secondary" href="#admin/projects"><i class="bi bi-kanban me-1"></i>صفحة المشاريع</a>`}
  if(k==='owner'){const o=t.owner||{},lg=S.settings.logos||{},nm=lg.names||{},dis=ed?'':'disabled';const f=(key,l,ph,dir)=>`<div class="col-md-4"><label class="form-label small mb-0">${l}</label><input class="form-control form-control-sm" data-t94o="${key}" maxlength="200" value="${esc(o[key]||'')}" placeholder="${ph||''}" ${dir?`dir="${dir}"`:''} ${dis}></div>`;
    const logo=(x,l)=>`<div class="text-center" style="width:120px"><div class="border rounded-3 d-flex align-items-center justify-content-center bg-white" style="height:64px">${lg[x]?`<img src="${esc(lg[x])}" alt="" style="max-width:110px;max-height:56px">`:'<span class="text-muted small">لا يوجد</span>'}</div><div class="small mt-1">${l}${nm[x]?'<br><b>'+esc(nm[x])+'</b>':''}</div></div>`;
    return `<div class="why">الجهة المالكة وممثلها، ورقم العقد، والاستشاري. الشعارات تُطبع على كل التقارير.</div>
    <div class="row g-2 mb-2">${f('name','اسم الجهة المالكة *','مثال: وزارة التعليم')}${f('rep','ممثل المالك')}${f('phone','الجوال','05…','ltr')}${f('email','البريد','','ltr')}${f('ref','رقم العقد / المرجع')}${f('consultant','الاستشاري')}</div>
    ${ed?'<button class="btn btn-sm btn-primary mb-3" id="t94OSave"><i class="bi bi-check2 me-1"></i>حفظ بيانات المالك</button>':''}
    <div class="d-flex flex-wrap gap-3 align-items-start">${logo('client','شعار العميل')}${logo('owner','شعار المالك')}${logo('consultant','شعار الاستشاري')}</div>
    ${ed?'<a class="btn btn-sm btn-outline-secondary mt-2" href="#admin/settings"><i class="bi bi-images me-1"></i>تعديل الشعارات</a>':''}`}
  const site=(S.settings.site&&S.settings.site.extra)||[],af=(S.settings.afields&&S.settings.afields.fields)||[],Z=labelSize();
  return `<div class="why">ما يُجمع إضافةً للأصل والمبنى، وشكل الملصق، وأي اتفاقات أخرى.</div>
   <ul class="mb-2 small"><li>حقول المبنى الخاصة: ${site.length?site.map(x=>esc(x.l||x.k)).join('، '):'لا يوجد'} — <a href="#admin/site-form">نموذج بيانات المباني</a></li>
   <li>حقول الأصل الإضافية: ${af.length?af.map(x=>esc(x.l)+(x.t==='select'?' (قائمة)':'')+(x.on===false?' — موقوف':'')).join('، '):'لا يوجد'} — <a href="#admin/asset-fields">حقول الحصر الإضافية</a></li>
   <li>الملصق: ${esc(Z.w)} × ${esc(Z.h)} سم${Z.one?' — طابعة ملصقات':' — A4'} — <a href="#admin/label">إعدادات الملصق</a></li></ul>
   <label class="form-label small mb-0">اتفاقات أخرى وملاحظات</label><textarea class="form-control" id="t94Notes" rows="3" maxlength="4000" ${ed?'':'disabled'} placeholder="مثال: لا تُحصر الأصول المستأجرة، صور اللوحة إلزامية في المختبرات…">${esc(t.notes||'')}</textarea>
   ${ed?'<button class="btn btn-sm btn-primary mt-2" id="t94NSave"><i class="bi bi-check2 me-1"></i>حفظ الملاحظات</button>':''}`}
/* step 3: categories (level 1) → items, ticked = surveyed */
function t94Scope(){const ed=can('settings'),T=ctTypes94(),sel=scopeTypes94(),on=id=>!sel||sel.includes(id),q=norm(T94.q||'');
  const cats=S.categories.filter(k=>T.some(x=>x.cat===k.id)).sort((a,b)=>a.ar.localeCompare(b.ar,'ar'));const n=T.filter(x=>on(x.id)).length;
  return `<div class="why">اختر الأصناف التي يحصرها الفريق لهذا المالك. يظهر للمشرف في نموذج الأصل الأصناف المحددة فقط (الأصول المسجلة سابقاً لا تتأثر).</div>
   <div class="d-flex flex-wrap gap-2 align-items-center mb-2"><span class="chip ${sel?'y':'g'}" data-kpi="t94scope" data-val="${n},${T.length}">${sel?`محدد: ${n} من ${T.length}`:`الكل (${T.length})`}</span>
    <input class="form-control form-control-sm" style="max-width:240px" id="t94Q" placeholder="بحث في الأصناف…" value="${esc(T94.q||'')}">
    ${ed?`<button class="btn btn-sm btn-outline-secondary" data-t94all="1">تحديد الكل</button><button class="btn btn-sm btn-outline-secondary" data-t94all="0">إلغاء الكل</button><button class="btn btn-sm btn-primary ms-auto" id="t94SSave"><i class="bi bi-check2 me-1"></i>حفظ الأصول المشمولة</button>`:''}</div>
   <div id="t94Cats">${cats.map(k=>{const L=T.filter(x=>x.cat===k.id&&(!q||norm([x.ar,x.en,x.code,typeLevels(x)].join(' ')).includes(q))).sort((a,b)=>(a.code||a.ar).localeCompare(b.code||b.ar,'ar'));if(q&&!L.length)return '';const all=T.filter(x=>x.cat===k.id),m=all.filter(x=>on(x.id)).length;
     return `<details class="sc-cat" data-t94c="${esc(k.id)}" ${T94.open[k.id]||q?'open':''}><summary><input type="checkbox" class="form-check-input m-0" data-t94cat="${esc(k.id)}" ${m===all.length?'checked':''} ${ed?'':'disabled'}><b>${esc(k.ar)}</b><span class="chip ${m===all.length?'g':m?'y':''}">${m} / ${all.length}</span></summary>
      <div class="ty">${L.map(x=>`<label><input type="checkbox" class="form-check-input m-0 mt-1" data-t94t="${esc(x.id)}" ${on(x.id)?'checked':''} ${ed?'':'disabled'}><span>${esc(x.ar)}${x.critical?' <span class="text-danger">●</span>':''}<small>${esc([typeMid90?typeMid90(x).filter(Boolean).join(' › '):'',x.code].filter(Boolean).join(' • '))}</small></span></label>`).join('')}</div></details>`}).join('')||'<p class="text-muted small">دليل الأصول فارغ — أضِفه من «دليل الأصول».</p>'}</div>`}
async function vTpl94(){if(!can('view'))return go('#admin');const h=location.hash;
  adminShell('template','اتفاق المشروع مع المالك',`${t97Tabs('template')}<div id="t94">${skel(320)}</div>`);
  try{if(Cloud.on){await loadApprovals().catch(()=>{});if(T94.staff===null){try{T94.staff=Cloud.chk(await (await Cloud.sb()).from('nv_staff').select('user_id,name,email'))||[]}catch(e){T94.staff=[]}}}if(window.P74)await P74.load()}catch(e){}
  if(location.hash!==h)return;t94Draw()}
function t94Draw(){const box=$('#t94');if(!box)return;const t=tpl94(),ed=can('settings'),n=T94S.filter(([k])=>t.ok&&t.ok[k]).length;
  box.innerHTML=`<div class="t94-top"><div class="t94-pr"><div class="small fw-bold mb-1" data-kpi="t94" data-val="${n},${T94S.length}">تم الاتفاق على ${n} من ${T94S.length} بنود${t.agreed_at?` • اعتُمد الاتفاق ${esc(fmtYmd(t.agreed_at))}${t.agreed_by?' — '+esc(t.agreed_by):''}`:''}</div><div class="bar"><i style="width:${Math.round(n/T94S.length*100)}%"></i></div></div>
    <button class="btn btn-sm btn-outline-dark" id="t94Print"><i class="bi bi-printer me-1"></i>وثيقة الاتفاق</button>
    ${ed?`<button class="btn btn-sm btn-outline-primary" id="t94Exp"><i class="bi bi-download me-1"></i>حفظ كقالب</button><button class="btn btn-sm btn-outline-primary" id="t94Imp"><i class="bi bi-upload me-1"></i>تحميل قالب</button><input type="file" id="t94File" accept=".json,application/json" hidden>
    <button class="btn btn-sm btn-success" id="t94Agree" ${n<T94S.length?'disabled title="علّم كل البنود «تم الاتفاق» أولاً"':''}><i class="bi bi-patch-check me-1"></i>${t.agreed_at?'تحديث تاريخ الاعتماد':'اعتماد الاتفاق'}</button>`:''}</div>
   ${T94S.map(([k],i)=>{const [ok]=t94State(k),agreed=!!(t.ok&&t.ok[k]);return `<section class="t94-st ${agreed?'ok':ok?'':'warn'}" data-t94="${k}">${t94Head(k,i)}<div class="bd">${t94Body(k)}</div></section>`}).join('')}`;
  t94Bind()}
function t94Bind(){const box=$('#t94');
  box.querySelectorAll('[data-t94ok]').forEach(x=>x.onchange=async()=>{const ok=Object.assign({},tpl94().ok||{});if(x.checked)ok[x.dataset.t94ok]=true;else delete ok[x.dataset.t94ok];if(await tplSave94({ok}))t94Draw();else x.checked=!x.checked});
  const o=$('#t94OSave');if(o)o.onclick=async()=>{const own={};box.querySelectorAll('[data-t94o]').forEach(i=>{const v=i.value.trim();if(v)own[i.dataset.t94o]=v});if(!own.name)return alert('اكتب اسم الجهة المالكة.');if(own.email&&!/^\S+@\S+\.\S+$/.test(own.email))return alert('البريد غير صحيح.');
    if(await tplSave94({owner:own},'تم حفظ بيانات المالك.'))t94Draw()};
  const ns=$('#t94NSave');if(ns)ns.onclick=async()=>{if(await tplSave94({notes:$('#t94Notes').value.trim()||undefined},'تم حفظ الملاحظات.'))t94Draw()};
  const np=$('#t94NewP');if(np)np.onclick=()=>p74Form({});
  const q=$('#t94Q');if(q)q.oninput=()=>{T94.q=q.value;const p=q.selectionStart;$('[data-t94="scope"] .bd').innerHTML=t94Scope();t94BindScope();const q2=$('#t94Q');q2.focus();q2.setSelectionRange(p,p)};
  t94BindScope();
  const pr=$('#t94Print');if(pr)pr.onclick=t94Print;
  const ex=$('#t94Exp');if(ex)ex.onclick=t94Export;
  const im=$('#t94Imp');if(im){im.onclick=()=>$('#t94File').click();$('#t94File').onchange=e=>{const f=e.target.files[0];e.target.value='';if(f)t94Import(f)}}
  const ag=$('#t94Agree');if(ag)ag.onclick=async()=>{const by=prompt('اسم من اعتمد الاتفاق من جهة المالك:',(tpl94().owner||{}).rep||'');if(by===null)return;if(await tplSave94({agreed_at:new Date().toISOString(),agreed_by:by.trim().slice(0,200)||null},'تم اعتماد اتفاق المشروع.'))t94Draw()}}
function t94BindScope(){const box=$('[data-t94="scope"]');if(!box)return;
  box.querySelectorAll('details.sc-cat').forEach(d=>d.ontoggle=()=>{T94.open[d.dataset.t94c]=d.open});
  box.querySelectorAll('[data-t94cat]').forEach(c=>{c.onclick=e=>e.stopPropagation();c.onchange=()=>{box.querySelectorAll(`[data-t94c="${CSS.escape(c.dataset.t94cat)}"] [data-t94t]`).forEach(x=>x.checked=c.checked)}});
  box.querySelectorAll('[data-t94all]').forEach(b=>b.onclick=()=>box.querySelectorAll('[data-t94t],[data-t94cat]').forEach(x=>x.checked=b.dataset.t94all==='1'));
  const sv=$('#t94SSave');if(sv)sv.onclick=async()=>{const T=ctTypes94(),checked=new Set();const sel=scopeTypes94();
    /* types hidden by the search keep their previous state */
    for(const x of T){const i=box.querySelector(`[data-t94t="${CSS.escape(x.id)}"]`);if(i?i.checked:(!sel||sel.includes(x.id)))checked.add(x.id)}
    const ids=T.filter(x=>checked.has(x.id)).map(x=>x.id);if(!ids.length)return alert('اختر صنفاً واحداً على الأقل.');
    const scope=ids.length===T.length?null:{types:ids};
    if(await tplSave94({scope:scope||undefined},scope?`تم حفظ ${ids.length} صنف مشمول — تظهر للمشرفين وحدها في نموذج الأصل.`:'كل الأصناف مشمولة.'))t94Draw()}}
/* the agreement document (print / PDF) */
function t94Print(){const t=tpl94(),o=t.owner||{},P=(S.approval_paths||[]).find(p=>p.active&&!p.project_id),L=catCfg90(),T=ctTypes94(),sel=scopeTypes94(),K=window.P86_KIND||{};
  const cats=S.categories.filter(k=>T.some(x=>x.cat===k.id)).map(k=>{const all=T.filter(x=>x.cat===k.id),inn=all.filter(x=>!sel||sel.includes(x.id));return {k,all,inn}}).filter(c=>c.inn.length);
  const site=(S.settings.site&&S.settings.site.extra)||[],af=((S.settings.afields&&S.settings.afields.fields)||[]).filter(x=>x.on!==false),Z=labelSize(),pj=window.P74?P74.all():[];
  const sec=(n,ttl,body)=>`<h2>${n}. ${ttl}${t.ok&&t.ok[T94S[n-1][0]]?' <span class="ok">✓ تم الاتفاق</span>':''}</h2>${body}`;
  const html=`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>اتفاق مشروع الحصر — ${esc(o.name||'')}</title><link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;700;800&display=swap" rel="stylesheet">
   <style>body{font-family:Cairo,Tahoma,sans-serif;color:#0f172a;margin:0}.pg{max-width:190mm;margin:0 auto;padding:12mm 0}h1{font-size:22px;margin:6px 0 2px}h2{font-size:15px;margin:18px 0 6px;border-bottom:2px solid #2563eb;padding-bottom:3px}
   table{width:100%;border-collapse:collapse;font-size:12.5px}td,th{border:1px solid #cbd5e1;padding:4px 7px;text-align:right;vertical-align:top}th{background:#f1f5f9}.ok{font-size:12px;color:#166534}.mut{color:#64748b;font-size:12px}
   .sig{display:grid;grid-template-columns:1fr 1fr;gap:24px;margin-top:28px}.sig div{border-top:1px solid #0f172a;padding-top:6px;font-size:13px;min-height:60px}@page{size:A4;margin:10mm}</style></head><body><div class="pg">
   ${window.logosHtml81?logosHtml81():''}<h1>اتفاق مشروع حصر الأصول</h1><div class="mut">${esc(o.name||'—')}${o.ref?' • عقد/مرجع: '+esc(o.ref):''} • ${esc(fmtYmd(new Date().toISOString()))}</div>
   ${sec(1,'من يعتمد الحصر',P?`<table><tr><th>#</th><th>المرحلة</th><th>المعتمد</th></tr>${(P.stages||[]).map((s,i)=>`<tr><td>${i+1}</td><td>${esc(s.name||'')}</td><td>${stageTxt94(s).replace(/<[^>]+>/g,'').split(' — ').slice(1).join(' — ')}</td></tr>`).join('')}</table>`:'<p class="mut">لم يُحدَّد.</p>')}
   ${sec(2,'مستويات الحصر',`<table><tr>${L.map((x,i)=>`<th>المستوى ${i+1}</th>`).join('')}</tr><tr>${L.map(x=>`<td>${esc(x.ar)}${x.en?'<br><span class="mut">'+esc(x.en)+'</span>':''}</td>`).join('')}</tr></table>`)}
   ${sec(3,'الأصول المشمولة',`<p class="mut">${sel?`${cats.reduce((a,c)=>a+c.inn.length,0)} صنف من ${T.length}`:`كل أصناف الدليل (${T.length})`}</p><table><tr><th>${esc(L[0].ar)}</th><th>الأصناف</th></tr>${cats.map(c=>`<tr><td><b>${esc(c.k.ar)}</b><br><span class="mut">${c.inn.length} / ${c.all.length}</span></td><td>${c.inn.map(x=>esc(x.ar)).join('، ')}</td></tr>`).join('')}</table>`)}
   ${sec(4,'نوع المشروع',pj.length?`<table><tr><th>المشروع</th><th>النوع</th></tr>${pj.map(p=>`<tr><td>${esc(p.code)} — ${esc(p.name)}</td><td>${esc(K[p.kind||'baseline']||'')}</td></tr>`).join('')}</table>`:'<p class="mut">لم يُنشأ مشروع.</p>')}
   ${sec(5,'المالك والشعارات',`<table>${[['الجهة المالكة',o.name],['ممثل المالك',o.rep],['الجوال',o.phone],['البريد',o.email],['رقم العقد / المرجع',o.ref],['الاستشاري',o.consultant]].map(([l,v])=>`<tr><th style="width:35%">${l}</th><td>${esc(v||'—')}</td></tr>`).join('')}</table>`)}
   ${sec(6,'البيانات الأخرى',`<table><tr><th style="width:35%">حقول المبنى الخاصة</th><td>${site.map(x=>esc(x.l||x.k)).join('، ')||'—'}</td></tr><tr><th>حقول الأصل الإضافية</th><td>${af.map(x=>esc(x.l)+(x.req?' (إلزامي)':'')+(x.t==='select'?': '+esc((x.opts||[]).join(' / ')):'')).join('<br>')||'—'}</td></tr><tr><th>الملصق</th><td>${esc(Z.w)} × ${esc(Z.h)} سم</td></tr><tr><th>ملاحظات</th><td>${esc(t.notes||'—').replace(/\n/g,'<br>')}</td></tr></table>`)}
   ${t.agreed_at?`<p class="mut">اعتُمد الاتفاق بتاريخ ${esc(fmtYmd(t.agreed_at))}${t.agreed_by?' — '+esc(t.agreed_by):''}</p>`:''}
   <div class="sig"><div>عن الجهة المالكة<br>${esc(o.rep||'')}</div><div>عن مقدّم الخدمة</div></div></div><script>document.fonts.ready.then(()=>setTimeout(()=>print(),300))<\/script></body></html>`;
  const w=window.open('','_blank');if(!w)return alert('اسمح بالنوافذ المنبثقة لطباعة الوثيقة.');w.document.write(html);w.document.close()}
/* a template file: what can be reused for another owner (no ids, no photos, no people) */
function t94Pack(){const t=tpl94(),P=(S.approval_paths||[]).find(p=>p.active&&!p.project_id),sel=scopeTypes94(),Z=S.settings.label||{};const lab={};for(const k of ['w','h','one','rot','ar','en','qr','fmt','bc'])if(Z[k]!==undefined)lab[k]=Z[k];
  return {solvix_template:1,version:NV.version,at:new Date().toISOString(),levels:S.settings.catalog||null,scope_codes:sel?ctTypes94().filter(x=>sel.includes(x.id)).map(x=>x.code||x.ar):null,
   afields:S.settings.afields||null,site:S.settings.site||null,label:lab,approval:P?{name:P.name,stages:(P.stages||[]).map(s=>({id:s.id,name:s.name,roles:s.roles||[],users:[]})),requirements:P.requirements||{}}:null,notes:t.notes||''}}
function t94Export(){const o=t94Pack(),b=new Blob([JSON.stringify(o,null,2)],{type:'application/json'}),a=document.createElement('a');a.href=URL.createObjectURL(b);a.download='solvix-template-'+((tpl94().owner||{}).name||'owner').replace(/[^\p{L}\p{N}]+/gu,'-').slice(0,40)+'.json';document.body.appendChild(a);a.click();setTimeout(()=>{URL.revokeObjectURL(a.href);a.remove()},500)}
async function t94Import(file){let o;try{o=JSON.parse(await file.text())}catch(e){return alert('الملف ليس قالب Solvix صالحاً.')}if(!o||o.solvix_template!==1)return alert('الملف ليس قالب Solvix صالحاً.');
  const T=ctTypes94(),codes=Array.isArray(o.scope_codes)?o.scope_codes:null,ids=codes?T.filter(x=>codes.includes(x.code||x.ar)).map(x=>x.id):null,miss=codes?codes.filter(c=>!T.some(x=>(x.code||x.ar)===c)):[];
  const parts=[o.levels&&`المستويات (${(o.levels.levels||[]).length})`,codes&&`الأصول المشمولة (${ids.length} من ${codes.length} موجودة في دليلكم)`,o.afields&&`حقول الأصل الإضافية (${(o.afields.fields||[]).length})`,o.site&&'نموذج بيانات المباني',o.label&&'إعدادات الملصق',o.approval&&Cloud.on&&`مسار الاعتماد (${o.approval.stages.length} مراحل — بالأدوار فقط)`].filter(Boolean);
  if(!parts.length)return alert('القالب لا يحتوي بيانات.');
  if(!confirm(`تطبيق القالب على هذا المالك؟ سيُستبدل:\n• ${parts.join('\n• ')}${miss.length?`\n\n⚠️ ${miss.length} صنف في القالب غير موجود في دليلكم وسيُتجاهل.`:''}\n\nبيانات المالك والشعارات والمشاريع لا تتغير.`))return;
  const old={catalog:S.settings.catalog,afields:S.settings.afields,site:S.settings.site,label:S.settings.label,tpl:S.settings.tpl};
  if(o.levels)S.settings.catalog=o.levels;if(o.afields)S.settings.afields=o.afields;if(o.site)S.settings.site=o.site;if(o.label)S.settings.label=Object.assign({},S.settings.label||{},o.label);
  const t=Object.assign({},tpl94());if(codes)t.scope=ids.length?{types:ids}:undefined;if(o.notes&&!t.notes)t.notes=o.notes;for(const k of Object.keys(t))if(t[k]===undefined)delete t[k];S.settings.tpl=t;
  await saveNow('settings');if(Cloud.on){Cloud.err=null;try{await Cloud.sync()}catch(e){Cloud.err=Cloud.err||e}if(Cloud.err){Object.assign(S.settings,old);const m=(Cloud.err.message||String(Cloud.err));return alert('لم يُطبَّق القالب: '+(/unknown setting|invalid/.test(m)?'قاعدة البيانات تحتاج ترقية: شغّل solvix_setup.sql المحدَّث (الترحيل 072).':m))}}
  let ap='';if(o.approval&&Cloud.on){try{Cloud.chk(await (await Cloud.sb()).rpc('nv_approval_path_save',{p_name:o.approval.name||'مسار الاعتماد',p_stages:o.approval.stages,p_requirements:o.approval.requirements||{},p_migrate:false,p_reason:''}));await loadApprovals().catch(()=>{})}catch(e){ap=' — تعذّر حفظ مسار الاعتماد: '+(e.message||e)}}
  setAFlash('تم تطبيق القالب: '+parts.join('، ')+ap);vTpl94()}
window.vTpl94=vTpl94;window.t94Pack=t94Pack;
/* the projects page points to the agreement while it is not complete */
/* NV97: the agreement belongs to the projects page — two tabs «المشاريع» / «اتفاق المشروع مع المالك» on both pages, no sidebar item of its own */
function t97Tabs(active){if(!can('view'))return '';let n=0,ag=false;try{const t=tpl94();n=T94S.filter(([k])=>t.ok&&t.ok[k]).length;ag=!!t.agreed_at}catch(e){}
  return `<ul class="nav nav-tabs mb-3" id="t97Tabs"><li class="nav-item"><a class="nav-link ${active==='projects'?'active':''}" href="#admin/projects" data-t97="projects"><i class="bi bi-kanban me-1"></i>المشاريع</a></li>
   <li class="nav-item"><a class="nav-link ${active==='template'?'active':''}" href="#admin/template" data-t97="template"><i class="bi bi-file-earmark-check me-1"></i>اتفاق المشروع مع المالك <span class="badge ${n===T94S.length?'text-bg-success':'text-bg-secondary'}" data-kpi="t97" data-val="${n},${T94S.length}">${ag?'معتمد':n+' / '+T94S.length}</span></a></li></ul>`}
{const _p=vProjects74;vProjects74=async function(){const r=await _p.apply(this,arguments);try{const b=$('#p74Box');if(b&&!$('#t97Tabs'))b.insertAdjacentHTML('beforebegin',t97Tabs('projects'))}catch(e){}return r}}
</script>
