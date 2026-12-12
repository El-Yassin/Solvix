<style id="nv-nv99-css">
#v99 .v99-bar{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-bottom:12px}
#v99 .v99-bar select,#v99 .v99-bar input{max-width:260px}
#v99 .v99-k{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:10px;margin-bottom:12px}
#v99 .v99-k button{border:1px solid #e2e8f0;border-radius:12px;background:#fff;padding:10px 12px;text-align:start}
#v99 .v99-k button.on{border-color:#2563eb;box-shadow:0 0 0 2px #bfdbfe}
#v99 .v99-k b{display:block;font-size:22px}#v99 .v99-k span{color:#64748b;font-size:13px}
#v99 .v99-scope{background:#f1f5f9;border-radius:10px;padding:8px 12px;margin-bottom:12px;font-size:13px}
#v99 .v99-tw{overflow:auto;max-height:68vh;border:1px solid #e2e8f0;border-radius:10px}
#v99 table{margin:0}#v99 th{position:sticky;top:0;background:#f8fafc;z-index:1;white-space:nowrap}
#v99 td{vertical-align:top;font-size:13px}
.v99-chip{display:inline-block;border-radius:999px;padding:1px 8px;margin:1px;font-size:12px;background:#e0e7ff;color:#3730a3}
.v99-chip.all{background:#dcfce7;color:#166534}.v99-chip.w{background:#fef3c7;color:#92400e}.v99-chip.r{background:#fee2e2;color:#991b1b}
.v99-as{white-space:nowrap}.v99-as b{font-weight:700}
#v99dlg .v99-arow{border:1px solid #e2e8f0;border-radius:10px;padding:8px;margin-bottom:8px}
#v99dlg .v99-cats{display:flex;flex-wrap:wrap;gap:4px 12px;margin-top:6px}
#v99dlg .v99-cats label{font-size:13px}
#v99dlg .v99-err td{color:#991b1b}
.f99-card .f99-b{display:block;border:1px solid #e2e8f0;border-radius:12px;padding:10px 12px;margin-top:8px;text-decoration:none;color:inherit}
.f99-card .f99-b small{display:block;color:#64748b}
#cat99{font-size:12px;margin-top:6px;color:#3730a3}#cat99.w{color:#92400e}
</style>
<script id="nv-nv99">
/* NV99 «خطة الحصر وفرق المباني» (#admin/survey; migration 074): per project, every building gets a wave, dates,
   a team leader, a supervisor, an approver (sign-in accounts) and its assessors (field employees), each with the level-1
   categories he records (none = every category). Scope = the categories of the project agreement (NV98 «الأصول المشمولة»
   text matched to category names), else the owner template (NV94 inScope94), else every category.
   Excel template / upload (one row per assessor × building, all or nothing), team handover, warn | block mode.
   Field app: home card «خطتي», planned buildings in «مبانيّ», the asset form lists the assessor's categories first and
   warns (block mode: only his categories; the server refuses the others too). */
PAGE_META.survey=['bi-people-fill','لكل مبنى: المقيّمون وفئاتهم، قائد الفريق، المشرف، المعتمِد والتواريخ — يدوياً أو من Excel'];
const V99={proj:null,data:null,ppl:null,q:'',wave:'',f:'all',sel:new Set(),seq:0,err:''};
const n99=s=>String(s==null?'':s).toLowerCase().replace(/[ً-ْـ]/g,'').replace(/[أإآ]/g,'ا').replace(/ة/g,'ه').replace(/ى/g,'ي').replace(/\s+/g,' ').trim();
async function rpc99(fn,args){const r=await (await Cloud.sb()).rpc(fn,args||{});if(r.error)throw r.error;return r.data}
function err99(e){const m=String((e&&e.message)||e||'');
  if(/nv_survey|schema cache|Could not find/.test(m))return 'شغّل solvix_setup.sql المحدَّث (الترحيل 074) في قاعدة المشروع.';
  if(/category given twice: (\S+)/.test(m))return 'الفئة «'+((get('categories',m.match(/twice: (\S+)/)[1])||{}).ar||'')+'» أُسندت لمقيّمَين في نفس المبنى — '+m.replace(/:.*$/,'');
  if(/not allowed|42501/.test(m))return 'ليست لديك صلاحية التعديل.';if(/reason required/.test(m))return 'اكتب السبب.';
  if(/check/.test(m))return 'تاريخ الانتهاء قبل البدء في أحد المباني.';return m}
/* ---------- scope ---------- */
function scope99(pid){const all=S.categories.slice().sort((a,b)=>a.ar.localeCompare(b.ar,'ar'));
  const tpl=all.filter(k=>S.types.some(t=>t.cat===k.id&&inScope94(t)));
  const p=pid&&pid!=='none'&&P74.get(pid),inc=p&&p.agreement&&p.agreement.scope&&String(p.agreement.scope.incl||'');
  if(inc){const lines=inc.split(/[\n،,؛;]+/).map(n99).filter(x=>x.length>1);const m=all.filter(k=>lines.some(l=>n99(k.ar).includes(l)||l.includes(n99(k.ar))||(k.en&&n99(k.en)===l)));
    if(m.length)return {cats:m,src:'اتفاق المشروع («الأصول المشمولة»)'}}
  if(tpl.length&&tpl.length<all.length)return {cats:tpl,src:'نطاق اتفاق المالك العام'};
  return {cats:all,src:'كل الفئات (لم يُحدَّد نطاق في الاتفاق)'}}
const cat99=id=>(get('categories',id)||{}).ar||id;
/* ---------- people ---------- */
function acc99(){const P=V99.ppl||{staff:[],emps:[]},m=new Map();
  for(const s of P.staff)m.set(s.id,{id:s.id,name:s.name||s.email,sub:ROLE_L[s.role]||s.role,email:s.email});
  for(const e of P.emps)if(e.user_id&&!m.has(e.user_id))m.set(e.user_id,{id:e.user_id,name:e.name,sub:'ميداني '+e.number,email:e.email,num:e.number});
  return [...m.values()].sort((a,b)=>a.name.localeCompare(b.name,'ar'))}
const accName99=id=>{if(!id)return '';const a=acc99().find(x=>x.id===id);return a?a.name:'—'};
const emps99=()=>(V99.ppl&&V99.ppl.emps||[]).slice().sort((a,b)=>a.name.localeCompare(b.name,'ar'));
const empName99=id=>{const e=emps99().find(x=>x.id===id)||get('employees',id);return e?e.name:id};
function findAcc99(v){const q=n99(v);if(!q)return {id:null};const L=acc99();
  const h=L.filter(a=>n99(a.email)===q||n99(a.num)===q);if(h.length===1)return {id:h[0].id};
  const n=L.filter(a=>n99(a.name)===q);if(n.length===1)return {id:n[0].id};return {err:n.length>1?'اسم يطابق أكثر من حساب: '+v:'لا يوجد حساب: '+v}}
function findEmp99(v){const q=n99(v);const L=emps99();const h=L.filter(e=>n99(e.number)===q||n99(e.email)===q);if(h.length===1)return {id:h[0].id};
  const n=L.filter(e=>n99(e.name)===q);if(n.length===1)return {id:n[0].id};return {err:n.length>1?'اسم يطابق أكثر من مقيّم: '+v:'لا يوجد مقيّم (مشرف ميدان) بهذا الرقم / البريد / الاسم: '+v}}
/* ---------- data ---------- */
function sch99(){const p=V99.proj;return S.schools.filter(s=>s.status!=='inactive'&&(p==='none'?P74.inP(s,'none'):P74.all().length?P74.inP(s,p):true))}
const pkey99=()=>V99.proj==='none'?'':(V99.proj||'');
function rows99(){return (V99.data&&V99.data.rows)||[]}
function state99(s){if(s.completed_at)return ['منتهٍ','all'];const n=S.collections.filter(c=>c.school_id===s.id&&c.submitted_at).length;return n?['جارٍ · '+n,'']:['لم يبدأ','w']}
function issues99(r,all){const out=[],sc=scope99(V99.proj).cats.map(k=>k.id);const A=r.assess||[];
  if(!A.length)out.push(['r','بلا مقيّم']);
  const used=A.flatMap(a=>a.cats||[]);const out1=used.filter(c=>!sc.includes(c));if(out1.length)out.push(['r','فئة خارج النطاق: '+out1.map(cat99).join('، ')]);
  if(A.length&&A.every(a=>(a.cats||[]).length)){const un=sc.filter(c=>!used.includes(c));if(un.length)out.push(['w',un.length+' فئة بلا مقيّم','فئات بلا مقيّم: '+un.map(cat99).join('، ')])}
  if(!r.approver_id)out.push(['w','بلا معتمِد']);
  if(r.start_on&&r.end_on)for(const a of A){const o=all.find(x=>x!==r&&x.start_on&&x.end_on&&x.start_on<=r.end_on&&r.start_on<=x.end_on&&(x.assess||[]).some(b=>b.emp===a.emp));
    if(o){out.push(['w',empName99(a.emp)+' في مبنى آخر بنفس الفترة: '+((get('schools',o.school_id)||{}).name||'')]);break}}
  return out}
async function load99(){const seq=++V99.seq;V99.err='';
  try{const [d,p]=await Promise.all([rpc99('nv_survey_list',{p_project:pkey99()||null}),V99.ppl?Promise.resolve(V99.ppl):rpc99('nv_survey_people')]);if(seq!==V99.seq)return;V99.data=d;V99.ppl=p}
  catch(e){if(seq===V99.seq){V99.err=err99(e);V99.data=null}}draw99()}
/* ---------- page ---------- */
async function vSurvey99(){
  const P=P74.all();if(V99.proj==null||(V99.proj!=='none'&&V99.proj&&!P74.get(V99.proj)))V99.proj=P74.cur()||(P[0]&&P[0].id)||'none';
  adminShell('survey','خطة الحصر وفرق المباني',`<div id="v99"><div class="card"><div class="card-body" id="v99B">${skel(260)}</div></div></div>`);
  if(!Cloud.on){$('#v99B').innerHTML=emptyBox('bi-cloud-slash','خطة الحصر تحتاج الاتصال السحابي','تُحفظ الخطة في قاعدة المشروع ليراها المقيّمون على جوالاتهم.','');return}
  V99.sel.clear();await load99()}
function draw99(){const box=$('#v99B');if(!box)return;
  const P=P74.all(),can=!!(V99.data&&V99.data.can),R=rows99(),B=sch99(),bmap=new Map(R.map(r=>[r.school_id,r])),sc=scope99(V99.proj);
  const projSel=`<select class="form-select form-select-sm" id="v99P">${P.map(p=>`<option value="${esc(p.id)}" ${V99.proj===p.id?'selected':''}>${esc(p.code+' — '+p.name)}</option>`).join('')}<option value="none" ${V99.proj==='none'?'selected':''}>مبانٍ بلا مشروع</option></select>`;
  if(V99.err){box.innerHTML=`<div class="v99-bar">${projSel}</div><div class="alert alert-warning">${esc(V99.err)}</div>`;$('#v99P').onchange=e=>{V99.proj=e.target.value;load99()};return}
  const iss=new Map(R.map(r=>[r.school_id,issues99(r,R)]));const waves=[...new Set(R.map(r=>r.wave).filter(Boolean))].sort();
  const emps=new Set(R.flatMap(r=>(r.assess||[]).map(a=>a.emp)));
  const K=[['all','مباني المشروع',B.length],['in','ضمن الخطة',R.filter(r=>B.some(s=>s.id===r.school_id)).length],['out','خارج الخطة',B.filter(s=>!bmap.has(s.id)).length],
    ['iss','تحتاج مراجعة',R.filter(r=>(iss.get(r.school_id)||[]).length).length],['emp','مقيّمون',emps.size],['done','منتهية',R.filter(r=>(get('schools',r.school_id)||{}).completed_at).length]];
  const q=n99(V99.q);
  let list=V99.f==='out'?B.filter(s=>!bmap.has(s.id)).map(s=>({school_id:s.id,_out:1})):R.filter(r=>V99.f!=='iss'||(iss.get(r.school_id)||[]).length).filter(r=>V99.f!=='done'||(get('schools',r.school_id)||{}).completed_at);
  if(V99.wave)list=list.filter(r=>r.wave===V99.wave);
  if(q)list=list.filter(r=>{const s=get('schools',r.school_id)||{};return n99([s.ident,s.moe,s.name,s.city,r.wave,accName99(r.leader_id),accName99(r.supervisor_id),accName99(r.approver_id),...(r.assess||[]).map(a=>empName99(a.emp))].join(' ')).includes(q)});
  const mode=V99.data.mode;
  box.innerHTML=`<div class="v99-bar">${projSel}<input class="form-control form-control-sm" id="v99Q" placeholder="بحث: مبنى، مقيّم، قائد فريق…" value="${esc(V99.q)}">
   <select class="form-select form-select-sm" id="v99W" style="max-width:150px"><option value="">كل الموجات</option>${waves.map(w=>`<option ${V99.wave===w?'selected':''}>${esc(w)}</option>`).join('')}</select>
   ${can?`<button class="btn btn-sm btn-primary" id="v99Add">➕ إضافة مبانٍ للخطة</button><button class="btn btn-sm btn-outline-primary" id="v99Tpl">⬇️ قالب Excel</button><button class="btn btn-sm btn-outline-primary" id="v99Imp">⬆️ رفع خطة Excel</button><input type="file" id="v99File" accept=".xlsx,.xls,.csv" hidden>`:''}
   <button class="btn btn-sm btn-outline-secondary" id="v99Exp">⬇️ تصدير الخطة</button><button class="btn btn-sm btn-outline-secondary" id="v99Prn">🖨️ خطة كل فريق</button>
   ${can?`<button class="btn btn-sm btn-outline-secondary" id="v99Mv">🔁 نقل عمل مقيّم</button>`:''}<button class="btn btn-sm btn-outline-secondary" id="v99Log">🕘 السجل</button></div>
   <div class="v99-scope"><b>نطاق الأصول:</b> ${sc.cats.map(k=>`<span class="v99-chip">${esc(k.ar)}</span>`).join('')} <small class="text-muted">— المصدر: ${esc(sc.src)}</small>
    <div class="mt-1"><b>عند تسجيل فئة خارج فئات المقيّم:</b> ${V99.data.can_cfg?`<label class="ms-2"><input type="radio" name="v99m" value="warn" ${mode==='warn'?'checked':''}> تنبيه فقط</label><label class="ms-3"><input type="radio" name="v99m" value="block" ${mode==='block'?'checked':''}> منع</label>`:`<span class="v99-chip ${mode==='block'?'r':'w'}">${mode==='block'?'منع':'تنبيه فقط'}</span>`}</div></div>
   <div class="v99-k" data-kpi="v99" data-val="${K.map(k=>k[2]).join(',')}">${K.map(([k,l,n])=>`<button type="button" data-v99f="${k}" class="${V99.f===k||(k==='all'&&V99.f==='all')?'on':''}"><b>${n}</b><span>${l}</span></button>`).join('')}</div>
   ${can&&V99.sel.size?`<div class="alert alert-info py-2 d-flex gap-2 flex-wrap align-items-center"><b>${V99.sel.size} مبنى محدد</b><button class="btn btn-sm btn-primary" id="v99Bulk">✏️ تعديل المحدد</button>${V99.f==='out'?'':`<button class="btn btn-sm btn-outline-danger" id="v99Del">إزالة من الخطة</button>`}<button class="btn btn-sm btn-link" id="v99Clr">إلغاء التحديد</button></div>`:''}
   <div class="v99-tw"><table class="table table-sm table-hover" id="v99T"><thead><tr>${can?`<th><input type="checkbox" id="v99All"></th>`:''}<th>المبنى</th>${V99.f==='out'?'<th>المدينة</th><th>الحالة</th>':'<th>الموجة</th><th>الفترة</th><th>المقيّمون وفئاتهم</th><th>قائد الفريق</th><th>المشرف</th><th>المعتمِد</th><th>الحالة</th><th>ملاحظات</th>'}${can?'<th></th>':''}</tr></thead><tbody>
   ${list.slice(0,600).map(r=>{const s=get('schools',r.school_id)||{name:r.school_id},st=state99(s),I=iss.get(r.school_id)||[];
     const ck=can?`<td><input type="checkbox" data-v99s="${esc(r.school_id)}" ${V99.sel.has(r.school_id)?'checked':''}></td>`:'';
     const bl=`<td><b>${esc(s.name)}</b><br><small class="text-muted">${esc(s.ident||'')}${s.moe?' · '+esc(s.moe):''}</small></td>`;
     if(r._out)return `<tr data-v99row="${esc(r.school_id)}" data-out="1">${ck}${bl}<td>${esc(s.city||'')}</td><td><span class="v99-chip ${st[1]}">${esc(st[0])}</span></td>${can?`<td><button class="btn btn-sm btn-outline-primary" data-v99e="${esc(r.school_id)}">➕</button></td>`:''}</tr>`;
     return `<tr data-v99row="${esc(r.school_id)}" data-iss="${I.length}">${ck}${bl}<td>${esc(r.wave||'—')}</td><td class="text-nowrap">${esc(r.start_on||'—')}<br>${esc(r.end_on||'')}</td>
      <td>${(r.assess||[]).map(a=>`<div class="v99-as"><b>${esc(empName99(a.emp))}</b>: ${(a.cats||[]).length?a.cats.map(c=>`<span class="v99-chip">${esc(cat99(c))}</span>`).join(''):'<span class="v99-chip all">كل الفئات</span>'}</div>`).join('')||'—'}</td>
      <td>${esc(accName99(r.leader_id)||'—')}</td><td>${esc(accName99(r.supervisor_id)||'—')}</td><td>${esc(accName99(r.approver_id)||'—')}</td><td><span class="v99-chip ${st[1]}">${esc(st[0])}</span></td>
      <td>${I.map(([k,t,l])=>`<span class="v99-chip ${k}" title="${esc(l||t)}">${esc(t)}</span>`).join('')}</td>${can?`<td><button class="btn btn-sm btn-outline-primary" data-v99e="${esc(r.school_id)}">✏️</button></td>`:''}</tr>`}).join('')||`<tr><td colspan="12"><div class="text-center text-muted p-3">${V99.f==='out'?'كل مباني المشروع ضمن الخطة.':'لا توجد مبانٍ في الخطة بعد — أضفها أو ارفع ملف Excel.'}</div></td></tr>`}
   </tbody></table></div>${list.length>600?`<small class="text-muted">يظهر أول 600 من ${list.length} — استخدم البحث أو الموجة.</small>`:''}`;
  const rd=()=>draw99();
  $('#v99P').onchange=e=>{V99.proj=e.target.value;V99.sel.clear();load99()};
  $('#v99Q').oninput=e=>{V99.q=e.target.value;clearTimeout(V99.t);V99.t=setTimeout(()=>{rd();const i=$('#v99Q');if(i){i.focus();i.setSelectionRange(i.value.length,i.value.length)}},250)};
  $('#v99W').onchange=e=>{V99.wave=e.target.value;rd()};
  $$('[data-v99f]').forEach(b=>b.onclick=()=>{V99.f=b.dataset.v99f==='in'||b.dataset.v99f==='emp'?'all':b.dataset.v99f;V99.sel.clear();rd()});
  $$('[name=v99m]').forEach(r=>r.onchange=async()=>{try{await rpc99('nv_survey_mode',{p_mode:r.value});V99.data.mode=r.value;toast(r.value==='block'?'وضع المنع: لا يُقبل أصل من فئة غير مسندة للمقيّم.':'وضع التنبيه: يُنبَّه المقيّم ويُسمح له.')}catch(e){toast(err99(e),5000);rd()}});
  $$('[data-v99s]').forEach(c=>c.onchange=()=>{c.checked?V99.sel.add(c.dataset.v99s):V99.sel.delete(c.dataset.v99s);rd()});
  if($('#v99All'))$('#v99All').onchange=e=>{list.slice(0,600).forEach(r=>e.target.checked?V99.sel.add(r.school_id):V99.sel.delete(r.school_id));rd()};
  if($('#v99Clr'))$('#v99Clr').onclick=()=>{V99.sel.clear();rd()};
  $$('[data-v99e]').forEach(b=>b.onclick=()=>edit99([b.dataset.v99e]));
  if($('#v99Bulk'))$('#v99Bulk').onclick=()=>edit99([...V99.sel]);
  if($('#v99Add'))$('#v99Add').onclick=()=>{V99.f='out';V99.sel.clear();rd();toast('حدّد المباني ثم «تعديل المحدد» لإسناد الفريق لها معاً.',4000)};
  if($('#v99Del'))$('#v99Del').onclick=async()=>{if(!confirm(`إزالة ${V99.sel.size} مبنى من الخطة؟ (لا يُحذف أي أصل)`))return;try{await rpc99('nv_survey_delete',{p_project:pkey99()||null,p_schools:[...V99.sel]});V99.sel.clear();toast('أُزيلت من الخطة.');load99()}catch(e){toast(err99(e),5000)}};
  if($('#v99Tpl'))$('#v99Tpl').onclick=()=>tpl99();
  if($('#v99Imp'))$('#v99Imp').onclick=()=>$('#v99File').click();
  if($('#v99File'))$('#v99File').onchange=e=>{const f=e.target.files[0];e.target.value='';if(f)import99(f)};
  $('#v99Exp').onclick=()=>exp99();$('#v99Prn').onclick=()=>print99();
  if($('#v99Mv'))$('#v99Mv').onclick=()=>move99();$('#v99Log').onclick=()=>log99()}
/* ---------- dialogs ---------- */
function dlg99(title,body,foot){let d=$('#v99dlg');if(d)d.remove();d=document.createElement('dialog');d.id='v99dlg';d.className='p-0 border-0 rounded-3 shadow';d.style.cssText='width:min(860px,96vw);max-height:92vh';
  d.innerHTML=`<div class="p-3 border-bottom d-flex justify-content-between align-items-center"><b>${title}</b><button type="button" class="btn-close" data-close></button></div><div class="p-3" style="overflow:auto;max-height:72vh">${body}</div><div class="p-3 border-top d-flex gap-2 justify-content-end">${foot}<button type="button" class="btn btn-light" data-close>إغلاق</button></div>`;
  document.body.appendChild(d);d.querySelectorAll('[data-close]').forEach(b=>b.onclick=()=>d.close());d.addEventListener('close',()=>d.remove());d.showModal();return d}
function accOpts99(v,role){return `<option value="">—</option>${acc99().map(a=>`<option value="${esc(a.id)}" ${v===a.id?'selected':''}>${esc(a.name)} · ${esc(a.sub)}</option>`).join('')}`}
function arow99(a,sc){const cats=a.cats||[];return `<div class="v99-arow" data-arow><div class="d-flex gap-2 align-items-center"><select class="form-select form-select-sm" data-aemp><option value="">اختر المقيّم…</option>${emps99().map(e=>`<option value="${esc(e.id)}" ${a.emp===e.id?'selected':''}>${esc(e.name)} · ${esc(e.number)}</option>`).join('')}</select><button type="button" class="btn btn-sm btn-outline-danger" data-arm>✕</button></div>
  <div class="v99-cats"><label><input type="checkbox" data-aall ${cats.length?'':'checked'}> كل الفئات</label>${sc.map(k=>`<label><input type="checkbox" data-acat="${esc(k.id)}" ${cats.includes(k.id)?'checked':''}> ${esc(k.ar)}</label>`).join('')}</div></div>`}
function edit99(ids){if(!ids.length)return;const R=rows99(),one=ids.length===1,r=one?(R.find(x=>x.school_id===ids[0])||{school_id:ids[0],assess:[]}):{assess:[]},sc=scope99(V99.proj).cats;
  const names=ids.slice(0,6).map(id=>(get('schools',id)||{}).name||id).join('، ')+(ids.length>6?` و${ids.length-6} أخرى`:'');
  const d=dlg99(one?'فريق المبنى: '+esc(names):`تعديل ${ids.length} مبنى`,`${one?'':`<div class="alert alert-info py-2">${esc(names)}<br><small>الحقول الفارغة تبقى كما هي في كل مبنى. المقيّمون يُستبدلون فقط إذا فعّلت «استبدال المقيّمين».</small></div>`}
   <div class="row g-2"><div class="col-md-4"><label class="form-label">الموجة / المجموعة</label><input class="form-control" id="e99w" value="${esc(r.wave||'')}" maxlength="60" placeholder="مثل: الموجة 1"></div>
    <div class="col-md-4"><label class="form-label">تاريخ البدء</label><input type="date" class="form-control" id="e99s" value="${esc(r.start_on||'')}"></div><div class="col-md-4"><label class="form-label">تاريخ الانتهاء</label><input type="date" class="form-control" id="e99e" value="${esc(r.end_on||'')}"></div>
    <div class="col-md-4"><label class="form-label">قائد الفريق (TL)</label><select class="form-select" id="e99l">${accOpts99(r.leader_id)}</select></div>
    <div class="col-md-4"><label class="form-label">المشرف</label><select class="form-select" id="e99v">${accOpts99(r.supervisor_id)}</select></div>
    <div class="col-md-4"><label class="form-label">المعتمِد</label><select class="form-select" id="e99a">${accOpts99(r.approver_id)}</select></div>
    <div class="col-12"><label class="form-label">ملاحظة</label><input class="form-control" id="e99n" value="${esc(r.note||'')}" maxlength="1000"></div></div>
   <hr><div class="d-flex justify-content-between align-items-center mb-2"><b>المقيّمون وفئاتهم</b>${one?'':'<label><input type="checkbox" id="e99rep"> استبدال المقيّمين في كل المباني المحددة</label>'}</div>
   <div id="e99A">${(r.assess.length?r.assess:[{emp:'',cats:[]}]).map(a=>arow99(a,sc)).join('')}</div><button type="button" class="btn btn-sm btn-outline-primary" id="e99Add">➕ مقيّم آخر</button>
   <div class="small text-muted mt-2">لكل مقيّم فئاته من المستوى الأول؛ «كل الفئات» = يسجّل أي أصل. لا تُعطَ الفئة لمقيّمَين في نفس المبنى.</div><div id="e99M" class="text-danger mt-2"></div>`,`<button class="btn btn-primary" id="e99Save">حفظ</button>`);
  const bindA=()=>{d.querySelectorAll('[data-arm]').forEach(b=>b.onclick=()=>{b.closest('[data-arow]').remove()});d.querySelectorAll('[data-arow]').forEach(w=>{const all=w.querySelector('[data-aall]');all.onchange=()=>{if(all.checked)w.querySelectorAll('[data-acat]').forEach(c=>c.checked=false)};w.querySelectorAll('[data-acat]').forEach(c=>c.onchange=()=>{all.checked=![...w.querySelectorAll('[data-acat]')].some(x=>x.checked)})})};
  bindA();$('#e99Add').onclick=()=>{$('#e99A').insertAdjacentHTML('beforeend',arow99({emp:'',cats:[]},sc));bindA()};
  $('#e99Save').onclick=async()=>{const A=[...d.querySelectorAll('[data-arow]')].map(w=>({emp:w.querySelector('[data-aemp]').value,cats:[...w.querySelectorAll('[data-acat]:checked')].map(c=>c.dataset.acat)})).filter(a=>a.emp);
    const dup=A.find((a,i)=>A.findIndex(b=>b.emp===a.emp)!==i);if(dup)return $('#e99M').textContent='المقيّم مكرر: '+empName99(dup.emp);
    const g=id=>d.querySelector(id).value,rep=one||($('#e99rep')&&$('#e99rep').checked);
    const out=ids.map(id=>{const o=R.find(x=>x.school_id===id)||{assess:[]};const v=(k,x)=>one?x:(x||o[k]||null);
      return {school_id:id,wave:one?g('#e99w'):(g('#e99w')||o.wave||''),start_on:v('start_on',g('#e99s')||null),end_on:v('end_on',g('#e99e')||null),leader_id:v('leader_id',g('#e99l')||null),
        supervisor_id:v('supervisor_id',g('#e99v')||null),approver_id:v('approver_id',g('#e99a')||null),note:one?g('#e99n'):(g('#e99n')||o.note||''),assess:rep?A:(o.assess||[])}});
    const iss=out.flatMap(x=>issues99(x,rows99().filter(y=>!ids.includes(y.school_id)).concat(out)).filter(i=>i[0]==='r'&&!/بلا مقيّم/.test(i[1])));
    if(iss.length)return $('#e99M').textContent=iss[0][1];
    try{$('#e99Save').disabled=true;await rpc99('nv_survey_save',{p_project:pkey99()||null,p_rows:out,p_replace:false});d.close();toast('حُفظت الخطة.');V99.sel.clear();if(V99.f==='out')V99.f='all';load99()}
    catch(e){$('#e99Save').disabled=false;$('#e99M').textContent=err99(e)}}}
function move99(){const R=rows99(),inPlan=[...new Set(R.flatMap(r=>(r.assess||[]).map(a=>a.emp)))];if(!inPlan.length)return toast('لا يوجد مقيّمون في الخطة.');
  const d=dlg99('نقل عمل مقيّم إلى آخر',`<div class="row g-2"><div class="col-md-6"><label class="form-label">من المقيّم</label><select class="form-select" id="m99f">${inPlan.map(id=>`<option value="${esc(id)}">${esc(empName99(id))} (${R.filter(r=>(r.assess||[]).some(a=>a.emp===id)).length} مبنى)</option>`).join('')}</select></div>
   <div class="col-md-6"><label class="form-label">إلى المقيّم</label><select class="form-select" id="m99t">${emps99().map(e=>`<option value="${esc(e.id)}">${esc(e.name)} · ${esc(e.number)}</option>`).join('')}</select></div>
   <div class="col-12"><label class="form-label">السبب</label><input class="form-control" id="m99r" placeholder="إجازة، غياب، إعادة توزيع…"></div>
   ${V99.sel.size?`<div class="col-12"><label><input type="checkbox" id="m99s" checked> المباني المحددة فقط (${V99.sel.size})</label></div>`:''}</div>
   <small class="text-muted">تنتقل فئاته كما هي؛ إن كان للمقيّم الجديد فئات في نفس المبنى تُدمج.</small><div id="m99M" class="text-danger mt-2"></div>`,`<button class="btn btn-primary" id="m99Go">نقل</button>`);
  $('#m99Go').onclick=async()=>{try{const only=$('#m99s')&&$('#m99s').checked;const x=await rpc99('nv_survey_reassign',{p_project:pkey99()||null,p_from:$('#m99f').value,p_to:$('#m99t').value,p_schools:only?[...V99.sel]:null,p_reason:$('#m99r').value});
    d.close();toast(`نُقل عمل ${x.moved} مبنى.`);load99()}catch(e){$('#m99M').textContent=/invalid assessor/.test(e.message)?'اختر مقيّماً مختلفاً.':err99(e)}}}
async function log99(){let L=[];try{L=await rpc99('nv_survey_log',{p_project:pkey99()||null,p_limit:200})}catch(e){return toast(err99(e),5000)}
  const A={save:'حفظ',replace:'رفع خطة كاملة',delete:'إزالة مبانٍ',reassign:'نقل عمل مقيّم',mode:'تغيير الوضع'};
  dlg99('سجل خطة الحصر',`<table class="table table-sm"><thead><tr><th>الوقت</th><th>بواسطة</th><th>الإجراء</th><th>التفاصيل</th></tr></thead><tbody>${L.map(x=>`<tr><td class="text-nowrap">${esc(fmtDT(x.at))}</td><td>${esc(x.actor||'—')}</td><td>${esc(A[x.action]||x.action)}</td><td><small>${esc(x.action==='reassign'?`${empName99(x.detail.from)} ← ${empName99(x.detail.to)} · ${x.detail.n} مبنى · ${x.detail.reason||''}`.replace('←','→'):x.action==='mode'?(x.detail.mode==='block'?'منع':'تنبيه'):x.detail.rows!=null?x.detail.rows+' مبنى':x.detail.n!=null?x.detail.n+' مبنى':'')}</small></td></tr>`).join('')||'<tr><td colspan="4">لا يوجد.</td></tr>'}</tbody></table>`,'')}
/* ---------- Excel ---------- */
const H99=['معرف المبنى','اسم المبنى','المقيّم (رقم وظيفي / بريد / اسم)','الفئات (؛ بينها — فارغ = كل الفئات)','قائد الفريق','المشرف','المعتمِد','تاريخ البدء','تاريخ الانتهاء','الموجة','ملاحظة'];
async function tpl99(){const R=rows99(),B=sch99(),sc=scope99(V99.proj).cats,rows=[H99];
  const acc=id=>{const a=acc99().find(x=>x.id===id);return a?(a.email||a.name):''};
  for(const s of B){const r=R.find(x=>x.school_id===s.id);const A=r&&r.assess&&r.assess.length?r.assess:[{emp:'',cats:[]}];
    for(const a of A){const e=emps99().find(x=>x.id===a.emp);rows.push([s.moe||s.ident,s.name,e?e.number:'',(a.cats||[]).map(cat99).join('؛ '),acc(r&&r.leader_id),acc(r&&r.supervisor_id),acc(r&&r.approver_id),(r&&r.start_on)||'',(r&&r.end_on)||'',(r&&r.wave)||'',(r&&r.note)||''])}}
  const help=[['الحقل','القيم المسموحة'],['الفئات',sc.map(k=>k.ar).join('؛ ')],['المقيّم','الرقم الوظيفي لمشرف الميدان (أو بريده أو اسمه الكامل)'],['قائد الفريق / المشرف / المعتمِد','بريد الحساب (أو اسمه الكامل) — يجب أن يكون له حساب في «المستخدمون»'],['التاريخ','YYYY-MM-DD مثل 2027-01-15'],
    ['فريق من أكثر من مقيّم','كرّر صف المبنى لكل مقيّم مع فئاته؛ القائد والمشرف والمعتمِد والتواريخ تكفي في صف واحد'],['الرفع','لا يُحفظ شيء إذا وُجد خطأ في أي صف — تظهر الأخطاء قبل الاعتماد']];
  const ppl=[['النوع','الاسم','الرقم / البريد']].concat(emps99().map(e=>['مقيّم (مشرف ميدان)',e.name,e.number]),acc99().map(a=>[a.sub,a.name,a.email||a.num||'']));
  try{await needXLSX()}catch(e){return toast(e.message)}const wb=XLSX.utils.book_new();
  for(const [n,a] of [['خطة الحصر',rows],['طريقة التعبئة',help],['الأشخاص',ppl]]){const ws=XLSX.utils.aoa_to_sheet(a);ws['!cols']=a[0].map((_,i)=>({wch:i===3||i===1?34:20}));ws['!views']=[{RTL:true}];XLSX.utils.book_append_sheet(wb,ws,n)}
  XLSX.writeFile(wb,'solvix-survey-plan.xlsx')}
function day99(v){if(v==null||v==='')return '';if(v instanceof Date&&!isNaN(v))return new Date(v.getTime()-v.getTimezoneOffset()*6e4).toISOString().slice(0,10);
  const s=String(v).trim().replace(/[٠-٩]/g,d=>'٠١٢٣٤٥٦٧٨٩'.indexOf(d));let m=s.match(/^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})/);if(m)return `${m[1]}-${m[2].padStart(2,'0')}-${m[3].padStart(2,'0')}`;
  m=s.match(/^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})/);if(m)return `${m[3]}-${m[2].padStart(2,'0')}-${m[1].padStart(2,'0')}`;if(/^\d{5}$/.test(s)){const d=new Date(Date.UTC(1899,11,30)+(+s)*864e5);return d.toISOString().slice(0,10)}return null}
