<style id="nv-nv125">
.lp58 .pc125{display:grid;grid-template-columns:minmax(0,1fr) 360px;gap:24px;align-items:start}
.lp58 .pc125 .stp{background:#fff;border:1px solid var(--line);border-radius:18px;padding:18px 20px;margin-bottom:16px}
.lp58 .pc125 .stp h3{margin:0 0 4px;font-size:17px;color:var(--n1);font-weight:800}.lp58 .pc125 .stp h3 i{font-style:normal;display:inline-grid;place-items:center;width:26px;height:26px;border-radius:50%;background:var(--pri);color:#fff;font-size:13px;margin-inline-end:8px}
.lp58 .pc125 .stp>p{margin:0 0 12px;color:var(--mut);font-size:14px}
.lp58 .pc125 .ch{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:10px}
.lp58 .pc125 .ch button{text-align:start;border:2px solid var(--line);background:#f8fafc;border-radius:14px;padding:12px 14px;cursor:pointer;color:var(--ink)}
.lp58 .pc125 .ch button b{display:block;font-size:15px;color:var(--n1)}.lp58 .pc125 .ch button small{color:var(--mut);font-size:13px;line-height:1.6;display:block;margin-top:2px}
.lp58 .pc125 .ch button.on{border-color:var(--pri);background:#eef4ff;box-shadow:0 0 0 4px rgba(37,99,235,.12)}
.lp58 .pc125 .nums{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px}
.lp58 .pc125 .nums label{font-size:13px}
.lp58 .pc125 input[type=number],.lp58 .pc125 select{width:100%;border:1.5px solid #d6dee9;border-radius:11px;padding:9px 11px;background:#f8fafc;color:var(--ink)}
.lp58 .pc125 .mods{display:flex;flex-wrap:wrap;gap:8px}.lp58 .pc125 .mods label{display:flex;align-items:center;gap:6px;border:1px solid var(--line);border-radius:99px;padding:6px 12px;font-weight:600;cursor:pointer;margin:0}
.lp58 .pc125 .mods input{width:auto}
.lp58 .pc125 .box{position:sticky;top:84px;background:#0f172a;color:#e2e8f0;border-radius:18px;padding:18px 18px 14px;box-shadow:0 24px 60px rgba(2,6,23,.28)}
.lp58 .pc125 .box h3{color:#fff;margin:0 0 10px;font-size:16px}
.lp58 .pc125 .box table{width:100%;font-size:13.5px;border-collapse:collapse}.lp58 .pc125 .box td{padding:4px 0;vertical-align:top}.lp58 .pc125 .box td:last-child{text-align:left;white-space:nowrap;padding-inline-start:8px}
.lp58 .pc125 .box tr.d td{color:#86efac}.lp58 .pc125 .box tr.t td{border-top:1px solid rgba(255,255,255,.2);padding-top:8px;font-size:18px;font-weight:800;color:#fff}
.lp58 .pc125 .box .pm{color:#93c5fd;font-size:13px;margin-top:4px}.lp58 .pc125 .box .nt{color:#94a3b8;font-size:12px;margin-top:10px;line-height:1.7}
.lp58 .pc125 .box .wr{color:#fcd34d;font-size:12.5px}.lp58 .pc125 .box .er{color:#fca5a5;font-weight:700}
.lp58 .pc125 .rq{background:#fff;border:2px solid var(--pri);border-radius:18px;padding:18px 20px}
.lp58 .pc125 .codes{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin:12px 0}.lp58 .pc125 .codes div{background:#eef4ff;border-radius:12px;padding:10px 12px}
.lp58 .pc125 .codes small{display:block;color:var(--mut);font-size:12px}.lp58 .pc125 .codes b{font-size:20px;color:var(--n1);direction:ltr;unicode-bidi:isolate}
.lp58 .pc125 .lnk{display:flex;gap:8px;align-items:center;background:#f8fafc;border:1px dashed #cbd5e1;border-radius:10px;padding:8px 10px;direction:ltr;font-size:12.5px;word-break:break-all}
.lp58 .mbar125{display:none}
.lp58 .rq125v{background:#fff;border:1px solid var(--line);border-radius:18px;padding:20px;max-width:760px;margin:0 auto}
/* ten tabs since NV125: keep the top bar inside the page on laptops */
@media(min-width:901px) and (max-width:1500px){.lp58 .bar .w{gap:10px}.lp58 .nav a{padding:8px 7px;font-size:13.5px}.lp58 .nav a[data-lp58=home]{display:none}.lp58 .nav{min-width:0;overflow-x:auto;scrollbar-width:none}.lp58 .nav::-webkit-scrollbar{display:none}.lp58 .bar .btn{flex-shrink:0}}
@media(max-width:900px){.lp58 .mbar125{display:flex;position:fixed;inset:auto 0 0 0;z-index:40;align-items:center;justify-content:space-between;gap:10px;background:#0f172a;color:#fff;padding:10px 16px calc(10px + env(safe-area-inset-bottom));box-shadow:0 -8px 24px rgba(2,6,23,.25);border:0;font:inherit;width:100%;text-align:start;cursor:pointer}
 .lp58 .mbar125 b{font-size:18px}.lp58[data-page=price]{padding-bottom:70px}.lp58 .pc125{grid-template-columns:1fr}.lp58 .pc125 .box{position:static}.lp58 .pc125 .codes{grid-template-columns:1fr}}
</style>
<script id="nv-nv125">
/* NV125 — the public price calculator «احسب السعر» (#home/price) and price requests.
   The visitor chooses how he works (platform rental / full service), the project kind, the classification levels and his counts;
   every price on this page is the answer of nv_price_quote = nv_price_calc of the CURRENT price table (NV123) — nothing is
   computed here. «أرسل الطلب» → nv_request_new: request code RQ-YYYY-####, a private link #req/<token> and a FIXED owner code CL-####
   (the same code for the same e-mail, and the code his company keeps). solvix-mail kind «request» mails them; WhatsApp is a ready message.
   The platform team follows the requests in «طلبات الأسعار» (#admin/requests). Public calls use ct76Client; administrative calls use the authenticated Cloud client on the provider project. */
const PC125={pub:null,seq:0,timer:0,q:null,err:'',sent:null,
  i:{mode:'service',kind:'baseline',levels:4,assets:0,labels:0,users:5,months:12,billing:'year',modules:[],buildings:{},far:0,building_count:0,site_count:1,remote_sites:0,estimated:false,estimate_rooms:0,estimate_per_room:0,estimate_shared:0,reports:'',view_months:0}};
const PC125_MODE={service:['👷','الخدمة الكاملة','فرقنا تنفّذ الحصر في مبانيكم وتسلّمكم التقارير والسجل جاهزاً.'],rent:['🖥️','تأجير المنصة','فريقكم يعمل على المنصة باشتراك شهري، ونحن ندعمكم.']};
const PC125_KIND={baseline:'بناء سجل أصول جديد من الصفر بالصور والملصقات.',validation:'قياس دقة سجل أصول قائم دون تعديله.',reconciliation:'مقارنة الميدان بالسجل وتحديثه بتعديلات معتمدة.'};
const pc125Money=n=>(Math.round((+n||0)*100)/100).toLocaleString('ar-SA-u-ca-gregory-nu-latn',{maximumFractionDigits:2});
async function pc125Rpc(fn,args){const c=await (typeof ct76Client==='function'?ct76Client():Cloud.sb());const {data,error}=await c.rpc(fn,args||{});if(error)throw new Error(error.message||String(error));return data}
/* Admin requests must use the signed-in provider-project client, not the anonymous public calculator client. */
async function rq125Rpc(fn,args){
  if(!Cloud.cfg()||Cloud.cfg().url!==SOLVIX_CFG.url)throw new Error('افتح طلبات الأسعار من حساب فريق المنصة على المشروع الرئيسي.');
  const c=await Cloud.sb();
  const {data,error}=await c.rpc(fn,args||{});
  if(error)throw new Error(error.message||String(error));
  return data
}
function pc125Err(m){m=String(m||'');
  if(/positive asset count required|buildings or assets required/.test(m))return 'أدخل عدد الأصول الفعلي أو التقديري أولاً.';if(/site count required/.test(m))return 'أدخل عدد المواقع الجغرافية.';if(/remote sites exceed/.test(m))return 'عدد المواقع البعيدة لا يتجاوز إجمالي المواقع.';if(/kind not offered/.test(m))return 'هذا النوع من المشاريع غير متاح حالياً.';
  if(/invalid size/.test(m))return 'حجم مبنى غير معروف.';if(/pricing not available|requests not available|Could not find|schema cache/.test(m))return 'الحاسبة غير متاحة الآن — تواصل معنا مباشرة.';
  if(/too many/.test(m))return 'استلمنا عدة طلبات منك اليوم — سنتواصل معك قريباً.';if(/busy/.test(m))return 'عدد الطلبات كبير الآن — أعد المحاولة بعد قليل.';
  if(/invalid email/.test(m))return 'اكتب بريداً إلكترونياً صحيحاً (يصلك عليه رمز المالك ورابط الطلب).';if(/invalid phone/.test(m))return 'اكتب رقم جوال سعودياً صحيحاً (05xxxxxxxx).';
  if(/name required/.test(m))return 'اكتب اسمك.';return m||'تعذّر الإرسال — أعد المحاولة.'}
/* the front-page tab, before «اطلب عرضاً» */
LP58_P.splice(Math.max(0,LP58_P.findIndex(([k])=>k==='request')),0,['price','احسب السعر']);
LP58_H.price=['احسب السعر','احسب سعر مشروعك الآن','اختر طريقة العمل ونوع المشروع وأدخل أعدادك، فيظهر السعر فوراً من جدول أسعارنا — ثم أرسل الطلب لتحصل على رقم طلبك ورمز المالك الثابت لجهتكم.'];
LP58_IC.price='🧮';LP58_T.price='سعر فوري لتأجير المنصة أو للخدمة الكاملة، ثم طلب برمز ثابت لجهتكم';
LP58_H.req=['طلبك','تفاصيل طلب السعر','هذا الرابط خاص بك: فيه رقم طلبك ورمز المالك والسعر التقديري.'];LP58_IC.req='📄';
{const _sec=sec58;sec58=function(k){if(k==='price')return `<div id="pc125">${pc125Shell()}</div>`;if(k==='req')return `<div id="rq125" class="rq125v">⏳ جارٍ فتح الطلب…</div>`;return _sec.apply(this,arguments)}}
{const _cta=cta58;cta58=function(){return /^#(home\/price|req\/)/.test(location.hash)?'':_cta.apply(this,arguments)}}
{const _home=home58;home58=function(){return _home.apply(this,arguments).replace('<a class="btn ghost" href="#home/tour">شاهد المنصة</a>','<a class="btn ghost" href="#home/price" data-pc125h>🧮 احسب السعر</a><a class="btn ghost" href="#home/tour">شاهد المنصة</a>')}}
{const _v=vHome58;vHome58=function(sub){const r=_v.apply(this,arguments);if(sub==='price'){const m=qp().get('mode');if(m==='rent'||m==='service'){PC125.i.mode=m}const h=qp().get('host');if(['cloud','onprem','enterprise'].includes(h))PC125.i.host=h;pc125Start();}if(sub==='req')rq125Load();return r}}
window.vReq125=function(tok){window.__rq125=String(tok||'');return vHome58('req')};

function pc125Shell(){return `<div class="pc125"><div><div id="pc125Steps"><div class="stp">⏳ جارٍ تحميل الحاسبة…</div></div><div id="pc125Req"></div></div>
  <aside class="box" id="pc125Box" aria-live="polite"><h3>💰 السعر التقديري</h3><div id="pc125Res">—</div>
   <div class="nt" id="pc125Nt">السعر من جدول أسعارنا الحالي وشامل ضريبة القيمة المضافة. العرض الرسمي يصلك بعد مراجعة بيانات مشروعك.</div></aside><button type="button" class="mbar125" id="pc125Bar" aria-label="عرض تفاصيل السعر"><span>💰 السعر التقديري</span><b data-pc125bar>—</b></button></div>`}
async function pc125Start(){const box=$('#pc125Steps');if(!box)return;
  try{if(!PC125.pub)PC125.pub=await pc125Rpc('nv_price_public');}catch(e){box.innerHTML=`<div class="stp"><b>${esc(pc125Err(e.message))}</b></div>`;return}
  const P=PC125.pub;if(!P||!P.ok){box.innerHTML=`<div class="stp"><b>الحاسبة غير متاحة الآن — تواصل معنا مباشرة.</b> <a href="#home/request">اطلب عرضاً</a></div>`;return}
  const I=PC125.i;if(!P.kinds[I.kind])I.kind=Object.keys(P.kinds)[0]||'baseline';
  if(!I.buildings)I.buildings={};
  pc125Draw();pc125Quote()}
function pc125Draw(){const P=PC125.pub,I=PC125.i,box=$('#pc125Steps');if(!box||!P)return;
  /* the phone price bar: <main> has a transform, so a fixed bar inside it would scroll with the page — keep it at the page root */
  {const mb=$('#pc125Bar'),root=$('.lp58');if(mb&&root&&mb.parentElement!==root)root.appendChild(mb)}const svc=I.mode==='service';
  const num=(k,l,v,o={})=>`<div><label for="pc_${k}">${l}</label><input type="number" id="pc_${k}" data-pc="${k}" min="${o.min??0}" ${o.max?`max="${o.max}"`:''} inputmode="numeric" value="${esc(String(v??''))}"></div>`;
  box.innerHTML=`<div class="stp"><h3><i>1</i>طريقة العمل</h3><p>من سينفّذ الحصر؟</p><div class="ch" role="radiogroup">${Object.entries(PC125_MODE).map(([k,[ic,t,d]])=>`<button type="button" role="radio" aria-checked="${I.mode===k}" class="${I.mode===k?'on':''}" data-pcmode="${k}"><b>${ic} ${t}</b><small>${d}</small></button>`).join('')}</div></div>
   <div class="stp"><h3><i>2</i>نوع المشروع</h3><p>يحدد طريقة العمل والمطلوب منكم والسعر.</p><div class="ch" role="radiogroup">${Object.entries(P.kinds).map(([k,v])=>`<button type="button" role="radio" aria-checked="${I.kind===k}" class="${I.kind===k?'on':''}" data-pckind="${k}"><b>${esc(v.l)}</b><small>${esc(PC125_KIND[k]||'')}</small></button>`).join('')}</div>
    <p style="margin:10px 0 0"><a href="#home/projects">ما الفرق بين الأنواع؟</a></p></div>
   <div class="stp"><h3><i>3</i>تصنيف الأصول</h3><p>عدد مستويات تصنيف الأصول في دليلكم (مثال: فئة ← نظام ← نوع ← أصل = 4 مستويات). كل مستوى يزيد التفصيل والسعر.</p>
    <div class="nums"><div><label for="pc_levels">عدد المستويات</label><select id="pc_levels" data-pc="levels">${[1,2,3,4,5,6].map(n=>`<option value="${n}" ${+I.levels===n?'selected':''}>${n}</option>`).join('')}</select></div>
     ${num('assets','عدد الأصول المتوقع',I.assets)}${num('labels','ملصقات QR مطبوعة (اختياري)',I.labels)}</div></div>
   ${svc?`<div class="stp"><h3><i>4</i>المباني</h3><p>عدد المباني حسب حجمها، والمباني في مدن بعيدة.</p>
     <div class="nums">${P.sizes.map(s=>`<div><label>مبانٍ ${esc(s)}</label><input type="number" min="0" inputmode="numeric" data-pcb="${esc(s)}" value="${+I.buildings[s]||0}"></div>`).join('')}${num('far','منها في مدن بعيدة',I.far)}</div>
     <div class="nums" style="margin-top:10px"><div><label for="pc_reports">التقارير</label><select id="pc_reports" data-pc="reports"><option value="">الأساسية مع السجل</option>${Object.entries(P.reports||{}).map(([k,v])=>`<option value="${esc(k)}" ${I.reports===k?'selected':''}>${esc(v.l)}</option>`).join('')}</select></div>
      ${num('view_months','أشهر الاطلاع على المنصة بعد التسليم',I.view_months,{max:60})}</div></div>`
   :`<div class="stp"><h3><i>4</i>الاشتراك</h3><p>${P.users_incl?`يشمل ${esc(String(P.users_incl))} مستخدمين؛ `:''}${P.yearly?`خصم ${esc(String(P.yearly))}٪ عند دفع السنة مقدماً؛ `:''}خصم إضافي للمدد الطويلة.</p>
     <div class="nums">${num('users','عدد المستخدمين',I.users)}${num('months','المدة بالأشهر',I.months,{min:1,max:60})}
      <div><label for="pc_billing">الدفع</label><select id="pc_billing" data-pc="billing"><option value="month" ${I.billing==='month'?'selected':''}>شهرياً</option><option value="year" ${I.billing==='year'?'selected':''}>سنوياً مقدماً</option></select></div></div>
     ${Object.keys(P.modules||{}).length?`<p style="margin:12px 0 6px;font-weight:700">وحدات إضافية</p><div class="mods">${Object.entries(P.modules).map(([k,v])=>`<label><input type="checkbox" data-pcm="${esc(k)}" ${I.modules.includes(k)?'checked':''}> ${esc(v.l)}</label>`).join('')}</div>`:''}</div>`}`;
  box.querySelectorAll('[data-pcmode]').forEach(b=>b.onclick=()=>{I.mode=b.dataset.pcmode;pc125Draw();pc125Quote()});
  box.querySelectorAll('[data-pckind]').forEach(b=>b.onclick=()=>{I.kind=b.dataset.pckind;pc125Draw();pc125Quote()});
  box.querySelectorAll('[data-pc]').forEach(x=>x.oninput=x.onchange=()=>{const k=x.dataset.pc;I[k]=x.tagName==='SELECT'&&!['levels'].includes(k)?x.value:(+x.value||0);pc125Quote()});
  box.querySelectorAll('[data-pcb]').forEach(x=>x.oninput=()=>{I.buildings[x.dataset.pcb]=Math.max(0,+x.value||0);pc125Quote()});
  box.querySelectorAll('[data-pcm]').forEach(x=>x.onchange=()=>{const k=x.dataset.pcm;I.modules=I.modules.filter(m=>m!==k);if(x.checked)I.modules.push(k);pc125Quote()});
  if(window.pc125After)pc125After(box);
  pc125ReqForm()}
function pc125Quote(){clearTimeout(PC125.timer);PC125.timer=setTimeout(async()=>{const s=++PC125.seq,res=$('#pc125Res');if(res)res.style.opacity='.55';
  try{if(PC125.i.mode==='service'&&!PC125.pub?.asset_pricing)throw Error('جاري تحديث تسعير الحصر؛ تواصل معنا لعرض السعر.');const q=await pc125Rpc('nv_price_quote',{i:window.pc125In?pc125In():PC125.i});if(s!==PC125.seq)return;PC125.q=q;PC125.err=''}catch(e){if(s!==PC125.seq)return;PC125.q=null;PC125.err=pc125Err(e.message)}
  pc125Res()},300)}
function pc125Res(){const res=$('#pc125Res');if(!res)return;res.style.opacity='';const q=PC125.q;
  const mb=$('[data-pc125bar]');if(mb)mb.textContent=q?pc125Money(q.total)+' '+(q.currency||'SAR'):'—';const bb=$('#pc125Bar');if(bb&&!bb.onclick)bb.onclick=()=>$('#pc125Box').scrollIntoView({behavior:'smooth',block:'start'});
  if(!q){res.innerHTML=`<div class="er" data-pc125err>${esc(PC125.err||'—')}</div>`;return}
  const cur=esc(q.currency||'SAR');
  res.innerHTML=`<table data-kpi="pc125" data-val="${q.total}"><tbody>${(q.lines||[]).map(l=>`<tr data-k="${esc(l.k)}"><td>${esc(l.l)}${l.q!=null&&l.unit!=null&&+l.q!==1?` <small style="color:#94a3b8">(${pc125Money(l.q)} × ${pc125Money(l.unit)})</small>`:''}</td><td>${pc125Money(l.amount)}</td></tr>`).join('')}
   ${(q.discounts||[]).map(d=>`<tr class="d" data-d="${esc(d.k)}"><td>${esc(d.l)} (${esc(String(d.pct))}٪)</td><td>− ${pc125Money(d.amount)}</td></tr>`).join('')}
   ${q.min_applied?`<tr><td>رُفع إلى الحد الأدنى للمشروع</td><td>${pc125Money(q.after)}</td></tr>`:''}
   <tr><td>ضريبة القيمة المضافة ${esc(String(q.vat_pct))}٪</td><td>${pc125Money(q.vat)}</td></tr>
   <tr class="t"><td>الإجمالي</td><td>${pc125Money(q.total)} ${cur}</td></tr></tbody></table>
   ${q.per_month?`<div class="pm">≈ ${pc125Money(q.per_month)} ${cur} شهرياً</div>`:''}
   ${(q.warnings||[]).map(w=>`<div class="wr">⚠️ ${esc(w)}</div>`).join('')}`}
/* the request */
function pc125ReqForm(){const box=$('#pc125Req');if(!box)return;if(typeof PC126!=='undefined'&&PC126.on)return rq126Side();if(PC125.sent)return pc125Done();if(box.querySelector('form'))return;
  const f=(id,l,o={})=>`<div class="fld"><label for="${id}">${l}${o.req?' <i>*</i>':''}</label><input id="${id}" type="${o.type||'text'}" ${o.req?'required':''} ${o.mode?`inputmode="${o.mode}"`:''} maxlength="${o.max||120}" autocomplete="${o.auto||'off'}" dir="${o.dir||'auto'}" placeholder="${esc(o.ph||'')}"></div>`;
  box.innerHTML=`<form class="rq" id="pc125Form" novalidate><h3 style="margin:0 0 4px;font-weight:800;color:var(--n1)">📨 أرسل الطلب واحصل على رمزك</h3>
   <p style="color:var(--mut);margin:0 0 12px;font-size:14px">يصلك على بريدك رقم الطلب ورمز المالك الثابت لجهتكم ورابط خاص لمتابعة الطلب واستكمال بياناته.</p>
   <div class="row">${f('rqName','الاسم',{req:1,auto:'name'})}${f('rqCompany','الجهة / الشركة',{max:160,auto:'organization'})}</div>
   <div class="row">${f('rqEmail','البريد الإلكتروني',{req:1,type:'email',auto:'email',dir:'ltr',max:160})}${f('rqPhone','رقم الجوال',{req:1,type:'tel',mode:'tel',auto:'tel',dir:'ltr',max:20,ph:'05xxxxxxxx'})}</div>
   ${f('rqCity','المدينة',{max:80})}
   <div class="hp" aria-hidden="true"><label for="rqWeb">Website</label><input id="rqWeb" tabindex="-1" autocomplete="off"></div>
   <button type="submit" class="btn pri" id="rqSend" style="width:100%">إرسال الطلب بهذا السعر</button>
   <div class="msg" id="rqMsg" role="status" aria-live="polite"></div><div class="note">نستخدم بياناتك لهذا الطلب فقط.</div></form>`;
  const msg=$('#rqMsg'),bad=t=>{msg.className='msg bad';msg.textContent=t};
  $('#pc125Form').onsubmit=async e=>{e.preventDefault();const v=id=>($('#'+id).value||'').trim();
    const p={name:v('rqName'),company:v('rqCompany'),email:v('rqEmail'),phone:v('rqPhone'),city:v('rqCity'),website:v('rqWeb'),input:window.pc125In?pc125In():PC125.i,source:'calc'};
    if(p.name.length<2){$('#rqName').focus();return bad(pc125Err('name required'))}
    if(!/^[^@\s]+@[^@\s]+\.[A-Za-z]{2,}$/.test(p.email)){$('#rqEmail').focus();return bad(pc125Err('invalid email'))}
    const d=p.phone.replace(/[٠-٩]/g,c=>'٠١٢٣٤٥٦٧٨٩'.indexOf(c)).replace(/[^0-9]/g,'');if(!/^(9665\d{8}|05\d{8}|5\d{8})$/.test(d)){$('#rqPhone').focus();return bad(pc125Err('invalid phone'))}
    if(!PC125.q){return bad(PC125.err||'أكمل بيانات المشروع أولاً.')}
    const b=$('#rqSend');b.disabled=true;b.textContent='جارٍ الإرسال…';msg.className='msg';msg.textContent='';
    try{const r=await pc125Rpc('nv_request_new',{p});if(!r||!r.code){PC125.sent={name:p.name,code:'',owner_code:''};return pc125Done()}
      PC125.sent={...r,name:p.name,phone:p.phone,email:p.email,company:p.company};
      try{const c=await (typeof ct76Client==='function'?ct76Client():Cloud.sb());c.functions.invoke('solvix-mail',{body:{kind:'request',id:r.id}}).catch(()=>{})}catch(e){}
      pc125Done()}
    catch(er){b.disabled=false;b.textContent='إرسال الطلب بهذا السعر';bad(pc125Err(er.message))}}}
const pc125Link=t=>location.href.split('#')[0]+'#req/'+t;
function pc125WaText(s){const q=s.quote||PC125.q||{};return ['مرحباً، أرسلت طلب سعر من موقع '+appName()+'.','رقم الطلب: '+s.code,'رمز المالك: '+s.owner_code,'الاسم: '+s.name,s.company&&'الجهة: '+s.company,
  'طريقة العمل: '+(PC125_MODE[PC125.i.mode]||[,''])[1],q.total!=null&&'السعر التقديري: '+pc125Money(q.total)+' '+(q.currency||'SAR')].filter(Boolean).join('\n')}
function pc125Done(){const s=PC125.sent,box=$('#pc125Req');if(!box||!s)return;
  if(!s.code){box.innerHTML=`<div class="rq"><b>✅ شكراً، وصلنا طلبك.</b></div>`;return}
  const w=typeof wa58==='function'?wa58(pc125WaText(s)):'',link=pc125Link(s.token);
  box.innerHTML=`<div class="rq" id="pc125Done" data-kpi="pc125done" data-val="${esc(s.code)},${esc(s.owner_code)}"><h3 style="margin:0;font-weight:800;color:var(--n1)">✅ شكراً ${esc(s.name)}، وصلنا طلبك</h3>
   <div class="codes"><div><small>رقم الطلب</small><b>${esc(s.code)}</b></div><div><small>رمز المالك — ثابت لجهتكم${s.owner_known?' (من طلب أو عقد سابق)':''}</small><b data-pc125own>${esc(s.owner_code)}</b></div></div>
   <p style="margin:0 0 6px;font-size:14px">أرسلنا الرمزين ورابط طلبك إلى <bdi dir="ltr">${esc(s.email||'')}</bdi>. الرابط خاص بك — احتفظ به:</p>
   <div class="lnk"><span style="flex:1" data-pc125link>${esc(link)}</span><button type="button" class="btn out" style="padding:6px 10px" data-pc125copy>نسخ</button></div>
   <div class="ctas" style="margin-top:12px;display:flex;flex-wrap:wrap;gap:8px"><a class="btn pri" href="#req/${esc(s.token)}">فتح طلبي</a>${w?`<a class="btn wa" href="${esc(w)}" target="_blank" rel="noopener" data-pc125wa>💬 أرسل الطلب عبر واتساب</a>`:''}</div></div>`;
  const cp=box.querySelector('[data-pc125copy]');cp&&(cp.onclick=()=>{navigator.clipboard&&navigator.clipboard.writeText(link).then(()=>{cp.textContent='✓ نُسخ'}).catch(()=>{})})}
/* the private link */
async function rq125Load(){const box=$('#rq125'),t=window.__rq125||'';if(!box)return;
  if(!/^[0-9a-f]{64}$/.test(t)){box.innerHTML='<b>الرابط غير صحيح.</b>';return}
  let r;try{r=await pc125Rpc('nv_request_view',{p_token:t})}catch(e){box.innerHTML=`<b>${/invalid link/.test(e.message)?'الرابط غير صحيح أو انتهى.':esc(pc125Err(e.message))}</b>`;return}
  const q=r.quote||{},I=r.input||{},ST={new:'جديد — قيد المراجعة',contacted:'تواصلنا معك',quoted:'أُرسل العرض الرسمي',won:'تم الاتفاق',lost:'مغلق',cancelled:'ملغى'};
  const kind=(PC125.pub&&PC125.pub.kinds&&PC125.pub.kinds[r.kind]&&PC125.pub.kinds[r.kind].l)||({baseline:'حصر',validation:'تدقيق',reconciliation:'مطابقة'})[r.kind]||r.kind;
  box.innerHTML=`<div data-kpi="rq125" data-val="${esc(r.code)},${esc(r.owner_code)},${esc(r.status)}"><div class="codes" style="display:grid;grid-template-columns:1fr 1fr;gap:10px">
    <div style="background:#eef4ff;border-radius:12px;padding:10px 12px"><small style="color:var(--mut)">رقم الطلب</small><br><b style="font-size:20px">${esc(r.code)}</b></div>
    <div style="background:#eef4ff;border-radius:12px;padding:10px 12px"><small style="color:var(--mut)">رمز المالك</small><br><b style="font-size:20px">${esc(r.owner_code)}</b></div></div>
   <table style="width:100%;margin-top:14px;font-size:14.5px"><tbody>
    <tr><td style="color:var(--mut)">الحالة</td><td><b>${esc(ST[r.status]||r.status)}</b></td></tr>
    <tr><td style="color:var(--mut)">الاسم / الجهة</td><td>${esc(r.name)}${r.company?' — '+esc(r.company):''}</td></tr>
    <tr><td style="color:var(--mut)">طريقة العمل</td><td>${esc((PC125_MODE[r.mode]||[,''])[1])}</td></tr><tr><td style="color:var(--mut)">نوع المشروع</td><td>${esc(kind)}</td></tr>
    <tr><td style="color:var(--mut)">مستويات التصنيف</td><td>${esc(String(I.levels||''))}</td></tr><tr><td style="color:var(--mut)">الأصول</td><td>${pc125Money(I.assets)}</td></tr>
    ${r.mode==='service'?`<tr><td style="color:var(--mut)">المباني</td><td>${esc(String(I.building_count??Object.values(I.buildings||{}).reduce((a,b)=>a+(+b||0),0)))+' مبنى / '+esc(String(I.site_count??'—'))+' موقع'}</td></tr>`:`<tr><td style="color:var(--mut)">المستخدمون / المدة</td><td>${esc(String(I.users||0))} / ${esc(String(I.months||''))} شهراً</td></tr>`}
    <tr><td style="color:var(--mut)">السعر التقديري</td><td><b>${pc125Money(q.total)} ${esc(q.currency||'SAR')}</b> شامل الضريبة</td></tr></tbody></table>
   <p style="color:var(--mut);font-size:13px;margin-top:12px">سنتواصل معك لاستكمال بيانات المشروع وإرسال العرض الرسمي. احتفظ برمز المالك: يعرّف جهتكم في كل طلب وعقد وفاتورة.</p></div>`}

/* ---------- the platform team: «طلبات الأسعار» (#admin/requests) ---------- */
const RQ125={list:null,f:'',q:''};
const RQ125_ST={new:['جديد','primary'],contacted:['تم التواصل','info'],quoted:['أُرسل العرض','warning'],won:['تم الاتفاق','success'],lost:['لم يتم','secondary'],cancelled:['ملغى','dark']};
if(typeof PHREF84==='object')PHREF84['#admin/requests']='leads';
PAGE_META.requests=['bi-calculator','طلبات الأسعار من حاسبة الموقع — كل طلب برقمه ورمز المالك والسعر المحسوب على الخادم'];
const rq125Can=()=>!!(window.Cloud&&Cloud.on&&(typeof land58On!=='function'||land58On()||!SOLVIX_CFG.url)&&((typeof isSys==='function'&&isSys()&&Cloud.platform!==false)||(Cloud.plat84&&Cloud.plat84.pages&&Cloud.plat84.pages.leads)));
window.rq125Can=rq125Can;
async function vRequests125(){
  if(!rq125Can())return adminShell('requests','طلبات الأسعار',emptyBox('bi-eye-slash','هذه الصفحة لفريق المنصة فقط','تُفتح من حساب مالك المنصة على الموقع الرئيسي.',`<a class="btn btn-primary" href="#admin">العودة</a>`));
  const h=location.hash;adminShell('requests','طلبات الأسعار',`<div id="rq125a">${skel(300)}</div>`);
  try{RQ125.list=await rq125Rpc('nv_requests_list',{p_days:365})}catch(e){if(location.hash===h&&$('#rq125a'))$('#rq125a').innerHTML=`<div class="alert alert-warning">${/schema cache|Could not find/.test(e.message)?'شغّل solvix_setup.sql المحدَّث (الترحيل 090) في مشروع المنصة الرئيسي.':esc(e.message)}</div>`;return}
  if(location.hash===h)rq125Draw()}
window.vRequests125=vRequests125;
function rq125Draw(){const L=RQ125.list||[],box=$('#rq125a');if(!box)return;const n=k=>L.filter(r=>r.status===k).length;
  const q=RQ125.q.trim().toLowerCase(),rows=L.filter(r=>(!RQ125.f||r.status===RQ125.f)&&(!q||[r.code,r.owner_code,r.name,r.company,r.email,r.phone,r.city].join(' ').toLowerCase().includes(q)));
  const kind=k=>({baseline:'حصر',validation:'تدقيق',reconciliation:'مطابقة'})[k]||k;
  box.innerHTML=`<div class="row g-2 mb-3" data-kpi="rq125a" data-val="${L.length},${n('new')},${n('won')}">${[['','الكل',L.length,'secondary'],...Object.entries(RQ125_ST).map(([k,[l,c]])=>[k,l,n(k),c])].map(([k,l,v,c])=>`<div class="col-6 col-md"><button class="btn w-100 ${RQ125.f===k?'btn-'+c:'btn-outline-'+c}" data-rqf="${k}"><div class="fs-4 fw-bold">${v}</div><small>${l}</small></button></div>`).join('')}</div>
   <div class="d-flex gap-2 mb-2 flex-wrap"><input class="form-control" style="max-width:320px" id="rq125q" placeholder="بحث: رقم، رمز مالك، اسم، بريد، جوال" value="${esc(RQ125.q)}"><button class="btn btn-outline-success" id="rq125x"><i class="bi bi-file-earmark-excel"></i> Excel</button></div>
   ${rows.length?`<div class="table-responsive"><table class="table table-sm align-middle" id="rq125T"><thead><tr><th>الطلب</th><th>رمز المالك</th><th>العميل</th><th>التواصل</th><th>العمل / النوع</th><th>السعر</th><th>الحالة</th><th>ملاحظة</th></tr></thead><tbody>
   ${rows.map(r=>`<tr data-rqrow="${esc(r.id)}" data-st="${esc(r.status)}"><td><b>${esc(r.code)}</b><div class="small text-muted">${esc(String(r.created_at||'').slice(0,16).replace('T',' '))}</div>${r.seen_at?'<span class="badge text-bg-light">فتح الرابط</span>':''}</td>
     <td><b>${esc(r.owner_code)}</b>${r.client_id?'<div class="small text-success">عميل قائم</div>':''}</td><td>${esc(r.name)}<div class="small text-muted">${esc(r.company||'')} ${esc(r.city||'')}</div></td>
     <td class="small"><a href="mailto:${esc(r.email)}" dir="ltr">${esc(r.email)}</a><br><a href="https://wa.me/966${esc(String(r.phone).replace(/^0/,''))}" target="_blank" rel="noopener" dir="ltr">${esc(r.phone)}</a></td>
     <td class="small">${r.mode==='rent'?'تأجير':'خدمة كاملة'} / ${esc(kind(r.kind))}<div class="text-muted">${esc(String((r.input||{}).assets||0))} أصل${r.mode==='service'?' • '+((r.input||{}).building_count??Object.values((r.input||{}).buildings||{}).reduce((a,b)=>a+(+b||0),0))+' مبنى':''}</div></td>
     <td class="text-nowrap"><b>${pc125Money(r.total)}</b><div class="small text-muted">جدول v${r.price_ver}</div>${r.quote?.after_sales?`<div class="small text-primary">بعد التسليم (غير مفوتر): ${pc125Money(r.quote.after_sales.total)} ر.س / ${esc(r.quote.after_sales.months)} شهر</div>`:''}</td>
     <td><select class="form-select form-select-sm" data-rqst="${esc(r.id)}">${Object.entries(RQ125_ST).map(([k,[l]])=>`<option value="${k}" ${r.status===k?'selected':''}>${l}</option>`).join('')}</select></td>
     <td><input class="form-control form-control-sm" data-rqnote="${esc(r.id)}" value="${esc(r.note||'')}" placeholder="ملاحظة"></td></tr>`).join('')}</tbody></table></div>`:emptyBox('bi-calculator','لا توجد طلبات','تظهر هنا الطلبات المرسلة من «احسب السعر» في الموقع.','<a class="btn btn-outline-primary" href="#home/price" target="_blank">فتح الحاسبة</a>')}`;
  box.querySelectorAll('[data-rqf]').forEach(b=>b.onclick=()=>{RQ125.f=b.dataset.rqf;rq125Draw()});
  const qi=$('#rq125q');qi.oninput=()=>{RQ125.q=qi.value;clearTimeout(rq125Draw.t);rq125Draw.t=setTimeout(()=>{rq125Draw();const x=$('#rq125q');x&&(x.focus(),x.setSelectionRange(x.value.length,x.value.length))},250)};
  const save=async(id,st,note,el)=>{try{await rq125Rpc('nv_request_set',{p_id:id,p_status:st,p_note:note});const r=L.find(x=>x.id===id);if(r){r.status=st;if(note!=null)r.note=note}toast('حُفظ');rq125Draw()}catch(e){toast(e.message);el&&(el.value=(L.find(x=>x.id===id)||{}).status)}};
  box.querySelectorAll('[data-rqst]').forEach(s=>s.onchange=()=>save(s.dataset.rqst,s.value,null,s));
  box.querySelectorAll('[data-rqnote]').forEach(i=>i.onchange=()=>{const r=L.find(x=>x.id===i.dataset.rqnote);save(r.id,r.status,i.value)});
  $('#rq125x').onclick=async()=>{await needXLSX();const ws=XLSX.utils.json_to_sheet(rows.map(r=>({'رقم الطلب':r.code,'رمز المالك':r.owner_code,'الاسم':r.name,'الجهة':r.company,'البريد':r.email,'الجوال':r.phone,'المدينة':r.city,'طريقة العمل':r.mode==='rent'?'تأجير المنصة':'الخدمة الكاملة','النوع':kind(r.kind),'الأصول':(r.input||{}).assets,'السعر':r.total,'الحالة':RQ125_ST[r.status][0],'ملاحظة':r.note,'التاريخ':String(r.created_at||'').slice(0,10)})));
    ws['!views']=[{RTL:true}];const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,ws,'طلبات الأسعار');XLSX.writeFile(wb,'price-requests.xlsx')}}
</script>
