<style id="nv-nv82">
.c82-head{display:flex;flex-wrap:wrap;gap:16px;align-items:center}
.c82-head h2{margin:0;font-size:1.35rem}
.c82-chip{display:inline-block;border-radius:999px;padding:2px 10px;font-size:.78rem;font-weight:700;background:#e2e8f0;color:#334155}
.c82-chip.active{background:#dcfce7;color:#166534}.c82-chip.contract,.c82-chip.pending{background:#fef9c3;color:#854d0e}.c82-chip.error,.c82-chip.suspended{background:#fee2e2;color:#991b1b}
.c82-kv{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:6px 18px;font-size:.9rem}
.c82-kv div{border-bottom:1px dashed var(--bs-border-color);padding:4px 0}.c82-kv span{display:block;color:var(--bs-secondary-color);font-size:.76rem}
.c82-logos{display:flex;gap:10px;flex-wrap:wrap}.c82-logos figure{margin:0;border:1px solid var(--bs-border-color);border-radius:10px;padding:6px 10px;text-align:center;min-width:110px}
.c82-logos img{max-height:42px;max-width:120px;object-fit:contain;display:block;margin:0 auto 2px}.c82-logos figcaption{font-size:.72rem;color:var(--bs-secondary-color)}
.c82-tabs{display:flex;gap:6px;flex-wrap:wrap;margin:14px 0}
.c82-tabs button{border:1px solid var(--bs-border-color);background:var(--bs-body-bg);border-radius:999px;padding:6px 14px;font-weight:700;font-size:.88rem}
.c82-tabs button.on{background:linear-gradient(90deg,#2563eb,#7c3aed);color:#fff;border-color:transparent}
.c82-drop{border:2px dashed #93c5fd;border-radius:14px;padding:14px;background:rgba(37,99,235,.04)}
tr.c82-arch td{opacity:.6}
</style>
<script id="nv-nv82">
/* NV82 — one profile page per client for the platform owner (#admin/clients/<id>): data, logos, contracts, invoices and payments,
   an archive of attached documents (private bucket nv-client-docs, table nv_client_files — migration 062; never deleted, only archived
   with a reason) and the client's history. The clients list gets «📁 ملف العميل» on every card. */
const C82_KIND={contract:'عقد موقّع',po:'أمر شراء / تعميد',invoice:'فاتورة / إيصال',letter:'مراسلة',handover:'محضر تسليم',legal:'مستند قانوني / سجل تجاري',tech:'مستند فني',other:'أخرى'};
const C82_ST={active:'نشط',contract:'بانتظار العقد',pending:'قيد التجهيز',error:'خطأ',suspended:'موقوف',closed:'مغلق'};
const C82={tab:'acc',arch:false,seq:0};
const c82Rpc=async(fn,a)=>Cloud.chk(await (await Cloud.sb()).rpc(fn,a||{}));
const c82Size=n=>n>1048576?(n/1048576).toFixed(1)+' م.ب':Math.max(1,Math.round(n/1024))+' ك.ب';
const c82Day=d=>d?new Date(d).toLocaleDateString('ar-SA-u-ca-gregory',{year:'numeric',month:'short',day:'numeric'}):'—';
const c82Err=m=>/nv_client_files|does not exist|schema cache/.test(m||'')?'شغّل migrations/062_client_files.sql في مشروع الإدارة المركزية لتفعيل أرشيف المرفقات.':m;
async function vClient82(id){if(!platOn())return go('#admin');adminShell('clients','ملف العميل',`<div id="c82">${skel(260)}</div>`);const seq=++C82.seq;
  let c=null;try{c=(Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]).find(x=>x.id===id)}catch(e){$('#c82').innerHTML=`<div class="alert alert-danger">${esc(e.message)}</div>`;return}
  if(seq!==C82.seq||!$('#c82'))return;if(!c){$('#c82').innerHTML=emptyBox('bi-person-x','العميل غير موجود','ربما حُذف أو الرابط غير صحيح.','<a class="btn btn-primary btn-sm" href="#admin/clients">كل العملاء</a>');return}
  C82.c=c;draw82()}
function draw82(){const c=C82.c,L=c.logos||{},N=L.names||{},u=c.usage||{};
  const logos=LOGO81.filter(([k])=>L[k]).map(([k,l])=>`<figure><img src="${esc(L[k])}" alt=""><figcaption>${esc(N[k]||l)}</figcaption></figure>`).join('');
  $('#c82').innerHTML=`<div class="mb-2"><a href="#admin/clients" class="small"><i class="bi bi-arrow-right me-1"></i>كل العملاء</a></div>
  <div class="card mb-3"><div class="card-body"><div class="c82-head"><div class="flex-grow-1"><h2>${esc(c.name)} ${window.c98Code?`<button type="button" class="pp-chip code border-0" data-c82code title="تعديل كود المالك" data-kpi="c98code" data-val="${esc(c.code||'')}">${esc(c.code||'—')} ✏️</button>`:''} <span class="c82-chip ${esc(c.status||'')}">${esc(C82_ST[c.status]||c.status||'—')}</span></h2>
   <div class="small text-muted">${esc(c.contact_name||'')} · <span dir="ltr">${esc(c.email||'')}</span></div></div>
   <div class="d-flex flex-wrap gap-2">${isSys()&&Cloud.platform!==false&&c.plan==='trial'&&c.provisioned_at&&c.status==='active'&&(!c.stage||c.stage==='work')?`<button type="button" class="btn btn-sm btn-outline-success" data-c82trial>تمديد التجربة</button>`:''}<button class="btn btn-sm btn-outline-primary" data-c82a="edit"><i class="bi bi-pencil me-1"></i>تعديل الاشتراك والشعارات</button>
    ${window.ct76Contracts?'<button class="btn btn-sm btn-outline-dark" data-c82a="ct">📝 العقود</button>':''}${window.ob78?'<button class="btn btn-sm btn-outline-success" data-c82a="ob">🚀 التهيئة</button>':''}${window.vBilling78?'<a class="btn btn-sm btn-outline-secondary" href="#admin/billing">🧾 الفواتير</a>':''}</div></div>
   ${logos?`<div class="c82-logos mt-3">${logos}</div>`:''}</div></div>
  <div class="c82-tabs" role="tablist">${[...(window.acc110?[['acc','👤 المالك والتحكم']]:[]),['sum','📋 بيانات الاشتراك'],...(window.pp98ClientTab?[['proj','🗂️ المشاريع']]:[]),['docs','📎 المرفقات والأرشيف'],['ct','📝 العقود'],['bill','🧾 الفواتير والمدفوعات'],['log','🕘 السجل']].map(([k,l])=>`<button type="button" role="tab" data-c82t="${k}" class="${C82.tab===k?'on':''}" aria-selected="${C82.tab===k}">${l}</button>`).join('')}</div>
  <div id="c82b"></div>`;
  $$('[data-c82t]').forEach(b=>b.onclick=()=>{C82.tab=b.dataset.c82t;draw82()});
  const trialBtn=$('[data-c82trial]');if(trialBtn)trialBtn.onclick=async()=>{const raw=prompt('عدد أيام تمديد التجربة (1 إلى 90)','7');if(raw===null)return;const days=Number(raw.trim());if(!Number.isInteger(days)||days<1||days>90){toast('أدخل عدد أيام صحيحاً من 1 إلى 90');return}if(!confirm('تمديد تجربة '+c.name+' لمدة '+days+' أيام؟'))return;trialBtn.disabled=true;try{const r=await clientAction('trial_extend',{client_id:c.id,days});toast('تم تمديد التجربة إلى '+new Date(r.ends_at).toLocaleString('ar-SA-u-ca-gregory',{timeZone:'Asia/Riyadh'}));await vClient82(c.id)}catch(e){alert(e.message)}finally{if(document.body.contains(trialBtn))trialBtn.disabled=false}};
  const cb=$('[data-c82code]');if(cb)cb.onclick=async()=>{if(await c98Code(c))draw82()};
  $$('[data-c82a]').forEach(b=>b.onclick=()=>{const a=b.dataset.c82a;if(a==='ct')ct76Contracts(c);else if(a==='ob')ob78(c);else{sessionStorage.setItem('c82_edit',c.id);go('#admin/clients')}});
  (C82.tab==='acc'&&!window.acc110&&(C82.tab='sum'),{acc:()=>acc110(C82.c,$('#c82b')),sum:tabSum82,proj:()=>pp98ClientTab(C82.c,$('#c82b')),docs:tabDocs82,ct:tabCt82,bill:tabBill82,log:tabLog82})[C82.tab]()}
function tabSum82(){const c=C82.c,u=c.usage||{},m=c.modules,lim=v=>v==null||v===''?'بلا حد':nf(v);
  const rows=[['كود المالك',c.code||'—'],['الباقة',c.plan],['بداية الاشتراك',c82Day(c.starts_at)],['انتهاء الاشتراك',c82Day(c.ends_at)],['أيام السماح',c.grace_days],['البريد الإضافي (CC)',(c.cc||[]).join('، ')||'—'],
   ['رابط المنصة',c.portal_url],['مشروع Supabase',c.project_url],['الرقم الضريبي',c.vat_no||'—'],['السجل التجاري',c.cr_no||'—'],['العنوان',[c.address,c.city].filter(Boolean).join('، ')||'—'],
   ['المباني',lim(c.max_schools)],['المُقيِّمون',lim(c.max_field)],['حسابات الإدارة',lim(c.max_staff)],['الأصول',lim(c.max_assets)],['المشاريع',lim(c.max_projects)],['حسابات ممثلي العميل',lim(c.max_client)],
   ['أجزاء المنصة',m?Object.entries(m).filter(([,v])=>v).map(([k])=>MOD75[k]||k).join('، ')||'—':'كل الأجزاء'],['آخر استخدام مُسجَّل',u&&u.last_activity?c82Day(u.last_activity):'—'],['المباني / الأصول المستخدمة',u&&(u.schools!=null)?nf(u.schools)+' / '+nf(u.assets||0):'—']];
  $('#c82b').innerHTML=`<div class="card"><div class="card-body"><div class="c82-kv">${rows.map(([l,v])=>`<div><span>${esc(l)}</span>${esc(v==null||v===''?'—':String(v))}</div>`).join('')}</div></div></div>`}
async function tabDocs82(){const c=C82.c,box=$('#c82b');box.innerHTML=skel(160);let list;try{list=await c82Rpc('nv_client_files_list',{p_client:c.id})}catch(e){box.innerHTML=`<div class="alert alert-warning">${esc(c82Err(e.message))}</div>`;return}
  const act=list.filter(f=>!f.deleted_at),arch=list.filter(f=>f.deleted_at),show=C82.arch?list:act;
  box.innerHTML=`<div class="card mb-3"><div class="card-body"><div class="c82-drop"><b class="d-block mb-2"><i class="bi bi-cloud-arrow-up me-1 text-primary"></i>إضافة مستند إلى ملف العميل</b>
   <div class="row g-2 align-items-end"><div class="col-md-3"><label class="form-label small mb-0" for="c82k">النوع</label><select class="form-select form-select-sm" id="c82k">${Object.entries(C82_KIND).map(([k,l])=>`<option value="${k}">${l}</option>`).join('')}</select></div>
    <div class="col-md-4"><label class="form-label small mb-0" for="c82t">العنوان</label><input class="form-control form-control-sm" id="c82t" maxlength="200" placeholder="مثلاً: العقد الموقّع — الإصدار النهائي"></div>
    <div class="col-md-5"><label class="form-label small mb-0" for="c82f">الملف (حتى 25 م.ب)</label><input class="form-control form-control-sm" type="file" id="c82f" multiple></div>
    <div class="col-12"><input class="form-control form-control-sm" id="c82n" maxlength="2000" placeholder="ملاحظة (اختياري)"></div>
    <div class="col-12"><button class="btn btn-primary btn-sm" id="c82up"><i class="bi bi-upload me-1"></i>رفع وحفظ في الأرشيف</button> <span class="small" id="c82msg"></span></div></div></div></div></div>
  <div class="card"><div class="card-header d-flex align-items-center"><h3 class="card-title mb-0">المستندات (${nf(act.length)})</h3>${arch.length?`<label class="small ms-auto"><input type="checkbox" id="c82arch" ${C82.arch?'checked':''}> إظهار المؤرشفة (${nf(arch.length)})</label>`:''}</div>
   <div class="table-responsive"><table class="table table-sm align-middle mb-0" id="c82T"><thead><tr><th>العنوان</th><th>النوع</th><th>الملف</th><th>الحجم</th><th>أُضيف</th><th></th></tr></thead><tbody>
   ${show.map(f=>`<tr data-c82f="${esc(f.id)}" class="${f.deleted_at?'c82-arch':''}"><td><b>${esc(f.title)}</b>${f.note?`<div class="small text-muted">${esc(f.note)}</div>`:''}${f.deleted_at?`<div class="small text-danger">مؤرشف ${c82Day(f.deleted_at)}: ${esc(f.delete_reason||'')}</div>`:''}</td>
    <td>${esc(C82_KIND[f.kind]||f.kind)}</td><td class="small" dir="auto">${esc(f.name)}</td><td class="small">${c82Size(f.size)}</td><td class="small">${c82Day(f.created_at)}<div class="text-muted">${esc(f.created_email||'')}</div></td>
    <td class="text-nowrap"><button class="btn btn-sm btn-outline-primary" data-c82o="${esc(f.id)}"><i class="bi bi-eye"></i> فتح</button> ${f.deleted_at?`<button class="btn btn-sm btn-outline-secondary" data-c82r="${esc(f.id)}">استرجاع</button>`:`<button class="btn btn-sm btn-outline-danger" data-c82d="${esc(f.id)}">أرشفة</button>`}</td></tr>`).join('')||emptyRow(6,'bi-folder2-open','لا توجد مستندات بعد','ارفع العقد الموقّع وأي مستند يخص العميل ليُحفظ في ملفه.')}</tbody></table></div></div>`;
  $('#c82arch')&&($('#c82arch').onchange=e=>{C82.arch=e.target.checked;tabDocs82()});
  $('#c82up').onclick=()=>upload82();
  $$('[data-c82o]').forEach(b=>b.onclick=()=>open82(list.find(f=>f.id===b.dataset.c82o),b));
  $$('[data-c82d]').forEach(b=>b.onclick=async()=>{const r=prompt('سبب الأرشفة (يبقى الملف محفوظاً ويمكن استرجاعه):');if(r==null)return;try{await c82Rpc('nv_client_file_archive',{p_id:b.dataset.c82d,p_reason:r});toast('نُقل الملف إلى الأرشيف.');tabDocs82()}catch(e){toast(/reason/.test(e.message)?'اكتب سبباً (3 أحرف على الأقل).':c82Err(e.message),6000)}});
  $$('[data-c82r]').forEach(b=>b.onclick=async()=>{try{await c82Rpc('nv_client_file_restore',{p_id:b.dataset.c82r});toast('أُعيد الملف.');tabDocs82()}catch(e){toast(c82Err(e.message),6000)}})}
async function upload82(){const c=C82.c,files=[...($('#c82f').files||[])],msg=$('#c82msg'),btn=$('#c82up');if(!files.length)return toast('اختر ملفاً.');
  const big=files.find(f=>f.size>26214400);if(big)return toast(`«${big.name}» أكبر من 25 م.ب.`,6000);btn.disabled=true;let n=0;
  try{const sb=await Cloud.sb();for(const f of files){msg.textContent=`جارٍ رفع ${f.name}…`;msg.className='small text-muted';
    const safe=(f.name.normalize('NFKD').replace(/[^A-Za-z0-9._-]+/g,'_').replace(/_+/g,'_').replace(/^[_.]+/,'')||'file').slice(-80),path=`${c.id}/${Date.now()}-${Math.random().toString(36).slice(2,8)}-${safe}`;
    const up=await sb.storage.from('nv-client-docs').upload(path,f,{contentType:f.type||'application/octet-stream',upsert:false});if(up.error)throw new Error(up.error.message);
    await c82Rpc('nv_client_file_add',{p_client:c.id,p:{path,name:f.name,mime:f.type||'',size:f.size,kind:$('#c82k').value,title:files.length>1?($('#c82t').value.trim()?$('#c82t').value.trim()+' — '+f.name:f.name):($('#c82t').value.trim()||f.name),note:$('#c82n').value.trim()}});n++}
   toast(`حُفظ ${nf(n)} ملف في ملف العميل.`);tabDocs82()}
  catch(e){msg.textContent=(n?`حُفظ ${n}، ثم: `:'')+c82Err(e.message);msg.className='small text-danger';btn.disabled=false}}
async function open82(f,btn){if(!f)return;btn.disabled=true;try{const r=await (await Cloud.sb()).storage.from('nv-client-docs').download(f.path);if(r.error)throw new Error(r.error.message);
  const blob=f.mime&&r.data.type!==f.mime?new Blob([r.data],{type:f.mime}):r.data,u=URL.createObjectURL(blob);
  if(/^(application\/pdf|image\/)/.test(f.mime||'')){const w=window.open(u,'_blank');if(!w)location.assign(u)}else{const a=document.createElement('a');a.href=u;a.download=f.name;document.body.appendChild(a);a.click();a.remove()}
  setTimeout(()=>URL.revokeObjectURL(u),60000)}catch(e){toast('تعذّر فتح الملف: '+e.message,6000)}btn.disabled=false}
async function tabCt82(){const c=C82.c,box=$('#c82b');box.innerHTML=skel(120);let list;try{list=await c82Rpc('nv_contracts_list',{p_client:c.id})}catch(e){box.innerHTML=`<div class="alert alert-warning">${esc(e.message)}</div>`;return}
  box.innerHTML=`<div class="card"><div class="card-header d-flex"><h3 class="card-title mb-0">العقود (${nf(list.length)})</h3>${window.ct76Contracts?'<button class="btn btn-sm btn-outline-dark ms-auto" id="c82ct">📝 إنشاء / إدارة العقود</button>':''}</div>
  <div class="table-responsive"><table class="table table-sm align-middle mb-0"><thead><tr><th>الرقم</th><th>الحالة</th><th>المدة</th><th>الإجمالي</th><th>المفوّض</th><th>القبول</th></tr></thead><tbody>
  ${list.map(x=>{const t=x.terms||{};return `<tr><td><b>${esc(x.no)}</b></td><td>${esc((typeof CT76_ST!=='undefined'?CT76_ST:{})[x.status]||x.status)}</td><td class="small">${esc(t.starts_at||'—')} ← ${esc(t.ends_at||'—')}</td><td class="num">${t.total!=null?nf(t.total)+' ريال':'—'}</td><td class="small">${esc(x.signer_name||'')}<div class="text-muted" dir="ltr">${esc(x.signer_email||'')}</div></td><td class="small">${x.accepted_at?c82Day(x.accepted_at)+(x.accepted_name?' — '+esc(x.accepted_name):''):'—'}</td></tr>`}).join('')||emptyRow(6,'bi-file-earmark-text','لا توجد عقود','أنشئ عقداً يقبله العميل إلكترونياً، أو ارفع العقد الموقّع ورقياً في «المرفقات».')}</tbody></table></div></div>`;
  $('#c82ct')&&($('#c82ct').onclick=()=>ct76Contracts(c))}
async function tabBill82(){const c=C82.c,box=$('#c82b');box.innerHTML=skel(120);let D;try{D=await c82Rpc('nv_billing_list')}catch(e){box.innerHTML=`<div class="alert alert-warning">${esc(e.message)}</div>`;return}
  const inv=(D.invoices||[]).filter(i=>i.client_id===c.id),pay=(D.payments||[]).filter(p=>p.client_id===c.id&&p.status!=='void'),sum=a=>a.reduce((s,x)=>s+Number(x||0),0);
  const real=inv.filter(i=>i.kind!=='credit'&&i.status!=='credited'),tot=sum(real.map(i=>i.total)),paid=sum(real.map(i=>i.paid)),ST=typeof INV78_ST!=='undefined'?INV78_ST:{};
  box.innerHTML=`<div class="row g-2 mb-3">${[['الفواتير',nf(real.length)],['الإجمالي',nf(tot)+' ريال'],['المدفوع',nf(paid)+' ريال'],['المتبقي',nf(Math.max(0,tot-paid))+' ريال']].map(([l,v])=>`<div class="col-6 col-md-3"><div class="card"><div class="card-body py-2"><div class="small text-muted">${l}</div><b>${v}</b></div></div></div>`).join('')}</div>
  <div class="card"><div class="table-responsive"><table class="table table-sm align-middle mb-0"><thead><tr><th>الرقم</th><th>التاريخ</th><th>الإجمالي</th><th>المدفوع</th><th>الحالة</th></tr></thead><tbody>
  ${inv.map(i=>`<tr><td><b>${esc(i.no)}</b>${i.kind==='credit'?' <span class="badge text-bg-secondary">إشعار دائن</span>':''}</td><td class="small">${c82Day(i.issue_at)}</td><td class="num">${nf(i.total)}</td><td class="num">${nf(i.paid||0)}</td><td>${esc(ST[i.status]||i.status)}</td></tr>`).join('')||emptyRow(5,'bi-receipt','لا توجد فواتير','أصدر الفاتورة من صفحة «الفواتير والمدفوعات».')}</tbody></table></div></div>
  ${pay.length?`<div class="card mt-3"><div class="card-header"><h3 class="card-title mb-0">الدفعات (${nf(pay.length)})</h3></div><div class="table-responsive"><table class="table table-sm mb-0"><tbody>${pay.map(p=>`<tr><td>${esc(p.no||'')}</td><td class="small">${c82Day(p.paid_at||p.created_at)}</td><td class="num">${nf(p.amount)} ريال</td><td class="small">${esc(p.method)}</td><td class="small">${esc(p.ref||'')}</td></tr>`).join('')}</tbody></table></div></div>`:''}`}
async function tabLog82(){const c=C82.c,box=$('#c82b');box.innerHTML=skel(120);let rows;try{rows=await c82Rpc('nv_client_history',{p_client:c.id,p_limit:300})}catch(e){box.innerHTML=`<div class="alert alert-warning">${esc(c82Err(e.message))}</div>`;return}
  const OP={CREATED:'إنشاء العميل',PROVISIONED:'تجهيز الحساب',SUBSCRIPTION_UPDATED:'تعديل الاشتراك',WELCOME_SENT:'إرسال الترحيب',CONTRACT_ACTIVATED:'تفعيل من العقد',AWAITING_CONTRACT:'بانتظار العقد',FILE_ADDED:'إضافة مستند',FILE_ARCHIVED:'أرشفة مستند',FILE_RESTORED:'استرجاع مستند',REMOTE_USER_DELETED:'حذف مستخدم'};
  box.innerHTML=`<div class="card"><div class="table-responsive"><table class="table table-sm align-middle mb-0"><thead><tr><th>الوقت</th><th>الإجراء</th><th>بواسطة</th><th>التفاصيل</th></tr></thead><tbody>
  ${rows.map(r=>`<tr><td class="small text-nowrap">${new Date(r.at).toLocaleString('ar-SA-u-ca-gregory')}</td><td>${esc(OP[r.op]||r.op)}</td><td class="small" dir="ltr">${esc(r.by||'')}</td><td class="small text-muted">${esc(r.d&&(r.d.title||r.d.reason||r.d.contract||r.d.name)||'')}</td></tr>`).join('')||emptyRow(4,'bi-clock-history','لا يوجد سجل','')}</tbody></table></div></div>`}
/* route #admin/clients/<id>, the «📁 ملف العميل» button on every card, and «تعديل» from the profile opens the edit form */
{const _vc82=vClients;vClients=async function(){const m=/^#admin\/clients\/([0-9a-f-]{36})/i.exec(location.hash);if(m)return vClient82(m[1]);await _vc82.apply(this,arguments);
  for(const b of $$('[data-client-edit]')){if(b.parentElement.querySelector('[data-c82]'))continue;b.insertAdjacentHTML('beforebegin',`<a class="btn btn-sm btn-outline-primary" data-c82="${esc(b.dataset.clientEdit)}" href="#admin/clients/${esc(b.dataset.clientEdit)}">📁 ملف العميل</a>`)}
  const e=sessionStorage.getItem('c82_edit');if(e){sessionStorage.removeItem('c82_edit');const b=document.querySelector(`[data-client-edit="${e}"]`);if(b){b.click();$('#clientForm')?.scrollIntoView({behavior:'smooth'})}}}}
</script>