function parse99(aoa){const errs=[],warn=[],by=new Map(),sc=scope99(V99.proj).cats,B=sch99();
  const hi=aoa.findIndex(r=>r.some(c=>/المقي|المبنى|Building/i.test(String(c))));if(hi<0)return {errs:[[0,'لم أجد صف العناوين — استخدم القالب.']],out:[]};
  const H=aoa[hi].map(c=>n99(c)),col=k=>H.findIndex(h=>h.startsWith(n99(k)));
  const C={b:H.findIndex(h=>h.includes(n99('معرف المبنى'))),n:col('اسم المبنى'),e:col('المقيم'),c:col('الفئات'),l:col('قائد الفريق'),v:col('المشرف'),a:col('المعتمد'),s:col('تاريخ البدء'),d:col('تاريخ الانتهاء'),w:col('الموجه'),t:col('ملاحظه')};
  if(C.b<0&&C.n<0)return {errs:[[hi+1,'لا يوجد عمود المبنى.']],out:[]};
  const bi=new Map();for(const s of S.schools){for(const k of [s.ident,s.moe])if(k)bi.set(n99(k),s)}
  aoa.slice(hi+1).forEach((r,ix)=>{const ln=hi+2+ix,g=k=>C[k]<0?'':String(r[C[k]]==null?'':r[C[k]]).trim();if(!r.some(x=>String(x==null?'':x).trim()))return;
    let s=g('b')&&bi.get(n99(g('b')));if(!s&&g('n')){const m=S.schools.filter(x=>n99(x.name)===n99(g('n')));if(m.length===1)s=m[0]}
    if(!s)return errs.push([ln,'مبنى غير موجود: '+(g('b')||g('n'))]);
    if(!B.some(x=>x.id===s.id))return errs.push([ln,`المبنى «${s.name}» ليس ضمن هذا المشروع`]);
    let o=by.get(s.id);if(!o){o={school_id:s.id,wave:'',start_on:null,end_on:null,leader_id:null,supervisor_id:null,approver_id:null,note:'',assess:[],_ln:ln};by.set(s.id,o)}
    const setF=(k,v,lab)=>{if(v==null||v==='')return;if(o[k]&&o[k]!==v)errs.push([ln,`${lab} يختلف عن صف سابق لنفس المبنى`]);else o[k]=v};
    setF('wave',g('w'),'الموجة');setF('note',g('t'),'الملاحظة');
    for(const [k,f] of [['start_on','s'],['end_on','d']]){const raw=C[f]<0?'':r[C[f]];const v=day99(raw);if(v===null)errs.push([ln,'تاريخ غير مفهوم: '+raw]);else setF(k,v||null,k==='start_on'?'تاريخ البدء':'تاريخ الانتهاء')}
    for(const [k,f,lab] of [['leader_id','l','قائد الفريق'],['supervisor_id','v','المشرف'],['approver_id','a','المعتمِد']]){if(!g(f))continue;const x=findAcc99(g(f));if(x.err)errs.push([ln,lab+': '+x.err]);else setF(k,x.id,lab)}
    if(g('e')){const x=findEmp99(g('e'));if(x.err)return errs.push([ln,x.err]);if(o.assess.some(a=>a.emp===x.id))return errs.push([ln,'المقيّم مكرر في نفس المبنى']);
      const cats=[];for(const t of g('c').split(/[؛;،,\n]+/).map(x=>x.trim()).filter(Boolean)){if(/^(الكل|كل الفئات|all)$/i.test(t))continue;
        const k=S.categories.find(c=>n99(c.ar)===n99(t)||(c.en&&n99(c.en)===n99(t)));if(!k){errs.push([ln,'فئة غير معروفة: '+t]);continue}
        if(!sc.some(z=>z.id===k.id)){errs.push([ln,`الفئة «${k.ar}» خارج نطاق المشروع`]);continue}cats.push(k.id)}
      o.assess.push({emp:x.id,cats})}});
  const out=[...by.values()];
  for(const o of out){const used=o.assess.flatMap(a=>a.cats);const d=used.find((c,i)=>used.indexOf(c)!==i);if(d)errs.push([o._ln,`الفئة «${cat99(d)}» لمقيّمَين في «${(get('schools',o.school_id)||{}).name}»`]);
    if(o.start_on&&o.end_on&&o.end_on<o.start_on)errs.push([o._ln,'تاريخ الانتهاء قبل البدء']);
    for(const i of issues99(o,out))if(i[0]==='w')warn.push([o._ln,(get('schools',o.school_id)||{}).name+': '+(i[2]||i[1])]);else if(/بلا مقيّم/.test(i[1]))warn.push([o._ln,(get('schools',o.school_id)||{}).name+': بلا مقيّم']);
    delete o._ln}
  return {errs,warn,out}}
