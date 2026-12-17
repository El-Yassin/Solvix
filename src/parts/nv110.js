<style id="nv-nv110">
.o110-g{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:14px}
.o110-c{border:1px solid var(--bs-border-color);border-radius:14px;padding:14px;background:var(--bs-body-bg);position:relative;overflow:hidden}
.o110-c:before{content:"";position:absolute;inset:0 0 auto 0;height:3px;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed)}
.o110-c h4{font-size:1rem;font-weight:800;margin:0 0 10px}
.o110-kv{display:grid;grid-template-columns:auto 1fr;gap:4px 12px;font-size:.9rem}.o110-kv span{color:var(--bs-secondary-color)}
.o110-link{display:flex;gap:6px;align-items:center;background:var(--bs-tertiary-bg);border-radius:10px;padding:6px 10px;font-size:.8rem;word-break:break-all;direction:ltr;text-align:left}
.o110-t td,.o110-t th{vertical-align:middle;font-size:.86rem}.o110-t tr.off td{opacity:.55}
.o110-b{display:inline-block;border-radius:999px;padding:1px 9px;font-size:.74rem;font-weight:700;background:#e2e8f0;color:#334155}
.o110-b.own{background:#dbeafe;color:#1e40af}.o110-b.on{background:#dcfce7;color:#166534}.o110-b.off{background:#fee2e2;color:#991b1b}
.o110-help li{margin-bottom:4px}
#pw110{position:fixed;inset:0;background:rgba(15,23,42,.55);z-index:2100;display:flex;align-items:center;justify-content:center;padding:14px}
#pw110 .bx{background:var(--bs-body-bg);border-radius:16px;max-width:520px;width:100%;padding:18px;max-height:92vh;overflow:auto}
#pw110 .pv{font-family:monospace;font-size:1.05rem;background:var(--bs-tertiary-bg);border-radius:8px;padding:6px 10px;direction:ltr;text-align:left;word-break:break-all}
tr[data-d75row]{cursor:pointer}tr[data-d75row] td.nm b{color:#2563eb;text-decoration:underline dotted}
</style>
<script id="nv-nv110">
/* NV110 — the owner page (#admin/clients/<id>, tab «👤 المالك والتحكم»): the client owner's data, the project link and company code,
   every account of the client project (who is the admin there, title, state, last sign-in) with a new password (shown once),
   stop / enable and title change through client-manager actions team / user_pw / user_set, and where each setting is controlled.
   The owners table on the clients page opens this page with one click. */
const O110={seq:0};
const o110Day=d=>d?new Date(d).toLocaleString('ar-SA-u-ca-gregory',{year:'numeric',month:'short',day:'numeric',hour:'2-digit',minute:'2-digit'}):'لم يدخل بعد';
const o110Role=r=>r==='field'?ROLE_L.field:r?(ROLE_L[r]||r):'غير مرتبط';
const O110_ROLES=['owner','manager','coordinator','reader','supervisor','auditor','leader','client','owner_rep','consultant_rep'];
function o110Copy(t){try{navigator.clipboard.writeText(t);toast('تم النسخ.')}catch(e){prompt('انسخ:',t)}}
async function acc110(c,box){const seq=++O110.seq;box.innerHTML=skel(220);
  const appLink=window.c107ClientLink&&c.project_url&&c.publishable_key?c107ClientLink(c):'';
  let T=null,err='';if(c.provisioned_at||c.remote_user_id){try{T=await clientAction('team',{client_id:c.id})}catch(e){err=e.message}}
  if(seq!==O110.seq||!document.body.contains(box))return;
  const sub=T&&T.sub||{},users=(T&&T.users||[]).slice().sort((a,b)=>(b.owner-a.owner)||((b.role&&b.role!=='field')-(a.role&&a.role!=='field'))||String(a.name).localeCompare(String(b.name),'ar'));
  const owner=users.find(u=>u.owner),admins=users.filter(u=>u.role&&u.role!=='field'&&u.role!=='sysadmin'),field=users.filter(u=>u.role==='field');
  const st=c.ends_at&&new Date(c.ends_at)<new Date()?'منتهٍ':(C82_ST[c.status]||c.status||'—');
  const kv=rows=>`<div class="o110-kv">${rows.map(([l,v])=>`<span>${esc(l)}</span><div>${v}</div>`).join('')}</div>`;
  const linkRow=(l,u)=>u?`<div class="small fw-bold mt-2">${esc(l)}</div><div class="o110-link"><span class="flex-grow-1">${esc(u)}</span><button type="button" class="btn btn-sm btn-light" data-o110cp="${esc(u)}" title="نسخ"><i class="bi bi-clipboard"></i></button><a class="btn btn-sm btn-light" href="${esc(u)}" target="_blank" rel="noopener" title="فتح"><i class="bi bi-box-arrow-up-left"></i></a></div>`:'';
  box.innerHTML=`<div class="o110-g mb-3">
   <div class="o110-c" data-o110="owner"><h4>👤 المالك (صاحب الحساب)</h4>${kv([['الاسم',esc(c.contact_name||'—')],['البريد',`<span dir="ltr">${esc(c.email||'—')}</span>`],['الشركة',esc(c.name)],['كود المالك',esc(c.code||'—')],['الحالة',esc(st)],['الباقة',esc((window.PLAN_L&&PLAN_L[c.plan])||c.plan||'—')],['الاشتراك',esc(c82Day(c.starts_at))+' ← '+esc(c82Day(c.ends_at))],['آخر دخول للمالك',esc(owner?o110Day(owner.last_sign_in):'—')]])}
    <div class="d-flex flex-wrap gap-2 mt-3">${owner?`<button class="btn btn-sm btn-warning" data-o110pw="${esc(owner.id)}"><i class="bi bi-key me-1"></i>كلمة مرور جديدة للمالك</button>`:''}${c.remote_user_id||c.provisioned_at?'':'<span class="small text-danger">لم يُجهَّز حساب المالك بعد.</span>'}</div></div>
   <div class="o110-c" data-o110="link"><h4>🔗 رابط المشروع والدخول</h4>
    ${linkRow('رابط دخول العميل (المنصة)',T&&T.link||c.portal_url||'')}${linkRow('رابط التطبيق على الجوال',appLink)}
    ${kv([['رمز الشركة',`<b>${esc(c.code||'—')}</b> <span class="small text-muted">(يدخل به من تطبيق Solvix الأصلي)</span>`],['اسم المنصة لديه',esc(T&&T.app_name||'—')],['مشروع Supabase',`<span dir="ltr" class="small">${esc(c.project_url||'—')}</span>`]])}
    ${window.c107AppDlg?`<button class="btn btn-sm btn-outline-primary mt-2" data-o110app><i class="bi bi-qr-code me-1"></i>QR وإرسال رابط التطبيق</button>`:''}</div>
   <div class="o110-c" data-o110="use"><h4>📊 المشروع الآن</h4>${kv([['حسابات الإدارة',nf(admins.length)+(c.max_staff?' / '+nf(c.max_staff):'')],['مشرفو الميدان',nf(field.length)+(c.max_field?' / '+nf(c.max_field):'')],['المباني',nf((c.usage||{}).schools||0)+(c.max_schools?' / '+nf(c.max_schools):'')],['الأصول',nf((c.usage||{}).assets||0)+(c.max_assets?' / '+nf(c.max_assets):'')],['مرحلة المشروع',esc({work:'تشغيل',view:'عرض فقط',closed:'مغلق'}[sub.stage]||sub.stage||'تشغيل')],['الأجزاء المفتوحة',esc(c.modules?Object.entries(c.modules).filter(([,v])=>v).map(([k])=>MOD75[k]||k).join('، ')||'—':'كلها')]])}</div></div>
  ${err?`<div class="alert alert-warning">تعذّرت قراءة حسابات مشروع العميل: ${esc(err)}<div class="small">تأكد أن دالة client-manager منشورة بآخر إصدار (deploy/client-manager.ts).</div></div>`:''}
  ${T?`<div class="card mb-3"><div class="card-header d-flex align-items-center flex-wrap gap-2"><h3 class="card-title mb-0">🛡️ حسابات مشروع العميل (${nf(users.length)})</h3><span class="small text-muted">المسؤول في المشروع = المالك ومن له دور مالك / مدير</span><button class="btn btn-sm btn-outline-secondary ms-auto" data-o110re><i class="bi bi-arrow-clockwise"></i></button></div>
   <div class="table-responsive"><table class="table table-sm table-hover mb-0 o110-t" id="o110T"><thead><tr><th>الاسم</th><th>البريد / الدخول</th><th>الدور</th><th>الحالة</th><th>آخر دخول</th><th></th></tr></thead><tbody>
   ${users.map(u=>{const mg=u.role&&u.role!=='field'&&u.role!=='sysadmin',on=u.active&&!u.banned;return `<tr data-o110u="${esc(u.id)}" class="${on?'':'off'}"><td><b>${esc(u.name||'—')}</b> ${u.owner?'<span class="o110-b own">المالك الأساسي</span>':''}</td>
    <td dir="ltr" class="small">${esc(u.email||'')}${u.number?`<div>#${esc(u.number)}</div>`:''}</td>
    <td>${mg&&!u.owner?`<select class="form-select form-select-sm" data-o110role="${esc(u.id)}" style="min-width:150px">${O110_ROLES.map(r=>`<option value="${r}" ${r===u.role?'selected':''}>${esc(o110Role(r))}</option>`).join('')}</select>`:esc(o110Role(u.role))}</td>
    <td><span class="o110-b ${on?'on':'off'}">${on?'مفعّل':'موقوف'}</span></td><td class="small">${esc(o110Day(u.last_sign_in))}</td>
    <td class="text-nowrap"><button class="btn btn-sm btn-outline-warning" data-o110pw="${esc(u.id)}" title="كلمة مرور جديدة"><i class="bi bi-key"></i></button>
     ${mg&&!u.owner?`<button class="btn btn-sm btn-outline-${on?'danger':'success'}" data-o110act="${esc(u.id)}" data-on="${on?0:1}">${on?'إيقاف':'تفعيل'}</button>`:''}</td></tr>`}).join('')||`<tr><td colspan="6">لا توجد حسابات.</td></tr>`}</tbody></table></div></div>`:''}
  <div class="o110-c" data-o110="ctl"><h4>⚙️ كيف أتحكم في مشروع هذا العميل</h4><ul class="o110-help small mb-2">
   <li><b>الاشتراك، المدة، الباقة، الحدود (مبانٍ / أصول / حسابات) والأجزاء المفتوحة:</b> زر «تعديل الاشتراك والأجزاء» بالأسفل — يُطبَّق على مشروع العميل فوراً.</li>
   <li><b>كلمات المرور:</b> زر 🔑 بجانب أي حساب يضع كلمة مرور جديدة تظهر لك مرة واحدة لترسلها له بالواتساب أو البريد.</li>
   <li><b>إيقاف حساب أو تغيير دوره:</b> من الجدول أعلاه (المالك الأساسي لا يُوقف من هنا).</li>
   <li><b>المشاريع واتفاق كل مشروع:</b> تبويب «🗂️ المشاريع».</li>
   <li><b>إنهاء المشروع أو تحويله للعرض فقط:</b> «مرحلة المشروع» في نموذج تعديل الاشتراك.</li>
   <li><b>الشعارات في التقارير:</b> نموذج تعديل الاشتراك (شعار العميل / الاستشاري / المالك). شعار Solvix نفسه لا يتغيّر إلا منك.</li>
   <li><b>باقي إعدادات العمل</b> (نموذج المباني، الملصق، مسار الاعتماد…) يضبطها مالك العميل من داخل مشروعه.</li></ul>
   <div class="d-flex flex-wrap gap-2"><button class="btn btn-sm btn-primary" data-o110edit><i class="bi bi-sliders me-1"></i>تعديل الاشتراك والأجزاء</button>
    <button class="btn btn-sm btn-outline-secondary" data-o110use><i class="bi bi-arrow-repeat me-1"></i>تحديث أرقام الاستخدام</button>
    ${c.remote_user_id?'<button class="btn btn-sm btn-outline-success" data-o110send><i class="bi bi-envelope me-1"></i>إعادة إرسال بيانات الدخول للمالك بالبريد</button>':''}</div></div>`;
  const again=()=>acc110(c,box);
  box.querySelectorAll('[data-o110cp]').forEach(b=>b.onclick=()=>o110Copy(b.dataset.o110cp));
  const ap=box.querySelector('[data-o110app]');if(ap)ap.onclick=()=>c107AppDlg(c.id);
  const re=box.querySelector('[data-o110re]');if(re)re.onclick=again;
  box.querySelectorAll('[data-o110pw]').forEach(b=>b.onclick=async()=>{const u=users.find(x=>x.id===b.dataset.o110pw)||{};
   if(!confirm(`وضع كلمة مرور جديدة لحساب «${u.name||u.email}»؟ تتوقف كلمة المرور الحالية فوراً.`))return;
   const own=prompt('اكتب كلمة المرور الجديدة (8 أحرف على الأقل)، أو اتركها فارغة لتوليد كلمة قوية تلقائياً:','');if(own===null)return;
   b.disabled=true;try{const r=await clientAction('user_pw',{client_id:c.id,user_id:u.id,...(own.trim()?{password:own.trim()}:{})});pw110(c,u,r)}catch(e){toast(e.message,8000)}finally{b.disabled=false}});
  box.querySelectorAll('[data-o110act]').forEach(b=>b.onclick=async()=>{const on=b.dataset.on==='1',u=users.find(x=>x.id===b.dataset.o110act)||{};
   if(!confirm(on?`تفعيل حساب «${u.name||u.email}»؟`:`إيقاف حساب «${u.name||u.email}»؟ لن يستطيع الدخول حتى تعيد تفعيله.`))return;
   b.disabled=true;try{await clientAction('user_set',{client_id:c.id,user_id:u.id,active:on});toast(on?'تم التفعيل.':'تم الإيقاف.');again()}catch(e){toast(e.message,8000);b.disabled=false}});
  box.querySelectorAll('[data-o110role]').forEach(s=>s.onchange=async()=>{const u=users.find(x=>x.id===s.dataset.o110role)||{};
   if(!confirm(`تغيير دور «${u.name||u.email}» إلى «${o110Role(s.value)}»؟`)){s.value=u.role;return}
   s.disabled=true;try{await clientAction('user_set',{client_id:c.id,user_id:u.id,role:s.value});toast('تم تغيير الدور.');again()}catch(e){toast(e.message,8000);s.value=u.role;s.disabled=false}});
  const ed=box.querySelector('[data-o110edit]');if(ed)ed.onclick=()=>{sessionStorage.setItem('c82_edit',c.id);go('#admin/clients')};
  const us=box.querySelector('[data-o110use]');if(us)us.onclick=async()=>{us.disabled=true;try{await clientAction('usage',{client_id:c.id});toast('تم تحديث الأرقام.');vClient82(c.id)}catch(e){toast(e.message,8000);us.disabled=false}};
  const sd=box.querySelector('[data-o110send]');if(sd)sd.onclick=async()=>{if(!confirm('سيتم تغيير كلمة مرور المالك وإرسال كلمة جديدة إلى بريده. متابعة؟'))return;sd.disabled=true;try{const r=await clientAction('resend',{client_id:c.id});if(window.pw103&&pw103(r));else toast(r.sent===false?'لم يُرسل البريد: '+r.error:'أُرسلت.',8000);again()}catch(e){toast(e.message,8000);sd.disabled=false}};
}
// the new password, shown once, with ready messages for WhatsApp / e-mail
function pw110(c,u,r){document.getElementById('pw110')?.remove();const name=u.name||r.name||'';
  const txt=`مرحباً ${name}،\nبيانات دخولك إلى Solvix — ${c.name}:\nالرابط: ${r.login_url}\nالبريد: ${r.login_email}\nكلمة المرور: ${r.password}\n\nيُفضّل تغيير كلمة المرور بعد الدخول من قائمة حسابك.`;
  const d=document.createElement('div');d.id='pw110';
  d.innerHTML=`<div class="bx" role="dialog" aria-modal="true"><h5 class="fw-bold">🔑 كلمة المرور الجديدة — ${esc(name||r.login_email)}</h5>
   <div class="alert alert-warning small py-2">تظهر الآن فقط ولا تُحفظ في أي مكان. أرسلها لصاحب الحساب قبل الإغلاق.</div>
   <div class="small text-muted">البريد</div><div class="pv mb-2">${esc(r.login_email)}</div>
   <div class="small text-muted">كلمة المرور</div><div class="pv mb-2" data-pw110="password">${esc(r.password)}</div>
   <div class="small text-muted">رابط الدخول</div><div class="pv mb-3" style="font-size:.8rem">${esc(r.login_url)}</div>
   <div class="input-group input-group-sm mb-2"><input class="form-control" id="pw110P" inputmode="tel" placeholder="جوال صاحب الحساب 05xxxxxxxx" dir="ltr"><button class="btn btn-success" id="pw110W"><i class="bi bi-whatsapp me-1"></i>واتساب</button></div>
   <div class="d-flex flex-wrap gap-2"><button class="btn btn-sm btn-outline-primary" id="pw110M"><i class="bi bi-envelope me-1"></i>بريد</button><button class="btn btn-sm btn-outline-secondary" id="pw110C"><i class="bi bi-clipboard me-1"></i>نسخ الرسالة</button><button class="btn btn-sm btn-dark ms-auto" id="pw110X">إغلاق</button></div></div>`;
  document.body.appendChild(d);
  d.querySelector('#pw110C').onclick=()=>o110Copy(txt);
  d.querySelector('#pw110M').onclick=()=>window.open(`mailto:${encodeURIComponent(r.login_email)}?subject=${encodeURIComponent('بيانات دخولك إلى Solvix')}&body=${encodeURIComponent(txt)}`);
  d.querySelector('#pw110W').onclick=()=>{let p=d.querySelector('#pw110P').value.replace(/[^\d]/g,'');if(/^05\d{8}$/.test(p))p='966'+p.slice(1);window.open('https://wa.me/'+(p||'')+'?text='+encodeURIComponent(txt),'_blank','noopener')};
  d.querySelector('#pw110X').onclick=()=>d.remove()}
</script>
