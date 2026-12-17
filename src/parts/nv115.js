<style id="nv-nv115-css">
.p115-b{white-space:nowrap}
#p115 .p115-l{display:flex;align-items:center;gap:.6rem;padding:.45rem .6rem;border:1px solid #e2e8f0;border-radius:.6rem;margin-bottom:.4rem;background:#fff}
#p115 .p115-l.chg{border-color:#f59e0b;background:#fffbeb}
#p115 .p115-l .d{margin-inline-start:auto;font-size:.75rem;color:#64748b;white-space:nowrap}
#p115 .p115-l.chg .d{color:#b45309;font-weight:700}
#p115 .p115-l input:disabled+span{color:#94a3b8}
</style>
<script id="nv-nv115">
/* NV115 — every person's own permissions from «المستخدمون» (owner / manager = whoever has «إدارة المستخدمين»):
   the title's permissions (NV84 matrix) are the default, a tick added or removed here overrides it for that person only.
   The database enforces it (migration 084 nv_staff_perms / nv_emp_perms): never yourself, never a system Admin,
   an owner only by an owner, only permissions you have yourself, a representative reads only, «العرض» stays on. */
const P115={tp:null};
async function p115Titles(){if(P115.tp)return P115.tp;let L=[];try{L=Cloud.chk(await (await Cloud.sb()).rpc('nv_title_perms_get'))||[]}catch(e){}
  const m={};for(const r of L)m[r.role]=new Set(r.perms||[]);P115.tp=m;return m}
function p115Def(role,k){role=role==='admin'?'owner':role;if(role==='field')return roleHas('field',k);const m=P115.tp||{};
  if(m[role])return m[role].has(k);if(REP84&&REP84.includes(role))return k==='view'||k==='export';return roleHas(role,k)}
