<style id="nv-nv127">
.lp58 .rq126 .q127 .card7{border:1px solid var(--line);border-radius:14px;padding:12px 14px;margin-top:10px;background:#fbfdff}
.lp58 .rq126 .q127 .qt{display:flex;justify-content:space-between;gap:10px;flex-wrap:wrap;align-items:center}
.lp58 .rq126 .q127 .qt b.no{font-size:17px;color:var(--n1)}.lp58 .rq126 .q127 .qt .tot{font-size:20px;font-weight:800;color:var(--pri)}
.lp58 .rq126 .q127 .chip7{display:inline-block;border-radius:99px;padding:2px 10px;font-size:12px;font-weight:700;margin-inline-start:6px}
.lp58 .rq126 .q127 .chip7.issued{background:#dcfce7;color:#166534}.lp58 .rq126 .q127 .chip7.superseded{background:#f1f5f9;color:#475569}
.lp58 .rq126 .q127 .chip7.expired{background:#fee2e2;color:#991b1b}.lp58 .rq126 .q127 .chip7.ordered{background:#dbeafe;color:#1d4ed8}
.lp58 .rq126 .q127 .why{font-size:13px;color:#b45309;font-weight:700;margin-top:6px}
.lp58 .rq126 .q127 .modes{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:10px;margin-top:8px}
.lp58 .rq126 .q127 .modes label{border:1.5px solid #d6dee9;border-radius:12px;padding:10px 12px;cursor:pointer;display:flex;gap:8px;align-items:flex-start;background:#fff}
.lp58 .rq126 .q127 .modes label.on{border-color:var(--pri);background:#eff6ff}.lp58 .rq126 .q127 .modes label.off{opacity:.55;cursor:not-allowed}
.lp58 .rq126 .q127 .modes small{display:block;color:var(--mut);font-size:12.5px;font-weight:500}
.lp58 .rq126 .q127 input[type=text]{width:100%;border:1.5px solid #d6dee9;border-radius:11px;padding:9px 11px;background:#f8fafc;color:var(--ink);font:inherit}
.lp58 .rq126 .q127 .ck{display:flex;gap:8px;align-items:flex-start;margin-top:10px;font-size:14px}
.lp58 .rq126 .q127 .msg7{margin-top:8px;font-weight:700;font-size:14px}.lp58 .rq126 .q127 .msg7.bad{color:#b91c1c}.lp58 .rq126 .q127 .msg7.ok{color:#15803d}
.lp58 .rq126 .q127 .old{font-size:13px;color:var(--mut);margin-top:6px}.lp58 .rq126 .q127 .old a{margin-inline-end:8px}
.lp58 .rq126 .q127 .paid7{background:#ecfdf5;border:1px solid #a7f3d0;border-radius:14px;padding:14px;color:#065f46;font-weight:700}
</style>
<script id="nv-nv127">
/* NV127 — the request page continues: save with e-mail reminders, the formal quotation QT-YYYY-#### (printable, frozen on the
   server with its fingerprint) and the order: a contract accepted with a code sent to the client's e-mail (NV76) then the invoice,
   or direct payment (the quotation terms accepted here, the invoice at once). Invoices are the NV78 tax invoices paid on #invoice/<token>
   through the gateway. Every step is an anon RPC with the private token (migration 092). Preparing the client's space is NV128. */
const PC127={deal:null,mode:'contract',seq:0};
Object.assign(RQ126_ST,{ordered:'طلب مؤكد — بانتظار القبول أو الدفع',paid:'مدفوع — نجهّز مساحتك'});
const QT127_ST={issued:'ساري',superseded:'استُبدل',expired:'منتهي الصلاحية',ordered:'أُكّد الطلب عليه'};
function q127Err(m){m=String(m||'');
  const M=[['confirm asset count before formal quote','العدد تقديري؛ أكّد عدد الأصول أو ارفع سجل الأصول قبل إصدار عرض رسمي.'],['files incomplete','أكمل رفع الملفات المطلوبة السليمة أولاً.'],['quote changed','تغيّر عرض السعر — أصدر العرض الجديد ثم أكّد الطلب.'],['quote expired','انتهت صلاحية عرض السعر — أصدر عرضاً جديداً.'],
    ['acceptance required','أكّد قراءة الشروط والموافقة عليها.'],['signer name required','اكتب الاسم الكامل للمفوّض (3 أحرف على الأقل).'],['invalid VAT number','الرقم الضريبي غير صحيح (15 رقماً يبدأ وينتهي بـ 3).'],
    ['seller VAT number required','الدفع غير متاح الآن — تواصل معنا وسنرسل لك الفاتورة.'],['contract template missing','العقد الإلكتروني غير متاح الآن — اختر الدفع المباشر أو تواصل معنا.'],
    ['already invoiced','صدرت الفاتورة — للتعديل تواصل معنا.'],['price unavailable','تعذّر حساب السعر — راجع بيانات المشروع.'],['too many quotes','وصلت إلى حد إصدار العروض اليوم — أعد المحاولة غداً.'],['not ordered','الطلب غير مؤكد.']];
  const x=M.find(([k])=>m.includes(k));return x?x[1]:rq126Err(m)}
/* the quotation document (print / save as PDF) */
function qt127Doc(q){const s=q.seller||{},b=q.buyer||{},Q=q.quote||{},P=q.project||{},I=q.input||{};
  const kind={baseline:'حصر جديد',validation:'تدقيق سجل قائم',reconciliation:'مطابقة'}[I.kind]||I.kind||'',mode=I.mode==='rent'?'تأجير المنصة (فرقكم تعمل عليها)':'الخدمة الكاملة (فرقنا تنفّذ الحصر)';
  const ln=(Q.lines||[]).map((l,i)=>`<tr><td>${i+1}</td><td>${esc(l.l||l.k)}</td><td class="num">${esc(+l.q)}</td><td class="num">${money76(l.unit)}</td><td class="num">${money76(l.amount)}</td></tr>`).join('');
  const ds=(Q.discounts||[]).map(d=>`<tr><td>${esc(d.l||d.k)}${d.pct?` (${esc(+d.pct)}%)`:''}</td><td class="num">− ${money76(d.amount)}</td></tr>`).join('');
  return `<div class="inv78" dir="rtl" data-qt127="${esc(q.no)}"><div class="hd"><div><h1>${esc(s.name||'Solvix')}</h1>${s.name_en?`<div class="en">${esc(s.name_en)}</div>`:''}
    ${s.vat_no?`<div>الرقم الضريبي: <b dir="ltr">${esc(s.vat_no)}</b>${s.cr_no?` · السجل التجاري: <span dir="ltr">${esc(s.cr_no)}</span>`:''}</div>`:''}${s.address||s.city?`<div class="mut">${esc([s.address,s.city].filter(Boolean).join('، '))}</div>`:''}</div>
    <div style="text-align:center"><div style="font-size:18px;font-weight:800">عرض سعر</div><div class="en" style="direction:ltr">Quotation</div>
    ${q.status==='superseded'?'<div class="stamp cr" style="margin-top:6px">استُبدل · SUPERSEDED</div>':q.status==='expired'?'<div class="stamp cr" style="margin-top:6px">منتهي · EXPIRED</div>':''}</div><div class="qr" data-qr127></div></div>
   <div class="grid2"><div class="box"><h4>بيانات العرض</h4><div>الرقم: <b dir="ltr">${esc(q.no)}</b> (الإصدار ${esc(q.ver)})</div><div>التاريخ: <span dir="ltr">${esc(new Date(q.issued_at).toLocaleDateString('en-GB',{timeZone:'Asia/Riyadh'}))}</span></div>
     <div>صالح حتى: <b dir="ltr">${esc(q.valid_until)}</b></div><div>رقم الطلب: <b dir="ltr">${esc(q.code||'')}</b> · رمز المالك: <b dir="ltr">${esc(q.owner_code||b.owner_code||'')}</b></div></div>
    <div class="box"><h4>مقدَّم إلى</h4><div><b>${esc(b.legal||b.company||b.name||'')}</b></div>${b.company&&b.legal?`<div>${esc(b.company)}</div>`:''}<div>${esc(b.name||'')}${b.phone?` · <span dir="ltr">${esc(b.phone)}</span>`:''}</div><div dir="ltr" style="text-align:start">${esc(b.email||'')}</div>${b.city?`<div class="mut">${esc(b.city)}</div>`:''}</div></div>
   <div class="box" style="margin-top:10px"><h4>المشروع</h4><div>${esc(P.name||'—')}${P.city?' — '+esc(P.city):''}${P.start?` · البدء المتوقع <span dir="ltr">${esc(P.start)}</span>`:''}</div>
    <div class="mut">طريقة العمل: ${esc(mode)} · نوع المشروع: ${esc(kind)} · مستويات التصنيف: ${esc(I.levels||Q.levels||'')}${I.months?` · المدة: ${esc(I.months)} شهراً`:''}${I.from_file&&I.from_file.buildings?` · الأعداد من ملفاتكم المرفوعة`:''}</div></div>
   <div class="lw"><table class="l"><thead><tr><th>#</th><th>البند</th><th>الكمية</th><th>سعر الوحدة</th><th>المبلغ</th></tr></thead><tbody>${ln}</tbody></table></div>
   <table class="t"><tr><td>المجموع</td><td class="num">${money76(Q.sub)} ر.س</td></tr>${ds}${Q.min_applied?`<tr><td>الحد الأدنى للمشروع</td><td class="num">${money76(Q.after)} ر.س</td></tr>`:''}
    <tr><td>الإجمالي قبل الضريبة</td><td class="num">${money76(Q.after)} ر.س</td></tr><tr><td>ضريبة القيمة المضافة ${esc(+(Q.vat_pct??15))}%</td><td class="num">${money76(Q.vat)} ر.س</td></tr>
    <tr class="g"><td>الإجمالي شامل الضريبة</td><td class="num">${money76(Q.total)} ر.س</td></tr></table>
   ${typeof after140Html==='function'?after140Html(Q):''}<div class="box" style="margin-top:10px"><h4>الشروط</h4><ul style="margin:0;padding-inline-start:18px">
    <li>العرض صالح حتى ${esc(q.valid_until)}، ومبني على البيانات والملفات المرفوعة في الطلب ${esc(q.code||'')}؛ أي تغيير فيها يصدر عرضاً جديداً.</li>
    <li>يُؤكَّد الطلب من صفحة الطلب: بقبول العقد إلكترونياً برمز يصل إلى بريدكم ثم الدفع، أو بالدفع المباشر بعد الموافقة على هذا العرض.</li>
    <li>الدفع بالبطاقة أو مدى أو Apple Pay أو التحويل البنكي، وتصدر فاتورة ضريبية بالمبلغ.</li><li>تبدأ تهيئة مساحتكم بعد استلام الدفع واعتماد المزوّد.</li></ul></div>
   ${s.footer?`<p class="mut" style="margin-top:10px;white-space:pre-wrap">${esc(s.footer)}</p>`:''}<div class="hash">SHA-256: ${esc(q.hash||'')}</div></div>`}
async function qt127Print(q){const w=window.open('','_blank');if(!w)return toast('اسمح بالنوافذ المنبثقة لطباعة العرض.');
  let qr='';try{await needQR();qr=qrSvg(`${q.no}|${q.code}|${(q.quote||{}).total}|${q.hash}`)}catch(e){}
  const css=(document.getElementById('nv-nv78')||{}).textContent||'';
  w.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>${esc(q.no)}</title><link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;700;800&display=swap" rel="stylesheet"><style>${css}@page{size:A4;margin:14mm}body{margin:0}</style></head><body>${qt127Doc(q).replace('<div class="qr" data-qr127></div>',`<div class="qr" data-qr127>${qr}</div>`)}<script>document.fonts&&document.fonts.ready.then(()=>setTimeout(()=>print(),300))<\/script></body></html>`);w.document.close()}
/* the step under the files */
{const _s=rq126Side;rq126Side=function(){_s.apply(this,arguments);const box=$('#pc125Req');if(!box||!PC126.page)return;
  box.insertAdjacentHTML('beforeend','<div class="stp q127" id="rq127"></div>');if(PC127.deal&&PC127.tok===PC126.tok)q127Draw();q127Load()}}
{const _d=rq126Dirty;rq126Dirty=function(){_d.apply(this,arguments);const x=q127Dirty();if(PC127.deal&&$('#rq127')&&x!==PC127.dirty){PC127.dirty=x;q127Draw()}}}
async function q127Load(){const seq=++PC127.seq;try{const d=await pc125Rpc('nv_request_deal',{p_token:PC126.tok});if(seq!==PC127.seq)return;PC127.deal=d;PC127.tok=PC126.tok;q127Draw()}
  catch(e){const b=$('#rq127');b&&(b.innerHTML=`<div class="msg7 bad">${esc(q127Err(e.message))}</div>`)}}
const q127Dirty=()=>typeof rq126Key==='function'&&rq126Key()!==PC126.saved;
function q127Draw(){const b=$('#rq127'),d=PC127.deal,pg=PC126.page;if(!b||!d)return;const q=d.quote,dirty=PC127.dirty=q127Dirty();
  const head=`<h3><i>7</i>عرض السعر الرسمي والدفع</h3>`;
  const old=(d.quotes||[]).filter(x=>!q||x.no!==q.no);
  const qcard=q?`<div class="card7" data-q127q="${esc(q.no)}" data-st="${esc(q.status)}"><div class="qt"><div><b class="no" dir="ltr">${esc(q.no)}</b><span class="chip7 ${esc(q.status)}">${esc(QT127_ST[q.status]||q.status)}</span>
      <div style="color:var(--mut);font-size:13px">صدر ${esc(new Date(q.issued_at).toLocaleDateString('en-GB',{timeZone:'Asia/Riyadh'}))} · صالح حتى <span dir="ltr">${esc(q.valid_until)}</span></div></div>
      <div class="tot">${pc125Money((q.quote||{}).total)} ر.س</div></div><div class="acts"><button type="button" class="btn out" data-q127p="${esc(q.no)}">🖨️ طباعة / حفظ PDF</button></div>
      ${old.length?`<div class="old">عروض سابقة: ${old.map(x=>`<a href="#" data-q127p="${esc(x.no)}" dir="ltr">${esc(x.no)}</a>`).join('')}</div>`:''}</div>`:'';
  const save=['paid','won'].includes(d.status)?'':`<div class="card7" data-q127s="${d.remind?'on':'off'}"><b>📧 ارجع إلى طلبك لاحقاً</b><div style="color:var(--mut);font-size:13.5px">الطلب محفوظ تلقائياً على هذا الرابط الخاص. فعّل التذكير ليصلك بريد إذا تركته دون إكمال.</div>
     <label class="ck"><input type="checkbox" id="q127R" ${d.remind?'checked':''}> <span>ذكّرني بالبريد (${esc(pg.email||'')}) — بعد يومين ثم 5 ثم 7 أيام، وتتوقف بعد الإكمال.</span></label>
     <div class="acts"><button type="button" class="btn out" id="q127Save">💾 حفظ إعداد التذكير</button><button type="button" class="btn out" data-q127copy>🔗 نسخ رابط الطلب</button></div><div class="msg7" id="q127SM" role="status"></div></div>`;
  let body='';
  if(d.status==='paid'){body=`<div class="paid7" data-q127paid>✅ تم الدفع${d.invoice?` — الفاتورة <span dir="ltr">${esc(d.invoice.no)}</span>`:''}. شكراً لك؛ سنراجع الطلب ونجهّز مساحتك، ويصلك بريد ببيانات الدخول.${d.invoice?` <a href="#invoice/${esc(d.invoice.token)}">عرض الفاتورة</a>`:''}</div>`}
  else if(d.status==='ordered'){const k=d.contract,iv=d.invoice;
    body=`<div class="card7" data-q127o="${esc(d.pay_mode||'')}"><b>🛒 طلبك مؤكد — ${d.pay_mode==='direct'?'الدفع المباشر':'بالعقد'}</b>
      ${k&&!iv?`<div style="margin-top:6px">العقد <b dir="ltr">${esc(k.no)}</b> — ${esc(({sent:'بانتظار قبولك',accepted:'مقبول',void:'ملغى',expired:'انتهت صلاحية رابطه'})[k.status]||k.status)}.</div>${k.status==='sent'?`<div class="acts"><a class="btn pri" href="#contract/${esc(k.token)}" data-q127c>✍️ افتح العقد واقبله</a></div>`:''}`:''}
      ${iv?`<div style="margin-top:6px">الفاتورة <b dir="ltr">${esc(iv.no)}</b> — ${pc125Money(iv.total)} ر.س${+iv.paid>0?` (مدفوع ${pc125Money(iv.paid)})`:''}.</div><div class="acts"><a class="btn pri" href="#invoice/${esc(iv.token)}" data-q127i>💳 ادفع الفاتورة</a></div>`:''}
      ${!iv?`<div class="acts"><button type="button" class="btn out" data-q127u>↩️ العودة لتعديل الطلب</button></div>`:''}<div class="msg7" id="q127OM" role="status"></div></div>`}
  else{const can=pg.editable,why=(pg.mode==='service'&&pg.input?.estimated)?'أكّد عدد الأصول أو ارفع سجل الأصول قبل إصدار عرض رسمي.':!d.files_ok?'أكمل رفع الملفات المطلوبة السليمة أولاً.':dirty?'احفظ تعديلاتك أولاً.':'';
    const live=q&&q.status==='issued'&&!dirty;
    body=`<p>أصدر عرضاً رسمياً برقم وتاريخ صلاحية من بياناتك وملفاتك الحالية، ثم أكّد الطلب وادفع.</p>${qcard}
      ${can&&!live?`<div class="acts"><button type="button" class="btn pri" id="q127Issue" ${why?'disabled':''}>📄 ${q?'إصدار عرض جديد':'إصدار عرض السعر الرسمي'}</button></div>${why?`<div class="why">${esc(why)}</div>`:''}`:''}
      ${can&&live?q127Order(d):''}<div class="msg7" id="q127QM" role="status"></div>`;
    return b.innerHTML=head+body+save,q127Bind()}
  b.innerHTML=head+(d.status==='ordered'||d.status==='paid'?qcard:'')+body+save;q127Bind()}
function q127Order(d){const pg=PC126.page,B=d.buyer||{},m=PC127.mode==='direct'&&d.seller_ready||!d.contract_ok?'direct':'contract';PC127.mode=m;
  const f=(id,l,v,ph,dir)=>`<div class="fld"><label for="${id}">${l}</label><input type="text" id="${id}" maxlength="160" value="${esc(v||'')}" ${ph?`placeholder="${esc(ph)}"`:''} ${dir?'dir="ltr"':''}></div>`;
  return `<div class="card7" id="q127F"><b>🛒 تأكيد الطلب والدفع</b><div class="modes" role="radiogroup">
    <label class="${m==='contract'?'on':''} ${d.contract_ok?'':'off'}"><input type="radio" name="q127m" value="contract" ${m==='contract'?'checked':''} ${d.contract_ok?'':'disabled'}><span><b>✍️ عقد إلكتروني ثم الدفع</b><small>يصلك رمز على بريدك لقبول العقد، ثم تصدر الفاتورة وتدفعها.</small></span></label>
    <label class="${m==='direct'?'on':''} ${d.seller_ready?'':'off'}"><input type="radio" name="q127m" value="direct" ${m==='direct'?'checked':''} ${d.seller_ready?'':'disabled'}><span><b>💳 الدفع المباشر</b><small>توافق على عرض السعر هنا، وتصدر الفاتورة فوراً.${d.seller_ready?'':' (غير متاح حالياً)'}</small></span></label></div>
    <div class="row">${f('q127L','الاسم النظامي للجهة (يظهر في الفاتورة)',B.legal||pg.company||pg.name)}${f('q127V','الرقم الضريبي (اختياري)',B.vat_no,'3xxxxxxxxxxxxx3',1)}</div>
    <div class="row">${f('q127C','السجل التجاري (اختياري)',B.cr_no,'',1)}${f('q127Y','المدينة',B.city||pg.city)}</div>${f('q127A','العنوان (اختياري)',B.address)}
    <div class="row">${f('q127N','الاسم الكامل للمفوّض *',pg.name)}${f('q127P','الصفة',B.capacity,'المدير العام')}</div>
    <label class="ck"><input type="checkbox" id="q127K"> <span>قرأت عرض السعر ${esc(d.quote.no)} وشروطه، وأنا مفوّض عن الجهة، وأوافق على ${m==='direct'?'الدفع المباشر بموجبه':'إصدار العقد الإلكتروني بموجبه'}.</span></label>
    <div class="acts"><button type="button" class="btn pri" id="q127Go">${m==='direct'?'💳 أكّد الطلب وانتقل للدفع':'✍️ أكّد الطلب وأصدر العقد'}</button></div></div>`}
function q127Bind(){const d=PC127.deal,t=PC126.tok;
  document.querySelectorAll('[data-q127p]').forEach(a=>a.onclick=async e=>{e.preventDefault();try{qt127Print(await pc125Rpc('nv_request_quote_get',{p_token:t,p_no:a.dataset.q127p}))}catch(x){toast(q127Err(x.message))}});
  const msg=(id,tx,k)=>{const m=$('#'+id);m&&(m.textContent=tx||'',m.className='msg7 '+(k||'bad'))};
  const is=$('#q127Issue');is&&(is.onclick=async()=>{is.disabled=true;const o=is.textContent;is.textContent='⏳ جارٍ الإصدار…';
    try{const q=await pc125Rpc('nv_request_quote',{p_token:t});toast(q.reused?'هذا هو عرض السعر الساري.':'✅ صدر عرض السعر '+q.no);await q127Load();setTimeout(()=>{const f=$('#q127F');f&&f.scrollIntoView({behavior:'smooth',block:'center'})},50)}
    catch(e){msg('q127QM',q127Err(e.message));is.disabled=false;is.textContent=o}});
  document.querySelectorAll('[name=q127m]').forEach(r=>r.onchange=()=>{PC127.mode=r.value;const keep={};document.querySelectorAll('#q127F input[type=text]').forEach(x=>keep[x.id]=x.value);q127Draw();Object.entries(keep).forEach(([k,v])=>{const x=$('#'+k);x&&(x.value=v)})});
  const go=$('#q127Go');go&&(go.onclick=async()=>{const v=id=>($('#'+id)||{}).value||'';
    if(!$('#q127K').checked)return msg('q127QM','أكّد قراءة عرض السعر والموافقة عليه.');if(v('q127N').trim().length<3)return msg('q127QM','اكتب الاسم الكامل للمفوّض.');
    go.disabled=true;msg('q127QM','جارٍ التأكيد…','ok');
    try{const r=await pc125Rpc('nv_request_order',{p_token:t,p:{mode:PC127.mode,quote_no:d.quote.no,accept:true,signer:{name:v('q127N').trim(),capacity:v('q127P').trim()},
        buyer:{legal:v('q127L').trim(),vat_no:v('q127V').replace(/[٠-٩]/g,c=>'٠١٢٣٤٥٦٧٨٩'.indexOf(c)).trim(),cr_no:v('q127C').trim(),address:v('q127A').trim(),city:v('q127Y').trim()}}});
      PC127.deal=r;if(r.go){location.hash=r.go}else q127Draw()}
    catch(e){msg('q127QM',q127Err(e.message));go.disabled=false}});
  const un=document.querySelector('[data-q127u]');un&&(un.onclick=async()=>{if(!confirm('العودة لتعديل الطلب تلغي العقد الذي لم يُقبل بعد، وتحتاج بعدها إلى إصدار عرض جديد. متابعة؟'))return;
    try{await pc125Rpc('nv_request_unorder',{p_token:t});const pg=await pc125Rpc('nv_request_page',{p_token:t});rq126Set(pg);rq126Draw()}catch(e){msg('q127OM',q127Err(e.message))}});
  const sv=$('#q127Save');sv&&(sv.onclick=async()=>{sv.disabled=true;try{PC127.deal=await pc125Rpc('nv_request_save',{p_token:t,p_remind:$('#q127R').checked});q127Draw();msg('q127SM',$('#q127R').checked?'✅ حُفظ — سنذكّرك بالبريد.':'✅ حُفظ — أوقفنا التذكير.','ok')}catch(e){msg('q127SM',q127Err(e.message));sv.disabled=false}});
  const cp=document.querySelector('[data-q127copy]');cp&&(cp.onclick=async()=>{const u=location.origin+location.pathname+'#req/'+t;try{await navigator.clipboard.writeText(u);toast('نُسخ الرابط — احتفظ به ولا تشاركه.')}catch(e){prompt('انسخ الرابط:',u)}})}
/* the page header refreshes the deal when the client comes back from the contract / invoice page */
{const _l=rq125Load;rq125Load=async function(){PC127.deal=null;return _l.apply(this,arguments)}}

/* the team page: the quotation, the order and the payment of each request */
Object.assign(RQ125_ST,{ordered:['طلب مؤكد','primary'],paid:['مدفوع','success']});
{const _d=rq125Draw;rq125Draw=function(){_d.apply(this,arguments);const L=RQ125.list||[];
  document.querySelectorAll('#rq125T select[data-rqst]').forEach(s=>s.querySelectorAll('option[value=ordered],option[value=paid]').forEach(o=>{if(!o.selected)o.remove();else s.disabled=true}));
  document.querySelectorAll('#rq125T tr[data-rqrow]').forEach(tr=>{const r=L.find(x=>x.id===tr.dataset.rqrow);if(!r)return;const td=tr.children[0];if(td.querySelector('[data-rq127]'))return;
    const qt=r.qt,ct=r.ct,iv=r.inv,bits=[];
    if(qt)bits.push(`📄 <span dir="ltr">${esc(qt.no)}</span>`);if(ct)bits.push(`✍️ <span dir="ltr">${esc(ct.no)}</span> ${ct.accepted_at?'مقبول':'بانتظار القبول'}`);
    if(iv)bits.push(`🧾 <span dir="ltr">${esc(iv.no)}</span> ${iv.status==='paid'?'<b class="text-success">مدفوعة</b>':iv.status==='credited'?'ملغاة':`${pc125Money(iv.paid)} / ${pc125Money(iv.total)}`}`);
    if(r.remind===false)bits.push('🔕 التذكير متوقف');
    if(bits.length)td.insertAdjacentHTML('beforeend',`<div class="small mt-1 text-muted" data-rq127="${esc(r.status)}">${bits.join(' · ')}</div>`)})}}
</script>
