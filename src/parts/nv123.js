<style id="nv-nv123">
#pr123 .pr-try{position:sticky;top:70px}
#pr123 table.pr-t td,#pr123 table.pr-t th{padding:.3rem .45rem;vertical-align:middle}
#pr123 table.pr-t input[type=number]{max-width:130px}
#pr123 table.pr-t input[type=text]{min-width:120px}
#pr123 .pr-res td{padding:.25rem .4rem}
#pr123 .pr-res .tot td{font-weight:800;font-size:1.05rem;border-top:2px solid #0f172a}
#pr123 .pr-res .dis td{color:#16a34a}
#pr123 .pr-dirty{color:#c2410c;font-weight:700}
#pr123 .pr-hint{font-size:.8rem;color:#64748b}
@media(max-width:1199px){#pr123 .pr-try{position:static}}
</style>
<script id="nv-nv123">
/* NV123 — «التسعير» (#admin/pricing): the platform owner's price table + «جرّب سعراً».
   The table lives in the platform project (migration 088: nv_price_cfg / nv_price_vers); every price — here and later on the public
   calculator, the request page, the quotation and the invoice — comes from ONE server function nv_price_calc(cfg, input).
   This page never computes a price: «جرّب سعراً» sends the table being edited to nv_price_try and shows the answer. */
const PR123={saved:null,cfg:null,dirty:false,tab:'rent',seq:0,timer:0,
  t:{mode:'service',kind:'baseline',levels:4,assets:5000,users:5,modules:[],months:12,billing:'year',labels:0,buildings:{},far:0,reports:'',view_months:0}};
const pr123Can=()=>!!(window.Cloud&&Cloud.on&&typeof isSys==='function'&&isSys()&&Cloud.platform!==false&&(typeof land58On!=='function'||land58On()||!SOLVIX_CFG.url));
window.pr123Can=pr123Can;
PAGE_META.pricing=['bi-currency-exchange','جدول الأسعار ودالة السعر الواحدة — كل سعر يُحسب على الخادم من هذا الجدول'];
const PR123K={baseline:'حصر',validation:'تدقيق',reconciliation:'مطابقة'};
const pr123Money=n=>(Math.round((+n||0)*100)/100).toLocaleString('ar-SA-u-ca-gregory-nu-latn',{minimumFractionDigits:0,maximumFractionDigits:2});
function pr123Err(e){const m=String(e&&e.message||e||'');
  if(/not available here|nv_price|schema cache|Could not find/.test(m))return 'شغّل solvix_setup.sql المحدَّث (الترحيل 088) في مشروع المنصة الرئيسي.';
  if(/only the platform owner/.test(m))return 'هذه الصفحة لمالك المنصة فقط.';
  if(/version conflict/.test(m))return 'حُفظ الجدول من جهاز آخر بعد فتحك له — أعد تحميل الصفحة.';
  const b=m.match(/invalid price table: (.*)/);if(b)return 'قيمة غير صحيحة في الجدول: '+b[1];
  if(/positive asset count required|buildings or assets required/.test(m))return 'أدخل عدد الأصول.';if(/remote sites exceed/.test(m))return 'المواقع البعيدة تتجاوز الإجمالي.';if(/site count required/.test(m))return 'أدخل عدد المواقع.';if(/kind not offered/.test(m))return 'هذا النوع من المشاريع متوقف في الجدول.';
  const z=m.match(/invalid size: (.*)/);if(z)return 'حجم مبنى غير موجود في الجدول: '+z[1];return m}
async function pr123Rpc(fn,args){const c=await Cloud.sb();const {data,error}=await c.rpc(fn,args||{});if(error)throw error;return data}
const pr123Sizes=c=>Object.keys(c.service.bld).sort((a,b)=>(+c.service.bld[b]||0)-(+c.service.bld[a]||0)||a.localeCompare(b,'ar'));
const pr123Clone=o=>JSON.parse(JSON.stringify(o));
function pr123Get(path){return path.reduce((o,k)=>o==null?undefined:o[k],PR123.cfg)}
function pr123Set(path,v){let o=PR123.cfg;for(let i=0;i<path.length-1;i++){if(o[path[i]]==null)o[path[i]]=typeof path[i+1]==='number'?[]:{};o=o[path[i]]}o[path[path.length-1]]=v}
const pr123P=a=>esc(JSON.stringify(a));
const pr123Num=(path,step,attrs)=>`<input type="number" class="form-control form-control-sm" step="${step||'any'}" min="0" data-p="${pr123P(path)}" value="${esc(String(pr123Get(path)??''))}" ${attrs||''}>`;
const pr123Txt=(path)=>`<input type="text" class="form-control form-control-sm" maxlength="80" data-p="${pr123P(path)}" value="${esc(String(pr123Get(path)??''))}">`;
const pr123Chk=(path)=>`<input type="checkbox" class="form-check-input" data-p="${pr123P(path)}" ${pr123Get(path)!==false?'checked':''}>`;
async function vPricing123(){
  if(!pr123Can())return adminShell('pricing','التسعير',emptyBox('bi-eye-slash','هذه الصفحة لمالك المنصة فقط','تُفتح من حساب مالك المنصة على الموقع الرئيسي.',`<a class="btn btn-primary" href="#admin">العودة</a>`));
  const h=location.hash;adminShell('pricing','التسعير',`<div id="pr123">${skel(380)}</div>`);
  try{PR123.saved=await pr123Rpc('nv_price_get')}
  catch(e){if(location.hash===h&&$('#pr123'))$('#pr123').innerHTML=`<div class="alert alert-warning">${esc(pr123Err(e))}</div>`;return}
  if(location.hash!==h)return;
  if(!PR123.dirty||!PR123.cfg)PR123.cfg=pr123Clone(PR123.saved.cfg);
  /* NV130: keys added after the table was saved take the default values (the server does the same: nv_price_fill) */
  {const D=(PR123.saved.default||{}).rent||{},R=PR123.cfg.rent=PR123.cfg.rent||{};for(const k of ['svc','host'])R[k]={...(D[k]||{}),...(R[k]||{})};if(R.rise==null)R.rise=D.rise??0}
  {const S=PR123.cfg.service;for(const k of ['project_setup','site_visit','remote_visit'])if(S[k]==null)S[k]=0;if(!Array.isArray(S.asset_vol))S.asset_vol=[];}
  pr123Draw();pr123Try()}
window.vPricing123=vPricing123;
function pr123Tab(){const c=PR123.cfg,t=PR123.tab;
  if(t==='addons'){const A=c.addons??(PR123.saved.default?.addons?pr123Clone(PR123.saved.default.addons):null);if(!A)return '<div class="alert alert-warning">يلزم تشغيل ترحيل 098 أولاً.</div>';c.addons=A;return `<div class="pr-hint mb-2">تفعيل الخدمة يتطلب سعراً أكبر من صفر. الخدمات الأساسية الحالية تبقى أسعارها في تبويبات التأجير والخدمة الكاملة. الملحق الشهري يبدأ بعد التسليم في مسار الحصر.</div><div class="table-responsive"><table class="table table-sm pr-t"><thead><tr><th>متاح</th><th>الملحق</th><th>الوحدة</th><th>السعر</th><th>التأجير</th><th>الحصر</th><th></th></tr></thead><tbody>${Object.entries(A).map(([k,v])=>`<tr><td>${pr123Chk(['addons',k,'on'])}</td><td>${pr123Txt(['addons',k,'l'])}</td><td><select class="form-select form-select-sm" data-p="${pr123P(['addons',k,'unit'])}"><option value="once" ${v.unit==='once'?'selected':''}>لكل وحدة</option><option value="month" ${v.unit==='month'?'selected':''}>شهري</option></select></td><td>${pr123Num(['addons',k,'price'])}</td><td>${pr123Chk(['addons',k,'rent'])}</td><td>${pr123Chk(['addons',k,'service'])}</td><td><button class="btn btn-sm btn-link text-danger" data-del="${pr123P(['addons',k])}">✕</button></td></tr>`).join('')}</tbody></table></div><button class="btn btn-sm btn-outline-primary" data-add140>إضافة ملحق</button>`;}
  if(t==='rent'){const R=c.rent;return `<div class="pr-hint mb-2">التأجير = فريق العميل يعمل على المنصة. السعر اشتراك شهري: رسوم أساسية + سعر الأصل حسب شريحة عدد الأصول + المستخدمون الإضافيون + الوحدات، ثم خصم المدة وخصم الدفع السنوي، والزيادة السنوية بعد السنة الأولى. كل الأسعار هنا تظهر للزائر في «احسب السعر» (NV130).</div>
   <div class="row g-2 mb-3"><div class="col-sm-3"><label class="form-label small mb-0">الرسوم الأساسية / شهر</label>${pr123Num(['rent','base_month'])}</div>
    <div class="col-sm-3"><label class="form-label small mb-0">مستخدمون مشمولون</label>${pr123Num(['rent','users_incl'],1)}</div>
    <div class="col-sm-3"><label class="form-label small mb-0">المستخدم الإضافي / شهر</label>${pr123Num(['rent','user_month'])}</div>
    <div class="col-sm-3"><label class="form-label small mb-0">خصم الدفع السنوي ٪</label>${pr123Num(['rent','yearly'],'any','max="100"')}</div>
    <div class="col-sm-3"><label class="form-label small mb-0">الزيادة السنوية بعد السنة الأولى ٪</label>${pr123Num(['rent','rise'],'any','max="100"')}</div></div>
   <h6 class="fw-bold">شرائح سعر الأصل (شهرياً)</h6><div class="pr-hint mb-1">يُطبَّق سعر الشريحة التي يقع فيها عدد الأصول على كل الأصول. آخر شريحة مفتوحة (بلا حد).</div>
   <div class="table-responsive"><table class="table table-sm pr-t mb-1"><thead><tr><th>حتى عدد الأصول</th><th>سعر الأصل / شهر</th><th></th></tr></thead><tbody>
   ${R.tiers.map((x,i)=>`<tr data-tier="${i}"><td>${i===R.tiers.length-1?'<span class="badge text-bg-secondary">بلا حد</span>':pr123Num(['rent','tiers',i,'upto'],1)}</td><td>${pr123Num(['rent','tiers',i,'price'])}</td><td>${R.tiers.length>1&&i<R.tiers.length-1?`<button class="btn btn-sm btn-link text-danger" data-del="${pr123P(['rent','tiers',i])}">✕</button>`:''}</td></tr>`).join('')}</tbody></table></div>
   <button class="btn btn-sm btn-outline-primary mb-3" data-addtier>➕ شريحة</button>
   <h6 class="fw-bold">خصم المدة</h6><div class="table-responsive"><table class="table table-sm pr-t mb-1"><thead><tr><th>من عدد أشهر</th><th>الخصم ٪</th><th></th></tr></thead><tbody>
   ${(R.terms||[]).map((x,i)=>`<tr><td>${pr123Num(['rent','terms',i,'min'],1)}</td><td>${pr123Num(['rent','terms',i,'pct'],'any','max="100"')}</td><td><button class="btn btn-sm btn-link text-danger" data-del="${pr123P(['rent','terms',i])}">✕</button></td></tr>`).join('')}</tbody></table></div>
   <button class="btn btn-sm btn-outline-primary mb-3" data-addarr="${pr123P(['rent','terms'])}" data-tpl='{"min":36,"pct":0}'>➕ خصم مدة</button>
   <h6 class="fw-bold">الوحدات الإضافية</h6><div class="table-responsive"><table class="table table-sm pr-t mb-1"><thead><tr><th>متاحة</th><th>الوحدة</th><th>التسعير</th><th>السعر / شهر</th><th>المجموعة والوصف</th><th></th></tr></thead><tbody>
   ${Object.keys(R.modules||{}).map(k=>`<tr data-mod="${esc(k)}"><td>${pr123Chk(['rent','modules',k,'on'])}</td><td>${pr123Txt(['rent','modules',k,'l'])}<div class="pr-hint" dir="ltr">${esc(k)}</div></td>
    <td><select class="form-select form-select-sm" data-p="${pr123P(['rent','modules',k,'per'])}" data-per130="${esc(k)}"><option value="org" ${(R.modules[k].per||'org')!=='user'?'selected':''}>ثابت للجهة</option><option value="user" ${R.modules[k].per==='user'?'selected':''}>لكل مستخدم</option></select></td>
    <td>${pr123Num(['rent','modules',k,'month'])}</td><td>${pr123Txt(['rent','modules',k,'g'])}<input type="text" class="form-control form-control-sm mt-1" maxlength="200" placeholder="وصف يظهر عند ⓘ" data-p="${pr123P(['rent','modules',k,'d'])}" value="${esc(String(R.modules[k].d||''))}"></td><td><button class="btn btn-sm btn-link text-danger" data-del="${pr123P(['rent','modules',k])}">✕</button></td></tr>`).join('')}</tbody></table></div>
   ${Object.keys(MOD75).filter(k=>!(R.modules||{})[k]).map(k=>`<button class="btn btn-sm btn-outline-primary me-1 mb-1" data-addmod="${esc(k)}">➕ ${esc(MOD75[k])}</button>`).join('')}
   <div class="pr-hint mb-3">«لكل مستخدم» = السعر لكل شخص يستخدم الوحدة شهرياً (يختار العميل العدد). «ثابت للجهة» = سعر شهري واحد. المجموعة تجمع الإضافات في مربعات على صفحة الحاسبة.</div>
   <h6 class="fw-bold">الخدمات لمرة واحدة</h6><div class="row g-2 mb-3">
    <div class="col-sm-4"><label class="form-label small mb-0">التجهيز = × السعر الشهري</label>${pr123Num(['rent','svc','setup_mult'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">الحد الأدنى للتجهيز</label>${pr123Num(['rent','svc','setup_min'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">جلسة تدريب إضافية</label>${pr123Num(['rent','svc','training'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">يوم تخصيص وربط</label>${pr123Num(['rent','svc','custom'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">الحصر واللصق ننفذها لكم / أصل</label>${pr123Num(['rent','svc','tagging'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">نسخة بشعار العميل (مرة واحدة)</label>${pr123Num(['rent','svc','whitelabel'])}</div></div>
   <h6 class="fw-bold">الاستضافة</h6><div class="row g-2 mb-3">
    <div class="col-sm-4"><label class="form-label small mb-0">على خوادم العميل = × السعر السحابي</label>${pr123Num(['rent','host','onprem_mult'],'any','min="1"')}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">الحد الأدنى السنوي على خوادم العميل</label>${pr123Num(['rent','host','onprem_min_year'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">باقة المؤسسات فوق عدد أصول</label>${pr123Num(['rent','host','enterprise_assets'],1)}</div></div>`}
  if(t==='service'){const S=c.service;return `<div class="pr-hint mb-2">الخدمة الكاملة: السعر بالأصل حسب نوع المشروع ومستويات التصنيف. عدد المباني للتخطيط فقط؛ رسوم التجهيز والزيارة اختيارية مستقلة.</div>
   <div class="row g-2 mb-3"><div class="col-sm-4"><label class="form-label small mb-0">سعر الأصل</label>${pr123Num(['service','asset'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">تجهيز المشروع (مرة واحدة)</label>${pr123Num(['service','project_setup'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">زيارة الموقع الجغرافي</label>${pr123Num(['service','site_visit'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">انتقال إضافي لموقع بعيد</label>${pr123Num(['service','remote_visit'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">مشاهدة بعد التسليم / شهر</label>${pr123Num(['service','view_month'])}</div></div>
   <h6 class="fw-bold">خيارات التقارير</h6><div class="table-responsive"><table class="table table-sm pr-t mb-1"><thead><tr><th>الخيار</th><th>السعر</th><th></th></tr></thead><tbody>
   ${Object.keys(S.reports||{}).map(k=>`<tr data-rep="${esc(k)}"><td>${pr123Txt(['service','reports',k,'l'])}<div class="pr-hint" dir="ltr">${esc(k)}</div></td><td>${pr123Num(['service','reports',k,'amount'])}</td><td><button class="btn btn-sm btn-link text-danger" data-del="${pr123P(['service','reports',k])}">✕</button></td></tr>`).join('')}</tbody></table></div>
   <button class="btn btn-sm btn-outline-primary mb-3" data-addrep>➕ خيار تقارير</button>
   <h6 class="fw-bold">خصم الكمية</h6><div class="table-responsive"><table class="table table-sm pr-t mb-1"><thead><tr><th>من عدد أصول</th><th>الخصم ٪</th><th></th></tr></thead><tbody>
   ${(S.asset_vol||[]).map((x,i)=>`<tr><td>${pr123Num(['service','asset_vol',i,'min'],1)}</td><td>${pr123Num(['service','asset_vol',i,'pct'],'any','max="100"')}</td><td><button class="btn btn-sm btn-link text-danger" data-del="${pr123P(['service','asset_vol',i])}">✕</button></td></tr>`).join('')}</tbody></table></div>
   <button class="btn btn-sm btn-outline-primary" data-addarr="${pr123P(['service','asset_vol'])}" data-tpl='{"min":500,"pct":0}'>➕ خصم كمية</button>`}
  if(t==='common')return `<h6 class="fw-bold">أنواع المشاريع</h6><div class="pr-hint mb-1">المُعامل يضرب سعر الأصل (في الطريقتين) ولا يطبق على رسوم المواقع. النوع المتوقف لا يُسعَّر.</div>
   <div class="table-responsive"><table class="table table-sm pr-t mb-3"><thead><tr><th>متاح</th><th>النوع</th><th>المُعامل</th></tr></thead><tbody>
   ${Object.keys(PR123K).map(k=>`<tr data-kind="${k}"><td>${pr123Chk(['kinds',k,'on'])}</td><td>${PR123K[k]}</td><td>${pr123Num(['kinds',k,'mult'],'0.01')}</td></tr>`).join('')}</tbody></table></div>
   <h6 class="fw-bold">مستويات التصنيف</h6><div class="pr-hint mb-1">يختار العميل عدد المستويات في طلبه، والمُعامل يضرب سعر الأصل.</div>
   <div class="row g-2 mb-3">${[1,2,3,4,5,6].map(n=>`<div class="col-4 col-md-2"><label class="form-label small mb-0">${n} ${n===1?'مستوى':'مستويات'}</label>${pr123Num(['levels',String(n)],'0.01')}</div>`).join('')}</div>
   <div class="row g-2"><div class="col-sm-4"><label class="form-label small mb-0">سعر الملصق المطبوع</label>${pr123Num(['label'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">الحد الأدنى للطلب (قبل الضريبة)</label>${pr123Num(['min_total'])}</div>
    <div class="col-sm-4"><label class="form-label small mb-0">ضريبة القيمة المضافة ٪</label>${pr123Num(['vat'],'any','max="100"')}</div></div>`;
  const V=PR123.saved.vers||[];return V.length?`<div class="table-responsive"><table class="table table-sm align-middle"><thead><tr><th>الإصدار</th><th>التاريخ</th><th>بواسطة</th><th>ملاحظة</th><th></th></tr></thead><tbody>
   ${V.map(v=>`<tr data-prv="${v.ver}"><td>v${v.ver}${v.ver===PR123.saved.ver?' <span class="badge text-bg-success">الحالي</span>':''}</td><td class="small">${new Date(v.at).toLocaleString('ar-SA-u-ca-gregory')}</td><td class="small">${esc(v.by_name||'—')}</td><td class="small">${esc(v.note||'')}</td><td><button class="btn btn-sm btn-outline-primary" data-pv="${v.ver}">تحميل للتعديل</button></td></tr>`).join('')}</tbody></table></div>`
   :emptyBox('bi-clock-history','لا توجد إصدارات بعد','أول حفظ للجدول يصنع الإصدار 1.')}
function pr123TryHtml(){const c=PR123.cfg,T=PR123.t,rent=T.mode==='rent';
  return `<div class="card shadow-sm border-0 pr-try"><div class="card-header bg-white"><b><i class="bi bi-calculator me-1"></i>جرّب سعراً</b> <span class="pr-hint">بالجدول المعروض${PR123.dirty?' (غير المحفوظ)':''}</span></div><div class="card-body">
   <div class="btn-group w-100 mb-2" role="group">${[['rent','🏢 تأجير المنصة'],['service','🛠️ خدمة كاملة']].map(([v,l])=>`<input type="radio" class="btn-check" name="t_mode" id="t_m_${v}" value="${v}" ${T.mode===v?'checked':''}><label class="btn btn-outline-primary btn-sm" for="t_m_${v}">${l}</label>`).join('')}</div>
   <div class="row g-2 mb-2"><div class="col-6"><label class="form-label small mb-0">نوع المشروع</label><select class="form-select form-select-sm" id="t_kind">${Object.keys(PR123K).map(k=>`<option value="${k}" ${T.kind===k?'selected':''}>${PR123K[k]}${c.kinds[k]&&c.kinds[k].on===false?' (متوقف)':''}</option>`).join('')}</select></div>
    <div class="col-6"><label class="form-label small mb-0">مستويات التصنيف</label><select class="form-select form-select-sm" id="t_lv">${[1,2,3,4,5,6].map(n=>`<option ${T.levels===n?'selected':''}>${n}</option>`).join('')}</select></div>
    <div class="col-6"><label class="form-label small mb-0">عدد الأصول</label><input type="number" min="0" class="form-control form-control-sm" id="t_assets" value="${T.assets}"></div>
    <div class="col-6"><label class="form-label small mb-0">ملصقات مطبوعة</label><input type="number" min="0" class="form-control form-control-sm" id="t_labels" value="${T.labels}"></div></div>
   ${rent?`<div class="row g-2 mb-2"><div class="col-4"><label class="form-label small mb-0">المستخدمون</label><input type="number" min="0" class="form-control form-control-sm" id="t_users" value="${T.users}"></div>
     <div class="col-4"><label class="form-label small mb-0">الأشهر</label><input type="number" min="1" max="60" class="form-control form-control-sm" id="t_months" value="${T.months}"></div>
     <div class="col-4"><label class="form-label small mb-0">الدفع</label><select class="form-select form-select-sm" id="t_bill"><option value="month" ${T.billing==='month'?'selected':''}>شهري</option><option value="year" ${T.billing==='year'?'selected':''}>سنوي مقدماً</option></select></div></div>
     <div class="mb-2">${Object.keys(c.rent.modules||{}).filter(k=>c.rent.modules[k].on!==false).map(k=>`<label class="form-check form-check-inline small"><input class="form-check-input" type="checkbox" data-tm="${esc(k)}" ${T.modules.includes(k)?'checked':''}> ${esc(c.rent.modules[k].l)}</label>`).join('')}</div>`
   :`<div class="row g-2 mb-2"><div class="col-4"><label class="form-label small mb-0">عدد المباني (بدون رسوم)</label><input type="number" min="0" class="form-control form-control-sm" id="t_bcount" value="${T.building_count||0}"></div>
     <div class="col-4"><label class="form-label small mb-0">المواقع الجغرافية</label><input type="number" min="0" class="form-control form-control-sm" id="t_sites" value="${T.site_count??1}"></div>
     <div class="col-4"><label class="form-label small mb-0">المواقع البعيدة</label><input type="number" min="0" class="form-control form-control-sm" id="t_remote" value="${T.remote_sites||0}"></div>
     <div class="col-4"><label class="form-label small mb-0">التقارير</label><select class="form-select form-select-sm" id="t_rep"><option value="">بدون</option>${Object.keys(c.service.reports||{}).map(k=>`<option value="${esc(k)}" ${T.reports===k?'selected':''}>${esc(c.service.reports[k].l)}</option>`).join('')}</select></div>
     <div class="col-4"><label class="form-label small mb-0">مشاهدة (أشهر)</label><input type="number" min="0" class="form-control form-control-sm" id="t_view" value="${T.view_months}"></div></div>`}
   <div id="pr123Res" class="mt-2">${skel(160)}</div></div></div>`}
function pr123ResHtml(r){if(!r)return '';const cur=r.currency==='SAR'?'ر.س':r.currency;
  return `<table class="table table-sm pr-res mb-1" data-kpi="pr123res" data-val="${r.total}"><tbody>${r.lines.map(l=>`<tr data-k="${esc(l.k)}"><td>${esc(l.l)}<div class="pr-hint">${pr123Money(l.q)} × ${pr123Money(l.unit)}</div></td><td class="text-end text-nowrap">${pr123Money(l.amount)}</td></tr>`).join('')}
   <tr><td class="fw-bold">المجموع</td><td class="text-end fw-bold">${pr123Money(r.sub)}</td></tr>
   ${r.discounts.map(d=>`<tr class="dis" data-d="${esc(d.k)}"><td>${esc(d.l)} (${pr123Money(d.pct)}٪)</td><td class="text-end">− ${pr123Money(d.amount)}</td></tr>`).join('')}
   ${r.min_applied?`<tr data-min><td colspan="2" class="text-warning small">رُفع إلى الحد الأدنى للطلب: ${pr123Money(r.min_total)}</td></tr>`:''}
   <tr><td>قبل الضريبة</td><td class="text-end">${pr123Money(r.after)}</td></tr>
   <tr><td>ضريبة القيمة المضافة ${pr123Money(r.vat_pct)}٪</td><td class="text-end">${pr123Money(r.vat)}</td></tr>
   <tr class="tot"><td>الإجمالي (${cur})</td><td class="text-end" id="pr123Tot">${pr123Money(r.total)}</td></tr>
   ${r.per_month!=null?`<tr><td class="small text-muted">ما يعادل شهرياً</td><td class="text-end small text-muted">${pr123Money(r.per_month)}</td></tr>`:''}</tbody></table>
   ${(r.warnings||[]).map(w=>`<div class="small text-warning">⚠️ ${esc(w)}</div>`).join('')}`}
function pr123Draw(){const box=$('#pr123');if(!box)return;const S=PR123.saved;
  box.innerHTML=`<div class="d-flex flex-wrap align-items-center gap-2 mb-3" data-kpi="pr123" data-val="${S.ver},${PR123.dirty?1:0}">
    <span class="badge text-bg-primary fs-6">${S.ver?'الإصدار '+S.ver:'لم يُحفظ بعد — قيم مثال'}</span>
    <span class="small text-muted">${S.at?new Date(S.at).toLocaleString('ar-SA-u-ca-gregory')+(S.by_name?' · '+esc(S.by_name):''):'القيم الحالية أمثلة: غيّرها ثم احفظ'}</span>
    <span class="pr-dirty" id="pr123D" ${PR123.dirty?'':'hidden'}>● تعديلات غير محفوظة</span>
    <span class="ms-auto"></span>
    <button class="btn btn-sm btn-outline-secondary" id="pr123Def" title="تحميل قيم المثال">↺ قيم المثال</button>
    <button class="btn btn-sm btn-outline-secondary" id="pr123Reset" ${PR123.dirty?'':'disabled'}>تراجع عن التعديلات</button>
    <button class="btn btn-sm btn-primary" id="pr123Save" ${PR123.dirty||!S.ver?'':'disabled'}><i class="bi bi-check2 me-1"></i>حفظ كإصدار جديد</button></div>
   <div class="alert alert-danger py-2 small" id="pr123Msg" hidden></div>
   <div class="row g-3"><div class="col-xl-7"><div class="card shadow-sm border-0"><div class="card-header bg-white"><ul class="nav nav-tabs card-header-tabs">
    ${[['rent','🏢 تأجير المنصة'],['service','🛠️ الخدمة الكاملة'],['addons','الملحقات وخدمات ما بعد البيع'],['common','⚙️ عام'],['vers','🕘 الإصدارات']].map(([k,l])=>`<li class="nav-item"><a class="nav-link${PR123.tab===k?' active':''}" href="javascript:void 0" data-pr123t="${k}">${l}</a></li>`).join('')}</ul></div>
    <div class="card-body" id="pr123Tab">${pr123Tab()}</div></div></div>
   <div class="col-xl-5">${pr123TryHtml()}</div></div>`;
  pr123Bind()}
function pr123Mark(){PR123.dirty=true;const d=$('#pr123D');if(d)d.hidden=false;const s=$('#pr123Save');if(s)s.disabled=false;const r=$('#pr123Reset');if(r)r.disabled=false;
  const k=$('[data-kpi=pr123]');if(k)k.dataset.val=PR123.saved.ver+',1'}
function pr123Bind(){const box=$('#pr123');
  box.querySelectorAll('[data-pr123t]').forEach(a=>a.onclick=()=>{PR123.tab=a.dataset.pr123t;pr123Draw();pr123Try()});
  const tab=box.querySelector('#pr123Tab');
  tab.addEventListener('input',e=>{const t=e.target;if(!t.dataset.p)return;const path=JSON.parse(t.dataset.p);
    pr123Set(path,t.type==='checkbox'?t.checked:t.type==='number'?(t.value===''?0:+t.value):t.value);pr123Mark();pr123Try()});
  tab.addEventListener('change',e=>{if(e.target.type==='checkbox'&&e.target.dataset.p){pr123Set(JSON.parse(e.target.dataset.p),e.target.checked);pr123Mark();pr123Try()}});
  const redraw=()=>{pr123Mark();pr123Draw();pr123Try()};
  tab.querySelectorAll('[data-del]').forEach(b=>b.onclick=()=>{const p=JSON.parse(b.dataset.del),k=p.pop(),o=pr123Get(p);Array.isArray(o)?o.splice(k,1):delete o[k];redraw()});
  tab.querySelectorAll('[data-addarr]').forEach(b=>b.onclick=()=>{const p=JSON.parse(b.dataset.addarr);if(!pr123Get(p))pr123Set(p,[]);pr123Get(p).push(JSON.parse(b.dataset.tpl));redraw()});
  const add=tab.querySelector('[data-add140]');if(add)add.onclick=()=>{const l=(prompt('اسم الملحق الجديد')||'').trim();if(!l)return;const A=PR123.cfg.addons=PR123.cfg.addons||{};if(Object.keys(A).length>=40)return toast('الحد الأقصى 40 ملحقاً');let k='addon_'+Date.now().toString(36);A[k]={l:l.slice(0,80),price:0,on:false,rent:true,service:true,unit:'once'};redraw()};
  const at=tab.querySelector('[data-addtier]');if(at)at.onclick=()=>{const T=PR123.cfg.rent.tiers,prev=T.length>1?+T[T.length-2].upto||0:0;T.splice(T.length-1,0,{upto:prev?prev*2:1000,price:T[T.length-1].price});redraw()};
  tab.querySelectorAll('[data-addmod]').forEach(b=>b.onclick=()=>{const k=b.dataset.addmod;PR123.cfg.rent.modules=PR123.cfg.rent.modules||{};PR123.cfg.rent.modules[k]={l:MOD75[k],month:0,on:true};redraw()});
  const as=tab.querySelector('[data-addsize]');if(as)as.onclick=()=>{const n=(prompt('اسم الحجم (مثل: كبير جداً)')||'').trim();if(!n)return;if(n.length>30||PR123.cfg.service.bld[n]!=null){toast('اسم غير صالح أو مكرر');return}PR123.cfg.service.bld[n]=0;PR123.t.buildings[n]=0;redraw()};
  const ar=tab.querySelector('[data-addrep]');if(ar)ar.onclick=()=>{const l=(prompt('اسم خيار التقارير')||'').trim();if(!l)return;PR123.cfg.service.reports=PR123.cfg.service.reports||{};let k='r'+(Object.keys(PR123.cfg.service.reports).length+1);while(PR123.cfg.service.reports[k])k+='x';PR123.cfg.service.reports[k]={l:l.slice(0,80),amount:0};redraw()};
  tab.querySelectorAll('[data-pv]').forEach(b=>b.onclick=async()=>{try{PR123.cfg=await pr123Rpc('nv_price_version',{p_ver:+b.dataset.pv});PR123.dirty=true;PR123.tab='rent';pr123Draw();pr123Try();toast('حُمِّل الإصدار '+b.dataset.pv+' — راجعه ثم احفظ')}catch(e){toast(pr123Err(e),5000)}});
  box.querySelector('#pr123Def').onclick=()=>{if(!confirm('تحميل قيم المثال مكان الجدول المعروض؟ لا يُحفظ شيء حتى تضغط «حفظ».'))return;PR123.cfg=pr123Clone(PR123.saved.default);redraw()};
  box.querySelector('#pr123Reset').onclick=()=>{PR123.cfg=pr123Clone(PR123.saved.cfg);PR123.dirty=false;pr123Draw();pr123Try()};
  box.querySelector('#pr123Save').onclick=async()=>{const b=$('#pr123Save'),m=$('#pr123Msg');m.hidden=true;const note=prompt('ملاحظة لهذا الإصدار (اختياري)','');if(note===null)return;b.disabled=true;
    try{const r=await pr123Rpc('nv_price_set',{p_cfg:PR123.cfg,p_base:PR123.saved.ver,p_note:note});PR123.dirty=false;toast('✓ حُفظ الإصدار '+r.ver);vPricing123()}
    catch(e){m.textContent=pr123Err(e);m.hidden=false;b.disabled=false}};
  const T=PR123.t,tb=box.querySelector('.pr-try');
  tb.querySelectorAll('[name=t_mode]').forEach(r=>r.onchange=()=>{T.mode=r.value;pr123Draw();pr123Try()});
  tb.addEventListener('input',e=>{const t=e.target,v=t.value;
    if(t.id==='t_kind')T.kind=v;else if(t.id==='t_lv')T.levels=+v;else if(t.id==='t_assets')T.assets=+v||0;else if(t.id==='t_labels')T.labels=+v||0;else if(t.id==='t_users')T.users=+v||0;
    else if(t.id==='t_months')T.months=+v||1;else if(t.id==='t_bill')T.billing=v;else if(t.id==='t_bcount')T.building_count=+v||0;else if(t.id==='t_sites')T.site_count=+v||0;else if(t.id==='t_remote')T.remote_sites=+v||0;else if(t.id==='t_rep')T.reports=v;else if(t.id==='t_view')T.view_months=+v||0;
    else if(t.dataset.tb)T.buildings[t.dataset.tb]=+v||0;else if(t.dataset.tm){T.modules=T.modules.filter(k=>k!==t.dataset.tm);if(t.checked)T.modules.push(t.dataset.tm)}else return;pr123Try()});}
function pr123Input(){const T=PR123.t;const i={mode:T.mode,kind:T.kind,levels:T.levels,assets:T.assets,labels:T.labels};
  if(T.mode==='rent')Object.assign(i,{users:T.users,modules:T.modules,months:T.months,billing:T.billing});
  else Object.assign(i,{building_count:T.building_count||0,site_count:T.site_count??1,remote_sites:T.remote_sites||0,reports:T.reports,view_months:T.view_months})
  return i}
function pr123Try(){clearTimeout(PR123.timer);PR123.timer=setTimeout(async()=>{const my=++PR123.seq,box=$('#pr123Res');if(!box)return;
  try{const r=await pr123Rpc('nv_price_try',{p_input:pr123Input(),p_cfg:PR123.cfg});if(my!==PR123.seq||!$('#pr123Res'))return;$('#pr123Res').innerHTML=pr123ResHtml(r)}
  catch(e){if(my===PR123.seq&&$('#pr123Res'))$('#pr123Res').innerHTML=`<div class="alert alert-warning small mb-0" data-pr123err>${esc(pr123Err(e))}</div>`}},350)}
window.pr123Input=pr123Input;
</script>
