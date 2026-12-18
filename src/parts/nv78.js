<style id="nv-nv78">
.b78-k{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin-bottom:14px}
.b78-k>div{background:var(--bs-body-bg);border:1px solid var(--bs-border-color);border-radius:14px;padding:10px 14px}
.b78-k b{display:block;font-size:1.25rem;font-variant-numeric:tabular-nums}.b78-k span{font-size:.8rem;color:var(--bs-secondary-color)}
.b78-k .bad b{color:#b42318}.b78-k .ok b{color:#15803d}
.b78-tabs{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:12px}.b78-tabs button{border:0;border-radius:999px;padding:6px 16px;font-weight:700;background:var(--bs-tertiary-bg)}
.b78-tabs button.on{background:linear-gradient(90deg,#2563eb,#7c3aed);color:#fff}
.b78-chip{display:inline-block;font-size:.72rem;border-radius:999px;padding:1px 9px;font-weight:700}
.b78-chip.issued{background:#fef3c7;color:#92400e}.b78-chip.partial{background:#dbeafe;color:#1d4ed8}.b78-chip.paid{background:#dcfce7;color:#15803d}.b78-chip.credited,.b78-chip.void{background:#fee2e2;color:#b42318}
.b78-chip.credit{background:#ede9fe;color:#6d28d9}.b78-chip.planned{background:#e2e8f0;color:#334155}.b78-chip.invoiced{background:#dcfce7;color:#15803d}.b78-chip.skipped{background:#f1f5f9;color:#94a3b8}.b78-chip.late{background:#fee2e2;color:#b42318}
tr.b78-due td{background:#fffbeb!important}
.b78-tot{background:var(--bs-tertiary-bg);border-radius:10px;padding:8px 12px;font-variant-numeric:tabular-nums}
.ob78 .st{display:flex;gap:12px;align-items:flex-start;padding:12px 0;border-bottom:1px solid var(--bs-border-color)}
.ob78 .st:last-child{border-bottom:0}
.ob78 .n{flex:0 0 32px;height:32px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-weight:800;background:#e2e8f0;color:#334155}
.ob78 .st[data-done="1"] .n{background:#16a34a;color:#fff}.ob78 .st[data-done="1"] .n:before{content:"✓"}.ob78 .st[data-done="1"] .n span{display:none}
.ob78 .st .b{flex:1;min-width:0}.ob78 .st h6{margin:2px 0 4px;font-weight:800}
.ob78 .bar{height:8px;border-radius:999px;background:#e2e8f0;overflow:hidden;margin:6px 0 2px}.ob78 .bar i{display:block;height:100%;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
/* the invoice itself (admin print window and the public page) */
.inv78{font-family:Cairo,Tahoma,sans-serif;color:#0f172a;font-size:13px;line-height:1.6}
.inv78 .hd{display:flex;justify-content:space-between;gap:16px;align-items:flex-start;border-bottom:3px solid #1e3a8a;padding-bottom:10px;margin-bottom:12px}
.inv78 .hd h1{font-size:20px;margin:0}.inv78 .hd .en{direction:ltr;text-align:left;color:#475569}
.inv78 .qr svg{width:120px;height:120px}
.inv78 .grid2{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-bottom:12px}
.inv78 .box{border:1px solid #cbd5e1;border-radius:10px;padding:8px 12px}.inv78 .box h4{font-size:12px;margin:0 0 4px;color:#1e3a8a}
.inv78 table.l{width:100%;border-collapse:collapse;margin-bottom:10px}.inv78 table.l th,.inv78 table.l td{border:1px solid #cbd5e1;padding:5px 8px;text-align:start;vertical-align:top}
.inv78 table.l th{background:#eef2ff;font-size:12px}.inv78 .num{font-variant-numeric:tabular-nums;text-align:end;white-space:nowrap}
.inv78 table.t{margin-inline-start:auto;border-collapse:collapse;min-width:300px}.inv78 table.t td{padding:4px 10px;border-bottom:1px solid #e2e8f0}.inv78 table.t tr.g td{font-weight:800;border-top:2px solid #0f172a;font-size:15px}
.inv78 .mut{color:#64748b;font-size:11px}.inv78 span[dir=ltr],.inv78 b[dir=ltr]{white-space:nowrap;unicode-bidi:isolate}.inv78 .lw{overflow-x:auto;margin-bottom:10px}.inv78 .lw table.l{margin-bottom:0}
@media (max-width:640px){.inv78 .grid2{grid-template-columns:1fr}.inv78 .hd{flex-wrap:wrap}.inv78 table.t{min-width:0;width:100%}}.inv78 .hash{font-family:ui-monospace,Menlo,monospace;font-size:10px;word-break:break-all;direction:ltr;color:#64748b}
.inv78 .stamp{display:inline-block;border:2px solid #15803d;color:#15803d;border-radius:8px;padding:2px 10px;font-weight:800;transform:rotate(-4deg)}
.inv78 .stamp.cr{border-color:#b42318;color:#b42318}
@media print{.iv78-body .noprint{display:none!important}.iv78-body .ct76 .card{box-shadow:none;border:0;padding:0}.iv78-body{background:#fff}}
</style>
<script id="nv-nv78">
/* NV78 — phase 5: tax invoices with VAT 15 % (QR of the simplified tax invoice), payments by every method, payment plans, onboarding wizard.
   Provider side (platform owner): page «الفواتير والمدفوعات» #admin/billing (migration 060 in the provider project): invoices issued from a
   contract or by hand, never edited — a mistake is cancelled with a credit note; payments by transfer / cash / cheque recorded by hand,
   card / mada / Apple Pay / STC Pay through the gateway function solvix-pay (Moyasar); a payment plan per client generated from its contract.
   Public page #invoice/<token> (no account): the invoice, print / PDF, «ادفع الآن» through the gateway's hosted page, bank details.
   Clients page: «🚀 التهيئة» per client = the onboarding wizard (setup level, account, contract, first project, buildings file, first invoice). */
const B78={tab:'inv',c:'',s:'',pc:'',rows:null};
const INV78_ST={issued:'غير مدفوعة',partial:'مدفوعة جزئياً',paid:'مدفوعة',credited:'أُلغيت بإشعار دائن'};
const PM78={bank:'تحويل بنكي',card:'بطاقة ائتمانية',mada:'مدى',applepay:'Apple Pay',stcpay:'STC Pay',cash:'نقداً',cheque:'شيك',other:'أخرى'};
const PL78_ST={planned:'مخطّطة',invoiced:'صدرت فاتورتها',skipped:'متخطّاة'};
const FREQ78={once:['دفعة واحدة',0],monthly:['شهرية',1],quarterly:['ربع سنوية',3],semiannual:['نصف سنوية',6],yearly:['سنوية',12],milestone:['حسب الإنجاز (النموذج 2)',-1]};
const B78_ERR={'seller VAT number required':'أكمل بيانات البائع ورقمه الضريبي في تبويب «بيانات البائع» أولاً.','invalid VAT number':'الرقم الضريبي 15 رقماً يبدأ بـ 3 وينتهي بـ 3.','invalid IBAN':'الآيبان السعودي: SA ثم 22 رقماً.',
 'line description required':'اكتب وصف كل بند.','invalid line amount':'الكمية أكبر من صفر والسعر ليس سالباً.','invoice total must be positive':'إجمالي الفاتورة يجب أن يكون أكبر من صفر.','invoice lines required':'أضف بنداً واحداً على الأقل.',
 'void payments first':'ألغِ الدفعات المسجلة على الفاتورة أولاً، ثم أصدر الإشعار الدائن.','invoice already credited':'الفاتورة أُلغيت بإشعار دائن من قبل.','reason required':'اكتب السبب (3 أحرف على الأقل).',
 'more than remaining':'المبلغ أكبر من المتبقي على الفاتورة.','invoice credited':'الفاتورة ملغاة بإشعار دائن.','invalid amount':'المبلغ غير صحيح.','due date and label required':'لكل دفعة تاريخ ووصف.','plan row not open':'هذه الدفعة صدرت فاتورتها أو تخطّيتها.',
 'only the platform owner':'هذه الصفحة لمالك المنصة فقط.','gateway off':'الدفع الإلكتروني غير مفعّل — استخدم التحويل البنكي.','gateway not configured':'بوابة الدفع غير مهيّأة بعد — استخدم التحويل البنكي أو تواصل مع المزوّد.','invoice paid':'الفاتورة مدفوعة بالكامل.',
 'gateway error':'تعذّر الاتصال ببوابة الدفع — حاول بعد قليل.','mail not configured':'البريد غير مهيّأ في دالة solvix-pay (RESEND_API_KEY / MAIL_FROM).','mail failed':'تعذّر إرسال البريد.','invalid link':'رابط الفاتورة غير صالح.','invalid base':'رابط الموقع غير صالح.'};
const b78Err=m=>Object.entries(B78_ERR).find(([k])=>String(m||'').includes(k))?.[1]||String(m||'تعذّر إتمام الطلب');
PAGE_META.billing=['bi-receipt','الفواتير الضريبية والدفعات وخطط الدفع لكل عميل — لا تُعدَّل الفاتورة بعد إصدارها، وتُلغى بإشعار دائن'];
const day78=()=>new Date(Date.now()+3*3600e3).toISOString().slice(0,10);
const inv78Link=tok=>location.origin+location.pathname+'#invoice/'+tok;
async function b78Rpc(fn,args){const r=await (await Cloud.sb()).rpc(fn,args||{});if(r.error)throw Error(r.error.message);return r.data}
async function b78Fn(body,client){const c=client||await Cloud.sb();const {data,error}=await c.functions.invoke('solvix-pay',{body});
  if(error){let m=error.message;try{const j=await error.context.json();m=j.error||m}catch(e){}throw Error(m)}if(!data||!data.ok)throw Error(data&&data.error||'failed');return data}
const left78=i=>i.kind==='invoice'&&i.status!=='credited'?Math.round((+i.total-+i.paid)*100)/100:0;
const late78=i=>left78(i)>0&&i.due_date&&i.due_date<day78();
/* ---------- the invoice document (shared by the admin print window and the public page) ---------- */
function inv78Doc(v,qr){const s=v.seller||{},b=v.buyer||{},cr=v.kind==='credit';
  const title=cr?['إشعار دائن','Credit Note']:v.simplified?['فاتورة ضريبية مبسطة','Simplified Tax Invoice']:['فاتورة ضريبية','Tax Invoice'];
  const ln=(v.lines||[]).map((l,i)=>{const vt=Math.round(+l.a*(+v.vat_pct)/100*100)/100;return `<tr><td>${i+1}</td><td>${esc(l.t)}</td><td class="num">${esc(+l.q)}</td><td class="num">${money76(l.p)}</td><td class="num">${money76(l.a)}</td><td class="num">${money76(vt)}</td><td class="num">${money76(+l.a+vt)}</td></tr>`}).join('');
  const pays=(v.payments||[]);
  return `<div class="inv78" dir="rtl"><div class="hd"><div><h1>${esc(s.name||'')}</h1>${s.name_en?`<div class="en">${esc(s.name_en)}</div>`:''}
   <div>الرقم الضريبي: <b dir="ltr">${esc(s.vat_no||'')}</b>${s.cr_no?` · السجل التجاري: <span dir="ltr">${esc(s.cr_no)}</span>`:''}</div>${s.address||s.city?`<div class="mut">${esc([s.address,s.city].filter(Boolean).join('، '))}</div>`:''}</div>
   <div style="text-align:center"><div style="font-size:18px;font-weight:800">${title[0]}</div><div class="en" style="direction:ltr">${title[1]}</div>
   ${v.status==='paid'?'<div class="stamp" style="margin-top:6px">مدفوعة · PAID</div>':v.status==='credited'?'<div class="stamp cr" style="margin-top:6px">ملغاة · CANCELLED</div>':''}</div>
   <div class="qr">${qr||''}</div></div>
   <div class="grid2"><div class="box"><h4>بيانات ${cr?'الإشعار':'الفاتورة'}</h4><div>الرقم: <b dir="ltr">${esc(v.no)}</b></div><div>تاريخ الإصدار: <span dir="ltr">${esc(new Date(v.issue_at).toLocaleString('en-GB',{timeZone:'Asia/Riyadh'}))}</span></div>
     ${v.supply_from||v.supply_to?`<div>فترة التوريد: <span dir="ltr">${esc(v.supply_from||'—')} → ${esc(v.supply_to||'—')}</span></div>`:''}${!cr&&v.due_date?`<div>تاريخ الاستحقاق: <span dir="ltr">${esc(v.due_date)}</span></div>`:''}
     ${v.ref_no?`<div>عن الفاتورة: <b dir="ltr">${esc(v.ref_no)}</b></div>`:''}${v.credit_no?`<div>الإشعار الدائن: <b dir="ltr">${esc(v.credit_no)}</b></div>`:''}</div>
    <div class="box"><h4>العميل (المشتري)</h4><div><b>${esc(b.name||'')}</b></div>${b.vat_no?`<div>الرقم الضريبي: <span dir="ltr">${esc(b.vat_no)}</span></div>`:''}${b.cr_no?`<div>السجل التجاري: <span dir="ltr">${esc(b.cr_no)}</span></div>`:''}
     ${b.address||b.city?`<div class="mut">${esc([b.address,b.city].filter(Boolean).join('، '))}</div>`:''}</div></div>
   <div class="lw"><table class="l"><thead><tr><th>#</th><th>الوصف</th><th>الكمية</th><th>سعر الوحدة</th><th>المبلغ قبل الضريبة</th><th>الضريبة ${esc(+v.vat_pct)}%</th><th>الإجمالي</th></tr></thead><tbody>${ln}</tbody></table></div>
   <table class="t"><tr><td>الإجمالي غير شامل الضريبة</td><td class="num">${money76(v.subtotal)} ر.س</td></tr><tr><td>ضريبة القيمة المضافة ${esc(+v.vat_pct)}%</td><td class="num">${money76(v.vat)} ر.س</td></tr>
    <tr class="g"><td>الإجمالي شامل الضريبة</td><td class="num">${money76(v.total)} ر.س</td></tr>
    ${!cr&&pays.length?pays.map(p=>`<tr><td class="mut">دفعة ${esc(PM78[p.method]||p.method)} — <span dir="ltr">${esc(p.paid_on)}</span></td><td class="num mut">${money76(p.amount)}</td></tr>`).join('')+`<tr><td><b>المتبقي</b></td><td class="num"><b>${money76(v.remaining??(+v.total-+v.paid))} ر.س</b></td></tr>`:''}</table>
   ${v.note?`<p class="mut">${esc(v.note)}</p>`:''}${!cr&&s.iban&&+(v.remaining??(+v.total-+v.paid))>0?`<div class="box" style="margin-top:10px"><h4>للتحويل البنكي</h4><div>${esc(s.bank||'')} — الآيبان: <b dir="ltr">${esc(s.iban)}</b> — باسم: ${esc(s.name||'')}</div><div class="mut">اكتب رقم الفاتورة ${esc(v.no)} في بيان التحويل.</div></div>`:''}
   ${s.footer?`<p class="mut" style="margin-top:10px;white-space:pre-wrap">${esc(s.footer)}</p>`:''}${v.hash?`<div class="hash">SHA-256: ${esc(v.hash)}</div>`:''}</div>`}
async function inv78Qr(v){try{await needQR();return qrSvg(v.qr)}catch(e){return ''}}
async function inv78Print(v){const qr=await inv78Qr(v),w=window.open('','_blank');if(!w)return toast('اسمح بالنوافذ المنبثقة لطباعة الفاتورة.');
  const css=(document.getElementById('nv-nv78')||{}).textContent||'';
  w.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>${esc(v.no)}</title><link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;700;800&display=swap" rel="stylesheet"><style>${css}@page{size:A4;margin:14mm}body{margin:0}</style></head><body>${inv78Doc(v,qr)}<script>document.fonts&&document.fonts.ready.then(()=>setTimeout(()=>print(),300))<\/script></body></html>`);w.document.close()}
/* ---------- payment plan from a contract ---------- */
function plan78(terms,freq,start,total,n){const rows=[],fee=Math.round((+total||0)*100)/100,st=start||terms.starts_at||day78(),end=terms.ends_at||st,step=(FREQ78[freq]||FREQ78.once)[1];
  const add=(d,m)=>{const x=new Date(d+'T00:00:00Z');x.setUTCMonth(x.getUTCMonth()+m);return x.toISOString().slice(0,10)};
  let k;if(step===0)k=1;else if(step<0)k=Math.max(1,Math.min(20,+n||3));else{let m=0;while(add(st,m*step)<=end&&m<60)m++;k=Math.max(1,m)}
  const part=Math.floor(fee/k*100)/100;
  for(let i=0;i<k;i++){const amt=i<k-1?part:Math.round((fee-part*(k-1))*100)/100,d=step>0?add(st,i*step):st;
    const label=step===0?`اشتراك Solvix من ${st} إلى ${end}`:step<0?`الدفعة ${i+1} من ${k} — عند إنجاز ${Math.round((i+1)*100/k)}% من نطاق العقد`:`اشتراك Solvix — الدفعة ${i+1} من ${k} (${d} → ${i<k-1?add(st,(i+1)*step):end})`;
    rows.push({due_date:d,label,amount:amt})}
  return rows}
/* ---------- the billing page ---------- */
async function vBilling78(){
  if(!platOn())return go('#admin');adminShell('billing','الفواتير والمدفوعات',`<div id="b78">${skel(260)}</div>`);
  let D;try{D=await b78Rpc('nv_billing_list')}catch(e){const b=$('#b78');if(b)b.innerHTML=`<div class="alert alert-danger">${esc(b78Err(e.message))}${/function|does not exist|schema cache/.test(e.message)?' — شغّل ترقية 060 (الفواتير) في مشروع المزوّد.':''}</div>`;return}
  if(!$('#b78'))return;B78.D=D;const inv=D.invoices||[],cl=new Map((D.clients||[]).map(c=>[c.id,c])),real=inv.filter(i=>i.kind==='invoice'&&i.status!=='credited');
  const sum=a=>Math.round(a.reduce((s,x)=>s+(+x||0),0)*100)/100,tot=sum(real.map(i=>i.total)),pd=sum(real.map(i=>i.paid)),late=real.filter(late78),due=(D.plans||[]).filter(p=>p.status==='planned'&&p.due_date<=day78());
  const cfg=D.cfg||{},ready=!!(cfg.seller_ar&&/^3\d{13}3$/.test(cfg.vat_no||''));
  $('#b78').innerHTML=`${ready?'':`<div class="alert alert-warning d-flex align-items-center gap-2"><i class="bi bi-exclamation-triangle"></i><div class="flex-grow-1">لا يمكن إصدار فاتورة ضريبية قبل إدخال اسم البائع ورقمه الضريبي.</div><button class="btn btn-sm btn-warning" data-b78t="cfg">إكمال بيانات البائع</button></div>`}
   <div class="b78-k" data-kpi="bill78" data-val="${real.length},${tot},${pd},${Math.round((tot-pd)*100)/100},${late.length}">
    <div><span>فواتير سارية</span><b>${nf(real.length)}</b></div><div><span>الإجمالي شامل الضريبة</span><b>${money76(tot)}</b></div><div class="ok"><span>المحصَّل</span><b>${money76(pd)}</b></div>
    <div><span>المستحق</span><b>${money76(tot-pd)}</b></div><div class="${late.length?'bad':''}"><span>متأخرة عن الاستحقاق</span><b>${nf(late.length)}</b></div><div class="${due.length?'bad':''}"><span>دفعات مستحقة لم تُفوتَر</span><b data-b78due>${nf(due.length)}</b></div></div>
   <div class="b78-tabs">${[['inv','🧾 الفواتير'],['plan','📅 خطط الدفع'],['pay','💵 المدفوعات'],['cfg','🏢 بيانات البائع والبوابة']].map(([k,l])=>`<button type="button" data-b78t="${k}" class="${B78.tab===k?'on':''}">${l}</button>`).join('')}</div>
   <div id="b78b"></div>`;
  $$('[data-b78t]').forEach(b=>b.onclick=()=>{B78.tab=b.dataset.b78t;vBilling78()});
  const box=$('#b78b'),copts=(sel,all)=>`${all?`<option value="">${all}</option>`:''}${(D.clients||[]).map(c=>`<option value="${esc(c.id)}" ${sel===c.id?'selected':''}>${esc(c.name)}</option>`).join('')}`;
  if(B78.tab==='inv'){
    const L=inv.filter(i=>(!B78.c||i.client_id===B78.c)&&(!B78.s||(B78.s==='late'?late78(i):B78.s==='credit'?i.kind==='credit':i.kind==='invoice'&&i.status===B78.s)));
    box.innerHTML=`<div class="d-flex flex-wrap gap-2 mb-2"><select class="form-select form-select-sm" style="max-width:260px" id="b78c">${copts(B78.c,'كل العملاء')}</select>
     <select class="form-select form-select-sm" style="max-width:220px" id="b78s"><option value="">كل الحالات</option>${Object.entries(INV78_ST).map(([k,l])=>`<option value="${k}" ${B78.s===k?'selected':''}>${l}</option>`).join('')}<option value="late" ${B78.s==='late'?'selected':''}>متأخرة</option><option value="credit" ${B78.s==='credit'?'selected':''}>الإشعارات الدائنة</option></select>
     <button class="btn btn-primary btn-sm ms-auto" id="b78new" ${ready?'':'disabled'}><i class="bi bi-plus-lg"></i> فاتورة جديدة</button><button class="btn btn-outline-secondary btn-sm" id="b78xl"><i class="bi bi-file-earmark-excel"></i> Excel</button></div>
     ${L.length?`<div class="table-responsive"><table class="table table-sm align-middle" id="b78T"><thead><tr><th>الرقم</th><th>العميل</th><th>الإصدار</th><th>الاستحقاق</th><th class="text-end">الإجمالي</th><th class="text-end">المدفوع</th><th>الحالة</th><th></th></tr></thead><tbody>
     ${L.map(i=>{const c=cl.get(i.client_id)||{},lf=left78(i);return `<tr data-b78row="${esc(i.id)}" data-st="${i.kind==='credit'?'credit':esc(i.status)}"><td><b dir="ltr">${esc(i.no)}</b>${i.sent_at?'<div class="small text-muted">📧 أُرسلت</div>':''}${i.viewed_at?'<div class="small text-muted">👁️ فتحها العميل</div>':''}</td><td>${esc(c.name||(i.buyer||{}).name||'')}${!i.client_id&&i.request_id?' <span class="badge text-bg-light">طلب سعر</span>':''}</td><td>${esc(fmtYmd(i.issue_at))}</td>
      <td>${i.kind==='credit'?'—':esc(i.due_date||'')}${late78(i)?' <span class="b78-chip late">متأخرة</span>':''}</td><td class="num text-end">${money76(i.total)}</td><td class="num text-end">${i.kind==='credit'?'—':money76(i.paid)}</td>
      <td>${i.kind==='credit'?'<span class="b78-chip credit">إشعار دائن</span>':`<span class="b78-chip ${esc(i.status)}">${esc(INV78_ST[i.status]||i.status)}</span>`}${i.reason?`<div class="small text-muted">${esc(i.reason)}</div>`:''}</td>
      <td class="text-nowrap"><button class="btn btn-sm btn-outline-secondary" data-b78print="${esc(i.id)}" title="طباعة / PDF"><i class="bi bi-printer"></i></button> <button class="btn btn-sm btn-outline-secondary" data-b78copy="${esc(i.id)}" title="نسخ رابط العميل"><i class="bi bi-link-45deg"></i></button>
       <button class="btn btn-sm btn-outline-primary" data-b78send="${esc(i.id)}" title="إرسال بالبريد للعميل"><i class="bi bi-envelope"></i></button>${lf>0?` <button class="btn btn-sm btn-outline-success" data-b78pay="${esc(i.id)}">💵 دفعة</button>`:''}
       ${i.kind==='invoice'&&i.status!=='credited'&&!(+i.paid>0)?` <button class="btn btn-sm btn-outline-danger" data-b78cr="${esc(i.id)}" title="إلغاء بإشعار دائن">↩️</button>`:''}</td></tr>`}).join('')}</tbody></table></div>`:emptyBox('bi-receipt','لا توجد فواتير','أصدر فاتورة من «فاتورة جديدة» أو من خطة دفع العميل.')}`;
    $('#b78c').onchange=e=>{B78.c=e.target.value;vBilling78()};$('#b78s').onchange=e=>{B78.s=e.target.value;vBilling78()};
    $('#b78new').onclick=()=>b78New(D,B78.c);
    $('#b78xl').onclick=()=>xlsx78([['رقم','النوع','العميل','الرقم الضريبي للعميل','تاريخ الإصدار','الاستحقاق','قبل الضريبة','الضريبة','الإجمالي','المدفوع','الحالة'],...L.map(i=>[i.no,i.kind==='credit'?'إشعار دائن':i.simplified?'مبسطة':'ضريبية',(cl.get(i.client_id)||{}).name||(i.buyer||{}).name||'',(i.buyer||{}).vat_no||'',fmtYmd(i.issue_at),i.due_date||'',+i.subtotal,+i.vat,+i.total,+i.paid,i.kind==='credit'?'إشعار دائن':INV78_ST[i.status]])],'الفواتير');
    const byId=id=>inv.find(x=>x.id===id),ref=id=>inv.find(x=>x.ref_id===id);
    $$('[data-b78print]').forEach(b=>b.onclick=()=>{const v=byId(b.dataset.b78print);inv78Print({...v,ref_no:(byId(v.ref_id)||{}).no,credit_no:(ref(v.id)||{}).no,remaining:left78(v),payments:(D.payments||[]).filter(p=>p.invoice_id===v.id&&p.status==='posted')})});
    $$('[data-b78copy]').forEach(b=>b.onclick=async()=>{const l=inv78Link(byId(b.dataset.b78copy).token);try{await navigator.clipboard.writeText(l);toast('تم نسخ رابط الفاتورة.')}catch(e){prompt('انسخ الرابط:',l)}});
    $$('[data-b78send]').forEach(b=>b.onclick=async()=>{const v=byId(b.dataset.b78send),c=cl.get(v.client_id)||{};if(!confirm(`إرسال ${v.no} بالبريد إلى ${c.email}${(c.cc||[]).length?' (نسخة: '+c.cc.join('، ')+')':''}؟`))return;b.disabled=true;
      try{const r=await b78Fn({action:'send',invoice_id:v.id,base:location.origin+location.pathname});toast(`أُرسلت الفاتورة إلى ${r.to}.`);vBilling78()}catch(e){toast(b78Err(e.message),8000);b.disabled=false}});
    $$('[data-b78pay]').forEach(b=>b.onclick=()=>b78Pay(byId(b.dataset.b78pay)));
    $$('[data-b78cr]').forEach(b=>b.onclick=async()=>{const v=byId(b.dataset.b78cr);const r=prompt(`إلغاء ${v.no} بإصدار إشعار دائن بالمبلغ نفسه — اكتب السبب:`);if(r==null)return;
      try{const x=await b78Rpc('nv_inv_credit',{p_id:v.id,p_reason:r});toast(`صدر الإشعار الدائن ${x.no}.`);vBilling78()}catch(e){toast(b78Err(e.message),8000)}});
  }else if(B78.tab==='plan')b78Plans(box,D);
  else if(B78.tab==='pay'){const P=D.payments||[];
    box.innerHTML=P.length?`<div class="table-responsive"><table class="table table-sm align-middle" id="b78P"><thead><tr><th>التاريخ</th><th>الفاتورة</th><th>العميل</th><th>الطريقة</th><th>المرجع</th><th class="text-end">المبلغ</th><th>الحالة</th><th></th></tr></thead><tbody>
     ${P.map(p=>`<tr data-b78prow="${esc(p.id)}" data-st="${esc(p.status)}"><td>${esc(p.paid_on)}</td><td dir="ltr">${esc(p.no)}</td><td>${esc((cl.get(p.client_id)||{}).name||'')}</td><td>${esc(PM78[p.method]||p.method)}${p.gateway_id?' <span class="small text-muted">(البوابة)</span>':''}</td><td dir="ltr">${esc(p.ref||'')}</td>
      <td class="num text-end">${money76(p.amount)}</td><td>${p.status==='void'?`<span class="b78-chip void">ملغاة</span><div class="small text-muted">${esc(p.void_reason||'')}</div>`:'<span class="b78-chip paid">مسجلة</span>'}</td>
      <td>${p.status==='posted'?`<button class="btn btn-sm btn-link text-danger" data-b78pv="${esc(p.id)}">إلغاء</button>`:''}</td></tr>`).join('')}</tbody></table></div>`:emptyBox('bi-cash-coin','لا توجد مدفوعات','تُسجَّل الدفعة من زر «💵 دفعة» في الفاتورة، أو تصل وحدها من بوابة الدفع.');
    $$('[data-b78pv]').forEach(b=>b.onclick=async()=>{const r=prompt('سبب إلغاء الدفعة (حوالة مرتدة، خطأ في التسجيل…):');if(r==null)return;try{await b78Rpc('nv_pay_void',{p_id:b.dataset.b78pv,p_reason:r});toast('أُلغيت الدفعة.');vBilling78()}catch(e){toast(b78Err(e.message),7000)}});
  }else b78Cfg(box,cfg)}
function xlsx78(rows,name){needXLSX().then(()=>{const ws=XLSX.utils.aoa_to_sheet(rows);ws['!views']=[{RTL:true}];const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,ws,name.slice(0,30));XLSX.writeFile(wb,`${name}-${day78()}.xlsx`)}).catch(e=>toast(e.message))}
function b78Cfg(box,cfg){const f=(k,l,ex,col)=>`<div class="col-md-${col||4}"><label class="form-label small fw-bold" for="bc_${k}">${l}</label><input class="form-control form-control-sm" id="bc_${k}" value="${esc(cfg[k]??'')}" ${ex||''}></div>`;
  box.innerHTML=`<form id="b78cfg" class="card card-body"><div class="row g-2">${f('seller_ar','اسم البائع (كما في السجل التجاري) *','required')}${f('seller_en','الاسم بالإنجليزية','dir="ltr"')}${f('vat_no','الرقم الضريبي *','dir="ltr" inputmode="numeric" placeholder="3xxxxxxxxxxxxx3"')}
   ${f('cr_no','السجل التجاري','dir="ltr"')}${f('address','العنوان الوطني','',5)}${f('city','المدينة','',3)}${f('bank','البنك')}${f('iban','الآيبان','dir="ltr" placeholder="SA…"')}
   ${f('due_days','أيام الاستحقاق الافتراضية','type="number" min="0" max="120"',2)}${f('vat_pct','نسبة الضريبة %','type="number" min="0" max="100" step="0.01"',2)}
   <div class="col-12"><label class="form-label small fw-bold" for="bc_footer">نص أسفل الفاتورة</label><textarea class="form-control form-control-sm" id="bc_footer" rows="2">${esc(cfg.footer||'')}</textarea></div>
   <div class="col-12"><label class="small"><input type="checkbox" id="bc_gateway" ${cfg.gateway?'checked':''}> تفعيل «ادفع الآن» بالبطاقة / مدى / Apple Pay / STC Pay في صفحة الفاتورة</label>
    <div class="small text-muted">يلزم نشر الدالة <code>solvix-pay</code> في مشروع المزوّد وإضافة سرّيها <code dir="ltr">MOYASAR_SECRET_KEY</code> و<code dir="ltr">MOYASAR_WEBHOOK_SECRET</code> من حساب Moyasar، وضبط Webhook في Moyasar إلى عنوان الدالة. التحويل البنكي يعمل دون بوابة.</div></div>
   <div class="col-12 d-flex gap-2 align-items-center"><button class="btn btn-primary btn-sm" id="bc_save">حفظ</button><span class="small text-muted">تُنسخ هذه البيانات داخل كل فاتورة عند إصدارها؛ تعديلها لاحقاً لا يغيّر الفواتير السابقة.</span></div>
   <div class="col-12"><div class="alert alert-danger py-2 small d-none" id="bc_err"></div></div></div></form>`;
  $('#b78cfg').onsubmit=async e=>{e.preventDefault();const p={};for(const k of ['seller_ar','seller_en','vat_no','cr_no','address','city','bank','iban','due_days','vat_pct','footer'])p[k]=$('#bc_'+k).value;p.gateway=$('#bc_gateway').checked;
    try{await b78Rpc('nv_billing_set',{p});toast('حُفظت بيانات البائع.');vBilling78()}catch(x){const er=$('#bc_err');er.textContent=b78Err(x.message);er.classList.remove('d-none')}}}
function b78New(D,cid,pre){const cs=D.clients||[];if(!cs.length)return toast('أضف عميلاً أولاً من «الشركات والاشتراكات».');
  const {el}=ct76Modal('b78Dlg','🧾 فاتورة ضريبية جديدة',`<form id="b78F" class="row g-2" novalidate>
   <div class="col-md-6"><label class="form-label small fw-bold" for="bn_c">العميل</label><select class="form-select form-select-sm" id="bn_c">${cs.map(c=>`<option value="${esc(c.id)}" ${c.id===(cid||cs[0].id)?'selected':''}>${esc(c.name)}</option>`).join('')}</select></div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="bn_k">العقد</label><select class="form-select form-select-sm" id="bn_k"></select></div>
   <div class="col-12"><div class="border rounded p-2 small"><b>بيانات العميل الضريبية</b> (فاتورة ضريبية كاملة إذا كان له رقم ضريبي، وإلا مبسطة)<div class="row g-2 mt-1">
    <div class="col-md-3"><input class="form-control form-control-sm" id="bn_vat" dir="ltr" placeholder="الرقم الضريبي للعميل"></div><div class="col-md-3"><input class="form-control form-control-sm" id="bn_cr" dir="ltr" placeholder="السجل التجاري"></div>
    <div class="col-md-4"><input class="form-control form-control-sm" id="bn_addr" placeholder="العنوان"></div><div class="col-md-2"><input class="form-control form-control-sm" id="bn_city" placeholder="المدينة"></div></div></div></div>
   <div class="col-12"><table class="table table-sm mb-1" id="bn_L"><thead><tr><th>الوصف</th><th style="width:90px">الكمية</th><th style="width:140px">سعر الوحدة</th><th style="width:120px" class="text-end">المبلغ</th><th style="width:40px"></th></tr></thead><tbody></tbody></table>
    <button type="button" class="btn btn-sm btn-outline-secondary" id="bn_add">+ بند</button></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="bn_from">فترة التوريد من</label><input class="form-control form-control-sm" type="date" id="bn_from"></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="bn_to">إلى</label><input class="form-control form-control-sm" type="date" id="bn_to"></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="bn_due">الاستحقاق</label><input class="form-control form-control-sm" type="date" id="bn_due"></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="bn_vp">الضريبة %</label><input class="form-control form-control-sm" type="number" id="bn_vp" min="0" max="100" step="0.01" value="${esc((D.cfg||{}).vat_pct??15)}"></div>
   <div class="col-12"><input class="form-control form-control-sm" id="bn_note" placeholder="ملاحظة على الفاتورة (اختياري)"></div>
   <div class="col-12"><div class="b78-tot" id="bn_tot">—</div></div>
   <div class="col-12 d-flex gap-2 align-items-center"><button class="btn btn-primary btn-sm" id="bn_go">إصدار الفاتورة</button><span class="small text-muted">بعد الإصدار لا تُعدَّل الفاتورة؛ تُلغى بإشعار دائن.</span></div>
   <div class="col-12"><div class="alert alert-danger py-2 small d-none" id="bn_err"></div></div></form>`,'','modal-lg');
  const q=s=>el.querySelector(s),tb=q('#bn_L tbody');
  const row=(l={})=>{tb.insertAdjacentHTML('beforeend',`<tr><td><input class="form-control form-control-sm" data-l="t" value="${esc(l.t||'')}"></td><td><input class="form-control form-control-sm" type="number" min="0" step="any" data-l="q" value="${esc(l.q??1)}"></td>
    <td><input class="form-control form-control-sm" type="number" min="0" step="0.01" data-l="p" value="${esc(l.p??'')}"></td><td class="num text-end" data-l="a">—</td><td><button type="button" class="btn btn-sm btn-link text-danger" data-rm>✕</button></td></tr>`);bind()};
  const lines=()=>$$('tr',tb).map(r=>({t:r.querySelector('[data-l=t]').value.trim(),q:+r.querySelector('[data-l=q]').value,p:+r.querySelector('[data-l=p]').value}));
  const tot=()=>{let s=0;$$('tr',tb).forEach(r=>{const q0=+r.querySelector('[data-l=q]').value||0,p0=Math.round((+r.querySelector('[data-l=p]').value||0)*100)/100,a=Math.round(q0*p0*100)/100;s+=a;r.querySelector('[data-l=a]').textContent=money76(a)});
    const vp=+q('#bn_vp').value||0,vat=Math.round(s*vp)/100;q('#bn_tot').innerHTML=`قبل الضريبة ${money76(s)} · الضريبة ${money76(vat)} · <b>الإجمالي ${money76(s+vat)}</b> ريال`};
  function bind(){$$('input',tb).forEach(i=>i.oninput=tot);$$('[data-rm]',tb).forEach(b=>b.onclick=()=>{b.closest('tr').remove();tot()});tot()}
  const fillC=()=>{const c=cs.find(x=>x.id===q('#bn_c').value)||{},ks=(D.contracts||[]).filter(k=>k.client_id===c.id);
    q('#bn_k').innerHTML=`<option value="">بدون عقد</option>${ks.map(k=>`<option value="${esc(k.id)}">${esc(k.no)} — ${money76((k.terms||{}).fee)} قبل الضريبة</option>`).join('')}`;
    q('#bn_vat').value=c.vat_no||'';q('#bn_cr').value=c.cr_no||'';q('#bn_addr').value=c.address||'';q('#bn_city').value=c.city||'';fillK()};
  const fillK=()=>{const k=(D.contracts||[]).find(x=>x.id===q('#bn_k').value);tb.innerHTML='';
    if(pre&&pre.lines){pre.lines.forEach(row);pre=null}else if(k){const t=k.terms||{};row({t:`اشتراك Solvix — ${PLAN_L[t.plan]||t.plan||''} (العقد ${k.no})`,q:1,p:t.fee});q('#bn_from').value=t.starts_at||'';q('#bn_to').value=t.ends_at||'';if(t.vat_pct!=null)q('#bn_vp').value=t.vat_pct}else row();tot()};
  q('#bn_c').onchange=fillC;q('#bn_k').onchange=fillK;q('#bn_add').onclick=()=>row();q('#bn_vp').oninput=tot;fillC();
  q('#b78F').onsubmit=async e=>{e.preventDefault();const er=q('#bn_err'),b=q('#bn_go');er.classList.add('d-none');const c=cs.find(x=>x.id===q('#bn_c').value);
    const tax={vat_no:q('#bn_vat').value.trim(),cr_no:q('#bn_cr').value.trim(),address:q('#bn_addr').value.trim(),city:q('#bn_city').value.trim()};
    b.disabled=true;try{
      if(tax.vat_no!==(c.vat_no||'')||tax.cr_no!==(c.cr_no||'')||tax.address!==(c.address||'')||tax.city!==(c.city||''))await b78Rpc('nv_client_tax_set',{p_client:c.id,p:tax});
      const r=await b78Rpc('nv_inv_issue',{p:{client_id:c.id,contract_id:q('#bn_k').value||null,lines:lines(),supply_from:q('#bn_from').value,supply_to:q('#bn_to').value,due_date:q('#bn_due').value,vat_pct:q('#bn_vp').value,note:q('#bn_note').value}});
      bootstrap.Modal.getInstance(el)?.hide();toast(`صدرت الفاتورة ${r.no} — الإجمالي ${money76(r.total)} ريال.`);B78.tab='inv';vBilling78()}
    catch(x){er.textContent=b78Err(x.message);er.classList.remove('d-none');b.disabled=false}}}
function b78Pay(v){const lf=left78(v);const {el}=ct76Modal('b78PayDlg',`💵 تسجيل دفعة — ${esc(v.no)}`,`<form id="b78PF" class="row g-2">
   <div class="col-12 small">المتبقي على الفاتورة: <b>${money76(lf)}</b> ريال</div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="bp_a">المبلغ</label><input class="form-control" id="bp_a" type="number" min="0.01" step="0.01" value="${lf}"></div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="bp_m">الطريقة</label><select class="form-select" id="bp_m">${Object.entries(PM78).map(([k,l])=>`<option value="${k}">${l}</option>`).join('')}</select></div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="bp_d">تاريخ الدفع</label><input class="form-control" id="bp_d" type="date" value="${day78()}"></div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="bp_r">المرجع (رقم الحوالة / الشيك)</label><input class="form-control" id="bp_r" dir="ltr"></div>
   <div class="col-12"><button class="btn btn-success" id="bp_go">تسجيل الدفعة</button></div><div class="col-12"><div class="alert alert-danger py-2 small d-none" id="bp_err"></div></div></form>`,'','modal-md');
  el.querySelector('#b78PF').onsubmit=async e=>{e.preventDefault();const b=el.querySelector('#bp_go');b.disabled=true;
    try{await b78Rpc('nv_pay_add',{p:{invoice_id:v.id,amount:el.querySelector('#bp_a').value,method:el.querySelector('#bp_m').value,paid_on:el.querySelector('#bp_d').value,ref:el.querySelector('#bp_r').value}});
      bootstrap.Modal.getInstance(el)?.hide();toast('سُجلت الدفعة.');vBilling78()}catch(x){const er=el.querySelector('#bp_err');er.textContent=b78Err(x.message);er.classList.remove('d-none');b.disabled=false}}}
function b78Plans(box,D){const cs=D.clients||[];if(!B78.pc&&cs[0])B78.pc=cs[0].id;const c=cs.find(x=>x.id===B78.pc);
  const rows=(D.plans||[]).filter(p=>p.client_id===B78.pc),ks=(D.contracts||[]).filter(k=>k.client_id===B78.pc),invNo=id=>((D.invoices||[]).find(i=>i.id===id)||{}).no;
  box.innerHTML=`<div class="d-flex flex-wrap gap-2 mb-2"><select class="form-select form-select-sm" style="max-width:300px" id="b78pc">${cs.map(x=>`<option value="${esc(x.id)}" ${x.id===B78.pc?'selected':''}>${esc(x.name)}</option>`).join('')}</select></div>
   ${c?`<div class="card mb-3"><div class="card-body"><h6>الخطة الحالية</h6>${rows.length?`<table class="table table-sm align-middle" id="b78PL"><thead><tr><th>#</th><th>الاستحقاق</th><th>الدفعة</th><th class="text-end">قبل الضريبة</th><th>الحالة</th><th></th></tr></thead><tbody>
    ${rows.map(p=>`<tr data-b78pl="${esc(p.id)}" data-st="${esc(p.status)}" class="${p.status==='planned'&&p.due_date<=day78()?'b78-due':''}"><td>${p.seq}</td><td>${esc(p.due_date)}${p.status==='planned'&&p.due_date<=day78()?' <span class="b78-chip late">مستحقة</span>':''}</td><td>${esc(p.label)}</td><td class="num text-end">${money76(p.amount)}</td>
     <td><span class="b78-chip ${esc(p.status)}">${esc(PL78_ST[p.status])}</span>${p.invoice_id?` <span dir="ltr" class="small">${esc(invNo(p.invoice_id)||'')}</span>`:''}</td>
     <td class="text-nowrap">${p.status==='planned'?`<button class="btn btn-sm btn-primary" data-b78pi="${esc(p.id)}">إصدار فاتورتها</button> <button class="btn btn-sm btn-link" data-b78ps="${esc(p.id)}">تخطٍّ</button>`:p.status==='skipped'?`<button class="btn btn-sm btn-link" data-b78pr="${esc(p.id)}">استعادة</button>`:''}</td></tr>`).join('')}</tbody></table>`:'<p class="text-muted small">لا توجد خطة دفع لهذا العميل.</p>'}</div></div>
   <div class="card"><div class="card-body"><h6>توليد خطة الدفع</h6><div class="row g-2">
    <div class="col-md-4"><label class="form-label small fw-bold" for="b78k">العقد</label><select class="form-select form-select-sm" id="b78k">${ks.map(k=>`<option value="${esc(k.id)}">${esc(k.no)} — ${esc((k.terms||{}).payment_schedule||'')}</option>`).join('')}<option value="">بدون عقد</option></select></div>
    <div class="col-md-3"><label class="form-label small fw-bold" for="b78f">التكرار</label><select class="form-select form-select-sm" id="b78f">${Object.entries(FREQ78).map(([k,[l]])=>`<option value="${k}">${l}</option>`).join('')}</select></div>
    <div class="col-md-2"><label class="form-label small fw-bold" for="b78st">البداية</label><input class="form-control form-control-sm" type="date" id="b78st"></div>
    <div class="col-md-2"><label class="form-label small fw-bold" for="b78amt">المبلغ قبل الضريبة</label><input class="form-control form-control-sm" type="number" min="0" step="0.01" id="b78amt"></div>
    <div class="col-md-1"><label class="form-label small fw-bold" for="b78mn">الدفعات</label><input class="form-control form-control-sm" type="number" min="1" max="20" id="b78mn" value="3" title="لخطة حسب الإنجاز"></div>
    <div class="col-12 d-flex gap-2"><button type="button" class="btn btn-outline-primary btn-sm" id="b78gen">توليد الدفعات</button><span class="small text-muted align-self-center">راجع التواريخ والمبالغ ثم احفظ. الدفعات التي صدرت فواتيرها تبقى كما هي.</span></div></div>
    <div id="b78gr" class="mt-2"></div></div></div>`:emptyBox('bi-buildings','لا يوجد عملاء')}`;
  $('#b78pc')&&($('#b78pc').onchange=e=>{B78.pc=e.target.value;B78.rows=null;vBilling78()});if(!c)return;
  const kk=()=>(D.contracts||[]).find(k=>k.id===$('#b78k').value),pre=()=>{const k=kk(),t=(k&&k.terms)||{};$('#b78st').value=t.starts_at||(c.starts_at?String(c.starts_at).slice(0,10):day78());$('#b78amt').value=t.fee??''};$('#b78k').onchange=pre;pre();
  const draw=()=>{const R=B78.rows||[],s=Math.round(R.reduce((a,x)=>a+(+x.amount||0),0)*100)/100,fee=+$('#b78amt').value||0;
    $('#b78gr').innerHTML=R.length?`<table class="table table-sm" id="b78G"><thead><tr><th>الاستحقاق</th><th>الدفعة</th><th style="width:150px">قبل الضريبة</th></tr></thead><tbody>${R.map((x,i)=>`<tr><td><input type="date" class="form-control form-control-sm" data-pr="${i}" data-k="due_date" value="${esc(x.due_date)}"></td>
      <td><input class="form-control form-control-sm" data-pr="${i}" data-k="label" value="${esc(x.label)}"></td><td><input type="number" step="0.01" class="form-control form-control-sm" data-pr="${i}" data-k="amount" value="${esc(x.amount)}"></td></tr>`).join('')}</tbody></table>
      <div class="d-flex gap-2 align-items-center"><button type="button" class="btn btn-success btn-sm" id="b78psave">💾 حفظ الخطة</button><span class="small ${Math.abs(s-fee)>0.009&&fee?'text-danger':'text-muted'}" data-b78sum="${s}">مجموع الدفعات ${money76(s)}${fee&&Math.abs(s-fee)>0.009?` — يختلف عن مبلغ العقد ${money76(fee)}`:''}</span></div>`:'';
    $$('[data-pr]').forEach(i=>i.oninput=()=>{R[+i.dataset.pr][i.dataset.k]=i.dataset.k==='amount'?+i.value:i.value;const t=$('[data-b78sum]');if(t){const s2=Math.round(R.reduce((a,x)=>a+(+x.amount||0),0)*100)/100;t.textContent='مجموع الدفعات '+money76(s2)}});
    const sv=$('#b78psave');if(sv)sv.onclick=async()=>{sv.disabled=true;try{await b78Rpc('nv_plan_set',{p_client:c.id,p_contract:$('#b78k').value||null,p_rows:R});B78.rows=null;toast(`حُفظت خطة الدفع (${R.length} دفعات).`);vBilling78()}catch(x){toast(b78Err(x.message),8000);sv.disabled=false}}};
  $('#b78gen').onclick=()=>{const k=kk(),t=(k&&k.terms)||{ends_at:c.ends_at?String(c.ends_at).slice(0,10):''};B78.rows=plan78(t,$('#b78f').value,$('#b78st').value,$('#b78amt').value,$('#b78mn').value);draw()};draw();
  $$('[data-b78pi]').forEach(b=>b.onclick=async()=>{b.disabled=true;try{const r=await b78Rpc('nv_plan_act',{p_id:b.dataset.b78pi,p_act:'invoice'});toast(`صدرت الفاتورة ${r.no}.`);vBilling78()}catch(x){toast(b78Err(x.message),8000);b.disabled=false}});
  $$('[data-b78ps]').forEach(b=>b.onclick=async()=>{try{await b78Rpc('nv_plan_act',{p_id:b.dataset.b78ps,p_act:'skip'});vBilling78()}catch(x){toast(b78Err(x.message))}});
  $$('[data-b78pr]').forEach(b=>b.onclick=async()=>{try{await b78Rpc('nv_plan_act',{p_id:b.dataset.b78pr,p_act:'restore'});vBilling78()}catch(x){toast(b78Err(x.message))}})}
/* ---------- public invoice page #invoice/<token> (no account; always the site's own provider project) ---------- */
const IV78={};
async function vInvoice78(token,force){
  if(!force&&IV78.shown===token&&document.querySelector('.ct76 .inv78'))return;IV78.shown=token;const seq=IV78.seq=(IV78.seq||0)+1;
  destroyCharts&&destroyCharts();setMode('auth');document.documentElement.lang='ar';document.documentElement.dir='rtl';document.documentElement.removeAttribute('data-bs-theme');
  document.body.className='ct76-body iv78-body';app().className='';document.title='فاتورة — '+ct76Name();
  const wrap=h=>`<div class="ct76" dir="rtl"><div class="top noprint"><img src="${NV_LOGO}" alt="${esc(ct76Name())}"><span class="sub">الفاتورة والدفع</span></div>${h}<div class="foot noprint">الصفحة خاصة بهذه الفاتورة — لا تشارك رابطها.</div></div>`;
  app().innerHTML=wrap('<div class="card">جارٍ تحميل الفاتورة…</div>');
  if(!/^[0-9a-f]{64}$/.test(token||''))return app().innerHTML=wrap(`<div class="card"><div class="msg bad">${b78Err('invalid link')}</div></div>`);
  const c=await ct76Client().catch(()=>null);
  const load=async()=>{const r=await c.rpc('nv_inv_view',{p_token:token});if(r.error)throw Error(r.error.message);return r.data};
  let v;try{v=await load()}catch(e){return app().innerHTML=wrap(`<div class="card"><div class="msg bad">${esc(b78Err(e.message))}</div></div>`)}
  if(seq!==IV78.seq)return;
  // back from the gateway's payment page (or a late webhook): ask the function to check the gateway once
  if(v.gateway&&+v.remaining>0&&!IV78['v'+token]){IV78['v'+token]=1;try{const r=await b78Fn({action:'verify',token},c);if(r.added)v=await load()}catch(e){}}
  if(seq!==IV78.seq)return;const qr=await inv78Qr(v);
  const pay=v.kind==='invoice'&&+v.remaining>0;
  app().innerHTML=wrap(`<div class="card">${inv78Doc(v,qr)}</div>
   <div class="card noprint"><div class="d-flex flex-wrap gap-2 align-items-center" style="display:flex;gap:8px;flex-wrap:wrap;align-items:center">
    <button class="btn76 ghost" id="iv78Print">🖨️ طباعة / حفظ PDF</button>${pay&&v.gateway?`<button class="btn76" id="iv78Pay">💳 ادفع الآن ${money76(v.remaining)} ريال (مدى / بطاقة / Apple Pay)</button>`:''}
    ${v.status==='paid'?'<span class="msg ok" style="margin:0">✅ الفاتورة مدفوعة بالكامل — شكراً لكم.</span>':''}</div>
    ${pay&&(v.seller||{}).iban?`<div class="msg info">للتحويل البنكي: الآيبان <b dir="ltr">${esc(v.seller.iban)}</b> — اكتب رقم الفاتورة ${esc(v.no)} في بيان التحويل.</div>`:''}<div id="iv78Msg"></div></div>`);
  $('#iv78Print').onclick=()=>print();
  const pb=$('#iv78Pay');if(pb)pb.onclick=async()=>{pb.disabled=true;$('#iv78Msg').innerHTML='<div class="msg info">جارٍ فتح صفحة الدفع الآمنة…</div>';
    try{const r=await b78Fn({action:'link',token,base:location.origin+location.pathname},c);location.href=r.url}catch(e){$('#iv78Msg').innerHTML=`<div class="msg bad">${esc(b78Err(e.message))}</div>`;pb.disabled=false}}}
window.vInvoice78=vInvoice78;window.vBilling78=vBilling78;
/* ---------- onboarding wizard of a new client (clients page) ---------- */
const OB78_SETUP='https://raw.githubusercontent.com/El-Yassin/Solvix/main/solvix_setup.sql';
async function ob78(c){const {el}=ct76Modal('ob78Dlg',`🚀 تهيئة ${esc(c.name)}`,`<div id="ob78B">${skel(160)}</div>`);const B=el.querySelector('#ob78B');
  let chk=null,cerr=null,bill=null;
  try{chk=await clientAction('onboard_check',{client_id:c.id})}catch(e){cerr=e.message}
  try{bill=await b78Rpc('nv_billing_list')}catch(e){bill=null}
  let list=[];try{list=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]}catch(e){}c=list.find(x=>x.id===c.id)||c;
  const ob=c.onboard||{},lv=chk&&chk.level,ks=c.contract,inv=bill?(bill.invoices||[]).filter(i=>i.client_id===c.id&&i.kind==='invoice'):[];
  const S=[
   ['db','مشروع Supabase مستقل للعميل',true,`أُضيف العميل بقاعدته المستقلة <span dir="ltr" class="small">${esc(c.project_url||'')}</span>. لعميل جديد: أنشئ مشروعاً من <a href="https://supabase.com/dashboard/new" target="_blank" rel="noopener">Supabase</a> ثم أضفه من نموذج «إضافة عميل».`],
   ['setup','تشغيل ملف الإعداد solvix_setup.sql',!!lv&&lv>='060',cerr?`<div class="text-danger small">${esc(cerr)}</div>تأكد من رابط المشروع ومفتاحه السري.`:`المستوى الحالي في قاعدة العميل: <b>${esc(lv||'غير معروف (قبل NV75)')}</b>${chk&&chk.schema!==38?' — الملف لم يُشغَّل بعد':''}. شغّل الملف كاملاً في SQL Editor لمشروع العميل (يُعاد تشغيله بأمان).
     <div class="d-flex gap-2 mt-1"><button class="btn btn-sm btn-outline-secondary" data-ob78a="copy">📋 نسخ رابط الملف</button>${c.project_url?`<a class="btn btn-sm btn-outline-secondary" target="_blank" rel="noopener" href="https://supabase.com/dashboard/project/${esc((String(c.project_url).match(/https:\/\/([a-z0-9]+)\./)||[])[1]||'')}/sql/new">فتح SQL Editor</a>`:''}<button class="btn btn-sm btn-outline-primary" data-ob78a="recheck">🔄 إعادة الفحص</button></div>`],
   ['contract','العقد مقبول إلكترونياً',!!ks&&ks.status==='accepted'||!!ob.contract,ks?`العقد ${esc(ks.no)}: ${esc(CT76_ST[ks.status]||ks.status)}`:'لا يوجد عقد بعد.'+` <button class="btn btn-sm btn-outline-dark" data-ob78a="contract">📝 العقود</button> <label class="small ms-2"><input type="checkbox" data-ob78m="contract" ${ob.contract?'checked':''}> بلا عقد إلكتروني (عقد ورقي)</label>`],
   ['account','تجهيز الحساب وإرسال بيانات الدخول',!!c.provisioned_at&&/sent/.test(c.mail_status||''),c.provisioned_at?`جُهّز الحساب ${esc(fmtYmd(c.provisioned_at))} — البريد: ${esc(c.mail_status)}. ${/sent/.test(c.mail_status||'')?'':'<button class="btn btn-sm btn-outline-secondary" data-ob78a="resend">إعادة الإرسال</button>'}`:`${c.status==='contract'?'ينتظر قبول العقد — يُجهَّز تلقائياً عند القبول. ':''}<button class="btn btn-sm btn-success" data-ob78a="provision">تجهيز الحساب الآن</button>`],
   ['project','المشروع الأول',!!(chk&&chk.projects&&chk.projects.length),chk&&chk.projects===null?'قاعدة العميل قبل NV74 (المشاريع) — شغّل ملف الإعداد أولاً.':chk&&chk.projects&&chk.projects.length?`المشاريع: ${chk.projects.map(p=>esc(p.code+' — '+p.name)).join('، ')}`:`<form class="row g-2" id="ob78P"><div class="col-md-3"><input class="form-control form-control-sm" id="ob_pc" placeholder="الرمز" dir="ltr" maxlength="40"></div><div class="col-md-5"><input class="form-control form-control-sm" id="ob_pn" placeholder="اسم المشروع" maxlength="160"></div><div class="col-md-2"><input type="date" class="form-control form-control-sm" id="ob_ps"></div><div class="col-md-2"><button class="btn btn-sm btn-primary w-100">إنشاء</button></div></form>`],
   ['schools','استيراد المباني',!!(chk&&chk.schools>0),`${chk?`في قاعدة العميل ${nf(chk.schools)} مبنى. `:''}ملف Excel بالأعمدة نفسها لاستيراد المباني في المنصة (Building Identifier أو رقم المبنى، اسم المبنى، المحافظة، الحي، الموقع، Latitude / Longitude)${chk&&chk.projects&&chk.projects.length?' — تُربط بالمشروع: <select class="form-select form-select-sm d-inline-block w-auto" id="ob_sp">'+chk.projects.map(p=>`<option value="${esc(p.id)}">${esc(p.code)}</option>`).join('')+'<option value="">بدون مشروع</option></select>':''}.
     <div class="mt-1"><button class="btn btn-sm btn-outline-primary" data-ob78a="schools">📥 اختيار الملف</button></div><div id="ob_sr" class="small mt-1"></div>`],
   ['invoice','الفاتورة الأولى',inv.length>0,bill?inv.length?`صدرت ${nf(inv.length)} فاتورة — آخرها ${esc(inv[0].no)}.`:'<button class="btn btn-sm btn-outline-primary" data-ob78a="invoice">🧾 إصدار فاتورة</button>':'شغّل ترقية 060 في مشروع المزوّد.'],
   ['training','تدريب فريق العميل وتسليم الدليل',!!ob.training,`<label class="small"><input type="checkbox" data-ob78m="training" ${ob.training?'checked':''}> تمّ ${ob.training?'('+esc(fmtYmd(ob.training))+')':''}</label>`]];
  const done=S.filter(s=>s[2]).length,pct=Math.round(done*100/S.length);
  B.innerHTML=`<div class="ob78"><div class="small">اكتمل ${done} من ${S.length}</div><div class="bar" data-kpi="ob78" data-val="${done},${S.length}"><i style="width:${pct}%"></i></div>
   ${S.map(([k,t,d,h],i)=>`<div class="st" data-ob78s="${k}" data-done="${d?1:0}"><div class="n"><span>${i+1}</span></div><div class="b"><h6>${esc(t)}</h6><div class="small">${h}</div></div></div>`).join('')}</div>`;
  const again=()=>ob78(c),q=s=>B.querySelector(s);
  $$('[data-ob78a]',B).forEach(b=>b.onclick=async()=>{const a=b.dataset.ob78a;
    if(a==='copy'){try{await navigator.clipboard.writeText(OB78_SETUP);toast('تم نسخ رابط الملف — افتحه وانسخ محتواه إلى SQL Editor.')}catch(e){prompt('رابط الملف:',OB78_SETUP)}return}
    if(a==='recheck')return again();
    if(a==='contract')return ct76Contracts(c);
    if(a==='invoice'){bootstrap.Modal.getInstance(el)?.hide();B78.tab='inv';B78.c=c.id;go('#admin/billing');return}
    if(a==='schools')return ob78Schools(c,q('#ob_sp')?q('#ob_sp').value:'',q('#ob_sr'),again);
    b.disabled=true;try{const r=await clientAction(a==='provision'?'provision':'resend',{client_id:c.id});toast(r&&r.warning||'تم.',8000);again();if(window.pw103)pw103(r)}catch(e){toast(e.message,8000);b.disabled=false}});
  $$('[data-ob78m]',B).forEach(x=>x.onchange=async()=>{try{await b78Rpc('nv_onboard_mark',{p_client:c.id,p_step:x.dataset.ob78m,p_on:x.checked});again()}catch(e){toast(b78Err(e.message))}});
  const pf=q('#ob78P');if(pf)pf.onsubmit=async e=>{e.preventDefault();const b=pf.querySelector('button');b.disabled=true;
    try{await clientAction('project_create',{client_id:c.id,project:{code:q('#ob_pc').value,name:q('#ob_pn').value,starts_on:q('#ob_ps').value||null}});toast('أُنشئ المشروع في قاعدة العميل.');again()}catch(x){toast(x.message,8000);b.disabled=false}}}
/* the buildings file goes to the client database in chunks (only the platform owner, through client-manager) */
async function ob78Schools(c,pid,out,done){const f=await pickFile('.xlsx,.xls,.csv');if(!f)return;let rows;try{rows=await readXlsx(f)}catch(e){return toast(e.message)}
  const pick=(r,names)=>{for(const n of names)if(n in r&&String(r[n]).trim()!=='')return String(r[n]).trim();return ''};
  const R=rows.map((r,i)=>{const la=pick(r,['Latitude','Lat','lat','خط العرض']),ln=pick(r,['Longitude','Lng','Long','lng','خط الطول']),g=parseGeo(la&&ln?la+','+ln:pick(r,['Coordinates','الإحداثيات']));
    const moe=pick(r,['Building Number','Building No','moe_no','رقم المبنى']);return {row:i+2,ident:pick(r,['building_identifier','Building Identifier','Identifier','المعرّف','معرّف المبنى'])||moe,moe,name:pick(r,['Name (Arabic)','Arabic Name','name_ar','اسم المبنى']),
      city:pick(r,['City','city_ar','المحافظة']),district:pick(r,['District','District Arabic','district_ar','الحي / المكتب']),site:pick(r,['Site','site','الموقع']),description:pick(r,['Description','description','الوصف']),lat:g?g[0]:null,lng:g?g[1]:null}});
  if(!R.length)return toast('الملف فارغ.');if(!confirm(`إرسال ${R.length} مبنى إلى قاعدة ${c.name}؟`))return;
  let add=0,upd=0,errs=[];
  for(let i=0;i<R.length;i+=300){out.innerHTML=`جارٍ الإرسال… ${Math.min(i+300,R.length)} / ${R.length}`;
    try{const r=await clientAction('schools_import',{client_id:c.id,project_id:pid||null,rows:R.slice(i,i+300)});add+=r.added||0;upd+=r.updated||0;errs=errs.concat(r.errors||[])}
    catch(e){out.innerHTML=`<span class="text-danger">${esc(e.message)}</span> — أُرسل قبلها ${add} جديد و${upd} محدّث.`;return}}
  toast(`المباني: ${add} جديد، ${upd} محدّث${errs.length?`، ${errs.length} صف لم يُستورد`:''}.`,8000);
  if(errs.length){out.innerHTML=`<div class="text-danger">صفوف لم تُستورد:</div>${errs.slice(0,30).map(e=>`<div>الصف ${esc(e.row)}: ${esc(e.error)}</div>`).join('')}`;setTimeout(done,4000)}else done()}
{const _vc=vClients;vClients=async function(){await _vc.apply(this,arguments);if(!$('#clientBox'))return;
  $$('[data-client-edit]').forEach(eb=>{if(eb.parentElement.querySelector('[data-ob78]'))return;eb.insertAdjacentHTML('beforebegin',`<button type="button" class="btn btn-sm btn-primary" data-ob78="${esc(eb.dataset.clientEdit)}">🚀 التهيئة</button>`)});
  $$('[data-ob78]').forEach(b=>b.onclick=async()=>{let list=[];try{list=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]}catch(e){}const c=list.find(x=>x.id===b.dataset.ob78);if(c)ob78(c)})}}
</script>
