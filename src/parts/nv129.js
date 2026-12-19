<style id="nv-nv129">
/* NV129: steps bar on the request page */
.lp58 .rq126h>[data-st129]{grid-column:1/-1;min-width:0}
.lp58 .st129{display:flex;margin:16px 0 6px;padding:0;list-style:none}
.lp58 .st129 li,.lp58 .st129 li.done{flex:1;min-width:0;position:relative;background:none;border:0;box-shadow:none;padding:0;border-radius:0;text-align:center;color:inherit}
.lp58 .st129 li::before{content:"";position:absolute;top:16px;inset-inline-start:50%;width:100%;height:3px;background:#e2e8f0;z-index:0}
.lp58 .st129 li:last-child::before{display:none}
.lp58 .st129 li.done::before{background:#10b981}
.lp58 .st129 a{position:relative;z-index:1;display:flex;flex-direction:column;align-items:center;gap:7px;text-decoration:none;color:#64748b;font-size:13px;font-weight:700;line-height:1.35;padding:0 4px}
.lp58 .st129 a i{font-style:normal;width:34px;height:34px;border-radius:50%;display:grid;place-items:center;background:#fff;border:2px solid #cbd5e1;color:#64748b;font-size:14px;font-weight:800;flex:none}
.lp58 .st129 li.done a{color:#047857}.lp58 .st129 li.done a i{background:#10b981;border-color:#10b981;color:#fff}
.lp58 .st129 li.now a{color:#1d4ed8}.lp58 .st129 li.now a i{background:linear-gradient(135deg,#0ea5e9,#2563eb,#7c3aed);border-color:transparent;color:#fff;box-shadow:0 0 0 5px #dbeafe}
.lp58 .st129 a:hover i{transform:scale(1.06)}
.lp58 .nx129{margin-top:12px;font-size:14px;color:#1e3a8a;background:#eff6ff;border:1px solid #bfdbfe;border-radius:12px;padding:10px 14px}
.lp58 .nx129 a{font-weight:800}
/* NV129: calculator — on narrow screens the price comes before the request form; the reports list uses a full row */
@media(max-width:900px){.lp58 .pc125{display:flex;flex-direction:column}.lp58 .pc125>div:first-child{display:contents}
 .lp58 .pc125 #pc125Steps{order:1}.lp58 .pc125 #pc125Box{order:2;position:static}.lp58 .pc125 #pc125Req{order:3}}
@media(max-width:600px){.lp58 .pc125 .nums>div:has(> select#pc_reports){grid-column:1/-1}.lp58 .st129 a{font-size:11px;padding:0 1px}.lp58 .st129 a i{width:28px;height:28px;font-size:12px}.lp58 .st129 li::before{top:13px}}
/* NV129: readable date under every date box */
.d129{display:block;font-size:12px;color:#475569;margin-top:3px;font-weight:600}
</style>
<script id="nv-nv129">
/* NV129 — UX fixes after the customer-interface review.
   (1) Steps bar on the request page: data → files → quotation → order & payment → workspace, with the next action.
   (2) A readable Arabic date under date boxes (the browser may show mm/dd/yyyy). */
const ST129=[
  ['data','بيانات مشروعك','#pc125Steps'],
  ['files','الملفات','#rq126T'],
  ['quote','عرض السعر','#rq127'],
  ['pay','الطلب والدفع','#rq127'],
  ['space','تجهيز المساحة','#rq127']];
function st129State(){const pg=typeof PC126!=='undefined'&&PC126.page;if(!pg)return null;const st=pg.status;if(['lost','cancelled'].includes(st))return null;
  const d=typeof PC127!=='undefined'&&PC127.deal,sp=typeof SP128!=='undefined'&&SP128.v;
  const done={data:true,files:!pg.need||pg.good>=pg.need,quote:!!(d&&d.quote)||['ordered','paid','won'].includes(st),pay:['paid','won'].includes(st),space:!!(sp&&sp.ready)};
  const now=(ST129.find(s=>!done[s[0]])||[])[0]||'';return {done,now}}
const NX129={files:'نزّل القوالب المطلوبة وعبّئها ثم ارفعها',quote:'أصدر عرض السعر الرسمي',pay:'أكّد الطلب وادفع',space:'نجهّز مساحتك — يصلك بريد ببيانات الدخول'};
function st129Draw(){const h=document.querySelector('.lp58 .rq126h');if(!h)return;const S=st129State();const old=h.querySelector('[data-st129]');
  if(!S){old&&old.remove();return}
  const key=ST129.map(s=>S.done[s[0]]?1:0).join('')+S.now;if(old&&old.dataset.st129===key)return;
  const html=`<div data-st129="${key}"><ol class="st129" aria-label="مراحل الطلب">${ST129.map(([k,l,t],i)=>`<li class="${S.done[k]?'done':k===S.now?'now':''}" data-s129="${k}"><a href="${t}" data-st129go="${t}"${k===S.now?' aria-current="step"':''}><i>${S.done[k]?'✓':i+1}</i>${l}</a></li>`).join('')}</ol>
   ${S.now?`<div class="nx129" data-nx129="${S.now}">➡️ الخطوة التالية: <a href="${ST129.find(s=>s[0]===S.now)[2]}" data-st129go="${ST129.find(s=>s[0]===S.now)[2]}">${NX129[S.now]||''}</a></div>`:`<div class="nx129" data-nx129="">🎉 اكتملت كل المراحل.</div>`}</div>`;
  if(old)old.outerHTML=html;else h.insertAdjacentHTML('beforeend',html)}
document.addEventListener('click',e=>{const a=e.target.closest('[data-st129go]');if(!a)return;e.preventDefault();const t=document.querySelector(a.dataset.st129go);
  if(t)t.scrollIntoView({behavior:'smooth',block:'start'})});
/* readable date */
function d129Fmt(v){if(!/^\d{4}-\d{2}-\d{2}$/.test(v||''))return '';const d=new Date(v+'T12:00:00');return isNaN(d)?'':d.toLocaleDateString('ar-SA-u-ca-gregory',{weekday:'long',day:'numeric',month:'long',year:'numeric'})}
function d129One(inp){if(inp.closest('table'))return;let s=inp.nextElementSibling;if(!(s&&s.classList.contains('d129'))){s=document.createElement('small');s.className='d129';s.setAttribute('aria-hidden','true');inp.after(s)}
  const t=d129Fmt(inp.value);if(s.textContent!==t)s.textContent=t}
document.addEventListener('input',e=>{if(e.target.matches&&e.target.matches('input[type=date]'))d129One(e.target)},true);
document.addEventListener('change',e=>{if(e.target.matches&&e.target.matches('input[type=date]'))d129One(e.target)},true);
let T129=0;function run129(){T129=0;try{st129Draw()}catch(e){}try{document.querySelectorAll('input[type=date]').forEach(x=>{if(!x.closest('table')&&!(x.nextElementSibling&&x.nextElementSibling.classList.contains('d129')))d129One(x)})}catch(e){}}
new MutationObserver(()=>{if(!T129)T129=setTimeout(run129,120)}).observe(document.documentElement,{childList:true,subtree:true});
</script>