async function import99(f){let aoa;try{await needXLSX();const wb=XLSX.read(await f.arrayBuffer(),{type:'array',cellDates:true});aoa=XLSX.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]],{header:1,raw:true,defval:''})}catch(e){return toast('تعذّرت قراءة الملف: '+e.message,5000)}
  const P=parse99(aoa),R=rows99(),inPlan=new Set(R.map(r=>r.school_id)),nw=P.out.filter(o=>!inPlan.has(o.school_id)).length;
  const d=dlg99('معاينة خطة الحصر: '+esc(f.name),`<div class="v99-k" style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px" data-kpi="v99imp" data-val="${P.out.length},${P.out.reduce((n,o)=>n+o.assess.length,0)},${P.errs.length},${P.warn.length}">
    <div class="border rounded p-2"><b>${P.out.length}</b><br><small>مبنى (${nw} جديد · ${P.out.length-nw} تحديث)</small></div><div class="border rounded p-2"><b>${P.out.reduce((n,o)=>n+o.assess.length,0)}</b><br><small>إسناد مقيّم</small></div>
    <div class="border rounded p-2 ${P.errs.length?'text-danger':''}"><b>${P.errs.length}</b><br><small>أخطاء</small></div><div class="border rounded p-2"><b>${P.warn.length}</b><br><small>تنبيهات</small></div></div>
   ${P.errs.length?`<h6 class="mt-3 text-danger">الأخطاء — صحّحها في الملف وارفعه من جديد (لن يُحفظ شيء)</h6><table class="table table-sm v99-err"><tbody>${P.errs.slice(0,300).map(([l,m])=>`<tr><td>صف ${l}</td><td>${esc(m)}</td></tr>`).join('')}</tbody></table>`:''}
   ${P.warn.length?`<details class="mt-2" ${P.errs.length?'':'open'}><summary>التنبيهات (${P.warn.length}) — لا تمنع الحفظ</summary><table class="table table-sm"><tbody>${P.warn.slice(0,300).map(([l,m])=>`<tr><td>صف ${l}</td><td>${esc(m)}</td></tr>`).join('')}</tbody></table></details>`:''}
   ${P.errs.length?'':`<label class="mt-2"><input type="checkbox" id="i99rep"> استبدال الخطة كلها بهذا الملف (المباني غير الموجودة في الملف تخرج من الخطة)</label>`}<div id="i99M" class="text-danger mt-2"></div>`,
   P.errs.length?'':`<button class="btn btn-primary" id="i99Go">✅ اعتماد الخطة</button>`);
  if($('#i99Go'))$('#i99Go').onclick=async()=>{const rep=$('#i99rep').checked;if(rep&&!confirm(`استبدال الخطة: ستخرج ${R.filter(r=>!P.out.some(o=>o.school_id===r.school_id)).length} مبنى غير موجودة في الملف. متابعة؟`))return;
    try{$('#i99Go').disabled=true;const x=await rpc99('nv_survey_save',{p_project:pkey99()||null,p_rows:P.out,p_replace:rep});d.close();toast(`حُفظت خطة ${x.saved} مبنى.`);V99.f='all';load99()}
    catch(e){$('#i99Go').disabled=false;$('#i99M').textContent=err99(e)}}}
