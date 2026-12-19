<script id="nv-nv119">
/* NV119 — signed handover certificate. Once the client representative approves a building or a project (nv_signoffs, NV77),
   «🏅 شهادة التسليم» prints an A4 certificate: report logos (NV81), certificate number, the project / building, the numbers
   at approval time (snapshot) and now, who approved and when, his note, a verification code (SHA-256 of the sign-off record)
   with a QR, and three signature boxes. No SQL: it reads the sign-off list and the local data the page already has. */
let SO119=null;
{const _l=so77Load;so77Load=async function(){const r=await _l.apply(this,arguments);if(r&&!r.error)SO119=r;return r}}
const cert119No=x=>'HC-'+String(x.at||'').slice(0,4)+'-'+String(x.id||'').replace(/[^0-9a-z]/gi,'').slice(0,8).toUpperCase();
async function cert119Code(x){const t=[x.id,x.kind,x.ref,x.decision,x.at,x.by_name||'',JSON.stringify(x.snapshot||{})].join('|');
  try{const h=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(t));return [...new Uint8Array(h)].slice(0,8).map(b=>b.toString(16).padStart(2,'0')).join('').toUpperCase().replace(/(.{4})(?=.)/g,'$1-')}catch(e){return ''}}
function cert119Data(x){const sent=S.collections.filter(c=>c.submitted_at&&c.type_id);let L,p=null,s=null;
  if(x.kind==='project'){p=P74.get(x.ref);L=S.schools.filter(b=>b.status==='active'&&b.project_id===x.ref)}else{s=get('schools',x.ref);L=s?[s]:[];p=s&&s.project_id?P74.get(s.project_id):null}
  const ids=new Set(L.map(b=>b.id)),A=sent.filter(c=>ids.has(c.school_id)),q=c=>+c.quantity||1;
  const by=(f)=>{const m=new Map();A.forEach(c=>{const k=f(c)||'غير محدد';m.set(k,(m.get(k)||0)+q(c))});return [...m].sort((a,b)=>b[1]-a[1])};
  return {p,s,L,A,assets:A.reduce((n,c)=>n+q(c),0),rec:A.length,photo:A.filter(c=>c.asset_image).length,label:A.filter(c=>c.label_check==='ok'||c.tag_src).length,
    rooms:new Set(A.map(c=>c.school_id+'|'+(c.floor||'')+'|'+(c.room_number||''))).size,
    cat:by(c=>(get('categories',c.category_id)||{}).ar).slice(0,8),cond:by(c=>(get('conditions',c.condition_id)||{}).ar)}}
