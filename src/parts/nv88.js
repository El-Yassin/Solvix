<style id="nv-nv88">
.p88-t{width:100%;font-size:.86rem}.p88-t th{background:#f8fafc;font-weight:700;white-space:nowrap}.p88-t td,.p88-t th{padding:6px 8px;border-bottom:1px solid #e2e8f0;vertical-align:middle}
.p88-src{display:inline-block;border-radius:999px;padding:1px 9px;font-size:.75rem;font-weight:700;background:#e0f2fe;color:#075985}.p88-src.import{background:#f3e8ff;color:#6b21a8}
.p88-h{font-family:ui-monospace,Menlo,Consolas,monospace;font-size:.75rem;direction:ltr;color:#475569}
.p88-seal{color:#047857;font-weight:700}.p88-ban{margin:0 0 12px;padding:10px 14px;border-radius:12px;background:#eff6ff;border:1px solid #bfdbfe;color:#1e3a8a;font-size:.9rem}
.p88-ban.audit{background:#fef3c7;border-color:#fcd34d;color:#78350f}.p88-pick{grid-column:1/-1}
[data-bs-theme=dark] .p88-t th{background:#1e293b}[data-bs-theme=dark] .p88-t td,[data-bs-theme=dark] .p88-t th{border-color:#334155}
</style>
<script id="nv-nv88">
/* NV88 — a fixed, dated reference copy per project (migration 067). A validation / reconciliation project works against a sealed copy of the
   register: taken from the register now (nv_project_ref_take) or imported from the customer's Excel register (begin → add → seal). Sealed = frozen,
   with its SHA-256 (nv_project_ref_verify re-checks it). A matching plan may name the copy; its session expects the copy, not the live register,
   and a session of a validation project (or on an imported copy) never changes the register. */
const P88={src:{},
 async rpc(fn,args){const c=await Cloud.sb();return Cloud.chk(await c.rpc(fn,args||{}))},
 list(pid){return this.rpc('nv_project_refs_list',{p_project:pid}).then(L=>{for(const r of L||[])this.src[r.id]=r;return L||[]})},
 async all(){const out=[];for(const p of P74.all().filter(p=>p86Kind(p)!=='baseline')){try{out.push(...(await this.list(p.id)).filter(r=>r.status==='sealed').map(r=>Object.assign({},r,{p})))}catch(e){}}return out},
 name(r){return 'REF-'+r.no+' · '+(r.source==='import'?'سجل العميل':'من السجل')+' · '+r.as_of+' · '+nf(r.n)+' أصل'},
 err(m){m=String(m||'');if(/REF_SEALED/.test(m))return 'النسخة المرجعية مختومة ولا تُعدّل.';if(/REF_USED/.test(m))return 'استُخدمت هذه النسخة في خطة أو جلسة فلا تُحذف.';
  if(/REF_KIND/.test(m))return 'النسخة المرجعية لمشاريع التدقيق والمطابقة فقط.';if(/REF_EMPTY/.test(m))return 'لا توجد أصول مرسلة في مباني المشروع بعد. اربط المباني أولًا.';
  if(/AUDIT_ONLY/.test(m))return 'جلسة تدقيق: لا تغيّر السجل. سجّل القرار بـ«إبقاء مفتوح» أو «تأكيد عدم الوجود».';
  if(/nv_project_ref|schema cache|Could not find/.test(m))return 'قاعدة البيانات تحتاج ترقية 067: شغّل solvix_setup.sql المحدَّث في Supabase ← SQL Editor.';
  return p74Err(m.replace(/^[A-Z_]+:\s*/,''))}};
window.P88=P88;
const P88_KEEP=['id','no','school_id','floor','room_number','room_name_id','category_id','type_id','condition_id','quantity','serial','brand','model','tag'];
/* the customer's register: the same columns and checks as «استيراد السجل» (importCollections), without a Solvix employee */
function p88Parse(rows,p){const pick=(r,names)=>{for(const n of names)if(n in r&&String(r[n]).trim()!=='')return String(r[n]).trim();return ''};
 const byName=(t,v)=>{if(!v)return null;const n=norm(v);return S[t].find(x=>norm(x.ar)===n||norm(x.en)===n)||null};
 const errs=[],out=[],seen=new Set();const mine=S.schools.filter(s=>P74.inP(s,p.id));
 rows.forEach((r,i)=>{const line=i+2,E=m=>errs.push(`السطر ${line}: ${m}`);
  const sid=pick(r,['Building Identifier','معرّف المبنى']),moe=pick(r,['Building Number','رقم المبنى']);const s=mine.find(x=>(sid&&x.ident===sid)||(!sid&&moe&&x.moe===moe));
  if(!s)return E(`المبنى «${sid||moe}» ليس ضمن مباني المشروع`);
  const floor=pick(r,['Floor','الدور']),room=pick(r,['Room Number','رقم الغرفة']);if(!floor||!room)return E('الدور ورقم الغرفة مطلوبان');
  const rn=pick(r,['Room Name','اسم الغرفة']),rm=byName('rooms',rn);if(rn&&!rm)return E('اسم الغرفة غير موجود في القائمة');
  const cn=pick(r,['Category','الفئة']),cat=byName('categories',cn);if(cn&&!cat)return E('الفئة غير موجودة');
  const code=pick(r,['Asset Code','رمز الأصل']),tn=norm(pick(r,['Asset Type','نوع الأصل']));
  const ty=code?S.types.find(x=>x.code===code):tn?S.types.find(x=>(!cat||x.cat===cat.id)&&(norm(x.ar)===tn||norm(x.en)===tn)):null;if((code||tn)&&!ty)return E('نوع الأصل غير موجود'+(cat?' في هذه الفئة':''));
  const cv=pick(r,['Condition','الحالة الفنية']);const co=cv?byName('conditions',cv):null;if(cv&&!co)return E(`الحالة «${cv}» غير موجودة`);
  const q=pick(r,['Quantity','الكمية'])||'1';if(!/^\d{1,6}$/.test(q))return E('الكمية يجب أن تكون صفراً أو أكثر');
  const tag=pick(r,['Asset Number','رقم الأصل','ASAD Tag #','رقم ASAD']);if(tag&&seen.has(NV38.norm(tag)))return E(`رقم الأصل ${tag} مكرر في الملف`);if(tag)seen.add(NV38.norm(tag));
  const lb=pick(r,['Tag Number','Label Number','رقم الملصق']);const c=lb?S.collections.find(x=>typeof labelIs==='function'&&labelIs(x,lb)):null;
  out.push({no:c?c.no:null,school_id:s.id,floor,room_number:room,room_name_id:rm?rm.id:null,category_id:cat?cat.id:ty?ty.cat:null,type_id:ty?ty.id:null,condition_id:co?co.id:null,quantity:+q,
   serial:pick(r,['Serial Number','الرقم التسلسلي']),brand:pick(r,['Brand','الماركة']),model:pick(r,['Model','الموديل']),tag,desc:pick(r,['Description','الوصف','Asset','الأصل'])})});
 return {errs,out}}
async function p88Import(p,done){if(!can('import')&&!can('edit'))return;const f=await pickFile('.xlsx,.xls,.csv');if(!f)return;let rows;
 try{rows=await readXlsx(f);if(typeof xlFromAr==='function')rows=xlFromAr(rows)}catch(e){return alert(e.message)}
 if(!rows.length)return alert('الملف فارغ.');
 const {errs,out}=p88Parse(rows,p);
 if(errs.length){alert(`لم تُنشأ النسخة — ${errs.length} سطر فيه أخطاء:\n\n`+errs.slice(0,25).join('\n')+(errs.length>25?`\n… و${errs.length-25} أخرى`:''));return}
 if(out.length>50000)return alert('الملف أكبر من 50000 سطر.');
 if(window.importPreview66){const pr=importPreview66(out),d=document.getElementById('imp66');if(d){const n=d.querySelector('.l44-note');if(n)n.innerHTML=`كل الأسطر سليمة. ستُنشأ <b>نسخة مرجعية</b> من ${nf(out.length)} سطر للمشروع ${esc(p.code)}. لا يُضاف شيء إلى سجل الأصول. بعد الختم لا تُعدَّل النسخة.`;const k=d.querySelector('#imp66-ok');if(k)k.textContent='إنشاء النسخة المرجعية'}if(!await pr)return}
 else if(!confirm(`كل الأسطر سليمة. إنشاء نسخة مرجعية من ${out.length} سطر؟`))return;
 const day=new Date().toISOString().slice(0,10),asOf=prompt('تاريخ هذا السجل لدى العميل (YYYY-MM-DD) — يُثبَّت مع النسخة',day);if(asOf===null)return;
 if(!/^\d{4}-\d{2}-\d{2}$/.test(asOf.trim()))return alert('اكتب التاريخ بالشكل 2026-11-30');
 try{const r=await P88.rpc('nv_project_ref_begin',{p_project:p.id,p_file:f.name,p_total:out.length,p_as_of:asOf.trim(),p_note:''});
  for(let i=0;i<out.length;i+=500){const part=out.slice(i,i+500);let ok=false,last;
   for(let t=0;t<3&&!ok;t++){try{await P88.rpc('nv_project_ref_add',{p_ref:r.id,p_start:i+1,p_rows:part});ok=true}catch(e){last=e;if(!/network|fetch|Failed|timeout/i.test(e.message))break}}
   if(!ok)throw last}
  const s=await P88.rpc('nv_project_ref_seal',{p_ref:r.id});toast(`خُتمت النسخة REF-${s.no}: ${nf(s.n)} سطر بتاريخ ${s.as_of}. لم يتغيّر السجل.`,6000);done&&done()}
 catch(e){alert(P88.err(e.message))}}
async function p88Export(r,p){if(!can('export'))return;const rows=[];for(let o=0;o<r.n;o+=2000){rows.push(...await P88.rpc('nv_project_ref_rows',{p_ref:r.id,p_offset:o,p_limit:2000}))}
 const nm=(t,id)=>id?((get(t,id)||{}).ar||id):'';
 const H=['#','المبنى','الدور','رقم الغرفة','اسم الغرفة','الفئة','نوع الأصل','الحالة','الكمية','الرقم التسلسلي','الماركة','الموديل','رقم الأصل','رقم Solvix'];
 await writeXlsx([['النسخة المرجعية',[H,...rows.map((x,i)=>[i+1,(get('schools',x.school_id)||{}).name||x.school_id,x.floor,x.room_number,nm('rooms',x.room_name_id),nm('categories',x.category_id),nm('types',x.type_id),nm('conditions',x.condition_id),x.quantity,x.serial||'',x.brand||'',x.model||'',x.tag||'',x.no?assetLabel(x):''])]],
  ['البيانات',[['المشروع',p.code+' — '+p.name],['النسخة','REF-'+r.no],['المصدر',r.source==='import'?'سجل العميل (Excel): '+r.file_name:'من سجل Solvix'],['تاريخ السجل',r.as_of],['خُتمت',r.sealed_at],['بواسطة',r.created_label],['عدد الأسطر',r.n],['البصمة SHA-256',r.sha256]]]],`reference-${p.code}-REF${r.no}.xlsx`)}
async function p88Dlg(p){if(!Cloud.on)return;const id='p88Dlg';document.getElementById(id)?.remove();
 document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="${id}" tabindex="-1"><div class="modal-dialog modal-xl modal-dialog-centered modal-dialog-scrollable"><div class="modal-content">
  <div class="modal-header"><h5 class="modal-title">النسخة المرجعية — ${esc(p.code)} <span class="p86-k ${p86Kind(p)}">${P86_KIND[p86Kind(p)]}</span></h5><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="إغلاق"></button></div>
  <div class="modal-body"><p class="small text-secondary">النسخة المرجعية صورة ثابتة مؤرخة من السجل يقارن بها الحصر الميداني. بعد ختمها لا يُضاف إليها ولا يُعدَّل فيها ولا يُحذف منها شيء، وتُحفظ بصمتها (SHA-256) للتحقق. إنشاؤها لا يغيّر سجل الأصول.</p>
   ${can('edit')&&p.status==='active'?`<div class="d-flex flex-wrap gap-2 mb-3"><button class="btn btn-primary btn-sm" id="p88take"><i class="bi bi-camera"></i> نسخة من سجل Solvix الآن</button><button class="btn btn-outline-primary btn-sm" id="p88imp"><i class="bi bi-file-earmark-arrow-up"></i> استيراد سجل العميل (Excel)</button></div>`:''}
   <div id="p88L"><div class="p-3 small text-secondary">جارٍ التحميل…</div></div><div class="alert alert-danger py-2 small mt-3 d-none" id="p88Err"></div></div>
  <div class="modal-footer"><button type="button" class="btn btn-light" data-bs-dismiss="modal">إغلاق</button></div></div></div></div>`);
 const el=document.getElementById(id),m=bootstrap.Modal.getOrCreateInstance(el),E=x=>{const n=el.querySelector('#p88Err');n.textContent=P88.err(x.message);n.classList.remove('d-none')};
 const draw=async()=>{let L;try{L=await P88.list(p.id)}catch(x){el.querySelector('#p88L').innerHTML='';return E(x)}
  el.querySelector('#p88L').innerHTML=L.length?`<div class="table-responsive"><table class="p88-t" data-kpi="p88" data-val="${L.filter(r=>r.status==='sealed').length},${L.reduce((a,r)=>a+(r.status==='sealed'?r.n:0),0)}"><thead><tr><th>النسخة</th><th>المصدر</th><th>تاريخ السجل</th><th>الأسطر</th><th>المباني</th><th>الحالة</th><th>البصمة</th><th>بواسطة</th><th>استُخدمت</th><th></th></tr></thead><tbody>${L.map(r=>`<tr data-p88row="${esc(r.id)}">
   <td class="fw-bold">REF-${r.no}</td><td><span class="p88-src ${r.source}">${r.source==='import'?'سجل العميل':'من السجل'}</span>${r.file_name?`<div class="small text-secondary">${esc(r.file_name)}</div>`:''}</td><td>${esc(r.as_of)}</td><td>${nf(r.n||0)}${r.status!=='sealed'?' / '+nf(r.total):''}</td><td>${nf(r.buildings||0)}</td>
   <td>${r.status==='sealed'?`<span class="p88-seal">🔒 مختومة</span><div class="small text-secondary">${esc(r.sealed_at?new Date(r.sealed_at).toLocaleString('ar-SA-u-ca-gregory'):'')}</div>`:'<span class="text-warning">مسودة غير مكتملة</span>'}</td>
   <td><span class="p88-h" title="${esc(r.sha256||'')}">${esc((r.sha256||'').slice(0,12))}</span></td><td>${esc(r.created_label||'')}</td><td>${nf(r.used||0)}</td>
   <td class="text-nowrap">${r.status==='sealed'?`<button class="btn btn-sm btn-light" data-p88v="${esc(r.id)}" title="تحقّق من البصمة"><i class="bi bi-shield-check"></i></button>${can('export')?`<button class="btn btn-sm btn-light" data-p88x="${esc(r.id)}" title="تصدير Excel"><i class="bi bi-file-earmark-excel"></i></button>`:''}`:''}${(r.status!=='sealed'||(can('delete')&&!r.used))?`<button class="btn btn-sm btn-light text-danger" data-p88d="${esc(r.id)}" title="حذف"><i class="bi bi-trash"></i></button>`:''}</td></tr>`).join('')}</tbody></table></div>`
   :'<div class="p-3 small text-secondary" data-kpi="p88" data-val="0,0">لا توجد نسخة مرجعية بعد. خذ نسخة من سجل Solvix الآن، أو استورد سجل العميل من Excel.</div>';
  const R=k=>L.find(r=>r.id===k);
  el.querySelectorAll('[data-p88v]').forEach(b=>b.onclick=async()=>{try{const v=await P88.rpc('nv_project_ref_verify',{p_ref:b.dataset.p88v});b.closest('td').insertAdjacentHTML('beforeend',`<span class="ms-1 small ${v.ok?'text-success':'text-danger'}" data-p88ok="${v.ok?1:0}">${v.ok?'✅ البصمة مطابقة':'❌ البصمة لا تطابق'}</span>`);b.disabled=true}catch(x){E(x)}});
  el.querySelectorAll('[data-p88x]').forEach(b=>b.onclick=()=>p88Export(R(b.dataset.p88x),p).catch(E));
  el.querySelectorAll('[data-p88d]').forEach(b=>b.onclick=async()=>{const r=R(b.dataset.p88d);let why='';if(r.status==='sealed'){why=prompt(`سبب حذف النسخة REF-${r.no} (لم تُستخدم بعد):`,'');if(why===null)return}else if(!confirm('حذف المسودة غير المكتملة؟'))return;
   try{await P88.rpc('nv_project_ref_drop',{p_ref:r.id,p_reason:why});toast('حُذفت النسخة.');draw()}catch(x){E(x)}})};
 el.querySelector('#p88take')?.addEventListener('click',async e=>{if(!confirm('تُؤخذ الآن نسخة مختومة من كل الأصول المرسلة في مباني المشروع، ولا تتغير بعد ذلك. متابعة؟'))return;e.target.disabled=true;
  try{const r=await P88.rpc('nv_project_ref_take',{p_project:p.id,p_note:''});toast(`خُتمت النسخة REF-${r.no}: ${nf(r.n)} أصل في ${nf(r.buildings)} مبنى.`,6000);draw()}catch(x){E(x)}e.target.disabled=false});
 el.querySelector('#p88imp')?.addEventListener('click',()=>p88Import(p,draw));
 el.addEventListener('hidden.bs.modal',()=>el.remove(),{once:true});m.show();draw()}
/* the projects page: a reference button on validation / reconciliation projects */
{const _vp=vProjects74;vProjects74=async function(){const h=location.hash;const r=await _vp.apply(this,arguments);if(location.hash!==h||!Cloud.on||P74.old86)return r;
  for(const card of $$('[data-p74card]')){const p=P74.get(card.dataset.p74card);if(!p||p86Kind(p)==='baseline'||card.querySelector('[data-p88]'))continue;
   const btns=card.querySelector('.btns');if(btns)btns.insertAdjacentHTML('beforeend',`<button class="btn btn-sm btn-outline-secondary" data-p88="${esc(p.id)}"><i class="bi bi-archive"></i> النسخة المرجعية</button>`)}
  $$('[data-p88]').forEach(b=>b.onclick=()=>p88Dlg(P74.get(b.dataset.p88)));return r}}
/* the matching plan: optionally on a project's sealed reference copy */
{const _pf=l44PlanForm;l44PlanForm=function(plan,preset){const r=_pf.apply(this,arguments);if(!Cloud.on||P74.old86)return r;
  const d=[...document.querySelectorAll('dialog.l44-dialog')].pop();if(!d)return r;const cat=d.querySelector('[name=category_id]');const host=cat&&cat.closest('label')||d.querySelector('[name=recon]')?.closest('label');if(!host)return r;
  const cur=(plan||preset||{}).ref_id||'';
  host.insertAdjacentHTML('afterend',`<label class="l44-wide p88-pick">النسخة المرجعية للمشروع — اختياري؛ الجلسة تقارن بالنسخة المختومة بدل السجل الحالي<select name="ref_id"><option value="">— السجل الحالي —</option></select><small class="l44-note" id="p88-hint"></small></label>`);
  const sel=d.querySelector('[name=ref_id]'),hint=d.querySelector('#p88-hint');
  const apply=()=>{const v=P88.src[sel.value];if(!v){hint.textContent='';return}const rc=d.querySelector('[name=recon]');if(rc)rc.checked=true;
   hint.textContent=`${P86_KIND[p86Kind(P74.get(v.project_id)||{})]||''}: اختر مبنى من مباني المشروع ${(P74.get(v.project_id)||{}).code||''}. `+(p86Kind(P74.get(v.project_id)||{})==='validation'||v.source==='import'?'جلسة تدقيق: لا تغيّر السجل.':'');
   const b=d.querySelector('[name=building_id]');if(b)for(const o of b.options)o.hidden=!!o.value&&!P74.inP(get('schools',o.value)||{},v.project_id)};
  P88.all().then(L=>{for(const x of L)sel.insertAdjacentHTML('beforeend',`<option value="${esc(x.id)}" ${x.id===cur?'selected':''}>${esc(x.p.code+' · '+P88.name(x))}</option>`);if(!L.length)sel.closest('label').hidden=!cur;apply()}).catch(()=>{sel.closest('label').hidden=true});
  sel.onchange=apply;return r}}
{const _rpc=L44.rpc.bind(L44);L44.rpc=function(name,args){if(name==='nv_inventory_plan44'&&args&&args.p_data){const s=document.querySelector('dialog.l44-dialog[open] [name=ref_id]');if(s&&!s.closest('label').hidden)args=Object.assign({},args,{p_data:Object.assign({},args.p_data,{ref_id:s.value||null},s.value?{asset_ids:[]}:{})})}return _rpc(name,args)}}
/* the session page: which copy it compares with; an audit session offers no register-changing settlement */
function p88Audit(c){if(!c)return false;const p=c.project_id&&typeof P74!=='undefined'?P74.get(c.project_id):null;return !!((p&&p86Kind(p)==='validation')||(c.ref_id&&P88.src[c.ref_id]&&P88.src[c.ref_id].source==='import'))}
{const _a=R66.actions.bind(R66);R66.actions=function(it){const a=_a(it);return p88Audit(R66.data&&R66.data.cycle)?a.filter(x=>x!=='update_location'&&x!=='add_asset'):a}}
{const _vr=vRecon66;vRecon66=async function(bundle,id){const h=location.hash;const r=await _vr.apply(this,arguments);if(location.hash!==h)return r;const c=R66.data&&R66.data.cycle;if(!c||(!c.ref_id&&!c.project_id))return r;
  if(c.ref_id&&!P88.src[c.ref_id]&&c.project_id&&!vRecon66.__p88){vRecon66.__p88=1;try{await P88.list(c.project_id)}catch(e){}vRecon66.__p88=0;if(P88.src[c.ref_id])return vRecon66(bundle,id)}
  const top=document.querySelector('.r66-cards');if(!top||document.querySelector('.p88-ban'))return r;const ref=c.ref_id&&P88.src[c.ref_id],p=c.project_id&&P74.get(c.project_id),au=p88Audit(c);
  top.insertAdjacentHTML('beforebegin',`<div class="p88-ban${au?' audit':''}" data-p88ban="${au?'audit':'recon'}">${p?`المشروع <b>${esc(p.code)}</b> · `:''}${ref?`يقارن بالنسخة المرجعية <b>REF-${ref.no}</b> (${ref.source==='import'?'سجل العميل':'من السجل'}، بتاريخ ${esc(ref.as_of)}، ${nf(ref.n)} سطر، البصمة <span class="p88-h">${esc((ref.sha256||'').slice(0,12))}</span>)`:'يقارن بالسجل الحالي'}${au?' — 🔒 جلسة تدقيق: النتائج والقرارات تُسجَّل ولا يتغيّر سجل الأصول.':''}</div>`);
  return r}}
</script>