function exp99(){const R=rows99(),rows=[['المبنى','معرف المبنى','الموجة','البدء','الانتهاء','المقيّم','الرقم الوظيفي','الفئات','قائد الفريق','المشرف','المعتمِد','حالة المبنى','ملاحظات المراجعة']];
  for(const r of R){const s=get('schools',r.school_id)||{},I=issues99(r,R).map(x=>x[2]||x[1]).join(' | ');const A=r.assess&&r.assess.length?r.assess:[{emp:'',cats:[]}];
    for(const a of A){const e=emps99().find(x=>x.id===a.emp)||{};rows.push([s.name,s.moe||s.ident,r.wave,r.start_on||'',r.end_on||'',e.name||'',e.number||'',a.emp?((a.cats||[]).length?a.cats.map(cat99).join('؛ '):'كل الفئات'):'',accName99(r.leader_id),accName99(r.supervisor_id),accName99(r.approver_id),state99(s)[0],I])}}
  writeXlsx([['خطة الحصر',rows]],'solvix-survey-plan-'+new Date().toISOString().slice(0,10)+'.xlsx')}
function print99(){const R=rows99();if(!R.length)return toast('الخطة فارغة.');const g=new Map();for(const r of R){const k=r.leader_id||'';if(!g.has(k))g.set(k,[]);g.get(k).push(r)}
  const p=V99.proj&&V99.proj!=='none'?P74.get(V99.proj):null;
  const html=`<!doctype html><html dir="rtl" lang="ar"><meta charset="utf-8"><title>خطة الحصر</title><style>body{font-family:Cairo,Tahoma,sans-serif;font-size:12px;margin:14mm}h1{font-size:18px}h2{font-size:15px;margin-top:18px;border-bottom:2px solid #2563eb;padding-bottom:4px}table{width:100%;border-collapse:collapse}th,td{border:1px solid #cbd5e1;padding:4px 6px;text-align:start;vertical-align:top}th{background:#f1f5f9}.pg{page-break-after:always}</style>
   <h1>خطة الحصر${p?' — '+esc(p.code+' '+p.name):''}</h1><small>${esc(new Date().toLocaleDateString('ar-SA-u-ca-gregory'))}</small>
   ${[...g].map(([k,L],i)=>`<div class="${i<g.size-1?'pg':''}"><h2>قائد الفريق: ${esc(accName99(k)||'غير محدد')} — ${L.length} مبنى</h2><table><thead><tr><th>#</th><th>المبنى</th><th>الموجة</th><th>الفترة</th><th>المقيّمون وفئاتهم</th><th>المشرف</th><th>المعتمِد</th></tr></thead><tbody>
    ${L.sort((a,b)=>String(a.start_on||'').localeCompare(String(b.start_on||''))).map((r,j)=>{const s=get('schools',r.school_id)||{};return `<tr><td>${j+1}</td><td>${esc(s.name||'')}<br><small>${esc(s.moe||s.ident||'')} · ${esc(s.city||'')}</small></td><td>${esc(r.wave||'')}</td><td>${esc((r.start_on||'')+(r.end_on?' → '+r.end_on:''))}</td><td>${(r.assess||[]).map(a=>esc(empName99(a.emp))+': '+((a.cats||[]).length?a.cats.map(c=>esc(cat99(c))).join('، '):'كل الفئات')).join('<br>')}</td><td>${esc(accName99(r.supervisor_id))}</td><td>${esc(accName99(r.approver_id))}</td></tr>`}).join('')}</tbody></table></div>`).join('')}
   <script>setTimeout(()=>print(),400)<\/script></html>`;
  const w=window.open('','_blank');if(!w)return toast('اسمح بالنوافذ المنبثقة للطباعة.');w.document.write(html);w.document.close()}
