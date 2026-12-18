<style id="nv-nv120">
.u120 .cols{display:flex;align-items:flex-end;gap:6px;height:150px;padding:6px 2px 0;border-bottom:1px solid #e2e8f0}
.u120 .col{flex:1;min-width:0;display:flex;flex-direction:column;align-items:center;justify-content:flex-end;height:100%;position:relative}
.u120 .col i{display:block;width:70%;max-width:34px;background:#2563eb;border-radius:4px 4px 0 0;min-height:2px}
.u120 .col.none i{background:transparent;border:1px dashed #cbd5e1;height:6px}
.u120 .col b{font-size:.68rem;color:#334155;margin-bottom:2px;font-variant-numeric:tabular-nums}
.u120 .lbl{display:flex;gap:6px;padding:3px 2px 0}.u120 .lbl span{flex:1;min-width:0;text-align:center;font-size:.66rem;color:#64748b;white-space:nowrap;overflow:hidden}
.u120 .tabs{display:flex;gap:4px;flex-wrap:wrap}.u120 .tabs button{border:1px solid #cbd5e1;background:#fff;border-radius:999px;padding:1px 10px;font-size:.75rem}.u120 .tabs button.on{background:#2563eb;border-color:#2563eb;color:#fff}
[data-bs-theme=dark] .u120 .tabs button{background:transparent;color:inherit}
</style>
<script id="nv-nv120">
/* NV120 — the platform owner's dashboard as Excel, and a monthly usage chart per client.
   Migration 086 (provider) keeps one usage snapshot per client and month (nv_client_usage_hist, filled by a trigger whenever
   client-manager refreshes nv_clients.usage); nv_client_usage_hist(client | null, months) reads it. Numbers only, no client data. */
const U120={k:'assets'};
const U120_K=[['assets','الأصول المحصورة'],['assets_30','أصول آخر 30 يوماً'],['schools','المباني'],['schools_done','المباني المكتملة'],['active_7','نشطون 7 أيام'],['field','المُقيِّمون']];
async function hist120(client,months){try{const r=await (await Cloud.sb()).rpc('nv_client_usage_hist',{p_client:client||null,p_months:months||12});if(r.error)throw Error(r.error.message);return r.data||[]}catch(e){return {error:e.message}}}
function months120(n){const out=[],d=new Date();d.setDate(1);for(let i=n-1;i>=0;i--){const x=new Date(d.getFullYear(),d.getMonth()-i,1);out.push(x.getFullYear()+'-'+String(x.getMonth()+1).padStart(2,'0'))}return out}
const mLbl120=m=>new Date(m+'-01T00:00:00').toLocaleDateString('ar-SA-u-ca-gregory',{month:'short',year:'2-digit'});

/* ---- Excel of the owner dashboard: clients + monthly usage ---- */
async function xl120(list){const btn=$('#d75Xl');if(btn)btn.disabled=true;
  try{await needXLSX();const H=['العميل','الرمز','المسؤول','البريد','الباقة','الحالة','يبدأ','ينتهي','المباني','حد المباني','المكتملة','الأصول','حد الأصول','المُقيِّمون','حد المُقيِّمين','الإدارة','حد الإدارة','المشاريع','أصول 30 يوماً','نشطون 7 أيام','آخر أصل','آخر ظهور','الأجزاء','تنبيهات','آخر تحديث للاستخدام'];
    const lim=(c,k)=>{const u=c.usage||{},s=u.sub||{};const v=c['max_'+k]??s['max_'+k];return v==null||v===''?'':+v};
    const num=(u,k)=>u&&u[k]!=null?+u[k]:'';
    const rows=list.map(c=>{const u=c.usage||null;return [c.name||'',c.code||'',c.contact_name||'',c.email||'',PLAN_L[c.plan]||c.plan||'',({active:'مفعّل',contract:'بانتظار قبول العقد',pending:'قيد التجهيز'})[c.status]||c.status||'',c.starts_at?fmtYmd(c.starts_at):'',c.ends_at?fmtYmd(c.ends_at):'',
      num(u,'schools'),lim(c,'schools'),num(u,'schools_done'),num(u,'assets'),lim(c,'assets'),num(u,'field'),lim(c,'field'),num(u,'staff'),lim(c,'staff'),num(u,'projects'),num(u,'assets_30'),num(u,'active_7'),
      u&&u.last_asset?fmtYmd(u.last_asset):'',u&&u.last_seen?fmtYmd(u.last_seen):'',c.modules?Object.keys(MOD75).filter(k=>c.modules[k]).map(k=>MOD75[k]).join('، '):'كلها',
      (typeof d75Flags==='function'?d75Flags(c).map(f=>f[1]).join('، '):'')||'سليم',c.usage_at?ymdhms(c.usage_at):'']});
    const wb=XLSX.utils.book_new(),ws=XLSX.utils.aoa_to_sheet([H,...rows]);ws['!views']=[{RTL:true}];ws['!cols']=H.map((h,i)=>({wch:i<4?22:12}));ws['!autofilter']={ref:XLSX.utils.encode_range({s:{r:0,c:0},e:{r:rows.length,c:H.length-1}})};
    XLSX.utils.book_append_sheet(wb,ws,'العملاء');
    const h=await hist120(null,12);let note='';
    if(Array.isArray(h)){const nm=new Map(list.map(c=>[c.id,c.name]));const H2=['العميل','الشهر',...U120_K.map(k=>k[1]),'المشاريع','الإدارة','وقت القراءة'];
      const R2=h.map(x=>[nm.get(x.client_id)||x.client_id,x.month,...U120_K.map(([k])=>x[k]==null?'':+x[k]),x.projects==null?'':+x.projects,x.staff==null?'':+x.staff,x.at?ymdhms(x.at):'']);
      const w2=XLSX.utils.aoa_to_sheet([H2,...R2]);w2['!views']=[{RTL:true}];XLSX.utils.book_append_sheet(wb,w2,'الاستخدام الشهري')}else note=' (بدون الاستخدام الشهري: '+h.error+')';
    XLSX.writeFile(wb,`owner-dashboard-${new Date().toISOString().slice(0,10)}.xlsx`);toast('تم تنزيل ملف Excel'+note,note?7000:3000)}
  catch(e){toast(e.message,6000)}finally{if(btn)btn.disabled=false}}
if(typeof dash75==='function'){const _d=dash75;dash75=function(list){const h=_d.apply(this,arguments);
  return h.replace('<button type="button" class="btn btn-sm btn-outline-primary ms-auto" id="d75Refresh">','<button type="button" class="btn btn-sm btn-outline-success ms-auto" id="d75Xl" title="كل العملاء + الاستخدام الشهري"><i class="bi bi-file-earmark-excel me-1"></i>تصدير Excel</button><button type="button" class="btn btn-sm btn-outline-primary" id="d75Refresh">')}}
if(typeof bindDash75==='function'){const _b=bindDash75;bindDash75=function(list){const r=_b.apply(this,arguments);const x=$('#d75Xl');if(x)x.onclick=()=>xl120(list);return r}}

/* ---- monthly chart on the owner page (tab «المالك والتحكم») ---- */
function chart120(rows,k){const M=months120(12),by=new Map(rows.map(r=>[r.month,r])),vals=M.map(m=>{const r=by.get(m);return r&&r[k]!=null?+r[k]:null}),mx=Math.max(1,...vals.filter(v=>v!=null));
  const name=(U120_K.find(x=>x[0]===k)||[])[1]||k;
  return `<div class="cols" data-kpi="u120" data-val="${vals.map(v=>v==null?'':v).join(',')}">${M.map((m,i)=>{const v=vals[i];return v==null?`<div class="col none" title="${esc(mLbl120(m))}: لا توجد قراءة"><i></i></div>`
    :`<div class="col" title="${esc(mLbl120(m)+' — '+name+': '+nf(v))}"><b>${nf(v)}</b><i style="height:${Math.max(2,Math.round(v/mx*120))}px"></i></div>`}).join('')}</div>
   <div class="lbl">${M.map(m=>`<span>${esc(mLbl120(m))}</span>`).join('')}</div>`}
async function card120(c,box){if(box.querySelector('.u120'))return;const el=document.createElement('div');el.className='card mb-3 u120';el.dataset.u120=c.id;box.appendChild(el);
  el.innerHTML=`<div class="card-body">${skel(150)}</div>`;const h=await hist120(c.id,12);if(!document.body.contains(el))return;
  if(!Array.isArray(h)){el.innerHTML=`<div class="card-body small text-muted">📈 الاستخدام الشهري غير متاح: ${esc(/does not exist|Could not find/.test(h.error)?'شغّل ترقية 086 في مشروع المنصة.':h.error)}</div>`;return}
  const draw=()=>{const n=h.filter(r=>r[U120.k]!=null).length;
    el.innerHTML=`<div class="card-header d-flex flex-wrap gap-2 align-items-center"><h3 class="card-title mb-0 me-auto">📈 الاستخدام الشهري — ${esc((U120_K.find(x=>x[0]===U120.k)||[])[1])}</h3>
      <div class="tabs">${U120_K.map(([k,l])=>`<button type="button" class="${U120.k===k?'on':''}" data-u120k="${k}">${esc(l)}</button>`).join('')}</div></div>
      <div class="card-body">${h.length?chart120(h,U120.k):emptyBox('bi-graph-up','لا توجد قراءات بعد','تُحفظ قراءة كل شهر تلقائياً عند تحديث الاستخدام من لوحة المالك أو مع الفحص المجدول.')}
      <p class="small text-muted mb-0 mt-2">آخر قراءة في كل شهر من قاعدة العميل (أعداد فقط). ${n?`${nf(n)} شهر بقراءة من آخر 12 شهراً.`:''}</p></div>`;
    $$('[data-u120k]',el).forEach(b=>b.onclick=()=>{U120.k=b.dataset.u120k;draw()})};draw()}
if(typeof acc110==='function'){const _a=acc110;acc110=async function(c,box){const r=await _a.apply(this,arguments);try{if(document.body.contains(box))await card120(c,box)}catch(e){}return r}}
</script>
