<style id="nv-nv100-css">
#v99 .v100-tabs{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:12px}
#v99 .v100-tabs a{border:1px solid #cbd5e1;background:#fff;border-radius:999px;padding:6px 16px;font-weight:700;color:#334155;text-decoration:none}
#v99 .v100-tabs a.on{background:linear-gradient(90deg,#2563eb,#7c3aed);border-color:transparent;color:#fff}
#v100 .v100-flow{display:flex;gap:0;align-items:stretch;overflow-x:auto;padding:4px 2px 10px}
#v100 .v100-st{flex:1 1 240px;min-width:230px;border:1px solid #e2e8f0;border-radius:14px;background:#fff;padding:12px 14px;position:relative}
#v100 .v100-st.def{border-style:dashed}
#v100 .v100-ar{display:flex;align-items:center;padding:0 6px;color:#94a3b8;font-size:22px}
#v100 .v100-no{display:inline-flex;width:26px;height:26px;border-radius:50%;background:linear-gradient(135deg,#2563eb,#7c3aed);color:#fff;align-items:center;justify-content:center;font-weight:700;margin-inline-end:6px}
#v100 .v100-src{margin:8px 0;font-size:13px;background:#f1f5f9;border-radius:10px;padding:6px 8px}
#v100 .v100-ppl{font-size:13px}#v100 .v100-ppl span{display:inline-block;background:#e0e7ff;color:#3730a3;border-radius:999px;padding:1px 8px;margin:1px}
#v100 .v100-pend{font-size:13px;color:#475569}#v100 .v100-pend b{font-size:18px;color:#0f172a}
#v100 .v100-warn{font-size:12px;color:#92400e;background:#fef3c7;border-radius:8px;padding:3px 8px;margin-top:6px}
#v100dlg .v100-pl{max-height:240px;overflow:auto;border:1px solid #e2e8f0;border-radius:10px;padding:6px 10px}
.sx36-owner{font-size:13px;color:#3730a3}
</style>
<script id="nv-nv100">
/* NV100 «مسار الاعتماد» per project (migration 075): tab of «خطة الحصر وفرق المباني» (#admin/survey?t=appr). The stages come from the
   active approval path; each stage of a project is owned by: the path's roles / people (default), chosen people for the whole project,
   or the survey plan's team leader / supervisor / approver of the asset's building (default for the LAST stage). ✏️ changes the owner of
   a stage for the whole project (reason required, logged; pending assets follow at once); «استبدال شخص» swaps a plan role in every
   building. The approvals page (vApprovals) uses the same rule (appr100) for «المسند إليّ» and shows the owner of each pending asset. */
const SRC100={path:'حسب مسار الاعتماد (الأدوار والأشخاص المحددون فيه)',users:'أشخاص محددون للمشروع كله',leader:'قائد الفريق في خطة الحصر (لكل مبنى)',supervisor:'المشرف في خطة الحصر (لكل مبنى)',approver:'المعتمِد في خطة الحصر (لكل مبنى)'};
const ROLE100={leader:'قائد الفريق',supervisor:'المشرف',approver:'المعتمِد'};
const V100={d:null,err:'',seq:0};
const R100={cfg:{},plan:[],names:{},at:0};
async function loadR100(force){if(!Cloud.on||(!force&&Date.now()-R100.at<6e4))return;try{const d=await rpc99('nv_appr_routes');Object.assign(R100,d||{},{at:Date.now()})}catch(e){R100.at=Date.now()}}
window.loadR100=loadR100;
/* the owner of stage r.stage_index of the path for asset r.asset_id: {src, users[]} (fallback to the path's rule when the plan has nobody) */
function owner100(r,path){const c=S.collections.find(x=>x.id===r.asset_id);const st=path&&path.stages&&path.stages[r.stage_index];if(!c||!st)return {src:'path',users:[]};
  const s=get('schools',c.school_id)||{},pr=c.project_id||s.project_id||'',n=path.stages.length,cf=(R100.cfg[pr]||{})[st.id]||{};
  const src=cf.src||(r.stage_index===n-1?'approver':'path');
  if(src==='users'&&(cf.users||[]).length)return {src,users:cf.users};
  if(ROLE100[src]){const p=R100.plan.find(x=>x.p===pr&&x.s===c.school_id);const u=p&&p[src];if(u)return {src,users:[u]}}
  return {src:'path',users:[],want:src==='path'?null:src}}
window.appr100=(r,path)=>{if(isSys())return true;const w=owner100(r,path);if(w.src==='path')return NV36.stageAllowed(path&&path.stages&&path.stages[r.stage_index],staffRole(),Cloud.user?.id,can('review'),isSys());return w.users.includes(Cloud.user&&Cloud.user.id)};
window.who100=(r,path)=>{const w=owner100(r,path);if(w.src==='path'){const st=path&&path.stages&&path.stages[r.stage_index]||{};return 'حسب المسار: '+[...(st.roles||[]).map(x=>ROLE_L[x]||x),...(st.users||[]).map(u=>R100.names[u]||'')].filter(Boolean).join('، ')+(w.want?' (لا يوجد '+ROLE100[w.want]+' في الخطة لهذا المبنى)':'')}
  return (w.src==='users'?'محدد للمشروع: ':ROLE100[w.src]+' في الخطة: ')+w.users.map(u=>R100.names[u]||'—').join('، ')};
/* ---------- tabs on the survey page ---------- */
function tabs100(on){return `<div class="v100-tabs" id="v100Tabs"><a href="#admin/survey" class="${on==='plan'?'on':''}" data-v100t="plan">🏢 الفريق والمباني</a><a href="#admin/survey?t=appr" class="${on==='appr'?'on':''}" data-v100t="appr">✅ مسار الاعتماد</a></div>`}
(function(){const vs=window.vSurvey99;if(typeof vs!=='function')return;window.vSurvey99=vSurvey99=async function(){
  if(/[?&]t=appr/.test(location.hash))return vRoute100();const r=vs.apply(this,arguments);const v=$('#v99');if(v&&!$('#v100Tabs'))v.insertAdjacentHTML('afterbegin',tabs100('plan'));return r}})();
async function vRoute100(){const P=P74.all();if(V99.proj==null||(V99.proj!=='none'&&V99.proj&&!P74.get(V99.proj)))V99.proj=P74.cur()||(P[0]&&P[0].id)||'none';
  adminShell('survey','خطة الحصر وفرق المباني',`<div id="v99">${tabs100('appr')}<div class="card"><div class="card-body" id="v100">${skel(220)}</div></div></div>`);
  if(!Cloud.on){$('#v100').innerHTML=emptyBox('bi-cloud-slash','مسار الاعتماد يحتاج الاتصال السحابي','','');return}await load100()}
async function load100(){const seq=++V100.seq;V100.err='';try{const [d,p]=await Promise.all([rpc99('nv_appr_route_get',{p_project:pkey99()}),V99.ppl?Promise.resolve(V99.ppl):rpc99('nv_survey_people')]);if(seq!==V100.seq)return;V100.d=d;V99.ppl=p}
  catch(e){if(seq===V100.seq){V100.d=null;V100.err=/nv_appr|schema cache|Could not find/.test(e.message||'')?'شغّل solvix_setup.sql المحدَّث (الترحيل 075) في قاعدة المشروع.':err99(e)}}draw100()}
function draw100(){const box=$('#v100');if(!box)return;const P=P74.all();
  const projSel=`<select class="form-select form-select-sm" id="v100P" style="max-width:300px">${P.map(p=>`<option value="${esc(p.id)}" ${V99.proj===p.id?'selected':''}>${esc(p.code+' — '+p.name)}</option>`).join('')}<option value="none" ${V99.proj==='none'?'selected':''}>مبانٍ بلا مشروع</option></select>`;
  const bind=()=>{$('#v100P').onchange=e=>{V99.proj=e.target.value;load100()}};
  if(V100.err){box.innerHTML=`<div class="v99-bar">${projSel}</div><div class="alert alert-warning">${esc(V100.err)}</div>`;return bind()}
  const d=V100.d,S2=d.stages||[];if(!S2.length){box.innerHTML=`<div class="v99-bar">${projSel}</div>`+emptyBox('bi-signpost-split','لا يوجد مسار اعتماد مفعّل','أنشئ المسار ومراحله أولاً.',can('settings')?'<a class="btn btn-primary btn-sm" href="#admin/approval-path">إعداد مسار الاعتماد</a>':'');return bind()}
  const tot=S2.reduce((n,s)=>n+s.pending,0);
  box.innerHTML=`<div class="v99-bar">${projSel}<span class="text-muted small">المراحل من «${esc(d.path.name)}» — إصدار ${d.path.version}${can('settings')?' · <a href="#admin/approval-path">تعديل المراحل نفسها</a>':''}</span></div>
   <p class="small text-muted mb-2">كل أصل يمر بالمراحل بالترتيب. لكل مرحلة في هذا المشروع مسؤول: حسب المسار، أو أشخاص محددون للمشروع كله، أو الشخص المحدد لكل مبنى في خطة الحصر. تغيير المسؤول يسري فوراً على كل ما ينتظر في تلك المرحلة، ويُسجَّل بسببه. مدير النظام يستطيع الاعتماد في أي مرحلة.</p>
   <div class="v100-flow" data-kpi="v100" data-val="${S2.map(s=>s.src+':'+s.pending).join(',')}">${S2.map((s,i)=>`${i?'<div class="v100-ar">←</div>':''}<div class="v100-st ${s.set?'':'def'}" data-v100s="${esc(s.id)}">
     <div><span class="v100-no">${i+1}</span><b>${esc(s.name||s.id)}</b>${i===S2.length-1?' <span class="v99-chip all">النهائية</span>':''}</div>
     <div class="v100-src"><b>المسؤول:</b> ${esc(SRC100[s.src]||s.src)}${s.set?'':' <small class="text-muted">(الافتراضي)</small>'}</div>
     <div class="v100-ppl">${ppl100(s)}</div>
     ${s.missing?`<div class="v100-warn">⚠️ ${s.missing} مبنى بلا ${ROLE100[s.src]} في الخطة — يعتمدها حسب المسار</div>`:''}
     <div class="v100-pend mt-2">بانتظار هذه المرحلة: <b>${s.pending}</b> ${s.pending?`<a href="#admin/approvals?state=pending" class="small">عرض</a>`:''}</div>
     ${d.can?`<div class="mt-2 d-flex gap-1 flex-wrap"><button class="btn btn-sm btn-outline-primary" data-v100e="${esc(s.id)}">✏️ تعديل المسؤول</button>${ROLE100[s.src]?`<button class="btn btn-sm btn-outline-secondary" data-v100w="${esc(s.id)}">🔁 استبدال شخص</button>`:''}</div>`:''}</div>`).join('')}</div>
   <div class="small mb-3"><b>${tot}</b> أصل بانتظار الاعتماد في هذا المشروع.</div>
   <details ${d.log.length?'':'hidden'}><summary>سجل تغييرات المسار (${d.log.length})</summary><table class="table table-sm mt-2"><thead><tr><th>الوقت</th><th>بواسطة</th><th>المرحلة</th><th>التغيير</th><th>السبب</th></tr></thead><tbody>
    ${d.log.map(l=>`<tr><td class="text-nowrap">${esc(fmtDT(l.at))}</td><td>${esc(l.actor||'—')}</td><td>${esc((S2.find(s=>s.id===l.stage_id)||{}).name||l.stage_id)}</td><td>${esc(lg100(l.before_data))} ← ${esc(l.action==='reset'?'الافتراضي':lg100(l.after_data))}</td><td>${esc(l.reason)}</td></tr>`).join('')}</tbody></table></details>`;
  bind();$$('[data-v100e]').forEach(b=>b.onclick=()=>edit100(S2.find(s=>s.id===b.dataset.v100e)));$$('[data-v100w]').forEach(b=>b.onclick=()=>swap100(S2.find(s=>s.id===b.dataset.v100w)))}
function lg100(x){if(!x)return 'الافتراضي';return x.src==='users'?'أشخاص: '+(x.users||[]).map(accName99).join('، '):(SRC100[x.src]||x.src)}
function ppl100(s){if(s.src==='users')return s.users.map(u=>`<span>${esc(accName99(u))}</span>`).join('');
  if(ROLE100[s.src])return s.people.length?s.people.slice(0,8).map(u=>`<span>${esc(accName99(u))}</span>`).join('')+(s.people.length>8?` <small>+${s.people.length-8}</small>`:''):'<small class="text-muted">لم يُحدَّد أحد في الخطة بعد</small>';
  return [...(s.roles||[]).map(r=>`<span>${esc(ROLE_L[r]||r)}</span>`),...(s.path_users||[]).map(u=>`<span>${esc(accName99(u))}</span>`)].join('')||'<small class="text-muted">—</small>'}
function edit100(s){const d=dlg99('مسؤول المرحلة: '+esc(s.name),`<div class="mb-2">${Object.entries(SRC100).map(([k,l])=>`<label class="d-block"><input type="radio" name="v100src" value="${k}" ${s.src===k?'checked':''}> ${esc(l)}</label>`).join('')}</div>
   <div id="v100U" ${s.src==='users'?'':'hidden'}><input class="form-control form-control-sm mb-1" id="v100Q" placeholder="بحث عن شخص…"><div class="v100-pl">${acc99().map(a=>`<label class="d-block" data-n="${esc(n99(a.name+' '+(a.email||'')))}"><input type="checkbox" data-v100u="${esc(a.id)}" ${s.users.includes(a.id)?'checked':''}> ${esc(a.name)} <small class="text-muted">· ${esc(a.sub)}</small></label>`).join('')}</div></div>
   <label class="form-label mt-2">السبب (إلزامي)</label><input class="form-control" id="v100R" placeholder="مثل: تغيير المعتمد بقرار إدارة المشروع">
   <div class="small text-muted mt-2">يسري على كل الأصول المنتظرة في هذه المرحلة بهذا المشروع فوراً، دون إعادة الاعتماد من البداية.</div><div id="v100M" class="text-danger mt-2"></div>`,
   `${s.set?'<button class="btn btn-outline-secondary" id="v100Def">↩️ الافتراضي</button>':''}<button class="btn btn-primary" id="v100Go">حفظ</button>`);
  d.id='v100dlg';d.querySelectorAll('[name=v100src]').forEach(r=>r.onchange=()=>{$('#v100U').hidden=r.value!=='users'||!r.checked});
  $('#v100Q').oninput=e=>{const q=n99(e.target.value);d.querySelectorAll('[data-n]').forEach(l=>l.style.setProperty('display',!q||l.dataset.n.includes(q)?'block':'none','important'))};
  const send=async set=>{try{await rpc99('nv_appr_route_set',{p_project:pkey99(),p_stage:s.id,p_set:set,p_revision:V100.d.revision,p_reason:$('#v100R').value});d.close();toast('تم تغيير مسؤول المرحلة.');R100.at=0;load100()}
    catch(e){const m=String(e.message||'');$('#v100M').textContent=/reason required/.test(m)?'اكتب السبب.':/choose 1/.test(m)?'اختر شخصاً واحداً على الأقل.':/CONFLICT/.test(m)?'غيّر شخص آخر المسار الآن — أعد الفتح.':err99(e)}};
  $('#v100Go').onclick=()=>{const src=(d.querySelector('[name=v100src]:checked')||{}).value;send(src==='users'?{src,users:[...d.querySelectorAll('[data-v100u]:checked')].map(x=>x.dataset.v100u)}:{src})};
  if($('#v100Def'))$('#v100Def').onclick=()=>send(null)}
function swap100(s){const role=s.src,cur=s.people||[];
  const d=dlg99(`استبدال ${ROLE100[role]} في كل مباني المشروع`,`<div class="row g-2"><div class="col-md-6"><label class="form-label">من</label><select class="form-select" id="w100f">${cur.map(u=>`<option value="${esc(u)}">${esc(accName99(u))}</option>`).join('')}<option value="">(المباني التي بلا ${ROLE100[role]})</option></select></div>
   <div class="col-md-6"><label class="form-label">إلى</label><select class="form-select" id="w100t">${acc99().map(a=>`<option value="${esc(a.id)}">${esc(a.name)} · ${esc(a.sub)}</option>`).join('')}</select></div>
   <div class="col-12"><label class="form-label">السبب</label><input class="form-control" id="w100r" placeholder="إجازة، نقل، إعادة توزيع…"></div></div>
   <div class="small text-muted mt-2">يتغيّر الشخص في خطة الحصر لكل مبنى كان مسنداً إليه، وتنتقل إليه الأصول المنتظرة في هذه المرحلة.</div><div id="w100M" class="text-danger mt-2"></div>`,`<button class="btn btn-primary" id="w100Go">استبدال</button>`);
  $('#w100Go').onclick=async()=>{try{const x=await rpc99('nv_survey_role_swap',{p_project:pkey99(),p_role:role,p_from:$('#w100f').value||null,p_to:$('#w100t').value,p_reason:$('#w100r').value});d.close();toast(`تغيّر ${ROLE100[role]} في ${x.changed} مبنى.`);V99.data=null;R100.at=0;load100()}
    catch(e){const m=String(e.message||'');$('#w100M').textContent=/reason required/.test(m)?'اكتب السبب.':/unknown account/.test(m)?'اختر شخصاً مختلفاً.':err99(e)}}}
</script>
