<style id="nv-nv84">
.m84{overflow:auto}.m84 table{font-size:.86rem}.m84 th,.m84 td{text-align:center;vertical-align:middle;white-space:nowrap}.m84 td:first-child,.m84 th:first-child{text-align:start}
.m84 .cu{font-size:.7rem;border-radius:999px;padding:1px 7px;background:#fef3c7;color:#92400e;margin-inline-start:4px}
.m84 input[disabled]{opacity:.55}.m84 .rep td{background:rgba(124,58,237,.04)}
.t84{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:8px 14px}.t84 label{display:flex;gap:6px;align-items:center;font-size:.9rem}
.mode84{position:fixed;inset-inline-start:12px;bottom:12px;z-index:1040}
</style>
<script id="nv-nv84">
/* NV84 — job titles with a permission matrix, every person on his own projects, the platform team (migration 064).
   Titles: مدير المنصة (sysadmin), مالك المشروع, مدير المشروع, منسق المشروع, مشرف, مدقق, قائد فريق, ممثل الجهة المالكة, ممثل الاستشاري, ممثل العميل.
   (1) the matrix by title (nv_title_perms) is set by the system Admin on the users page; a person's own perms («إدارة النظام») still override it.
   (2) any account except the system Admin may be limited to projects (nv_staff.projects): the database then returns only those
       projects, their buildings and their assets (restrictive policies), so every page and report follows by itself.
   (3) a team leader also gets the field account of the same e-mail and switches between «المراجعة» and «تطبيق الميدان».
   (4) the platform owner gives a person platform pages (clients, contracts, billing, client requests: view / edit) and the clients he sees. */
const KEYS84=[['view','عرض'],['edit','تعديل'],['delete','حذف'],['users','المستخدمون'],['settings','الإعدادات'],['catalog','الدليل والقوائم'],['review','المراجعة والاعتماد'],['export','تصدير'],['import','استيراد'],['backup','نسخ احتياطي']];
const REP84=['client','owner_rep','consultant_rep'];
const PLAT84=[['leads','طلبات العملاء'],['clients','العملاء والمشاريع'],['contracts','العقود'],['billing','الفواتير والمدفوعات'],['support','الدعم الفني']];
/* ---------- the session: platform team access, team leader mode ---------- */
const mode84Key=uid=>'nv84_mode_'+uid;
function m84(me,uid){if(!me||!uid)return me;if(me.staff_role==='leader'&&me.emp&&lsGet(mode84Key(uid),'')==='field'&&!(me.sub&&me.sub.closed))return {...me,role:'tech',perms:me.eperms||[]};return me}
{const _s=Cloud.setMe;Cloud.setMe=async function(me,uid){this.plat84=me&&me.plat&&me.plat.pages&&!me.platform?me.plat:null;this.leader84=!!(me&&me.staff_role==='leader'&&me.emp);return _s.call(this,m84(me,uid),uid)}}
{const _a=afterSignIn;afterSignIn=function(me,em){const uid=Cloud.user&&Cloud.user.id;return _a.call(this,m84(me,uid),em)}}
async function mode84(to){if(!Cloud.on||!Cloud.user)return;await Cloud.sync().catch(()=>{});if(window.flushLabels)await flushLabels();
  if(Cloud.pendingCount()){toast('توجد تعديلات غير مرسلة — انتظر حتى تُرسل ثم بدّل.',6000);return}
  lsSet(mode84Key(Cloud.user.id),to);window.nvBusy&&nvBusy(true);
  try{const c=await Cloud.sb();const me=Cloud.chk(await c.rpc('nv_me'));await Cloud.setMe(me,Cloud.user.id);await Cloud.pull(true);clearSess();
    if(to==='field'&&Cloud.emp){setSess({emp:Cloud.emp.id,school:null,coll:null});go('#employee-data')}else go('#admin');setTimeout(()=>window.sync84&&sync84(),100)}
  catch(e){toast(e.message,6000)}finally{window.nvBusy&&nvBusy(false)}}
window.mode84=mode84;
/* the switch button: the admin pages of a leader, and his field app */
function mode84Btn(){if(!(window.Cloud&&Cloud.on&&Cloud.leader84))return;let b=document.getElementById('mode84');const inField=Cloud.role==='tech';
  const html=`<button type="button" id="mode84" class="btn btn-sm ${inField?'btn-dark':'btn-primary'} mode84 shadow" data-mode84="${inField?'admin':'field'}">${inField?'🧾 المراجعة (لوحة الإدارة)':'🧭 تطبيق الميدان (الجرد)'}</button>`;
  if(b)b.outerHTML=html;else document.body.insertAdjacentHTML('beforeend',html);document.getElementById('mode84').onclick=e=>mode84(e.currentTarget.dataset.mode84)}
window.sync84=sync84;function sync84(){try{if(Cloud.on&&Cloud.leader84&&Cloud.user&&location.hash&&!/^#(login|home|contract|invoice|forgot|reset)/.test(location.hash))mode84Btn();else document.getElementById('mode84')?.remove()}catch(e){}}
addEventListener('hashchange',()=>setTimeout(sync84,60));setInterval(sync84,3000);
/* ---------- platform team: only their pages in the platform group ---------- */
const PHREF84={'#admin/leads':'leads','#admin/clients':'clients','#admin/contracts':'contracts','#admin/pprojects':'clients','#admin/billing':'billing','#admin/support':'support'};
function plat84(page,edit){if(!(window.Cloud&&Cloud.on))return false;if(isSys()&&Cloud.platform!==false)return true;const p=Cloud.plat84&&Cloud.plat84.pages||{};return edit?p[page]==='edit':!!p[page]}
{const _n=navItem;navItem=function(href){const k=PHREF84[href];if(k&&Cloud.plat84&&!(isSys()&&Cloud.platform!==false)&&!plat84(k))return '';return _n.apply(this,arguments)}}
{const _a=adminShell;adminShell=function(active,title,content){if(window.Cloud&&Cloud.on&&Cloud.plat84&&!(isSys()&&Cloud.platform!==false)){
    const h=location.hash.split('?')[0],k=h==='#admin/contracts'?'contracts':h==='#admin/pprojects'||h.startsWith('#admin/pprojects/')?'clients':h.startsWith('#admin/clients')?'clients':h==='#admin/billing'?'billing':h==='#admin/leads'?'leads':'';
    if(k&&!plat84(k))content=emptyBox('bi-eye-slash','هذه الصفحة غير متاحة لحسابك','يحدد مالك المنصة صفحات المنصة التي تظهر لكل عضو في فريقها.',`<a class="btn btn-primary" href="#admin">العودة</a>`);
    else if(k&&!plat84(k,true))content=`<div class="alert alert-secondary py-2 small"><i class="bi bi-eye me-1"></i>صلاحيتك على هذه الصفحة: عرض فقط${Cloud.plat84.clients?' — لعملاء محددين':''}.</div>`+content}
  return _a.call(this,active,title,content)}}

/* ---------- users page: projects for every account, the field account of a team leader, the matrix ---------- */
{const _l=loadStaff;loadStaff=async function(){await _l.apply(this,arguments);const box=$('#staffBox');if(!box||!canUsers()||!Cloud.on)return;
  let rows=[];try{rows=Cloud.chk(await (await Cloud.sb()).from('nv_staff').select('user_id,role,projects,name,email'))||[]}catch(e){return}await P74.load();const me=Cloud.user&&Cloud.user.id;
  for(const u of rows){if(u.role==='sysadmin'||u.user_id===me)continue;const sel=box.querySelector(`[data-role="${CSS.escape(u.user_id)}"]`);if(!sel)continue;const td=sel.closest('tr').lastElementChild;
    if(!td.querySelector('[data-cproj]')&&P74.all().length){const n=u.projects&&u.projects.length;td.insertAdjacentHTML('afterbegin',`<button type="button" class="btn btn-sm ${n?'btn-primary':'btn-outline-primary'} me-1" data-cproj="${esc(u.user_id)}" title="المشاريع التي يعمل عليها ويراها">المشاريع: ${n?nf(n):'الكل'}</button>`)}
    if(u.role==='leader'&&!td.querySelector('[data-f84]')){const has=S.employees.some(e=>(e.email||'').toLowerCase()===(u.email||'').toLowerCase());
      td.insertAdjacentHTML('afterbegin',`<button type="button" class="btn btn-sm ${has?'btn-outline-success':'btn-outline-warning'} me-1" data-f84="${esc(u.user_id)}" title="يجرد بنفس البريد في تطبيق الميدان">🧭 ${has?'حساب ميداني ✓':'حساب ميداني'}</button>`)}}
  $$('[data-cproj]',box).forEach(b=>b.onclick=()=>{const u=rows.find(r=>r.user_id===b.dataset.cproj);if(u)cproj77(u)});
  if($('#fu'))proj84Form($('#fu'));
  $$('[data-f84]',box).forEach(b=>b.onclick=()=>leader84Field(rows.find(r=>r.user_id===b.dataset.f84)));
  if(!$('#m84Card'))box.insertAdjacentHTML('beforeend',`<div class="card shadow-sm border-0 mb-4" id="m84Card"><div class="card-header bg-white py-3"><h3 class="card-title fw-bold mb-0"><i class="bi bi-grid-3x3-gap me-2 text-primary"></i>مصفوفة الصلاحيات حسب المسمى الوظيفي</h3></div><div class="card-body" id="m84Box">${skel(120)}</div></div>`);
  matrix84()}}
async function matrix84(){const box=$('#m84Box');if(!box)return;let L=[];try{L=Cloud.chk(await (await Cloud.sb()).rpc('nv_title_perms_get'))||[]}catch(e){box.innerHTML=`<div class="alert alert-warning small mb-0">المصفوفة غير متاحة: ${esc(/does not exist|schema cache/i.test(e.message)?'شغّل solvix_setup.sql المحدَّث (ترقية 064).':e.message)}</div>`;return}
  const ed=isSys();
  box.innerHTML=`<p class="small text-muted">كل مستخدم يأخذ صلاحيات مسمّاه من هذا الجدول، ثم يمكن تخصيص شخص بعينه من «إدارة النظام». ويعمل كل شخص على المشاريع المحددة له فقط (زر «المشاريع» أعلاه)؛ مدير المنصة (Admin) يرى كل شيء دائماً.${ed?'':' يعدّل الجدولَ مديرُ المنصة.'}</p>
   <div class="m84"><table class="table table-sm table-bordered mb-2" id="m84T"><thead class="bg-light"><tr><th>المسمى</th>${KEYS84.map(([,l])=>`<th>${l}</th>`).join('')}<th>الحسابات</th>${ed?'<th></th>':''}</tr></thead><tbody>
   <tr><td><b>${esc(ROLE_L.sysadmin)} — مدير المنصة</b></td>${KEYS84.map(()=>'<td>✔</td>').join('')}<td>—</td>${ed?'<td></td>':''}</tr>
   ${L.map(r=>{const rep=REP84.includes(r.role),on=new Set(r.perms||[]);return `<tr data-m84="${r.role}" class="${rep?'rep':''}"><td><b>${esc(ROLE_L[r.role]||r.role)}</b>${r.custom?'<span class="cu">مخصّص</span>':''}${rep?'<div class="small text-muted">بوابة العميل: قراءة مشاريعه</div>':''}</td>
     ${KEYS84.map(([k])=>`<td><input type="checkbox" class="form-check-input" data-k="${k}" ${on.has(k)?'checked':''} ${!ed||(rep&&!['view','export'].includes(k))||k==='view'?'disabled':''}></td>`).join('')}
     <td class="num">${nf(r.n||0)}</td>${ed?`<td class="text-nowrap"><button type="button" class="btn btn-sm btn-primary" data-m84s="${r.role}">حفظ</button>${r.custom?` <button type="button" class="btn btn-sm btn-outline-secondary" data-m84r="${r.role}">الافتراضي</button>`:''}</td>`:''}</tr>`}).join('')}</tbody></table></div>`;
  const put=async(role,perms)=>{try{Cloud.chk(await (await Cloud.sb()).rpc('nv_title_perms_set',{p_role:role,p_perms:perms}));toast(perms?'تم حفظ صلاحيات '+(ROLE_L[role]||role)+'.':'عاد المسمى إلى الصلاحيات الافتراضية.');matrix84()}catch(e){toast(e.message,6000)}};
  $$('[data-m84s]',box).forEach(b=>b.onclick=()=>{const tr=b.closest('tr');put(b.dataset.m84s,['view',...$$('input[data-k]',tr).filter(x=>x.checked&&x.dataset.k!=='view').map(x=>x.dataset.k)])});
  $$('[data-m84r]',box).forEach(b=>b.onclick=()=>put(b.dataset.m84r,null))}
/* the team leader's field account: an employee with the same e-mail, linked to his sign-in */
async function leader84Field(u){if(!u)return;const em=(u.email||'').toLowerCase();let e=S.employees.find(x=>(x.email||'').toLowerCase()===em);
  const pw=prompt(`كلمة مرور ${u.name||em} (8 أحرف على الأقل) — ستكون كلمة دخوله للوحة والميدان معاً:`,'');if(pw==null)return;if(pw.length<8)return toast('كلمة المرور 8 أحرف على الأقل.',4000);
  try{if(!e){let num=prompt('الرقم الوظيفي لقائد الفريق في تطبيق الميدان:','');if(num==null)return;num=num.trim();if(!num)return;if(S.employees.some(x=>String(x.number)===num))throw Error('هذا الرقم الوظيفي مستخدم لموظف آخر.');
      e={id:nextId('employees','e'),number:num,name:u.name||em,email:em,created_at:now()};S.employees.push(e);reindex();save('employees');await Cloud.sync();if(Cloud.err)throw Error('لم يُحفظ في قاعدة البيانات: '+Cloud.err.message)}
    Cloud.chk(await (await Cloud.sb()).rpc('nv_emp_set_login',{p_emp:e.id,p_password:pw}));toast(`صار لقائد الفريق حساب ميداني بنفس البريد ${em}. يبدّل بين اللوحة والميدان من الزر أسفل الشاشة.`,8000);vEmployees()}
  catch(er){toast(/management account/.test(er.message)?'شغّل solvix_setup.sql المحدَّث (ترقية 064) أولاً.':er.message,7000)}}
/* a new account: choose his projects at once */
{const _b=bindAddUser;bindAddUser=function(){_b.apply(this,arguments);const f=$('#fu');if(!f||!Cloud.on)return;proj84Form(f)}}
function proj84Form(f){const all=P74.all();if(!all.length||$('#u_proj84')||!document.body.contains(f))return;
  f.querySelector('#u_hint').insertAdjacentHTML('beforebegin',`<div class="mt-3" id="u_proj84" data-for="staff"><label class="form-label fw-bold small">المشاريع التي يعمل عليها</label><div class="t84">
   <label><input type="checkbox" id="u_pall" checked> كل المشاريع</label>${all.map(p=>`<label><input type="checkbox" data-up84="${esc(p.id)}" disabled> ${esc(p.code+' — '+p.name)}</label>`).join('')}</div></div>`);
  const a=$('#u_pall');a.onchange=()=>$$('[data-up84]').forEach(x=>{x.disabled=a.checked;if(a.checked)x.checked=false});
  const sync=()=>{const fld=$('#u_role').value==='field';$('#u_proj84').classList.toggle('d-none',fld||$('#u_role').value==='sysadmin')};$('#u_role').addEventListener('change',sync);sync();
  f.addEventListener('submit',()=>{const role=$('#u_role').value,ids=a.checked?null:$$('[data-up84]').filter(x=>x.checked).map(x=>x.dataset.up84),em=($('#u_email').value||'').trim().toLowerCase();if(role!=='field'&&role!=='sysadmin'&&ids&&ids.length&&em)proj84Apply(em,ids)},true)}
async function proj84Apply(em,ids){/* the new account appears in nv_staff once the form's own call returns: then give him his projects */
  for(let i=0;i<40;i++){await new Promise(r=>setTimeout(r,500));try{const c=await Cloud.sb();const u=(Cloud.chk(await c.from('nv_staff').select('user_id,email'))||[]).find(x=>(x.email||'').toLowerCase()===em);
    if(u){Cloud.chk(await c.rpc('nv_staff_projects',{p_user:u.user_id,p_projects:ids}));if(location.hash.startsWith('#admin/employees'))loadStaff();return}}catch(e){toast('أُضيف الحساب، لكن تعذّر حفظ مشاريعه: '+e.message,7000);return}}}

/* ---------- «إدارة النظام»: the platform team (platform owner only) ---------- */
{const _v=vSystem;vSystem=async function(){const h=location.hash;const r=await _v.apply(this,arguments);if(location.hash!==h||!Cloud.on||!(isSys()&&Cloud.platform)||$('#pt84Card'))return r;
  const at=$('#e83Sys')||$('[data-pane="staff"]');if(!at)return r;
  at.closest('.card,.e83')?.insertAdjacentHTML('afterend',`<div class="card shadow-sm border-0 my-4" id="pt84Card"><div class="card-header bg-white py-3"><h3 class="card-title fw-bold mb-0"><i class="bi bi-people me-2 text-primary"></i>فريق المنصة</h3></div><div class="card-body" id="pt84Box">${skel(80)}</div></div>`);
  team84();return r}}
async function team84(){const box=$('#pt84Box');if(!box)return;let L=[],cl=[];try{const c=await Cloud.sb();L=Cloud.chk(await c.rpc('nv_plat_team_list'))||[];cl=Cloud.chk(await c.rpc('nv_clients_list'))||[]}catch(e){box.innerHTML=`<div class="alert alert-warning small mb-0">${esc(/does not exist|schema cache/i.test(e.message)?'شغّل solvix_setup.sql المحدَّث (ترقية 064) في هذا المشروع.':e.message)}</div>`;return}
  const others=L.filter(u=>!u.platform&&u.user_id!==(Cloud.user&&Cloud.user.id));
  box.innerHTML=`<p class="small text-muted">أنت مالك المنصة. اختر لكل شخص صفحات المنصة التي يراها (عرض أو تعديل) والعملاء الذين يراهم. لا يرى أي شخص صفحات المنصة إلا بهذا الاختيار.</p>
   <div class="table-responsive"><table class="table table-sm align-middle" id="pt84T"><thead class="bg-light"><tr><th>الشخص</th>${PLAT84.map(([,l])=>`<th>${l}</th>`).join('')}<th>العملاء</th><th></th></tr></thead><tbody>
   ${others.map(u=>{const p=u.pages||{},cs=u.clients||null;return `<tr data-pt84="${esc(u.user_id)}"><td><b>${esc(u.name||'')}</b><div class="small text-muted" dir="ltr">${esc(u.email||'')}</div></td>
     ${PLAT84.map(([k])=>`<td><select class="form-select form-select-sm" data-pk="${k}" style="width:auto">${[['none','—'],['view','عرض'],['edit','تعديل']].map(([v,l])=>`<option value="${v}" ${(p[k]||'none')===v?'selected':''}>${l}</option>`).join('')}</select></td>`).join('')}
     <td><button type="button" class="btn btn-sm btn-outline-secondary" data-pc="${esc(u.user_id)}" data-ids="${esc(JSON.stringify(cs))}">${cs?nf(cs.length)+' عميل':'كل العملاء'}</button></td>
     <td><button type="button" class="btn btn-sm btn-primary" data-pts>حفظ</button></td></tr>`}).join('')||`<tr><td colspan="7" class="text-muted small">أضف أولاً حسابات إدارة في هذا المشروع (صفحة المستخدمين) ثم امنحها صفحات المنصة هنا.</td></tr>`}</tbody></table></div>`;
  $$('[data-pc]',box).forEach(b=>b.onclick=()=>{const cur=new Set(JSON.parse(b.dataset.ids||'null')||[]);document.getElementById('pc84')?.remove();
    document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="pc84" tabindex="-1"><div class="modal-dialog modal-dialog-centered modal-lg"><div class="modal-content"><div class="modal-header"><h5 class="modal-title">العملاء الذين يراهم</h5><button type="button" class="btn-close" data-bs-dismiss="modal"></button></div>
     <div class="modal-body"><label class="d-flex gap-2 fw-bold mb-2"><input type="checkbox" id="pc_all" ${cur.size?'':'checked'}> كل العملاء (وما يُضاف لاحقاً)</label><div class="t84">${cl.map(c=>`<label><input type="checkbox" data-pcc="${esc(c.id)}" ${cur.has(c.id)?'checked':''} ${cur.size?'':'disabled'}> ${esc(c.name)}</label>`).join('')}</div></div>
     <div class="modal-footer"><button class="btn btn-primary" id="pc_ok">تم</button></div></div></div></div>`);
    const el=$('#pc84'),m=bootstrap.Modal.getOrCreateInstance(el);el.addEventListener('hidden.bs.modal',()=>el.remove(),{once:true});const a=$('#pc_all');a.onchange=()=>$$('[data-pcc]',el).forEach(x=>{x.disabled=a.checked;if(a.checked)x.checked=false});
    $('#pc_ok').onclick=()=>{const ids=a.checked?null:$$('[data-pcc]',el).filter(x=>x.checked).map(x=>x.dataset.pcc);if(ids&&!ids.length)return toast('اختر عميلاً واحداً على الأقل.',4000);b.dataset.ids=JSON.stringify(ids);b.textContent=ids?nf(ids.length)+' عميل':'كل العملاء';m.hide()};m.show()});
  $$('[data-pts]',box).forEach(b=>b.onclick=async()=>{const tr=b.closest('tr'),pages={};$$('[data-pk]',tr).forEach(s=>{if(s.value!=='none')pages[s.dataset.pk]=s.value});
    const ids=JSON.parse(tr.querySelector('[data-pc]').dataset.ids||'null');
    try{Cloud.chk(await (await Cloud.sb()).rpc('nv_plat_team_set',{p_user:tr.dataset.pt84,p_pages:Object.keys(pages).length?pages:null,p_clients:ids}));toast(Object.keys(pages).length?'تم حفظ صلاحياته على المنصة.':'لم يعد يرى صفحات المنصة.')}catch(e){toast(e.message,6000)}})}
</script>
