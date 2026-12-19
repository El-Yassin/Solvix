<style id="nv-nv132-css">
/* NV132 — the customers' journey board (platform owner) */
.j132k{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin-bottom:12px}
.j132k .k{background:var(--bs-body-bg,#fff);border:1px solid #e2e8f0;border-radius:14px;padding:10px 14px}
.j132k .k b{display:block;font-size:1.45rem;font-weight:800;color:#0f172a;line-height:1.2}.j132k .k small{color:#64748b;font-weight:600}
.j132k .k.r b{color:#dc2626}
.j132bar{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-bottom:10px}
.j132b{display:flex;gap:10px;overflow-x:auto;padding-bottom:10px;scroll-snap-type:x proximity}
.j132c{flex:0 0 232px;scroll-snap-align:start;background:#f8fafc;border:1px solid #e2e8f0;border-radius:14px;display:flex;flex-direction:column;max-height:70vh}
.j132c>header{padding:10px 12px;border-bottom:1px solid #e2e8f0;cursor:pointer;border-radius:14px 14px 0 0;background:linear-gradient(90deg,rgba(14,165,233,.08),rgba(124,58,237,.08))}
.j132c>header b{font-weight:800;font-size:.9rem}.j132c>header .n{float:left;font-weight:800;background:#2563eb;color:#fff;border-radius:999px;padding:0 9px;font-size:.8rem}
.j132c>header small{display:block;color:#64748b;font-size:.72rem;margin-top:2px}
.j132c .l{padding:8px;overflow-y:auto;display:flex;flex-direction:column;gap:7px}
.j132i{display:block;text-decoration:none;color:inherit;background:var(--bs-body-bg,#fff);border:1px solid #e2e8f0;border-inline-start:4px solid #94a3b8;border-radius:10px;padding:7px 9px;font-size:.82rem}
.j132i:hover{border-color:#93c5fd;box-shadow:0 2px 8px rgba(37,99,235,.12)}
.j132i.g{border-inline-start-color:#16a34a}.j132i.y{border-inline-start-color:#f59e0b}.j132i.r{border-inline-start-color:#dc2626}
.j132i .t{display:flex;justify-content:space-between;gap:6px}.j132i .t b{font-weight:800}.j132i .d{color:#64748b;white-space:nowrap}
.j132i.r .d{color:#dc2626;font-weight:700}.j132i .s{color:#475569;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.j132i .p{height:4px;background:#e2e8f0;border-radius:4px;margin-top:5px;overflow:hidden}.j132i .p i{display:block;height:100%;background:#16a34a}
.j132c .e{color:#94a3b8;font-size:.8rem;text-align:center;padding:14px 4px}
/* the strip on «لوحة التحكم» */
#j132s{margin-bottom:14px}#j132s .card-body{padding:12px 14px}
#j132s .hd{display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-bottom:8px}#j132s .hd h4{font-size:.95rem;font-weight:800;margin:0}
.j132st{display:flex;gap:4px;overflow-x:auto;padding:7px 4px 2px}
.j132st a{flex:1 0 92px;text-decoration:none;color:inherit;text-align:center;background:#f8fafc;border:1px solid #e2e8f0;border-radius:10px;padding:6px 4px;position:relative}
.j132st a b{display:block;font-size:1.15rem;font-weight:800;color:#0f172a}.j132st a small{font-size:.7rem;color:#64748b;font-weight:600;display:block;line-height:1.25}
.j132st a.z b{color:#cbd5e1}.j132st a .lt{position:absolute;top:-6px;left:-4px;background:#dc2626;color:#fff;border-radius:999px;font-size:.66rem;font-weight:800;padding:0 6px}
.j132st a:hover{border-color:#93c5fd}
[data-bs-theme=dark] .j132c,[data-bs-theme=dark] .j132st a{background:#0f172a;border-color:#334155}
[data-bs-theme=dark] .j132k .k b,[data-bs-theme=dark] .j132st a b{color:#e2e8f0}
</style>
<script id="nv-nv132">
/* NV132 — «رحلة العملاء»: every price request and every client on one board of stages, from the first request to the
   handover, built from data the platform already records (requests, quotations, contracts, invoices, clients, usage).
   A full page (first item of the sales group) and a one-row strip on «لوحة التحكم» for the platform owner. */
const J132_ST=[
  ['lead','استفسار جديد','طلب تجربة أو اجتماع أو تواصل',2],
  ['contact','تم التواصل','متابعة قبل طلب السعر',5],
  ['req','طلب سعر','أرسل طلباً من الحاسبة',3],
  ['files','الملفات مكتملة','رفع الملفات المطلوبة',5],
  ['quote','عرض السعر','صدر عرض ولم يطلب بعد',7],
  ['order','العقد والطلب','بانتظار قبول العقد أو الدفع',7],
  ['paid','مدفوع','بانتظار اعتمادك',2],
  ['setup','الاعتماد والإنشاء','تجهيز مساحة العميل',3],
  ['trial','تجربة نشطة','مساحة مجانية مفعلة',0],
  ['trialexpired','تجربة منتهية','تحتاج تمديداً أو ترقية',0],
  ['start','بانتظار بدء العمل','جُهّزت المساحة ولا أصول بعد',7],
  ['work','العمل جارٍ','الحصر في الميدان',14],
  ['done','التسليم','انتهى العمل أو أُغلق',0],
  ['wonlead','تم التعاقد (استفسار)','حالة سجل الاستفسار، لا تعني إنشاء حساب',0],
  ['lost','غير مكتمل','غير مهتم أو طلب ملغى',0]];
const J132={data:null,at:0,late:false,q:''};
const j132Can=()=>!!(window.Cloud&&Cloud.on&&typeof platOn==='function'&&platOn()&&(typeof land58On!=='function'||land58On()||!SOLVIX_CFG.url));
window.j132Can=j132Can;
if(typeof PHREF84==='object')PHREF84['#admin/journey']='clients';
PAGE_META.journey=['bi-signpost-split','كل طلب وكل عميل في مرحلته الحالية — من أول استفسار حتى التسليم'];
const j132Days=x=>{const t=Date.parse(x||'');return isNaN(t)?null:Math.max(0,Math.floor((Date.now()-t)/864e5))};
/* one card per journey: a request until its client space exists, then the client */
function j132Build(reqs,clients,leads){const C=clients||[],R=reqs||[],out=[];const cById={};C.forEach(c=>cById[c.id]=c);
  const owned=new Set();
  for(const l of leads||[]){const st=({new:'lead',contacted:'contact',won:'wonlead',lost:'lost'})[l.status]||'lead';const at=st==='lead'?l.created_at:l.handled_at||l.created_at;
    out.push({k:'l',id:l.id,code:LEAD58_SOURCE[l.source]||LEAD58_SOURCE.site,name:l.company||l.name,st,at,days:j132Days(at),sub:l.name||'',href:'#admin/leads',q:l.id,created:l.created_at})}
  for(const r of R){if(r.status==='lost'||r.status==='cancelled'){out.push({k:'r',id:r.id,code:r.code,owner:r.owner_code,name:r.company||r.name,st:'lost',at:r.handled_at||r.created_at,days:j132Days(r.handled_at||r.created_at),sub:r.status==='cancelled'?'ملغى':'غير مهتم',href:'#admin/requests',q:r.code,created:r.created_at});continue;}
    const c=r.client_id&&cById[r.client_id];if(c&&c.provisioned_at&&!(c.plan==='trial'&&!r.provisioned_at)){owned.add(c.id);continue}
    let st,at;
    if(r.approved_at||r.linked_at){st='setup';at=r.approved_at||r.linked_at}
    else if(r.status==='paid'||r.paid_at){st='paid';at=r.paid_at}
    else if(r.status==='ordered'||r.ordered_at){st='order';at=r.ordered_at}
    else if(r.qt||r.status==='quoted'||r.status==='won'){st='quote';at=r.handled_at||r.ready_at||r.created_at}
    else if(r.ready_at){st='files';at=r.ready_at}
    else{st='req';at=r.created_at}
    if(c)owned.add(c.id);
    const sub=st==='order'?(r.inv&&r.inv.status!=='paid'?'فاتورة '+(r.inv.no||'')+' بانتظار الدفع':r.ct?'عقد '+(r.ct.no||'')+(r.ct.status==='accepted'?' مقبول':' بانتظار القبول'):''):
      st==='quote'&&r.qt?'عرض '+r.qt.no+' • '+pc132Money(r.qt.total):st==='req'?(r.status==='contacted'?'تم التواصل':'جديد'):'';
    out.push({k:'r',id:r.id,code:r.code,owner:r.owner_code,name:r.company||r.name,st,at,days:j132Days(at),sub,total:+r.total||0,created:r.created_at,paid:r.paid_at,href:'#admin/requests',q:r.code})}
  for(const c of C){if(owned.has(c.id)&&!c.provisioned_at)continue;if(c.status==='stopped'||c.status==='archived')continue;
    const u=c.usage||{},sch=+u.schools||0,done=+u.schools_done||0,as=+u.assets||0;let st,at,sub='',pct=null;
    if(!c.provisioned_at){st=c.contract&&c.contract.status!=='accepted'?'order':'setup';at=c.created_at;sub=c.contract?'عقد '+c.contract.no:''}
    else if(c.plan==='trial'&&(!c.stage||c.stage==='work')){const end=Date.parse(c.ends_at||'');st=Number.isFinite(end)&&end<=Date.now()?'trialexpired':'trial';at=st==='trialexpired'?c.ends_at:c.provisioned_at;sub=(st==='trialexpired'?'انتهت التجربة':Number.isFinite(end)?'متبقي '+Math.ceil((end-Date.now())/864e5)+' يوم':'لم يحدد تاريخ الانتهاء')+' • '+as+' أصل';}
    else if(c.stage==='view'||c.stage==='closed'||(sch>0&&done>=sch)){st='done';at=c.closed_at||u.last_asset||c.provisioned_at;sub=c.stage==='closed'?'مُغلق':c.stage==='view'?'عرض فقط':'اكتملت المباني'}
    else if(as>0){st='work';at=u.last_asset||u.last_seen||c.provisioned_at;pct=sch?Math.round(done/sch*100):null;sub=as.toLocaleString('en')+' أصل'+(sch?' • '+done+'/'+sch+' مبنى':'')}
    else{st='start';at=c.provisioned_at;sub=u.last_seen?'آخر دخول '+String(u.last_seen).slice(0,10):'لم يدخل أحد بعد'}
    out.push({k:'c',id:c.id,code:c.code||'',name:c.name,st,at,days:j132Days(at),sub,pct,href:'#admin/clients/'+c.id,created:c.created_at})}
  for(const x of out){const lim=(J132_ST.find(s=>s[0]===x.st)||[])[3]||0;x.lv=x.st==='trialexpired'?'r':!lim||x.days==null?'g':x.days>lim?'r':x.days>lim*.7?'y':'g'}
  return out}
const pc132Money=n=>typeof pc125Money==='function'?pc125Money(n)+' ر.س':String(n);
function j132Stats(L,reqs){const R=(reqs||[]).filter(r=>r.status!=='cancelled');const wk=R.filter(r=>j132Days(r.created_at)<=7).length;
  const paid=R.filter(r=>r.paid_at||r.status==='paid'||r.approved_at||r.linked_at);
  const conv=R.length?Math.round(paid.length/R.length*100):null;
  const dd=paid.map(r=>r.paid_at&&r.created_at?(Date.parse(r.paid_at)-Date.parse(r.created_at))/864e5:null).filter(x=>x!=null&&x>=0);
  const avg=dd.length?Math.round(dd.reduce((a,b)=>a+b,0)/dd.length):null;
  return {trialActive:L.filter(x=>x.st==='trial').length,trialExpired:L.filter(x=>x.st==='trialexpired').length,active:L.filter(x=>!['done','lost','wonlead','trialexpired'].includes(x.st)).length,wk,conv,avg,late:L.filter(x=>x.lv==='r').length}}
async function j132Load(force){if(!force&&J132.data&&Date.now()-J132.at<120000)return J132.data;
  const sb=await Cloud.sb();let reqs=null,clients=null,leads=null,err=[];
  try{const {data,error}=await sb.rpc('nv_requests_list',{p_days:365});if(error)throw error;reqs=data||[]}catch(e){err.push('طلبات الأسعار: '+(e.message||e))}
  try{const {data,error}=await sb.rpc('nv_clients_list');if(error)throw error;clients=data||[]}catch(e){err.push('العملاء: '+(e.message||e))}
  try{const {data,error}=await sb.rpc('nv_leads_list');if(error)throw error;leads=data||[]}catch(e){err.push('استفسارات العملاء: '+(e.message||e))}
  if(reqs===null&&clients===null&&leads===null)throw new Error(err.join(' — '));
  const L=j132Build(reqs,clients,leads);J132.data={L,reqs:reqs||[],clients:clients||[],err,S:j132Stats(L,reqs)};J132.at=Date.now();return J132.data}
function j132Card(x){const d=x.days==null?'':x.st==='work'?(x.days===0?'نشاط اليوم':'آخر نشاط قبل '+x.days+' ي'):x.days+' يوم';
  return `<a class="j132i ${x.lv}" href="${esc(x.href)}" data-j132i="${esc(x.k+':'+x.id)}" data-lv="${x.lv}" ${x.q?`data-q="${esc(x.q)}"`:''}><div class="t"><b>${esc(x.code||'—')}</b><span class="d">${x.lv==='r'?'⏰ ':''}${esc(d)}</span></div>
    <div class="s" title="${esc(x.name||'')}">${esc(x.name||'')}</div>${x.sub?`<div class="s small">${esc(x.sub)}</div>`:''}${x.pct!=null?`<div class="p"><i style="width:${x.pct}%"></i></div>`:''}</a>`}
function j132Draw(){const box=$('#j132');if(!box||!J132.data)return;const {L,S,err}=J132.data;const q=J132.q.trim().toLowerCase();
  const rows=L.filter(x=>(!J132.late||x.lv==='r')&&(!q||[x.code,x.owner,x.name,x.sub].join(' ').toLowerCase().includes(q)));
  box.innerHTML=`${err.length?`<div class="alert alert-warning py-2 small">تعذّر قراءة جزء من البيانات: ${esc(err.join(' — '))}</div>`:''}
   <div class="j132k" data-kpi="j132" data-val="${S.active},${S.wk},${S.conv==null?'':S.conv},${S.avg==null?'':S.avg},${S.late}">
    <div class="k"><b>${S.active}</b><small>رحلات جارية</small></div><div class="k"><b>${S.trialActive}</b><small>تجارب نشطة</small></div><div class="k ${S.trialExpired?'r':''}"><b>${S.trialExpired}</b><small>تجارب منتهية</small></div><div class="k"><b>${L.filter(x=>x.k==='l'&&['lead','contact'].includes(x.st)).length}</b><small>استفسارات قيد المتابعة</small></div><div class="k"><b>${S.wk}</b><small>طلبات أسعار هذا الأسبوع</small></div>
    <div class="k"><b>${S.conv==null?'—':S.conv+'%'}</b><small>من طلب السعر إلى الدفع</small></div><div class="k"><b>${S.avg==null?'—':S.avg}</b><small>متوسط الأيام حتى الدفع</small></div>
    <div class="k ${S.late?'r':''}"><b>${S.late}</b><small>متأخرون في مرحلتهم</small></div></div>
   <div class="j132bar"><input class="form-control" style="max-width:300px" id="j132q" placeholder="بحث: رمز، اسم، رقم طلب" value="${esc(J132.q)}">
    <button class="btn ${J132.late?'btn-danger':'btn-outline-danger'}" id="j132late">⏰ المتأخرون فقط (${S.late})</button>
    <button class="btn btn-outline-secondary" id="j132r"><i class="bi bi-arrow-clockwise"></i> تحديث</button>
    <button class="btn btn-outline-success" id="j132x"><i class="bi bi-file-earmark-excel"></i> Excel</button>
    <small class="text-muted ms-auto">🟢 في الوقت • 🟡 يقترب • 🔴 تأخر</small></div>
   <div class="j132b" data-j132b>${J132_ST.map(([k,l,h,lim])=>{const it=rows.filter(x=>x.st===k).sort((a,b)=>(b.days||0)-(a.days||0));
     return `<section class="j132c" data-j132c="${k}" data-n="${it.length}"><header data-j132h="${k}" title="${esc(h)}${lim?' — يُعدّ متأخراً بعد '+lim+' أيام':''}"><span class="n">${it.length}</span><b>${esc(l)}</b><small>${esc(h)}</small></header>
       <div class="l">${it.length?it.map(j132Card).join(''):'<div class="e">لا أحد هنا</div>'}</div></section>`}).join('')}</div>`;
  const qi=$('#j132q');qi.oninput=()=>{J132.q=qi.value;clearTimeout(j132Draw.t);j132Draw.t=setTimeout(()=>{j132Draw();const x=$('#j132q');x&&(x.focus(),x.setSelectionRange(x.value.length,x.value.length))},250)};
  $('#j132late').onclick=()=>{J132.late=!J132.late;j132Draw()};
  $('#j132r').onclick=async()=>{box.innerHTML=skel(300);try{await j132Load(true)}catch(e){box.innerHTML=`<div class="alert alert-danger">${esc(e.message)}</div>`;return}j132Draw()};
  $('#j132x').onclick=()=>j132Excel(rows);
  box.querySelectorAll('[data-j132h]').forEach(h=>h.onclick=()=>{const c=h.closest('.j132c');c.scrollIntoView({behavior:'smooth',inline:'start',block:'nearest'})});
  if(location.hash.includes('st=')){const k=(location.hash.match(/st=([a-z]+)/)||[])[1];const c=k&&box.querySelector(`[data-j132c="${k}"]`);if(c)setTimeout(()=>c.scrollIntoView({inline:'start',block:'nearest'}),50)}}
/* a request card opens the requests page filtered on its number */
document.addEventListener('click',e=>{const a=e.target.closest('.j132i[data-q]');if(!a)return;try{if(a.dataset.j132i.startsWith('l:')){L58.q=a.dataset.q;L58.st=''}else if(typeof RQ125==='object'){RQ125.q=a.dataset.q;RQ125.f=''}}catch(x){}});
async function j132Excel(rows){await needXLSX();const nm=k=>(J132_ST.find(s=>s[0]===k)||[])[1]||k;
  const ws=XLSX.utils.json_to_sheet(rows.map(x=>({'المرحلة':nm(x.st),'النوع':x.k==='r'?'طلب سعر':x.k==='l'?'استفسار':'عميل','الرمز':x.code,'رمز المالك':x.owner||x.code,'الاسم':x.name,'التفاصيل':x.sub||'','أيام في المرحلة':x.days,'الحالة':x.lv==='r'?'متأخر':x.lv==='y'?'يقترب':'في الوقت','نسبة المباني':x.pct==null?'':x.pct+'%','تاريخ البدء':String(x.created||'').slice(0,10)})));
  ws['!views']=[{RTL:true}];const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,ws,'رحلة العملاء');XLSX.writeFile(wb,'customer-journey.xlsx')}
async function vJourney132(){
  if(!j132Can())return adminShell('journey','رحلة العملاء',emptyBox('bi-eye-slash','هذه الصفحة لفريق المنصة فقط','تُفتح من حساب مالك المنصة على الموقع الرئيسي.',`<a class="btn btn-primary" href="#admin">العودة</a>`));
  const h=location.hash;adminShell('journey','رحلة العملاء',`<div id="j132">${skel(300)}</div>`);
  try{await j132Load()}catch(e){if(location.hash===h&&$('#j132'))$('#j132').innerHTML=`<div class="alert alert-danger">${esc(e.message)}</div>`;return}
  if(location.hash===h)j132Draw()}
window.vJourney132=vJourney132;
/* the strip on «لوحة التحكم» */
async function put132(){if(!/^admin\/?$/.test(routePath())||!j132Can())return;const h=$('.nv-ph');if(!h||$('#j132s'))return;
  h.insertAdjacentHTML('afterend',`<div class="card" id="j132s"><div class="card-body"><div class="hd"><h4>🧭 رحلة العملاء</h4><span data-j132sl></span><a class="btn btn-sm btn-outline-primary ms-auto" href="#admin/journey">افتح اللوحة ←</a></div><div data-j132sb>${skel(52)}</div></div></div>`);
  let D;try{D=await j132Load()}catch(e){const b=$('#j132s [data-j132sb]');if(b)b.innerHTML=`<small class="text-muted">تعذّر التحميل: ${esc(e.message)}</small>`;return}
  const b=$('#j132s [data-j132sb]'),sl=$('#j132s [data-j132sl]');if(!b)return;const L=D.L;
  b.innerHTML=`<div class="j132st" data-kpi="j132s" data-val="${J132_ST.map(([k])=>L.filter(x=>x.st===k).length).join(',')}">${J132_ST.map(([k,l])=>{const n=L.filter(x=>x.st===k).length,lt=L.filter(x=>x.st===k&&x.lv==='r').length;
    return `<a href="#admin/journey?st=${k}" class="${n?'':'z'}" data-j132st="${k}">${lt?`<span class="lt" title="متأخرون">${lt}</span>`:''}<b>${n}</b><small>${esc(l)}</small></a>`}).join('')}</div>`;
  if(sl)sl.innerHTML=D.S.late?`<span class="badge text-bg-danger">⏰ ${D.S.late} متأخر</span>`:`<span class="badge text-bg-success">لا تأخير</span>`}
{const _d=vDashboard;vDashboard=function(){const r=_d.apply(this,arguments);try{put132()}catch(e){}return r}}
</script>
