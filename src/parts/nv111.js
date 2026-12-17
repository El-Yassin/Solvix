<style id="nv-nv111">
.s111{background:var(--bs-body-bg);border:1px solid var(--bs-border-color);border-radius:16px;padding:14px 10px 10px;margin:8px 0 12px;box-shadow:0 2px 10px rgba(15,23,42,.04)}
.s111-tr{display:flex;align-items:flex-start;overflow-x:auto;padding:4px 2px 8px;scrollbar-width:thin}
.s111-s{flex:0 0 156px;text-align:center;position:relative;padding:0 6px}
.s111-s::before{content:'';position:absolute;top:17px;right:50%;width:100%;height:3px;background:#e2e8f0;z-index:0}
.s111-s:first-child::before{display:none}
.s111-s.done::before,.s111-s.cur::before,.s111-s.ret::before,.s111-s.late::before{background:#15803d}
.s111-c{position:relative;z-index:1;width:36px;height:36px;border-radius:50%;margin:0 auto 8px;display:flex;align-items:center;justify-content:center;font-weight:800;font-size:.9rem;background:#fff;border:2px solid #cbd5e1;color:#475569}
.s111-s.done .s111-c{background:#15803d;border-color:#15803d;color:#fff}
.s111-s.cur .s111-c,.s111-s.late .s111-c{border-color:#f59e0b;color:#b45309;box-shadow:0 0 0 4px #fef3c7}
.s111-s.ret .s111-c{border-color:#dc2626;color:#dc2626;box-shadow:0 0 0 4px #fee2e2}
.s111-n{font-weight:800;font-size:.84rem;color:var(--bs-emphasis-color);line-height:1.35;min-height:2.3em}
.s111-pp{margin-top:4px;display:flex;flex-direction:column;align-items:center;gap:3px}
.s111-p{font-size:.78rem;color:var(--bs-secondary-color);display:inline-flex;align-items:center;gap:3px;max-width:100%}
.s111-p.who{background:var(--bs-tertiary-bg);border-radius:999px;padding:1px 4px 1px 8px}
.s111-p.who b{font-weight:600;color:var(--bs-body-color);cursor:pointer;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;max-width:110px}
.s111-p.who.fixed b{cursor:default}
.s111-p .x{border:0;background:none;color:#dc2626;font-size:.8rem;padding:0 2px;line-height:1}
.s111-p.none{color:#94a3b8;font-size:.74rem}
.s111-src{font-size:.68rem;color:#7c3aed}
.s111-add{border:1px dashed #93c5fd;background:#eff6ff;color:#1d4ed8;border-radius:999px;width:26px;height:26px;font-weight:800;line-height:1;padding:0;margin-top:2px}
.s111-chip{display:inline-flex;align-items:center;gap:4px;margin-top:6px;font-size:.72rem;border-radius:999px;padding:2px 9px;background:var(--bs-tertiary-bg);color:var(--bs-secondary-color);border:0}
.s111-chip.cur{background:#fef3c7;color:#92400e}.s111-chip.late{background:#fee2e2;color:#991b1b}.s111-chip.ret{background:#fee2e2;color:#991b1b}
button.s111-chip{cursor:pointer}
.s111-pend{font-size:.7rem;color:#2563eb;margin-top:3px}
.s111-bar{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin-bottom:8px}
.s111-bar .seg{display:inline-flex;border:1px solid var(--bs-border-color);border-radius:999px;overflow:hidden}
.s111-bar .seg button{border:0;background:none;padding:4px 12px;font-size:.82rem;font-weight:700}.s111-bar .seg button.on{background:linear-gradient(90deg,#2563eb,#7c3aed);color:#fff}
details.s111-adv>summary{cursor:pointer;font-size:.85rem;color:var(--bs-secondary-color);margin:4px 0}
.sx36-card .b102-chain{display:none}
.sx36-card .s111{padding:10px 6px 6px;margin:8px 0}
#s111pk .pl{max-height:50vh;overflow:auto}#s111pk .pl button{display:block;width:100%;text-align:start;border:0;border-bottom:1px solid var(--bs-border-color);background:none;padding:7px 6px}
#s111pk .pl button:hover{background:var(--bs-tertiary-bg)}
</style>
<script id="nv-nv111">
/* NV111 — the approval cycle as one stepper (numbered circles; done ✓ green, current orange with the time left, late red),
   each stage with the people who approve it, «+» to add a person, × to remove, a click on a name to change him, and the stage deadline
   («المهلة», migration 083: nv_appr_days_all / nv_appr_days_set, default 2 days). Scope: the whole project (nv_appr_route_set) or
   one building (nv_bld_appr_set). The same stepper heads every card of «اعتماد الحصر» with the time each stage took. */
const D111={days:null,at:0,scope:'',bld:null,bldP:null};
const DEF111=2;
async function days111(force){if(!Cloud.on)return D111.days={};if(!force&&D111.days&&Date.now()-D111.at<6e4)return D111.days;
  try{D111.days=(await rpc99('nv_appr_days_all'))||{}}catch(e){D111.days=D111.days||{}}D111.at=Date.now();return D111.days}
const day111=(p,st)=>{const v=((D111.days||{})[p||'']||{})[st];return v==null?DEF111:+v};
function dur111(ms){ms=Math.max(0,ms);const h=Math.floor(ms/36e5),d=Math.floor(h/24),hh=h%24,m=Math.floor(ms/6e4);
  if(m<60)return Math.max(1,m)+' دقيقة';if(!d)return h+' ساعة';return d+' يوم'+(hh?' '+hh+' ساعة':'')}
const dayTxt111=n=>(n%1?n.toFixed(1):n)+' يوم';
// items: [{name, k: done|cur|late|ret|next, people:[{id,name,rm,ch}], fixed:'' (label of a rule), none, chip, ck, dchip (stage id when editable), add (stage id), pend}]
function step111(items,attr){return `<div class="s111" ${attr||''}><div class="s111-tr">${items.map((it,i)=>`<div class="s111-s ${it.k||'next'}" data-s111s="${esc(it.id||i)}">
  <div class="s111-c">${it.k==='done'?'✓':i+1}</div><div class="s111-n">${esc(it.name)}</div>
  <div class="s111-pp">${(it.people||[]).map(p=>`<span class="s111-p who ${p.rm||p.ch?'':'fixed'}" title="${esc(p.name)}"><b ${p.ch?`data-s111c="${esc(it.id)}|${esc(p.id)}"`:''}>${esc(p.name)}</b>${p.rm?`<button type="button" class="x" data-s111x="${esc(it.id)}|${esc(p.id)}" title="إلغاء ${esc(p.name)}">×</button>`:''}</span>`).join('')}
   ${!(it.people||[]).length?`<span class="s111-p none">${esc(it.none||'لا يوجد مستخدم بهذا الدور')}</span>`:''}${it.fixed?`<span class="s111-src">${esc(it.fixed)}</span>`:''}
   ${it.add?`<button type="button" class="s111-add" data-s111add="${esc(it.add)}" title="إضافة شخص يعتمد هذه المرحلة">+</button>`:''}</div>
  ${it.chip?(it.dchip?`<button type="button" class="s111-chip ${it.ck||''}" data-s111d="${esc(it.dchip)}" title="تعديل المهلة"><i class="bi bi-clock"></i> ${esc(it.chip)}</button>`:`<span class="s111-chip ${it.ck||''}"><i class="bi bi-clock"></i> ${esc(it.chip)}</span>`):''}
  ${it.pend?`<div class="s111-pend">بانتظارها: ${nf(it.pend)}</div>`:''}</div>`).join('')}</div></div>`}
window.step111=step111;
/* ---------- route tab ---------- */
(function(){const dr=window.draw100;if(typeof dr!=='function')return;window.draw100=draw100=function(){const r=dr.apply(this,arguments);try{deco111r()}catch(e){console.warn(e)}return r}})();
function deco111r(){const box=$('#v100'),d=V100.d;if(!box||!d||!d.stages||!d.stages.length)return;const flow=box.querySelector('.v100-flow');if(!flow||box.querySelector('#s111w'))return;
  const w=document.createElement('div');w.id='s111w';flow.before(w);
  const adv=document.createElement('details');adv.className='s111-adv';adv.innerHTML='<summary>⚙️ تفاصيل المراحل ومصادر المسؤولين (متقدم)</summary>';w.after(adv);adv.append(flow);
  const sel=pkey99();if(D111.bldP!==sel){D111.bldP=sel;D111.bld=null;D111.scope=''}
  days111().then(()=>{if(document.body.contains(w))draw111r()});if(D111.scope&&!D111.bld)bldLoad111();draw111r()}
async function bldLoad111(){try{D111.bld=await rpc99('nv_bld_appr_list',{p_project:pkey99()})}catch(e){D111.bld=[];D111.bldErr=/nv_bld|schema cache|Could not find/.test(e.message||'')?'شغّل الترحيل 077 لتحديد مسؤول خاص لمبنى.':err99(e)}if($('#s111w'))draw111r()}
function rule111(s){return s.src==='users'?'':s.src==='path'?'حسب الأدوار':ROLE100[s.src]?'من خطة الحصر ('+ROLE100[s.src]+')':''}
function people111(s,sid){// the people of a stage for the whole project, or for one building
  const roleP=()=>[...(s.roles||[]).map(r=>({id:'r:'+r,name:ROLE_L[r]||r})),...(s.path_users||[]).map(u=>({id:u,name:accName99(u)}))];
  if(sid){const o=(D111.bld||[]).find(x=>x.school===sid&&x.stage===s.id);if(o)return {own:true,list:o.users.map(u=>({id:u,name:accName99(u)}))};
    let list;if(s.src==='users')list=s.users.map(u=>({id:u,name:accName99(u)}));else if(ROLE100[s.src]){const p=(R100.plan||[]).find(x=>x.p===pkey99()&&x.s===sid)||{};list=p[s.src]?[{id:p[s.src],name:accName99(p[s.src])}]:[]}else list=roleP();
    return {own:false,list,rule:'حسب المشروع'+(rule111(s)?' — '+rule111(s):'')}}
  if(s.src==='users')return {own:true,list:s.users.map(u=>({id:u,name:accName99(u)}))};
  if(ROLE100[s.src])return {own:false,list:(s.people||[]).map(u=>({id:u,name:accName99(u)})),rule:rule111(s)};
  return {own:false,list:roleP(),rule:rule111(s)}}
function draw111r(){const w=$('#s111w'),d=V100.d;if(!w||!d)return;const B=sch99().slice().sort((a,b)=>String(a.name).localeCompare(String(b.name),'ar')),sid=D111.scope;
  const canP=!!d.can,canB=!!(window.can&&can('edit'))&&Cloud.on,canE=sid?canB:canP,pr=pkey99();
  const items=d.stages.map(s=>{const P=people111(s,sid),dd=day111(pr,s.id);
    return {id:s.id,name:s.name||s.id,k:'next',people:P.list.map(p=>({...p,rm:canE&&P.own,ch:canE&&!String(p.id).startsWith('r:')})),fixed:P.own?(sid?'خاص بهذا المبنى':''):P.rule,
      none:sid?'لا يوجد مسؤول لهذا المبنى':'لا يوجد مستخدم بهذا الدور',add:canE?s.id:'',chip:'المهلة '+dayTxt111(dd),dchip:canP&&Cloud.on?s.id:'',pend:sid?0:s.pending}});
  w.innerHTML=`<div class="s111-bar"><b>دورة اعتماد الحصر</b><span class="seg"><button type="button" data-s111sc="p" class="${sid?'':'on'}">المشروع كله</button><button type="button" data-s111sc="b" class="${sid?'on':''}">مبنى محدد</button></span>
   ${sid!==''?`<select class="form-select form-select-sm" id="s111b" style="max-width:280px">${B.map(s=>`<option value="${esc(s.id)}" ${s.id===sid?'selected':''}>${esc(s.name)}${s.ident?' — '+esc(s.ident):''}</option>`).join('')}</select>`:''}
   <span class="small text-muted">${sid?'من يعتمد أصول هذا المبنى فقط؛ «+» يضيف شخصاً خاصاً بالمبنى بدل قاعدة المشروع.':'«+» يضيف شخصاً يعتمد المرحلة، × يلغيه، والضغط على الاسم يغيّره.'}</span></div>
   ${sid&&!D111.bld?skel(80):step111(items,`data-kpi="s111" data-val="${esc(items.map(i=>i.people.length).join(','))}"`)}${D111.bldErr&&sid?`<div class="alert alert-warning py-1 small">${esc(D111.bldErr)}</div>`:''}`;
  w.querySelectorAll('[data-s111sc]').forEach(b=>b.onclick=()=>{if(b.dataset.s111sc==='p'){D111.scope='';draw111r()}else{D111.scope=(B[0]||{}).id||'';if(!D111.scope)return toast('لا توجد مبانٍ في هذا المشروع.');if(!D111.bld)bldLoad111();draw111r()}});
  const bs=w.querySelector('#s111b');if(bs)bs.onchange=()=>{D111.scope=bs.value;draw111r()};
  w.querySelectorAll('[data-s111add]').forEach(b=>b.onclick=()=>{const s=d.stages.find(x=>x.id===b.dataset.s111add);pick111('إضافة من يعتمد: '+s.name,people111(s,sid).own?people111(s,sid).list.map(p=>p.id):[],u=>change111(s,'add',u))});
  w.querySelectorAll('[data-s111x]').forEach(b=>b.onclick=()=>{const [st,u]=b.dataset.s111x.split('|'),s=d.stages.find(x=>x.id===st);if(!confirm(`إلغاء «${accName99(u)}» من اعتماد «${s.name}»؟`))return;change111(s,'rm',u)});
  w.querySelectorAll('[data-s111c]').forEach(b=>b.onclick=()=>{const [st,u]=b.dataset.s111c.split('|'),s=d.stages.find(x=>x.id===st);pick111(`تغيير «${accName99(u)}» في «${s.name}»`,[u],n=>change111(s,'swap',n,u))});
  w.querySelectorAll('[data-s111d]').forEach(b=>b.onclick=async()=>{const s=d.stages.find(x=>x.id===b.dataset.s111d),cur=day111(pr,s.id);
    const v=prompt(`مهلة مرحلة «${s.name}» بالأيام (0.5 إلى 60). اتركها فارغة للعودة إلى ${DEF111} يوم:`,String(cur));if(v===null)return;const n=v.trim()===''?null:+String(v).replace(/[٠-٩]/g,x=>'٠١٢٣٤٥٦٧٨٩'.indexOf(x)).replace('٫','.');
    if(n!=null&&!(n>=0.5&&n<=60))return toast('المهلة من نصف يوم إلى 60 يوماً.');
    try{await rpc99('nv_appr_days_set',{p_project:pr,p_stage:s.id,p_days:n,p_reason:'تعديل مهلة المرحلة'});await days111(true);draw111r();toast('حُفظت المهلة.')}
    catch(e){toast(/nv_appr_days|schema cache|Could not find/.test(e.message||'')?'شغّل الترحيل 083 في قاعدة المشروع.':err99(e),6000)}})}
// person picker: search over the project's accounts
function pick111(title,exclude,done){const L=acc99().filter(a=>!exclude.includes(a.id));
  const d=dlg99(title,`<input class="form-control form-control-sm mb-2" id="s111q" placeholder="بحث بالاسم أو البريد أو الرقم…"><div class="pl" id="s111L">${L.map(a=>`<button type="button" data-s111u="${esc(a.id)}" data-n="${esc(n99(a.name+' '+(a.email||'')+' '+(a.num||'')))}"><b>${esc(a.name)}</b> <small class="text-muted">· ${esc(a.sub)}</small></button>`).join('')||'<div class="text-muted small p-2">لا يوجد حسابات أخرى — أضف المستخدم أولاً من صفحة المستخدمين.</div>'}</div>`,'');d.id='s111pk';
  $('#s111q').oninput=e=>{const q=n99(e.target.value);d.querySelectorAll('[data-s111u]').forEach(b=>b.style.display=!q||b.dataset.n.includes(q)?'':'none')};setTimeout(()=>$('#s111q')&&$('#s111q').focus(),50);
  d.querySelectorAll('[data-s111u]').forEach(b=>b.onclick=()=>{d.close();done(b.dataset.s111u)})}
async function change111(s,op,u,old){const sid=D111.scope,P=people111(s,sid),cur=P.own?P.list.map(p=>p.id).filter(x=>!String(x).startsWith('r:')):[];
  if(op==='add'&&!P.own&&P.list.length&&!confirm(`«${s.name}» يعتمدها الآن: ${P.rule||'حسب المسار'}.\nبإضافة «${accName99(u)}» تصبح المرحلة ${sid?'لهذا المبنى':'في المشروع كله'} لأشخاص محددين تختارهم أنت. متابعة؟`))return;
  let next=op==='add'?[...cur,u]:op==='rm'?cur.filter(x=>x!==u):cur.map(x=>x===old?u:x);next=[...new Set(next)];
  if(op==='rm'&&!next.length&&!confirm(sid?'لن يبقى مسؤول خاص بهذا المبنى في هذه المرحلة؛ تعود لقاعدة المشروع. متابعة؟':'لن يبقى أحد محدد في هذه المرحلة؛ تعود للمسؤول الافتراضي حسب المسار. متابعة؟'))return;
  if(next.length>20)return toast('20 شخصاً كحد أقصى في المرحلة.');
  const reason=op==='add'?'إضافة '+accName99(u)+' للاعتماد':op==='rm'?'إلغاء '+accName99(u)+' من الاعتماد':'تغيير '+accName99(old)+' إلى '+accName99(u);
  try{if(sid){await rpc99('nv_bld_appr_set',{p_project:pkey99(),p_school:sid,p_stage:s.id,p_users:next.length?next:null,p_reason:reason});D111.bld=null;await bldLoad111()}
    else{await rpc99('nv_appr_route_set',{p_project:pkey99(),p_stage:s.id,p_set:next.length?{src:'users',users:next}:null,p_revision:V100.d.revision,p_reason:reason});R100.at=0;await load100()}
    toast('تم.')}
  catch(e){const m=String(e.message||'');toast(/CONFLICT/.test(m)?'غيّر شخص آخر المسار الآن — أعد فتح الصفحة.':/unknown account/.test(m)?'هذا الحساب غير مفعّل.':err99(e),6000)}}
/* ---------- approvals page: the stepper on every card, with the time of each stage ---------- */
(function(){const va=window.vApprovals;if(typeof va!=='function')return;window.vApprovals=vApprovals=async function(){const res=await va.apply(this,arguments);try{deco111a()}catch(e){console.warn(e)}return res}})();
async function deco111a(){const cards=$$('.sx36-card [data-b102]');if(!cards.length)return;await days111();
  const ids=cards.map(c=>c.dataset.b102),ev={};
  if(Cloud.on)try{const r=await (await Cloud.sb()).from('nv_approval_events').select('asset_id,at,action,stage_index').in('asset_id',ids.slice(0,200)).order('id',{ascending:true}).limit(3000);
    for(const e of (r.data||[]))(ev[e.asset_id]=ev[e.asset_id]||[]).push(e)}catch(e){}
  const paths=new Map((S.approval_paths||[]).map(p=>[p.id,p])),runs=new Map((S.approvals||[]).map(r=>[r.asset_id,r])),now=Date.now();
  for(const ch of cards){const card=ch.closest('.sx36-card');if(!card||card.querySelector('.s111'))continue;const r=runs.get(ch.dataset.b102),path=r&&paths.get(r.path_id);if(!r||!path)continue;
    const c=S.collections.find(x=>x.id===r.asset_id)||{},s=get('schools',c.school_id)||{},pr=c.project_id||s.project_id||'',E=ev[r.asset_id]||[],ap=r.status==='approved';
    const took={};E.forEach((e,i)=>{if(e.action==='approve'&&i)took[e.stage_index]=new Date(e.at)-new Date(E[i-1].at)});
    const items=path.stages.map((st,i)=>{const w=owner100({...r,stage_index:i},path),t=ownTxt102(w,st),dd=day111(pr,st.id);
      const k=ap||i<r.stage_index?'done':i===r.stage_index?(r.status==='returned'?'ret':'cur'):'next';let chip='المهلة '+dayTxt111(dd),ck='';
      if(k==='done'&&took[i]!=null)chip='استغرق '+dur111(took[i]);
      if(k==='cur'||k==='ret'){const since=new Date(r.updated_at||Date.now()).getTime(),left=since+dd*864e5-now;
        if(k==='ret'){chip='أُعيد منذ '+dur111(now-since);ck='ret'}else if(left>=0){chip='متبقٍ '+dur111(left);ck='cur'}else{chip='متأخر '+dur111(-left);ck='late'}}
      return {id:st.id,name:st.name,k:k==='cur'&&ck==='late'?'late':k,people:t&&t!=='—'?t.split('، ').map(n=>({id:n,name:n})):[],chip,ck}});
    ch.insertAdjacentHTML('beforebegin',step111(items,`data-s111a="${esc(r.asset_id)}" data-val="${ap?path.stages.length:r.stage_index},${esc(r.status)}"`))}}
</script>
