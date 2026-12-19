<style id="nv-nv128">
#pv128 .pv-steps{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:12px}
#pv128 .pv-steps span{flex:1;min-width:120px;text-align:center;border-radius:10px;padding:6px 8px;font-size:13px;font-weight:700;background:#f1f5f9;color:#64748b}
#pv128 .pv-steps span.done{background:#dcfce7;color:#166534}#pv128 .pv-steps span.cur{background:#dbeafe;color:#1d4ed8}
#pv128 .pv-help{background:#f8fafc;border:1px solid #e2e8f0;border-radius:10px;padding:10px 12px;font-size:13.5px}
#pv128 .pv-help ol{margin:0;padding-inline-start:18px}
#pv128 .pv-log div{font-size:13.5px}
.lp58 .rq126 .q127 .sp128{background:#eff6ff;border:1px solid #bfdbfe;border-radius:14px;padding:14px;color:#1e3a8a;font-weight:700;margin-bottom:10px}
.lp58 .rq126 .q127 .sp128.ok{background:#ecfdf5;border-color:#a7f3d0;color:#065f46}
</style>
<script id="nv-nv128">
/* NV128 — a paid price request becomes a client, with the platform owner's approval (migration 093 + client-manager «create» with
   request_id). In «طلبات الأسعار» a paid request has «🚀 تجهيز المساحة» (platform owner): 1) approve, 2) a new client from the request
   draft + the new Supabase project of the client (address, public key, secret key — kept encrypted by client-manager), or link to the
   owner's existing client, 3) the project of the request is registered and sent to the client database, and the buildings of his file are
   imported. The client's request page then shows where his space is (the password goes by e-mail with the welcome message). */
const PV128={d:null,id:null};
const pv128Own=()=>typeof isSys==='function'&&isSys()&&Cloud.platform!==false;
function pv128Err(m){m=String(m||'');const M=[['request not paid','الطلب غير مدفوع بعد.'],['request not approved','وافق على الطلب أولاً.'],['request linked to another client','الطلب مرتبط بعميل آخر.'],
  ['only the platform owner','لمالك المنصة فقط.'],['project code in use','رمز المشروع مستخدم لهذا العميل.'],['request not linked','اربط الطلب بعميل أولاً.']];const x=M.find(([k])=>m.includes(k));return x?x[1]:m}
{const _d=rq125Draw;rq125Draw=function(){_d.apply(this,arguments);const L=RQ125.list||[];if(!pv128Own())return;
  document.querySelectorAll('#rq125T tr[data-rqrow]').forEach(tr=>{const r=L.find(x=>x.id===tr.dataset.rqrow);if(!r)return;const td=tr.children[0];if(td.querySelector('[data-pv128],[data-pv128c]'))return;
    if(r.status==='paid'||(r.status==='won'&&!r.provisioned_at&&r.linked_at))td.insertAdjacentHTML('beforeend',`<div class="mt-1"><button type="button" class="btn btn-sm btn-success" data-pv128="${esc(r.id)}">🚀 ${r.status==='paid'?(r.approved_at?'متابعة تجهيز المساحة':'موافقة وتجهيز المساحة'):'إكمال نقل المشروع'}</button></div>`);
    else if(r.client)td.insertAdjacentHTML('beforeend',`<div class="small mt-1" data-pv128c><a href="#admin/clients/${esc(r.client.id)}">🏢 ${esc(r.client.name)} (${esc(r.client.code||'')})</a>${r.provisioned_at?' · ✅ جُهّزت المساحة':''}</div>`)});
  document.querySelectorAll('[data-pv128]').forEach(b=>b.onclick=()=>pv128Open(b.dataset.pv128))}}
async function pv128Open(id){PV128.id=id;let m=$('#pv128');if(!m){document.body.insertAdjacentHTML('beforeend',`<div class="modal fade" id="pv128" tabindex="-1"><div class="modal-dialog modal-lg modal-dialog-scrollable"><div class="modal-content" dir="rtl">
  <div class="modal-header"><h5 class="modal-title">🚀 تجهيز مساحة العميل</h5><button type="button" class="btn-close ms-0 me-auto" data-bs-dismiss="modal"></button></div><div class="modal-body" id="pv128b"></div></div></div></div>`);m=$('#pv128');
  m.addEventListener('hidden.bs.modal',()=>{if(location.hash.startsWith('#admin/requests')&&typeof vRequests125==='function')vRequests125()})}
  $('#pv128b').innerHTML=skel(220);bootstrap.Modal.getOrCreateInstance(m).show();
  try{PV128.d=await rq125Rpc('nv_request_draft',{p_id:id});pv128Draw()}catch(e){$('#pv128b').innerHTML=`<div class="alert alert-warning">${esc(/schema cache|Could not find/.test(e.message)?'شغّل الترحيل 093 (solvix_setup.sql المحدَّث) في مشروع المنصة الرئيسي.':pv128Err(e.message))}</div>`}}
function pv128Draw(){const d=PV128.d,b=$('#pv128b');if(!b||!d)return;const st=!d.approved_at?1:!d.linked_at?2:!d.provisioned_at?3:4;
  const steps=['الموافقة','العميل والقاعدة','المشروع والمباني','تم'].map((t,i)=>`<span class="${i+1<st?'done':i+1===st?'cur':''}">${i+1<st?'✅ ':''}${t}</span>`).join('');
  const head=`<div class="pv-steps" data-kpi="pv128" data-val="${st}">${steps}</div><div class="small text-muted mb-2">الطلب <b dir="ltr">${esc(d.code)}</b> · رمز المالك <b dir="ltr">${esc(d.owner_code)}</b> · ${d.mode==='rent'?'تأجير المنصة':'الخدمة الكاملة'} · عرض <span dir="ltr">${esc((d.quote||{}).no||'—')}</span> · ${pc125Money((d.quote||{}).total)} ر.س${d.contract?` · عقد <span dir="ltr">${esc(d.contract.no)}</span>`:''}</div>`;
  let body='';const C=d.client||{},P=d.project||{};
  if(st===1)body=`<p>الطلب مدفوع. بموافقتك تُنشأ للعميل مساحة مستقلة ويُرسل له بريد ببيانات الدخول.</p><label class="form-label">ملاحظة (اختياري)</label><input class="form-control mb-2" id="pv128n" maxlength="500"><button class="btn btn-success" id="pv128ok">✅ أوافق على تجهيز المساحة</button>`;
  else if(st===2){const ex=d.existing;const f=(k,l,v,t='text',x='')=>`<div class="col-md-6"><label class="form-label small mb-0">${l}</label><input class="form-control form-control-sm" data-pv="${k}" type="${t}" value="${esc(v??'')}" ${x}></div>`;
    body=`${ex?`<div class="alert alert-info">لهذا المالك عميل قائم: <b>${esc(ex.name)}</b> (${esc(ex.code||'')})${ex.provisioned?' — مساحته جاهزة':''}. يمكنك ربط الطلب به كمشروع جديد بدون قاعدة جديدة.<div class="mt-2"><button class="btn btn-primary btn-sm" data-pv128link="${esc(ex.id)}">🔗 ربط الطلب بهذا العميل</button></div></div><p class="small text-muted">أو أنشئ له مساحة جديدة مستقلة:</p>`:''}
     <div class="pv-help mb-2"><b>قبل الإنشاء:</b><ol><li>أنشئ مشروعاً جديداً فارغاً في Supabase لهذا العميل.</li><li>شغّل فيه ملف <span dir="ltr">solvix_setup.sql</span> كاملاً.</li><li>انسخ عنوان المشروع والمفتاح العام (publishable) والمفتاح السري (secret) من Settings ← API Keys.</li></ol></div>
     <div class="row g-2">${f('name','اسم العميل',C.name)}${f('contact_name','اسم المسؤول',C.contact_name)}${f('email','بريد الدخول',C.email,'email','dir="ltr"')}${f('cc','نسخ CC (اختياري)','','text','dir="ltr"')}
      ${f('starts_at','بداية الاشتراك',String(C.starts_at||'').slice(0,10),'date')}${f('ends_at','نهاية الاشتراك',String(C.ends_at||'').slice(0,10),'date')}
      ${f('max_assets','حد الأصول (فارغ = بلا حد)',C.max_assets,'number')}${f('max_schools','حد المباني',C.max_schools,'number')}${f('max_staff','حسابات الإدارة',C.max_staff,'number')}${f('max_projects','المشاريع المفتوحة',C.max_projects,'number')}
      ${f('max_client','حسابات ممثلي العميل',C.max_client,'number')}${f('portal_url','رابط المنصة',location.origin+location.pathname,'url','dir="ltr"')}</div>
     <div class="form-check mt-2"><input class="form-check-input" type="checkbox" id="pv128so" ${C.signoff?'checked':''}><label class="form-check-label" for="pv128so">اعتماد التسليم من ممثل العميل</label></div>
     ${C.modules?`<div class="small text-muted mt-1">الأجزاء المشتراة: ${Object.keys(C.modules).map(k=>esc((typeof MOD75!=='undefined'&&MOD75[k])||k)).join('، ')}</div>`:''}
     <h6 class="mt-3">قاعدة العميل الجديدة</h6><div class="row g-2">${f('project_url','عنوان المشروع','','url','dir="ltr" placeholder="https://xxxx.supabase.co"')}${f('publishable_key','المفتاح العام','','text','dir="ltr" placeholder="sb_publishable_…"')}
      <div class="col-12"><label class="form-label small mb-0">المفتاح السري (يُحفظ مشفّراً ولا يُعرض مرة أخرى)</label><input class="form-control form-control-sm" id="pv128sk" type="password" dir="ltr" autocomplete="off" placeholder="sb_secret_…"></div></div>
     <button class="btn btn-success mt-3" id="pv128go">🚀 إنشاء العميل وتجهيز قاعدته</button>`}
  else if(st===3)body=`<p>العميل مرتبط${d.existing?`: <a href="#admin/clients/${esc(d.client_id)}">${esc(d.existing.name)}</a>`:''}. الخطوة الأخيرة: إنشاء مشروع الطلب في قاعدته${d.buildings_rows?` ونقل <b>${d.buildings_rows}</b> مبنى من ملفه`:''}.</p>
     <div class="row g-2"><div class="col-md-4"><label class="form-label small mb-0">رمز المشروع</label><input class="form-control form-control-sm bg-light" id="pv128pc" dir="ltr" readonly tabindex="-1" value="" placeholder="يُعطى تلقائياً من كود المالك"></div><div class="col-md-8"><label class="form-label small mb-0">اسم المشروع</label><input class="form-control form-control-sm" id="pv128pn" value="${esc(P.name)}"></div></div>
     <button class="btn btn-success mt-3" id="pv128pj">📦 إنشاء المشروع ونقل المباني</button>`;
  else body=`<div class="alert alert-success" data-pv128done>✅ جُهّزت المساحة${d.provisioned_at?' — '+esc(new Date(d.provisioned_at).toLocaleString('en-GB',{timeZone:'Asia/Riyadh'})):''}.</div><a class="btn btn-outline-primary btn-sm" href="#admin/clients/${esc(d.client_id)}" data-bs-dismiss="modal">🏢 ملف العميل</a>${d.cproj_id?` <a class="btn btn-outline-primary btn-sm" href="#admin/pprojects/${esc(d.cproj_id)}" data-bs-dismiss="modal">📁 المشروع</a>`:''}`;
  b.innerHTML=head+body+`<div class="pv-log mt-2" id="pv128l" role="status"></div>`;pv128Bind()}
function pv128Log(t,k){const l=$('#pv128l');l&&l.insertAdjacentHTML('beforeend',`<div class="${k==='bad'?'text-danger':k==='ok'?'text-success':'text-muted'}">${esc(t)}</div>`)}
function pv128Bind(){const d=PV128.d,id=PV128.id,busy=(b,on)=>{if(b){b.disabled=on}};
  const ok=$('#pv128ok');ok&&(ok.onclick=async()=>{busy(ok,true);try{PV128.d=await rq125Rpc('nv_request_approve',{p_id:id,p_note:$('#pv128n').value});toast('✅ تمت الموافقة');pv128Draw()}catch(e){pv128Log(pv128Err(e.message),'bad');busy(ok,false)}});
  document.querySelectorAll('[data-pv128link]').forEach(b=>b.onclick=async()=>{if(!confirm('ربط الطلب بهذا العميل القائم دون إنشاء قاعدة جديدة؟'))return;busy(b,true);
    try{await rq125Rpc('nv_request_client_link',{p_request:id,p_client:b.dataset.pv128link});PV128.d=await rq125Rpc('nv_request_draft',{p_id:id});pv128Draw()}catch(e){pv128Log(pv128Err(e.message),'bad');busy(b,false)}});
  const go=$('#pv128go');go&&(go.onclick=async()=>{const v={};document.querySelectorAll('#pv128b [data-pv]').forEach(x=>v[x.dataset.pv]=x.value.trim());const sk=$('#pv128sk').value.trim();
    if(!v.project_url||!v.publishable_key||!sk)return pv128Log('أدخل عنوان مشروع العميل ومفتاحيه.','bad');
    const client={...v,plan:'custom',grace_days:(d.client||{}).grace_days??7,modules:(d.client||{}).modules||null,signoff:$('#pv128so').checked,
      starts_at:v.starts_at?v.starts_at+'T00:00:00+03:00':null,ends_at:v.ends_at?v.ends_at+'T23:59:59+03:00':null};
    busy(go,true);pv128Log('⏳ جارٍ إنشاء العميل وتجهيز قاعدته وإرسال بيانات الدخول…');
    try{const r=await clientAction('create',{client,service_key:sk,request_id:id});$('#pv128sk').value='';pv128Log('✅ أُنشئ العميل وجُهّزت قاعدته'+(r.sent?' وأُرسل بريد الدخول.':'.'),'ok');if(r.warning)pv128Log(r.warning);
      if(window.pw103&&r.password)pw103(r);PV128.d=await rq125Rpc('nv_request_draft',{p_id:id});pv128Draw()}
    catch(e){pv128Log(pv128Err(e.message),'bad');busy(go,false);try{const x=await rq125Rpc('nv_request_draft',{p_id:id});if(x.linked_at){PV128.d=x;pv128Draw();pv128Log('أُنشئ العميل وارتبط بالطلب، لكن تعذّر إكمال التجهيز: أعد المحاولة من «العملاء» ← «تجهيز».','bad')}}catch(_){}}});
  const pj=$('#pv128pj');pj&&(pj.onclick=async()=>{busy(pj,true);const P=d.project||{};
    try{let cp=d.cproj_id;
      if(!cp){const reg=await b78Rpc('nv_cproj_list').catch(()=>null);const hit=Array.isArray(reg)&&reg.find(x=>x.client_id===d.client_id&&String(x.name||'').trim()===$('#pv128pn').value.trim()&&x.kind===P.kind);
        cp=hit?hit.id:(await b78Rpc('nv_cproj_save',{p:{client_id:d.client_id,name:$('#pv128pn').value.trim(),kind:P.kind,starts_on:String(P.starts_on||'').slice(0,10)||null,ends_on:String(P.ends_on||'').slice(0,10)||null,notes:P.notes||''}})).id;
        pv128Log('✅ سُجّل المشروع في سجل المشاريع.','ok')}
      const pu=await clientAction('project_push',{client_id:d.client_id,project_id:cp});pv128Log('✅ أُرسل المشروع إلى قاعدة العميل.'+(pu.warning?' '+pu.warning:''),'ok');
      const rows=await rq125Rpc('nv_request_buildings',{p_id:id});let add=0,upd=0,err=[];
      for(let i=0;i<rows.length;i+=300){const r=await clientAction('schools_import',{client_id:d.client_id,project_id:pu.remote_id||null,rows:rows.slice(i,i+300)});add+=r.added||0;upd+=r.updated||0;err=err.concat(r.errors||[])}
      if(rows.length)pv128Log(`✅ المباني: أُضيف ${add}، حُدّث ${upd}${err.length?`، لم يُنقل ${err.length}`:''}.`,err.length?'bad':'ok');
      PV128.d=await rq125Rpc('nv_request_done',{p_id:id,p_cproj:cp});pv128Draw()}
    catch(e){pv128Log(pv128Err(e.message),'bad');busy(pj,false)}})}

/* NV137: when an eligible paid rental request is linked to a trial, upgrade the existing space. */
{const prev=pv128Draw;pv128Draw=function(){const r=prev.apply(this,arguments),d=PV128.d,b=$('#pv128b');if(!d||!b||d.mode!=='rent'||!d.client_id||!d.linked_at||d.provisioned_at||!pv128Own())return r;
 (async()=>{try{const clients=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[],c=clients.find(x=>x.id===d.client_id);if(!c||c.plan!=='trial'||PV128.d!==d||!b.isConnected)return;
 const card=document.createElement('div');card.className='alert alert-info mt-3';card.innerHTML='<b>ترقية مساحة التجربة الحالية</b><p class="small mb-2">تحتفظ بالبيانات والحسابات نفسها. تُفعّل الباقة فقط بعد تحقق الخادم من الطلب المدفوع والموافق عليه. حد المستخدمين من عرض السعر، وزّعه بين الإدارة والميدان.</p><button type="button" class="btn btn-primary" data-trialupgrade>تفعيل الباقة المدفوعة على نفس المساحة</button>';
 b.prepend(card);const old=b.querySelector('#pv128pj');if(old)old.disabled=true;const btn=card.querySelector('button');btn.onclick=async()=>{const raw=prompt('عدد حسابات الميدان من إجمالي المستخدمين المشتراة (مع ترك حساب إدارة واحد على الأقل)','0');if(raw===null)return;const field_seats=Number(raw.trim());if(raw.trim()===''||!Number.isSafeInteger(field_seats)||field_seats<0){alert('أدخل عدداً صحيحاً');return}if(!confirm('تفعيل الاشتراك المدفوع للعميل الحالي دون إنشاء قاعدة جديدة؟'))return;btn.disabled=true;try{await clientAction('trial_upgrade',{client_id:c.id,request_id:d.id,field_seats});PV128.d=await rq125Rpc('nv_request_draft',{p_id:d.id});pv128Draw();toast('تمت ترقية المساحة الحالية.')}catch(e){alert(e.message);btn.disabled=false}};
 }catch(e){}})();return r}}
/* the client's request page: approved / his space is ready */
const SP128={tok:'',v:null};
{const _q=q127Draw;q127Draw=function(){_q.apply(this,arguments);const d=PC127.deal;if(!d||!['paid','won'].includes(d.status))return;
  const put=()=>{const b=$('#rq127');if(!b||b.querySelector('[data-sp128]'))return;const s=SP128.v;if(!s)return;
    let h='';if(s.ready){const link=location.origin+location.pathname.replace(/index\.html$/,'')+'?project='+encodeURIComponent(btoa(unescape(encodeURIComponent(JSON.stringify({url:s.project_url,key:s.publishable_key})))))+'#login';
      h=`<div class="sp128 ok" data-sp128="ready">🎉 مساحتك جاهزة${s.name?' — '+esc(s.name):''}. ادخل بحساب ${esc(s.email)}؛ استخدم بيانات الدخول المعتادة إذا كان لديك حساب قائم.<div class="acts"><a class="btn pri" href="${esc(link)}" data-sp128l>🔐 الدخول إلى مساحتي</a></div><div style="font-weight:500;font-size:13px;margin-top:6px">احفظ هذا الرابط؛ هو رابط مساحتك الخاصة (رمز المالك ${esc(s.code||'')}).</div></div>`}
    else h=`<div class="sp128" data-sp128="${s.approved?'approved':'wait'}">${s.approved?'✅ وافقنا على طلبك، ونجهّز مساحتك الآن؛ يصلك بريد ببيانات الدخول.':'⏳ استلمنا الدفع، ونراجع الطلب لتجهيز مساحتك.'}</div>`;
    const h3=b.querySelector('h3');h3?h3.insertAdjacentHTML('afterend',h):b.insertAdjacentHTML('afterbegin',h)};
  if(SP128.tok===PC126.tok&&SP128.v)return put();
  pc125Rpc('nv_request_space',{p_token:PC126.tok}).then(v=>{SP128.tok=PC126.tok;SP128.v=v;put()}).catch(()=>{})}}
Object.assign(RQ126_ST,{won:'تم الاتفاق — مساحتك جاهزة أو قيد التجهيز'});
</script>