const p115Cnt=o=>o&&typeof o==='object'?Object.keys(o).length:0;
function p115Btn(attr,id,o){const n=p115Cnt(o);return `<button type="button" class="btn btn-sm ${n?'btn-warning':'btn-outline-primary'} me-1 p115-b" ${attr}="${esc(id)}" title="صلاحيات هذا الشخص (الافتراضي من مسمّاه)">🔑 الصلاحيات${n?` (${nf(n)} مخصّصة)`:''}</button>`}
/* the dialog: who = 's' (management account) | 'e' (assessor) */
async function p115Dlg(who,x,done){if(!x)return;await p115Titles();const field=who==='e',role=field?'field':(x.role==='admin'?'owner':x.role),rep=!field&&REP84.includes(role);
  const keys=field?PERMS_FIELD:PERMS_STAFF,cur=Object.assign({},x.perms||{}),sys=isSys();
  const val=k=>k in cur?!!cur[k]:p115Def(role,k);const was=Object.fromEntries(keys.map(([k])=>[k,val(k)]));
  const lock=k=>{if(sys)return rep&&!['view','export'].includes(k)?'reads':'';if(!field&&k==='view')return 'view';if(rep&&!['view','export'].includes(k))return 'reads';
    if(!field&&!val(k)&&!can(k))return 'mine';return ''};
  const LK={view:'العرض لازم — أوقف الحساب من «نشط» بدلاً من ذلك',reads:'ممثل الجهة للقراءة فقط',mine:'لا تملك هذه الصلاحية لتعطيها'};
  $('#p115')?.remove();const d=document.createElement('dialog');d.id='p115';d.className='border-0 rounded-4 shadow p-0';d.style.cssText='width:min(560px,96vw);direction:rtl';
  const draw=()=>{const n=keys.filter(([k])=>val(k)!==p115Def(role,k)).length;
    d.innerHTML=`<div class="p-3 border-bottom d-flex align-items-start gap-2"><div class="me-auto"><div class="fw-bold">🔑 صلاحيات ${esc(x.name||x.email||'')}</div>
      <div class="small text-muted">المسمى: ${esc(ROLE_L[role]||role)} — الافتراضي من مصفوفة المسمّيات، وأي تغيير هنا يخصّه هو فقط.</div></div><button type="button" class="btn-close" data-x></button></div>
     <div class="p-3" style="max-height:60vh;overflow:auto">${keys.map(([k,l])=>{const v=val(k),df=p115Def(role,k),lk=lock(k);
       return `<label class="p115-l ${v!==df?'chg':''}" data-k115="${k}"><input type="checkbox" class="form-check-input m-0" data-k="${k}" ${v?'checked':''} ${lk?'disabled':''} title="${esc(LK[lk]||'')}"><span>${esc(l)}</span>
       <span class="d">${v!==df?(v?'➕ مُضافة له':'➖ محذوفة منه'):`افتراضي المسمى: ${df?'✔':'✖'}`}</span></label>`}).join('')}</div>
     <div class="p-3 border-top d-flex flex-wrap gap-2 align-items-center"><span class="small text-muted me-auto" data-kpi="p115" data-val="${n}">${n?`${nf(n)} صلاحية مخصّصة`:'مطابق لافتراضي المسمى'}</span>
      <button type="button" class="btn btn-outline-secondary btn-sm" data-def ${n?'':'disabled'}>↩️ الرجوع لافتراضي المسمى</button><button type="button" class="btn btn-primary btn-sm" data-save>💾 حفظ</button></div>`;
    $$('[data-k]',d).forEach(c=>c.onchange=()=>{const k=c.dataset.k;if(c.checked===p115Def(role,k))delete cur[k];else cur[k]=c.checked;draw()});
    d.querySelector('[data-x]').onclick=()=>d.close();
    d.querySelector('[data-def]').onclick=()=>{for(const k of Object.keys(cur))delete cur[k];draw()};
    d.querySelector('[data-save]').onclick=async()=>{const o=Object.keys(cur).length?cur:null;
      try{const c=await Cloud.sb();if(field)Cloud.chk(await c.rpc('nv_emp_perms',{p_emp:x.id,p_perms:o}));else Cloud.chk(await c.rpc('nv_staff_perms',{p_user:x.user_id,p_perms:o}));
        x.perms=o;if(field){const e=get('employees',x.id);if(e)e.perms=o}toast(o?'تم حفظ صلاحيات '+(x.name||x.email)+'.':'عادت صلاحياته إلى افتراضي المسمى.',3000);d.close();done&&done();
        const L=Object.fromEntries(keys),ch=keys.filter(([k])=>val(k)!==was[k]).map(([k,l])=>(val(k)?'➕ أُضيفت لك صلاحية: ':'➖ أُزيلت منك صلاحية: ')+l);
        if(ch.length)cr115Tell({name:x.name||x.email,email:field?(x.email||('الرقم الوظيفي '+x.number)):x.email,role:ROLE_L[role]||role,changes:ch})}
      catch(e){toast(p115Msg(e.message),7000)}}};
  draw();document.body.appendChild(d);d.addEventListener('close',()=>d.remove());d.showModal()}
function p115Msg(m){m=String(m||'');return /do not have/.test(m)?'لا يمكنك إعطاء صلاحية لا تملكها أنت.':/only an owner/.test(m)?'صلاحيات مالك المشروع يغيّرها مالك فقط.':/own permissions/.test(m)?'لا يمكنك تغيير صلاحياتك أنت.':
  /view is required/.test(m)?'«العرض» لازم — لإيقاف الشخص استخدم «نشط».':/reads only/.test(m)?'ممثل الجهة للقراءة فقط.':/only the system Admin|not allowed/.test(m)?'تحتاج صلاحية «إدارة المستخدمين». إن ظهرت لك هذه الرسالة وأنت مالك المشروع فشغّل solvix_setup.sql المحدَّث (ترقية 084).':m}