/* ---------- field app ---------- */
const F99={key(){return 'nv99_my_'+(Cloud.on?Cloud.scope()+'_'+((Cloud.user&&Cloud.user.id)||''):'local')},
  get(){try{return JSON.parse(localStorage.getItem(this.key())||'null')}catch(e){return null}},at:0,
  async pull(force){if(!Cloud.on||!Cloud.user||(!force&&Date.now()-this.at<6e5))return this.get();this.at=Date.now();
    try{const d=await rpc99('nv_survey_my');localStorage.setItem(this.key(),JSON.stringify(d));return d}catch(e){return this.get()}},
  rows(){const d=this.get();return (d&&d.rows)||[]},mode(){const d=this.get();return (d&&d.mode)||'warn'},
  cats(sid){const R=this.rows().filter(r=>r.school_id===sid);if(!R.length||R.some(r=>!(r.cats||[]).length))return null;return [...new Set(R.flatMap(r=>r.cats))]}};
window.F99=F99;
function home99(){const R=F99.rows();if(!R.length||!$('#screen-data')||$('#f99Home'))return;const h=$('#screen-data .h52-hello');if(!h)return;
  const today=new Date().toISOString().slice(0,10);
  h.insertAdjacentHTML('afterend',`<div class="h52-card f99-card" id="f99Home"><b>🗓️ ${tx('خطتي','My plan')} (${R.length} ${tx('مبنى','buildings')})</b>${R.slice().sort((a,b)=>String(a.start_on||'9').localeCompare(String(b.start_on||'9'))).slice(0,8).map(r=>{const s=get('schools',r.school_id)||{name:r.school_id};
    const now=r.start_on&&r.start_on<=today&&(!r.end_on||r.end_on>=today),late=r.end_on&&r.end_on<today&&!s.completed_at;
    return `<a class="f99-b" href="#bmap/${encodeURIComponent(r.school_id)}" data-f99="${esc(r.school_id)}"><b>${esc(s.name)}</b>${now?' <span class="nv-badge g">'+tx('الآن','Now')+'</span>':''}${late?' <span class="nv-badge r">'+tx('متأخر','Late')+'</span>':''}${s.completed_at?' <span class="nv-badge g">✓</span>':''}
     <small>${esc([r.wave,r.start_on&&(r.start_on+(r.end_on?' → '+r.end_on:''))].filter(Boolean).join(' · '))}</small>
     <small>${tx('فئاتي','My categories')}: ${(r.cats||[]).length?r.cats.map(c=>esc(cat99(c))).join('، '):tx('كل الفئات','All categories')}${r.leader?' · '+tx('القائد','Leader')+': '+esc(r.leader):''}${r.approver?' · '+tx('المعتمِد','Approver')+': '+esc(r.approver):''}</small>
     ${(r.team||[]).length>1?`<small>${tx('الفريق','Team')}: ${r.team.filter(t=>t.emp!==F99.get().emp).map(t=>esc(t.name)+' ('+((t.cats||[]).length?t.cats.map(c=>esc(cat99(c))).join('، '):tx('الكل','all'))+')').join(' · ')}</small>`:''}</a>`}).join('')}${R.length>8?`<small class="text-gray-500">${tx('والباقي في «مبانيّ»','The rest are in «My buildings»')}</small>`:''}</div>`);
  $$('[data-f99]').forEach(a=>a.addEventListener('click',()=>setSess({school:a.dataset.f99})))}
