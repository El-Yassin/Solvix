<style id="nv-nv124">
#xt124 .xt-card{border:1px solid #e2e8f0;border-radius:14px;padding:.9rem 1rem;background:#fff;height:100%}
#xt124 .xt-card h6{font-weight:800;margin:0}
#xt124 .xt-chip{display:inline-block;font-size:.72rem;border-radius:99px;padding:.05rem .5rem;margin:.1rem .15rem 0 0;background:#eef2ff;color:#3730a3}
#xt124 .xt-chip.req{background:#fee2e2;color:#991b1b}#xt124 .xt-chip.opt{background:#fef9c3;color:#854d0e}#xt124 .xt-chip.no{background:#f1f5f9;color:#64748b}
#xt124 .xt-res .ok{color:#15803d;font-weight:800}#xt124 .xt-res .bad{color:#b91c1c;font-weight:800}
#xt124 .xt-hint{font-size:.8rem;color:#64748b}
#xt124d table td,#xt124d table th{padding:.2rem .3rem;vertical-align:middle}
#xt124d table input,#xt124d table select{font-size:.8rem}
html.dark #xt124 .xt-card{background:#0f172a;border-color:#334155}
</style>
<script id="nv-nv124">
/* NV124 — «القوالب المحمية» (#admin/xtemplates): Excel templates the client fills (buildings, the current asset register, users).
   Definitions live in the platform project (migration 089: nv_xtpl / nv_xtpl_vers). xt124Build(def, {req}) makes a locked file:
   the data sheet's header and layout are protected, each column accepts only its kind of value (Excel data validation), and a
   very-hidden sheet «_solvix» carries id, version, fingerprint and the request code. Excel protection can be broken, so the real
   guard is the server: nv_xtpl_check refuses a file whose structure differs from the current version and checks every row.
   xt124Read(file) turns a file into what the check expects. NV126 (the request page) uses the same two functions. */
const X124={list:null,last:null,ids:null,file:null};
const XT124_T={text:'نص',number:'رقم',int:'عدد صحيح',date:'تاريخ',list:'قائمة',yesno:'نعم / لا',email:'بريد إلكتروني',phone:'جوال'};
const XT124_K={baseline:'حصر',validation:'تدقيق',reconciliation:'مطابقة'};
const XT124_U={req:'مطلوب',opt:'اختياري',no:'غير مطلوب'};
const XT124_S={ok:'سليم',not_template:'ليس قالباً من المنصة',unknown:'قالب غير معروف',inactive:'قالب متوقف',old_version:'إصدار قديم',modified:'تم تعديل القالب',other_request:'ملف طلب آخر'};
const XT124_ROWS=20000;
const xt124Can=()=>!!(window.Cloud&&Cloud.on&&typeof isSys==='function'&&isSys()&&Cloud.platform!==false&&(typeof land58On!=='function'||land58On()||!SOLVIX_CFG.url));
window.xt124Can=xt124Can;
PAGE_META.xtemplates=['bi-file-earmark-lock','قوالب Excel المحمية التي يعبئها العميل — يُرفض أي ملف غُيّر شكله'];
function xt124Err(e){const m=String(e&&e.message||e||'');
  if(/not available here|nv_xtpl|schema cache|Could not find/.test(m))return 'شغّل solvix_setup.sql المحدَّث (الترحيل 089) في مشروع المنصة الرئيسي.';
  if(/only the platform owner/.test(m))return 'هذه الصفحة لمالك المنصة فقط.';
  if(/version conflict/.test(m))return 'حُفظ القالب من جهاز آخر بعد فتحك له — أعد تحميل الصفحة.';
  if(/too many rows/.test(m))return 'الملف أكبر من '+XT124_ROWS.toLocaleString('en')+' سطر.';
  const b=m.match(/invalid template: (.*)/);if(b)return 'قيمة غير صحيحة في القالب: '+b[1];return m}
