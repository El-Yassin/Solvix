<style id="nv-nv68-css">
.r68 .r68-scope{background:var(--bs-body-bg);border:1px solid var(--bs-border-color);border-radius:14px;padding:12px 14px;margin-bottom:14px}
.r68 .r68-scope .row{--bs-gutter-x:.6rem;--bs-gutter-y:.5rem}
.r68 .r68-scope label{font-size:.78rem;color:var(--bs-secondary-color);display:block;margin-bottom:2px}
.r68 .r68-cnt{display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;margin-top:8px;font-size:.85rem}
.r68 .r68-cnt b{font-variant-numeric:tabular-nums}
.r68 .r68-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(310px,1fr));gap:12px;margin-bottom:14px}
.r68 .r68-card{background:var(--bs-body-bg);border:1px solid var(--bs-border-color);border-radius:14px;padding:12px 14px;display:flex;flex-direction:column;gap:6px;position:relative;overflow:hidden}
.r68 .r68-card:before{content:"";position:absolute;inset:0 0 auto 0;height:3px;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
.r68 .r68-card h3{font-size:1rem;margin:0;display:flex;gap:8px;align-items:center}
.r68 .r68-card h3 i{color:#2563eb;font-size:1.15rem}
.r68 .r68-card p{margin:0;color:var(--bs-secondary-color);font-size:.82rem}
.r68 .r68-card .r68-btns{display:flex;flex-wrap:wrap;gap:6px;margin-top:auto;padding-top:4px}
.r68 .r68-card .r68-btns .btn{font-size:.8rem}
.r68 .r68-card.big{grid-column:1/-1}
.r68 .r68-k{display:grid;grid-template-columns:repeat(auto-fill,minmax(130px,1fr));gap:8px;margin-bottom:10px}
.r68 .r68-k div{border:1px solid var(--bs-border-color);border-radius:10px;padding:6px 10px;background:var(--bs-body-bg)}
.r68 .r68-k span{display:block;font-size:.75rem;color:var(--bs-secondary-color)}.r68 .r68-k b{font-size:1.15rem;font-variant-numeric:tabular-nums}
.r68 .r68-bar{display:flex;height:8px;border-radius:5px;overflow:hidden;background:var(--bs-tertiary-bg);min-width:110px}
.r68 .r68-bar i{display:block;height:100%}.r68 .r68-bar i+i{border-inline-start:2px solid var(--bs-body-bg)}
.r68 table.r68-t{width:100%;font-size:.82rem}.r68 table.r68-t th{background:var(--bs-tertiary-bg);font-weight:600;white-space:nowrap}
.r68 table.r68-t td,.r68 table.r68-t th{padding:5px 8px;border-bottom:1px solid var(--bs-border-color)}
.r68 .num{font-variant-numeric:tabular-nums}
.r68 .r68-tw{overflow-x:auto;border:1px solid var(--bs-border-color);border-radius:10px;background:var(--bs-body-bg)}
.r68 .r68-st{display:inline-flex;align-items:center;gap:4px;font-size:.78rem;padding:1px 8px;border-radius:20px;border:1px solid var(--bs-border-color)}
.r68 .r68-st:before{content:"";width:7px;height:7px;border-radius:50%;background:var(--c)}
</style>
<script id="nv-nv68">
/* NV68 — «التقارير» (#admin/reports): one page to pick a report and its scope.
   Scope = the registered buildings filtered by the building-form fields (city / district / site and the customer's own select fields),
   inventory state, building status, field supervisor and a search; the scope is remembered per browser (localStorage nv68_f).
   Every report is built once by r68Def(kind) as {title, kpis, tables:[{t, head, rows}]} and exported from the same object to Excel
   (writeXlsx: a «الملخص» sheet + one sheet per table) or to a printable A4 page (r68Print → «طباعة / حفظ PDF»), so the two never differ.
   The building report reuses NV48 buildingReport48 (summary / full with every photo and the label QR), exportFull (Excel with photos + QR),
   exportPhotosZip and printLabels. Asset reports follow the supervisor filter at asset level too. Read-only: nothing is written. */
PAGE_META.reports=['bi-file-earmark-bar-graph','اختر التقرير ونطاقه (المنطقة، المكتب، حالة الجرد، المشرف…) ثم نزّله Excel أو اطبعه PDF'];
const R68_DEF={city:'',district:'',site:'',st:'',act:'',emp:'',q:'',x:{},grp:'city',bid:''};
const R68=Object.assign({},R68_DEF,lsGet('nv68_f',{}));if(!R68.x||typeof R68.x!=='object')R68.x={};
const r68Save=()=>lsSet('nv68_f',R68);
const R68_NONE='∅';
const R68_COL={completed:'#0ca30c',in_progress:'#2a78d6',not_started:'#cbd5e1'};
const r68Q=l=>l.reduce((a,c)=>a+num(c.quantity),0);
const r68V=l=>l.reduce((a,c)=>a+(c.price!=null&&c.price!==''?num(c.quantity)*Number(c.price):0),0);
const r68Room=c=>[c.zone,c.floor,(get('rooms',c.room_name_id)||{}).ar,c.room_number].filter(Boolean).join(' / ');
const r68Cond=c=>(get('conditions',c.condition_id)||{}).ar||'';
const r68T=c=>get('types',c.type_id)||{};
const r68Sent=c=>!!(c.type_id&&c.submitted_at);
/* the grouping fields: the building-form fields that are switched on + the customer's own fields */
function r68Fields(){const C=siteCfg(),F=C.f,out=[];for(const k of ['city','district','site'])if(F[k].on)out.push({k,l:F[k].l,v:s=>String(s[k]||'').trim()});
  for(const x of C.extra)out.push({k:'x:'+x.k,l:x.l,v:s=>siteVal(s,x).trim(),sel:x.t==='select',x});return out}
const r68Match=(v,f)=>!f||(f===R68_NONE?v==='':v===f);
/* the buildings and assets the filters select */
function r68Scope(){const sst=schoolStats(),byS=new Map();for(const c of S.collections){let l=byS.get(c.school_id);if(!l){l=[];byS.set(c.school_id,l)}l.push(c)}
  const FL=r68Fields(),q=norm(R68.q);
  const L=P74.sch().filter(s=>{for(const f of FL){const want=f.k.startsWith('x:')?R68.x[f.x.k]:R68[f.k];if(want&&!r68Match(f.v(s),want))return false}
    if(R68.st&&schoolState(s,sst.get(s.id))!==R68.st)return false;if(R68.act&&(s.status||'active')!==R68.act)return false;
    if(R68.emp&&!(byS.get(s.id)||[]).some(c=>c.employee_id===R68.emp))return false;
    if(q&&!norm([s.name,s.ident,s.moe].join(' ')).includes(q))return false;return true}).sort((a,b)=>String(a.name||'').localeCompare(String(b.name||''),'ar'));
  const ids=new Set(L.map(s=>s.id));const A=S.collections.filter(c=>ids.has(c.school_id)&&(!R68.emp||c.employee_id===R68.emp));
  return {L,A,sub:A.filter(r68Sent),sst,byS,FL}}
/* one row of numbers per building */
function r68Bld(s,sc){const all=(sc.byS.get(s.id)||[]).filter(c=>!R68.emp||c.employee_id===R68.emp),sub=all.filter(r68Sent);let rs=[];try{rs=rooms51(all)}catch(e){}
  let last='';for(const c of all){const t=c.submitted_at||c.updated_at||'';if(t>last)last=t}
  return {s,all,sub,st:schoolState(s,sc.sst.get(s.id)),emps:[...new Set(all.map(c=>c.employee_id).filter(Boolean))].map(empName),q:r68Q(sub),v:r68V(sub),
    lblOk:sub.filter(c=>c.label_at&&c.label_check!=='fail').length,noPh:sub.filter(c=>!c.asset_image&&c.exc_kind!=='access').length,exc:all.filter(hasExc).length,
    rooms:rs.length,roomsDone:rs.filter(r=>r.done).length,last}}
const r68Pct=(a,b)=>b?Math.round(a/b*1000)/10:0;
const r68Date=iso=>iso?fmtYmd(iso):'';
/* the filter text written at the top of every report */
function r68ScopeText(sc){const t=[];const pc=P74.cur();if(pc)t.push('المشروع: '+(pc==='none'?'بدون مشروع':P74.name(pc)));for(const f of sc.FL){const w=f.k.startsWith('x:')?R68.x[f.x.k]:R68[f.k];if(w)t.push(f.l+': '+(w===R68_NONE?'(بدون)':w))}
  if(R68.st)t.push('حالة الجرد: '+SCH_ST[R68.st]);if(R68.act)t.push('حالة المبنى: '+(R68.act==='active'?'نشطة':'غير نشطة'));if(R68.emp)t.push('مشرف الميدان: '+empName(R68.emp));if(R68.q)t.push('بحث: '+R68.q);
  return t.length?t.join(' · '):'كل المباني المسجلة'}

/* ---------------- report definitions ---------------- */
function r68Def(kind,sc){const B=()=>sc.L.map(s=>r68Bld(s,sc));
  if(kind==='status'){const rows=B(),FL=sc.FL,g=FL.find(f=>f.k===R68.grp)||FL[0];const cnt=k=>rows.filter(r=>r.st===k).length;
    const kpis=[['المباني',nf(rows.length)],['مكتملة',nf(cnt('completed'))],['قيد التنفيذ',nf(cnt('in_progress'))],['لم تبدأ',nf(cnt('not_started'))],['نسبة الاكتمال',r68Pct(cnt('completed'),rows.length)+'%'],['أصول مرسلة',nf(rows.reduce((a,r)=>a+r.sub.length,0))],['الوحدات',nf(rows.reduce((a,r)=>a+r.q,0))],['القيمة التقديرية (ريال)',sar(rows.reduce((a,r)=>a+r.v,0))]];
    const tables=[];
    if(g){const m=new Map();for(const r of rows){const k=g.v(r.s)||'(بدون)';const x=m.get(k)||{k,n:0,c:0,i:0,z:0,a:0,q:0,v:0};x.n++;x[r.st==='completed'?'c':r.st==='in_progress'?'i':'z']++;x.a+=r.sub.length;x.q+=r.q;x.v+=r.v;m.set(k,x)}
      const G=[...m.values()].sort((a,b)=>b.n-a.n||String(a.k).localeCompare(String(b.k),'ar'));
      tables.push({t:'حسب '+g.l,bar:true,head:[g.l,'المباني','مكتملة','قيد التنفيذ','لم تبدأ','نسبة الاكتمال %','أصول مرسلة','الوحدات','القيمة (ريال)'],rows:G.map(x=>[x.k,x.n,x.c,x.i,x.z,r68Pct(x.c,x.n),x.a,x.q,Math.round(x.v)])})}
    const xh=sc.FL.map(f=>f.l);
    tables.push({t:'المباني',head:['معرّف المبنى','رقم المبنى','اسم المبنى',...xh,'حالة الجرد','حالة المبنى','مشرفو الميدان','أصول مرسلة','الوحدات','القيمة (ريال)','الغرف المكتملة','الغرف','ملصقات مؤكدة','بلا صورة','استثناءات','آخر نشاط','تاريخ الاكتمال'],
      st:true,ids:rows.map(r=>r.s.id),rows:rows.map(r=>[r.s.ident||'',r.s.moe||'',r.s.name||'',...sc.FL.map(f=>f.v(r.s)),SCH_ST[r.st],(r.s.status||'active')==='active'?'نشطة':'غير نشطة',r.emps.join('، '),r.sub.length,r.q,Math.round(r.v),r.roomsDone,r.rooms,r.lblOk,r.noPh,r.exc,r68Date(r.last),r68Date(r.s.completed_at)])});
    return {title:'تقرير حالة الجرد للمباني',kpis,tables,file:'solvix-buildings-status'}}
  if(kind==='maint'){const L=sc.sub.filter(c=>isWeak(c.condition_id)).sort((a,b)=>(r68T(b).critical?1:0)-(r68T(a).critical?1:0)||r68V([b])-r68V([a]));
    const bs=new Map();for(const c of L){const x=bs.get(c.school_id)||{n:0,q:0,cr:0,v:0};x.n++;x.q+=num(c.quantity);x.v+=r68V([c]);if(r68T(c).critical)x.cr++;bs.set(c.school_id,x)}
    return {title:'تقرير الأصول التي تحتاج صيانة',file:'solvix-maintenance',kpis:[['أصول تحتاج صيانة',nf(L.length)],['الوحدات',nf(r68Q(L))],['منها حرجة',nf(L.filter(c=>r68T(c).critical).length)],['القيمة التقديرية (ريال)',sar(r68V(L))],['مبانٍ متأثرة',nf(bs.size)]],
      tables:[{t:'حسب المبنى',head:['المبنى','رقم المبنى','أصول تحتاج صيانة','منها حرجة','الوحدات','القيمة (ريال)'],rows:[...bs.entries()].sort((a,b)=>b[1].cr-a[1].cr||b[1].n-a[1].n).map(([id,x])=>{const s=get('schools',id)||{};return [s.name||'',s.moe||'',x.n,x.cr,x.q,Math.round(x.v)]})},
        {t:'الأصول',head:['رقم الأصل','الأصل','كود الأصل','الأهمية','الحالة الفنية','الكمية','القيمة (ريال)','المبنى','رقم المبنى','الموقع داخل المبنى','مشرف الميدان','تاريخ الإرسال'],
          rows:L.map(c=>{const s=get('schools',c.school_id)||{},t=r68T(c);return [assetLabel(c),t.ar||'',t.code||'',t.critical?'حرج':'عادي',r68Cond(c),num(c.quantity),Math.round(r68V([c])),s.name||'',s.moe||'',r68Room(c),empName(c.employee_id),r68Date(c.submitted_at)]})}]}}
  if(kind==='labels'){const rows=B().filter(r=>r.sub.length);const z=r=>{const s=r.sub;const pr=s.filter(c=>c.label_printed_at).length,ok=s.filter(c=>c.label_at&&c.label_check!=='fail').length,un=s.filter(c=>c.label_check==='unread').length,fa=s.filter(c=>c.label_check==='fail').length;return {pr,ok,un,fa,np:s.filter(c=>!c.label_printed_at&&!c.label_at&&c.label_check!=='fail').length}};
    const Z=rows.map(r=>[r,z(r)]),sum=k=>Z.reduce((a,[,x])=>a+x[k],0),n=rows.reduce((a,r)=>a+r.sub.length,0);
    return {title:'تقرير حالة ملصقات الأصول',file:'solvix-labels',kpis:[['أصول مرسلة',nf(n)],['طُبع ملصقها',nf(sum('pr'))],['لصقها مؤكد',nf(sum('ok'))],['QR غير مقروء',nf(sum('un'))],['تعذّر اللصق',nf(sum('fa'))],['لم تُطبع',nf(sum('np'))],['نسبة التأكيد',r68Pct(sum('ok'),n)+'%']],
      tables:[{t:'حسب المبنى',head:['المبنى','رقم المبنى','حالة الجرد','أصول مرسلة','طُبع','مؤكد اللصق','QR غير مقروء','تعذّر اللصق','لم يُطبع','نسبة التأكيد %'],rows:Z.sort((a,b)=>r68Pct(a[1].ok,a[0].sub.length)-r68Pct(b[1].ok,b[0].sub.length)).map(([r,x])=>[r.s.name||'',r.s.moe||'',SCH_ST[r.st],r.sub.length,x.pr,x.ok,x.un,x.fa,x.np,r68Pct(x.ok,r.sub.length)])}]}}
  if(kind==='emps'){const m=new Map();for(const c of sc.A){if(!c.employee_id)continue;let x=m.get(c.employee_id);if(!x){x={b:new Set(),bc:new Set(),n:0,q:0,days:new Set(),first:'',last:'',noPh:0,exc:0,ok:0};m.set(c.employee_id,x)}
      x.b.add(c.school_id);if(hasExc(c))x.exc++;if(!r68Sent(c))continue;x.n++;x.q+=num(c.quantity);const d=fmtYmd(c.submitted_at);x.days.add(d);if(!x.first||c.submitted_at<x.first)x.first=c.submitted_at;if(c.submitted_at>x.last)x.last=c.submitted_at;
      if(!c.asset_image&&c.exc_kind!=='access')x.noPh++;if(c.label_at&&c.label_check!=='fail')x.ok++}
    for(const [,x] of m)for(const id of x.b){const s=get('schools',id);if(s&&schoolState(s,sc.sst.get(id))==='completed')x.bc.add(id)}
    const E=[...m.entries()].sort((a,b)=>b[1].n-a[1].n);
    return {title:'تقرير أداء مشرفي الميدان',file:'solvix-supervisors',kpis:[['مشرفون',nf(E.length)],['أصول مرسلة',nf(E.reduce((a,[,x])=>a+x.n,0))],['أيام عمل (مجموع)',nf(E.reduce((a,[,x])=>a+x.days.size,0))]],
      tables:[{t:'المشرفون',head:['مشرف الميدان','الرقم الوظيفي','المباني','المكتملة منها','أصول مرسلة','الوحدات','أيام العمل','متوسط الأصول / يوم','أول إرسال','آخر إرسال','بلا صورة','استثناءات','ملصقات مؤكدة %'],
        rows:E.map(([id,x])=>{const e=get('employees',id)||{};return [e.name||'—',e.number||'',x.b.size,x.bc.size,x.n,x.q,x.days.size,x.days.size?Math.round(x.n/x.days.size*10)/10:0,r68Date(x.first),r68Date(x.last),x.noPh,x.exc,r68Pct(x.ok,x.n)]})}]}}
  if(kind==='exc'){const L=sc.A.filter(hasExc).sort((a,b)=>(b.submitted_at||b.updated_at||'').localeCompare(a.submitted_at||a.updated_at||''));
    return {title:'تقرير الاستثناءات',file:'solvix-exceptions',kpis:[['الاستثناءات',nf(L.length)],['تعذّر الوصول',nf(L.filter(c=>c.exc_kind==='access').length)],['تعذّر اللصق',nf(L.filter(c=>c.label_check==='fail').length)],['مبانٍ',nf(new Set(L.map(c=>c.school_id)).size)]],
      tables:[{t:'الاستثناءات',head:['رقم الأصل','الأصل','نوع الاستثناء','السبب','المبنى','رقم المبنى','الموقع داخل المبنى','مشرف الميدان','التاريخ'],
        rows:L.map(c=>{const s=get('schools',c.school_id)||{};return [assetLabel(c),r68T(c).ar||'',excText(c),[c.exc_kind?c.exc_reason:'',c.label_check==='fail'?c.label_note:''].filter(Boolean).join(' / '),s.name||'',s.moe||'',r68Room(c),empName(c.employee_id),r68Date(c.submitted_at||c.updated_at)]})}]}}
  if(kind==='cats'){const m=new Map();for(const c of sc.sub){const t=r68T(c),k=(get('categories',c.category_id||t.cat)||{}).ar||'غير محدد';const x=m.get(k)||{n:0,q:0,v:0,cr:0,w:0,b:new Set()};x.n++;x.q+=num(c.quantity);x.v+=r68V([c]);if(t.critical)x.cr++;if(isWeak(c.condition_id))x.w++;x.b.add(c.school_id);m.set(k,x)}
    const G=[...m.entries()].sort((a,b)=>b[1].q-a[1].q),qa=r68Q(sc.sub)||1;
    return {title:'تقرير الأصول حسب الفئة',file:'solvix-categories',kpis:[['الفئات',nf(G.length)],['أصول مرسلة',nf(sc.sub.length)],['الوحدات',nf(r68Q(sc.sub))],['القيمة التقديرية (ريال)',sar(r68V(sc.sub))]],
      tables:[{t:'حسب الفئة الرئيسية',head:['الفئة','السجلات','الوحدات','النسبة %','القيمة (ريال)','حرجة','تحتاج صيانة','المباني'],rows:G.map(([k,x])=>[k,x.n,x.q,r68Pct(x.q,qa),Math.round(x.v),x.cr,x.w,x.b.size])}]}}
  return null}

/* ---------------- outputs ---------------- */
async function r68Excel(kind){if(Cloud.on&&!can('export'))return toast('لا تملك صلاحية التصدير.');const sc=r68Scope(),d=r68Def(kind,sc);if(!d)return;
  const sheets=[['الملخص',[['التقرير',d.title],['النطاق',r68ScopeText(sc)],['تاريخ الإعداد',ymdhms(now())],...d.kpis]]];for(const t of d.tables)sheets.push([t.t,[t.head,...t.rows]]);
  try{await writeXlsx(sheets,d.file+'-'+stamp()+'.xlsx')}catch(e){toast('تعذر التصدير: '+e.message,6000)}}
function r68Print(kind){const sc=r68Scope(),d=r68Def(kind,sc);if(!d)return;const w=window.open('','_blank');if(!w)return alert('اسمح للموقع بفتح النوافذ المنبثقة لعرض التقرير.');
  const MAX=3000,cell=v=>typeof v==='number'?`<td class="num">${nf(v)}</td>`:`<td>${esc(v==null||v===''?'—':v)}</td>`;
  const tbl=t=>`<section><h2>${esc(t.t)} <small>(${nf(t.rows.length)})</small></h2>${t.bar?`<div class="leg">${['completed','in_progress','not_started'].map(k=>`<span><i style="background:${R68_COL[k]}"></i>${SCH_ST[k]}</span>`).join('')}</div>`:''}<table><thead><tr>${t.head.map(h=>`<th>${esc(h)}</th>`).join('')}${t.bar?'<th></th>':''}</tr></thead><tbody>${t.rows.slice(0,MAX).map(r=>`<tr>${r.map(cell).join('')}${t.bar?`<td><span class="bar">${[[r[2],'completed'],[r[3],'in_progress'],[r[4],'not_started']].map(([n,k])=>n?`<i style="width:${n/r[1]*100}%;background:${R68_COL[k]}"></i>`:'').join('')}</span></td>`:''}</tr>`).join('')||`<tr><td colspan="${t.head.length}" class="mut">لا توجد بيانات</td></tr>`}</tbody></table>${t.rows.length>MAX?`<p class="mut">يُعرض أول ${nf(MAX)} صف — الملف الكامل في Excel.</p>`:''}</section>`;
  const html=`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(d.title)}</title>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700&display=swap">
<style>@page{size:A4 ${d.tables.some(t=>t.head.length>9)?'landscape':'portrait'};margin:10mm}*{box-sizing:border-box}body{margin:0;font-family:Cairo,Tahoma,sans-serif;color:#0f172a;font-size:10.5px;background:#fff}
.pg{padding:14px 12px;max-width:290mm;margin:0 auto}.top{display:flex;align-items:center;gap:14px;border-bottom:3px solid transparent;border-image:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed) 1;padding-bottom:8px;margin-bottom:10px}.top img{height:40px}.top h1{font-size:18px;margin:0}.sub{color:#64748b;font-size:10.5px}
.kpis{display:grid;grid-template-columns:repeat(auto-fill,minmax(120px,1fr));gap:6px;margin:8px 0}.kpis div{border:1px solid #e2e8f0;border-radius:8px;padding:5px 8px}.kpis span{display:block;color:#64748b;font-size:9.5px}.kpis b{font-size:15px}
h2{font-size:13px;margin:14px 0 5px;color:#1e3a8a}h2 small{color:#64748b;font-weight:400}table{width:100%;border-collapse:collapse}th,td{border-bottom:1px solid #e9eef5;padding:3px 5px;text-align:right;vertical-align:top}th{background:#f1f5f9;font-size:9.5px;color:#334155}thead{display:table-header-group}tr{break-inside:avoid}
.num{font-variant-numeric:tabular-nums;direction:ltr;text-align:left;unicode-bidi:plaintext}.mut{color:#94a3b8;text-align:center}.bar{display:flex;width:120px;height:8px;background:#eef2f7;border-radius:4px;overflow:hidden}.bar i{display:block;height:100%}
.leg{display:flex;gap:12px;font-size:9.5px;color:#475569;margin-bottom:3px}.leg i{display:inline-block;width:9px;height:9px;border-radius:2px;margin-inline-end:4px;vertical-align:middle}
.foot{margin-top:12px;color:#94a3b8;font-size:9px;border-top:1px solid #e2e8f0;padding-top:5px}.np{position:fixed;top:10px;left:10px}.np button{font-family:inherit;padding:6px 14px;border:0;border-radius:8px;background:#2563eb;color:#fff;cursor:pointer}@media print{.np{display:none}.pg{padding:0;max-width:none}}</style></head><body>
<div class="np"><button onclick="print()">طباعة / حفظ PDF</button></div><div class="pg">
${window.logosHtml81?logosHtml81():''}<div class="top"><img src="${esc(S.settings.logo||NV_LOGO)}" alt=""><div><h1>${esc(d.title)}</h1><div class="sub">${esc(appName())} · ${new Date().toLocaleDateString('ar-SA-u-ca-gregory',{year:'numeric',month:'long',day:'numeric'})}</div><div class="sub">النطاق: ${esc(r68ScopeText(sc))}</div></div></div>
<div class="kpis">${d.kpis.map(([l,v])=>`<div><span>${esc(l)}</span><b>${esc(v)}</b></div>`).join('')}</div>
${d.tables.map(tbl).join('')}
<div class="foot">أُعد من ${esc(appName())} — ${ymdhms(now())}</div></div>
<script>window.onload=()=>Promise.race([document.fonts?document.fonts.ready:null,new Promise(r=>setTimeout(r,2500))]).then(()=>setTimeout(()=>print(),300))<\/script></body></html>`;
  w.document.open();w.document.write(html);w.document.close()}

/* ---------------- the page ---------------- */
const R68_CARDS=[
  ['status','bi-buildings','حالة الجرد للمباني','كل مبنى مسجّل في النطاق: حالة الجرد، المشرفون، الأصول والقيمة، الغرف والملصقات — مع ملخص حسب المنطقة.'],
  ['maint','bi-tools','أصول تحتاج صيانة','الأصول بحالة ضعيفة / تحتاج صيانة، الحرجة أولاً، مع ملخص لكل مبنى.'],
  ['labels','bi-upc-scan','حالة الملصقات','لكل مبنى: كم ملصقاً طُبع وكم تأكد لصقه، وما تعذّر لصقه أو لم يُطبع بعد.'],
  ['emps','bi-person-badge','أداء مشرفي الميدان','لكل مشرف: المباني، الأصول المرسلة، أيام العمل، المتوسط اليومي، والنواقص.'],
  ['cats','bi-diagram-3','الأصول حسب الفئة','الوحدات والقيمة والحرجة وما يحتاج صيانة لكل فئة رئيسية.'],
  ['exc','bi-exclamation-octagon','الاستثناءات','الأصول التي تعذّر الوصول إليها أو تعذّر لصق ملصقها مع السبب.']];
function vReports68(){if(Cloud.on&&!can('view'))return go('#admin');const FL=r68Fields(),sc0=r68Scope();
  /* options are counted on every building, so a choice is never hidden by another filter */
  const opts=f=>{const m=new Map();for(const s of S.schools){const v=f.v(s);m.set(v,(m.get(v)||0)+1)}const vs=[...m.keys()].filter(Boolean).sort((a,b)=>a.localeCompare(b,'ar'));
    const cur=f.k.startsWith('x:')?R68.x[f.x.k]||'':R68[f.k];return `<option value="">الكل</option>${vs.map(v=>`<option value="${esc(v)}" ${cur===v?'selected':''}>${esc(v)} (${nf(m.get(v))})</option>`).join('')}${m.get('')?`<option value="${R68_NONE}" ${cur===R68_NONE?'selected':''}>(بدون) (${nf(m.get(''))})</option>`:''}`};
  const sel=(id,l,o)=>`<div class="col-6 col-md-4 col-xl-2"><label for="${id}">${esc(l)}</label><select class="form-select form-select-sm" id="${id}">${o}</select></div>`;
  const fsel=FL.filter(f=>!f.x||f.sel||new Set(S.schools.map(s=>f.v(s))).size<=60).map(f=>sel('r68f-'+f.k.replace(':','-'),f.l,opts(f))).join('');
  const emps=[...new Set(S.collections.map(c=>c.employee_id).filter(Boolean))].map(id=>[id,empName(id)]).sort((a,b)=>a[1].localeCompare(b[1],'ar'));
  const exp=!Cloud.on||can('export');
  const btns=k=>`<div class="r68-btns">${k==='status'?`<button class="btn btn-sm btn-primary" data-r68v="${k}"><i class="bi bi-eye"></i> عرض</button>`:''}${exp?`<button class="btn btn-sm btn-outline-success" data-r68x="${k}"><i class="bi bi-file-earmark-excel"></i> Excel</button>`:''}<button class="btn btn-sm btn-outline-secondary" data-r68p="${k}"><i class="bi bi-printer"></i> طباعة / PDF</button></div>`;
  const bOpts=sc0.L.map(s=>`<option value="${esc(s.id)}" ${R68.bid===s.id?'selected':''}>${esc(s.name||s.ident)}${s.moe?' — '+esc(s.moe):''}</option>`).join('');
  adminShell('reports','التقارير',`<div class="r68">
   <div class="r68-scope"><div class="d-flex align-items-center gap-2 mb-2"><b><i class="bi bi-funnel me-1 text-primary"></i>نطاق التقرير</b><span class="small text-secondary">ينطبق على كل التقارير أدناه</span><button class="btn btn-sm btn-link ms-auto" id="r68Clear">مسح الفلاتر</button></div>
    <div class="row">${fsel}
     ${sel('r68-st','حالة الجرد',`<option value="">الكل</option>${Object.entries(SCH_ST).map(([k,l])=>`<option value="${k}" ${R68.st===k?'selected':''}>${l}</option>`).join('')}`)}
     ${sel('r68-act','حالة المبنى',`<option value="">الكل</option><option value="active" ${R68.act==='active'?'selected':''}>نشطة</option><option value="inactive" ${R68.act==='inactive'?'selected':''}>غير نشطة</option>`)}
     ${sel('r68-emp','مشرف الميدان',`<option value="">الكل</option>${emps.map(([id,n])=>`<option value="${esc(id)}" ${R68.emp===id?'selected':''}>${esc(n)}</option>`).join('')}`)}
     <div class="col-12 col-md-4 col-xl-2"><label for="r68-q">بحث بالاسم أو الرقم</label><input class="form-control form-control-sm" id="r68-q" value="${esc(R68.q)}" placeholder="اسم المبنى، المعرّف، الرقم"></div></div>
    <div class="r68-cnt" data-kpi="r68scope" data-val="${sc0.L.length},${sc0.sub.length}"><span>النطاق: <b>${nf(sc0.L.length)}</b> مبنى من ${nf(P74.sch().length)}</span><span>أصول مرسلة: <b>${nf(sc0.sub.length)}</b></span><span class="text-secondary">${esc(r68ScopeText(sc0))}</span></div></div>
   <div class="r68-grid">
    <div class="r68-card big" id="r68Bld"><h3><i class="bi bi-building"></i>تقرير مبنى معيّن — بكامل الصور و QR</h3><p>اختر مبنى من النطاق: التقرير الشامل يضم كل أصل ببياناته وصورته ولوحة البيانات و QR الملصق كما يُطبع وصورة الملصق بعد اللصق.</p>
     <div class="row g-2 align-items-end"><div class="col-12 col-md-6"><label class="small text-secondary" for="r68-b">المبنى (${nf(sc0.L.length)})</label><select class="form-select form-select-sm" id="r68-b"><option value="">— اختر المبنى —</option>${bOpts}</select></div>
      <div class="col-12 col-md-6 small text-secondary" id="r68-binfo"></div></div>
     <div class="r68-btns"><button class="btn btn-sm btn-primary" data-r68b="full"><i class="bi bi-journal-richtext"></i> التقرير الشامل بالصور و QR (PDF)</button><button class="btn btn-sm btn-outline-primary" data-r68b="sum"><i class="bi bi-file-earmark-pdf"></i> تقرير مختصر (PDF)</button>${exp?`<button class="btn btn-sm btn-outline-success" data-r68b="xl"><i class="bi bi-file-earmark-excel"></i> Excel بالصور و QR</button><button class="btn btn-sm btn-outline-secondary" data-r68b="zip"><i class="bi bi-file-zip"></i> كل الصور ZIP</button>`:''}<button class="btn btn-sm btn-outline-secondary" data-r68b="lbl"><i class="bi bi-qr-code"></i> طباعة الملصقات</button><button class="btn btn-sm btn-outline-secondary" data-r68b="open"><i class="bi bi-box-arrow-up-left"></i> صفحة المبنى</button></div></div>
    ${R68_CARDS.map(([k,ic,t,d])=>`<div class="r68-card"><h3><i class="bi ${ic}"></i>${t}</h3><p>${d}</p>${k==='status'&&FL.length?`<div class="d-flex align-items-center gap-2 small"><label for="r68-grp" class="text-secondary mb-0">الملخص حسب</label><select class="form-select form-select-sm w-auto" id="r68-grp">${FL.map(f=>`<option value="${esc(f.k)}" ${R68.grp===f.k?'selected':''}>${esc(f.l)}</option>`).join('')}</select></div>`:''}${btns(k)}</div>`).join('')}
    ${exp?`<div class="r68-card"><h3><i class="bi bi-collection"></i>سجل الأصول الكامل</h3><p>كل أصول النطاق بكل الأعمدة المعتمدة، أو مع صورة كل أصل و QR الملصق، أو الصور مرتبة في مجلد لكل مبنى.</p><div class="r68-btns"><button class="btn btn-sm btn-outline-success" data-r68a="xl"><i class="bi bi-file-earmark-excel"></i> Excel</button><button class="btn btn-sm btn-outline-success" data-r68a="full"><i class="bi bi-images"></i> Excel بالصور و QR</button><button class="btn btn-sm btn-outline-secondary" data-r68a="zip"><i class="bi bi-file-zip"></i> الصور ZIP</button></div></div>`:''}
   </div>
   <div id="r68Out"></div></div>`);
  const upd=()=>{r68Save();vReports68()};
  for(const f of FL){const el=$('#r68f-'+f.k.replace(':','-'));if(el)el.onchange=()=>{if(f.k.startsWith('x:'))R68.x[f.x.k]=el.value;else R68[f.k]=el.value;upd()}}
  for(const k of ['st','act','emp']){const el=$('#r68-'+k);if(el)el.onchange=()=>{R68[k]=el.value;upd()}}
  const qi=$('#r68-q');qi.oninput=()=>{clearTimeout(R68.__t);R68.__t=setTimeout(()=>{R68.q=qi.value.trim();r68Save();vReports68();const n=$('#r68-q');n.focus();n.setSelectionRange(n.value.length,n.value.length)},400)};
  $('#r68Clear').onclick=()=>{Object.assign(R68,R68_DEF,{x:{}});upd()};
  const g=$('#r68-grp');if(g)g.onchange=()=>{R68.grp=g.value;r68Save();if($('#r68Out').innerHTML)r68View('status')};
  $$('[data-r68x]').forEach(b=>b.onclick=()=>r68Excel(b.dataset.r68x));$$('[data-r68p]').forEach(b=>b.onclick=()=>r68Print(b.dataset.r68p));$$('[data-r68v]').forEach(b=>b.onclick=()=>r68View(b.dataset.r68v));
  /* the building report */
  const bs=$('#r68-b'),info=()=>{const s=get('schools',bs.value);const box=$('#r68-binfo');if(!s){box.textContent='';return}const r=r68Bld(s,sc0);
    box.innerHTML=`<span class="r68-st" style="--c:${R68_COL[r.st]}">${SCH_ST[r.st]}</span> · ${nf(r.sub.length)} أصل مرسل · ${nf(r.all.reduce((a,c)=>a+photoKeys(c).length,0))} صورة · ${r.emps.length?esc(r.emps.join('، ')):'بدون مشرف'}`};
  bs.onchange=()=>{R68.bid=bs.value;r68Save();info()};info();
  $$('[data-r68b]').forEach(b=>b.onclick=()=>{const s=get('schools',bs.value);if(!s){toast('اختر المبنى أولاً.');bs.focus();return}const all=S.collections.filter(c=>c.school_id===s.id),sub=all.filter(r68Sent),k=b.dataset.r68b;
    if(k==='full')return buildingReport48(s.id,true);if(k==='sum')return buildingReport48(s.id);if(k==='open')return go('#admin/collections/building/'+encodeURIComponent(s.id));
    if(k==='lbl')return printLabels(sub,s.name);if(k==='xl')return exportFull(sub,'solvix-'+(s.moe||s.ident||'building')+'-'+stamp());if(k==='zip')return exportPhotosZip(all)});
  /* the whole asset register of the scope */
  $$('[data-r68a]').forEach(b=>b.onclick=()=>{const sc=r68Scope(),k=b.dataset.r68a;if(!sc.sub.length)return toast('لا توجد أصول مرسلة في النطاق.');
    if(k==='xl')return exportCollections(sc.sub,'solvix-assets-'+stamp()+'.xlsx');if(k==='full')return exportFull(sc.sub,'solvix-assets-photos-'+stamp());if(k==='zip')return exportPhotosZip(sc.sub)})}
/* on-page preview of the status report (KPIs + the area table + the first 200 buildings) */
function r68View(kind){const sc=r68Scope(),d=r68Def(kind,sc),out=$('#r68Out');if(!d||!out)return;
  const cell=v=>typeof v==='number'?`<td class="num">${nf(v)}</td>`:`<td>${esc(v==null||v===''?'—':v)}</td>`;
  const T=t=>{const lim=t.st?200:500;return `<h3 class="h6 mt-3 mb-2">${esc(t.t)} <span class="text-secondary fw-normal">(${nf(t.rows.length)})</span></h3><div class="r68-tw"><table class="r68-t"><thead><tr>${t.head.map(h=>`<th>${esc(h)}</th>`).join('')}${t.bar?'<th></th>':''}</tr></thead><tbody>${t.rows.slice(0,lim).map((r,ri)=>`<tr>${r.map((v,i)=>t.ids&&i===2?`<td><a href="#admin/collections/building/${encodeURIComponent(t.ids[ri])}">${esc(v||'—')}</a></td>`:cell(v)).join('')}${t.bar?`<td><span class="r68-bar">${[[r[2],'completed'],[r[3],'in_progress'],[r[4],'not_started']].map(([n,k])=>n?`<i style="width:${n/r[1]*100}%;background:${R68_COL[k]}" title="${SCH_ST[k]}: ${n}"></i>`:'').join('')}</span></td>`:''}</tr>`).join('')||`<tr><td colspan="${t.head.length}">${emptyBox('bi-inbox','لا توجد بيانات في هذا النطاق','')}</td></tr>`}</tbody></table></div>${t.rows.length>lim?`<p class="small text-secondary mt-1">يُعرض أول ${nf(lim)} — التقرير الكامل في Excel أو الطباعة.</p>`:''}`};
  out.innerHTML=`<div class="d-flex align-items-center gap-2 mt-2"><h2 class="h5 m-0">${esc(d.title)}</h2><button class="btn btn-sm btn-link ms-auto" id="r68Hide">إخفاء</button></div><div class="r68-k mt-2" data-kpi="r68-${kind}">${d.kpis.map(([l,v])=>`<div><span>${esc(l)}</span><b>${esc(v)}</b></div>`).join('')}</div>${d.tables.map(T).join('')}`;
  $('#r68Hide').onclick=()=>{out.innerHTML=''};out.scrollIntoView({behavior:'smooth',block:'start'})}
</script>
