<style id="nv-nv96-css">
#c96 .c96-tabs{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:14px}
#c96 .c96-tabs button{border:1px solid #cbd5e1;background:#fff;border-radius:999px;padding:6px 16px;font-weight:700;color:#334155}
#c96 .c96-tabs button.on{background:linear-gradient(90deg,#2563eb,#7c3aed);border-color:transparent;color:#fff}
#c96 .c96-k{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:10px;margin-bottom:12px}
#c96 .c96-k button{border:1px solid #e2e8f0;border-radius:12px;background:#fff;padding:10px 12px;text-align:start}
#c96 .c96-k button.on{border-color:#2563eb;box-shadow:0 0 0 2px #bfdbfe}
#c96 .c96-k b{display:block;font-size:22px}#c96 .c96-k span{color:#64748b;font-size:13px}
#c96 .c96-bar{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-bottom:10px}
#c96 .c96-bar input{max-width:320px}
</style>
<script id="nv-nv96">
/* NV96: «العقود وقوالبها» is its own page (#admin/contracts): every contract of every client + the contract templates —
   nothing of the clients page. A new contract picks the client, then opens the NV76 contract window (ct76Contracts). */
const C96={tab:'ct',f:'all',q:'',list:[],clients:[],seq:0};
PAGE_META.contracts=['bi-file-earmark-text','عقود العملاء وحالتها، وقوالب العقود التي تُرسل منها'];
const C96F=[['all','كل العقود'],['sent','بانتظار القبول'],['accepted','مقبولة'],['expired','انتهت صلاحية الرابط'],['void','ملغاة']];
async function vContracts96(){if(!platOn())return go('#admin');
  C96.tab=/[?&]t=tpl/.test(location.hash)?'tpl':'ct';const seq=++C96.seq;
  adminShell('contracts','العقود وقوالبها',`<div id="c96"><div class="c96-tabs"><button type="button" data-c96t="ct" class="${C96.tab==='ct'?'on':''}">📝 العقود</button><button type="button" data-c96t="tpl" class="${C96.tab==='tpl'?'on':''}">📄 قوالب العقود</button></div><div class="card"><div class="card-body" id="c96B">${skel(220)}</div></div></div>`);
  $$('[data-c96t]').forEach(b=>b.onclick=()=>go(b.dataset.c96t==='tpl'?'#admin/contracts?t=tpl':'#admin/contracts'));
  const box=$('#c96B');if(!Cloud.on){box.innerHTML=emptyBox('bi-cloud-slash','العقود تحتاج الاتصال السحابي','افتح المنصة على مشروعك في Supabase.','');return}
  if(C96.tab==='tpl')return ct76Templates(box);
  try{const sb=await Cloud.sb();const [l,c]=await Promise.all([ct76Rpc('nv_contracts_list',{p_client:null}),sb.rpc('nv_clients_list')]);if(c.error)throw c.error;C96.list=l||[];C96.clients=c.data||[]}
  catch(e){if(seq===C96.seq&&$('#c96B'))$('#c96B').innerHTML=`<div class="alert alert-warning">${esc(/nv_contract|schema cache|Could not find/.test(e.message||'')?'شغّل solvix_setup.sql المحدَّث (الترحيل 058) في مشروع المنصة.':e.message)}</div>`;return}
  if(seq===C96.seq)c96Draw()}
