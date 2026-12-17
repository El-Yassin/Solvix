<style id="nv-nv75">
.d75-k{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:10px;margin-bottom:14px}
.d75-k button{all:unset;cursor:pointer;background:var(--bs-body-bg);border:1px solid var(--bs-border-color);border-radius:12px;padding:10px 12px;display:block}
.d75-k button.on{border-color:#2563eb;box-shadow:0 0 0 2px rgba(37,99,235,.18)}
.d75-k span{display:block;font-size:.76rem;color:var(--bs-secondary-color)}.d75-k b{font-size:1.35rem;font-variant-numeric:tabular-nums}
.d75-k .r b{color:#d03b3b}.d75-k .y b{color:#b7791f}
.d75-t{font-size:.84rem}.d75-t td,.d75-t th{vertical-align:middle;white-space:nowrap}.d75-t td.nm{white-space:normal;min-width:160px}
.d75-u{min-width:92px}.d75-u .v{font-variant-numeric:tabular-nums}.d75-u .bar{height:5px;border-radius:3px;background:var(--bs-tertiary-bg);overflow:hidden;margin-top:2px}.d75-u .bar i{display:block;height:100%}
.d75-f{display:inline-block;font-size:.72rem;border-radius:999px;padding:1px 8px;margin:1px;font-weight:700}
.d75-f.r{background:#fde2e2;color:#b42318}.d75-f.y{background:#fef3c7;color:#92400e}.d75-f.g{background:#dcfce7;color:#15803d}.d75-f.s{background:#e2e8f0;color:#475569}
.d75-m{display:flex;flex-wrap:wrap;gap:6px 14px}.d75-m label{display:flex;gap:6px;align-items:center;font-size:.88rem}
</style>
<script id="nv-nv75">
/* NV75 — phase 2: parts of the platform per client and the owner's dashboard of every client sold.
   modOn(k) (core.js) follows nv_subscription.modules; a part that is off loses its sidebar item and its page shows «غير مشمول في اشتراكك»,
   and the server refuses its writes (migration 057: ai, recon, projects). The provider's clients page gets the dashboard (usage pulled by
   client-manager action «usage» from each client database: counts only), the project limit and the parts picker. */
const MOD75_NAV={'#admin/live':'live','#admin/reports':'reports','#admin/analytics':'analytics','#admin/map':'map','#admin/projects':'projects'};
{const _ni=navItem;navItem=function(href){const k=MOD75_NAV[href];return k&&!modOn(k)?'':_ni.apply(this,arguments)}}
function modOff75(k,active){adminShell(active||k,MOD75[k],emptyBox('bi-lock',`«${MOD75[k]}» غير مشمول في اشتراككم`,'هذا الجزء من المنصة غير مفعّل لهذا الحساب. اطلب إضافته من صفحة «الاشتراك والاستخدام» أو من مزوّد الخدمة.',`<a class="btn btn-primary" href="#admin/subscription">الاشتراك والاستخدام</a>`))}
for(const [fn,k,act] of [['vLive56','live'],['vReports68','reports'],['vAnalytics41','analytics'],['vMap48','map'],['vProjects74','projects']]){
  const f=window[fn];if(typeof f!=='function')continue;window[fn]=function(){if(!modOn(k))return modOff75(k,act);return f.apply(this,arguments)}}
{const _r=window.vRecon66;if(_r)window.vRecon66=function(){if(!modOn('recon'))return modOff75('recon','inventory44');return _r.apply(this,arguments)}}
{const _i=window.vInventory44;if(_i)window.vInventory44=async function(){const r=await _i.apply(this,arguments);if(!modOn('recon'))document.querySelectorAll('#l44-new-recon').forEach(b=>b.remove());return r}}
{const _sw=p74Switch;p74Switch=function(){return modOn('projects')?_sw.apply(this,arguments):''}}
{const _cur=P74.cur;P74.cur=function(){return modOn('projects')?_cur.call(this):''}}
/* «الاشتراك والاستخدام» lists the parts the client has */
{const _vs=vSubscription;vSubscription=async function(){await _vs.apply(this,arguments);const box=$('#subBox');if(!box||!Cloud.sub)return;const m=Cloud.sub.modules;
  box.insertAdjacentHTML('beforeend',`<div class="card mt-3" data-kpi="mods75" data-val="${Object.keys(MOD75).filter(modOn).join(',')}"><div class="card-header"><h3 class="card-title">أجزاء المنصة في اشتراككم</h3></div><div class="card-body d-flex flex-wrap gap-2">${Object.entries(MOD75).map(([k,l])=>`<span class="d75-f ${modOn(k)?'g':'s'}">${modOn(k)?'✓':'—'} ${esc(l)}</span>`).join('')}${m?'':'<span class="small text-muted ms-2">(كل الأجزاء مفعّلة)</span>'}</div></div>`)}}

/* ---------- provider: the owner's dashboard of all clients ---------- */
const D75={f:'all',q:''};
function d75Use(c){const u=c.usage||{},s=u.sub||{};const lim=k=>c['max_'+k]??s['max_'+k]??null;
  return ['schools','assets','field','staff','projects'].map(k=>({k,used:+(u[k]||0),max:lim(k),none:!c.usage}))}
function d75Flags(c){const out=[],now=Date.now(),end=c.ends_at?new Date(c.ends_at).getTime():null,g=(+c.grace_days||0)*864e5,u=c.usage||{};
  if(c.status!=='active')out.push(['s','لم يكتمل التجهيز','setup']);
  if(end&&now>end+g)out.push(['r','منتهٍ','expired']);else if(end&&now>end)out.push(['y','فترة سماح','expired']);else if(end&&end-now<=30*864e5)out.push(['y',`ينتهي خلال ${Math.max(0,Math.ceil((end-now)/864e5))} يوماً`,'expiring']);
  const near=d75Use(c).filter(x=>x.max&&x.used/x.max>=.85);if(near.length)out.push([near.some(x=>x.used>=x.max)?'r':'y','قرب الحد: '+near.map(x=>LIM_L[x.k]).join('، '),'near']);
  const last=[u.last_asset,u.last_seen].filter(Boolean).map(x=>new Date(x).getTime());if(c.status==='active'&&c.usage&&(!last.length||now-Math.max(...last)>14*864e5))out.push(['y','بلا نشاط 14 يوماً','idle']);
  if(c.usage_error||c.last_error||c.reminder_error)out.push(['r','خطأ اتصال','error']);
  return out}
function d75Ago(x){if(!x)return '—';const d=Math.floor((Date.now()-new Date(x).getTime())/864e5);return d<=0?'اليوم':d===1?'أمس':`منذ ${nf(d)} يوماً`}
function dash75(list){const F=list.map(c=>({c,fl:d75Flags(c)})),has=k=>x=>x.fl.some(f=>f[2]===k);
  const K=[['all','العملاء',()=>true,''],['active','نشطون',x=>x.c.status==='active'&&!x.fl.some(f=>f[2]==='expired'),''],['expiring','ينتهي خلال 30 يوماً',has('expiring'),'y'],['expired','منتهٍ / سماح',has('expired'),'r'],['near','قرب حد الباقة',has('near'),'y'],['idle','بلا نشاط 14 يوماً',has('idle'),'y'],['error','أخطاء اتصال',has('error'),'r']];
  const tot=k=>list.reduce((a,c)=>a+(+((c.usage||{})[k])||0),0),pick=K.find(x=>x[0]===D75.f)||K[0],q=D75.q.trim().toLowerCase();
  const rows=F.filter(pick[2]).filter(x=>!q||[x.c.name,x.c.contact_name,x.c.email].join(' ').toLowerCase().includes(q));
  const ucell=x=>{if(x.none)return `<td class="d75-u text-muted">—${x.max!=null?` / ${nf(x.max)}`:''}</td>`;const pc=x.max?Math.min(100,Math.round(x.used/x.max*100)):0,tone=!x.max?'#2a78d6':pc>=100?'#d03b3b':pc>=85?'#eda100':'#0ca30c';
    return `<td class="d75-u"><div class="v">${nf(x.used)}${x.max!=null?` <span class="text-muted">/ ${nf(x.max)}</span>`:''}</div>${x.max?`<div class="bar"><i style="width:${pc}%;background:${tone}"></i></div>`:''}</td>`};
  const mods=c=>c.modules?Object.keys(MOD75).filter(k=>c.modules[k]).length+' / '+Object.keys(MOD75).length:'كلها';
  const last=[...list].map(c=>c.usage_at).filter(Boolean).sort().pop();
  return `<div class="card mb-4" id="d75"><div class="card-header d-flex flex-wrap gap-2 align-items-center"><h3 class="card-title mb-0">لوحة المالك — كل العملاء</h3>
   <span class="small text-muted">آخر تحديث للاستخدام: ${last?esc(d75Ago(last)):'لم يُحدَّث بعد'}</span>
   <button type="button" class="btn btn-sm btn-outline-primary ms-auto" id="d75Refresh"><i class="bi bi-arrow-repeat me-1"></i>تحديث الاستخدام من قواعد العملاء</button></div><div class="card-body">
   <div class="d75-k" data-kpi="owner75" data-val="${K.map(k=>F.filter(k[2]).length).join(',')}">${K.map(([k,l,fn,t])=>`<button type="button" class="${t} ${D75.f===k?'on':''}" data-d75f="${k}"><span>${l}</span><b>${nf(F.filter(fn).length)}</b></button>`).join('')}
    <button type="button" disabled><span>مبانٍ لدى العملاء</span><b>${nf(tot('schools'))}</b></button><button type="button" disabled><span>أصول محصورة</span><b>${nf(tot('assets'))}</b></button><button type="button" disabled><span>أصول آخر 30 يوماً</span><b>${nf(tot('assets_30'))}</b></button></div>
   <div class="d-flex gap-2 mb-2"><input class="form-control form-control-sm" style="max-width:260px" id="d75Q" placeholder="بحث بالاسم أو البريد" value="${esc(D75.q)}"><span class="small text-muted align-self-center">${nf(rows.length)} من ${nf(list.length)}</span></div>
   <div class="table-responsive"><table class="table table-sm table-hover d75-t" id="d75T"><thead><tr><th>العميل</th><th>الباقة</th><th>ينتهي</th><th>المباني</th><th>الأصول</th><th>المشرفون</th><th>الإدارة</th><th>المشاريع</th><th>أصول 30 يوماً</th><th>نشطون 7 أيام</th><th>آخر نشاط</th><th>الأجزاء</th><th>تنبيهات</th></tr></thead><tbody>
   ${rows.map(({c,fl})=>{const u=c.usage||{},la=[u.last_asset,u.last_seen].filter(Boolean).sort().pop();return `<tr data-d75row="${esc(c.id)}"><td class="nm"><b>${esc(c.name)}</b><div class="small text-muted" dir="ltr">${esc(c.email)}</div></td><td>${esc(PLAN_L[c.plan]||c.plan||'—')}</td>
    <td>${c.ends_at?esc(fmtYmd(c.ends_at)):'—'}</td>${d75Use(c).map(ucell).join('')}<td class="num">${c.usage?nf(+u.assets_30||0):'—'}</td><td class="num">${c.usage?nf(+u.active_7||0):'—'}</td><td>${c.usage?esc(d75Ago(la)):'—'}</td><td>${esc(mods(c))}</td>
    <td>${fl.map(f=>`<span class="d75-f ${f[0]}" ${f[2]==='error'?`title="${esc(c.usage_error||c.last_error||c.reminder_error||'')}"`:''}>${esc(f[1])}</span>`).join('')||'<span class="d75-f g">سليم</span>'}</td></tr>`}).join('')||`<tr><td colspan="13" class="text-center text-muted py-3">لا يوجد عملاء في هذا التصنيف.</td></tr>`}</tbody></table></div>
   <p class="small text-muted mb-0">الأرقام تُقرأ من قاعدة كل عميل بمفتاحه المشفّر على الخادم (أعداد فقط، دون أسماء أو بيانات تشغيلية)، وتتحدث تلقائياً مع فحص التذكيرات المجدول.</p></div></div>`}
function bindDash75(list){const re=()=>{const d=$('#d75');if(d){d.outerHTML=dash75(list);bindDash75(list)}};
  $$('[data-d75f]').forEach(b=>b.onclick=()=>{D75.f=b.dataset.d75f;re()});
  const q=$('#d75Q');if(q)q.oninput=()=>{D75.q=q.value;const pos=q.selectionStart;re();const n=$('#d75Q');n.focus();n.setSelectionRange(pos,pos)};
  $$('[data-d75row]').forEach(r=>{r.title='اضغط لفتح صفحة المالك';r.onclick=e=>{if(e.target.closest('a,button,input,select'))return;go('#admin/clients/'+r.dataset.d75row)}});
  const rb=$('#d75Refresh');if(rb)rb.onclick=async()=>{rb.disabled=true;try{const r=await clientAction('usage');const bad=(r.results||[]).filter(x=>x.error).length;toast(`تم تحديث ${nf(r.checked)} عميل${bad?` — تعذّر ${nf(bad)}`:''}.`,5000);vClients()}catch(e){toast(e.message,8000);rb.disabled=false}}}
</script>
