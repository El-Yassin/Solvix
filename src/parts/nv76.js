<style id="nv-nv76">
.ct76-body{background:#eef2f9;margin:0}
.ct76{font-family:Cairo,Tahoma,sans-serif;color:#0f172a;max-width:920px;margin:0 auto;padding:18px 14px 60px}
.ct76 .top{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:14px}.ct76 .top img{height:34px}
.ct76 .card{background:#fff;border-radius:16px;box-shadow:0 1px 3px rgba(15,23,42,.08);padding:18px 20px;margin-bottom:14px;position:relative;overflow:hidden}
.ct76 .card:before{content:"";position:absolute;inset:0 0 auto 0;height:3px;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
.ct76 h1{font-size:1.3rem;margin:0 0 4px}.ct76 .sub{color:#64748b;font-size:.9rem}
.ct76 .st{align-self:flex-start;display:inline-block;border-radius:999px;padding:2px 12px;font-size:.8rem;font-weight:700}
.ct76 .st.sent{background:#dbeafe;color:#1d4ed8}.ct76 .st.accepted{background:#dcfce7;color:#15803d}.ct76 .st.void,.ct76 .st.expired{background:#fee2e2;color:#b42318}
.ct76 .tabs{display:flex;gap:6px;margin-bottom:10px}.ct76 .tabs button{all:unset;cursor:pointer;padding:6px 16px;border-radius:999px;background:#e2e8f0;font-weight:700;font-size:.88rem}
.ct76 .tabs button.on{background:linear-gradient(90deg,#2563eb,#7c3aed);color:#fff}
.ct76 .doc{line-height:1.9;font-size:.95rem}.ct76 .doc h2{font-size:1.1rem;margin:4px 0 10px}.ct76 .doc h3{font-size:1rem;margin:16px 0 4px;color:#1e3a8a}.ct76 .doc p{margin:0 0 6px}
.ct76 .doc[dir=ltr]{text-align:left}
.ct76 table.of{width:100%;border-collapse:collapse;font-size:.9rem}.ct76 table.of th,.ct76 table.of td{border-bottom:1px solid #e2e8f0;padding:7px 8px;text-align:start;vertical-align:top}
.ct76 table.of th{width:38%;color:#475569;font-weight:600}.ct76 table.of tr.tot td,.ct76 table.of tr.tot th{font-weight:800;color:#0f172a;border-top:2px solid #0f172a}
.ct76 .hash{font-family:ui-monospace,Menlo,monospace;font-size:.72rem;word-break:break-all;color:#475569;direction:ltr;display:block;text-align:left}
.ct76 label.f{display:block;font-weight:700;font-size:.85rem;margin:10px 0 4px}
.ct76 input[type=text],.ct76 input[type=email],.ct76 input.code{width:100%;box-sizing:border-box;border:1px solid #cbd5e1;border-radius:10px;padding:9px 12px;font:inherit}
.ct76 input.code{letter-spacing:.5em;text-align:center;font-size:1.3rem;direction:ltr;max-width:240px}
.ct76 .ck{display:flex;gap:8px;align-items:flex-start;margin:12px 0;font-size:.9rem}
.ct76 .btn76{all:unset;cursor:pointer;display:inline-block;border-radius:12px;padding:10px 20px;font-weight:700;background:linear-gradient(90deg,#2563eb,#7c3aed);color:#fff;text-align:center}
.ct76 .btn76[disabled]{opacity:.5;cursor:not-allowed}.ct76 .btn76.ghost{background:#e2e8f0;color:#0f172a}
.ct76 .msg{margin-top:10px;font-size:.9rem;border-radius:10px;padding:8px 12px}.ct76 .msg.bad{background:#fee2e2;color:#b42318}.ct76 .msg.ok{background:#dcfce7;color:#15803d}.ct76 .msg.info{background:#dbeafe;color:#1d4ed8}
.ct76 .rec{border:2px solid #15803d;border-radius:14px;padding:14px 16px;background:#f0fdf4}
.ct76 .foot{color:#64748b;font-size:.8rem;text-align:center;margin-top:20px}
@media print{.ct76-body{background:#fff}.ct76 .noprint{display:none!important}.ct76 .card{box-shadow:none;border:1px solid #cbd5e1;break-inside:avoid-page}.ct76 .doc-all{display:block!important}}
.ct76a-chip{display:inline-block;font-size:.72rem;border-radius:999px;padding:1px 9px;font-weight:700}
.ct76a-chip.sent{background:#dbeafe;color:#1d4ed8}.ct76a-chip.accepted{background:#dcfce7;color:#15803d}.ct76a-chip.void,.ct76a-chip.expired{background:#fee2e2;color:#b42318}.ct76a-chip.wait{background:#fef3c7;color:#92400e}
.ct76a-tot{background:var(--bs-tertiary-bg);border-radius:10px;padding:8px 12px;font-variant-numeric:tabular-nums}
</style>
<script id="nv-nv76">
/* NV76 — phase 3: contracts accepted electronically (migration 058 + Edge Function solvix-contract).
   Provider side (clients page, system Admin): templates with versions, a contract per client built from a template + the order form
   (plan, dates, limits, parts, fee, 15 % VAT, payment), a private link #contract/<token> sent to the client's signatory.
   Public page (no account): reads nv_contract_view with the site's publishable key, shows the text in Arabic / English and the order
   form, sends a one-time code to the signatory's e-mail, accepts with name + capacity + the text fingerprint; the function records
   IP / browser, e-mails the record and activates the subscription through client-manager. */
const PAY76={bank:'تحويل بنكي',card:'بطاقة (مدى / فيزا / ماستركارد)',sadad:'سداد',applepay:'Apple Pay',stcpay:'STC Pay',cheque:'شيك',cash:'نقداً',installments:'أقساط',other:'أخرى'};
const PAY76_EN={bank:'Bank transfer',card:'Card (mada / Visa / Mastercard)',sadad:'SADAD',applepay:'Apple Pay',stcpay:'STC Pay',cheque:'Cheque',cash:'Cash',installments:'Instalments',other:'Other'};
const PLAN76_EN={trial:'Trial',quarterly:'Quarterly',half:'Half-yearly',yearly:'Yearly',custom:'Custom'};
const MOD76_EN={ai:'AI assistant',recon:'Register reconciliation',live:'Live monitoring',reports:'Reports',analytics:'Analysis',map:'Buildings map',projects:'Projects'};
const LIM76=[['max_schools','المباني','Buildings'],['max_assets','الأصول','Assets'],['max_field','المُقيِّمون','Field supervisors'],['max_staff','حسابات الإدارة','Management accounts'],['max_projects','المشاريع المفتوحة','Open projects']];
const CT76_ST={sent:'بانتظار القبول',accepted:'مقبول',void:'ملغى',expired:'انتهت صلاحية الرابط'};
const CT76_ERR={'invalid link':'رابط العقد غير صالح.','contract not open':'هذا العقد لم يعد متاحاً للقبول (قُبل أو أُلغي).','contract expired':'انتهت صلاحية رابط العقد — اطلب من المزوّد رابطاً جديداً.','too many codes':'طُلبت رموز كثيرة — حاول بعد ساعة.','code expired':'انتهت صلاحية الرمز — اطلب رمزاً جديداً.','too many attempts':'محاولات خاطئة كثيرة — اطلب رمزاً جديداً.','text changed':'تغيّر نص العقد بعد فتح الصفحة — أعد تحميلها.','signer name required':'اكتب اسمك الكامل.','invalid code':'الرمز غير صحيح.','mail failed':'تعذّر إرسال البريد — حاول بعد قليل.','mail not configured':'تعذّر إرسال البريد: خدمة البريد غير مُعدّة في الخادم (MAIL_FROM أو مفتاح Brevo / Resend غير موجود). أبلغ مزوّد الخدمة.','mail ip blocked':'تعذّر إرسال البريد: مزوّد البريد (Brevo) رفض عنوان IP الخادم. يجب إيقاف قيد عناوين IP في إعدادات Brevo. أبلغ مزوّد الخدمة.','mail sender not verified':'تعذّر إرسال البريد: عنوان المُرسل غير موثَّق لدى مزوّد البريد. أبلغ مزوّد الخدمة.','mail account not active':'تعذّر إرسال البريد: حساب مزوّد البريد (Brevo) لم يُفعَّل بعد للإرسال أو تحت المراجعة. أبلغ مزوّد الخدمة.','mail key invalid':'تعذّر إرسال البريد: مفتاح مزوّد البريد غير صحيح. أبلغ مزوّد الخدمة.','failed':'تعذّر إتمام الطلب — حاول بعد قليل.'};
const ct76Err=m=>CT76_ERR[m]||Object.entries(CT76_ERR).find(([k])=>String(m||'').includes(k))?.[1]||String(m||'تعذّر إتمام الطلب');
const money76=v=>Number(v||0).toLocaleString('en-US',{minimumFractionDigits:2,maximumFractionDigits:2});
/* the public page always talks to the site's own (provider) project, whatever project this device is connected to */
async function ct76Client(){if(!SOLVIX_CFG.url)return Cloud.sb();if(window.__ct76c)return window.__ct76c;if(!(window.supabase&&window.supabase.createClient))await loadScript(NV_LIB);
  return window.__ct76c=window.supabase.createClient(SOLVIX_CFG.url,SOLVIX_CFG.key,{auth:{persistSession:false,autoRefreshToken:false,storageKey:'solvix-ct76'}})}
async function ct76Fn(body){const c=await ct76Client();const {data,error}=await c.functions.invoke('solvix-contract',{body});
  if(error){let m=error.message,left;try{const j=await error.context.json();m=j.error||m;left=j.left}catch(e){}const x=Error(m);x.left=left;throw x}
  if(!data||!data.ok){const x=Error(data&&data.error||'failed');x.left=data&&data.left;throw x}return data}
/* text of a template: «# » title, «## » heading, other lines paragraphs (escaped) */
function ct76Doc(t){return String(t||'').split(/\r?\n/).map(l=>l.trim()).filter(Boolean).map(l=>l.startsWith('## ')?`<h3>${esc(l.slice(3))}</h3>`:l.startsWith('# ')?`<h2>${esc(l.slice(2))}</h2>`:`<p>${esc(l)}</p>`).join('')}
function ct76Order(t,en){t=t||{};const L=(a,b)=>en?b:a,none=L('بلا حد','No limit');
  const mods=!t.modules?L('كل أجزاء المنصة','All platform modules'):Object.keys(MOD75).filter(k=>t.modules[k]).map(k=>en?MOD76_EN[k]:MOD75[k]).join(en?', ':'، ')||'—';
  const rows=[[L('النموذج','Model'),t.model==='service'?L('خدمة حصر مُدارة','Managed inventory service'):L('ترخيص استخدام المنصة','Platform licence')],
   [L('الباقة','Plan'),en?PLAN76_EN[t.plan]||t.plan:PLAN_L[t.plan]||t.plan],[L('بداية الاشتراك','Start'),t.starts_at||L('عند القبول','On acceptance')],[L('نهاية الاشتراك','End'),t.ends_at||'—'],[L('أيام السماح بعد الانتهاء','Grace days'),t.grace_days??7],
   ...LIM76.map(([k,a,b])=>[L(a,b),t[k]==null?none:nf(t[k])]),[L('أجزاء المنصة','Modules'),mods],
   [L('اعتماد العميل للتسليم','Client sign-off'),t.signoff?L('مطلوب','Required'):L('غير مطلوب','Not required')]];
  if(t.portal_users!=null)rows.push([L('حسابات متابعة العميل','Client follow-up accounts'),nf(t.portal_users)]);
  rows.push([L('طريقة الدفع','Payment method'),(en?PAY76_EN:PAY76)[t.payment_method]||t.payment_method||'—'],[L('جدول الدفع','Payment schedule'),t.payment_schedule||'—']);
  if(t.notes)rows.push([L('ملاحظات','Notes'),t.notes]);
  rows.push([L('الرسوم قبل الضريبة','Fee before VAT'),L('ريال ','SAR ')+money76(t.fee)],[L('ضريبة القيمة المضافة','VAT')+` (${t.vat_pct??15}%)`,L('ريال ','SAR ')+money76(t.vat)]);
  return `<table class="of">${rows.map(([a,b])=>`<tr><th>${esc(a)}</th><td>${esc(b)}</td></tr>`).join('')}<tr class="tot"><th>${L('الإجمالي شامل الضريبة','Total incl. VAT')}</th><td>${L('ريال ','SAR ')}${money76(t.total)}</td></tr></table>`}
/* ---------- public page #contract/<token> ---------- */
const CT76={lang:'ar'};
const ct76Name=()=>{try{return S.settings.app_name||'Solvix'}catch(e){return 'Solvix'}};
async function vContract76(token,force){
  /* boot may route twice on a cold start: the same link already shown (or loading) is not drawn again unless forced */
  if(!force&&CT76.shown===token&&document.querySelector('.ct76'))return;CT76.shown=token;const seq=CT76.seq=(CT76.seq||0)+1;
  destroyCharts&&destroyCharts();setMode('auth');document.documentElement.lang='ar';document.documentElement.dir='rtl';document.documentElement.removeAttribute('data-bs-theme');
  document.body.className='ct76-body';app().className='';document.title='عقد — '+ct76Name();
  const wrap=h=>`<div class="ct76" dir="rtl"><div class="top"><img src="${NV_LOGO}" alt="${esc(ct76Name())}"><span class="sub">قبول العقد إلكترونياً</span></div>${h}<div class="foot">الصفحة خاصة بهذا العقد — لا تشارك رابطها.</div></div>`;
  app().innerHTML=wrap(`<div class="card">جارٍ تحميل العقد…</div>`);
  if(!/^[0-9a-f]{64}$/.test(token||''))return app().innerHTML=wrap(`<div class="card"><div class="msg bad">${ct76Err('invalid link')}</div></div>`);
  let v;try{const c=await ct76Client();const r=await c.rpc('nv_contract_view',{p_token:token});if(r.error)throw Error(r.error.message);v=r.data}
  catch(e){return app().innerHTML=wrap(`<div class="card"><div class="msg bad">${esc(ct76Err(e.message))}</div></div>`)}
  if(seq!==CT76.seq)return;CT76.v=v;CT76.token=token;const t=v.terms||{},st=v.status;
  const prov=v.provider||{},pv=[prov.company,prov.email,prov.phone].filter(Boolean).map(esc).join(' · ');
  const tabs=`<div class="tabs noprint" role="tablist"><button type="button" data-ct76l="ar" class="${CT76.lang==='ar'?'on':''}">العربية</button><button type="button" data-ct76l="en" class="${CT76.lang==='en'?'on':''}" ${v.text_en?'':'hidden'}>English</button></div>`;
  const doc=`<div class="doc" dir="rtl" data-doc="ar" ${CT76.lang==='ar'?'':'hidden'}>${ct76Doc(v.text_ar)}<h3>نموذج الطلب</h3>${ct76Order(t,false)}</div>${v.text_en?`<div class="doc" dir="ltr" data-doc="en" ${CT76.lang==='en'?'':'hidden'}>${ct76Doc(v.text_en)}<h3>Order form</h3>${ct76Order(t,true)}</div>`:''}`;
  const A=v.accepted;
  const rec=A?`<div class="rec" id="ct76Rec" data-kpi="ct76" data-val="accepted"><b>✅ تم قبول العقد إلكترونياً</b><table class="of" style="margin-top:8px">
    <tr><th>رقم العقد</th><td>${esc(v.no)}</td></tr><tr><th>القابل</th><td>${esc(A.name)}${A.capacity?' — '+esc(A.capacity):''}</td></tr><tr><th>وقت القبول</th><td dir="ltr" style="text-align:start">${esc(new Date(A.at).toLocaleString('en-GB',{timeZone:'Asia/Riyadh'}))} (Riyadh)</td></tr>
    <tr><th>بصمة النص المقبول</th><td><span class="hash">${esc(A.hash)}</span></td></tr>${v.pay?`<tr><th>الفاتورة</th><td>${v.pay.invoice?`<b dir="ltr">${esc(v.pay.invoice_no)}</b> — ${v.pay.status==='paid'?'مدفوعة':'بانتظار الدفع'}`:'قيد الإصدار'}</td></tr>`:`<tr><th>تفعيل الاشتراك</th><td>${A.activated?'تم التفعيل':'قيد التفعيل لدى المزوّد'}</td></tr>`}</table>
    <div class="noprint" style="margin-top:10px;display:flex;gap:8px;flex-wrap:wrap">${v.pay&&v.pay.invoice&&v.pay.status!=='paid'?`<a class="btn76" href="#invoice/${esc(v.pay.invoice)}" data-ct76pay>💳 ادفع الفاتورة</a>`:''}${v.pay&&v.pay.back?`<a class="btn76 ghost" href="${esc(v.pay.back)}">↩️ صفحة الطلب</a>`:''}<button type="button" class="btn76 ghost" data-ct76p>🖨️ طباعة / حفظ PDF</button></div></div>`:'';
  const form=st==='sent'?`<div class="card noprint" id="ct76Form" data-kpi="ct76" data-val="sent"><h1 style="font-size:1.1rem">قبول العقد</h1><p class="sub">يُرسل رمز من 6 أرقام إلى بريد المفوّض بالتوقيع ${esc(v.signer_email)}. القبول بعد إدخال الرمز توقيع إلكتروني ملزم.</p>
    <label class="f" for="ct76N">الاسم الكامل للمفوّض *</label><input type="text" id="ct76N" value="${esc(v.signer_name||'')}" maxlength="160" autocomplete="name">
    <label class="f" for="ct76C">الصفة</label><input type="text" id="ct76C" value="${esc(v.signer_capacity||'')}" maxlength="160" placeholder="المدير العام">
    <label class="ck"><input type="checkbox" id="ct76K"> <span>قرأت العقد بنصيه ونموذج الطلب، وأنا مفوّض بالتوقيع عن ${esc(v.customer||'العميل')}، وأوافق على قبوله إلكترونياً.</span></label>
    <button type="button" class="btn76" id="ct76Otp" disabled>📧 أرسل رمز التحقق</button>
    <div id="ct76Step2" hidden><label class="f" for="ct76Code">رمز التحقق</label><input class="code" id="ct76Code" inputmode="numeric" maxlength="6" autocomplete="one-time-code">
     <div style="margin-top:10px;display:flex;gap:8px;flex-wrap:wrap"><button type="button" class="btn76" id="ct76Ok">✍️ أقبل العقد</button><button type="button" class="btn76 ghost" id="ct76Again" disabled>إعادة إرسال الرمز</button></div></div>
    <div id="ct76Msg" role="status"></div></div>`
   :st==='accepted'?'':`<div class="card" data-kpi="ct76" data-val="${esc(st)}"><div class="msg bad">${st==='void'?'أُلغي هذا العقد من المزوّد ولم يعد متاحاً للقبول.':'انتهت صلاحية رابط هذا العقد. اطلب من المزوّد رابطاً جديداً.'}</div></div>`;
  app().innerHTML=wrap(`<div class="card"><div style="display:flex;justify-content:space-between;gap:10px;flex-wrap:wrap"><div><h1>${esc(v.no)}</h1><div class="sub">${esc(v.customer||'')}${st==='sent'?' · صالح حتى '+esc(fmtYmd(v.expires_at)):''}</div></div><span class="st ${esc(st)}">${esc(CT76_ST[st]||st)}</span></div>${pv?`<div class="sub" style="margin-top:6px">المزوّد: ${pv}</div>`:''}</div>
    ${rec}<div class="card">${tabs}${doc}<div style="margin-top:12px"><span class="sub">بصمة النص — تُحفظ مع القبول (<span dir="ltr">SHA-256</span>):</span><span class="hash" id="ct76H">${esc(v.text_hash)}</span></div></div>${form}`);
  $$('[data-ct76l]').forEach(b=>b.onclick=()=>{CT76.lang=b.dataset.ct76l;$$('[data-ct76l]').forEach(x=>x.classList.toggle('on',x===b));$$('[data-doc]').forEach(d=>d.hidden=d.dataset.doc!==CT76.lang)});
  $$('[data-ct76p]').forEach(b=>b.onclick=()=>{$$('[data-doc]').forEach(d=>d.hidden=false);window.print();$$('[data-doc]').forEach(d=>d.hidden=d.dataset.doc!==CT76.lang)});
  if(st!=='sent')return;
  const msg=(t,k)=>{const m=$('#ct76Msg');if(m)m.innerHTML=t?`<div class="msg ${k||'bad'}">${esc(t)}</div>`:''};
  const K=$('#ct76K'),N=$('#ct76N'),O=$('#ct76Otp'),ready=()=>{O.disabled=!(K.checked&&N.value.trim().length>=3)};K.onchange=ready;N.oninput=ready;
  let cool=0;const tick=()=>{const a=$('#ct76Again');if(!a)return;if(cool>0){a.disabled=true;a.textContent=`إعادة الإرسال بعد ${cool} ث`;cool--;setTimeout(tick,1000)}else{a.disabled=false;a.textContent='إعادة إرسال الرمز'}};
  const send=async b=>{b.disabled=true;msg('');try{const r=await ct76Fn({action:'otp',token});$('#ct76Step2').hidden=false;O.hidden=true;msg(`أُرسل الرمز إلى ${r.to||v.signer_email}. صالح لمدة 10 دقائق.`,'info');cool=60;tick();setTimeout(()=>$('#ct76Code')&&$('#ct76Code').focus(),50)}
    catch(e){msg(ct76Err(e.message));b.disabled=false}};
  O.onclick=()=>send(O);$('#ct76Again').onclick=e=>send(e.currentTarget);
  $('#ct76Ok').onclick=async e=>{const b=e.currentTarget,code=($('#ct76Code').value||'').replace(/[٠-٩]/g,d=>'٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/\D/g,'');
    if(code.length!==6)return msg('اكتب الرمز المكوّن من 6 أرقام.');if(!K.checked)return msg('أكّد قراءة العقد والموافقة عليه.');
    b.disabled=true;msg('جارٍ تسجيل القبول…','info');
    try{const r=await ct76Fn({action:'accept',token,code,name:N.value.trim(),capacity:$('#ct76C').value.trim(),hash:v.text_hash});
      if(r.invoice){toast('تم قبول العقد — صدرت الفاتورة، انتقل للدفع.',6000);location.hash='#invoice/'+r.invoice;return}
      toast(r.activated?'تم قبول العقد وتفعيل الاشتراك.':'تم قبول العقد.',6000);await vContract76(token,true);
      if(r.mailed===false)msg('سُجّل القبول، لكن تعذّر إرسال نسخة البريد — اطبع الصفحة واحتفظ بها.','info')}
    catch(x){msg(ct76Err(x.message)+(x.left!=null?` المحاولات المتبقية: ${x.left}.`:''));b.disabled=false}}}
/* ---------- provider: contracts of each client (clients page) ---------- */
const ct76Link=tok=>location.origin+location.pathname+'#contract/'+tok;
async function ct76Rpc(fn,args){const r=await (await Cloud.sb()).rpc(fn,args||{});if(r.error)throw Error(r.error.message);return r.data}
const CT76_AERR={'signer e-mail required':'اكتب بريد المفوّض بالتوقيع.','signer name required':'اكتب اسم المفوّض بالتوقيع.','end date required':'حدد تاريخ نهاية الاشتراك.','end before start':'تاريخ النهاية قبل البداية.','invalid fee':'الرسوم غير صحيحة.','invalid vat':'نسبة الضريبة غير صحيحة.','template not found':'اختر قالب العقد.','reason required':'اكتب سبب الإلغاء (3 أحرف على الأقل).','invalid template code':'رمز القالب: حروف إنجليزية صغيرة وأرقام و - أو _ (2–40).','title and arabic text required':'اكتب العنوان والنص العربي.','only a contract waiting':'لا يُلغى إلا عقد ينتظر القبول.'};
const ct76AErr=m=>Object.entries(CT76_AERR).find(([k])=>String(m||'').includes(k))?.[1]||String(m||'');
function ct76Modal(id,title,body,foot,size){const old=document.getElementById(id);
  if(old&&old.classList.contains('show')){old.querySelector('.modal-title').innerHTML=title;old.querySelector('.modal-body').innerHTML=body;return {el:old,m:bootstrap.Modal.getOrCreateInstance(old)}}old?.remove();
  document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="${id}" tabindex="-1"><div class="modal-dialog ${size||'modal-xl'} modal-dialog-centered modal-dialog-scrollable"><div class="modal-content"><div class="modal-header"><h5 class="modal-title">${title}</h5><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="إغلاق"></button></div><div class="modal-body">${body}</div>${foot?`<div class="modal-footer">${foot}</div>`:''}</div></div></div>`);
  const el=document.getElementById(id),m=bootstrap.Modal.getOrCreateInstance(el);el.addEventListener('hidden.bs.modal',()=>el.remove(),{once:true});m.show();return {el,m}}
function ct76Share(x,c){const link=ct76Link(x.token),txt=`عقد ${x.no} — ${c.name}\nللاطلاع على العقد وقبوله إلكترونياً:\n${link}\nالرابط صالح حتى ${fmtYmd(x.expires_at)}.`;
  return `<div class="input-group input-group-sm"><input class="form-control" readonly dir="ltr" value="${esc(link)}" data-ct76link><button type="button" class="btn btn-outline-secondary" data-ct76copy="${esc(link)}"><i class="bi bi-clipboard"></i> نسخ</button>
   <a class="btn btn-outline-success" target="_blank" rel="noopener" href="https://wa.me/${esc(String(x.signer_mobile||'').replace(/\D/g,'').replace(/^0/,'966'))}?text=${encodeURIComponent(txt)}"><i class="bi bi-whatsapp"></i></a>
   <a class="btn btn-outline-primary" href="mailto:${esc(x.signer_email||'')}?subject=${encodeURIComponent('عقد '+x.no)}&body=${encodeURIComponent(txt)}"><i class="bi bi-envelope"></i></a></div>`}
function ct76BindShare(root){$$('[data-ct76copy]',root).forEach(b=>b.onclick=async()=>{try{await navigator.clipboard.writeText(b.dataset.ct76copy);toast('تم نسخ رابط العقد.')}catch(e){prompt('انسخ الرابط:',b.dataset.ct76copy)}})}
async function ct76Contracts(c){const {el}=ct76Modal('ct76Dlg',`📝 عقود ${esc(c.name)}`,`<div id="ct76L">${skel(120)}</div><hr><div id="ct76New"></div>`);
  let list,tpls;try{[list,tpls]=await Promise.all([ct76Rpc('nv_contracts_list',{p_client:c.id}),ct76Rpc('nv_contract_tpl_list')])}catch(e){el.querySelector('#ct76L').innerHTML=`<div class="alert alert-danger">${esc(e.message)} — شغّل ترقية 058 (العقود) في مشروع المزوّد.</div>`;return}
  const act=(tpls||[]).filter(t=>t.active);
  el.querySelector('#ct76L').innerHTML=`<h6>العقود (${nf(list.length)})</h6>${list.length?`<div class="table-responsive"><table class="table table-sm align-middle" id="ct76T"><thead><tr><th>الرقم</th><th>الحالة</th><th>المفوّض</th><th>الإجمالي</th><th>أُنشئ</th><th>فُتح</th><th>القبول / التفعيل</th><th></th></tr></thead><tbody>
   ${list.map(x=>`<tr data-ct76row="${esc(x.id)}" data-st="${esc(x.status)}"><td><b>${esc(x.no)}</b><div class="small text-muted">${x.kind==='service'?'خدمة مُدارة':'ترخيص'}</div></td><td><span class="ct76a-chip ${esc(x.status)}">${esc(CT76_ST[x.status]||x.status)}</span>${x.void_reason?`<div class="small text-muted">${esc(x.void_reason)}</div>`:''}</td>
    <td>${esc(x.signer_name)}<div class="small text-muted" dir="ltr">${esc(x.signer_email)}</div></td><td class="num">${money76((x.terms||{}).total)}</td><td>${esc(fmtYmd(x.created_at))}</td><td>${x.viewed_at?esc(fmtYmd(x.viewed_at)):'—'}</td>
    <td>${x.accepted_at?`${esc(fmtYmd(x.accepted_at))} — ${esc(x.accepted_name||'')}<div class="small ${x.activate_error?'text-danger':'text-success'}">${x.activated_at?'فُعّل الاشتراك':x.activate_error?'تعذّر التفعيل: '+esc(x.activate_error):'لم يُفعَّل بعد'}</div>`:'—'}</td>
    <td style="min-width:260px">${x.status==='sent'?ct76Share(x,c)+`<button type="button" class="btn btn-sm btn-link text-danger px-0" data-ct76void="${esc(x.id)}">إلغاء العقد</button>`:''}${x.accepted_at&&!x.activated_at?`<button type="button" class="btn btn-sm btn-outline-success" data-ct76act="${esc(x.id)}">تفعيل الآن</button>`:''}</td></tr>`).join('')}</tbody></table></div>`:'<p class="text-muted small">لا توجد عقود لهذا العميل بعد.</p>'}`;
  ct76BindShare(el);
  $$('[data-ct76void]',el).forEach(b=>b.onclick=async()=>{const r=prompt('سبب إلغاء العقد (يظهر للعميل إذا فتح الرابط):');if(r==null)return;try{await ct76Rpc('nv_contract_void',{p_id:b.dataset.ct76void,p_reason:r});toast('أُلغي العقد.');ct76Contracts(c)}catch(e){toast(ct76AErr(e.message),7000)}});
  $$('[data-ct76act]',el).forEach(b=>b.onclick=async()=>{b.disabled=true;try{await clientAction('contract_activate',{contract_id:b.dataset.ct76act});toast('تم تفعيل الاشتراك من العقد.');ct76Contracts(c)}catch(e){toast(e.message,8000);b.disabled=false}});
  ct76NewForm(el.querySelector('#ct76New'),c,act)}
function ct76NewForm(box,c,tpls){const d=x=>x?new Date(new Date(x).getTime()+10800000).toISOString().slice(0,10):'';
  const inp=(k,l,v,t,ex,col)=>`<div class="col-md-${col||4}"><label class="form-label small fw-bold" for="ct_${k}">${l}</label><input class="form-control form-control-sm" id="ct_${k}" type="${t||'text'}" value="${esc(v??'')}" ${ex||''}></div>`;
  if(!tpls.length){box.innerHTML='<div class="alert alert-warning">لا يوجد قالب عقد مفعّل — أضف قالباً من «📄 قوالب العقود».</div>';return}
  box.innerHTML=`<h6>عقد جديد</h6><form id="ct76F" class="row g-2" novalidate>
   <div class="col-md-4"><label class="form-label small fw-bold" for="ct_tpl">القالب</label><select class="form-select form-select-sm" id="ct_tpl">${tpls.map(t=>`<option value="${esc(t.id)}">${esc(t.title)} — v${t.version}</option>`).join('')}</select></div>
   ${inp('sname','اسم المفوّض بالتوقيع *',c.contact_name,'text','required')}${inp('scap','صفته','','text','placeholder="المدير العام"')}${inp('smail','بريده *',c.email,'email','required dir="ltr"')}${inp('smob','جواله (للواتساب)','','tel','dir="ltr" placeholder="05xxxxxxxx"')}
   <div class="col-md-4"><label class="form-label small fw-bold" for="ct_plan">الباقة</label><select class="form-select form-select-sm" id="ct_plan">${Object.entries(PLAN_L).map(([v,l])=>`<option value="${v}" ${(c.plan||'yearly')===v?'selected':''}>${l}</option>`).join('')}</select></div>
   ${inp('start','بداية الاشتراك',d(c.starts_at)||new Date().toISOString().slice(0,10),'date')}${inp('end','نهاية الاشتراك *',d(c.ends_at),'date','required')}${inp('grace','أيام السماح',c.grace_days??7,'number','min="0" max="90"')}
   ${LIM76.map(([k,l])=>inp(k,l,c[k]??'','number','min="0" step="1" placeholder="بلا حد"',3)).join('')}
   <div class="col-12"><div class="small fw-bold mb-1">أجزاء المنصة</div><div class="d75-m"><label><input type="checkbox" id="ct_mall" ${c.modules?'':'checked'}> كل الأجزاء</label>${Object.entries(MOD75).map(([k,l])=>`<label><input type="checkbox" data-ctmod="${k}" ${!c.modules||c.modules[k]?'checked':''} ${c.modules?'':'disabled'}> ${esc(l)}</label>`).join('')}</div></div>
   <div class="col-md-4 d-flex align-items-end"><label class="small"><input type="checkbox" id="ct_signoff"> يتطلب اعتماد العميل للتسليم</label></div>${inp('portal','حسابات متابعة للعميل','','number','min="0" step="1" placeholder="—"')}
   ${inp('fee','الرسوم قبل الضريبة (ريال) *','','number','min="0" step="0.01" required')}${inp('vat','نسبة الضريبة %',15,'number','min="0" max="100" step="0.01"')}
   <div class="col-md-4 d-flex align-items-end"><div class="ct76a-tot w-100" id="ct_tot">—</div></div>
   <div class="col-md-4"><label class="form-label small fw-bold" for="ct_pm">طريقة الدفع</label><select class="form-select form-select-sm" id="ct_pm">${Object.entries(PAY76).map(([k,l])=>`<option value="${k}">${l}</option>`).join('')}</select></div>
   ${inp('ps','جدول الدفع','دفعة واحدة مقدماً عند القبول','text','',5)}${inp('days','صلاحية الرابط (أيام)',14,'number','min="1" max="90"',3)}
   <div class="col-12"><label class="form-label small fw-bold" for="ct_notes">ملاحظات تظهر في نموذج الطلب</label><textarea class="form-control form-control-sm" id="ct_notes" rows="2"></textarea></div>
   <div class="col-12 d-flex gap-2 align-items-center"><button class="btn btn-primary btn-sm" id="ct_go">إنشاء العقد وتجهيز الرابط</button><span class="small text-muted">بعد الإنشاء لا يتغير النص؛ لتعديله ألغِ العقد وأنشئ عقداً جديداً.</span></div>
   <div class="col-12"><div class="alert alert-danger py-2 small d-none" id="ct_err"></div><div id="ct_out"></div></div></form>`;
  const v=k=>(box.querySelector('#ct_'+k)||{}).value?.trim()??'';
  const tot=()=>{const fee=+v('fee')||0,vp=v('vat')===''?15:+v('vat'),vat=Math.round(fee*vp)/100,t=box.querySelector('#ct_tot');t.innerHTML=`الضريبة ${money76(vat)} · <b>الإجمالي ${money76(fee+vat)}</b> ريال`};
  ['fee','vat'].forEach(k=>box.querySelector('#ct_'+k).oninput=tot);tot();
  const ma=box.querySelector('#ct_mall');ma.onchange=()=>$$('[data-ctmod]',box).forEach(x=>{x.disabled=ma.checked;if(ma.checked)x.checked=true});
  box.querySelector('#ct76F').onsubmit=async e=>{e.preventDefault();const err=box.querySelector('#ct_err'),b=box.querySelector('#ct_go');err.classList.add('d-none');
    if(!v('sname')||!v('smail')||!v('end')||v('fee')===''){err.textContent='أكمل الحقول المطلوبة: المفوّض وبريده، نهاية الاشتراك، الرسوم.';err.classList.remove('d-none');return}
    const terms={plan:v('plan'),starts_at:v('start')||null,ends_at:v('end'),grace_days:v('grace'),signoff:box.querySelector('#ct_signoff').checked,portal_users:v('portal'),fee:v('fee'),vat_pct:v('vat'),payment_method:v('pm'),payment_schedule:v('ps'),notes:box.querySelector('#ct_notes').value.trim(),
      modules:ma.checked?null:Object.fromEntries($$('[data-ctmod]',box).map(x=>[x.dataset.ctmod,x.checked]))};for(const [k] of LIM76)terms[k]=v(k);
    b.disabled=true;try{const r=await ct76Rpc('nv_contract_create',{p:{client_id:c.id,template_id:v('tpl'),signer:{name:v('sname'),capacity:v('scap'),email:v('smail'),mobile:v('smob')},terms,days:v('days')}});
      toast(`أُنشئ العقد ${r.no}.`);await ct76Contracts(c);const out=document.querySelector('#ct76Dlg #ct_out');
      if(out){out.innerHTML=`<div class="alert alert-success"><b>${esc(r.no)}</b> جاهز. أرسل الرابط إلى المفوّض:</div>${ct76Share({...r,signer_email:v('smail')||c.email,signer_mobile:''},c)}`;ct76BindShare(out)}}
    catch(x){err.textContent=ct76AErr(x.message);err.classList.remove('d-none');b.disabled=false}}}
async function ct76Templates(box){/* NV96: box = render inside the contracts page instead of a window */let el;if(box&&box.isConnected){box.innerHTML=`<div id="ct76TL">${skel(100)}</div>`;el=box}else{el=ct76Modal('ct76Tpl','📄 قوالب العقود',`<div id="ct76TL">${skel(100)}</div>`).el;box=null}
  let tpls;try{tpls=await ct76Rpc('nv_contract_tpl_list')}catch(e){el.querySelector('#ct76TL').innerHTML=`<div class="alert alert-danger">${esc(e.message)}</div>`;return}
  const act=tpls.filter(t=>t.active);
  el.querySelector('#ct76TL').innerHTML=`<p class="small text-muted">كل حفظ ينشئ إصداراً جديداً ويوقف السابق؛ العقود المنشأة تحتفظ بنصها كما أُرسل. المتغيرات: <code dir="ltr">{{no}} {{customer}} {{contact}} {{plan}} {{starts_at}} {{ends_at}} {{fee}} {{vat}} {{total}} {{payment}}</code> — سطر يبدأ بـ <code>#</code> عنوان و<code>##</code> عنوان قسم.</p>
   <div class="d-flex gap-2 mb-3 flex-wrap"><select class="form-select form-select-sm" style="max-width:340px" id="ct76Pick"><option value="">— قالب جديد —</option>${act.map(t=>`<option value="${esc(t.id)}">${esc(t.code)} — ${esc(t.title)} (v${t.version})</option>`).join('')}</select>
   <span class="small text-muted align-self-center">الإصدارات المحفوظة: ${nf(tpls.length)}</span></div><form id="ct76TF" class="row g-2" novalidate>
   <div class="col-md-3"><label class="form-label small fw-bold" for="tp_code">الرمز</label><input class="form-control form-control-sm" id="tp_code" dir="ltr" maxlength="40"></div>
   <div class="col-md-3"><label class="form-label small fw-bold" for="tp_kind">النموذج</label><select class="form-select form-select-sm" id="tp_kind"><option value="licence">ترخيص استخدام</option><option value="service">خدمة مُدارة</option></select></div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="tp_title">العنوان</label><input class="form-control form-control-sm" id="tp_title" maxlength="200"></div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="tp_ar">النص العربي</label><textarea class="form-control form-control-sm" id="tp_ar" rows="14"></textarea></div>
   <div class="col-md-6"><label class="form-label small fw-bold" for="tp_en">English text</label><textarea class="form-control form-control-sm" id="tp_en" rows="14" dir="ltr"></textarea></div>
   <div class="col-12 d-flex gap-2"><button class="btn btn-primary btn-sm" id="tp_save">حفظ كإصدار جديد</button><div class="alert alert-danger py-1 px-2 small d-none mb-0" id="tp_err"></div></div></form>`;
  const pick=el.querySelector('#ct76Pick'),f=k=>el.querySelector('#tp_'+k);
  const fill=()=>{const t=act.find(x=>x.id===pick.value)||{};f('code').value=t.code||'';f('code').readOnly=!!t.id;f('kind').value=t.kind||'licence';f('title').value=t.title||'';f('ar').value=t.body_ar||'';f('en').value=t.body_en||''};pick.onchange=fill;if(act[0]){pick.value=act[0].id}fill();
  el.querySelector('#ct76TF').onsubmit=async e=>{e.preventDefault();const b=f('save');b.disabled=true;try{const r=await ct76Rpc('nv_contract_tpl_save',{p:{code:f('code').value,kind:f('kind').value,title:f('title').value,body_ar:f('ar').value,body_en:f('en').value}});toast(`حُفظ القالب ${r.code} — الإصدار ${r.version}.`);ct76Templates(box)}
    catch(x){const er=f('err');er.textContent=ct76AErr(x.message);er.classList.remove('d-none');b.disabled=false}}}
/* clients page: «انتظار قبول العقد» on create, a contracts button and the contract state on each card */
{const _ca=clientAction;clientAction=async function(action,values={}){if(action==='create'&&$('#cl_defer')&&$('#cl_defer').checked)values={...values,defer:true};const r=await _ca.call(this,action,values);
  if(action==='create'&&r&&r.deferred)r.warning='حُفظ العميل بانتظار قبول العقد — لن يُجهَّز حسابه حتى يقبل العقد. أنشئ العقد من زر «📝 العقود» في بطاقته.';return r}}
{const _vc=vClients;vClients=async function(){await _vc.apply(this,arguments);if(!$('#clientBox')||!$('#clientForm'))return;
  let list=[];try{list=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]}catch(e){return}
  const save=$('#clientSave');if(save&&!$('#cl_defer'))save.parentElement.insertAdjacentHTML('beforebegin',`<div class="col-12"><label class="small"><input type="checkbox" id="cl_defer"> انتظار قبول العقد قبل التجهيز — يُحفظ العميل ولا يُنشأ حسابه ولا يُرسل الترحيب حتى يقبل العقد إلكترونياً، فيُفعَّل تلقائياً بشروط العقد.</label></div>`);
  const head=$('#clientReminders');if(head&&!$('#ct76TplBtn'))head.insertAdjacentHTML('beforebegin',`<button type="button" class="btn btn-outline-secondary btn-sm ms-auto me-2" id="ct76TplBtn">📄 قوالب العقود</button>`);
  const tb=$('#ct76TplBtn');if(tb)tb.onclick=()=>window.vContracts96?go('#admin/contracts?t=tpl'):ct76Templates();
  for(const c of list){const eb=document.querySelector(`[data-client-edit="${c.id}"]`);if(!eb||eb.parentElement.querySelector('[data-ct76]'))continue;
    eb.insertAdjacentHTML('beforebegin',`<button type="button" class="btn btn-sm btn-outline-dark" data-ct76="${esc(c.id)}">📝 العقود</button>`);
    const k=c.contract,line=k?`العقد ${esc(k.no)}: <span class="ct76a-chip ${esc(k.status)}">${esc(CT76_ST[k.status]||k.status)}</span>${k.accepted_at?` — قُبل ${esc(fmtYmd(k.accepted_at))}`:''}${k.activate_error?` <span class="text-danger">تعذّر التفعيل: ${esc(k.activate_error)}</span>`:''}`
      :c.status==='contract'?'<span class="ct76a-chip wait">بانتظار إنشاء العقد</span>':'';
    if(line)eb.closest('.card-body').querySelector('h5').insertAdjacentHTML('afterend',`<div class="small mb-1" data-ct76line="${esc(c.id)}">${line}</div>`)}
  $$('[data-ct76]').forEach(b=>b.onclick=()=>{const c=list.find(x=>x.id===b.dataset.ct76);if(c)ct76Contracts(c)})}}
</script>
