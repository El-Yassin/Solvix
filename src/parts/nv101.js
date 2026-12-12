<style id="nv-nv101-css">
#v100 .v101-add{display:flex;align-items:center;padding:0 4px}
#v100 .v101-add button{border:1px dashed #94a3b8;background:#fff;border-radius:50%;width:30px;height:30px;font-weight:700;color:#2563eb;line-height:1}
#v100 .v101-add button:hover{background:#eff6ff;border-color:#2563eb}
#v100 .v101-rm{position:absolute;top:8px;inset-inline-end:8px;border:1px solid #fecaca;background:#fff;color:#b91c1c;border-radius:50%;width:26px;height:26px;line-height:1;font-weight:700}
#v100 .v101-own{display:inline-block;border-radius:999px;padding:2px 10px;font-size:12px;font-weight:700}
#v100 .v101-own.y{background:#ede9fe;color:#5b21b6}#v100 .v101-own.n{background:#f1f5f9;color:#475569}
.v101-r{font-size:13px;margin-top:8px;padding:6px 10px;border-radius:10px;background:#f8fafc;border:1px solid #e2e8f0}
.v101-r a{text-decoration:none}.v101-r .s{display:inline-block;background:#e0e7ff;color:#3730a3;border-radius:999px;padding:1px 8px;margin:1px}
</style>
<script id="nv-nv101">
/* NV101 (migration 076): approval stages per project. On the route tab (NV100): «+» between / after the stages adds a stage, «−» removes
   one, ✏️ renames; the first change gives the project its own path (copy of the general one); «↩️ الرجوع للمسار العام» drops it.
   Waiting assets keep their stage; at a removed stage they go to the next one that exists (else the new last). The stages also show on
   every project card («المشاريع») and on the plan tab of «خطة الحصر». */
const V101={sum:null,at:0};
async function sum101(force){if(!Cloud.on)return null;if(!force&&V101.sum&&Date.now()-V101.at<6e4)return V101.sum;try{V101.sum=await rpc99('nv_appr_route_summary');V101.at=Date.now()}catch(e){V101.sum=null}return V101.sum}
function line101(pid,x){if(!x)return '';const n=x.stages.length;return `<div class="v101-r" data-v101r="${esc(pid)}"><b>✅ مسار الاعتماد:</b> ${x.stages.map((s,i)=>`<span class="s">${i+1}. ${esc(s.name)}${s.src!=='path'?' · '+esc({users:'أشخاص محددون',leader:'قائد الفريق',supervisor:'المشرف',approver:'معتمِد المبنى'}[s.src]||''):''}</span>`).join(' ← ')}
  <small class="text-muted">${x.own?'(مراحل خاصة بالمشروع)':'(المسار العام)'}</small> ${pid!==''?`<a href="#admin/survey?t=appr&p=${encodeURIComponent(pid)}">✏️ تعديل</a>`:''}</div>`}
function stages101(d){return d.stages.map(s=>({id:s.id,name:s.name,roles:s.roles||[],users:s.path_users||[]}))}
async function path101(st,reason,msg){try{const x=await rpc99('nv_project_path_set',{p_project:pkey99(),p_stages:st,p_reason:reason,p_base:V100.d.path.id});toast(msg+(x.moved?` — نُقل ${x.moved} أصل منتظر إلى المسار الجديد في نفس مرحلته.`:''),5000);R100.at=0;V101.at=0;load100();return true}
  catch(e){const m=String(e.message||'');toast(/reason required/.test(m)?'اكتب السبب.':/requires an owner/.test(m)?'لا بد أن يكون للمرحلة مسؤول.':/CONFLICT/.test(m)?'غيّر شخص آخر المسار الآن — أعدت التحميل.':/1 to 8/.test(m)?'المسار من مرحلة واحدة إلى 8 مراحل.':/choose 1/.test(m)?'اختر شخصاً واحداً على الأقل.':err99(e),5000);if(/CONFLICT/.test(m))load100();return false}}
function add101(pos){const d=dlg99('➕ إضافة مرحلة اعتماد للمشروع',`<label class="form-label">اسم المرحلة</label><input class="form-control mb-2" id="a101n" maxlength="120" placeholder="مثل: مراجعة الجودة">
   <b>المسؤول عنها</b>${Object.entries(SRC100).map(([k,l])=>`<label class="d-block"><input type="radio" name="a101s" value="${k}" ${k==='users'?'checked':''}> ${esc(l)}</label>`).join('')}
   <div id="a101R" hidden class="mt-1">${['owner','manager','coordinator','supervisor','auditor','leader'].map(r=>`<label class="me-3"><input type="checkbox" data-a101r="${r}"> ${esc(ROLE_L[r]||r)}</label>`).join('')}</div>
   <div id="a101U" class="mt-1"><input class="form-control form-control-sm mb-1" id="a101Q" placeholder="بحث عن شخص…"><div class="v100-pl" style="max-height:220px;overflow:auto;border:1px solid #e2e8f0;border-radius:10px;padding:6px 10px">${acc99().map(a=>`<label class="d-block" data-n="${esc(n99(a.name+' '+(a.email||'')))}"><input type="checkbox" data-a101u="${esc(a.id)}"> ${esc(a.name)} <small class="text-muted">· ${esc(a.sub)}</small></label>`).join('')}</div></div>
   <div id="a101P" hidden class="small text-muted mt-1">إن لم يُحدَّد الشخص لمبنى في خطة الحصر تبقى المرحلة لـ«مالك المشروع» و«مدير المشروع».</div>
   <label class="form-label mt-2">السبب (إلزامي)</label><input class="form-control" id="a101x">
   <div class="small text-muted mt-2">تُضاف المرحلة في الموضع ${pos+1}. الأصول المنتظرة تبقى في مراحلها؛ ومن يصل بعدها يمر بالمرحلة الجديدة.</div>`,`<button class="btn btn-primary" id="a101Go">إضافة</button>`);
  const sync=()=>{const v=(d.querySelector('[name=a101s]:checked')||{}).value;$('#a101R').hidden=v!=='path';$('#a101U').hidden=v!=='users';$('#a101P').hidden=!ROLE100[v]};
  d.querySelectorAll('[name=a101s]').forEach(r=>r.onchange=sync);sync();
  $('#a101Q').oninput=e=>{const q=n99(e.target.value);d.querySelectorAll('#a101U [data-n]').forEach(l=>l.style.setProperty('display',!q||l.dataset.n.includes(q)?'block':'none','important'))};
  $('#a101Go').onclick=async()=>{const name=$('#a101n').value.trim();if(!name)return toast('اكتب اسم المرحلة.');const src=d.querySelector('[name=a101s]:checked').value;
    const roles=src==='path'?[...d.querySelectorAll('[data-a101r]:checked')].map(x=>x.dataset.a101r):ROLE100[src]?['owner','manager']:[];
    if(src==='path'&&!roles.length)return toast('اختر دوراً واحداً على الأقل.');
    const st=stages101(V100.d);st.splice(pos,0,{id:'s'+Date.now().toString(36),name,roles,users:[],owner:src==='users'?{src,users:[...d.querySelectorAll('[data-a101u]:checked')].map(x=>x.dataset.a101u)}:{src}});
    if(await path101(st,$('#a101x').value,`أُضيفت مرحلة «${name}».`))d.close()}}
async function rm101(id){const d=V100.d,s=d.stages.find(x=>x.id===id);if(d.stages.length<2)return toast('لا بد من مرحلة واحدة على الأقل.');
  const i=d.stages.indexOf(s),nx=d.stages[i+1]||d.stages[i-1];
  const r=prompt(`حذف مرحلة «${s.name}» من مسار هذا المشروع؟\n${s.pending?`${s.pending} أصل ينتظر فيها سينتقل إلى «${nx.name}».\n`:''}اكتب السبب:`);if(r==null)return;
  await path101(stages101(d).filter(x=>x.id!==id),r,`حُذفت مرحلة «${s.name}».`)}
async function ren101(id){const d=V100.d,s=d.stages.find(x=>x.id===id);const n=prompt('الاسم الجديد للمرحلة:',s.name);if(!n||n.trim()===s.name)return;const r=prompt('السبب:');if(r==null)return;
  await path101(stages101(d).map(x=>x.id===id?{...x,name:n.trim()}:x),r,'تغيّر اسم المرحلة.')}
/* decorate the NV100 route tab after every draw */
(function(){const dr=window.draw100;if(typeof dr!=='function')return;window.draw100=draw100=function(){const r=dr.apply(this,arguments);try{deco101()}catch(e){console.warn(e)}return r}})();
function deco101(){const d=V100.d,box=$('#v100');if(!d||!box||!d.stages||!d.stages.length)return;const flow=box.querySelector('.v100-flow');if(!flow)return;
  const proj=pkey99()!=='',can=d.can&&proj;
  flow.insertAdjacentHTML('beforebegin',`<div class="mb-2 d-flex gap-2 align-items-center flex-wrap" id="v101Head"><span class="v101-own ${d.own?'y':'n'}">${d.own?'مراحل خاصة بهذا المشروع':'يتبع المسار العام'}</span>
    ${proj?'':'<small class="text-muted">المباني بلا مشروع تتبع المسار العام دائماً — تُعدَّل مراحله من «إعداد مسار الاعتماد».</small>'}
    ${can&&!d.own?'<small class="text-muted">أي إضافة أو حذف تنشئ نسخة خاصة بهذا المشروع من المسار العام، ولا تغيّر المشاريع الأخرى.</small>':''}
    ${can&&d.own?'<button class="btn btn-sm btn-outline-secondary" id="v101Reset">↩️ الرجوع للمسار العام</button>':''}</div>`);
  if(!can)return;
  const cards=[...flow.querySelectorAll('.v100-st')];
  cards.forEach((c,i)=>{if(cards.length>1)c.insertAdjacentHTML('afterbegin',`<button type="button" class="v101-rm" title="حذف المرحلة" data-v101rm="${esc(d.stages[i].id)}">−</button>`);
    const b=c.querySelector('.mt-2.d-flex');if(b)b.insertAdjacentHTML('beforeend',`<button class="btn btn-sm btn-outline-secondary" data-v101ren="${esc(d.stages[i].id)}">✏️ الاسم</button>`)});
  flow.insertAdjacentHTML('afterbegin',`<div class="v101-add"><button type="button" title="إضافة مرحلة أولى" data-v101add="0">+</button></div>`);
  cards.forEach((c,i)=>{const nx=c.nextElementSibling;const html=`<div class="v101-add"><button type="button" title="إضافة مرحلة هنا" data-v101add="${i+1}">+</button></div>`;
    if(nx&&nx.classList.contains('v100-ar'))nx.insertAdjacentHTML('afterend',html);else c.insertAdjacentHTML('afterend',html)});
  $$('[data-v101add]').forEach(b=>b.onclick=()=>add101(+b.dataset.v101add));$$('[data-v101rm]').forEach(b=>b.onclick=()=>rm101(b.dataset.v101rm));$$('[data-v101ren]').forEach(b=>b.onclick=()=>ren101(b.dataset.v101ren));
  if($('#v101Reset'))$('#v101Reset').onclick=async()=>{const r=prompt('الرجوع لمراحل المسار العام؟ الأصول المنتظرة تذهب لنفس المرحلة إن وُجدت فيه، وإلا لأول مرحلة.\nاكتب السبب:');if(r==null)return;
    try{const x=await rpc99('nv_project_path_reset',{p_project:pkey99(),p_reason:r});toast('رجع المشروع للمسار العام'+(x.moved?` — نُقل ${x.moved} أصل منتظر.`:'.'),5000);R100.at=0;V101.at=0;load100()}catch(e){toast(/reason required/.test(e.message)?'اكتب السبب.':err99(e),5000)}}}
/* ?p=<project> opens the route of that project */
(function(){const vr=window.vRoute100;if(typeof vr!=='function')return;window.vRoute100=vRoute100=function(){const m=location.hash.match(/[?&]p=([^&]+)/);if(m){const id=decodeURIComponent(m[1]);if(id==='none'||P74.get(id))V99.proj=id}return vr.apply(this,arguments)}})();
/* stages on every project card and on the plan tab */
{const _vp=vProjects74;vProjects74=async function(){const h=location.hash;const r=await _vp.apply(this,arguments);if(location.hash!==h||!Cloud.on)return r;
  const S1=await sum101();if(!S1)return r;$$('[data-p74card]').forEach(c=>{if(c.querySelector('[data-v101r]'))return;const id=c.dataset.p74card;const x=S1[id];if(x)c.insertAdjacentHTML('beforeend',line101(id,x))});return r}}
(function(){const dr=window.draw99;if(typeof dr!=='function')return;window.draw99=draw99=function(){const r=dr.apply(this,arguments);const v=$('#v99B');
  if(v&&Cloud.on&&!$('#v101Plan'))sum101().then(S1=>{const x=S1&&S1[pkey99()];const b=$('#v99B');if(x&&b&&!$('#v101Plan')){b.insertAdjacentHTML('afterbegin',`<div id="v101Plan" class="mb-2">${line101(pkey99(),x).replace(`href="#admin/survey?t=appr&p=${encodeURIComponent(pkey99())}"`,`href="#admin/survey?t=appr&p=${encodeURIComponent(V99.proj||'none')}"`)}</div>`)}});return r}})();
</script>
