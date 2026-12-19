<style id="nv148-css">
#d148{position:fixed;inset:0;z-index:2100;background:#0f172a99;display:grid;place-items:center;padding:16px}
#d148 .bx{background:#fff;border-radius:16px;max-width:560px;width:100%;max-height:92vh;overflow:auto;padding:22px;direction:rtl;font-family:Cairo,Tahoma,sans-serif;color:#0f172a;box-shadow:0 20px 60px #0006}
#d148 h3{margin:0 0 6px;font-size:19px;color:#b91c1c}
#d148 .tie{display:flex;justify-content:space-between;border-bottom:1px solid #eef2f7;padding:6px 2px;font-size:14px}
#d148 .tie.bad b{color:#b91c1c}
#d148 .act{display:flex;gap:8px;flex-wrap:wrap;margin-top:14px}
#d148 label{font-weight:700;font-size:14px;margin-top:10px;display:block}
#d148 input{width:100%;font:inherit;border:1px solid #cbd5e1;border-radius:10px;padding:9px 12px;box-sizing:border-box}
#d148 .err{display:none;margin-top:10px;background:#fef2f2;border:1px solid #fecaca;border-radius:10px;padding:10px;font-size:14px;color:#991b1b}
.btn-del148{color:#b91c1c!important;border-color:#fca5a5!important}
.btn-del148:hover{background:#fef2f2!important}
</style>
<script id="nv148">
/* NV148: delete a project of the registry or an owner, with an explicit confirmation. The server refuses
   while data still hangs on it (buildings / assets in the owner database, price request, contracts accepted,
   invoices, payment plan, documents, or — for an owner — projects). */
const ERR148={'project linked to a price request':'المشروع مرتبط بطلب أسعار مدفوع؛ لا يُحذف.','project exists in the owner database':'المشروع موجود في قاعدة المالك؛ يُحذف من هناك أولاً.','reason required':'اكتب سبب الحذف (3 أحرف على الأقل).',
 'confirmation does not match':'اكتب كود المالك أو اسمه كما هو للتأكيد.','owner has projects':'للمالك مشاريع؛ احذفها أولاً.','owner has accepted contracts':'للمالك عقد مقبول؛ لا يُحذف (سجل قانوني).','owner has invoices':'للمالك فواتير؛ لا يُحذف (سجل ضريبي).',
 'owner has a payment plan':'للمالك خطة دفعات؛ احذفها أولاً من «الفواتير والمدفوعات».','owner has documents':'في ملف المالك مستندات مؤرشفة؛ لا يُحذف.','only the platform owner':'الحذف لمالك المنصة فقط.','client not found':'المالك غير موجود.','project not found':'المشروع غير موجود.'};
const err148=m=>{m=String(m||'');for(const k in ERR148)if(m.includes(k))return ERR148[k];return m};
function dlg148(title,body,okLabel,run){document.getElementById('d148')?.remove();
 const o=document.createElement('div');o.id='d148';o.innerHTML=`<div class="bx" role="dialog" aria-modal="true" aria-labelledby="d148t"><h3 id="d148t">${title}</h3>${body}<div class="err" id="d148e"></div><div class="act"><button class="btn btn-danger" id="d148go">${okLabel}</button><button class="btn btn-light" id="d148x">إلغاء</button></div></div>`;
 document.body.appendChild(o);const close=()=>o.remove();o.onclick=e=>{if(e.target===o)close()};o.querySelector('#d148x').onclick=close;o.addEventListener('keydown',e=>{if(e.key==='Escape')close()});
 o.querySelector('#d148go').onclick=async ev=>{const b=ev.currentTarget,er=o.querySelector('#d148e');er.style.display='none';b.disabled=true;
  try{await run(o);close()}catch(x){er.textContent=err148(x.message);er.style.display='block';b.disabled=false}};
 setTimeout(()=>o.querySelector('input')?.focus(),50);return o}
/* project */
async function del148Project(id){const r=(PP98.list||[]).find(x=>x.id===id);if(!r)return;const c=cl98(r.client_id)||{};const remote=!!(r.remote_id&&c.provisioned_at);
 dlg148('🗑️ حذف المشروع',`<p><b>${esc(r.name)}</b> <span dir="ltr" class="text-muted">${esc(r.code)}</span> — ${esc(c.name||'')}</p>
  <p class="small text-secondary">${remote?'سيُحذف من سجل المنصة ومن قاعدة المالك. لا يُحذف إذا كان فيه مبانٍ أو أصول هناك.':'سيُحذف من سجل المنصة (لم يُرسل إلى قاعدة المالك بعد).'} اتفاق المشروع وشعاراته تُحذف معه. لا يمكن التراجع.</p>
  <label for="d148r">سبب الحذف *</label><input id="d148r" maxlength="300" placeholder="مثال: أُنشئ بالخطأ">`,'حذف المشروع نهائياً',async o=>{
  const why=o.querySelector('#d148r').value.trim();if(why.length<3)throw Error('reason required');
  if(remote)await clientAction('project_delete',{client_id:r.client_id,project_id:r.id,reason:why});else await rpc98('nv_cproj_delete',{p_id:r.id,p_reason:why});
  PP98.list=PP98.list.filter(x=>x.id!==id);toast(`حُذف المشروع ${r.code}.`);if(location.hash.startsWith('#admin/pprojects/'))go('#admin/pprojects');else vPProj98()})}
/* owner */
async function del148Owner(id){let t;try{t=await rpc98('nv_client_ties',{p_id:id})}catch(e){toast(err148(e.message),7000);return}
 const n=k=>Number(t[k]||0),rows=[['projects','المشاريع',1],['contracts','عقود مقبولة',1],['invoices','الفواتير',1],['plan','خطة الدفعات',1],['files','المستندات المؤرشفة',1],['contracts_open','عقود لم تُقبل (تُحذف معه)',0],['requests','طلبات أسعار (تبقى وتُفك صلتها)',0]];
 const block=rows.some(([k,,b])=>b&&n(k)>0),key=t.code||t.name;
 dlg148('🗑️ حذف المالك',`<p><b>${esc(t.name)}</b> <span dir="ltr" class="text-muted">${esc(t.code||'')}</span></p>
  ${rows.map(([k,l,b])=>`<div class="tie ${b&&n(k)?'bad':''}"><span>${l}</span><b>${n(k)}</b></div>`).join('')}
  ${t.provisioned?`<p class="small mt-2" style="color:#9a3412">⚠️ لهذا المالك قاعدة بيانات مستقلة على Supabase (${esc(t.project_url||'')}). الحذف هنا يزيل المالك من المنصة فقط، ولا يحذف مشروعه في Supabase ولا حساباته؛ احذفه من لوحة Supabase إن أردت.</p>`:''}
  ${block?'<p class="small mt-2" style="color:#b91c1c">لا يمكن حذف المالك ما دامت الأرقام الحمراء أكبر من صفر.</p>':''}
  <label for="d148r">سبب الحذف *</label><input id="d148r" maxlength="300" placeholder="مثال: عميل تجريبي">
  <label for="d148c">للتأكيد اكتب كود المالك: <span dir="ltr">${esc(key)}</span></label><input id="d148c" dir="ltr" autocomplete="off">`,'حذف المالك نهائياً',async o=>{
  if(block)throw Error(n('projects')?'owner has projects':n('contracts')?'owner has accepted contracts':n('invoices')?'owner has invoices':n('plan')?'owner has a payment plan':'owner has documents');
  const why=o.querySelector('#d148r').value.trim();if(why.length<3)throw Error('reason required');
  await rpc98('nv_client_delete',{p_id:id,p_reason:why,p_confirm:o.querySelector('#d148c').value.trim()});
  toast(`حُذف المالك ${t.name}.`,6000);if(/^#admin\/clients\//.test(location.hash))go('#admin/clients');else if(typeof vClients==='function')vClients()})}
window.del148Project=del148Project;window.del148Owner=del148Owner;
/* buttons: projects list rows, project page, owner cards and owner profile (platform owner / team with edit) */
setInterval(()=>{const h=location.hash;if(!Cloud.on||typeof platOn!=='function'||!platOn())return;
 if(/^#admin\/pprojects/.test(h)){
  for(const tr of document.querySelectorAll('tr[data-pp98row]')){const td=tr.lastElementChild;if(!td||td.querySelector('[data-pp148del]'))continue;
   td.insertAdjacentHTML('beforeend',` <button type="button" class="btn btn-sm btn-outline-danger btn-del148" data-pp148del="${esc(tr.dataset.pp98row)}" title="حذف المشروع" aria-label="حذف المشروع"><i class="bi bi-trash"></i></button>`)}
  const m=h.match(/^#admin\/pprojects\/([0-9a-f-]{36})/),hd=document.querySelector('#pp98P .pp-head');
  if(m&&hd&&!hd.querySelector('[data-pp148del]'))hd.insertAdjacentHTML('beforeend',`<button type="button" class="btn btn-sm btn-outline-danger btn-del148 ms-2" data-pp148del="${m[1]}"><i class="bi bi-trash"></i> حذف المشروع</button>`)}
 if(/^#admin\/clients/.test(h)&&isSys()){
  for(const b of document.querySelectorAll('[data-client-edit]')){const p=b.parentElement;if(!p||p.querySelector('[data-c148del]'))continue;
   p.insertAdjacentHTML('beforeend',`<button type="button" class="btn btn-sm btn-outline-danger btn-del148" data-c148del="${esc(b.dataset.clientEdit)}"><i class="bi bi-trash"></i> حذف المالك</button>`)}
  const m=h.match(/^#admin\/clients\/([0-9a-f-]{36})/),hd=document.querySelector('#c82b .c82-h, #c82 .card-header, #c82b');
  if(m&&hd&&!document.querySelector('[data-c148del="'+m[1]+'"]'))(document.querySelector('[data-c82code]')||hd).insertAdjacentHTML('afterend',` <button type="button" class="btn btn-sm btn-outline-danger btn-del148" data-c148del="${m[1]}"><i class="bi bi-trash"></i> حذف المالك</button>`)}
},800);
document.addEventListener('click',e=>{const p=e.target.closest('[data-pp148del]');if(p){e.preventDefault();e.stopPropagation();del148Project(p.dataset.pp148del);return}
 const o=e.target.closest('[data-c148del]');if(o){e.preventDefault();e.stopPropagation();del148Owner(o.dataset.c148del)}},true);
</script>
