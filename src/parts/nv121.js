<style id="nv-nv121">
.n121{border:1px solid #e2e8f0;border-radius:14px;background:#fff;padding:12px 14px;margin-bottom:16px;position:relative;overflow:hidden}
.n121:before{content:"";position:absolute;inset:0 0 auto 0;height:3px;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
.n121 h4{font-size:1rem;margin:0 0 8px;font-weight:700}
.n121 ul{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:8px}
.n121 li a{display:flex;align-items:center;gap:10px;border:1px solid #e2e8f0;border-radius:10px;padding:8px 10px;text-decoration:none;color:inherit;height:100%}
.n121 li a:hover{border-color:#2563eb;background:#f8fafc}.n121 li b{font-size:1.15rem;min-width:34px;text-align:center;font-variant-numeric:tabular-nums}
.n121 li.r b{color:#b91c1c}.n121 li.y b{color:#b45309}.n121 li.b b{color:#1d4ed8}.n121 li span{font-size:.85rem;line-height:1.35}
.n121 .ok{color:#15803d;font-weight:600}
[data-bs-theme=dark] .n121{background:transparent}[data-bs-theme=dark] .n121 li a:hover{background:#1e293b}
.p121{background:#eff6ff;border:1px solid #bfdbfe;border-radius:12px;padding:10px 12px;margin-bottom:16px}
.p121 h3{font-size:.95rem;font-weight:700;margin:0 0 6px}.p121 .l{display:flex;flex-wrap:wrap;gap:6px}
.p121 button{border:1px solid #93c5fd;background:#fff;border-radius:10px;padding:5px 10px;font-size:.85rem;text-align:start}
.p121 button small{display:block;color:#64748b;font-size:.72rem}.p121 button.now{border-color:#2563eb;box-shadow:0 0 0 2px #bfdbfe}
</style>
<script id="nv-nv121">
/* NV121 — UX phase 3.
   (1) the admin sidebar opens by job title the first time (only while nv72_nav was never saved; the person's own folding wins after);
   (2) the field «اختر المبنى» page lists the assessor's buildings from the survey plan first (F99), one tap selects;
   (3) «⏭️ الإجراء التالي» on the dashboard once «ابدأ هنا» is done or hidden: what waits now, each a link. */
const NAV121={sysadmin:['prep','deliver'],owner:['sys','plat'],manager:['sys','plat'],coordinator:['deliver','sys','plat'],supervisor:['prep','deliver','sys','plat'],
  leader:['prep','deliver','sys','plat'],auditor:['prep','deliver','sys','plat'],reader:['prep','work','sys','plat'],client:['prep','work','sys','plat'],owner_rep:['prep','work','sys','plat'],consultant_rep:['prep','work','sys','plat']};
function nav121(){try{if(localStorage.getItem('nv72_nav')!=null)return;const r=staffRole();if(!r)return;const L=NAV121[r];if(!L)return;
  /* a platform owner keeps the sales group open */ lsSet('nv72_nav',(typeof platOn==='function'&&platOn())?L.filter(k=>k!=='plat'):L);localStorage.setItem('nv121_nav',r)}catch(e){}}
{const _s=adminShell;adminShell=function(){nav121();return _s.apply(this,arguments)}}

/* (2) planned buildings first */
function plan121(){if(typeof F99==='undefined')return [];const now=new Date().toISOString().slice(0,10),seen=new Set(),out=[];
  for(const r of F99.rows().slice().sort((a,b)=>String(a.start_on||'9999').localeCompare(String(b.start_on||'9999')))){if(seen.has(r.school_id))continue;seen.add(r.school_id);
    const s=get('schools',r.school_id);if(!s||s.completed_at||(typeof fieldOpen74==='function'&&!fieldOpen74(s)))continue;
    out.push({s,r,now:(!r.start_on||r.start_on<=now)&&(!r.end_on||r.end_on>=now),late:!!(r.end_on&&r.end_on<now)})}return out}
async function pick121(s){const q=$('#q'),fa=$('#favail'),fc=$('#fcity'),fd=$('#fdist');if(!q)return;if(fc)fc.value='';if(fd)fd.value='';
  const tryOne=async()=>{q.value=s.ident||s.moe||s.name;q.dispatchEvent(new Event('input',{bubbles:true}));await new Promise(r=>setTimeout(r,420));
    const li=[...document.querySelectorAll('#res [data-i]')].find(x=>x.querySelector('.font-bold')&&x.querySelector('.font-bold').textContent.trim()===String(s.name).trim());if(li){li.click();return true}return false};
  if(await tryOne())return;if(fa&&fa.checked){fa.checked=false;fa.dispatchEvent(new Event('change'));if(await tryOne())return}
  toast(tx('تعذّر اختيار المبنى — ابحث عنه بالاسم.','Could not select the building — search by name.'),5000)}
function deco121(){const box=$('#screen-school .relative.mb-8');if(!box||$('#p121'))return;const L=plan121();if(!L.length)return;
  box.insertAdjacentHTML('beforebegin',`<div class="p121" id="p121" data-kpi="p121" data-val="${L.length}"><h3>📋 ${tx('مبانيك في خطة الحصر','Your planned buildings')}</h3><div class="l">${L.slice(0,12).map(x=>`<button type="button" class="${x.now?'now':''}" data-p121="${esc(x.s.id)}"><b>${esc(x.s.name)}</b><small>${esc(x.s.ident||x.s.moe||'')}${x.r.start_on?' · '+esc(x.r.start_on)+(x.r.end_on?' → '+esc(x.r.end_on):''):''}${x.late?' · '+tx('متأخر','late'):''}</small></button>`).join('')}</div>
   ${L.length>12?`<small class="text-gray-500">${tx('و','and')} ${nf(L.length-12)} ${tx('مبانٍ أخرى — ابحث عنها بالأسفل','more — search below')}</small>`:''}</div>`);
  $$('[data-p121]').forEach(b=>b.onclick=()=>pick121(get('schools',b.dataset.p121)))}
{const _v=vSchool;vSchool=function(){const r=_v.apply(this,arguments);try{deco121();if(typeof F99!=='undefined'&&!$('#p121'))F99.pull().then(()=>{if($('#screen-school'))deco121()})}catch(e){}return r}}

/* (3) the next action */
function next121(){if(!(can('edit')||can('review')||can('settings')))return null;const a=typeof nav73==='function'?nav73():{},sch=P74.sch().filter(s=>(s.status||'active')!=='inactive'),C=P74.coll();
  const ret=C.filter(c=>c.review_status==='returned'&&c.submitted_at).length,started=new Set(C.filter(c=>c.submitted_at).map(c=>c.school_id));
  const prog=sch.filter(s=>!s.completed_at&&started.has(s.id)).length,idle=sch.filter(s=>!s.completed_at&&!started.has(s.id)).length;
  return [
   a.review>0&&a.review<999&&['r','#admin/review',a.review,'صورة بانتظار مراجعتك'],
   ret&&['y','#admin/review',ret,'أصل أُعيد للمُقيِّم ولم يُصحَّح بعد'],
   a.labels&&['y','#admin/review?st=nolabel',a.labels,'ملصق طُبع ولم يتأكد لصقه'],
   a.conflicts&&['r','#admin/conflicts',a.conflicts,'تعارض مزامنة يحتاج قراراً'],
   a.missing&&['y','#admin/schools?missing=1',a.missing,'مبنى ينقصه بيانات مطلوبة'],
   prog&&['b','#admin/schools',prog,'مبنى قيد الحصر'],
   idle&&['b','#admin/survey',idle,'مبنى لم يبدأ حصره — راجع خطة الحصر'],
   ['b','#admin/approvals',null,'الاعتمادات المسندة إليك']].filter(Boolean)}
function put121(){if(!/^admin\/?$/.test(routePath())||$('#s116')||$('#n121'))return;const h=$('.nv-ph');if(!h)return;const L=next121();if(!L)return;
  const urgent=L.filter(x=>x[2]);
  h.insertAdjacentHTML('afterend',`<div class="n121" id="n121" data-kpi="n121" data-val="${urgent.map(x=>x[1].replace('#admin/','')+':'+x[2]).join(',')}"><h4>⏭️ الإجراء التالي</h4>
   ${urgent.length?'':'<p class="ok mb-2">✅ لا يوجد شيء عاجل الآن.</p>'}<ul>${L.map(([t,href,n,lab])=>`<li class="${t}"><a href="${href}">${n!=null?`<b>${nf(n)}</b>`:'<b>📥</b>'}<span>${esc(lab)}</span></a></li>`).join('')}</ul></div>`)}
{const _d=vDashboard;vDashboard=function(){const r=_d.apply(this,arguments);try{setTimeout(put121,0)}catch(e){}return r}}
</script>
