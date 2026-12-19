<style id="nv-nv130">
/* NV130 — the calculator in the open-pricing style: numbered steps, a row per item with its unit price, steppers, grouped add-ons,
   hosting cards, term pills, a dark quote panel; and the floating «تواصل معنا» tab on the public pages. */
.lp58 .pc130{grid-template-columns:minmax(0,1fr) 380px}
.lp58 .pc130 .stp{border:1px solid #e5e7eb;border-radius:16px;box-shadow:0 1px 2px rgba(15,23,42,.04);padding:20px 22px}
.lp58 .pc130 .stp h3{display:flex;align-items:center;font-size:16.5px}
.lp58 .pc130 .stp h3 i{background:#0f172a;width:24px;height:24px;font-size:12.5px}
.lp58 .pc130 .stp>p{font-size:13.5px;line-height:1.7}
.lp58 .pc130 .ln130{margin-top:10px;font-size:13.5px;color:#334155}.lp58 .pc130 .ln130 b{color:#0f172a}
.lp58 .pc130 .sl130{display:flex;align-items:center;gap:14px}
.lp58 .pc130 .sl130 input[type=range]{flex:1;accent-color:#2563eb;height:6px}
.lp58 .pc130 .sl130 .big{width:130px;flex-shrink:0}
.lp58 .pc130 .sl130 .big input{font-size:18px;font-weight:800;text-align:center;padding:10px;background:#fff}
.lp58 .pc130 .row130{display:flex;align-items:center;gap:12px;border:1px solid #e5e7eb;border-radius:12px;padding:11px 14px;margin-top:8px;background:#fff;transition:border-color .15s,background .15s}
.lp58 .pc130 .row130.on{border-color:#93c5fd;background:#f5f8ff}
.lp58 .pc130 .row130 .nm{flex:1;min-width:0;font-weight:700;color:#0f172a;font-size:14.5px;display:flex;align-items:center;gap:6px;flex-wrap:wrap}
.lp58 .pc130 .row130 .nm input[type=checkbox]{width:18px;height:18px;accent-color:#2563eb;flex-shrink:0;margin:0}
.lp58 .pc130 .row130 .nm label{margin:0;cursor:pointer;display:flex;align-items:center;gap:8px}
.lp58 .pc130 .est139{border:1px solid #bfdbfe;background:linear-gradient(180deg,#eff6ff,#fff);border-radius:14px;padding:14px;margin-top:8px}
.lp58 .pc130 .eg139{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px}
.lp58 .pc130 .ef139{display:flex;flex-direction:column;gap:6px;margin:0;min-width:0;background:#fff;border:1px solid #e5e7eb;border-radius:12px;padding:10px 12px}
.lp58 .pc130 .ef139 .el{display:flex;align-items:center;gap:6px;font-weight:700;color:#0f172a;font-size:13.5px;line-height:1.4}
.lp58 .pc130 .ef139 .ei{font-size:16px}
.lp58 .pc130 .ef139 input{width:100%;height:44px;border:1px solid #d6dee9;border-radius:10px;padding:0 12px;font:700 18px Cairo,Tahoma,sans-serif;text-align:center;color:#0f172a;background:#fff;box-sizing:border-box}
.lp58 .pc130 .ef139 input:focus{outline:0;border-color:#2563eb;box-shadow:0 0 0 3px rgba(37,99,235,.15)}
.lp58 .pc130 .ef139 small{color:#64748b;font-size:12px;line-height:1.5}
.lp58 .pc130 .er139{display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap;margin-top:12px;padding:10px 14px;border-radius:10px;background:#0f172a;color:#cbd5e1;font-size:13.5px}
.lp58 .pc130 .er139 b{color:#fff;font-size:17px}
.lp58 .pc130 .en139{margin:10px 0 0;color:#475569;font-size:12.5px;line-height:1.6}
@media(max-width:760px){.lp58 .pc130 .eg139{grid-template-columns:1fr}}
.lp58 .pc130 .inf{display:inline-grid;place-items:center;width:16px;height:16px;border:1px solid #94a3b8;border-radius:50%;font-size:10.5px;color:#64748b;font-style:normal;cursor:help;font-weight:700}
.lp58 .pc130 .pr{white-space:nowrap;font-weight:800;color:#0f172a;font-size:14px}.lp58 .pc130 .pr small{font-weight:500;color:#64748b;font-size:11.5px}
.lp58 .pc130 .sp130{display:flex;align-items:center;border:1px solid #d6dee9;border-radius:10px;overflow:hidden;background:#fff;flex-shrink:0}
.lp58 .pc130 .sp130 button{width:32px;height:36px;border:0;background:#f8fafc;font-size:17px;font-weight:700;color:#0f172a;cursor:pointer}
.lp58 .pc130 .sp130 button:disabled{color:#cbd5e1;cursor:default}
.lp58 .pc130 .sp130 input[type=number]{width:62px;border:0;border-radius:0;text-align:center;padding:7px 2px;background:#fff;font-weight:700;-moz-appearance:textfield}
.lp58 .pc130 .sp130 input::-webkit-inner-spin-button{-webkit-appearance:none}
.lp58 .pc130 .sp130 input:disabled{color:#94a3b8;background:#f8fafc}
.lp58 .pc130 .yes130{display:flex;align-items:center;gap:7px;margin:0;font-weight:600;font-size:13px;white-space:nowrap;cursor:pointer;border:1px solid #d6dee9;border-radius:10px;padding:8px 12px;flex-shrink:0}
.lp58 .pc130 .yes130 input{width:17px;height:17px;accent-color:#2563eb;margin:0}
.lp58 .pc130 .grp130{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:12px}
.lp58 .pc130 .grp130 section{border:1px solid #e5e7eb;border-radius:12px;padding:10px 12px}
.lp58 .pc130 .grp130 h4{margin:2px 0 6px;font-size:11.5px;letter-spacing:.3px;color:#64748b;font-weight:800}
.lp58 .pc130 .grp130 .row130{border:0;padding:7px 2px;margin:0;background:none}.lp58 .pc130 .grp130 .row130.on{background:none}
.lp58 .pc130 .grp130 .row130 .nm{font-size:13.5px;font-weight:600}
.lp58 .pc130 .host130{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.lp58 .pc130 .host130 button{text-align:start;border:1.5px solid #e5e7eb;background:#fff;border-radius:12px;padding:12px;cursor:pointer;color:#334155;font:inherit;line-height:1.6}
.lp58 .pc130 .host130 button b{display:flex;align-items:center;gap:7px;color:#0f172a;font-size:14.5px}
.lp58 .pc130 .host130 button b::before{content:"";width:13px;height:13px;border-radius:50%;border:2px solid #94a3b8;flex-shrink:0}
.lp58 .pc130 .host130 button.on{border-color:#2563eb;background:#f5f8ff}.lp58 .pc130 .host130 button.on b::before{border:4px solid #2563eb}
.lp58 .pc130 .host130 small{font-size:12.5px;color:#64748b;display:block;margin-top:3px}
.lp58 .pc130 .pills130{display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-top:12px}
.lp58 .pc130 .pills130>span{font-weight:700;font-size:13.5px;color:#0f172a;min-width:52px}
.lp58 .pc130 .pills130 button{border:1px solid #d6dee9;background:#fff;border-radius:99px;padding:7px 15px;font:inherit;font-size:13.5px;font-weight:600;cursor:pointer;color:#0f172a}
.lp58 .pc130 .pills130 button.on{background:#0f172a;color:#fff;border-color:#0f172a}
.lp58 .pc130 .pills130 input{width:84px}
.lp58 .pc130 .note130{font-size:12.5px;color:#64748b;margin-top:10px;line-height:1.7}
/* before migration 094 the server sends no unit prices: hide them rather than show zeros */
.lp58 .nop130 .pr,.lp58 .nop130 .ln130,.lp58 .nop130 .note130{display:none}
/* quote panel */
.lp58 .pc130 .box{background:#0b1120;border-radius:18px;padding:20px;color:#cbd5e1}
.lp58 .pc130 .box>h3{display:flex;justify-content:space-between;align-items:center;font-size:12px;letter-spacing:.6px;color:#60a5fa;margin-bottom:10px}
.lp58 .pc130 .box>h3 small{color:#64748b;font-weight:600;letter-spacing:0;direction:ltr}
.lp58 .pc130 .cur130{font-size:12px;color:#94a3b8;margin-bottom:12px}.lp58 .pc130 .cur130 b{color:#e2e8f0;border:1px solid #334155;border-radius:8px;padding:3px 9px;margin-inline-start:6px}
.lp58 .pc130 .hero130{font-size:36px;font-weight:900;color:#fff;line-height:1.1}.lp58 .pc130 .hero130 small{font-size:14px;font-weight:600;color:#cbd5e1;margin-inline-start:6px}
.lp58 .pc130 .sub130{font-size:12.5px;color:#94a3b8;margin:6px 0 4px;line-height:1.7}
.lp58 .pc130 .sec130{border-top:1px solid #1e293b;margin-top:12px;padding-top:10px}
.lp58 .pc130 .sec130 h5{font-size:11px;letter-spacing:.6px;color:#64748b;margin:0 0 6px;font-weight:800}
.lp58 .pc130 .box table{font-size:12.8px;color:#e2e8f0}.lp58 .pc130 .box td{padding:3px 0}.lp58 .pc130 .box td:last-child{font-weight:700;color:#fff}
.lp58 .pc130 .box tr.t td{font-size:15px}.lp58 .pc130 .box tr.tt td{font-size:19px;font-weight:900;color:#fff;border-top:1px solid #1e293b;padding-top:10px}
.lp58 .pc130 .acts130{display:grid;gap:8px;margin-top:14px}
.lp58 .pc130 .acts130 button,.lp58 .pc130 .acts130 a{border-radius:10px;padding:11px;font:inherit;font-weight:800;font-size:14px;cursor:pointer;text-align:center;text-decoration:none}
.lp58 .pc130 .acts130 .p{background:linear-gradient(135deg,#0ea5e9,#2563eb,#7c3aed);color:#fff;border:0}
.lp58 .pc130 .acts130 .o{background:transparent;color:#fff;border:1px solid #475569}
.lp58 .pc130 .ctc130{font-size:15px;color:#fde68a;font-weight:800;margin:8px 0}
@media(max-width:900px){.lp58 .pc130 .host130{grid-template-columns:1fr}.lp58 .pc130 .sl130{flex-wrap:wrap}.lp58 .pc130 .sl130 .big{width:100%}}
@media(max-width:600px){.lp58 .pc130 .row130 select{width:100%!important}.lp58 .pc130 .row130{flex-wrap:wrap}.lp58 .pc130 .row130 .nm{flex-basis:100%}.lp58 .pc130 .row130 .pr{margin-inline-end:auto}}
/* floating contact tab */
#ct130{position:fixed;inset-inline-end:0;top:45%;z-index:60;writing-mode:vertical-rl;transform:rotate(180deg);background:linear-gradient(180deg,#2563eb,#7c3aed);color:#fff;border:0;border-radius:0 10px 10px 0;padding:14px 8px;font:700 13.5px Cairo,Tahoma,sans-serif;cursor:pointer;box-shadow:0 6px 18px rgba(37,99,235,.35)}
#ct130p{position:fixed;inset-inline-end:18px;bottom:18px;z-index:70;width:330px;max-width:calc(100vw - 24px);background:#fff;border-radius:18px;box-shadow:0 24px 60px rgba(2,6,23,.3);overflow:hidden;font-family:Cairo,Tahoma,sans-serif;direction:rtl}
#ct130p .hd{background:linear-gradient(135deg,#0f172a,#1e3a8a 55%,#4c1d95);color:#fff;padding:22px 18px 18px;position:relative}
#ct130p .hd b{display:block;font-size:20px}#ct130p .hd small{color:#cbd5e1;font-size:13px}
#ct130p .hd button{position:absolute;top:10px;inset-inline-start:10px;background:rgba(255,255,255,.15);border:0;color:#fff;width:30px;height:30px;border-radius:50%;cursor:pointer;font-size:15px}
#ct130p .ls{padding:12px;display:grid;gap:8px}
#ct130p .ls a,#ct130p .ls button{display:flex;align-items:center;gap:12px;border:1px solid #e5e7eb;border-radius:12px;padding:11px 13px;background:#fff;color:#0f172a;text-decoration:none;font:inherit;text-align:start;cursor:pointer}
#ct130p .ls a:hover,#ct130p .ls button:hover{border-color:#93c5fd;background:#f5f8ff}
#ct130p .ls i{font-style:normal;width:36px;height:36px;border-radius:50%;display:grid;place-items:center;background:#eef4ff;font-size:17px;flex-shrink:0}
#ct130p .ls b{display:block;font-size:14px}#ct130p .ls small{color:#64748b;font-size:12px}
@media(max-width:900px){#ct130{writing-mode:horizontal-tb;transform:none;top:auto;bottom:84px;inset-inline-end:12px;border-radius:99px;padding:10px 14px;font-size:13px}}
@media print{#ct130,#ct130p{display:none!important}}
</style>
<script id="nv-nv130">
/* NV130 — the price calculator redrawn in the open-pricing style (the owner chose to show every unit price):
   rent: assets (slider + box) → users and per-user features → add-ons by group (fixed monthly) → one-time services → hosting and term;
   service: asset count → geographical scope → reports / viewing. Every unit price comes from nv_price_public (the current table, NV130 keys
   filled), every total from nv_price_quote (server). The quote panel shows the monthly subscription, the one-time costs, the first year
   and the whole term with VAT, a local quote reference, «تنزيل العرض (PDF)» and «تحدث مع المبيعات». Prices in Saudi riyals. */
const PC130={ref:'',S:[0,50,100,250,500,1000,2500,5000,10000,25000,50000,100000],
  D:{host:'cloud',mod_users:{},training:0,custom_days:0,tagging:false,whitelabel:false}};
const r130=n=>pc125Money(n)+' ر.س';
function pc130Ref(){if(!PC130.ref){const d=new Date(),p=n=>String(n).padStart(2,'0');PC130.ref='SX-'+d.getFullYear()+p(d.getMonth()+1)+p(d.getDate())+'-'+Math.random().toString(36).slice(2,6).toUpperCase()}return PC130.ref}
function pc130Tier(P,a){for(const t of (P.rent&&P.rent.tiers)||[]){if(+t.upto===0||a<=+t.upto)return +t.price||0}return 0}
const inf130=t=>t?`<i class="inf" title="${esc(t)}" aria-label="${esc(t)}">i</i>`:'';
function sp130(attrs,val,o={}){return `<div class="sp130"><button type="button" data-sp="-1" aria-label="أقل">−</button><input type="number" ${attrs} min="${o.min??0}" ${o.max?`max="${o.max}"`:''} inputmode="numeric" value="${esc(String(val??0))}"${o.off?' disabled':''}><button type="button" data-sp="1" aria-label="أكثر">+</button></div>`}
window.pc125Shell=function(){return `<div class="pc125 pc130"><div><div id="pc125Steps"><div class="stp">⏳ جارٍ تحميل الحاسبة…</div></div><div id="pc125Req"></div></div>
  <aside class="box" id="pc125Box" aria-live="polite"><h3>عرض سعرك <small data-ref130>${pc130Ref()}</small></h3><div class="cur130">الأسعار <b>بالريال السعودي (ر.س)</b></div><div id="pc125Res">—</div>
   <div class="nt" id="pc125Nt">أسعار معلنة من جدول أسعارنا الحالي. الضريبة 15٪ تُضاف حيث ذُكر. العرض الرسمي يصدر من صفحة طلبك بعد إرساله.</div></aside><button type="button" class="mbar125" id="pc125Bar" aria-label="عرض تفاصيل السعر"><span>💰 السعر التقديري</span><b data-pc125bar>—</b></button></div>`};
window.pc125Draw=function(){const P=PC125.pub,I=PC125.i,box=$('#pc125Steps');if(!box||!P)return;
  const MODS=Array.isArray(I.modules)?I.modules:[],MU=I.mod_users||{},HO=I.host||'cloud';
  {const mb=$('#pc125Bar'),root=$('.lp58');if(mb&&root&&mb.parentElement!==root)root.appendChild(mb)}
  const svc=I.mode==='service',R=P.rent||{},SV=R.svc||{},H=R.host||{},M=P.modules||{},kn=(P.kinds[I.kind]||{}).mult||1,lm=(P.levels||{})[I.levels]||1;
  let no=0;const h=t=>`<h3><i>${++no}</i>${t}</h3>`;
  const near=a=>{let b=0;PC130.S.forEach((s,i)=>{if(Math.abs(s-a)<Math.abs(PC130.S[b]-a))b=i});return b};
  const locked=typeof PC126!=='undefined'&&PC126.on&&!!PC126.page?.input?.from_file?.assets;
  if(locked){I.estimated=false;I.assets=+PC126.page.input.assets||0}
  const estimate=svc&&I.estimated&&!locked;
  const estNum=(k,l,h,ic,max)=>`<label class="ef139"><span class="el"><span class="ei">${ic}</span>${l}</span><input type="number" min="0" max="${max}" step="1" data-est139="${k}" value="${Math.max(0,+I[k]||0)}" inputmode="numeric" placeholder="0"><small>${h}</small></label>`;
  const estRes=()=>{const r=+I.estimate_rooms||0,m=+I.estimate_per_room||0,sh=+I.estimate_shared||0;return `<span>${pc125Money(r)} غرفة × ${pc125Money(m)} أصل${sh?` + ${pc125Money(sh)} مشتركة`:''}</span><b>≈ ${pc125Money(Math.min(10000000,r*m+sh))} أصل</b>`};
  const assetLine=svc?`الأصل الواحد: <b>${r130((+(P.service||{}).asset||0)*kn*lm)}</b> — ${+I.assets||0} أصل = <b>${r130((+I.assets||0)*(+(P.service||{}).asset||0)*kn*lm)}</b>`
    :`سجل الأصول لـ ${pc125Money(+I.assets||0)} أصل: <b>${r130((+I.assets||0)*pc130Tier(P,+I.assets||0)*kn*lm)}</b> شهرياً`;
  const tiers=(R.tiers||[]).map((t,i,a)=>`${+t.upto?`حتى ${pc125Money(t.upto)}`:`أكثر من ${pc125Money((a[i-1]||{}).upto||0)}`}: ${pc125Money(t.price)} ر.س`).join(' · ');
  let html=`<div class="stp">${h('طريقة العمل')}<p>من سينفّذ الحصر؟</p><div class="ch" role="radiogroup">${Object.entries(PC125_MODE).map(([k,[ic,t,d]])=>`<button type="button" role="radio" aria-checked="${I.mode===k}" class="${I.mode===k?'on':''}" data-pcmode="${k}"><b>${ic} ${t}</b><small>${d}</small></button>`).join('')}</div></div>
   <div class="stp">${h('نوع المشروع')}<p>يحدد طريقة العمل والمطلوب منكم والسعر.</p><div class="ch" role="radiogroup">${Object.entries(P.kinds).map(([k,v])=>`<button type="button" role="radio" aria-checked="${I.kind===k}" class="${I.kind===k?'on':''}" data-pckind="${k}"><b>${esc(v.l)}</b><small>${esc(PC125_KIND[k]||'')}${+v.mult&&+v.mult!==1?` (× ${esc(String(v.mult))})`:''}</small></button>`).join('')}</div>
    <p style="margin:10px 0 0"><a href="#home/projects">ما الفرق بين الأنواع؟</a></p></div>
   <div class="stp">${h('كم أصلاً في سجلكم؟')}<p>كل ما تريدونه في السجل: أجهزة التكييف، الكهرباء، الأثاث، المركبات، الأجهزة الطبية…${svc?'':' السعر للأصل يقل كلما زاد العدد، والمستخدمون الأساسيون مشمولون.'}</p>
    ${svc&&!locked?`<div class="row130"><span class="nm"><label><input type="checkbox" data-estmode139 ${estimate?'checked':''}> لا أعرف العدد بدقة — احسب تقديراً</label></span></div>`:''}
    ${estimate?`<div class="est139"><div class="eg139">${estNum('estimate_rooms','عدد الغرف والمساحات','فصول، مكاتب، ممرات، دورات مياه…','🚪',10000000)}${estNum('estimate_per_room','متوسط الأصول بالغرفة','تقديركم لعدد الأصول في الغرفة الواحدة','📦',100000)}${estNum('estimate_shared','أصول المناطق المشتركة','ساحات، مداخل، أسطح، غرف خدمات (اختياري)','🏢',10000000)}</div><div class="er139" data-est139r>${estRes()}</div><p class="en139">ℹ️ السعر استرشادي حتى تأكيد العدد الفعلي؛ العرض الرسمي يُصدر بعد تأكيده.</p></div>`:''}
    <div class="sl130"><input type="range" min="0" max="${PC130.S.length-1}" step="1" value="${near(+I.assets||0)}" data-sl130 aria-label="عدد الأصول" ${estimate?'disabled':''}><div class="big"><input type="number" id="pc_assets" data-pc="assets" min="0" inputmode="numeric" ${estimate?'disabled':''} value="${+I.assets||0}" aria-label="عدد الأصول"></div></div>
    <div class="ln130" data-ln130="assets">${assetLine}</div>${svc||!tiers?'':`<div class="note130">سعر الأصل شهرياً: ${esc(tiers)}</div>`}
    <div class="row130"><span class="nm"><label for="pc_levels">مستويات تصنيف الأصول ${inf130('مثال: فئة ← نظام ← نوع ← أصل = 4 مستويات. كل مستوى يزيد التفصيل والسعر.')}</label></span><select id="pc_levels" data-pc="levels" style="width:auto">${[1,2,3,4,5,6].map(n=>`<option value="${n}" ${+I.levels===n?'selected':''}>${n} مستويات${(P.levels||{})[n]&&+(P.levels||{})[n]!==1?` (× ${(P.levels||{})[n]})`:''}</option>`).join('')}</select></div></div>`;
  if(svc){
    html+=`<div class="stp">${h('نطاق الحصر والمواقع')}<p>عدد المباني للتخطيط فقط ولا يُحتسب سعر للمبنى. الموقع الجغرافي الواحد قد يضم عدة مبانٍ.</p>
      <div class="row130"><span class="nm"><label for="pc_bcount">إجمالي المباني (اختياري)</label></span><span class="pr">بدون رسوم</span>${sp130('id="pc_bcount" data-pc="building_count"',I.building_count??Object.values(I.buildings||{}).reduce((a,b)=>a+(+b||0),0),{max:100000})}</div>
      <div class="row130"><span class="nm"><label for="pc_sites">عدد المواقع الجغرافية</label></span><span class="pr">${r130(P.service?.site_visit||0)}<small>/موقع</small></span>${sp130('id="pc_sites" data-pc="site_count"',I.site_count??0,{max:100000})}</div>
      <div class="row130"><span class="nm"><label for="pc_remote_sites">منها مواقع بعيدة</label></span><span class="pr">${r130(P.service?.remote_visit||0)}<small>/موقع بعيد</small></span>${sp130('id="pc_remote_sites" data-pc="remote_sites"',I.remote_sites??0,{max:100000})}</div>
      ${+P.service?.project_setup?`<div class="row130"><span class="nm">تجهيز المشروع (مرة واحدة)</span><span class="pr">${r130(P.service.project_setup)}</span></div>`:''}</div>
     <div class="stp">${h('التقارير والملصقات')}<p>ما تستلمونه في نهاية الحصر.</p>
      <div class="row130"><span class="nm"><label for="pc_reports">التقارير</label></span><select id="pc_reports" data-pc="reports" style="width:auto;max-width:100%"><option value="">الأساسية مع السجل — بدون رسوم</option>${Object.entries(P.reports||{}).filter(([k,v])=>v.amount===undefined||+v.amount>0).map(([k,v])=>`<option value="${esc(k)}" ${I.reports===k?'selected':''}>${esc(v.l)}${v.amount!=null?' — '+r130(v.amount):''}</option>`).join('')}</select></div>
${!P.after_sales_v140||(+I.view_months&&!I.after_access)?`<div class="row130${+I.view_months?' on':''}"><span class="nm"><label for="pc_view_months">أشهر الاطلاع على المنصة بعد التسليم</label></span><span class="pr">${r130((P.service||{}).view_month)}<small>/شهر</small></span>${sp130(`id="pc_view_months" data-pc="view_months"`,I.view_months,{max:60})}</div>`:''}
      <div class="row130${+I.labels?' on':''}"><span class="nm"><label for="pc_labels">ملصقات QR مطبوعة (اختياري)</label></span><span class="pr">${r130(P.label)}<small>/ملصق</small></span>${sp130(`id="pc_labels" data-pc="labels"`,I.labels)}</div></div>`;
  }else{
    const ent=Object.entries(M),pu=ent.filter(([k,v])=>v.per==='user'),org=ent.filter(([k,v])=>v.per!=='user');
    const groups={};org.forEach(([k,v])=>(groups[v.g||'وحدات إضافية']=groups[v.g||'وحدات إضافية']||[]).push([k,v]));
    const modRow=([k,v],user)=>{const on=MODS.includes(k);return `<div class="row130${on?' on':''}"><span class="nm"><label><input type="checkbox" data-pcm="${esc(k)}" ${on?'checked':''}> ${esc(v.l)}</label>${inf130(v.d)}</span><span class="pr">${r130(v.month)}<small>${user?'/مستخدم/شهر':'/شهر'}</small></span>${user?sp130(`data-pmu="${esc(k)}" aria-label="مستخدمو ${esc(v.l)}"`,+MU[k]||Math.max(1,+I.users||1),{min:1,off:!on}):''}</div>`};
    html+=`<div class="stp">${h('الفريق والميزات لكل مستخدم')}<p>${P.users_incl?`الاشتراك يشمل ${esc(String(P.users_incl))} مستخدمين؛ `:''}كل مستخدم إضافي ${r130(R.user_month)} شهرياً. الميزات هنا تُسعَّر لكل شخص يستخدمها.</p>
      <div class="row130 on"><span class="nm"><label for="pc_users">مستخدمو المنصة</label></span><span class="pr">${r130(R.user_month)}<small>/مستخدم إضافي/شهر</small></span>${sp130(`id="pc_users" data-pc="users"`,I.users)}</div>
      ${pu.map(x=>modRow(x,true)).join('')}</div>
     ${org.length?`<div class="stp">${h('الإضافات')}<p>سعر شهري ثابت لجهتكم كلها مهما كان عدد المستخدمين.</p><div class="grp130">${Object.entries(groups).map(([g,L])=>`<section><h4>${esc(g)}</h4>${L.map(x=>modRow(x,false)).join('')}</section>`).join('')}</div></div>`:''}
     <div class="stp">${h('الخدمات')}<p>كل عرض يشمل التجهيز والتدريب الأساسي: ${esc(String(SV.setup_mult||0))} × سعركم الشهري، بحد أدنى ${r130(SV.setup_min)}، مرة واحدة. أضيفوا ما تريدون أن ننفذه لكم.</p>
      <div class="row130${+I.training?' on':''}"><span class="nm"><label for="pc_training">جلسات تدريب إضافية</label></span><span class="pr">${r130(SV.training)}<small>/جلسة</small></span>${sp130(`id="pc_training" data-pc="training"`,I.training,{max:500})}</div>
      <div class="row130${+I.custom_days?' on':''}"><span class="nm"><label for="pc_custom_days">تخصيص وربط مع أنظمتكم ${inf130('ربط مع نظام الصيانة أو المحاسبة، تقارير بقوالبكم، حقول خاصة.')}</label></span><span class="pr">${r130(SV.custom)}<small>/يوم عمل</small></span>${sp130(`id="pc_custom_days" data-pc="custom_days"`,I.custom_days,{max:500})}</div>
      <div class="row130${I.tagging?' on':''}"><span class="nm">الحصر ولصق الملصقات ننفذها لكم ${inf130('فرقنا تحصر كل الأصول وتلصق ملصقاتها بدلاً من فريقكم.')}</span><span class="pr">${r130((+SV.tagging||0)*kn)}<small>/أصل</small></span><label class="yes130"><input type="checkbox" data-pcx="tagging" ${I.tagging?'checked':''}> نعم، كل الأصول</label></div>
      <div class="row130${I.whitelabel?' on':''}"><span class="nm">نسخة بشعاركم واسمكم ${inf130('التطبيق والتقارير باسم جهتكم وشعارها.')}</span><span class="pr">${r130(SV.whitelabel)}<small> مرة واحدة</small></span><label class="yes130"><input type="checkbox" data-pcx="whitelabel" ${I.whitelabel?'checked':''}> نعم</label></div>
      <div class="row130${+I.labels?' on':''}"><span class="nm"><label for="pc_labels">ملصقات QR مطبوعة (اختياري)</label></span><span class="pr">${r130(P.label)}<small>/ملصق</small></span>${sp130(`id="pc_labels" data-pc="labels"`,I.labels)}</div></div>
     <div class="stp">${h('أين تعمل المنصة، ولكم من الوقت')}
      <div class="host130" role="radiogroup">${[['cloud','سحابي','على خوادمنا: التحديثات والنسخ الاحتياطي والدعم مشمولة.'],['onprem','على خوادمكم',`ضعف السعر السحابي (× ${esc(String(H.onprem_mult||2))})، بحد أدنى ${r130(H.onprem_min_year)} سنوياً.`],['enterprise','المؤسسات',`أكثر من ${pc125Money(H.enterprise_assets||0)} أصل، سحابة خاصة أو شروط خاصة. السعر يُتفق عليه معكم.`]].map(([k,t,d])=>`<button type="button" role="radio" aria-checked="${HO===k}" class="${HO===k?'on':''}" data-host="${k}"><b>${t}</b><small>${d}</small></button>`).join('')}</div>
      <div class="pills130"><span>المدة</span>${[[1,'شهري'],[12,'سنة'],[24,'سنتان'],[36,'3 سنوات']].map(([m,t])=>`<button type="button" data-term="${m}" class="${+I.months===m?'on':''}">${t}</button>`).join('')}<label for="pc_months" style="margin:0;font-size:12.5px;color:#64748b">أو أشهر</label><input type="number" id="pc_months" data-pc="months" min="1" max="60" value="${+I.months||12}"></div>
      <div class="pills130"><span>الدفع</span>${[['month','شهرياً'],['year','سنوياً مقدماً']].map(([b,t])=>`<button type="button" data-bill="${b}" class="${I.billing===b?'on':''}">${t}${b==='year'&&+P.yearly?` (−${esc(String(P.yearly))}٪)`:''}</button>`).join('')}</div>
      <div class="note130">كل مدة تبدأ بنفس السعر${+R.rise?`؛ ويزيد الاشتراك ${esc(String(R.rise))}٪ كل سنة بعد الأولى`:''}.${(P.terms||[]).length?' خصم للمدد الطويلة: '+(P.terms||[]).map(t=>`${t.min}+ شهراً ${t.pct}٪`).join('، ')+'.':''}</div></div>`}
  if(P.after_sales_v140){
    const A=Object.entries(P.addons||{}).filter(([k,v])=>v[I.mode]),sel=I.addons||{},acc=I.after_access||'none';
    const extras=A.map(([k,v])=>`<div class="row130${+sel[k]?' on':''}"><span class="nm"><label>${v.unit==='month'?`<input type="checkbox" data-addon140="${esc(k)}" ${+sel[k]?'checked':''}>` : ''} ${esc(v.l)}</label></span><span class="pr">${r130(v.price)}<small>${v.unit==='month'?'/شهر':'/وحدة'}</small></span>${v.unit==='once'?sp130(`data-addon140="${esc(k)}" aria-label="${esc(v.l)}"`,sel[k]||0,{max:500}):''}</div>`).join('');
    const serviceExtras=svc?`<div class="row130"><label class="nm" for="pc_training">جلسات تدريب إضافية</label><span class="pr">${r130(SV.training)}<small>/جلسة</small></span>${sp130('id="pc_training" data-pc="training"',I.training,{max:500})}</div>
      <div class="row130"><label class="nm" for="pc_custom_days">تخصيص وربط مع الأنظمة</label><span class="pr">${r130(SV.custom)}<small>/يوم</small></span>${sp130('id="pc_custom_days" data-pc="custom_days"',I.custom_days,{max:500})}</div>
      <div class="row130"><label class="nm"><input type="checkbox" data-pcx="whitelabel" ${I.whitelabel?'checked':''}> نسخة بشعاركم</label><span class="pr">${r130(SV.whitelabel)}</span></div>`:'';
    if(extras||serviceExtras)html+=`<div class="stp">${h('الملحقات الاختيارية')}<p>اختر ما تحتاجه فقط. ${svc?'الخدمات الشهرية تبدأ بعد التسليم ولا تضاف إلى المبلغ المستحق الآن.':''}</p>${serviceExtras}${extras}</div>`;
    if(svc)html+=`<div class="stp">${h('خدمات ما بعد التسليم')}<p>اشتراك منفصل يبدأ بعد التسليم وبموافقة جديدة، ولا يُدفع مع الحصر.</p>
      <div class="ch" role="radiogroup">${[['none','التسليم فقط','استلام السجل بدون اشتراك'],['view','الاطلاع فقط',r130(P.service.view_month)+' / شهر'],['full','إدارة الأصول بالكامل','اشتراك المنصة حسب الأصول والمستخدمين']].map(([k,l,d])=>`<button type="button" role="radio" data-after140="${k}" aria-checked="${k===acc}" class="${k===acc?'on':''}"><b>${l}</b><small>${d}</small></button>`).join('')}</div>
      ${acc!=='none'||A.some(([k,v])=>v.unit==='month'&&+sel[k])?`<div class="row130"><label class="nm" for="pc_after_months">مدة الاشتراك بالأشهر</label>${sp130('id="pc_after_months" data-pc="after_months"',I.after_months||12,{min:1,max:60})}</div>`:''}
      ${acc==='full'?`<div class="row130"><label class="nm" for="pc_after_users">عدد المستخدمين</label>${sp130('id="pc_after_users" data-pc="after_users"',I.after_users||5,{min:1,max:100000})}</div>
        <div class="row130"><label class="nm" for="pc_after_host">الاستضافة</label><select id="pc_after_host" data-pc="after_host">${[['cloud','سحابية'],['onprem','على خوادمكم'],['enterprise','المؤسسات']].map(([k,l])=>`<option value="${k}" ${(I.after_host||'cloud')===k?'selected':''}>${l}</option>`).join('')}</select></div>
        <div class="row130"><label class="nm" for="pc_after_billing">طريقة الدفع لاحقاً</label><select id="pc_after_billing" data-pc="after_billing"><option value="month">شهري</option><option value="year" ${I.after_billing==='year'?'selected':''}>سنوي مقدم</option></select></div>
        ${Object.entries(M).map(([k,v])=>`<div class="row130"><label class="nm"><input type="checkbox" data-aftermod140="${esc(k)}" ${(I.after_modules||[]).includes(k)?'checked':''}> ${esc(v.l)}</label><span class="pr">${r130(v.month)}<small>${v.per==='user'?'/مستخدم/شهر (جميع المستخدمين)':'/شهر'}</small></span></div>`).join('')}`:''}</div>`;
  }
  box.innerHTML=html;box.classList.toggle('nop130',!P.v130);
  const re=()=>{pc125Draw();pc125Quote()};
  box.querySelectorAll('[data-pcmode]').forEach(b=>b.onclick=()=>{I.mode=b.dataset.pcmode;if(I.addons)I.addons=Object.fromEntries(Object.entries(I.addons).filter(([k])=>P.addons?.[k]?.[I.mode]));re()});
  box.querySelectorAll('[data-after140]').forEach(b=>b.onclick=()=>{I.after_access=b.dataset.after140;I.view_months=0;I.after_months=I.after_months||12;I.after_users=I.after_users||5;re()});
  box.querySelectorAll('[data-aftermod140]').forEach(x=>x.onchange=()=>{I.after_modules=(I.after_modules||[]).filter(k=>k!==x.dataset.aftermod140);if(x.checked)I.after_modules.push(x.dataset.aftermod140);pc125Quote()});
  box.querySelectorAll('[data-addon140]').forEach(x=>{const f=()=>{I.addons=I.addons||{};const k=x.dataset.addon140,n=x.type==='checkbox'?(x.checked?1:0):Math.max(0,Math.min(500,Math.floor(+x.value||0)));if(n)I.addons[k]=n;else delete I.addons[k];if(x.type==='checkbox')re();else pc125Quote()};if(x.type==='checkbox')x.onchange=f;else x.oninput=f});
  box.querySelectorAll('[data-pckind]').forEach(b=>b.onclick=()=>{I.kind=b.dataset.pckind;re()});
  box.querySelectorAll('[data-host]').forEach(b=>b.onclick=()=>{I.host=b.dataset.host;re()});
  box.querySelectorAll('[data-term]').forEach(b=>b.onclick=()=>{I.months=+b.dataset.term;re()});
  box.querySelectorAll('[data-bill]').forEach(b=>b.onclick=()=>{I.billing=b.dataset.bill;re()});
  const sl=box.querySelector('[data-sl130]');if(sl)sl.oninput=()=>{const a=$('#pc_assets');if(a&&!a.disabled){a.value=PC130.S[+sl.value];a.dispatchEvent(new Event('input',{bubbles:true}))}};
  const redrawLn=()=>{const l=box.querySelector('[data-ln130=assets]');if(!l)return;const a=+I.assets||0;
    l.innerHTML=svc?`الأصل الواحد: <b>${r130((+(P.service||{}).asset||0)*kn*lm)}</b> — ${a} أصل = <b>${r130(a*(+(P.service||{}).asset||0)*kn*lm)}</b>`:`سجل الأصول لـ ${pc125Money(a)} أصل: <b>${r130(a*pc130Tier(P,a)*kn*lm)}</b> شهرياً`;
    if(sl&&document.activeElement!==sl)sl.value=near(a)};
  const mark=x=>{const r=x.closest('.row130');if(r&&!r.querySelector('[data-pcm],[data-pcx]'))r.classList.toggle('on',+x.value>0)};
  const calcEst=()=>{I.assets=Math.min(10000000,Math.max(0,(+I.estimate_rooms||0)*(+I.estimate_per_room||0)+(+I.estimate_shared||0)));const a=$('#pc_assets');if(a)a.value=I.assets;const er=box.querySelector('[data-est139r]');if(er)er.innerHTML=estRes();redrawLn()};
  const em=box.querySelector('[data-estmode139]');if(em)em.onchange=()=>{I.estimated=em.checked;if(I.estimated)calcEst();pc125Draw();pc125Quote()};
  box.querySelectorAll('[data-est139]').forEach(x=>x.oninput=()=>{I[x.dataset.est139]=Math.min(+x.max,Math.max(0,Math.floor(+x.value||0)));calcEst();pc125Quote()});
  box.querySelectorAll('[data-pc]').forEach(x=>x.oninput=x.onchange=()=>{const k=x.dataset.pc;I[k]=x.tagName==='SELECT'&&!['levels'].includes(k)?x.value:(+x.value||0);
    if(k==='months')box.querySelectorAll('[data-term]').forEach(b=>b.classList.toggle('on',+b.dataset.term===I.months));if(k==='assets')redrawLn();if(k==='site_count'&&+I.remote_sites>+I.site_count){I.remote_sites=I.site_count;const f=$('#pc_remote_sites');if(f)f.value=I.remote_sites}if(k==='levels'){pc125Draw()}mark(x);pc125Quote()});
  box.querySelectorAll('[data-pcb]').forEach(x=>x.oninput=()=>{I.buildings[x.dataset.pcb]=Math.max(0,+x.value||0);mark(x);pc125Quote()});
  box.querySelectorAll('[data-pmu]').forEach(x=>x.oninput=()=>{I.mod_users=I.mod_users||{};I.mod_users[x.dataset.pmu]=Math.max(1,+x.value||1);pc125Quote()});
  box.querySelectorAll('[data-pcm]').forEach(x=>x.onchange=()=>{const k=x.dataset.pcm;I.modules=(Array.isArray(I.modules)?I.modules:[]).filter(m=>m!==k);if(x.checked)I.modules.push(k);
    const r=x.closest('.row130');r&&r.classList.toggle('on',x.checked);const u=r&&r.querySelector('[data-pmu]');if(u){u.disabled=!x.checked;r.querySelectorAll('[data-sp]').forEach(b=>b.disabled=!x.checked);if(x.checked){I.mod_users=I.mod_users||{};I.mod_users[k]=+u.value||1}}pc125Quote()});
  box.querySelectorAll('[data-pcx]').forEach(x=>x.onchange=()=>{I[x.dataset.pcx]=x.checked;const r=x.closest('.row130');r&&r.classList.toggle('on',x.checked);pc125Quote()});
  box.querySelectorAll('[data-sp]').forEach(b=>b.onclick=()=>{const inp=b.parentElement.querySelector('input');if(!inp||inp.disabled)return;const mn=+inp.min||0,mx=inp.max?+inp.max:Infinity;
    inp.value=Math.min(mx,Math.max(mn,(+inp.value||0)+ +b.dataset.sp));inp.dispatchEvent(new Event('input',{bubbles:true}))});
  box.querySelectorAll('.sp130').forEach(s=>{const inp=s.querySelector('input');if(inp&&inp.disabled)s.querySelectorAll('button').forEach(b=>b.disabled=true)});
  if(window.pc125After)pc125After(box);
  {const a=$('#pc_assets');if(sl&&a&&a.disabled)sl.disabled=true;box.querySelectorAll('.sp130').forEach(s=>{const inp=s.querySelector('input');if(inp&&inp.disabled)s.querySelectorAll('button').forEach(b=>b.disabled=true)})}
  if(estimate)calcEst();pc125ReqForm()};
function after140Html(q){const a=q?.after_sales;if(!a)return '';const money=n=>r130(n);return `<div data-after-summary140 style="margin-top:14px;padding:12px;border:1px solid #93c5fd;border-radius:10px;background:#eff6ff;color:#172554"><b>خدمات ما بعد التسليم — عرض منفصل</b><div>لا يدخل في المبلغ المستحق الآن. يبدأ بعد التسليم بعرض واعتماد مستقلين.</div><table style="color:inherit;width:100%">${(a.lines||[]).map(l=>`<tr><td style="color:inherit">${esc(l.l)}</td><td style="color:inherit">${money(l.amount)}</td></tr>`).join('')}${(a.discounts||[]).map(l=>`<tr><td style="color:inherit">${esc(l.l)}</td><td style="color:inherit">− ${money(l.amount)}</td></tr>`).join('')}<tr><td style="color:inherit">شهرياً قبل الضريبة (السنة الأولى)</td><td style="color:inherit">${money(a.monthly)}</td></tr><tr><td style="color:inherit">الضريبة</td><td style="color:inherit">${money(a.vat)}</td></tr><tr><td style="color:inherit">إجمالي ${esc(a.months)} شهر شامل الضريبة</td><td style="color:inherit"><b>${money(a.total)}</b></td></tr></table>${a.min_applied?'<div>يشمل الحد الأدنى للتأجير.</div>':''}${a.contact?'السعر استرشادي — تواصل مع المبيعات.':''}${(a.warnings||[]).map(w=>'<div>'+esc(w)+'</div>').join('')}</div>`}
window.pc125Res=function(){const res=$('#pc125Res');if(!res)return;res.style.opacity='';const q=PC125.q,I=PC125.i;
  const mb=$('[data-pc125bar]');if(mb)mb.textContent=q?(q.mode==='rent'&&q.monthly!=null&&!q.contact?r130(q.monthly)+' شهرياً':r130(q.total)):'—';
  const bb=$('#pc125Bar');if(bb&&!bb.onclick)bb.onclick=()=>$('#pc125Box').scrollIntoView({behavior:'smooth',block:'start'});
  if(!q){res.innerHTML=`<div class="er" data-pc125err>${esc(PC125.err||'—')}</div>`;return}
  const L=q.lines||[],sub=L.filter(l=>l.g!=='once'),once=L.filter(l=>l.g==='once'),rent=q.mode==='rent',m=+q.months||1;
  const row=(l,v)=>`<tr data-k="${esc(l.k)}"><td>${esc(String(l.l).replace(' (لكل الفترة)',''))}</td><td>${v}</td></tr>`;
  const subRows=sub.map(l=>row(l,rent?r130(l.pm!=null?l.pm:(+l.amount||0)/m)+'/شهر':r130(l.amount))).join('');
  const bill=I.billing==='year'?'الدفع سنوياً':'الدفع شهرياً',termT=m===1?'شهر بشهر':m%12===0?(m/12===1?'مدة سنة':m/12===2?'مدة سنتين':`مدة ${m/12} سنوات`):`مدة ${m} شهراً`;
  const head=rent?(q.contact?`<div class="ctc130" data-ctc130>💼 باقة المؤسسات — السعر يُتفق عليه معكم</div><div class="sub130">السعر أدناه استرشادي حسب جدولنا.</div>`:
     `<div class="hero130" data-kpi="pc130m" data-val="${q.monthly}">${r130(q.monthly)}<small>شهرياً</small></div><div class="sub130">${r130((+q.monthly||0)*12)} سنوياً، ${bill}، ${termT}.${+q.rise_pct&&m>12?` يزيد الاشتراك ${q.rise_pct}٪ كل سنة بعد الأولى.`:''} قبل الضريبة.</div>`)
    :`<div class="hero130" data-kpi="pc130m" data-val="${q.total}">${r130(q.total)}<small>شامل الضريبة</small></div><div class="sub130">${q.buildings?`${q.buildings} مبنى، `:''}${pc125Money(I.assets)} أصل — دفعة واحدة للمشروع.</div>`;
  res.innerHTML=`${head}<table data-kpi="pc125" data-val="${q.total}"><tbody>
   ${sub.length?`<tr><td colspan="2"><div class="sec130"><h5>${rent?'الاشتراك':'الخدمة المتكررة'}</h5></div></td></tr>${subRows}`:''}
   ${once.length?`<tr><td colspan="2"><div class="sec130"><h5>${rent?'لمرة واحدة':'الأعمال'}</h5></div></td></tr>${once.map(l=>row(l,r130(l.amount))).join('')}`:''}
   ${(q.discounts||[]).length?`<tr><td colspan="2"><div class="sec130"><h5>الخصومات</h5></div></td></tr>`:''}${(q.discounts||[]).map(d=>`<tr class="d" data-d="${esc(d.k)}"><td>${esc(d.l)} (${esc(String(d.pct))}٪)</td><td>− ${r130(d.amount)}</td></tr>`).join('')}
   <tr><td colspan="2"><div class="sec130"></div></td></tr>
   ${rent&&q.year1!=null?`<tr class="t" data-k130="year1"><td>${m>12?'السنة الأولى مع الرسوم لمرة واحدة':'الإجمالي مع الرسوم لمرة واحدة'} (قبل الضريبة)</td><td>${r130(m>12?q.year1:q.after)}</td></tr>`:''}
   ${q.min_applied?`<tr><td>رُفع إلى الحد الأدنى للمشروع</td><td>${r130(q.after)}</td></tr>`:''}
   <tr><td>ضريبة القيمة المضافة ${esc(String(q.vat_pct))}٪${rent?' على كامل المدة':''}</td><td>${r130(q.vat)}</td></tr>
   <tr class="tt"><td>${rent?`إجمالي ${termT==='شهر بشهر'?'الشهر الأول':termT.replace('مدة ','')} شامل الضريبة`:q.after_sales?'المستحق الآن شامل الضريبة':'الإجمالي شامل الضريبة'}</td><td>${r130(q.total)}</td></tr></tbody></table>
   ${(q.warnings||[]).map(w=>`<div class="wr">⚠️ ${esc(w)}</div>`).join('')}
   ${after140Html(q)}<div class="acts130"><button type="button" class="p" data-pdf130>📄 تنزيل العرض (PDF)</button><button type="button" class="o" data-sales130>💬 تحدث مع المبيعات</button></div>`;
  res.querySelector('[data-pdf130]').onclick=pc130Pdf;res.querySelector('[data-sales130]').onclick=pc130Sales};
function pc130Text(){const q=PC125.q||{},I=PC125.i,P=PC125.pub||{};
  return ['مرحباً، أريد عرض سعر Solvix ('+pc130Ref()+'):',`• ${I.mode==='rent'?'تأجير المنصة':'الخدمة الكاملة'} — ${((P.kinds||{})[I.kind]||{}).l||I.kind}`,`• ${pc125Money(I.assets)} أصل، ${I.levels} مستويات تصنيف`,
    ...(q.lines||[]).map(l=>'• '+l.l),q.mode==='rent'&&q.monthly!=null?`السعر الشهري: ${r130(q.monthly)}`:'',`الإجمالي شامل الضريبة: ${r130(q.total)}`,q.after_sales?`خدمات ما بعد التسليم: ${r130(q.after_sales.total)} لمدة ${q.after_sales.months} شهر (عرض مستقل، لا يُدفع الآن)`:''].filter(Boolean).join('\n')}
function pc130Sales(){const w=typeof wa58==='function'?wa58(pc130Text()):'';if(w){window.open(w,'_blank','noopener');return}
  const r=$('#pc125Req');if(r){r.scrollIntoView({behavior:'smooth',block:'start'});const f=r.querySelector('input');f&&setTimeout(()=>f.focus(),500)}else ct130Open()}
function pc130Pdf(){const q=PC125.q;if(!q)return;const I=PC125.i,P=PC125.pub||{},c=typeof contact58==='function'?contact58():{},d=new Date().toLocaleDateString('ar-SA-u-ca-gregory',{day:'numeric',month:'long',year:'numeric'});
  const L=q.lines||[],tr=(a,b,cls)=>`<tr${cls?` class="${cls}"`:''}><td>${a}</td><td>${b}</td></tr>`;
  const body=`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>عرض سعر ${pc130Ref()}</title><link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;700;900&display=swap" rel="stylesheet"><style>
  body{font-family:Cairo,Tahoma,sans-serif;color:#0f172a;margin:0;padding:28px 34px;font-size:13px}h1{margin:0;font-size:24px}.top{display:flex;justify-content:space-between;align-items:flex-start;border-bottom:3px solid #2563eb;padding-bottom:12px;margin-bottom:16px}
  .lg{font-size:26px;font-weight:900;color:#0f172a}.lg span{color:#14b8a6}.mt{color:#64748b;font-size:12px;line-height:1.8;text-align:left}table{width:100%;border-collapse:collapse;margin-top:8px}td{padding:7px 8px;border-bottom:1px solid #e5e7eb}td:last-child{text-align:left;white-space:nowrap;font-weight:700}
  h3{margin:18px 0 4px;font-size:14px;color:#2563eb}.big{font-size:26px;font-weight:900;margin:6px 0}.tot td{font-size:15px;font-weight:900;border-top:2px solid #0f172a}.d td{color:#047857}.nt{margin-top:18px;color:#64748b;font-size:11.5px;line-height:1.8}
  @page{size:A4;margin:12mm}</style></head><body><div class="top"><div><div class="lg">solvi<span>X</span></div><h1>عرض سعر استرشادي</h1></div><div class="mt">رقم العرض: <b dir="ltr">${pc130Ref()}</b><br>التاريخ: ${d}<br>العملة: ريال سعودي (ر.س)${c.phone?`<br>هاتف: <span dir="ltr">${esc(c.phone)}</span>`:''}${c.email?`<br>${esc(c.email)}`:''}</div></div>
  <div>${I.mode==='rent'?'تأجير المنصة':'الخدمة الكاملة'} — ${esc(((P.kinds||{})[I.kind]||{}).l||I.kind)} — ${pc125Money(I.assets)} أصل، ${esc(String(I.levels))} مستويات تصنيف${q.mode==='rent'?` — ${q.host==='onprem'?'على خوادمكم':q.host==='enterprise'?'المؤسسات':'سحابي'}، ${q.months} شهراً`:''}</div>
  ${q.mode==='rent'&&q.monthly!=null&&!q.contact?`<div class="big">${r130(q.monthly)} شهرياً</div>`:''}
  <h3>${q.mode==='rent'?'الاشتراك':'البنود'}</h3><table>${L.filter(l=>q.mode!=='rent'||l.g!=='once').map(l=>tr(esc(l.l),r130(l.amount))).join('')}</table>
  ${q.mode==='rent'&&L.some(l=>l.g==='once')?`<h3>لمرة واحدة</h3><table>${L.filter(l=>l.g==='once').map(l=>tr(esc(l.l),r130(l.amount))).join('')}</table>`:''}
  <table>${(q.discounts||[]).map(x=>tr(esc(x.l)+' ('+x.pct+'٪)','− '+r130(x.amount),'d')).join('')}${q.min_applied?tr('رُفع إلى الحد الأدنى للمشروع',r130(q.after)):''}${tr('الإجمالي قبل الضريبة',r130(q.after))}${tr('ضريبة القيمة المضافة '+q.vat_pct+'٪',r130(q.vat))}${tr('الإجمالي شامل الضريبة',r130(q.total),'tot')}</table>
  ${(q.warnings||[]).map(w=>`<div class="nt">⚠️ ${esc(w)}</div>`).join('')}
  ${after140Html(q)}<div class="nt">عرض استرشادي من جدول أسعار Solvix المعلن، صالح 30 يوماً من تاريخه. العرض الرسمي الملزم يصدر برقم من صفحة طلبكم بعد إرسال الطلب ورفع الملفات المطلوبة.</div>
  <script>document.fonts&&document.fonts.ready.then(()=>setTimeout(()=>print(),300))<\/script></body></html>`;
  const w=window.open('','_blank');if(!w){toast&&toast('اسمح بالنوافذ المنبثقة لتنزيل العرض');return}w.document.write(body);w.document.close()}
/* the floating «تواصل معنا» tab on the public pages */
function ct130Open(){let p=$('#ct130p');if(p){p.remove();return}const c=typeof contact58==='function'?contact58():{},w=typeof wa58==='function'?wa58('مرحباً، أريد الاستفسار عن Solvix'):'',ph=(c.phone||'').replace(/[^0-9+]/g,'');
  document.body.insertAdjacentHTML('beforeend',`<div id="ct130p" role="dialog" aria-label="تواصل معنا"><div class="hd"><button type="button" data-ct130x aria-label="إغلاق">✕</button><b>فريق مبيعات Solvix</b><small>نرد عادة خلال دقائق في أوقات العمل</small></div>
   <div class="ls">${w?`<a href="${esc(w)}" target="_blank" rel="noopener" data-ct130="wa"><i>💬</i><span><b>محادثة واتساب</b><small>تحدث معنا الآن</small></span></a>`:''}
    ${ph?`<a href="tel:${esc(ph)}" data-ct130="tel"><i>📞</i><span><b>اتصال</b><small dir="ltr">${esc(c.phone)}</small></span></a>`:''}
    ${c.email?`<a href="mailto:${esc(c.email)}" data-ct130="mail"><i>✉️</i><span><b>البريد الإلكتروني</b><small>${esc(c.email)}</small></span></a>`:''}
    <a href="#home/price" data-ct130="price"><i>🧮</i><span><b>احسب السعر</b><small>سعر فوري لمشروعكم</small></span></a>
    <a href="#home/request" data-ct130="req"><i>📝</i><span><b>اطلب عرضاً مباشراً</b><small>نعرض لكم المنصة على مثال من مبانيكم</small></span></a>
    ${typeof sp92Open==='function'?`<button type="button" data-ct130="sp"><i>🛟</i><span><b>الدعم الفني</b><small>لعملائنا الحاليين</small></span></button>`:''}</div></div>`);
  p=$('#ct130p');p.querySelector('[data-ct130x]').onclick=()=>p.remove();p.querySelectorAll('a[href^="#"]').forEach(a=>a.addEventListener('click',()=>p.remove()));
  const sb=p.querySelector('[data-ct130=sp]');sb&&(sb.onclick=()=>{p.remove();sp92Open()})}
function ct130Tick(){const on=!!document.querySelector('.lp58')&&!/^#req\//.test(location.hash||''),b=$('#ct130');
  if(on&&!b){document.body.insertAdjacentHTML('beforeend','<button type="button" id="ct130" aria-label="تواصل معنا">تواصل معنا</button>');$('#ct130').onclick=ct130Open}
  else if(!on){b&&b.remove();$('#ct130p')&&$('#ct130p').remove()}}
setInterval(ct130Tick,800);window.addEventListener('hashchange',()=>setTimeout(ct130Tick,60));
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&$('#ct130p'))$('#ct130p').remove()});
</script>
