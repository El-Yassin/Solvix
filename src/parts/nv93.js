<style id="nv-nv93-css">
.ft93-b,.ft93-s{display:inline-block;margin-inline-start:6px;padding:0 7px;border-radius:999px;font-size:10.5px;font-weight:700;line-height:17px;vertical-align:middle;white-space:nowrap}
.ft93-b{background:#fef3c7;color:#92400e;border:1px solid #fcd34d}.ft93-s{background:#e0e7ff;color:#3730a3;border:1px solid #a5b4fc}
.ft93-ban{display:flex;gap:10px;align-items:flex-start;border-radius:12px;padding:10px 14px;margin-bottom:14px;font-size:13.5px}
.ft93-ban.beta{background:#fffbeb;border:1px solid #fcd34d;color:#78350f}.ft93-ban.soon{background:#eef2ff;border:1px solid #a5b4fc;color:#312e81}
#ft93Card .ft93-g{font-size:12px;font-weight:700;color:#64748b;background:#f8fafc}#ft93Card td{vertical-align:middle}
#ft93Card .btn-group .btn{min-width:74px}#ft93Card .def{font-size:11px;color:#94a3b8}
#ft93Card tr.ch td:first-child{border-inline-start:3px solid #2563eb}
/* hidden for everyone but the system Admin when a part is «coming soon» */
body.ft93-x-help #sp92Btn,body.ft93-x-help #sp92{display:none!important}
body.ft93-x-ai #ai55Btn,body.ft93-x-ai [data-ai55-open],body.ft93-x-ai #aiFill,body.ft93-x-ai #aiMsg{display:none!important}
body.ft93-x-scan #tag91{display:none!important}body.ft93-x-prelabels #pre91Card{display:none!important}
body.ft93-x-ocr #ocr{display:none!important}body.ft93-x-afields #xf93,body.ft93-x-afields #xf93v{display:none!important}
body.ft93-x-offline #o56Card,body.ft93-x-offline #o56Pick,body.ft93-x-offline #o56Ready,body.ft93-x-offline #o56Home{display:none!important}
body.ft93-x-recon [data-recon],body.ft93-x-recon #l44-new-recon{display:none!important}
/* trial parts carry a small «تجريبي» tag */
body.ft93-b-ocr #ocr::after,body.ft93-b-help #sp92Btn span::after,body.ft93-b-recon #l44-new-recon::after,body.ft93-b-afields #xf93 .xh b::after,body.ft93-b-scan #tag91::before,body.ft93-b-prelabels #pre91Card .card-title::after{content:'تجريبي';display:inline-block;margin-inline-start:6px;padding:0 7px;border-radius:999px;font-size:10.5px;font-weight:700;line-height:17px;background:#fef3c7;color:#92400e;border:1px solid #fcd34d;vertical-align:middle}
body.ft93-b-scan #tag91::before{margin-bottom:6px}
/* extra survey fields */
.xf93{border:1px dashed #93c5fd;background:#f8fbff;border-radius:14px;padding:14px 14px 4px}
.xf93 .xh{display:flex;align-items:center;gap:8px;margin-bottom:10px}.xf93 .xh b{font-size:15px;color:#1e3a8a}
.xf93 .xr{margin-bottom:12px}.xf93 .xr p{margin:4px 0 0;font-size:12px;color:#64748b}
#af93 .af{border:1px solid #e2e8f0;border-radius:12px;padding:12px;margin-bottom:10px;background:#fff}
#af93 .af.off{opacity:.6;background:#f8fafc}#af93 .af .hd{display:flex;align-items:center;gap:8px;margin-bottom:8px}
#af93 .af .hd .k{font-family:monospace;font-size:11px;color:#94a3b8}#af93 .af .hd .sp{flex:1}
#af93 .pv{border:1px dashed #cbd5e1;border-radius:10px;padding:8px 10px;background:#f8fafc;font-size:13px}
.lp58 .ft93-pb{display:inline-block;margin-inline-start:8px;padding:1px 9px;border-radius:999px;font-size:11.5px;font-weight:800;vertical-align:middle}
.lp58 .ft93-pb.s{background:#e0e7ff;color:#3730a3}.lp58 .ft93-pb.b{background:#fef3c7;color:#92400e}
</style>
<script id="nv-nv93">
/* NV93 — (1) the system Admin sets every part of the platform as launched («مُطلق»), trial («تجريبي») or coming soon («قريباً»):
   settings key «features» {key: on | beta | soon} (migration 071; only the system Admin may change it, the server checks).
   Trial parts show a «تجريبي» tag and a notice on their page; parts coming soon are hidden from everyone but the system Admin
   (nav items, pages, buttons). It is a display rule: data stays protected by the permissions as before.
   The public front page reads the site project's status (nv_public_settings) and tags the project types the same way.
   (2) extra survey fields: settings key «afields» {fields:[{k, l, en, d, t text|number|date|select|yesno, opts[], req, on}]},
   collected for every asset in the field form (a drop list for «select»), shown on the asset pages and added to the register export.
   Values are saved in nv_collections.xf {k: text}. Keys are never reused, so old values never move to another field. */
const FT93=[
  ['projects','المشاريع','pg'],['tasks','مهامي','pg'],['map','خريطة المباني','pg'],['inventory44','خطط الجرد والمطابقة والنقل','pg'],['live','المتابعة المباشرة','pg'],
  ['production','الإنتاج اليومي والغرف','pg'],['review','مراجعة الصور وملصقات QR','pg'],['quality','جودة البيانات','pg'],['exceptions','سجل تعذّر الوصول','pg'],
  ['approvals','اعتماد الجرد','pg'],['reports','التقارير','pg'],['analytics','تحليل الأصول','pg'],['portal','بوابة العميل','pg'],
  ['validation','مشاريع التدقيق (نوع مشروع)','fx'],['recon_proj','مشاريع المطابقة (نوع مشروع)','fx','soon'],['recon','جلسات المطابقة مع السجل','fx'],
  ['ai','المساعد الذكي','fx'],['help','زر المساعدة والدعم الفني','fx'],
  ['scan','ربط الأكواد الموجودة على الأصول','fd'],['prelabels','الملصقات المطبوعة مسبقاً','fd'],['ocr','قراءة لوحة البيانات بالكاميرا','fd'],
  ['offline','التنزيل للعمل دون اتصال','fd'],['afields','حقول الحصر الإضافية','fd']];
const FT93M=Object.fromEntries(FT93.map(x=>[x[0],x]));
const FT93G={pg:'صفحات المنصة',fx:'خصائص المنصة',fd:'أدوات المشرف الميداني'};
const FT93L={on:'مُطلق',beta:'تجريبي',soon:'قريباً'};
const ft93Def=k=>(FT93M[k]&&FT93M[k][3])||'on';
function ft93(k){const f=S.settings&&S.settings.features;const v=f&&typeof f==='object'?f[k]:null;return v==='on'||v==='beta'||v==='soon'?v:ft93Def(k)}
const ftSee93=()=>!(window.Cloud&&Cloud.on)||isSys();
const hidden93=k=>!!FT93M[k]&&ft93(k)==='soon'&&!ftSee93();
const badge93=k=>{const s=ft93(k);return s==='beta'?'<span class="ft93-b">تجريبي</span>':s==='soon'?'<span class="ft93-s">قريباً</span>':''};
window.ft93=ft93;window.hidden93=hidden93;
function ban93(k,st){const n=FT93M[k][1];return st==='beta'?`<div class="ft93-ban beta" data-ft93ban="beta"><i class="bi bi-flask"></i><div><b>«${esc(n)}» خاصية تجريبية.</b> قد تتغير طريقة عملها، ونرحب بملاحظاتك عبر «🛟 المساعدة».</div></div>`
  :`<div class="ft93-ban soon" data-ft93ban="soon"><i class="bi bi-hourglass-split"></i><div><b>«${esc(n)}» قريباً.</b> هذه الصفحة مخفية عن كل المستخدمين؛ تظهر لك لأنك مدير النظام. غيّر حالتها من «إدارة النظام» عند الإطلاق.</div></div>`}

/* nav items, pages and the parts sold per client (modOn) follow the status */
{const _n=navItem;navItem=function(href,icon,label){const k=key77(href),d=FT93M[k];if(d&&d[2]==='pg'){if(hidden93(k))return '';const b=badge93(k);if(b){const a=[...arguments];a[2]=(label||'')+b;return _n.apply(this,a)}}return _n.apply(this,arguments)}}
{const _a=adminShell;adminShell=function(active,title,content){let k=key77(location.hash);k=ALIAS77[k]||k;const d=FT93M[k];
  if(d&&d[2]==='pg'){const st=ft93(k);const a=[...arguments];
    if(st==='soon'&&!ftSee93()){a[2]=`<div hidden>${content||''}</div>`+emptyBox('bi-hourglass-split','هذه الصفحة قريباً','نعمل على إطلاق هذه الخاصية، وستظهر لك هنا فور إتاحتها.',`<a class="btn btn-primary" href="#admin">العودة</a>`).replace('class="','data-ft93soon class="');return _a.apply(this,a)}
    if(st!=='on'){a[2]=ban93(k,st)+(content||'');return _a.apply(this,a)}}
  return _a.apply(this,arguments)}}
{const _m=modOn;modOn=function(k){if(FT93M[k]&&hidden93(k))return false;return _m.apply(this,arguments)}}
/* buttons and blocks of the other parts: body classes (CSS above) */
function ft93Body(){const B=document.body;if(!B)return;for(const [k,,g] of FT93){if(g==='pg')continue;const s=ft93(k);B.classList.toggle('ft93-x-'+k,s==='soon'&&!ftSee93());B.classList.toggle('ft93-b-'+k,s==='beta')}}
addEventListener('hashchange',()=>setTimeout(ft93Body,30));setInterval(ft93Body,1500);setTimeout(ft93Body,300);
/* project types: validation / reconciliation can be opened or held back */
{const _f=p74Form;p74Form=function(p){const r=_f.apply(this,arguments);const sel=document.getElementById('pf_kind');if(!sel)return r;const cur=p&&p.kind;
  for(const [v,k] of [['validation','validation'],['reconciliation','recon_proj']]){const o=sel.querySelector(`option[value="${v}"]`);if(!o||cur===v)continue;const st=ft93(k),base=(P86_KIND&&P86_KIND[v])||o.textContent.split(' — ')[0];
    o.disabled=st==='soon';o.textContent=base+(st==='soon'?' — قريباً':st==='beta'?' (تجريبي)':'');o.dataset.ft93=st}
  return r}}

/* ---------- «إدارة النظام»: the status table (system Admin) ---------- */
function ft93Card(){const f=(S.settings&&S.settings.features)||{};let g='';
  const rows=FT93.map(([k,n,gr])=>{const s=ft93(k),h=gr!==g?`<tr class="ft93-g"><td colspan="3">${FT93G[gr]}</td></tr>`:'';g=gr;
    return h+`<tr data-ft93="${k}" class="${f[k]&&f[k]!==ft93Def(k)?'ch':''}"><td><b>${esc(n)}</b><div class="def">الافتراضي: ${FT93L[ft93Def(k)]}</div></td>
     <td><div class="btn-group btn-group-sm" role="group">${['on','beta','soon'].map(v=>`<input type="radio" class="btn-check" name="ft93_${k}" id="ft93_${k}_${v}" value="${v}" ${s===v?'checked':''}><label class="btn btn-outline-${v==='on'?'success':v==='beta'?'warning':'primary'}" for="ft93_${k}_${v}">${FT93L[v]}</label>`).join('')}</div></td></tr>`}).join('');
  return `<div class="card shadow-sm border-0 mb-3" id="ft93Card"><div class="card-header d-flex align-items-center flex-wrap gap-2"><h3 class="card-title mb-0"><i class="bi bi-toggles me-1"></i>حالة خصائص المنصة</h3>
   <span class="ms-auto small text-muted">«مُطلق» يعمل للجميع • «تجريبي» يعمل مع علامة تجريبي • «قريباً» مخفي عن الجميع عداك</span></div>
   <div class="card-body p-0 table-responsive"><table class="table table-sm mb-0"><tbody>${rows}</tbody></table></div>
   <div class="card-footer d-flex flex-wrap gap-2 align-items-center"><button class="btn btn-primary btn-sm" id="ft93Save"><i class="bi bi-check2 me-1"></i>حفظ الحالات</button><button class="btn btn-outline-secondary btn-sm" id="ft93Def">الرجوع للافتراضي</button>
   <a class="btn btn-outline-primary btn-sm ms-auto" href="#admin/asset-fields"><i class="bi bi-input-cursor-text me-1"></i>حقول الحصر الإضافية</a><span class="small text-danger w-100" id="ft93E"></span></div></div>`}
function ft93Err(e){const m=(e&&e.message)||String(e||'');return /unknown setting|invalid feature|invalid extra|schema cache/.test(m)?'قاعدة البيانات تحتاج ترقية: شغّل solvix_setup.sql المحدَّث (الترحيل 071) في Supabase ← SQL Editor.':/not allowed/.test(m)?'فقط مدير النظام يغيّر حالة الخصائص.':m}
function ft93Bind(){const C=$('#ft93Card');if(!C)return;
  C.querySelectorAll('input[type=radio]').forEach(x=>x.onchange=()=>{const tr=x.closest('tr');tr.classList.toggle('ch',x.value!==ft93Def(tr.dataset.ft93))});
  $('#ft93Def').onclick=()=>{C.querySelectorAll('tr[data-ft93]').forEach(tr=>{const v=ft93Def(tr.dataset.ft93);tr.querySelector(`input[value="${v}"]`).checked=true;tr.classList.remove('ch')})};
  $('#ft93Save').onclick=async()=>{const m={};C.querySelectorAll('tr[data-ft93]').forEach(tr=>{const k=tr.dataset.ft93,v=(tr.querySelector('input:checked')||{}).value;if(v&&v!==ft93Def(k))m[k]=v});
    const soon=Object.entries(m).filter(([,v])=>v==='soon').map(([k])=>FT93M[k][1]);if(soon.length&&!confirm(`ستُخفى عن كل المستخدمين (عداك): ${soon.join('، ')}. متابعة؟`))return;
    const old=S.settings.features;S.settings.features=m;await saveNow('settings');if(Cloud.on){Cloud.err=null;try{await Cloud.sync()}catch(e){Cloud.err=Cloud.err||e}}
    if(Cloud.on&&Cloud.err){S.settings.features=old;$('#ft93E').textContent='لم تُحفظ: '+ft93Err(Cloud.err);return}
    ft93Body();setAFlash(`تم حفظ حالة الخصائص: ${Object.keys(m).length?Object.entries(m).map(([k,v])=>FT93M[k][1]+' — '+FT93L[v]).join('، '):'كل الخصائص بحالتها الافتراضية'}.`);vSystem()}}
{const _v=vSystem;vSystem=async function(){const h=location.hash;const r=await _v.apply(this,arguments);if(location.hash!==h||!isSys())return r;const box=$('#sysBox');if(box&&!$('#ft93Card')){box.insertAdjacentHTML('afterbegin',ft93Card());ft93Bind()}return r}}

/* ---------- the public front page: tags on the project types ---------- */
let ft93Pub=null;
async function ft93Front(){if(!ft93Pub)ft93Pub=(async()=>{try{const r=await (await Cloud.sb()).rpc('nv_public_settings');return (r.data&&r.data.data&&r.data.data.features)||{}}catch(e){return {}}})();const f=await ft93Pub;
  const st=k=>{const v=f[k];return v==='on'||v==='beta'||v==='soon'?v:ft93Def(k)};
  for(const [pt,k] of [['validation','validation'],['reconciliation','recon_proj']]){const s=st(k);
    document.querySelectorAll(`.lp58 .pt[data-pt="${pt}"] h3, .lp58 .pt-strip a[data-pt="${pt}"] b, .lp58 .pt-pick [data-ptgo="${pt}"]`).forEach(el=>{const old=el.querySelector('.ft93-pb');if(old)old.remove();
      if(s!=='on')el.insertAdjacentHTML('beforeend',`<span class="ft93-pb ${s==='soon'?'s':'b'}" data-ft93pb="${s}">${FT93L[s]}</span>`)})}}
{const _h=vHome58;vHome58=function(){const r=_h.apply(this,arguments);try{if(window.Cloud&&Cloud.on)ft93Front()}catch(e){}return r}}

/* ---------- extra survey fields ---------- */
const AF93T={text:'نص',number:'رقم',date:'تاريخ',select:'قائمة منسدلة (Droplist)',yesno:'نعم / لا'};
const af93All=()=>{const a=S.settings&&S.settings.afields;return a&&Array.isArray(a.fields)?a.fields:[]};
const af93On=()=>hidden93('afields')?[]:af93All().filter(x=>x.on!==false);
window.af93On=af93On;
function af93Input(x,v,mode){const id='xf93_'+x.k,req=x.req?'required':'',cls=mode==='field'?INPUT:'form-control';const ph=x.t==='number'?'0':'';
  if(x.t==='select'||x.t==='yesno'){const o=x.t==='yesno'?['نعم','لا']:(x.opts||[]);return `<select id="${id}" data-xf="${esc(x.k)}" class="${mode==='field'?INPUT:'form-select'}" ${req}><option value="">${tx('اختر…','Select…')}</option>${o.map(t=>`<option ${String(v)===t?'selected':''}>${esc(t)}</option>`).join('')}${v&&!o.includes(String(v))?`<option selected>${esc(v)}</option>`:''}</select>`}
  return `<input id="${id}" data-xf="${esc(x.k)}" type="${x.t==='number'?'number':x.t==='date'?'date':'text'}" ${x.t==='number'?'step="any" inputmode="decimal"':'maxlength="200"'} value="${esc(v??'')}" placeholder="${ph}" class="${cls}" ${req}>`}
function af93Block(c,mode){const L=af93On();if(!L.length)return '';const xf=(c&&c.xf)||{};
  if(mode==='field')return `<div class="md:col-span-2 xf93" id="xf93" data-cid="${esc(c.id)}"><div class="xh"><b>📝 ${tx('بيانات إضافية لهذا المشروع','Extra data for this project')}</b></div>
    ${L.map(x=>`<div class="xr"><label for="xf93_${esc(x.k)}" class="block text-sm font-medium text-gray-700 mb-1">${esc(x.l)}${x.en?' / '+esc(x.en):''}${x.req?' <span class="text-red-500">*</span>':''}</label>${af93Input(x,xf[x.k],'field')}${x.d?`<p>${esc(x.d)}</p>`:''}</div>`).join('')}</div>`;
  return `<div class="col-12 mb-3 xf93" id="xf93" data-cid="${esc(c.id)}"><div class="xh"><b>📝 حقول الحصر الإضافية</b></div><div class="row">${L.map(x=>`<div class="col-md-6 xr"><label class="form-label" for="xf93_${esc(x.k)}">${esc(x.l)}${x.req?' <span class="text-danger">*</span>':''}</label>${af93Input(x,xf[x.k],'admin')}${x.d?`<p>${esc(x.d)}</p>`:''}</div>`).join('')}</div></div>`}
/* the form's own submit handler runs after this capture listener: the values are put on the record it saves */
document.addEventListener('submit',e=>{const f=e.target,b=f&&f.querySelector&&f.querySelector('#xf93');if(!b)return;if(![...b.querySelectorAll('[data-xf]')].every(i=>i.checkValidity()))return;const c=S.collections.find(x=>x.id===b.dataset.cid);if(!c)return;
  const xf=Object.assign({},c.xf&&typeof c.xf==='object'?c.xf:{});b.querySelectorAll('[data-xf]').forEach(i=>{const v=String(i.value||'').trim();if(v)xf[i.dataset.xf]=v;else delete xf[i.dataset.xf]});
  if(JSON.stringify(xf)!==JSON.stringify(c.xf||{}))c.xf=Object.keys(xf).length?xf:null},true);
{const _v=vAsset;vAsset=function(){const r=_v.apply(this,arguments);try{const c=curColl(),n=$('#a_notes');if(c&&n&&!$('#xf93')&&can('collect')){const h=af93Block(c,'field');if(h)n.closest('div').insertAdjacentHTML('beforebegin',h)}}catch(e){console.warn(e)}return r}}
{const _e=vCollectionEdit;vCollectionEdit=function(id){const r=_e.apply(this,arguments);try{const c=S.collections.find(x=>x.id===id),n=document.querySelector('#f textarea[name=notes]');if(c&&n&&!$('#xf93')){const h=af93Block(c,'admin');if(h)n.closest('.mb-3').insertAdjacentHTML('beforebegin',h)}}catch(e){console.warn(e)}return r}}
const af93Rows=c=>{const xf=(c&&c.xf)||{};return af93All().filter(x=>(x.on!==false&&!hidden93('afields'))||xf[x.k]).map(x=>[x.l,xf[x.k]]).filter(([,v])=>v!=null&&v!=='')};
{const _s=vCollectionShow;vCollectionShow=function(id){const r=_s.apply(this,arguments);try{const c=S.collections.find(x=>x.id===id),R=af93Rows(c);if(c&&R.length&&!$('#xf93v')){const t=[...document.querySelectorAll('.card-title')].find(x=>x.textContent.trim()==='معلومات إضافية');
  const card=`<div class="card mt-3" id="xf93v"><div class="card-header"><h3 class="card-title">📝 حقول الحصر الإضافية</h3></div><div class="card-body p-0"><table class="table table-sm mb-0">${R.map(([l,v])=>`<tr><th style="width:40%">${esc(l)}</th><td>${esc(v)}</td></tr>`).join('')}</table></div></div>`;
  if(t)t.closest('.card').insertAdjacentHTML('afterend',card)}}catch(e){console.warn(e)}return r}}
{const _c=vAssetCard;vAssetCard=function(c){const r=_c.apply(this,arguments);try{const R=af93Rows(c),kv=[...document.querySelectorAll('.nv-kv')].pop();if(R.length&&kv&&!$('#xf93v'))kv.insertAdjacentHTML('afterend',`<div id="xf93v">${R.map(([l,v])=>`<div class="nv-kv"><span>${esc(l)}</span><b>${esc(v)}</b></div>`).join('')}</div>`)}catch(e){console.warn(e)}return r}}
/* the register export (and every report built on it): one column per field, after the others */
{const _x=exportCols90;exportCols90=function(){const a=_x.apply(this,arguments);const F=af93All().filter(x=>x.on!==false||S.collections.some(c=>c.xf&&c.xf[x.k]));return F.length?[...a,...F.map(x=>[x.en||x.l,c=>(c.xf&&c.xf[x.k])||''])]:a}}

/* the settings tab «حقول الحصر الإضافية» (#admin/asset-fields) */
PAGE_META['asset-fields']=['bi-input-cursor-text','بيانات إضافية يجمعها فريق الحصر لكل أصل: اسمها ووصفها ونوعها (نص، رقم، تاريخ، قائمة منسدلة، نعم/لا)'];
let AF93=null;
function af93NextKey(L){let m=0;const take=k=>{const n=+String(k||'').replace(/^f/,'');if(n>m)m=n};L.forEach(x=>take(x.k));af93All().forEach(x=>take(x.k));for(const c of S.collections)if(c.xf)Object.keys(c.xf).forEach(take);return 'f'+(m+1)}
function af93Used(k){return S.collections.filter(c=>c.xf&&c.xf[k]).length}
function vAfields93(){const edit=can('settings');AF93=JSON.parse(JSON.stringify(af93All()));
  adminShell('asset-fields','حقول الحصر الإضافية',`${settingsTabs('asset-fields')}<div class="alert alert-info small"><i class="bi bi-info-circle me-1"></i>أضف أي بيانات يريد العميل جمعها لكل أصل أثناء الحصر (مثل: حالة الطلاء، رقم العقد، الجهة المشغّلة). تظهر للمشرف في نموذج الأصل في تطبيق الميدان، وفي صفحة الأصل بالمنصة، وتُضاف أعمدةً في تصدير السجل والتقارير. اختر «قائمة منسدلة» ليختار المشرف من قيم محددة.</div>
   ${hidden93('afields')||ft93('afields')==='soon'?'<div class="alert alert-warning small">حالة «حقول الحصر الإضافية» في «إدارة النظام»: قريباً — لا تظهر الحقول للمشرفين حتى تُطلق.</div>':''}
   <div id="af93">${''}</div>${edit?`<div class="d-flex flex-wrap gap-2 mt-2"><button class="btn btn-outline-primary" id="af93Add"><i class="bi bi-plus-lg me-1"></i>إضافة حقل</button><button class="btn btn-primary ms-auto" id="af93Save"><i class="bi bi-check2 me-1"></i>حفظ الحقول</button></div><div class="small text-danger mt-1" id="af93E"></div>`:''}`);
  af93Draw();if(!edit)return;
  $('#af93Add').onclick=()=>{AF93.push({k:af93NextKey(AF93),l:'',d:'',t:'text',req:false,on:true});af93Draw();const ins=$$('#af93 [data-af=l]');if(ins.length)ins[ins.length-1].focus()};
  $('#af93Save').onclick=af93Save}
function af93Draw(){const box=$('#af93');if(!box)return;const edit=can('settings');
  if(!AF93.length){box.innerHTML=emptyBox('bi-input-cursor-text','لا توجد حقول إضافية بعد',edit?'اضغط «➕ إضافة حقل» واكتب اسم البيان ووصفه، واختر نوعه.':'يضيفها من لديه صلاحية الإعدادات.');return}
  const dis=edit?'':'disabled';
  box.innerHTML=AF93.map((x,i)=>`<div class="af ${x.on===false?'off':''}" data-afi="${i}"><div class="hd"><span class="badge text-bg-light border">${i+1}</span><span class="k">${esc(x.k)}</span>${x.on===false?'<span class="badge text-bg-secondary">موقوف</span>':''}${x.req?'<span class="badge text-bg-danger">إلزامي</span>':''}<span class="sp"></span>
     ${edit?`<button class="btn btn-sm btn-light border" data-afm="-1" title="أعلى" ${i?'':'disabled'}>↑</button><button class="btn btn-sm btn-light border" data-afm="1" title="أسفل" ${i<AF93.length-1?'':'disabled'}>↓</button><button class="btn btn-sm btn-outline-danger" data-afx title="حذف">✕</button>`:''}</div>
    <div class="row g-2"><div class="col-md-4"><label class="form-label small mb-0">اسم البيان <span class="text-danger">*</span></label><input class="form-control" data-af="l" maxlength="60" value="${esc(x.l||'')}" ${dis} placeholder="مثال: حالة الطلاء"></div>
     <div class="col-md-3"><label class="form-label small mb-0">الاسم بالإنجليزية (لملف Excel)</label><input class="form-control" data-af="en" dir="ltr" maxlength="60" value="${esc(x.en||'')}" ${dis}></div>
     <div class="col-md-3"><label class="form-label small mb-0">النوع</label><select class="form-select" data-af="t" ${dis}>${Object.entries(AF93T).map(([v,l])=>`<option value="${v}" ${x.t===v?'selected':''}>${l}</option>`).join('')}</select></div>
     <div class="col-md-2 d-flex flex-column justify-content-end"><label class="form-check small mb-0"><input type="checkbox" class="form-check-input" data-af="req" ${x.req?'checked':''} ${dis}> إلزامي</label><label class="form-check small mb-0"><input type="checkbox" class="form-check-input" data-af="on" ${x.on!==false?'checked':''} ${dis}> مفعّل</label></div>
     <div class="col-md-${x.t==='select'?6:12}"><label class="form-label small mb-0">الوصف (يظهر للمشرف تحت الحقل)</label><textarea class="form-control" data-af="d" rows="2" maxlength="300" ${dis} placeholder="ماذا يكتب المشرف وكيف يتأكد منه">${esc(x.d||'')}</textarea></div>
     ${x.t==='select'?`<div class="col-md-6"><label class="form-label small mb-0">خيارات القائمة (خيار في كل سطر) <span class="text-danger">*</span></label><textarea class="form-control" data-af="opts" rows="3" ${dis} placeholder="جيد&#10;يحتاج صيانة&#10;تالف">${esc((x.opts||[]).join('\n'))}</textarea></div>`:''}
     <div class="col-12"><div class="pv"><span class="text-muted small">معاينة: </span><b>${esc(x.l||'…')}</b>${x.req?' <span class="text-danger">*</span>':''} ${af93Input(Object.assign({},x,{k:'pv'+i,req:false}),'','admin').replace('<input','<input disabled').replace('<select','<select disabled')}</div></div></div></div>`).join('');
  box.querySelectorAll('[data-af]').forEach(el=>{const i=+el.closest('[data-afi]').dataset.afi,k=el.dataset.af;el.onchange=el.oninput=()=>{const x=AF93[i];
    if(k==='req'||k==='on')x[k]=el.checked;else if(k==='opts')x.opts=el.value.split('\n').map(s=>s.trim()).filter(Boolean);else x[k]=el.value;if(k==='t'||k==='req'||k==='on'||(el.tagName==='SELECT'))af93Draw()}});
  box.querySelectorAll('[data-afm]').forEach(b=>b.onclick=()=>{const i=+b.closest('[data-afi]').dataset.afi,j=i+(+b.dataset.afm);[AF93[i],AF93[j]]=[AF93[j],AF93[i]];af93Draw()});
  box.querySelectorAll('[data-afx]').forEach(b=>b.onclick=()=>{const i=+b.closest('[data-afi]').dataset.afi,x=AF93[i],n=af93Used(x.k);
    if(n&&!confirm(`الحقل «${x.l}» له قيم على ${n} أصل. عند حذفه تبقى القيم محفوظة لكنها لا تظهر ولا تُصدَّر. الأفضل «إيقافه» بدل حذفه. حذف رغم ذلك؟`))return;if(!n&&!confirm(`حذف الحقل «${x.l||x.k}»؟`))return;AF93.splice(i,1);af93Draw()})}
async function af93Save(){const E=$('#af93E');E.textContent='';const L=AF93.map(x=>{const o={k:x.k,l:String(x.l||'').trim(),t:x.t||'text'};const en=String(x.en||'').trim(),d=String(x.d||'').trim();if(en)o.en=en;if(d)o.d=d;if(o.t==='select')o.opts=[...new Set((x.opts||[]).map(s=>String(s).trim()).filter(Boolean))].slice(0,50);if(x.req)o.req=true;o.on=x.on!==false;return o});
  const bad=L.findIndex(x=>!x.l);if(bad>=0)return E.textContent=`اكتب اسم الحقل رقم ${bad+1}.`;
  if(new Set(L.map(x=>norm(x.l))).size<L.length)return E.textContent='يوجد حقلان بنفس الاسم.';
  const so=L.find(x=>x.t==='select'&&!x.opts.length);if(so)return E.textContent=`أضف خيارات القائمة للحقل «${so.l}» (خيار في كل سطر).`;
  if(L.some(x=>x.l.length>60||(x.opts||[]).some(o=>o.length>60)))return E.textContent='الاسم وكل خيار 60 حرفاً بحد أقصى.';
  if(L.length>30)return E.textContent='الحد الأقصى 30 حقلاً.';
  const old=S.settings.afields;S.settings.afields={fields:L};await saveNow('settings');if(Cloud.on){Cloud.err=null;try{await Cloud.sync()}catch(e){Cloud.err=Cloud.err||e}}
  if(Cloud.on&&Cloud.err){S.settings.afields=old;E.textContent='لم تُحفظ: '+ft93Err(Cloud.err);return}
  setAFlash(L.length?`تم حفظ ${L.length} حقل إضافي — تظهر للمشرفين في نموذج الأصل.`:'تم حفظ الحقول (لا توجد حقول إضافية).');vAfields93()}
window.vAfields93=vAfields93;
</script>