async function xt124Rpc(fn,args){const c=await Cloud.sb();const {data,error}=await c.rpc(fn,args||{});if(error)throw error;return data}
const xt124Col=n=>{let s='';n++;while(n>0){const r=(n-1)%26;s=String.fromCharCode(65+r)+s;n=Math.floor((n-1)/26)}return s};
const xt124Dig=s=>String(s).replace(/[٠-٩]/g,d=>'٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/[۰-۹]/g,d=>'۰۱۲۳۴۵۶۷۸۹'.indexOf(d)).replace(/٫/g,'.').replace(/٬/g,'');

/* the locked file */
async function xt124Build(def,o){o=o||{};await needExcelJS();
  const wb=new ExcelJS.Workbook();wb.creator='Solvix';wb.created=new Date();
  const ws=wb.addWorksheet(def.sheet,{views:[{rightToLeft:true,state:'frozen',ySplit:1}],properties:{defaultRowHeight:18}});
  const help=wb.addWorksheet('طريقة التعبئة',{views:[{rightToLeft:true}]});
  const meta=wb.addWorksheet('_solvix');meta.state='veryHidden';
  const pairs=[['id',def.id],['ver',def.ver],['fp',def.fp],['req',o.req||''],['at',new Date().toISOString()],['title',def.title]];
  pairs.forEach((p,i)=>{meta.getCell(i+1,1).value=p[0];meta.getCell(i+1,2).value=String(p[1])});
  const last=1+(o.rows||XT124_ROWS);let lc=3;
  def.cols.forEach((c,i)=>{const L=xt124Col(i),col=ws.getColumn(i+1);
    col.width=Math.max(12,Math.min(40,String(c.h).length*1.6+4));
    col.protection={locked:false};
    if(c.t==='date')col.numFmt='yyyy-mm-dd';else if(['text','phone','email','list','yesno'].includes(c.t))col.numFmt='@';
    const h=ws.getCell(1,i+1);h.value=c.h;h.protection={locked:true};h.font={bold:true,color:{argb:'FFFFFFFF'}};
    h.fill={type:'pattern',pattern:'solid',fgColor:{argb:c.req?'FFB91C1C':'FF1E3A8A'}};h.alignment={horizontal:'center',vertical:'middle',wrapText:true};
    if(c.hint)h.note=c.hint;
    const rng=`${L}2:${L}${last}`;let v=null;
    if((c.t==='list'||c.t==='yesno')&&c.opts&&c.opts.length){const C=xt124Col(lc-1);c.opts.forEach((x,j)=>meta.getCell(j+1,lc).value=x);
      v={type:'list',allowBlank:true,formulae:[`'_solvix'!$${C}$1:$${C}$${c.opts.length}`],showErrorMessage:true,errorTitle:c.h,error:'اختر من القائمة: '+c.opts.slice(0,6).join('، ')};lc++}
    else if(c.t==='number'||c.t==='int'){const has=k=>typeof c[k]==='number';
      v={type:c.t==='int'?'whole':'decimal',allowBlank:true,showErrorMessage:true,errorTitle:c.h,error:'أدخل '+(c.t==='int'?'عدداً صحيحاً':'رقماً')+(has('min')?' ≥ '+c.min:'')+(has('max')?' ≤ '+c.max:''),
        operator:has('min')&&has('max')?'between':has('max')?'lessThanOrEqual':'greaterThanOrEqual',
        formulae:has('min')&&has('max')?[c.min,c.max]:has('max')?[c.max]:[has('min')?c.min:-1e15]}}
    else if(c.t==='date')v={type:'date',allowBlank:true,operator:'greaterThan',formulae:[new Date(Date.UTC(1990,0,1))],showErrorMessage:true,errorTitle:c.h,error:'أدخل تاريخاً (YYYY-MM-DD)'};
    else if(c.len)v={type:'textLength',allowBlank:true,operator:'lessThanOrEqual',formulae:[c.len],showErrorMessage:true,errorTitle:c.h,error:'لا يزيد على '+c.len+' حرفاً'};
    if(v){if(ws.dataValidations&&ws.dataValidations.add)ws.dataValidations.add(rng,v);else for(let r=2;r<=Math.min(last,2001);r++)ws.getCell(r,i+1).dataValidation=v}});
  ws.getRow(1).height=34;
  help.columns=[{width:26},{width:16},{width:12},{width:60}];
  help.addRow([def.title+' — طريقة التعبئة']).font={bold:true,size:14};
  help.addRow(['عبّئ ورقة «'+def.sheet+'» فقط، سطراً لكل '+(def.id==='buildings'?'مبنى':def.id==='assets'?'أصل':'سجل')+'. لا تغيّر أسماء الأعمدة ولا ترتيبها ولا اسم الورقة، ولا تنسخ البيانات إلى ملف آخر — يُرفض الملف عند الرفع إذا تغيّر شكله.']);
  help.getRow(2).alignment={wrapText:true};help.mergeCells('A2:D2');help.getRow(2).height=48;
  if(def.note){help.addRow([def.note]);help.mergeCells(`A3:D3`)}
  help.addRow([]);const hr=help.addRow(['العمود','النوع','مطلوب؟','القيم المقبولة / ملاحظة']);hr.font={bold:true};
  def.cols.forEach(c=>help.addRow([c.h,XT124_T[c.t]||c.t,c.req?'نعم':'',[c.opts&&c.opts.length?'من القائمة: '+c.opts.join('، '):'',typeof c.min==='number'?'من '+c.min:'',typeof c.max==='number'?'إلى '+c.max:'',c.len?'حتى '+c.len+' حرفاً':'',c.uniq?'لا يتكرر':'',c.ref==='bld'?'من معرّفات ملف المباني':'',c.t==='date'?'YYYY-MM-DD':'',c.t==='phone'?'05xxxxxxxx':'',c.hint||''].filter(Boolean).join(' • ')]));
  help.addRow([]);help.addRow(['القالب: '+def.id+' • الإصدار '+def.ver+(o.req?' • الطلب '+o.req:'')]).font={color:{argb:'FF64748B'},size:9};
  const pw=Array.from(crypto.getRandomValues(new Uint8Array(12)),b=>b.toString(16).padStart(2,'0')).join('');
  const opt={selectLockedCells:true,selectUnlockedCells:true,formatCells:false,formatColumns:false,formatRows:false,insertColumns:false,insertRows:true,insertHyperlinks:false,deleteColumns:false,deleteRows:true,sort:true,autoFilter:true,pivotTables:false};
  await ws.protect(pw,opt);await help.protect(pw,{selectLockedCells:true,selectUnlockedCells:true});await meta.protect(pw,{});
  const buf=await wb.xlsx.writeBuffer();
  return new Blob([buf],{type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'})}
window.xt124Build=xt124Build;
const xt124Name=(def,req)=>`solvix-${def.id}-v${def.ver}${req?'-'+String(req).replace(/[^A-Za-z0-9-]/g,''):''}.xlsx`;
window.xt124Name=xt124Name;

/* reading a filled file → the payload nv_xtpl_check expects (types are checked on the server, not here) */
async function xt124Read(file,def){await needXLSX();const buf=await file.arrayBuffer();
  const wb=XLSX.read(buf,{type:'array',cellDates:true});const meta={};
  const ms=wb.Sheets['_solvix'];if(ms){const a=XLSX.utils.sheet_to_json(ms,{header:1,raw:false,defval:''});for(const r of a.slice(0,10))if(r[0]&&['id','ver','fp','req'].includes(r[0]))meta[r[0]]=String(r[1]??'')}
  if(meta.ver!=null&&/^\d+$/.test(meta.ver))meta.ver=+meta.ver;
  const want=def&&def.sheet;const names=wb.SheetNames.filter(n=>n!=='_solvix'&&n!=='طريقة التعبئة');
  const sheet=want&&wb.SheetNames.includes(want)?want:(names[0]||'');const ws=wb.Sheets[sheet];
  if(!ws)return {meta,sheet,headers:[],rows:[]};
  const a=XLSX.utils.sheet_to_json(ws,{header:1,raw:true,defval:'',blankrows:false});
  const hs=(a[0]||[]).map(x=>String(x??'').trim());while(hs.length&&hs[hs.length-1]==='')hs.pop();
  const cell=v=>{if(v instanceof Date){const d=new Date(v.getTime()-v.getTimezoneOffset()*60000);return d.toISOString().slice(0,10)}
    if(typeof v==='number')return String(Math.round(v*1e9)/1e9);if(typeof v==='boolean')return v?'نعم':'لا';return xt124Dig(String(v??'')).trim()};
  const rows=a.slice(1).map(r=>hs.map((_,i)=>cell(r[i]))).filter(r=>r.some(x=>x!==''));
  if(rows.length>XT124_ROWS)throw new Error('too many rows');
  return {meta,sheet,headers:hs,rows}}
window.xt124Read=xt124Read;

/* the owner's page */
async function vXtpl124(){
  if(!xt124Can())return adminShell('xtemplates','القوالب المحمية',emptyBox('bi-eye-slash','هذه الصفحة لمالك المنصة فقط','تُفتح من حساب مالك المنصة على الموقع الرئيسي.',`<a class="btn btn-primary" href="#admin">العودة</a>`));
  const h=location.hash;adminShell('xtemplates','القوالب المحمية',`<div id="xt124">${skel(320)}</div>`);
  try{X124.list=await xt124Rpc('nv_xtpl_list')}catch(e){if(location.hash===h&&$('#xt124'))$('#xt124').innerHTML=`<div class="alert alert-warning">${esc(xt124Err(e))}</div>`;return}
  if(location.hash!==h)return;xt124Draw()}
window.vXtpl124=vXtpl124;
function xt124Draw(){const L=X124.list||[],box=$('#xt124');if(!box)return;
  box.innerHTML=`<div class="alert alert-info small mb-3"><b>كيف تعمل الحماية:</b> يُنزَّل لكل عميل ملف Excel مقفل — لا يستطيع تغيير أسماء الأعمدة أو ترتيبها أو حذفها، وكل عمود يقبل نوع قيمته فقط. حماية Excel وحدها يمكن كسرها، لذلك يُفحص كل ملف على الخادم عند الرفع: أي تغيير في الشكل أو ملف من إصدار قديم يُرفض، وتُعرض أخطاء كل سطر.</div>
  <div class="d-flex flex-wrap gap-2 mb-3"><button class="btn btn-primary" id="xt124check"><i class="bi bi-search"></i> فحص ملف معبّأ</button><button class="btn btn-outline-primary" id="xt124new"><i class="bi bi-plus-lg"></i> قالب جديد</button>
   <input type="file" id="xt124file" accept=".xlsx,.xls" hidden></div>
  <div class="row g-3" data-kpi="xt124" data-val="${L.length},${L.filter(x=>x.active).length}">${L.map(t=>`<div class="col-md-6 col-xl-4"><div class="xt-card" data-xt124="${esc(t.id)}">
    <div class="d-flex justify-content-between align-items-start gap-2"><div><h6>${esc(t.title)}</h6><div class="xt-hint">${esc(t.id)} • ورقة «${esc(t.sheet)}» • الإصدار ${t.ver} • ${t.cols.length} عموداً${t.active?'':' • <b class="text-danger">متوقف</b>'}</div></div>${t.builtin&&!t.edited?'<span class="xt-chip">مدمج</span>':''}</div>
    <div class="mt-2">${Object.keys(XT124_K).map(k=>`<span class="xt-chip ${esc(t.use&&t.use[k]||'no')}">${XT124_K[k]}: ${XT124_U[t.use&&t.use[k]]||'—'}</span>`).join('')}</div>
    <div class="mt-1">${(t.modes||[]).map(m=>`<span class="xt-chip">${m==='rent'?'تأجير المنصة':'الخدمة الكاملة'}</span>`).join('')}</div>
    ${t.note?`<div class="xt-hint mt-2">${esc(t.note)}</div>`:''}
    <div class="d-flex flex-wrap gap-1 mt-3"><button class="btn btn-sm btn-success" data-xtdl="${esc(t.id)}"><i class="bi bi-download"></i> تنزيل القالب</button><button class="btn btn-sm btn-outline-secondary" data-xted="${esc(t.id)}"><i class="bi bi-pencil"></i> تعديل</button><button class="btn btn-sm btn-outline-secondary" data-xtv="${esc(t.id)}"><i class="bi bi-clock-history"></i> الإصدارات</button></div></div></div>`).join('')}</div>
  <div id="xt124res" class="mt-4"></div>`;
  $('#xt124new').onclick=()=>xt124Edit(null);
  $('#xt124check').onclick=()=>$('#xt124file').click();
  $('#xt124file').onchange=e=>{const f=e.target.files[0];e.target.value='';if(f)xt124Check(f)};
  box.querySelectorAll('[data-xtdl]').forEach(b=>b.onclick=async()=>{const t=L.find(x=>x.id===b.dataset.xtdl);b.disabled=true;
    try{download(await xt124Build(t,{}),xt124Name(t));toast('تم تنزيل القالب')}catch(e){alert(xt124Err(e))}b.disabled=false});
  box.querySelectorAll('[data-xted]').forEach(b=>b.onclick=()=>xt124Edit(L.find(x=>x.id===b.dataset.xted)));
  box.querySelectorAll('[data-xtv]').forEach(b=>b.onclick=()=>xt124Vers(b.dataset.xtv));
  if(X124.last)xt124Result()}
async function xt124Check(f){const res=$('#xt124res');if(res)res.innerHTML=skel(120);
  try{let p=await xt124Read(f,null);const def=(X124.list||[]).find(x=>x.id===p.meta.id);if(def&&p.sheet!==def.sheet)p=await xt124Read(f,def);
    if(p.meta.id==='assets'&&X124.ids)p.ctx={buildings:X124.ids};
    const r=await xt124Rpc('nv_xtpl_try',{p});r.file=f.name;r.title=def?def.title:'';r.used_ids=!!(p.ctx&&p.ctx.buildings);
    if(r.structure==='ok'&&r.template==='buildings'&&r.ok)X124.ids=r.ids||[];X124.last=r}
  catch(e){X124.last={structure:'error',msg:xt124Err(e),file:f.name}}
  xt124Result()}
function xt124Result(){const r=X124.last,box=$('#xt124res');if(!box||!r)return;const ok=r.structure==='ok'&&r.ok;
  const tally=r.tally?Object.entries(r.tally).map(([k,v])=>`<div class="small"><b>${esc(k)}:</b> ${Object.entries(v).map(([a,n])=>esc(a)+' '+n).join(' • ')}</div>`).join(''):'';
  box.innerHTML=`<div class="card xt-res" data-kpi="xt124res" data-val="${esc(r.structure)},${r.rows||0},${r.total_errors||0}"><div class="card-body">
   <div class="d-flex justify-content-between flex-wrap gap-2"><h6 class="fw-bold mb-1">نتيجة فحص «${esc(r.file||'')}»</h6><span class="${ok?'ok':'bad'}">${ok?'✅ الملف سليم':'⛔ '+esc(XT124_S[r.structure]||'مرفوض')}</span></div>
   <div class="mb-2">${esc(r.msg||'')}</div>
   ${r.structure==='ok'?`<div class="small mb-2">${esc(r.title||r.template)} • الإصدار ${r.ver} • ${r.rows} سطراً • سليمة ${r.ok_rows} • بها أخطاء ${r.bad_rows}${r.template==='assets'?(r.used_ids?' • رُبطت بمعرّفات آخر ملف مبانٍ سليم':' • لم يُفحص ارتباط المباني (افحص ملف المباني أولاً)'):''}</div>`:''}
   ${tally?`<div class="mb-2">${tally}</div>`:''}
   ${r.errors&&r.errors.length?`<div class="table-responsive" style="max-height:420px"><table class="table table-sm"><thead><tr><th>السطر</th><th>العمود</th><th>الخطأ</th><th>القيمة</th></tr></thead><tbody>${r.errors.map(e=>`<tr data-xterr><td>${e.r}</td><td>${esc(e.h)}</td><td>${esc(e.m)}</td><td>${esc(e.v||'')}</td></tr>`).join('')}</tbody></table></div>${r.total_errors>r.errors.length?`<div class="xt-hint">تُعرض أول ${r.errors.length} من ${r.total_errors} خطأ.</div>`:''}`:''}
  </div></div>`}
async function xt124Vers(id){let v;try{v=await xt124Rpc('nv_xtpl_versions',{p_id:id})}catch(e){return alert(xt124Err(e))}
  const d=document.createElement('div');d.className='modal d-block';d.style.background='rgba(15,23,42,.5)';
  d.innerHTML=`<div class="modal-dialog modal-lg modal-dialog-scrollable"><div class="modal-content"><div class="modal-header"><h6 class="modal-title fw-bold">إصدارات القالب ${esc(id)}</h6><button class="btn-close" data-x></button></div>
   <div class="modal-body"><table class="table table-sm"><thead><tr><th>الإصدار</th><th>التاريخ</th><th>بواسطة</th><th>الأعمدة</th><th>ملاحظة</th></tr></thead><tbody>${v.map(x=>`<tr data-xtver="${x.ver}"><td>${x.ver}</td><td>${esc(typeof fmtDate==='function'?fmtDate(x.at):String(x.at||'').slice(0,16).replace('T',' '))}</td><td>${esc(x.by_name||'')}</td><td class="small">${esc((x.def.cols||[]).map(c=>c.h).join('، '))}</td><td>${esc(x.note||'')}</td></tr>`).join('')}</tbody></table>
   <div class="xt-hint">تغيير الأعمدة أو ترتيبها أو أنواعها أو اسم الورقة يصنع إصداراً جديداً، ومن بعده تُرفض ملفات الإصدار القديم.</div></div></div></div>`;
  document.body.appendChild(d);d.querySelector('[data-x]').onclick=()=>d.remove()}
function xt124Edit(t){const n=!t;t=t?JSON.parse(JSON.stringify(t)):{id:'',title:'',sheet:'البيانات',cols:[{k:'name',h:'الاسم',t:'text',req:true}],use:{baseline:'opt',validation:'opt',reconciliation:'opt'},modes:['rent','service'],note:'',ver:0,active:true};
  const cols=(t.raw||t.cols).map(c=>({...c}));
  const d=document.createElement('div');d.id='xt124d';d.className='modal d-block';d.style.background='rgba(15,23,42,.5)';
  const row=(c,i)=>`<tr data-r="${i}"><td><input class="form-control form-control-sm" data-c="k" value="${esc(c.k||'')}" style="width:90px"></td><td><input class="form-control form-control-sm" data-c="h" value="${esc(c.h||'')}" style="min-width:140px"></td>
    <td><select class="form-select form-select-sm" data-c="t">${Object.entries(XT124_T).map(([k,l])=>`<option value="${k}" ${c.t===k?'selected':''}>${l}</option>`).join('')}</select></td>
    <td class="text-center"><input type="checkbox" class="form-check-input" data-c="req" ${c.req?'checked':''}></td><td class="text-center"><input type="checkbox" class="form-check-input" data-c="uniq" ${c.uniq?'checked':''}></td>
    <td><input class="form-control form-control-sm" data-c="opts" placeholder="${c.t==='list'?'قيمة، قيمة':''}" value="${esc(c.src==='sizes'?'@أحجام المباني':(c.opts||[]).join('، '))}" style="min-width:130px"></td>
    <td><input type="number" class="form-control form-control-sm" data-c="min" value="${c.min??''}" style="width:70px"></td><td><input type="number" class="form-control form-control-sm" data-c="max" value="${c.max??''}" style="width:70px"></td>
    <td><input type="number" class="form-control form-control-sm" data-c="len" value="${c.len??''}" style="width:65px"></td>
    <td><input class="form-control form-control-sm" data-c="hint" value="${esc(c.hint||'')}" style="min-width:120px"></td>
    <td class="text-nowrap"><button class="btn btn-sm btn-link p-0" data-up="${i}">▲</button><button class="btn btn-sm btn-link p-0" data-dn="${i}">▼</button><button class="btn btn-sm btn-link text-danger p-0 ms-1" data-rm="${i}">✕</button></td></tr>`;
  d.innerHTML=`<div class="modal-dialog modal-xl modal-dialog-scrollable"><div class="modal-content"><div class="modal-header"><h6 class="modal-title fw-bold">${n?'قالب جديد':'تعديل القالب '+esc(t.id)}</h6><button class="btn-close" data-x></button></div>
   <div class="modal-body"><div class="row g-2 mb-2"><div class="col-sm-3"><label class="form-label small mb-0">المعرّف (إنجليزي)</label><input class="form-control form-control-sm" id="x_id" value="${esc(t.id)}" ${n?'':'disabled'}></div>
    <div class="col-sm-4"><label class="form-label small mb-0">الاسم</label><input class="form-control form-control-sm" id="x_title" value="${esc(t.title)}"></div>
    <div class="col-sm-3"><label class="form-label small mb-0">اسم الورقة</label><input class="form-control form-control-sm" id="x_sheet" maxlength="31" value="${esc(t.sheet)}"></div>
    <div class="col-sm-2"><label class="form-label small mb-0">الترتيب</label><input type="number" class="form-control form-control-sm" id="x_ord" value="${t.ord??100}"></div></div>
   <div class="row g-2 mb-2">${Object.keys(XT124_K).map(k=>`<div class="col-sm-3"><label class="form-label small mb-0">مشروع ${XT124_K[k]}</label><select class="form-select form-select-sm" data-use="${k}">${Object.entries(XT124_U).map(([v,l])=>`<option value="${v}" ${(t.use||{})[k]===v?'selected':''}>${l}</option>`).join('')}</select></div>`).join('')}
    <div class="col-sm-3"><label class="form-label small mb-0">طريقة العمل</label><div><label class="me-2 small"><input type="checkbox" class="form-check-input" data-mode="rent" ${(t.modes||[]).includes('rent')?'checked':''}> تأجير</label><label class="small"><input type="checkbox" class="form-check-input" data-mode="service" ${(t.modes||[]).includes('service')?'checked':''}> خدمة كاملة</label></div></div></div>
   <div class="mb-2"><label class="form-label small mb-0">ملاحظة للعميل</label><input class="form-control form-control-sm" id="x_note" value="${esc(t.note||'')}"></div>
   <div class="form-check mb-2"><input class="form-check-input" type="checkbox" id="x_active" ${t.active!==false?'checked':''}><label class="form-check-label small" for="x_active">القالب مفعّل</label></div>
   <div class="table-responsive"><table class="table table-sm"><thead><tr><th>المفتاح</th><th>اسم العمود</th><th>النوع</th><th>مطلوب</th><th>لا يتكرر</th><th>القيم</th><th>أدنى</th><th>أعلى</th><th>طول</th><th>تلميح</th><th></th></tr></thead><tbody id="x_cols"></tbody></table></div>
   <button class="btn btn-sm btn-outline-primary" id="x_add">➕ عمود</button>
   <div class="xt-hint mt-2">تغيير الأعمدة أو ترتيبها أو أنواعها أو اسم الورقة يصنع إصداراً جديداً، ومن بعده تُرفض الملفات المعبّأة على الإصدار القديم. «@أحجام المباني» = القيم من جدول التسعير.</div>
   <div id="x_msg" class="text-danger small mt-2"></div></div>
   <div class="modal-footer"><button class="btn btn-primary" id="x_save">حفظ</button></div></div></div>`;
  document.body.appendChild(d);const tb=d.querySelector('#x_cols');
  const read=()=>{tb.querySelectorAll('tr').forEach(tr=>{const c=cols[+tr.dataset.r],g=k=>tr.querySelector(`[data-c=${k}]`);
    c.k=g('k').value.trim();c.h=g('h').value.trim();c.t=g('t').value;c.req=g('req').checked;c.uniq=g('uniq').checked;c.hint=g('hint').value.trim()||undefined;
    const o=g('opts').value.trim();delete c.src;delete c.opts;if(c.t==='list'){if(o==='@أحجام المباني')c.src='sizes';else c.opts=o.split(/[،,]/).map(s=>s.trim()).filter(Boolean)}
    for(const k of ['min','max','len']){const v=g(k).value;if(v==='')delete c[k];else c[k]=+v}})};
  const draw=()=>{tb.innerHTML=cols.map(row).join('');
    tb.querySelectorAll('[data-rm]').forEach(b=>b.onclick=()=>{read();cols.splice(+b.dataset.rm,1);draw()});
    tb.querySelectorAll('[data-up]').forEach(b=>b.onclick=()=>{read();const i=+b.dataset.up;if(i>0)[cols[i-1],cols[i]]=[cols[i],cols[i-1]];draw()});
    tb.querySelectorAll('[data-dn]').forEach(b=>b.onclick=()=>{read();const i=+b.dataset.dn;if(i<cols.length-1)[cols[i+1],cols[i]]=[cols[i],cols[i+1]];draw()})};
  draw();
  d.querySelector('[data-x]').onclick=()=>d.remove();
  d.querySelector('#x_add').onclick=()=>{read();cols.push({k:'c'+(cols.length+1),h:'',t:'text'});draw()};
  d.querySelector('#x_save').onclick=async()=>{read();const use={};d.querySelectorAll('[data-use]').forEach(s=>use[s.dataset.use]=s.value);
    const p={id:d.querySelector('#x_id').value.trim().toLowerCase(),title:d.querySelector('#x_title').value.trim(),sheet:d.querySelector('#x_sheet').value.trim(),ord:+d.querySelector('#x_ord').value||100,
      note:d.querySelector('#x_note').value.trim(),active:d.querySelector('#x_active').checked,use,modes:[...d.querySelectorAll('[data-mode]:checked')].map(x=>x.dataset.mode),cols,base:n?0:t.ver};
    const b=d.querySelector('#x_save');b.disabled=true;
    try{const r=await xt124Rpc('nv_xtpl_save',{p});d.remove();toast(r.new_version&&!n?'حُفظ — إصدار جديد '+r.ver+' (الملفات القديمة تُرفض الآن)':'حُفظ القالب');X124.list=await xt124Rpc('nv_xtpl_list');xt124Draw()}
    catch(e){d.querySelector('#x_msg').textContent=xt124Err(e);b.disabled=false}}}
</script>