function form99(){const sel=$('#a_category_id'),c=typeof curColl==='function'&&curColl();if(!sel||!c||$('#cat99'))return;const mine=F99.cats(c.school_id);if(!mine)return;
  const block=F99.mode()==='block';const opts=[...sel.options].filter(o=>o.value);
  for(const o of opts){if(mine.includes(o.value))continue;if(block&&o.value!==c.category_id)o.remove();else if(!/خارج فئاتك/.test(o.textContent))o.textContent+=' — '+tx('خارج فئاتك','not yours')}
  const first=opts.filter(o=>mine.includes(o.value));first.reverse().forEach(o=>sel.insertBefore(o,sel.options[1]||null));
  sel.insertAdjacentHTML('afterend',`<div id="cat99">🗓️ ${tx('فئاتك في هذا المبنى','Your categories in this building')}: ${mine.map(id=>esc(cat99(id))).join('، ')}${block?'':' · '+tx('غيرها يُسمح بتنبيه','others allowed with a warning')}</div>`);
  const upd=()=>{$('#cat99').classList.toggle('w',!!sel.value&&!mine.includes(sel.value))};sel.addEventListener('change',upd);upd()}
document.addEventListener('submit',e=>{const f=e.target;if(!f||f.id!=='f'||!f.querySelector('#a_category_id')||!$('#cat99'))return;const c=curColl(),v=f.querySelector('#a_category_id').value;const mine=c&&F99.cats(c.school_id);
  if(!mine||!v||mine.includes(v)||(c.category_id===v&&c.submitted_at))return;
  if(F99.mode()==='block'){e.preventDefault();e.stopImmediatePropagation();return toast(tx('هذه الفئة ليست من فئاتك في هذا المبنى حسب خطة الحصر.','This category is not yours in this building (survey plan).'),5000)}
  if(!confirm(tx(`«${cat99(v)}» ليست من فئاتك في هذا المبنى حسب خطة الحصر (فئاتك: ${mine.map(cat99).join('، ')}). هل تريد تسجيلها على أي حال؟`,'This category is not yours in this building. Record it anyway?'))){e.preventDefault();e.stopImmediatePropagation()}},true);
