<style id="nv-nv66">
/* NV66 — «مطابقة الحصر الميداني مع سجل الأصول»: built on the NV44 cycle page (.l44 styles) */
.l44-check{display:flex!important;align-items:center;gap:8px;font-weight:700}
.l44-check input{width:auto!important}
.r66-cards{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:10px;margin:14px 0}
.r66-cards button{text-align:start;padding:14px!important;border-radius:12px!important;color:inherit!important}
.r66-cards button b{display:block;font-size:26px;line-height:1.2}
.r66-cards button small{display:block;color:var(--bs-secondary-color,#718198);font-size:11.5px}
.r66-cards button.on{outline:3px solid #315fe9;outline-offset:-3px}
.r66-cards .matched b{color:#197750}.r66-cards .moved b{color:#986414}.r66-cards .unregistered b{color:#315fe9}.r66-cards .not_found b{color:#b63351}.r66-cards .review b{color:#7c3aed}.r66-cards .not_checked b{color:#64748b}
.r66-cards .exceptions{background:#fff7ed!important;border-color:#fdba74!important}.r66-cards .exceptions b{color:#c2410c}
.l44-pill.matched{background:#e6f6ed;color:#197750}.l44-pill.unregistered{background:#e8eeff;color:#315fe9}.l44-pill.not_found{background:#ffebef;color:#b63351}
.r66-rooms label.locked{background:#fffbeb;border-color:#fde68a}.r66-rooms select{margin-inline-start:6px;font:inherit;font-size:.85em;border-radius:8px;padding:1px 4px}
.l44-pill.review{background:#f3e8ff;color:#6d28d9}.l44-pill.not_checked{background:#edf2f8;color:#5c6c83}
.r66-rooms{display:flex;flex-wrap:wrap;gap:8px;margin:8px 0}
.r66-rooms label{display:inline-flex;align-items:center;gap:6px;border:1px solid #dde6f2;border-radius:999px;padding:5px 12px;font-size:12.5px;background:var(--bs-body-bg,#fff)}
.r66-rooms label.done{background:#e6f6ed;border-color:#9ad7b5}
.r66-rooms input{width:auto}
.r66-box{border:1px solid var(--bs-border-color,#dde6f2);border-radius:14px;padding:14px;margin:12px 0;background:var(--bs-body-bg,#fff)}
.r66-box h3{font-size:15px;margin:0 0 10px}
.r66-why{display:block;color:var(--bs-secondary-color,#718198);font-size:11px;margin-top:3px}
.r66-set{font-size:11.5px}.r66-set b.ok{color:#197750}.r66-set b.no{color:#b63351}.r66-set b.open{color:#986414}
.r66-tools{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin:8px 0}
.r66-tools input,.r66-tools select{padding:8px 10px;border:1px solid #d5dfec;border-radius:9px;font:inherit;font-size:13px;background:var(--bs-body-bg,#fff);color:inherit}
.r66-ph{width:56px;height:42px;object-fit:cover;border-radius:6px;cursor:pointer}
.r66-prev{max-height:60vh;overflow:auto;border:1px solid #dde6f2;border-radius:10px;margin:10px 0}
.r66-prev table{min-width:0!important}
@media(max-width:800px){.r66-cards{grid-template-columns:repeat(2,minmax(0,1fr))}}
</style>
<script id="nv-nv66">
/* NV66 — «مطابقة الحصر الميداني مع سجل الأصول» (migration 055). A reconciliation session is an NV44 inventory cycle started from a plan
   marked «جلسة مطابقة» (with an optional asset category): vCycle44 hands such a cycle to vRecon66. The field supervisor reads codes
   (QR / the Solvix number / the customer asset number → nv_recon_scan; the NV44 camera l44Camera is reused), records assets without a
   readable code (serial + supporting data → nv_recon_entry) and marks rooms finished (nv_recon_room). The reviewer (permission review)
   settles each exception through nv_recon_settle — only an approval changes the register (documented move / new asset); nothing is deleted.
   importPreview66(out) = the preview step of the existing Excel import (admin.js importCollections) before anything is added. */
window.SCHEMA_EXPECT=(window.SCHEMA_EXPECT||[]).concat([{m:'055',name:'مطابقة الحصر الميداني مع سجل الأصول'}]);
const R66={f:'',q:'',data:null,
 st:{matched:'مطابق',moved:'موجود بموقع مختلف',unregistered:'موجود ميدانيًا وغير مسجل',not_found:'مدرج ولم يُعثر عليه',review:'يحتاج مراجعة',not_checked:'لم يُفحص'},
 act:{confirm_match:'تأكيد المطابقة',update_location:'تحديث الموقع في السجل',add_asset:'إضافة الأصل للسجل',keep_open:'إبقاء الحالة مفتوحة',confirm_missing:'تأكيد عدم العثور (دون حذف)'},
 actions(it){const st=it.status,a=[];if(st==='moved')a.push('update_location');if(st==='unregistered'&&it.key.startsWith('e:')&&!(it.settlement&&it.settlement.decision==='approved'&&it.settlement.action==='add_asset'))a.push('add_asset');
  if(st==='not_found')a.push('confirm_missing');if(st==='review'&&(it.candidates||[]).length)a.push('confirm_match');if(st!=='matched'&&st!=='not_checked')a.push('keep_open');return a}};
function place66(a){if(!a)return '—';return [(get('schools',a.school_id)||{}).name||'',a.floor,a.room_number?('غرفة '+a.room_number):''].filter(Boolean).join(' / ')}
function label66(it){const r=it.ref,s=it.seen||{};if(r)return (r.no?assetLabel(r):'')+(r.tag?` · ${r.tag}`:'');return s.code?('رمز: '+s.code):s.serial?('تسلسلي: '+s.serial):'أصل بلا رمز'}
function type66(it){const t=(it.ref&&it.ref.type_id)||(it.seen&&it.seen.type_id);return t?((get('types',t)||{}).ar||t):'—'}
async function up66(file){if(!file)return null;const b=await resizeImage(file,1600,.82);const k='rc-'+uid();const c=await Cloud.sb();const {error}=await c.storage.from('nv-photos').upload(k+'.jpg',b,{contentType:'image/jpeg',upsert:false});if(error)throw new Error('تعذر رفع الصورة: '+error.message);try{await IDB.put('photos',k,b)}catch(e){}return k}
async function vRecon66(bundle,id){const hash=location.hash;let d;if(R66.cy!==id){R66.cy=id;R66.msg='';R66.loc=null;R66.f='';R66.q=''}
  try{d=await L44.rpc('nv_recon_result',{p_cycle:id})}catch(e){if(location.hash!==hash)return;return l44Shell('جلسة المطابقة',`<p class="l44-note l44-error">${esc(/nv_recon_result|schema cache|does not exist|Could not find/.test(e.message)?'يلزم تشغيل migrations/055_reconcile.sql في قاعدة هذا المشروع.':e.message)}</p><a href="${Cloud.role==='tech'?'#inventory44':'#admin/inventory44'}">العودة</a>`)}
  if(location.hash!==hash)return;R66.data=d;const c=d.cycle,k=d.counts,editable=c.status==='open'&&L44.canScan(c);
  const back=Cloud.role==='tech'?'#inventory44':'#admin/inventory44',cat=c.category_id?((get('categories',c.category_id)||{}).ar||c.category_id):'كل الفئات';
  const card=(key,l,n,sub)=>`<button type="button" class="${key} ${R66.f===key?'on':''}" data-r66f="${key}"><small>${l}</small><b>${num(n)}</b>${sub?`<small>${sub}</small>`:''}</button>`;
  l44Shell('جلسة مطابقة — '+c.name,`<div class="l44-tools"><div><h2>${esc(c.name)} ${l44Pill(c.status)}</h2><small>المشروع: <b>${esc(d.project||appName())}</b> · ${esc((get('schools',c.building_id)||{}).name||c.building_id)} · الفئة: ${esc(cat)} · السجل المرجعي: ${num(k.reference)} أصل (لقطة ${esc(fmtDT(c.opened_at))}) · المسؤول: ${esc(empName(c.owner_id))}</small></div>
   <div class="l44-actions"><a class="l44-btn" href="${back}">الخطط والجلسات</a><button id="r66-refresh">تحديث</button>${can('export')?'<button id="r66-export">تصدير Excel</button>':''}${c.status==='open'&&can('review')?'<button id="r66-close">إغلاق الجلسة</button>':''}</div></div>
   <div class="l44-note">النتائج الميدانية تُسجَّل داخل الجلسة ولا تغيّر السجل المعتمد. المطابقة بالرقم الفريد أو QR أولًا، ثم الرقم التسلسلي مع بيانات مساندة كاقتراح للمراجع فقط. الغرفة التي لم يكتمل حصرها تظهر أصولها «لم يُفحص»، وبعد «اكتمل حصر الغرفة» يصبح غير الموجود «مدرج ولم يُعثر عليه». الغرفة المقفلة أو التي تعذّر دخولها تبقى أصولها «لم تُفحص» دائماً، حتى بعد إغلاق الجلسة. إذا أشار الرمز لوحدة والرقم التسلسلي يخص وحدة أخرى يُحال البند «يحتاج مراجعة» دون نقل أو ربط تلقائي. لا يتغير السجل إلا بعد اعتماد التسوية، ولا يُحذف أي أصل.</div>
   <div class="r66-cards" data-kpi="recon" data-val="${[k.matched,k.moved,k.unregistered,k.not_found,k.review,k.not_checked,k.exceptions,k.open].join(',')}">
    ${card('matched',R66.st.matched,k.matched)}${card('moved',R66.st.moved,k.moved)}${card('unregistered',R66.st.unregistered,k.unregistered)}${card('not_found',R66.st.not_found,k.not_found,'بعد اكتمال حصر الغرفة')}
    ${card('review',R66.st.review,k.review,'رمز مكرر، تعارض الرمز والتسلسلي، أكثر من احتمال')}${card('not_checked',R66.st.not_checked,k.not_checked,k.locked?`منها ${num(k.locked)} في غرف مقفلة`:'غرف لم يكتمل حصرها')}${card('exceptions','إجمالي الاستثناءات',k.exceptions,'')}${card('open','استثناءات مفتوحة',k.open,'لم تُعتمد تسويتها')}</div>
   ${editable?`<div class="r66-box l44-scan" id="r66-field"><h3>تسجيل نتيجة ميدانية</h3><form id="l44-scan-form" class="l44-form">${l44Input('floor','الدور الفعلي',R66.loc?.floor||'')}${l44Input('room_number','رقم الغرفة الفعلي',R66.loc?.room_number||'')}${l44Select('room_name_id','اسم الغرفة',S.rooms.map(r=>[r.id,r.ar]),R66.loc?.room_name_id||'',false)}${l44Select('condition_id','الحالة الفنية',S.conditions.map(r=>[r.id,r.ar]),'',false)}
     <label class="l44-wide">رقم الأصل أو QR (رقم Solvix أو رقم أصل العميل)<input name="code" id="r66-code" autocomplete="off" dir="ltr" placeholder="10100000012 أو AC-4"></label>
     <label class="l44-wide">الرقم التسلسلي من لوحة البيانات (اختياري — يُقارن بالوحدة التي يشير لها الرمز)<input name="serial" id="r87-serial" autocomplete="off" dir="ltr" placeholder="SN-…"></label>
     <div class="l44-actions l44-wide"><button type="submit" class="l44-primary">تسجيل الرمز</button><button type="button" id="r66-cam">📷 مسح QR بالكاميرا</button><button type="button" id="r66-nocode">أصل بلا رمز مقروء…</button></div></form>
     <video id="l44-video" hidden playsinline muted style="width:100%;max-width:420px;border-radius:12px;margin-top:8px"></video><p class="l44-result" id="l44-feedback" aria-live="polite">${esc(R66.msg||'')}</p></div>`:''}
   <div class="r66-box"><h3>غرف النطاق ${editable?'— علّم الغرفة عند اكتمال حصرها':''}</h3><div class="r66-rooms">${(d.rooms||[]).map(r=>{const st=r.state||(r.done?'done':'');return `<label class="${st==='done'?'done':st==='locked'?'locked':''}" data-r87st="${st}">${esc(r.floor)} / ${esc(r.room_number)} <small>(${num(r.assets)} أصل)</small>
     <select data-r87room="${esc(r.floor)}|${esc(r.room_number)}" ${editable?'':'disabled'} aria-label="حالة الغرفة ${esc(r.floor)} / ${esc(r.room_number)}"><option value="" ${!st?'selected':''}>لم يكتمل حصرها</option><option value="done" ${st==='done'?'selected':''}>✓ اكتمل الحصر</option><option value="locked" ${st==='locked'?'selected':''}>🔒 مقفلة / تعذّر الدخول</option></select>
     ${st==='locked'?`<small class="r66-why">🔒 لم تُفحص: ${esc(r.reason||'')}${r.photo?` <img data-photo="${esc(r.photo)}" class="r66-ph" alt="">`:''}</small>`:''}</label>`}).join('')||'<span class="l44-note">لا توجد غرف في السجل المرجعي.</span>'}</div></div>
   <div class="r66-box"><h3>النتائج</h3><div class="r66-tools"><input id="r66-q" placeholder="بحث: رقم، تسلسلي، نوع، غرفة…" value="${esc(R66.q)}"><select id="r66-f"><option value="">كل الحالات</option>${Object.entries(R66.st).map(([v,l])=>`<option value="${v}" ${R66.f===v?'selected':''}>${l}</option>`).join('')}<option value="exceptions" ${R66.f==='exceptions'?'selected':''}>كل الاستثناءات</option><option value="open" ${R66.f==='open'?'selected':''}>الاستثناءات المفتوحة</option></select><span id="r66-n" class="r66-why"></span></div>
    <div style="overflow:auto"><table><thead><tr><th>الأصل</th><th>النوع</th><th>النتيجة</th><th>في السجل</th><th>في الميدان</th><th>صورة</th><th>التسوية</th><th></th></tr></thead><tbody id="r66-rows"></tbody></table></div></div>
   ${d.history.length?`<div class="r66-box"><h3>سجل التسويات (من اعتمد ومتى وما الذي تغيّر)</h3><div style="overflow:auto"><table><thead><tr><th>الوقت</th><th>البند</th><th>الإجراء</th><th>القرار</th><th>بواسطة</th><th>الملاحظة</th><th>ما تغيّر</th></tr></thead><tbody>${d.history.map(h=>`<tr><td>${esc(fmtDT(h.at))}</td><td><bdi>${esc((()=>{const it=d.items.find(x=>x.key===h.item_key)||d.items.find(x=>x.ref&&x.ref.id===h.target_asset);return it?label66(it):(h.after_data&&h.after_data.no?assetLabel(h.after_data):h.target_asset||'—')})())}</bdi></td><td>${esc(R66.act[h.action]||h.action)}</td><td>${h.decision==='approved'?'<b style="color:#197750">معتمدة</b>':'<b style="color:#b63351">مرفوضة</b>'}</td><td>${esc(h.actor_label||'')}</td><td>${esc(h.note)}</td><td>${esc(change66(h))}</td></tr>`).join('')}</tbody></table></div></div>`:''}`);
  draw66();
  $$('[data-r66f]').forEach(b=>b.onclick=()=>{R66.f=R66.f===b.dataset.r66f?'':b.dataset.r66f;$$('[data-r66f]').forEach(x=>x.classList.toggle('on',x.dataset.r66f===R66.f));$('#r66-f').value=R66.f;draw66()});
  $('#r66-f').onchange=e=>{R66.f=e.target.value;$$('[data-r66f]').forEach(x=>x.classList.toggle('on',x.dataset.r66f===R66.f));draw66()};
  $('#r66-q').oninput=e=>{R66.q=e.target.value;draw66()};
  $('#r66-refresh').onclick=()=>vRecon66(bundle,id);
  if($('#r66-export'))$('#r66-export').onclick=()=>export66(d);
  if($('#r66-close'))$('#r66-close').onclick=async()=>{const reason=prompt(`إغلاق الجلسة؟ ${num(k.not_checked-(k.locked||0))} أصل لم يُفحص سيصبح «مدرج ولم يُعثر عليه»${k.locked?`، و${num(k.locked)} أصل في غرف مقفلة يبقى «لم يُفحص»`:''}. اكتب سبب / محضر الإغلاق:`);if(reason===null)return;try{await L44.rpc('nv_inventory_close44',{p_id:id,p_reason:reason});await vRecon66(bundle,id)}catch(e){alert(e.message)}};
  $$('[data-r87room]').forEach(x=>{const was=x.value;x.onchange=async()=>{const [f,r]=x.dataset.r87room.split('|'),v=x.value;
   const put=async(reason,photo)=>{try{await L44.rpc('nv_recon_room_state',{p_cycle:id,p_floor:f,p_room:r,p_state:v||null,p_reason:reason||'',p_photo:photo||null})}
     catch(e){if(/nv_recon_room_state|schema cache|Could not find/.test(e.message)&&v!=='locked')await L44.rpc('nv_recon_room',{p_cycle:id,p_floor:f,p_room:r,p_done:v==='done'});else throw e}};
   if(v==='locked'){x.value=was;return l44Dialog('غرفة مقفلة — '+f+' / '+r,`<p class="l44-note">أصول هذه الغرفة تبقى «لم تُفحص» ولا تُعد مفقودة، حتى بعد إغلاق الجلسة. سجّل السبب وصورة الباب إن أمكن.</p><div class="l44-form">
     ${l44Select('why','السبب',[['الغرفة مقفلة ولا يوجد مفتاح','مقفلة ولا يوجد مفتاح'],['الدخول غير مسموح','الدخول غير مسموح'],['الغرفة مشغولة (اختبار، اجتماع…)','مشغولة'],['خطر أو أعمال إنشائية','خطر / أعمال إنشائية'],['other','سبب آخر…']],'الغرفة مقفلة ولا يوجد مفتاح')}
     ${l44Input('note','تفاصيل (مطلوبة للسبب الآخر)','','text',false)}<label class="l44-wide">صورة الباب / الغرفة (اختيارية)<input type="file" name="photo" accept="image/*" capture="environment"></label></div>`,async fd=>{
     const w=fd.get('why'),n=String(fd.get('note')||'').trim(),reason=w==='other'?n:(n?w+' — '+n:w);if(reason.length<3)throw new Error('اكتب سبب تعذّر دخول الغرفة');
     const ph=fd.get('photo');await put(reason,ph&&ph.size?await up66(ph):null);await vRecon66(bundle,id)})}
   x.disabled=true;try{await put();await vRecon66(bundle,id)}catch(e){alert(e.message);x.value=was;x.disabled=false}}});
  if(editable){const form=$('#l44-scan-form');const loc=()=>{const fd=new FormData(form);return Object.fromEntries(['floor','room_number','room_name_id','condition_id'].map(k=>[k,fd.get(k)||null]))};
   const send=async text=>{const out=$('#l44-feedback'),l=loc();if(!l.floor||!l.room_number){out.textContent='حدد الدور والغرفة الفعليين أولًا.';return}R66.loc=l;let no=null;try{no=L44.no(text)}catch(e){no=null}
    const sr=($('#r87-serial')||{}).value||'';const r=await L44.rpc('nv_recon_scan',{p_cycle:id,p_code:String(text).trim(),p_no:no,p_actual:sr.trim()?Object.assign({},l,{serial:sr.trim()}):l});if($('#r87-serial'))$('#r87-serial').value='';
    out.className='l44-result';R66.msg=out.textContent={seen:'✓ سُجّل: ',duplicate:'مسجل سابقًا في نفس الموقع: ',dup_code:'⚠️ رمز مكرر — قُرئ في موقع آخر، أُحيل للمراجعة: ',unknown:'⚠️ رقم غير موجود في السجل — أُحيل للمراجعة: ',ambiguous:'⚠️ رقم مسجل لأكثر من أصل — أُحيل للمراجعة: ',conflict:'⚠️ تعارض: الرقم التسلسلي لا يخص الوحدة التي يشير لها الرمز — أُحيل للمراجعة دون نقل أو ربط: '}[r.result]+String(text).trim();
    if(navigator.vibrate)navigator.vibrate(r.result==='seen'?60:[60,60,60]);$('#r66-code').value='';if(r.result!=='duplicate'){const keep=R66.loc;await vRecon66(bundle,id);R66.loc=keep}};
   form.onsubmit=async e=>{e.preventDefault();const t=$('#r66-code').value.trim();if(!t)return;try{await send(t)}catch(er){$('#l44-feedback').textContent=er.message}};
   $('#r66-cam').onclick=()=>l44Camera(async t=>{try{await send(t)}catch(er){$('#l44-feedback').textContent=er.message}});
   $('#r66-nocode').onclick=()=>entry66(c,id,loc(),()=>vRecon66(bundle,id))}}
function change66(h){const b=h.before_data||{},a=h.after_data||{};if(h.decision!=='approved')return 'لم يتغير السجل';
  if(h.action==='update_location')return `الموقع: ${place66(b)} ← ${place66(a)}`;if(h.action==='add_asset')return `أصل جديد ${a.no?assetLabel(a):''} · ${a.serial||''}`;
  if(h.action==='confirm_match')return 'رُبطت النتيجة الميدانية بالأصل (دون تعديل السجل)';return 'لم يتغير السجل'}
function rows66(){const d=R66.data;if(!d)return [];const q=norm(R66.q||'');return d.items.filter(it=>(!R66.f||(R66.f==='exceptions'?it.exception:R66.f==='open'?it.open:it.status===R66.f))&&(!q||norm([label66(it),type66(it),place66(it.ref),place66(it.seen),it.why,(it.seen||{}).serial,(it.ref||{}).serial,(it.seen||{}).note].join(' ')).includes(q)))}
function draw66(){const d=R66.data,box=$('#r66-rows');if(!box)return;const list=rows66();$('#r66-n').textContent=`${num(list.length)} من ${num(d.items.length)}`;
  box.innerHTML=list.map(it=>{const s=it.settlement,acts=d.can_settle?R66.actions(it):[];return `<tr data-r66key="${esc(it.key)}" data-st="${it.status}"><td><bdi>${esc(label66(it))}</bdi>${(it.ref&&it.ref.serial)?`<small class="r66-why">تسلسلي: ${esc(it.ref.serial)}</small>`:''}</td><td>${esc(type66(it))}</td>
   <td>${l44Pill(it.status).replace(/>[^<]*<\/span>$/,'>'+esc(R66.st[it.status])+'</span>')}${it.why?`<span class="r66-why">${esc(it.why)}</span>`:''}${(it.candidates||[]).length?`<span class="r66-why">المرشحون: ${it.candidates.map(x=>esc(assetLabel(x)+' · '+place66(x))).join(' ، ')}</span>`:''}</td>
   <td>${esc(place66(it.ref))}</td><td>${it.seen?esc(place66(it.seen))+`<span class="r66-why">${esc([it.seen.serial?'تسلسلي '+it.seen.serial:'',it.seen.by||'',it.seen.at?fmtDT(it.seen.at):''].filter(Boolean).join(' · '))}</span>`:'—'}</td>
   <td>${it.seen&&it.seen.photo?`<img data-photo="${esc(it.seen.photo)}" class="r66-ph" alt="">`:''}</td>
   <td class="r66-set">${s?`<b class="${s.decision==='approved'?(s.action==='keep_open'?'open':'ok'):'no'}">${esc(R66.act[s.action]||s.action)} — ${s.decision==='approved'?'معتمدة':'مرفوضة'}</b><br>${esc(s.actor_label||'')} · ${esc(fmtDT(s.at))}${s.photo?` <img data-photo="${esc(s.photo)}" class="r66-ph" alt="">`:''}`:it.exception?'<b class="open">مفتوحة</b>':'—'}</td>
   <td>${acts.length&&it.open?`<button data-r66settle="${esc(it.key)}">تسوية…</button>`:''}</td></tr>`}).join('')||'<tr><td colspan="8">لا توجد نتائج في هذا التصنيف.</td></tr>';
  $$('[data-r66settle]').forEach(b=>b.onclick=()=>settle66(d.items.find(x=>x.key===b.dataset.r66settle)));hydratePhotos(box)}
function entry66(c,id,loc,done){const types=S.types.filter(t=>!c.category_id||t.cat===c.category_id).sort((a,b)=>a.ar.localeCompare(b.ar,'ar'));
  l44Dialog('أصل بلا رمز مقروء',`<p class="l44-note">يُسجَّل داخل الجلسة فقط. يُقترح ربطه بأصل في السجل إذا طابق الرقم التسلسلي مع النوع أو الماركة أو الموديل، ويقرر المراجع. إن لم يطابق شيئًا يظهر «موجود ميدانيًا وغير مسجل».</p><div class="l44-form">
   ${l44Input('floor','الدور الفعلي',loc.floor||'')}${l44Input('room_number','رقم الغرفة الفعلي',loc.room_number||'')}${l44Select('room_name_id','اسم الغرفة',S.rooms.map(r=>[r.id,r.ar]),loc.room_name_id||'',false)}${l44Select('condition_id','الحالة الفنية',S.conditions.map(r=>[r.id,r.ar]),loc.condition_id||'',false)}
   ${l44Input('serial','الرقم التسلسلي','','text',false)}${l44Select('type_id','نوع الأصل',types.map(t=>[t.id,t.ar]),'',false)}${l44Input('brand','الماركة','','text',false)}${l44Input('model','الموديل','','text',false)}
   ${l44Select('label_state','ملصق QR',[['none','لا يوجد ملصق'],['unreadable','ملصق تالف / غير مقروء']],'none')}${l44Select('plate_state','لوحة البيانات',[['ok','مقروءة'],['unreadable','غير مقروءة'],['none','لا توجد لوحة']],'ok')}
   <label class="l44-wide">صورة الأصل (اختيارية)<input type="file" name="photo" accept="image/*" capture="environment"></label>${l44Input('note','ملاحظة','','text',false)}</div>`,async fd=>{
   const p=Object.fromEntries(['floor','room_number','room_name_id','condition_id','serial','type_id','brand','model','label_state','plate_state','note'].map(k=>[k,fd.get(k)||'']));
   const f=fd.get('photo');if(f&&f.size)p.photo=await up66(f);await L44.rpc('nv_recon_entry',{p_cycle:id,p});done()})}
function settle66(it){if(!it)return;const acts=R66.actions(it);const d=R66.data;
  l44Dialog('تسوية — '+label66(it),`<p class="l44-note"><b>${esc(R66.st[it.status])}</b>${it.why?' — '+esc(it.why):''}<br>في السجل: ${esc(place66(it.ref))} · في الميدان: ${esc(place66(it.seen))}</p><div class="l44-form">
   ${l44Select('action','الإجراء',acts.map(a=>[a,R66.act[a]]),acts[0])}
   ${(it.candidates||[]).length?l44Select('target','الأصل المطابق (من المرشحين)',it.candidates.map(x=>[x.id,assetLabel(x)+' · '+(x.serial||'')+' · '+place66(x)]),'',false):''}
   ${l44Select('decision','القرار',[['approved','اعتماد — يُطبّق على السجل'],['rejected','رفض — يبقى السجل كما هو']],'approved')}
   <label class="l44-wide">ملاحظة التسوية (مطلوبة)<textarea name="note" required minlength="3" maxlength="1000"></textarea></label>
   <label class="l44-wide">صورة داعمة (اختيارية)<input type="file" name="photo" accept="image/*"></label></div>
   <p class="l44-note">لا يُحذف أي أصل. «تحديث الموقع» يُسجَّل نقلًا موثقًا (الموقعان والسبب ومن اعتمد)، و«إضافة الأصل» تنشئ أصلًا جديدًا برقم جديد، والرفض لا يغيّر شيئًا.</p>`,async fd=>{
   const f=fd.get('photo');const photo=f&&f.size?await up66(f):null;
   await L44.rpc('nv_recon_settle',{p_cycle:d.cycle.id,p_key:it.key,p_action:fd.get('action'),p_decision:fd.get('decision'),p_note:fd.get('note'),p_photo:photo,p_target:fd.get('target')||null});
   if(['update_location','add_asset'].includes(fd.get('action'))&&fd.get('decision')==='approved')await L44.assetsChanged().catch(()=>{});
   await vRecon66(L44.active,d.cycle.id)})}
function export66(d){if(!can('export'))return;const pl=a=>place66(a),H=['الأصل','النوع','النتيجة','السبب','في السجل','في الميدان','الرقم التسلسلي','المرشحون','التسوية','القرار','بواسطة','الوقت','الملاحظة'];
  const row=it=>{const s=it.settlement;return [label66(it),type66(it),R66.st[it.status],it.why||'',pl(it.ref),pl(it.seen),(it.seen||{}).serial||(it.ref||{}).serial||'',(it.candidates||[]).map(x=>assetLabel(x)).join(' ، '),s?R66.act[s.action]:'',s?(s.decision==='approved'?'معتمدة':'مرفوضة'):(it.exception?'مفتوحة':''),s?s.actor_label||'':'',s?fmtDT(s.at):'',s?s.note:'']};
  writeXlsx([['الاستثناءات المفتوحة',[H,...d.items.filter(x=>x.open).map(row)]],['التسويات',[['الوقت','البند','الإجراء','القرار','بواسطة','الملاحظة','ما تغيّر'],...d.history.map(h=>[fmtDT(h.at),h.target_asset||h.item_key,R66.act[h.action]||h.action,h.decision==='approved'?'معتمدة':'مرفوضة',h.actor_label||'',h.note,change66(h)])]],
   ['كل البنود',[H,...d.items.map(row)]],['الغرف',[['الدور','الغرفة','أصول في السجل','الحالة','السبب','بواسطة','الوقت'],...(d.rooms||[]).map(r=>{const st=r.state||(r.done?'done':'');return [r.floor,r.room_number,r.assets,st==='done'?'اكتمل الحصر':st==='locked'?'مقفلة — لم تُفحص':'لم يكتمل',r.reason||'',r.by||'',r.at?fmtDT(r.at):'']})]],['الملخص',[['البند','العدد'],...Object.entries(R66.st).map(([k,l])=>[l,d.counts[k]]),['إجمالي الاستثناءات',d.counts.exceptions],['استثناءات مفتوحة',d.counts.open],['السجل المرجعي',d.counts.reference]]]],'reconcile-'+d.cycle.name.replace(/[\\/:*?"<>|]/g,'-')+'.xlsx')}
/* the preview step of the existing Excel import: what will be added, per building and category, before anything is saved */
function importPreview66(out){return new Promise(res=>{const by=new Map();for(const c of out){const k=((get('schools',c.school_id)||{}).name||c.school_id)+' · '+((get('categories',c.category_id)||{}).ar||'');by.set(k,(by.get(k)||0)+1)}
  const d=document.createElement('dialog');d.className='l44-dialog';d.id='imp66';d.innerHTML=`<section class="l44"><h3>معاينة الاستيراد قبل الاعتماد</h3><p class="l44-note">كل الأسطر سليمة. سيُضاف <b>${num(out.length)}</b> سجل إلى السجل المعتمد. راجعها قبل الاعتماد؛ لن يُحفظ شيء إن ألغيت. لمطابقة الحصر: ابدأ جلسة المطابقة بعد الاستيراد لتؤخذ لقطة السجل الجديد.</p>
   <table><thead><tr><th>المبنى · الفئة</th><th>عدد السجلات</th></tr></thead><tbody>${[...by].map(([k,n])=>`<tr><td>${esc(k)}</td><td>${num(n)}</td></tr>`).join('')}</tbody></table>
   <div class="r66-prev"><table><thead><tr><th>#</th><th>المبنى</th><th>الدور / الغرفة</th><th>النوع</th><th>الرقم التسلسلي</th><th>رقم الأصل</th><th>الكمية</th></tr></thead><tbody>${out.slice(0,200).map((c,i)=>`<tr><td>${i+1}</td><td>${esc((get('schools',c.school_id)||{}).name||'')}</td><td>${esc((c.floor||'')+' / '+(c.room_number||''))}</td><td>${esc((get('types',c.type_id)||{}).ar||'')}</td><td>${esc(c.serial||'')}</td><td>${esc(c.tag||'')}</td><td>${num(c.quantity)}</td></tr>`).join('')}</tbody></table></div>${out.length>200?`<p class="l44-note">تُعرض أول 200 سطر من ${num(out.length)}.</p>`:''}
   <div class="l44-actions"><button type="button" id="imp66-no">إلغاء</button><button type="button" class="l44-primary" id="imp66-ok">اعتماد الاستيراد</button></div></section>`;
  document.body.append(d);d.showModal();let v=false;$('#imp66-ok',d).onclick=()=>{v=true;d.close()};$('#imp66-no',d).onclick=()=>d.close();d.addEventListener('close',()=>{d.remove();res(v)})})}
</script>
