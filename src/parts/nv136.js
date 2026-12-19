<style>
.lp58 .t136{max-width:650px;margin:auto;border:1px solid #dbe4ef;background:#fff;border-radius:18px;padding:clamp(18px,4vw,32px);box-shadow:0 10px 30px #1427430b;color:#172b4d}
.lp58 .t136 label{display:grid;gap:6px;font-weight:700;margin:12px 0}
.lp58 .t136 label[hidden]{display:none!important}.lp58 .t136 input{width:100%;border:1px solid #cbd5e1;border-radius:10px;padding:12px;background:#fff;color:#172b4d;font:inherit}
.lp58 .t136 p{color:#52647e;line-height:1.7}.lp58 .t136 .btn{margin:8px 0;justify-content:center}.lp58 .t136status{min-height:24px;color:#963d28}
</style>
<script id="nv136">
/* Public verification and provision from manually stocked, isolated slots only. */
let T136={id:null,step:0};
async function trial136Call(body){const c=await ct76Client();const {data,error}=await c.functions.invoke('client-manager',{body});if(error){let msg='تعذر تنفيذ الطلب حالياً. جرّب مرة أخرى أو تواصل معنا.';try{const j=await error.context.json();if(j.state==='invalid')msg='رمز التحقق غير صحيح.'}catch(e){}return {ok:false,error:msg}}return data||{ok:false,error:'تعذر الاتصال'};}
function trial136Shell(){return '<section class="t136" id="trial136"></section>'}
function trial136Draw(){const b=$('#trial136');if(!b)return;
 if(T136.step===0)b.innerHTML=`<h2>ابدأ تجربتك المجانية</h2><p>7 أيام من تفعيل المساحة، بلا بطاقة دفع. إذا لم تتوفر مساحة جاهزة يمكنك إرسال طلب إلى الفريق.</p><form id="t136form"><label>اسم المسؤول<input name="name" required maxlength="120" autocomplete="name"></label><label>اسم الجهة<input name="company" required maxlength="160" autocomplete="organization"></label><label>البريد الإلكتروني<input name="email" type="email" required maxlength="254" autocomplete="email" dir="ltr"></label><label hidden>Website<input name="website" tabindex="-1" autocomplete="off"></label><button class="btn pri" type="submit">أرسل رمز التأكيد</button></form><div class="t136status" role="status"></div><a href="#home/request?path=saas-trial">اطلب تجهيز مساحة من الفريق</a> · <a href="#login">لدي حساب بالفعل</a>`;
 else if(T136.step===1)b.innerHTML=`<h2>تحقق من بريدك وأنشئ كلمة المرور</h2><p>أدخل الرمز المرسل لبريدك خلال 10 دقائق. تبدأ المدة بعد تفعيل المساحة.</p><form id="t136form"><label>رمز التحقق<input name="code" required pattern="[0-9]{6}" inputmode="numeric" autocomplete="one-time-code" maxlength="6" dir="ltr"></label><label>كلمة مرور الحساب<input name="password" required type="password" minlength="10" maxlength="72" autocomplete="new-password" dir="ltr"></label><button class="btn pri" type="submit">فعّل تجربتي</button></form><div class="t136status" role="status"></div><button type="button" class="btn out" id="t136again">إرسال رمز جديد</button><a href="#home/request?path=saas-trial">اطلب مساعدة</a>`;
 else return;
 const f=$('#t136form');f.onsubmit=async e=>{e.preventDefault();const button=f.querySelector('button[type=submit]'),status=b.querySelector('.t136status');button.disabled=true;status.textContent='جارٍ المعالجة…';const d=Object.fromEntries(new FormData(f));try{
  const r=await trial136Call(T136.step===0?{action:'trial_start',...d}:{action:'trial_finish',id:T136.id,code:d.code,password:d.password});if(!b.isConnected)return;
  if(!r.ok){status.textContent=r.error||'تعذر إكمال العملية.';if(r.state==='pending'){f.remove();T136.id=null;T136.step=2}return}
  if(T136.step===0){T136={id:r.id,step:1};trial136Draw()}
  else{T136={id:null,step:2};b.innerHTML=`<h2>تم تفعيل تجربتك</h2><p>تبدأ السبعة أيام الآن. سجّل الدخول بالبريد وكلمة المرور التي اخترتها.</p><a class="btn pri" href="${esc(r.login_url)}">ادخل إلى مساحة العمل</a>`}
 }catch(e){status.textContent='تعذر الاتصال. يمكنك إرسال طلب تجربة من الفريق.'}finally{button.disabled=false}};
 const again=$('#t136again');if(again)again.onclick=()=>{T136={id:null,step:0};trial136Draw()};
}
LP58_P.splice(Math.max(1,LP58_P.findIndex(([k])=>k==='request')),0,['signup','ابدأ مجاناً']);
LP58_H.signup=['تجربة مجانية','ابدأ العمل مع Solvix','سجّل بياناتك، تحقق من بريدك، واحصل على مساحة جاهزة عندما تكون متوفرة.'];
LP58_IC.signup='✦';LP58_T.signup='تجربة مجانية حقيقية 7 أيام عند توفر مساحة جاهزة';
{const prev=sec58;sec58=function(k){return k==='signup'?trial136Shell():prev.apply(this,arguments)}}
{const prev=vHome58;vHome58=function(sub){T136={id:null,step:0};const r=prev.apply(this,arguments);if(sub==='signup')trial136Draw();return r}}
{const prev=cta58;cta58=function(){return /^#home\/signup(?:\?|$)/.test(location.hash)?'':prev.apply(this,arguments)}}
/* Provider-only pool settings. Keys never listed or stored in browser storage. */
async function pool136Draw(box){
 if(!box||!box.isConnected)return;box.innerHTML='<div class="card-body">جارٍ تحميل المساحات…</div>';
 try{const r=await clientAction('trial_pool_list');if(!box.isConnected)return;const slots=r.slots||[],m=r.metrics||{},ready=m.ready??slots.filter(s=>!s.claimed_at).length;
 box.innerHTML=`<div class="card-body"><h3 class="card-title">مساحات التجربة الذاتية</h3><p class="small text-muted">أضف مشاريع Supabase مستقلة وفارغة ومثبتة فيها قاعدة Solvix. كل مساحة تستخدم مرة واحدة، ولا تُنشأ قواعد أو رسوم استضافة تلقائياً.</p><div class="row g-2 mb-3"><div class="col-6"><div class="border rounded-3 p-2"><b class="fs-3">${ready}</b><div>جاهزة للتفعيل</div></div></div><div class="col-6"><div class="border rounded-3 p-2"><b class="fs-3">${m.claimed??slots.length-ready}</b><div>محجوزة (لا تعاد للمخزون)</div></div></div><div class="col-6"><div class="border rounded-3 p-2"><b class="fs-3">${m.active??"—"}</b><div>تجارب ذاتية نشطة</div></div></div><div class="col-6"><div class="border rounded-3 p-2"><b class="fs-3">${m.expired??"—"}</b><div>تجارب ذاتية منتهية</div></div></div><div class="col-12"><div class="border rounded-3 p-2"><b class="fs-3">${m.upgraded??"—"}</b><div>ترقيات مدفوعة موثقة ${m.claimed?" • "+Math.round(100*m.upgraded/m.claimed)+"% من المحجوزة":""}</div></div></div></div>
 <form id="pool136form" class="row g-2"><div class="col-md-4"><label class="form-label">مشروع Supabase</label><input class="form-control" type="url" name="project_url" required dir="ltr"></div><div class="col-md-4"><label class="form-label">المفتاح العام</label><input class="form-control" name="publishable_key" required dir="ltr"></div><div class="col-md-4"><label class="form-label">المفتاح السري</label><input class="form-control" type="password" name="service_key" required autocomplete="new-password" dir="ltr"></div>
 ${[['max_assets','الأصول',50,1,10000],['max_schools','المباني',2,1,50],['max_staff','الإدارة',2,1,10],['max_field','المُقيّمون',2,0,10]].map(([k,l,v,min,max])=>`<div class="col-6 col-md-3"><label class="form-label">${l}</label><input class="form-control" name="${k}" type="number" min="${min}" max="${max}" step="1" value="${v}" required></div>`).join('')}
 <div><button class="btn btn-primary" type="submit">إضافة مساحة جاهزة</button></div></form><div class="small mt-2" id="pool136status" role="status"></div>
 <div class="table-responsive mt-3"><table class="table table-sm"><thead><tr><th>مشروع</th><th>حالة</th><th>الأصول</th><th></th></tr></thead><tbody>${slots.map(s=>`<tr><td dir="ltr">${esc(s.project_url)}</td><td>${s.claimed_at?'محجوزة':'جاهزة'}</td><td>${s.max_assets}</td><td>${s.claimed_at?'':`<button class="btn btn-outline-danger btn-sm" data-pool136remove="${esc(s.id)}">إزالة</button>`}</td></tr>`).join('')}</tbody></table></div></div>`;
 const f=$('#pool136form');f.onsubmit=async e=>{e.preventDefault();const btn=f.querySelector('button'),d=Object.fromEntries(new FormData(f)),secret=d.service_key;delete d.service_key;f.elements.service_key.value='';btn.disabled=true;try{await clientAction('trial_pool_add',{slot:{...d,portal_url:location.origin+location.pathname},service_key:secret});await pool136Draw(box)}catch(e){$('#pool136status').textContent=e.message}finally{btn.disabled=false}};
 box.querySelectorAll('[data-pool136remove]').forEach(b=>b.onclick=async()=>{if(!confirm('إزالة المساحة من قائمة التجارب الجاهزة؟ لا يحذف هذا مشروع Supabase.'))return;b.disabled=true;try{await clientAction('trial_pool_remove',{id:b.dataset.pool136remove});await pool136Draw(box)}catch(e){alert(e.message);b.disabled=false}});
 }catch(e){box.innerHTML='<div class="card-body"><h3 class="card-title">مساحات التجربة الذاتية</h3><p class="text-muted">لم تُفعّل بعد: تأكد من الترحيل 095 ودالة client-manager المحدثة.</p></div>'}
}
{const prev=vClients;vClients=async function(){const r=await prev.apply(this,arguments);if(location.hash.split('?')[0]!=='#admin/clients'||!isSys()||Cloud.platform===false||!$('#clientBox'))return r;const box=document.createElement('div');box.className='card mb-3';box.dataset.pool136='1';$('#clientBox').prepend(box);pool136Draw(box);return r}}
</script>