(function(){const ve=window.vEmployee;if(typeof ve==='function'){window.vEmployee=vEmployee=function(){const r=ve.apply(this,arguments);home99();F99.pull().then(d=>{if(d&&d.rows&&d.rows.length&&!$('#f99Home'))home99()});return r}}
  const va=window.vAsset;if(typeof va==='function'){window.vAsset=vAsset=function(){const r=va.apply(this,arguments);form99();return r}}
  const bl=window.blds52;if(typeof bl==='function'){window.blds52=blds52=function(){const L=bl.apply(this,arguments)||[];if(!(window.Cloud&&Cloud.role==='tech'))return L;const have=new Set(L.map(x=>x.id));
    for(const r of F99.rows()){if(have.has(r.school_id))continue;const s=get('schools',r.school_id);if(!s)continue;have.add(s.id);L.push({s,id:s.id,n:0,mine:0,rooms:0,done:0,ok:0,pct:0,rpct:0,last:'',completed:!!s.completed_at,plan99:true})}
    for(const x of L)if(F99.rows().some(r=>r.school_id===x.id))x.plan99=true;return L}}})();
if(window.errText65){const o=errText65;window.errText65=errText65=function(m){if(/category not assigned/.test(String(m||'')))return 'أصل من فئة غير مسندة للمقيّم في خطة الحصر (وضع المنع) — يعدّل المقيّم الفئة أو تُعدَّل الخطة.';return o.apply(this,arguments)}}
</script>