/* management accounts: a button on every row the caller may change */
{const _l=loadStaff;loadStaff=async function(){await _l.apply(this,arguments);const box=$('#staffBox');if(!box||!Cloud.on||!(canUsers()||isSys()))return;
  let rows=[];try{rows=Cloud.chk(await (await Cloud.sb()).from('nv_staff').select('user_id,role,perms,name,email'))||[]}catch(e){return}
  const me=Cloud.user&&Cloud.user.id,own=isOwnerRole();
  for(const u of rows){if(u.role==='sysadmin'||u.user_id===me)continue;if(!isSys()&&!own&&(u.role==='owner'||u.role==='admin'))continue;
    const sel=box.querySelector(`[data-role="${CSS.escape(u.user_id)}"]`);if(!sel)continue;const td=sel.closest('tr').lastElementChild;
    if(!td.querySelector('[data-p115s]'))td.insertAdjacentHTML('afterbegin',p115Btn('data-p115s',u.user_id,u.perms))}
  $$('[data-p115s]',box).forEach(b=>b.onclick=()=>p115Dlg('s',rows.find(r=>r.user_id===b.dataset.p115s),()=>vEmployees()));
  const t=$('#m84Box p.small');if(t&&!t.dataset.p115){t.dataset.p115=1;t.innerHTML=t.innerHTML.replace('من «إدارة النظام»','من زر «🔑 الصلاحيات» بجانب كل مستخدم (يضيف له أو يحذف منه صلاحية)')}}}
/* assessors: the button next to «كلمة المرور» in the field-team table (redrawn by paging / filters) */
function p115Field(){const t=$('#nvt-employees');if(!t||!Cloud.on||!(canUsers()||isSys()))return;
  for(const b of t.querySelectorAll('[data-setpw]')){const td=b.parentElement;if(td.querySelector('[data-p115e]'))continue;const e=get('employees',b.dataset.setpw);if(!e)continue;
    b.insertAdjacentHTML('beforebegin',p115Btn('data-p115e',e.id,e.perms))}}
document.addEventListener('click',e=>{const b=e.target.closest('[data-p115e]');if(!b)return;e.preventDefault();const x=get('employees',b.dataset.p115e);
  p115Dlg('e',x,()=>{const n=p115Cnt(x&&x.perms);b.className=`btn btn-sm ${n?'btn-warning':'btn-outline-primary'} me-1 p115-b`;b.textContent='🔑 الصلاحيات'+(n?` (${nf(n)} مخصّصة)`:'')})});
{let tm=0;new MutationObserver(()=>{if(tm)return;tm=setTimeout(()=>{tm=0;try{p115Field()}catch(e){}},150)}).observe(document.documentElement,{childList:true,subtree:true})}