async function cert119(id){const x=((SO119&&SO119.rows)||[]).find(r=>r.id===id);if(!x||x.decision!=='approved')return toast('لا توجد شهادة: الاعتماد غير موجود.',4000);
  const w=window.open('','_blank');if(!w)return alert('اسمح للموقع بفتح النوافذ المنبثقة لعرض الشهادة.');w.document.write('<p style="font-family:Tahoma;padding:20px">جارٍ إعداد الشهادة…</p>');
  const d=cert119Data(x),sn=x.snapshot||{},no=cert119No(x),code=await cert119Code(x),tpl=(S.settings.tpl||{}).owner||{},sub=(window.Cloud&&Cloud.sub)||{};
  let qr='';try{await needQR();qr=qrSvg(['Solvix',no,x.kind==='project'?'project':'building',sn.name||x.ref,String(x.at||'').slice(0,10),x.by_name||'',code].join(' | '))}catch(e){}
  const dt=v=>v?new Date(v).toLocaleDateString('ar-SA-u-ca-gregory',{year:'numeric',month:'long',day:'numeric'}):'—';
  const kv=(l,v)=>`<div><span>${esc(l)}</span><b>${esc(v==null||v===''?'—':v)}</b></div>`;
  const what=x.kind==='project'?'المشروع':'المبنى',name=sn.name&&sn.name!==x.ref?sn.name:x.kind==='project'?(d.p?d.p.name:x.ref):(d.s?d.s.name:x.ref);
  const tbl=(t,rows)=>rows.length?`<section><h2>${esc(t)}</h2><table><tbody>${rows.map(([k,v])=>`<tr><td>${esc(k)}</td><td class="num">${nf(v)}</td></tr>`).join('')}</tbody></table></section>`:'';
  const html=`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc('شهادة تسليم '+no)}</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&display=swap">
<style>@page{size:A4 portrait;margin:10mm}*{box-sizing:border-box}body{margin:0;font-family:Cairo,Tahoma,sans-serif;color:#0f172a;font-size:11px;background:#fff}
.pg{max-width:190mm;margin:0 auto;padding:14px;border:3px double #1e3a8a;border-radius:6px;position:relative}
.hd{text-align:center;margin:6px 0 10px}.hd h1{margin:0;font-size:24px;color:#1e3a8a;letter-spacing:.5px}.hd .en{color:#64748b;font-size:12px;letter-spacing:2px}
.no{display:flex;justify-content:space-between;font-size:10.5px;color:#334155;border-top:1px solid #e2e8f0;border-bottom:1px solid #e2e8f0;padding:5px 2px;margin-bottom:10px}
.lead{font-size:12.5px;line-height:1.9;margin:8px 0 12px;text-align:justify}.lead b{color:#1e3a8a}
.g{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin:6px 0 10px}.g div{border:1px solid #e2e8f0;border-radius:8px;padding:5px 8px}.g span{display:block;color:#64748b;font-size:9.5px}.g b{font-size:13px}
h2{font-size:12px;color:#1e3a8a;margin:10px 0 4px}.two{display:grid;grid-template-columns:1fr 1fr;gap:12px}table{width:100%;border-collapse:collapse}td{border-bottom:1px solid #eef2f7;padding:3px 5px}
.num{text-align:left;direction:ltr;font-variant-numeric:tabular-nums}
.ap{display:flex;gap:12px;align-items:center;border:1px solid #bbf7d0;background:#f0fdf4;border-radius:10px;padding:8px 10px;margin:12px 0}.ap .qr{width:92px;flex:none}.ap .qr svg{width:92px;height:92px}
.ap .t{flex:1;line-height:1.8}.ap .ok{color:#15803d;font-weight:800;font-size:13px}.ap code{font-family:monospace;font-size:12px;background:#fff;border:1px solid #d1fae5;border-radius:4px;padding:1px 5px;direction:ltr;display:inline-block}
.sg{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-top:16px}.sg div{border-top:1.5px solid #334155;padding-top:4px;text-align:center;min-height:62px;font-size:10px;color:#334155}.sg div small{display:block;color:#94a3b8}
.foot{margin-top:10px;color:#94a3b8;font-size:9px;text-align:center}.np{position:fixed;top:10px;left:10px}.np button{font-family:inherit;padding:6px 14px;border:0;border-radius:8px;background:#2563eb;color:#fff;cursor:pointer}
@media print{.np{display:none}}</style></head><body>
<div class="np"><button onclick="print()">طباعة / حفظ PDF</button></div><div class="pg" data-c119="${esc(no)}">
${window.logosHtml81?logosHtml81({__p:d.p?d.p.id:''}):''}
<div class="hd"><h1>شهادة تسليم واعتماد ${what}</h1><div class="en">HANDOVER CERTIFICATE</div></div>
<div class="no"><span>رقم الشهادة: <b>${esc(no)}</b></span><span>تاريخ الاعتماد: <b>${esc(dt(x.at))}</b></span></div>
<p class="lead">نشهد بأن أعمال حصر وتوثيق الأصول في ${what} <b>${esc(name)}</b>${d.p&&x.kind!=='project'?` ضمن مشروع <b>${esc(d.p.code+' — '+d.p.name)}</b>`:''}${tpl.name||sub.customer?` لصالح <b>${esc(tpl.name||sub.customer)}</b>`:''} قد اكتملت، وقد اعتمد ممثل العميل تسليمها إلكترونياً عبر بوابة العميل في ${esc(appName())} بتاريخ <b>${esc(ymdhms(x.at))}</b>.</p>
<div class="g">${x.kind==='project'?kv('المشروع',d.p?d.p.code+' — '+d.p.name:name)+kv('عدد المباني',nf(sn.buildings||d.L.length))+kv('المباني المكتملة',nf(d.L.filter(b=>b.completed_at).length)):kv('المبنى',name)+kv('رقم المبنى',d.s&&d.s.ident)+kv('الرقم المرجعي',d.s&&d.s.moe)}
${x.kind!=='project'?kv('المدينة / الحي',d.s?[d.s.city,d.s.district].filter(Boolean).join(' — '):'')+kv('تاريخ اكتمال الحصر',d.s&&d.s.completed_at?dt(d.s.completed_at):'—')+kv('المشروع',d.p?d.p.code+' — '+d.p.name:'—'):''}
${kv('السجلات عند الاعتماد',sn.assets!=null?nf(sn.assets):'—')}${kv('السجلات حالياً',nf(d.rec))}${kv('الأصول (بالكميات)',nf(d.assets))}${kv('سجلات بصورة',nf(d.photo))}${kv('ملصقات مؤكدة',nf(d.label))}${kv('الغرف',nf(d.rooms))}</div>
<div class="two">${tbl('الأصول حسب الفئة',d.cat)}${tbl('الأصول حسب الحالة',d.cond)}</div>
<div class="ap"><div class="qr">${qr}</div><div class="t"><div class="ok">✔ معتمد إلكترونياً</div>
<div>اعتمده: <b>${esc(x.by_name||'ممثل العميل')}</b> — ${esc(ymdhms(x.at))}</div>${x.note?`<div>ملاحظة الاعتماد: ${esc(x.note)}</div>`:''}
<div>رمز التحقق: <code>${esc(code||'—')}</code></div><div style="color:#64748b;font-size:9.5px">رمز التحقق يُحسب من سجل الاعتماد في قاعدة البيانات؛ يمكن مطابقته بإعادة إصدار الشهادة من البوابة.</div></div></div>
<div class="sg"><div>ممثل العميل${tpl.rep?`<small>${esc(tpl.rep)}</small>`:''}</div><div>مدير المشروع</div><div>الاستشاري${tpl.consultant?`<small>${esc(tpl.consultant)}</small>`:''}</div></div>
<div class="foot">أُصدرت من ${esc(appName())} — ${esc(ymdhms(now()))}${sn.assets!=null&&sn.assets!==d.rec?' · تختلف السجلات الحالية عن عددها عند الاعتماد بسبب تعديلات لاحقة':''}</div></div>
<script>window.onload=()=>Promise.race([document.fonts?document.fonts.ready:null,new Promise(r=>setTimeout(r,2500))]).then(()=>setTimeout(()=>{if(!/[?&]noprint/.test(location.search))print()},300))<\/script></body></html>`;
  w.document.open();w.document.write(html);w.document.close()}
