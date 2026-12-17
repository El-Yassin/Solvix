<style id="nv-nv116-css">
/* field app: a page section never grows wider than the phone (its tables scroll inside their own box) */
section.h52{min-width:0;max-width:100%}
/* field app pages start at the top instead of floating in the middle of the screen */
#app main.flex-grow:has(> section.h52){align-items:flex-start}
/* «ابدأ هنا» card for a new project */
.s116{background:#fff;border:1px solid #dbeafe;border-radius:16px;padding:16px 18px;margin-bottom:16px;box-shadow:0 1px 2px rgba(15,23,42,.04);position:relative;overflow:hidden}
.s116:before{content:"";position:absolute;inset:0 0 auto 0;height:3px;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
.s116 .hd{display:flex;align-items:center;gap:10px;flex-wrap:wrap;margin-bottom:10px}
.s116 .hd h4{font-size:1.05rem;font-weight:800;margin:0;color:#0f172a}
.s116 .hd .pr{font-size:.8rem;color:#475569;background:#eff6ff;border-radius:999px;padding:2px 10px;font-weight:700}
.s116 .hd .x{margin-inline-start:auto;font-size:.8rem}
.s116 .bar{height:6px;border-radius:99px;background:#e2e8f0;overflow:hidden;margin-bottom:12px}.s116 .bar i{display:block;height:100%;background:linear-gradient(90deg,#0ea5e9,#2563eb)}
.s116 ol{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(250px,1fr));gap:8px}
.s116 li{display:flex;align-items:flex-start;gap:10px;border:1px solid #e2e8f0;border-radius:12px;padding:10px 12px;background:#f8fafc}
.s116 li.ok{background:#f0fdf4;border-color:#bbf7d0}
.s116 li .n{flex:none;width:26px;height:26px;border-radius:50%;display:grid;place-items:center;font-weight:800;font-size:.8rem;background:#2563eb;color:#fff}
.s116 li.ok .n{background:#16a34a}
.s116 li b{display:block;font-size:.9rem;color:#0f172a}.s116 li small{display:block;color:#64748b;font-size:.76rem;line-height:1.5}
.s116 li .a{display:flex;gap:6px;flex-wrap:wrap;margin-top:6px}.s116 li .a a,.s116 li .a button{font-size:.75rem;padding:2px 10px;border-radius:8px}
</style>
<script id="nv-nv116">
/* NV116 — UX phase 1: a «ابدأ هنا» card on the dashboard of a project that is not set up yet (six steps, automatic
   checks where the device can tell, a manual mark for the rest), and the field layout fixes in the CSS above. */
const S116=[
 {k:'tpl',t:'اتفاق المشروع مع المالك',d:'المعتمد، مستويات التصنيف، نطاق الأصول ونوع المشروع.',h:'#admin/template',ok:()=>!!(S.settings.tpl&&S.settings.tpl.agreed_at)},
 {k:'bld',t:'المباني',d:'استورد المباني من Excel أو أضفها واحداً واحداً.',h:'#admin/schools',ok:()=>S.schools.length>0},
 {k:'usr',t:'المستخدمون',d:'أضف فريق العمل والمُقيِّمين وأرسل لهم بيانات الدخول.',h:'#admin/employees',ok:()=>S.employees.some(e=>!e.archived)},
 {k:'plan',t:'خطة الحصر وفرق المباني',d:'من يحصر أي مبنى، قائد الفريق والمشرف والمعتمد والتواريخ.',h:'#admin/survey',ok:()=>false},
 {k:'appr',t:'دورة الاعتماد',d:'من يعتمد كل مرحلة ومهلة كل مرحلة.',h:'#admin/survey?t=appr',ok:()=>(S.approval_paths||[]).some(p=>p.project_id||(+p.version||1)>1)},
 {k:'lbl',t:'إعدادات الملصق',d:'المقاس والشعار وما يظهر في رمز QR.',h:'#admin/label',ok:()=>!!S.settings.label}];
const k116=()=>'nv116_'+(window.Cloud&&Cloud.on?Cloud.scope()+'_'+((Cloud.user&&Cloud.user.id)||''):'local');
const st116=()=>Object.assign({done:{},hide:false},lsGet(k116(),{}));
const sv116=o=>lsSet(k116(),o);
function card116(){const st=st116();if(st.hide)return '';if(!(can('edit')||can('settings')))return '';
  const L=S116.map(s=>({...s,v:s.ok()||!!st.done[s.k]})),n=L.filter(x=>x.v).length;if(n===L.length)return '';
  return `<div class="s116" id="s116" data-kpi="s116" data-val="${n},${L.length}"><div class="hd"><h4>🚀 ابدأ هنا: تجهيز المشروع</h4><span class="pr">${nf(n)} من ${nf(L.length)}</span>
    <button type="button" class="btn btn-link btn-sm x" data-s116x>إخفاء</button></div><div class="bar"><i style="width:${Math.round(n/L.length*100)}%"></i></div>
    <ol>${L.map((s,i)=>`<li class="${s.v?'ok':''}" data-s116="${s.k}"><span class="n">${s.v?'✓':nf(i+1)}</span><div><b>${esc(s.t)}</b><small>${esc(s.d)}</small>
      <div class="a"><a class="btn btn-sm ${s.v?'btn-outline-secondary':'btn-primary'}" href="${s.h}">${s.v?'مراجعة':'افتح'}</a>${s.ok()?'':`<button type="button" class="btn btn-sm btn-outline-success" data-s116m="${s.k}">${st.done[s.k]?'↩️ لم يكتمل':'✓ تم'}</button>`}</div></div></li>`).join('')}</ol></div>`}
function put116(){if(!/^admin\/?$/.test(routePath()))return;const h=$('.nv-ph');if(!h||$('#s116'))return;const html=card116();if(!html)return;h.insertAdjacentHTML('afterend',html);
  const c=$('#s116');c.querySelector('[data-s116x]').onclick=()=>{const st=st116();st.hide=true;sv116(st);c.remove();toast('أُخفيت بطاقة «ابدأ هنا». تجدها في «المشاريع».',4000)};
  c.querySelectorAll('[data-s116m]').forEach(b=>b.onclick=()=>{const st=st116(),k=b.dataset.s116m;if(st.done[k])delete st.done[k];else st.done[k]=1;sv116(st);c.remove();put116()})}
{const _d=vDashboard;vDashboard=function(){const r=_d.apply(this,arguments);try{put116()}catch(e){}return r}}
/* the projects page brings the hidden card back */
{const _p=vProjects74;vProjects74=function(){const r=_p.apply(this,arguments);setTimeout(()=>{const st=st116();if(!st.hide||$('#s116back'))return;const box=$('#p74Box')||$('.nv-ph');if(!box)return;
  box.insertAdjacentHTML('beforebegin',`<div class="alert alert-light border small d-flex align-items-center gap-2" id="s116back">🚀 خطوات تجهيز المشروع مخفية من لوحة التحكم.<button type="button" class="btn btn-sm btn-outline-primary ms-auto">إظهارها</button></div>`);
  $('#s116back button').onclick=()=>{const s=st116();s.hide=false;sv116(s);go('#admin')}},300);return r}}
</script>
