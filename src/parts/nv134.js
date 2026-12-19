<style id="nv134-css">
.lp58 .d134{color:#182b47;max-width:1040px;margin:auto}
.lp58 .d134-notice{padding:12px 16px;border:1px solid #bcd8ee;border-radius:12px;background:#edf7ff;color:#20557a;margin-bottom:20px;font-size:14px;line-height:1.7}
.lp58 .d134-layout{display:grid;grid-template-columns:260px minmax(0,1fr);gap:18px}
.lp58 .d134-shell,.lp58 .d134-side{border:1px solid #dfe7f0;border-radius:18px;background:#fff;padding:24px;box-shadow:0 8px 26px #182b4709}
.lp58 .d134-side{align-self:start;padding:20px}
.lp58 .d134-side h3,.lp58 .d134-shell h2{margin:0 0 8px;color:#162644}
.lp58 .d134-side ol{list-style:none;margin:16px 0;padding:0;display:grid;gap:8px}
.lp58 .d134-side li{display:flex;align-items:center;gap:10px;color:#64748b;padding:9px;border-radius:10px}
.lp58 .d134-side li span{display:grid;place-items:center;width:28px;height:28px;border-radius:50%;background:#edf0f5;flex:none;font-weight:700}
.lp58 .d134-side li[aria-current="step"]{background:#ede9fe;color:#5632a9;font-weight:700}
.lp58 .d134-side li.done span{background:#def4e9;color:#12805a}
.lp58 .d134 small,.lp58 .d134 p{color:#52647a;line-height:1.8}
.lp58 .d134-fields{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px;margin:22px 0}
.lp58 .d134-fields label{display:grid;gap:6px;font-weight:700}
.lp58 .d134-fields select{font:inherit;color:#182b47;border:1px solid #c9d4e5;border-radius:10px;padding:12px;background:#fff;width:100%;min-width:0}
.lp58 .d134-actions{display:flex;gap:10px;flex-wrap:wrap;margin-top:20px}
.lp58 .d134-list{display:grid;gap:8px;margin-top:16px}
.lp58 .d134-record{display:flex;gap:12px;align-items:center;justify-content:space-between;border:1px solid #dfe7f0;border-radius:12px;padding:12px;flex-wrap:wrap}
.lp58 .d134-record b,.lp58 .d134-record small{display:block}
.lp58 .d134-record .tag{font:600 12px monospace;color:#6846b8;background:#f1ecff;border-radius:6px;padding:5px 8px;direction:ltr}
.lp58 .d134-metrics{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px;margin:18px 0}
.lp58 .d134-metrics div{background:#f5f7fc;border:1px solid #e3e8f2;border-radius:12px;padding:12px}
.lp58 .d134-metrics b{display:block;font-size:30px;color:#5632a9;margin-bottom:3px}
.lp58 .d134-qr{width:76px;height:76px;padding:5px;background:#fff;border:1px solid #d8deeb;border-radius:6px;object-fit:contain}
.lp58 .d134-report{border-top:1px solid #e0e7ef;margin-top:20px;padding-top:18px}
.lp58 .d134 .btn:disabled{opacity:.5;cursor:not-allowed}
@media(max-width:720px){.lp58 .d134-layout{grid-template-columns:1fr}.lp58 .d134-side{padding:13px}.lp58 .d134-side ol{display:flex;gap:4px;overflow:auto;margin:6px 0}.lp58 .d134-side li{font-size:12px;flex:1;padding:6px;gap:4px}.lp58 .d134-side li span{height:23px;width:23px}.lp58 .d134-shell{padding:16px}.lp58 .d134-fields{grid-template-columns:1fr}.lp58 .d134-metrics b{font-size:24px}}
</style>
<script id="nv134">
/* Public interactive demo. Only fixed sample choices; memory-only; no account,
   live asset records, API writes, telemetry, or production QR identifiers. */
const D134_PROJECTS={school:'مدرسة نموذجية',office:'مبنى إداري نموذجي',hospital:'مركز صحي نموذجي'};
const D134_KINDS={baseline:'حصر أولي',validation:'مراجعة وتأكيد',reconciliation:'مطابقة وتحديث'};
const D134_ASSETS={ac:'وحدة تكييف',pump:'مضخة مياه',panel:'لوحة كهربائية',ext:'طفاية حريق',desk:'مكتب'};
const D134_CONDITIONS={good:'جيد',fair:'يحتاج صيانة',poor:'يحتاج استبدال'};
const D134_ROOMS={g:'الأرضي / 101',f:'الأول / 201',m:'غرفة المعدات'};
const D134_STEPS=['المشروع','حصر الأصول','المراجعة','التقرير'];
const D134_MAX=5;
function d134New(){return {step:0,project:'school',kind:'baseline',items:[],nextId:1}}
let D134=d134New();
function d134Setup(project,kind){if(!Object.hasOwn(D134_PROJECTS,project)||!Object.hasOwn(D134_KINDS,kind))return false;D134={...d134New(),project,kind,step:1};return true}
function d134Add(type,room,condition){if(D134.step!==1||D134.items.length>=D134_MAX||!Object.hasOwn(D134_ASSETS,type)||!Object.hasOwn(D134_ROOMS,room)||!Object.hasOwn(D134_CONDITIONS,condition))return false;D134.items.push({id:'DEMO-'+String(D134.nextId++).padStart(3,'0'),type,room,condition,approved:false});return true}
function d134Review(id,approved){if(D134.step!==2)return false;const a=D134.items.find(x=>x.id===id);if(!a)return false;a.approved=!!approved;return true}
function d134Counts(){return {assets:D134.items.length,approved:D134.items.filter(a=>a.approved).length,attention:D134.items.filter(a=>a.condition!=='good').length}}
function d134Advance(){if(D134.step===1&&D134.items.length){D134.step=2;return true}if(D134.step===2&&D134.items.length&&D134.items.every(a=>a.approved)){D134.step=3;return true}return false}
function d134Options(o){return Object.entries(o).map(([v,l])=>'<option value="'+esc(v)+'">'+esc(l)+'</option>').join('')}
function d134Qr(id){try{if(typeof qrcode!=='function')return '';const qr=qrcode(0,'M');qr.addData('SOLVIX DEMO ONLY '+id);qr.make();return '<img class="d134-qr" alt="رمز QR تجريبي غير صالح للحصر الحقيقي" src="'+esc(qr.createDataURL(3,3))+'">'}catch(e){return ''}}
function d134Rows(review=false,report=false){return '<div class="d134-list">'+D134.items.map(a=>`<div class="d134-record">${report?d134Qr(a.id):''}<div><b>${esc(D134_ASSETS[a.type])}</b><small>${esc(D134_ROOMS[a.room])} • ${esc(D134_CONDITIONS[a.condition])}</small></div><span class="tag">${esc(a.id)}</span>${review?`<label><input type="checkbox" data-134approve="${esc(a.id)}" ${a.approved?'checked':''}> اعتماد الأصل</label>`:report?'<small>✓ معتمد</small>':`<button class="btn out" type="button" data-134remove="${esc(a.id)}">حذف</button>`}</div>`).join('')+'</div>'}
function d134Content(){
 const c=d134Counts();
 if(D134.step===0)return `<h2>أنشئ أول مشروع تجريبي</h2><p>اختر نموذج منشأة ونوع الحصر، وسنجهز لك مبنى افتراضيًا. هذه التجربة توضّح مسار التسجيل والاعتماد المشترك؛ المقارنة مع سجل سابق متاحة في حساب العميل.</p><form id="d134setup"><div class="d134-fields"><label>نوع المنشأة<select name="project">${d134Options(D134_PROJECTS)}</select></label><label>نوع المشروع<select name="kind">${d134Options(D134_KINDS)}</select></label></div><button type="submit" class="btn pri">إنشاء المشروع ←</button></form>`;
 if(D134.step===1)return `<h2>سجّل أصلًا في المبنى</h2><p>${esc(D134_PROJECTS[D134.project])} • ${esc(D134_KINDS[D134.kind])} • أصول تجريبية ${c.assets}/${D134_MAX}</p><form id="d134asset"><div class="d134-fields"><label>نوع الأصل<select name="type">${d134Options(D134_ASSETS)}</select></label><label>الدور / الغرفة<select name="room">${d134Options(D134_ROOMS)}</select></label><label>حالة الأصل<select name="condition">${d134Options(D134_CONDITIONS)}</select></label></div><button type="submit" class="btn pri" ${c.assets>=D134_MAX?'disabled':''}>+ تسجيل الأصل</button></form>${c.assets?d134Rows():'<p>لم تسجل أي أصل بعد.</p>'}<div class="d134-actions"><button class="btn out" id="d134next" ${!c.assets?'disabled':''}>انتقل إلى المراجعة ←</button></div>`;
 if(D134.step===2)return `<h2>راجع الأصول واعتمدها</h2><p>تحقق من بيانات الأصول في دور المراجع التجريبي. اعتمد كل أصل لفتح سجل التسليم.</p>${d134Rows(true)}<div class="d134-actions"><button class="btn out" id="d134back">العودة للحصر</button><button class="btn pri" id="d134next" ${c.approved!==c.assets?'disabled':''}>معاينة التقرير ←</button></div>`;
 return `<h2>سجل تسليم الأصول</h2><p>${esc(D134_PROJECTS[D134.project])} • ${esc(D134_KINDS[D134.kind])}</p><div class="d134-metrics"><div><b>${c.assets}</b><small>أصول مسجلة</small></div><div><b>${c.approved}</b><small>أصول معتمدة</small></div><div><b>${c.attention}</b><small>تحتاج إجراءً</small></div></div><div class="d134-report"><h3>سجل الأصول التجريبي</h3>${d134Rows(false,true)}</div><div class="d134-actions"><a class="btn pri" href="#home/price?mode=rent">احسب اشتراكك</a><a class="btn out" href="#home/request?path=saas-trial">اطلب مساعدة في التفعيل</a><a class="btn out" href="#home/signup">ابدأ 7 أيام مجاناً</a></div><small>هذه معاينة للتسليم فقط؛ الصور والملصقات الفعلية والتصدير متاحة داخل حساب العميل بعد تفعيله.</small>`;
}
function d134Shell(){return '<section class="d134" id="d134" aria-label="تجربة Solvix التفاعلية"><div class="d134-notice"><b>تجربة فورية بدون تسجيل:</b> جميع البيانات افتراضية وتختفي عند مغادرة الصفحة. لا تُنشئ حسابًا أو أصلًا حقيقيًا، ولا تدخل فيها أي بيانات خاصة.</div><div id="d134view"></div></section>'}
function d134Draw(){const v=$('#d134view');if(!v)return;
 v.innerHTML=`<div class="d134-layout"><aside class="d134-side"><h3>خطوات التجربة</h3><ol>${D134_STEPS.map((s,i)=>`<li class="${i<D134.step?'done':''}" ${i===D134.step?'aria-current="step"':''}><span>${i<D134.step?'✓':i+1}</span>${s}</li>`).join('')}</ol><button class="btn out" id="d134reset">إعادة التجربة</button></aside><div class="d134-shell" aria-live="polite">${d134Content()}</div></div>`;
 const reset=$('#d134reset');reset.onclick=()=>{D134=d134New();d134Draw()};
 const setup=$('#d134setup');if(setup)setup.onsubmit=e=>{e.preventDefault();const d=new FormData(setup);if(d134Setup(d.get('project'),d.get('kind')))d134Draw()};
 const assets=$('#d134asset');if(assets)assets.onsubmit=e=>{e.preventDefault();const d=new FormData(assets);if(d134Add(d.get('type'),d.get('room'),d.get('condition')))d134Draw()};
 v.querySelectorAll('[data-134remove]').forEach(b=>b.onclick=()=>{D134.items=D134.items.filter(a=>a.id!==b.getAttribute('data-134remove'));d134Draw()});
 v.querySelectorAll('[data-134approve]').forEach(b=>b.onchange=()=>{if(d134Review(b.getAttribute('data-134approve'),b.checked)){const n=$('#d134next');n.disabled=d134Counts().approved!==D134.items.length}});
 const next=$('#d134next');if(next)next.onclick=()=>{if(d134Advance())d134Draw()};
 const back=$('#d134back');if(back)back.onclick=()=>{D134.step=1;D134.items.forEach(a=>a.approved=false);d134Draw()};
}
LP58_P.splice(Math.max(1,LP58_P.findIndex(([k])=>k==='request')),0,['demo','جرّب المنصة']);
LP58_H.demo=['تجربة فورية','جرّب حصر الأصول بنفسك','اختبر رحلة الحصر والمراجعة والتسليم في مشروع افتراضي دون تسجيل.'];
LP58_IC.demo='🧪';LP58_T.demo='تجربة حصر تفاعلية ببيانات افتراضية';
{const previous=sec58;sec58=function(k){return k==='demo'?d134Shell():previous.apply(this,arguments)}}
{const previous=vHome58;vHome58=function(sub){D134=d134New();const r=previous.apply(this,arguments);if(sub==='demo')d134Draw();return r}}
{const previous=cta58;cta58=function(){return /^#home\/demo(?:\?|$)/.test(location.hash)?'':previous.apply(this,arguments)}}
</script>
