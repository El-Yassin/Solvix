<style id="nv-nv117-css">
/* page name in the admin top bar on phones (the «لوحة التحكم» link is hidden there) */
.nv117-t{font-weight:800;color:#0f172a;font-size:.95rem;max-width:46vw;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;align-self:center;padding-inline:4px}
[data-bs-theme=dark] .nv117-t{color:#e2e8f0}
@media (max-width:767.98px){.app-header .navbar-nav:has(.nv117-t){flex:1 1 auto;min-width:0;overflow:hidden}.nv117-t{flex:1 1 auto;min-width:0;max-width:none}}
/* the data tables become cards on phones (button «📋 جدول» brings the table back) */
.nv117-sw{display:none}
@media (max-width:640px){
 .nv117-sw{display:inline-flex}
 .nvt.nv117c .nvt-wrap{max-height:none;overflow:visible}
 .nvt.nv117c table{min-width:0!important;table-layout:auto}
 .nvt.nv117c thead{display:none}
 .nvt.nv117c tbody{display:block}
 .nvt.nv117c tbody tr{display:block;border:1px solid #e2e8f0;border-radius:12px;margin:8px 10px;padding:8px 12px;background:var(--bs-body-bg,#fff);box-shadow:0 1px 2px rgba(15,23,42,.04)}
 .nvt.nv117c tbody tr.sel{border-color:#93c5fd;background:#eff6ff}
 .nvt.nv117c tbody td{display:flex;align-items:flex-start;justify-content:space-between;gap:12px;border:0!important;padding:5px 0!important;width:auto!important;text-align:start!important;white-space:normal!important;overflow-wrap:anywhere}
 .nvt.nv117c tbody td::before{content:attr(data-l);flex:none;max-width:42%;color:#64748b;font-size:.78rem;font-weight:600}
 .nvt.nv117c tbody td:first-child{justify-content:flex-start}.nvt.nv117c tbody td:first-child::before{content:none}
 .nvt.nv117c tbody td:last-child{justify-content:flex-end;border-top:1px dashed #e2e8f0!important;margin-top:4px;padding-top:8px!important}.nvt.nv117c tbody td:last-child::before{content:none}
 .nvt.nv117c tbody tr.nvt-g{border:0;box-shadow:none;background:transparent;padding:4px 10px}.nvt.nv117c tbody tr.nvt-g td{display:block;border:0!important}.nvt.nv117c tbody tr.nvt-g td::before{content:none}
 .nvt.nv117c tbody td[colspan]{display:block}.nvt.nv117c tbody td[colspan]::before{content:none}
}
/* the platform owner's view of a client's journey */
.j117{margin-bottom:14px}.j117 h4{font-size:.95rem;font-weight:800;margin:0 0 6px}
</style>
<script id="nv-nv117">
/* NV117 — UX phase 2: the data tables (nvTable) as cards on phones, the page name in the top bar on phones,
   a tooltip with the full name on every sidebar item, and the client journey stepper on the owner's page. */
const tbl117=()=>{try{return localStorage.getItem('nv117_tbl')==='t'}catch(e){return false}};
function cards117(){const card=!tbl117();
  for(const box of document.querySelectorAll('.nvt')){const tb=box.querySelector('tbody[data-nvt="body"]');if(!tb)continue;box.classList.toggle('nv117c',card);
    const H=[...box.querySelectorAll('thead tr:first-child th')].map(th=>th.textContent.trim());
    for(const tr of tb.children){if(tr.classList.contains('nvt-g'))continue;[...tr.children].forEach((td,i)=>{if(td.dataset.l===undefined)td.dataset.l=H[i]||''})}
    const hd=box.querySelector('.card-header');if(hd&&!hd.querySelector('.nv117-sw')){hd.insertAdjacentHTML('beforeend',`<button type="button" class="btn btn-sm btn-outline-secondary nv117-sw" data-nv117sw>${card?'📋 جدول':'🗂️ بطاقات'}</button>`)}
    const b=hd&&hd.querySelector('.nv117-sw');if(b)b.textContent=card?'📋 جدول':'🗂️ بطاقات'}}
document.addEventListener('click',e=>{if(!e.target.closest('[data-nv117sw]'))return;try{localStorage.setItem('nv117_tbl',tbl117()?'c':'t')}catch(x){}cards117()});
{let tm=0;new MutationObserver(()=>{if(tm)return;tm=setTimeout(()=>{tm=0;try{cards117()}catch(e){}},80)}).observe(document.documentElement,{childList:true,subtree:true})}
/* top bar title + sidebar tooltips */
{const _s=adminShell;adminShell=function(active,title){const r=_s.apply(this,arguments);try{const ul=document.querySelector('.app-header .navbar-nav');if(ul&&!ul.querySelector('.nv117-t'))ul.insertAdjacentHTML('beforeend',`<li class="nav-item d-md-none nv117-t" data-nv117t>${esc(String(title||'').replace(/<[^>]*>/g,''))}</li>`)}catch(e){}return r}}
{const _n=navItem;navItem=function(href,icon,label){const h=_n.apply(this,arguments);if(!h)return h;const t=String(label||'').replace(/<[^>]*>/g,'').trim();return t?h.replace('<a ',`<a title="${esc(t)}" `):h}}
/* the client's journey: contract → invoice → project ready → owner signed in → work started */
async function journey117(c){const d=x=>x?String(x).slice(0,10):'';const S=[];let ct=null,inv=null,T=null;
  try{ct=await ct76Rpc('nv_contracts_list',{p_client:c.id})}catch(e){}
  try{const b=await b78Rpc('nv_billing_list');inv=((b&&b.invoices)||[]).filter(i=>i.client_id===c.id&&i.kind!=='credit')}catch(e){}
  if(c.provisioned_at||c.remote_user_id){try{T=await clientAction('team',{client_id:c.id})}catch(e){}}
  const acc=(ct||[]).filter(x=>x.status==='accepted').sort((a,b)=>String(b.accepted_at).localeCompare(String(a.accepted_at)))[0],sent=(ct||[]).find(x=>x.status==='sent');
  const paid=(inv||[]).find(i=>i.status==='paid'),open=(inv||[]).find(i=>i.status!=='paid'&&i.status!=='credited');
  const own=T&&(T.users||[]).find(u=>u.owner),u=c.usage||{};const work=+(u.assets||u.assets_30||0)>0||!!u.last_asset;
  S.push({id:'c',name:'العميل',k:'done',none:d(c.created_at)});
  S.push({id:'ct',name:'العقد',k:acc?'done':sent?'cur':ct===null?'next':'cur',none:acc?'مقبول '+d(acc.accepted_at):sent?'أُرسل وينتظر القبول':ct===null?'—':'لا يوجد عقد بعد'});
  S.push({id:'inv',name:'الفاتورة',k:paid?'done':open?'cur':'next',none:paid?'مدفوعة':open?'صدرت وتنتظر الدفع':inv===null?'—':'لم تصدر بعد'});
  S.push({id:'pr',name:'تجهيز المشروع',k:c.provisioned_at?'done':'next',none:c.provisioned_at?d(c.provisioned_at):'لم يُجهَّز'});
  S.push({id:'in',name:'أول دخول للمالك',k:own&&own.last_sign_in?'done':c.provisioned_at?'cur':'next',none:own&&own.last_sign_in?d(own.last_sign_in):c.provisioned_at?'لم يدخل بعد':'—'});
  S.push({id:'w',name:'بدء العمل',k:work?'done':own&&own.last_sign_in?'cur':'next',none:work?'يُسجَّل حصر':'لا أصول مسجّلة بعد'});
  const first=S.findIndex(s=>s.k!=='done');if(first>=0)S.forEach((s,i)=>{if(i>first&&s.k==='cur')s.k='next'});
  return S}
if(typeof acc110==='function'){const _a=acc110;acc110=async function(c,box){const r=await _a.apply(this,arguments);try{if(!document.body.contains(box)||box.querySelector('.j117'))return r;
  box.insertAdjacentHTML('afterbegin',`<div class="card j117"><div class="card-body"><h4>🧭 رحلة العميل</h4><div data-j117>${skel(60)}</div></div></div>`);
  const S=await journey117(c),el=box.querySelector('[data-j117]');if(!el)return r;const n=S.filter(s=>s.k==='done').length;
  el.innerHTML=step111(S.map(s=>({...s,people:[]})),`data-kpi="j117" data-val="${n},${S.length}"`)}catch(e){}return r}}
</script>