function c96Client(id){return C96.clients.find(x=>x.id===id)||{id,name:'—'}}
function c96Draw(){const box=$('#c96B');if(!box)return;const L=C96.list,cnt=k=>k==='all'?L.length:L.filter(x=>x.status===k).length;
  const q=C96.q.trim().toLowerCase(),rows=L.filter(x=>(C96.f==='all'||x.status===C96.f)&&(!q||[x.no,x.signer_name,x.signer_email,c96Client(x.client_id).name].join(' ').toLowerCase().includes(q)));
  box.innerHTML=`<div class="c96-k" data-kpi="c96" data-val="${C96F.map(([k])=>cnt(k)).join(',')}">${C96F.map(([k,l])=>`<button type="button" data-c96f="${k}" class="${C96.f===k?'on':''}"><b>${nf(cnt(k))}</b><span>${l}</span></button>`).join('')}</div>
   <div class="c96-bar"><input class="form-control form-control-sm" id="c96Q" placeholder="بحث برقم العقد أو العميل أو المفوّض" value="${esc(C96.q)}"><span class="small text-muted">${nf(rows.length)} عقد</span>
    <button type="button" class="btn btn-primary btn-sm ms-auto" id="c96New"><i class="bi bi-plus-lg"></i> عقد جديد</button></div>
   ${rows.length?`<div class="table-responsive"><table class="table table-sm align-middle" id="c96T"><thead><tr><th>الرقم</th><th>العميل</th><th>الحالة</th><th>المفوّض</th><th>الإجمالي</th><th>أُنشئ</th><th>القبول / التفعيل</th><th></th></tr></thead><tbody>
    ${rows.map(x=>{const c=c96Client(x.client_id);return `<tr data-c96row="${esc(x.id)}" data-st="${esc(x.status)}"><td><b>${esc(x.no)}</b><div class="small text-muted">${x.kind==='service'?'خدمة مُدارة':'ترخيص'}</div></td><td>${esc(c.name||x.customer||'')}${x.request_id&&!x.client_id?' <span class="badge text-bg-light">طلب سعر</span>':''}</td>
     <td><span class="ct76a-chip ${esc(x.status)}">${esc(CT76_ST[x.status]||x.status)}</span>${x.void_reason?`<div class="small text-muted">${esc(x.void_reason)}</div>`:''}</td>
     <td>${esc(x.signer_name||'')}<div class="small text-muted" dir="ltr">${esc(x.signer_email||'')}</div></td><td class="num">${money76((x.terms||{}).total)}</td><td>${esc(fmtYmd(x.created_at))}</td>
     <td>${x.accepted_at?`${esc(fmtYmd(x.accepted_at))} — ${esc(x.accepted_name||'')}<div class="small ${x.activate_error?'text-danger':'text-success'}">${x.activated_at?'فُعّل الاشتراك':x.activate_error?'تعذّر التفعيل: '+esc(x.activate_error):'لم يُفعَّل بعد'}</div>`:'—'}</td>
     <td style="min-width:240px">${x.status==='sent'?ct76Share(x,c)+`<button type="button" class="btn btn-sm btn-link text-danger px-0" data-c96void="${esc(x.id)}">إلغاء العقد</button>`:''}${x.accepted_at&&!x.activated_at?`<button type="button" class="btn btn-sm btn-outline-success" data-c96act="${esc(x.id)}">تفعيل الآن</button>`:''}
      <button type="button" class="btn btn-sm btn-link px-1" data-c96c="${esc(x.client_id)}">عقود العميل</button></td></tr>`}).join('')}</tbody></table></div>`
   :emptyBox('bi-file-earmark-text',L.length?'لا عقود في هذا التصنيف':'لا توجد عقود بعد','أنشئ عقداً لعميل من «عقد جديد»، أو جهّز القالب أولاً من «قوالب العقود».','')}`;
  ct76BindShare(box);
  $$('[data-c96f]',box).forEach(b=>b.onclick=()=>{C96.f=b.dataset.c96f;c96Draw()});
  const qi=$('#c96Q');qi.oninput=()=>{C96.q=qi.value;const p=qi.selectionStart;c96Draw();const n=$('#c96Q');n.focus();n.setSelectionRange(p,p)};
  $$('[data-c96void]',box).forEach(b=>b.onclick=async()=>{const r=prompt('سبب إلغاء العقد (يظهر للعميل إذا فتح الرابط):');if(r==null)return;try{await ct76Rpc('nv_contract_void',{p_id:b.dataset.c96void,p_reason:r});toast('أُلغي العقد.');vContracts96()}catch(e){toast(ct76AErr(e.message),7000)}});
  $$('[data-c96act]',box).forEach(b=>b.onclick=async()=>{b.disabled=true;try{await clientAction('contract_activate',{contract_id:b.dataset.c96act});toast('تم تفعيل الاشتراك من العقد.');vContracts96()}catch(e){toast(e.message,8000);b.disabled=false}});
  $$('[data-c96c]',box).forEach(b=>b.onclick=()=>c96Open(c96Client(b.dataset.c96c)));
  $('#c96New').onclick=()=>c96Pick()}
/* the NV76 window of one client; the list is read again when it closes */
async function c96Open(c){if(!c||!c.id)return;await ct76Contracts(c);const el=document.getElementById('ct76Dlg');if(el)el.addEventListener('hidden.bs.modal',()=>{if(location.hash.startsWith('#admin/contracts'))vContracts96()},{once:true})}
function c96Pick(){const cl=C96.clients.filter(x=>x.status!=='deleted');
  if(!cl.length){toast('أضف العميل أولاً من «العملاء وإنشاء مشاريعهم».',6000);return}
  const {el,m}=ct76Modal('c96PickDlg','📝 عقد جديد — اختر العميل',`<input class="form-control form-control-sm mb-2" id="c96PQ" placeholder="بحث باسم العميل"><div class="list-group" id="c96PL" style="max-height:50vh;overflow:auto"></div>`,'','modal-md');
  const draw=()=>{const q=el.querySelector('#c96PQ').value.trim().toLowerCase();el.querySelector('#c96PL').innerHTML=cl.filter(x=>!q||String(x.name||'').toLowerCase().includes(q)).map(x=>`<button type="button" class="list-group-item list-group-item-action" data-c96p="${esc(x.id)}"><b>${esc(x.name)}</b> <span class="small text-muted">${esc(x.email||'')}</span></button>`).join('')||'<div class="small text-muted p-2">لا نتائج</div>';
    $$('[data-c96p]',el).forEach(b=>b.onclick=()=>{const c=c96Client(b.dataset.c96p);el.addEventListener('hidden.bs.modal',()=>c96Open(c),{once:true});m.hide()})};
  el.querySelector('#c96PQ').oninput=draw;draw()}
window.vContracts96=vContracts96;
/* the old address (NV79) still lands here */
{const _vc=vClients;vClients=async function(){if(/ct=tpl/.test(location.hash))return go('#admin/contracts?t=tpl');return _vc.apply(this,arguments)}}
</script>
