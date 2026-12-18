<style id="nv-nv126">
.lp58 .rq126h{background:#fff;border:1px solid var(--line);border-radius:18px;padding:16px 20px;margin-bottom:16px;display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;align-items:center}
.lp58 .rq126h div small{display:block;color:var(--mut);font-size:12px}.lp58 .rq126h div b{font-size:18px;color:var(--n1)}
.lp58 .rq126h .prog{grid-column:1/-1;height:8px;background:#e2e8f0;border-radius:99px;overflow:hidden}.lp58 .rq126h .prog i{display:block;height:100%;background:linear-gradient(90deg,var(--sky),var(--pri),var(--pur))}
.lp58 .rq126 .stp textarea,.lp58 .rq126 .stp input[type=text],.lp58 .rq126 .stp input[type=date]{width:100%;border:1.5px solid #d6dee9;border-radius:11px;padding:9px 11px;background:#f8fafc;color:var(--ink);font:inherit}
.lp58 .rq126 .tp{border:1px solid var(--line);border-radius:14px;padding:12px 14px;margin-top:10px;background:#fbfdff}
.lp58 .rq126 .tp .hd{display:flex;justify-content:space-between;gap:8px;flex-wrap:wrap;align-items:center}
.lp58 .rq126 .tp .hd b{font-size:15.5px;color:var(--n1)}
.lp58 .rq126 .chip{display:inline-block;border-radius:99px;padding:2px 10px;font-size:12px;font-weight:700;margin-inline-start:6px}
.lp58 .rq126 .chip.req{background:#fee2e2;color:#991b1b}.lp58 .rq126 .chip.opt{background:#f1f5f9;color:#475569}
.lp58 .rq126 .st{margin-top:8px;font-size:14px;font-weight:700}.lp58 .rq126 .st.ok{color:#15803d}.lp58 .rq126 .st.bad{color:#b91c1c}.lp58 .rq126 .st.none{color:var(--mut);font-weight:600}
.lp58 .rq126 .acts{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px}.lp58 .rq126 .acts .btn{padding:8px 14px;font-size:14px}
.lp58 .rq126 .errs{max-height:240px;overflow:auto;margin-top:8px;border:1px solid #fecaca;border-radius:10px}
.lp58 .rq126 .errs table{width:100%;font-size:13px;border-collapse:collapse}.lp58 .rq126 .errs td,.lp58 .rq126 .errs th{padding:4px 8px;border-bottom:1px solid #fee2e2;text-align:start}
.lp58 .rq126 .lockn{font-size:12.5px;color:#15803d;font-weight:700;margin-top:6px}
.lp58 .rq126 .savebar:not(.on){display:none}
.lp58 .rq126 .savebar{position:sticky;bottom:0;background:#fff;border:2px solid var(--pri);border-radius:14px;padding:10px 14px;display:flex;gap:10px;align-items:center;justify-content:space-between;margin-top:14px;z-index:5}
.lp58 .rq126 .done126{background:#ecfdf5;border:1px solid #a7f3d0;border-radius:14px;padding:12px 14px;margin-top:12px;color:#065f46;font-weight:700}
@media(max-width:900px){.lp58 .rq126 .savebar{bottom:64px}}
</style>
<script id="nv-nv126">
/* NV126 — the client's request page #req/<token>: his project data (the NV125 calculator steps + name / city / start / notes), the
   protected templates his project needs (NV124, by kind and working mode), each downloaded with the request code inside it, filled
   and uploaded. The server (migration 091) checks every file with nv_xtpl_check, stores the good ones and lets them DRIVE the price:
   the buildings file sets the buildings by size and the far ones, the asset register the asset count — those fields are then locked here.
   All calls are anon RPCs with the private token: nv_request_page / nv_request_update / nv_request_upload / nv_request_file_del. */
const PC126={on:false,tok:'',page:null,saved:'',busy:false};
const RQ126_ST={new:'جديد — قيد المراجعة',contacted:'تواصلنا معك',quoted:'أُرسل العرض الرسمي',won:'تم الاتفاق',lost:'مغلق',cancelled:'ملغى'};
LP58_H.req=['طلبك','صفحة طلبك','عدّل بيانات مشروعك، ونزّل القوالب المطلوبة وعبّئها ثم ارفعها — يتحدث السعر من ملفاتك تلقائياً.'];
function rq126Err(m){m=String(m||'');
  if(/invalid link/.test(m))return 'الرابط غير صحيح أو انتهى.';if(/request closed/.test(m))return 'هذا الطلب مغلق ولا يمكن تعديله.';
  if(/too many uploads/.test(m))return 'وصلت إلى حد الرفع اليومي لهذا الطلب — أعد المحاولة غداً.';if(/too many changes/.test(m))return 'وصلت إلى حد التعديلات لهذا الطلب — تواصل معنا.';
  if(/file too large|too many rows/.test(m))return 'الملف كبير جداً (الحد 20 000 سطر).';if(/template not needed/.test(m))return 'هذا القالب غير مطلوب لنوع مشروعك.';
  return typeof pc125Err==='function'?pc125Err(m):m}
{const _v=vHome58;vHome58=function(sub){if(sub!=='req'){PC126.on=false}return _v.apply(this,arguments)}}
/* the page */
rq125Load=async function(){const box=$('#rq125'),t=window.__rq125||'';if(!box)return;PC126.on=false;
  if(!/^[0-9a-f]{64}$/.test(t)){box.innerHTML='<b>الرابط غير صحيح.</b>';return}
  let pg;try{if(!PC125.pub)PC125.pub=await pc125Rpc('nv_price_public');pg=await pc125Rpc('nv_request_page',{p_token:t})}
  catch(e){box.innerHTML=`<b>${esc(rq126Err(e.message))}</b>`;return}
  box.className='rq126';PC126.on=true;PC126.tok=t;rq126Set(pg);rq126Draw()};
function rq126Set(pg){PC126.page=pg;PC125.i=JSON.parse(JSON.stringify(pg.typed||pg.input||{}));const I=PC125.i;
  if(!I.modules)I.modules=[];if(!I.buildings)I.buildings={};for(const s of (PC125.pub&&PC125.pub.sizes)||[])if(I.buildings[s]==null)I.buildings[s]=0;
  PC125.q=pg.quote;PC125.err='';PC126.saved=rq126Key()}
const rq126Proj=()=>{const g=id=>{const x=$('#'+id);return x?x.value.trim():undefined};const P=PC126.page.project||{};
  return {name:g('rqPName')??P.name??'',city:g('rqPCity')??P.city??'',start:g('rqPStart')??P.start??'',sites:g('rqPSites')??P.sites??'',notes:g('rqPNotes')??P.notes??''}};
const rq126Key=()=>JSON.stringify([PC125.i,rq126Proj()]);
/* the input the live price uses: the file counts win where a good file exists */
window.pc125In=function(){const I=PC125.i;if(!PC126.on||!PC126.page)return I;const pi=PC126.page.input||{},ff=pi.from_file||{},o={...I};
  if(ff.buildings&&I.mode==='service'&&pi.mode==='service'){o.buildings=pi.buildings;o.far=pi.far}if(ff.assets)o.assets=pi.assets;return o};
window.pc125After=function(box){if(!PC126.on||!PC126.page)return;const pg=PC126.page,pi=pg.input||{},ff=pi.from_file||{},ed=pg.editable;
  if(ff.buildings&&PC125.i.mode==='service'){box.querySelectorAll('[data-pcb]').forEach(x=>{x.value=+((pi.buildings||{})[x.dataset.pcb])||0;x.disabled=true});const f=$('#pc_far');if(f){f.value=+pi.far||0;f.disabled=true}
    const st=box.querySelector('[data-pcb]');st&&st.closest('.stp').insertAdjacentHTML('beforeend',`<div class="lockn" data-lock126="b">📎 من ملف المباني المرفوع (${ff.buildings} مبنى) — لتغييرها عدّل الملف وارفعه</div>`)}
  if(ff.assets){const a=$('#pc_assets');if(a){a.value=+pi.assets||0;a.disabled=true;a.closest('.stp').insertAdjacentHTML('beforeend',`<div class="lockn" data-lock126="a">📎 عدد الأصول من سجل الأصول المرفوع (${ff.assets} سطراً)</div>`)}}
  if(!ed)box.querySelectorAll('input,select,button').forEach(x=>x.disabled=true);
  box.querySelectorAll('input,select,button').forEach(x=>{if(!x.__r126){x.__r126=1;x.addEventListener('input',rq126Dirty);x.addEventListener('change',rq126Dirty);x.addEventListener('click',()=>setTimeout(rq126Dirty,0))}})};
function rq126Draw(){const box=$('#rq125'),pg=PC126.page;if(!box||!pg)return;document.querySelectorAll('.lp58 > .mbar125').forEach(x=>x.remove());
  const pct=pg.need?Math.round(100*pg.good/pg.need):100;
  box.innerHTML=`<div class="rq126h" data-kpi="rq126" data-val="${esc(pg.code)},${esc(pg.owner_code)},${esc(pg.status)},${pg.good}/${pg.need}">
    <div><small>رقم الطلب</small><b>${esc(pg.code)}</b></div><div><small>رمز المالك</small><b>${esc(pg.owner_code)}</b></div>
    <div><small>الحالة</small><b style="font-size:15px">${esc(RQ126_ST[pg.status]||pg.status)}</b></div><div><small>الملفات المطلوبة</small><b>${pg.good} / ${pg.need}</b></div>
    <div class="prog" aria-hidden="true"><i style="width:${pct}%"></i></div></div>${pc125Shell()}`;
  pc125Draw();pc125Res()}
/* the side column under the steps: project data, templates, save bar */
function rq126Side(){const box=$('#pc125Req'),pg=PC126.page;if(!box||!pg)return;const P=rq126Proj(),ed=pg.editable;
  const f=(id,l,v,o={})=>`<div class="fld"><label for="${id}">${l}</label>${o.area?`<textarea id="${id}" maxlength="2000" rows="3" ${ed?'':'disabled'}>${esc(v||'')}</textarea>`:`<input id="${id}" type="${o.type||'text'}" maxlength="160" value="${esc(v||'')}" ${ed?'':'disabled'}>`}</div>`;
  const kindChanged=pg.mode!==PC125.i.mode||pg.kind!==PC125.i.kind;
  box.innerHTML=`<div class="stp"><h3><i>5</i>بيانات المشروع</h3><p>تساعدنا في إعداد العرض الرسمي.</p>
    <div class="row">${f('rqPName','اسم المشروع',P.name)}${f('rqPCity','المدينة / المنطقة',P.city||pg.city)}</div>
    <div class="row">${f('rqPStart','تاريخ البدء المتوقع',P.start,{type:'date'})}${f('rqPSites','عدد المواقع أو المجمّعات (اختياري)',P.sites)}</div>${f('rqPNotes','ملاحظات',P.notes,{area:1})}</div>
   <div class="stp" id="rq126T"><h3><i>6</i>ملفات المشروع</h3><p>نزّل كل قالب وعبّئه دون تغيير أعمدته ثم ارفعه هنا — يُفحص فوراً، ويتحدث السعر من الملف السليم.</p>
    ${kindChanged?`<div class="lockn" style="color:#b45309" data-k126>⚠️ غيّرت طريقة العمل أو نوع المشروع — احفظ أولاً لتظهر القوالب المطلوبة له.</div>`:''}
    ${(pg.templates||[]).map(rq126Tpl).join('')||'<div class="st none">لا توجد قوالب مطلوبة لهذا النوع.</div>'}
    <input type="file" id="rq126File" accept=".xlsx,.xls" hidden></div>
   ${pg.ready&&pg.need?`<div class="done126" data-ready126>✅ اكتملت الملفات المطلوبة — أصدر عرض السعر الرسمي الآن من الخطوة 7 أدناه.</div>`:''}
   ${ed?`<div class="savebar" id="rq126Bar"><span id="rq126Msg" role="status">كل التعديلات محفوظة.</span><button type="button" class="btn pri" id="rq126Save" disabled>💾 حفظ التعديلات</button></div>`:`<div class="done126" style="background:#f1f5f9;color:#334155;border-color:#e2e8f0">هذا الطلب ${esc(RQ126_ST[pg.status]||'')} — للاستفسار تواصل معنا.</div>`}`;
  box.querySelectorAll('#rqPName,#rqPCity,#rqPStart,#rqPSites,#rqPNotes').forEach(x=>x.addEventListener('input',rq126Dirty));
  const sv=$('#rq126Save');sv&&(sv.onclick=rq126Save);
  box.querySelectorAll('[data-dl126]').forEach(b=>b.onclick=()=>rq126Down(b.dataset.dl126,b));
  box.querySelectorAll('[data-up126]').forEach(b=>b.onclick=()=>{if(rq126Key()!==PC126.saved&&!confirm('لديك تعديلات غير محفوظة — سيتم رفع الملف أولاً ثم يمكنك الحفظ. متابعة؟'))return;const i=$('#rq126File');i.dataset.tpl=b.dataset.up126;i.value='';i.click()});
  box.querySelectorAll('[data-rm126]').forEach(b=>b.onclick=()=>rq126Del(b.dataset.rm126));
  const fi=$('#rq126File');fi&&(fi.onchange=()=>{const fl=fi.files[0];if(fl)rq126Up(fi.dataset.tpl,fl)});
  rq126Dirty()}
function rq126Tpl(t){const pg=PC126.page,f=(pg.files||{})[t.id],ed=pg.editable;
  let st='<div class="st none">لم يُرفع بعد.</div>';
  if(f){st=f.ok?`<div class="st ok">✅ سليم — ${f.rows} سطراً (${esc(f.file_name||'')})${f.stale?' • <span style="color:#b45309">صدر إصدار أحدث من القالب</span>':''}</div>`
    :`<div class="st bad">⛔ ${esc(f.msg||'الملف غير سليم')}</div>${f.errors&&f.errors.length?`<div class="errs"><table><thead><tr><th>السطر</th><th>العمود</th><th>الخطأ</th><th>القيمة</th></tr></thead><tbody>${f.errors.slice(0,50).map(e=>`<tr data-err126><td>${e.r}</td><td>${esc(e.h)}</td><td>${esc(e.m)}</td><td>${esc(e.v||'')}</td></tr>`).join('')}</tbody></table></div>${f.total_errors>50?`<div class="st none" style="font-size:12.5px">تُعرض أول 50 من ${f.total_errors} خطأ.</div>`:''}`:''}`}
  return `<div class="tp" data-tp126="${esc(t.id)}" data-st="${f?(f.ok?'ok':'bad'):'none'}"><div class="hd"><div><b>${esc(t.title)}</b><span class="chip ${t.need==='req'?'req':'opt'}">${t.need==='req'?'مطلوب':'اختياري'}</span></div><small style="color:var(--mut)">الإصدار ${t.ver} • ${t.cols.length} عموداً</small></div>
   ${t.note?`<div style="color:var(--mut);font-size:13.5px;margin-top:4px">${esc(t.note)}</div>`:''}${st}
   <div class="acts"><button type="button" class="btn out" data-dl126="${esc(t.id)}">⬇️ تنزيل القالب</button>${ed?`<button type="button" class="btn pri" data-up126="${esc(t.id)}">⬆️ ${f?'رفع ملف جديد':'رفع الملف'}</button>${f?`<button type="button" class="btn out" data-rm126="${esc(t.id)}">🗑️ حذف</button>`:''}`:''}</div></div>`}
function rq126Dirty(){const m=$('#rq126Msg'),b=$('#rq126Save');if(!m||!b)return;const d=rq126Key()!==PC126.saved;b.disabled=!d||PC126.busy;m.textContent=d?'لديك تعديلات غير محفوظة.':'كل التعديلات محفوظة.';m.style.color=d?'#b45309':'';const bar=$('#rq126Bar');bar&&bar.classList.toggle('on',d||PC126.busy)}
async function rq126Save(){const b=$('#rq126Save');if(!b)return;PC126.busy=true;b.disabled=true;b.textContent='جارٍ الحفظ…';
  try{const pg=await pc125Rpc('nv_request_update',{p_token:PC126.tok,p:{input:PC125.i,project:rq126Proj()}});rq126Set(pg);rq126Draw();toast('✅ حُفظ — السعر محدَّث')}
  catch(e){const m=$('#rq126Msg');m&&(m.textContent=rq126Err(e.message),m.style.color='#b91c1c');b.textContent='💾 حفظ التعديلات'}
  PC126.busy=false;rq126Dirty()}
async function rq126Down(id,b){const pg=PC126.page,t=(pg.templates||[]).find(x=>x.id===id);if(!t)return;b.disabled=true;const o=b.textContent;b.textContent='⏳ جارٍ التجهيز…';
  try{download(await xt124Build(t,{req:pg.code}),xt124Name(t,pg.code))}catch(e){alert('تعذّر تجهيز القالب: '+(e.message||e))}b.disabled=false;b.textContent=o}
async function rq126Up(id,file){const pg=PC126.page,t=(pg.templates||[]).find(x=>x.id===id),card=document.querySelector(`[data-tp126="${id}"]`);if(!t)return;
  card&&card.insertAdjacentHTML('beforeend','<div class="st none" data-up126w>⏳ جارٍ قراءة الملف وفحصه…</div>');
  try{const p=await xt124Read(file,t);p.file=file.name;const keep=rq126Key()!==PC126.saved?{i:PC125.i,p:rq126Proj()}:null;
    const r=await pc125Rpc('nv_request_upload',{p_token:PC126.tok,p_tpl:id,p});rq126Set(r);
    if(keep){PC125.i=keep.i;PC126.page.project={...PC126.page.project,...keep.p}}
    rq126Draw();const f=(PC126.page.files||{})[id];toast(f&&f.ok?'✅ الملف سليم — تحدث السعر':'⛔ الملف غير سليم — راجع الأخطاء');
    const c=document.querySelector(`[data-tp126="${id}"]`);c&&c.scrollIntoView({behavior:'smooth',block:'center'})}
  catch(e){const w=document.querySelector('[data-up126w]');w&&(w.className='st bad',w.textContent='⛔ '+rq126Err(e.message))}}
async function rq126Del(id){if(!confirm('حذف الملف المرفوع؟ تعود الأعداد إلى ما كتبته يدوياً.'))return;
  try{const pg=await pc125Rpc('nv_request_file_del',{p_token:PC126.tok,p_tpl:id});rq126Set(pg);rq126Draw()}catch(e){alert(rq126Err(e.message))}}

/* the team page: files of each request + read a stored file back as Excel */
{const _d=rq125Draw;rq125Draw=function(){_d.apply(this,arguments);const L=RQ125.list||[];
  document.querySelectorAll('#rq125T tr[data-rqrow]').forEach(tr=>{const r=L.find(x=>x.id===tr.dataset.rqrow);if(!r)return;const td=tr.children[0];if(td.querySelector('[data-rq126f]'))return;
    const fl=r.files||[],pj=r.project||{};
    td.insertAdjacentHTML('beforeend',`<div class="small mt-1" data-rq126f="${fl.length}">${pj.name?`<div class="text-primary">📁 ${esc(pj.name)}</div>`:''}${r.ready_at?'<span class="badge text-bg-success">الملفات مكتملة</span> ':''}${fl.map(f=>`<a href="#" class="me-1 ${f.ok?'text-success':'text-danger'}" data-rq126x="${esc(r.id)}|${esc(f.tpl)}" title="${esc(f.file||'')}">${f.ok?'✅':'⛔'} ${esc(f.tpl)} (${f.rows})</a>`).join('')}</div>`)});
  document.querySelectorAll('[data-rq126x]').forEach(a=>a.onclick=async e=>{e.preventDefault();const [id,tpl]=a.dataset.rq126x.split('|');
    try{const d=await rq125Rpc('nv_request_file_get',{p_id:id,p_tpl:tpl});await needXLSX();const ws=XLSX.utils.aoa_to_sheet([d.headers,...(d.rows||[])]);ws['!views']=[{RTL:true}];
      const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,ws,String(d.sheet||tpl).slice(0,31));
      if(!d.ok&&d.errors&&d.errors.length)XLSX.utils.book_append_sheet(wb,XLSX.utils.json_to_sheet(d.errors.map(x=>({'السطر':x.r,'العمود':x.h,'الخطأ':x.m,'القيمة':x.v||''}))),'الأخطاء');
      const r=(RQ125.list||[]).find(x=>x.id===id);XLSX.writeFile(wb,`${(r&&r.code)||'request'}-${tpl}.xlsx`)}catch(er){toast(er.message)}})}}
</script>