/* ---------- the login message by WhatsApp / e-mail: a new account, a new password, or any change to the account ---------- */
/* cr105 (NV105) knew only «حساب جديد». u.kind = new | reset | edit; edit has no password (u.changes = lines), u.stop = account stopped. */
const PH115='nv115_ph';
const ph115Get=k=>{try{return (JSON.parse(localStorage.getItem(PH115)||'{}')||{})[String(k||'').toLowerCase()]||''}catch(e){return ''}};
const ph115Set=(k,v)=>{try{const m=JSON.parse(localStorage.getItem(PH115)||'{}')||{};m[String(k||'').toLowerCase()]=v;localStorage.setItem(PH115,JSON.stringify(m))}catch(e){}};
{const _t=cr105Text;cr105Text=function(u){const kind=u&&u.kind||'new';if(kind==='new')return _t.apply(this,arguments);const app=(S.settings&&S.settings.app_name)||'Solvix';
  const ch=(u.changes||[]).map(x=>'• '+x).join('\n');
  if(kind==='reset')return `مرحباً ${u.name}،\n\nتم تعيين كلمة مرور جديدة لحسابك في منصة ${app}.\n\nرابط الدخول:\n${cr105Link()}\n\nالبريد الإلكتروني: ${u.email}\nكلمة المرور الجديدة: ${u.pw}\n\nبعد الدخول غيّرها من القائمة ← «تغيير كلمة المرور».\n\nلأي استفسار استخدم «الدعم الفني» داخل المنصة.`;
  return `مرحباً ${u.name}،\n\nتم تحديث بيانات حسابك في منصة ${app}:\n${ch||'• تحديث بيانات الحساب'}\n\n${u.stop?'':`رابط الدخول:\n${cr105Link()}\n\nالبريد الإلكتروني: ${u.email}${u.pw?`\nكلمة المرور: ${u.pw}`:'\nكلمة المرور: كما هي (لم تتغير)'}\n\n`}لأي استفسار استخدم «الدعم الفني» داخل المنصة.`}}
{const _c=cr105;cr105=function(u){if(!u)return;const kind=u.kind||'new';const v=Object.assign({},u);if(kind==='edit'&&!v.pw)v.pw=' ';
  _c.call(this,v);const d=$('#cr105');if(!d)return;if(kind==='edit'&&!u.pw)v.pw='';
  const h=d.querySelector('.cr-h');if(h)h.textContent=(kind==='reset'?'🔑 إرسال كلمة المرور الجديدة إلى ':kind==='edit'?'✏️ إبلاغ بتحديث الحساب إلى ':'📨 إرسال بيانات الدخول إلى ')+u.name;
  if(kind==='edit'){const t=d.querySelector('#cr105T');const txt=cr105Text(u);if(t)t.textContent=txt;const note=d.querySelector('.cr-b .small.text-muted');if(note)note.textContent='الرسالة تُفتح جاهزة في واتساب أو في بريدك لترسلها بنفسك. لم تتغير كلمة المرور.';
    /* the links were built from the text with the placeholder password: rebuild them from the edit text */
    const P=d.querySelector('#cr105P'),E=d.querySelector('#cr105E'),subj=`تحديث حسابك في ${(S.settings&&S.settings.app_name)||'Solvix'}`;
    const upd=()=>{const ph=cr105Phone(P.value),em=E.value.trim();d.querySelector('#cr105W').href='https://wa.me/'+(ph||'')+'?text='+encodeURIComponent(txt);
      d.querySelector('#cr105M').href='mailto:'+encodeURIComponent(em)+'?subject='+encodeURIComponent(subj)+'&body='+encodeURIComponent(txt);
      d.querySelector('#cr105G').href='https://mail.google.com/mail/?view=cm&fs=1&to='+encodeURIComponent(em)+'&su='+encodeURIComponent(subj)+'&body='+encodeURIComponent(txt)};
    P.oninput=upd;E.oninput=upd;d.querySelector('#cr105C').onclick=async e=>{try{await navigator.clipboard.writeText(txt);e.target.textContent='✅ نُسخت'}catch{prompt('انسخ الرسالة:',txt)}};d.__upd=upd}
  /* the phone used last time for this person is filled in, and remembered when the message is sent */
  const P=d.querySelector('#cr105P'),key=u.email||u.name;const old=ph115Get(key);if(P&&old&&!P.value){P.value=old;P.dispatchEvent(new Event('input'))}
  const W=d.querySelector('#cr105W');if(W)W.addEventListener('click',()=>{if(P&&cr105Phone(P.value))ph115Set(key,P.value.trim())})};window.cr105=cr105}
/* called after a change is saved: role, activation, permissions (staff) / name, number, e-mail (assessor) */
window.cr115Tell=u=>cr105(Object.assign({kind:'edit'},u));
window.cr115Emp=(e,o)=>{const ch=[];if(o.name!==e.name)ch.push(`الاسم: ${e.name}`);if(String(o.number)!==String(e.number))ch.push(`الرقم الوظيفي: ${e.number}`);
  if((o.email||'')!==(e.email||''))ch.push(`البريد الإلكتروني للدخول: ${e.email||'—'}`);if(!ch.length)return;
  cr115Tell({name:e.name,email:e.email||('الرقم الوظيفي '+e.number),role:ROLE_L.field||'مُقيِّم',changes:ch})};
</script>