/* buttons on the portal: approved buildings / projects and the approved log rows */
{const _p=vPortal77;vPortal77=async function(){const r=await _p.apply(this,arguments);try{deco119()}catch(e){}return r}}
function deco119(){const box=$('#p77Box');if(!box||!SO119)return;const rows=SO119.rows||[];const btn=x=>`<button type="button" class="btn btn-sm btn-outline-success" data-c119="${esc(x.id)}" title="شهادة تسليم قابلة للطباعة">🏅 شهادة التسليم</button>`;
  $$('tr[data-p77b][data-st=approved]',box).forEach(tr=>{const x=so77Last(rows,'building',tr.dataset.p77b);const td=tr.lastElementChild;if(x&&x.decision==='approved'&&!td.querySelector('[data-c119]'))td.insertAdjacentHTML('beforeend',' '+btn(x))});
  $$('[data-p77p]',box).forEach(c=>{const id=c.dataset.p77p;if(!id)return;const x=so77Last(rows,'project',id),h=c.querySelector('.card-header');if(x&&x.decision==='approved'&&h&&!h.querySelector('[data-c119]'))h.insertAdjacentHTML('beforeend',btn(x))});
  const log=$('#p77Log');if(log){const tb=log.tBodies[0];[...tb.rows].forEach((tr,i)=>{const x=rows[i];if(x&&x.decision==='approved'&&!tr.querySelector('[data-c119]')){const td=document.createElement('td');td.innerHTML=btn(x);tr.appendChild(td)}else if(!tr.cells[6])tr.appendChild(document.createElement('td'))});const th=log.tHead.rows[0];if(th.cells.length<7)th.appendChild(document.createElement('th'))}
  $$('[data-c119]',box).forEach(b=>b.onclick=()=>cert119(b.dataset.c119))}
</script>
