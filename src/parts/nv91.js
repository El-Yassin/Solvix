<style id="nv-nv91-css">
.nv-tag91{border:1.5px dashed #93c5fd;background:#eff6ff;border-radius:14px;padding:12px 14px;margin:0 0 1.5rem}
.nv-tag91 b{display:block;color:#1e3a8a;font-size:.95rem}.nv-tag91 small{display:block;color:#475569;font-size:.78rem;margin:2px 0 8px;line-height:1.5}
.nv-tag91 .b91{display:flex;flex-wrap:wrap;gap:8px}.nv-tag91 .b91 button{flex:1 1 150px;border:1px solid #2563eb;background:#fff;color:#1d4ed8;font-weight:700;border-radius:10px;padding:9px 10px;font-size:.85rem}
.nv-tag91 .b91 button.p{background:#2563eb;color:#fff}.nv-tag91 .cur{display:flex;align-items:center;gap:8px;background:#fff;border:1px solid #bfdbfe;border-radius:10px;padding:8px 10px;margin-bottom:8px}
.nv-tag91 .cur code{font-size:1rem;font-weight:800;color:#0f172a;direction:ltr;word-break:break-all}.nv-tag91 .cur em{font-style:normal;font-size:.72rem;background:#dcfce7;color:#166534;border-radius:999px;padding:2px 8px;white-space:nowrap}
.nv-tag91 .cur button{margin-inline-start:auto;border:0;background:#fee2e2;color:#b91c1c;border-radius:8px;padding:4px 9px;font-weight:700}
.nv-tag91c{border:1px solid #bbf7d0;background:#f0fdf4;border-radius:14px;padding:12px 14px;margin-bottom:1.5rem;color:#14532d}.nv-tag91c code{font-weight:800;direction:ltr}
#nvScan .nv-scan-act label{cursor:pointer}#nvScan .nv-scan-act input{display:none}
</style>
<script id="nv-nv91">
/* NV91 — the code already on an asset becomes its code in the system (migration 069).
   The supervisor reads a QR code or a barcode that was already stuck on the asset («existing»), or a label printed in advance and stuck
   during the survey («pre»); it is saved in nv_collections.tag + tag_src. The server (zz_nv_tag_bind_t) marks it as a confirmed label, so no
   new label is printed for it; the same code on two assets is refused (nv_identity_guard). Scanning the code later opens the asset.
   Reader: BarcodeDetector when the browser has it (all its formats), else ZXing @zxing/library 0.21.3 (jsdelivr), also from a photo. */
let zx91P=null;const needZX91=()=>zx91P||(zx91P=window.ZXing?Promise.resolve():loadScript('https://cdn.jsdelivr.net/npm/@zxing/library@0.21.3/umd/index.min.js').catch(e=>{zx91P=null;throw e}));
const SC91_F=['qr_code','code_128','code_39','code_93','ean_13','ean_8','upc_a','upc_e','itf','codabar','data_matrix','pdf417','aztec'];
async function det91(){try{if('BarcodeDetector' in window){const ok=(await BarcodeDetector.getSupportedFormats()).filter(f=>SC91_F.includes(f));if(ok.length)return new BarcodeDetector({formats:ok})}}catch(e){}return null}
function zxRead91(cv){try{const R=new ZXing.MultiFormatReader(),h=new Map();h.set(ZXing.DecodeHintType.TRY_HARDER,true);R.setHints(h);
  return R.decode(new ZXing.BinaryBitmap(new ZXing.HybridBinarizer(new ZXing.HTMLCanvasElementLuminanceSource(cv)))).getText()}catch(e){return null}}
/* a code from a photo (the camera of the phone, or the gallery) */
async function readCodeImage(blob){try{const bmp=await createImageBitmap(blob);const det=await det91();if(det){try{const r=await det.detect(bmp);if(r&&r[0])return r[0].rawValue}catch(e){}}
  await needZX91();for(const max of [1600,1000,640]){const k=Math.min(1,max/Math.max(bmp.width,bmp.height)),cv=document.createElement('canvas');cv.width=Math.round(bmp.width*k);cv.height=Math.round(bmp.height*k);
    const cx=cv.getContext('2d',{willReadFrequently:true});cx.fillStyle='#fff';cx.fillRect(0,0,cv.width,cv.height);cx.drawImage(bmp,0,0,cv.width,cv.height);const t=zxRead91(cv);if(t)return t}}catch(e){console.warn('code',e)}return null}
/* the camera reader: resolves with the text of the first QR code / barcode, or null when closed */
function scanCode(o){o=o||{};return new Promise(async res=>{let done=false,stream=null;
  const ov=document.createElement('div');ov.id='nvScan';ov.innerHTML=`<div class="nv-scan-box"><video playsinline muted></video><div class="nv-scan-frame"></div></div><p>${esc(o.title||tx('وجّه الكاميرا إلى رمز QR أو الباركود','Point the camera at the QR code or barcode'))}</p>
   <div class="nv-scan-act"><label>🖼️ ${tx('من صورة','From a photo')}<input type="file" accept="image/*" data-img></label><button type="button" data-k>${tx('كتابة الكود','Type the code')}</button><button type="button" data-x>${tx('إغلاق','Close')}</button></div>`;document.body.appendChild(ov);
  const end=v=>{if(done)return;done=true;if(stream)stream.getTracks().forEach(x=>x.stop());ov.remove();if(v&&navigator.vibrate)navigator.vibrate(80);res(v?String(v).trim():null)};
  ov.querySelector('[data-x]').onclick=()=>end(null);ov.querySelector('[data-k]').onclick=()=>{const v=prompt(tx('اكتب الكود كما هو على الملصق:','Type the code as printed:'));if(v&&v.trim())end(v)};
  ov.querySelector('[data-img]').onchange=async e=>{const f=e.target.files[0];if(!f)return;const p=ov.querySelector('p');p.textContent=tx('جارٍ قراءة الكود من الصورة…','Reading the code from the photo…');const t=await readCodeImage(f);if(t)end(t);else p.textContent=tx('لم يُقرأ كود في الصورة. قرّب الكاميرا من الكود ووضّحه ثم أعد المحاولة.','No code found in the photo. Take it closer and sharper.')};
  if(!navigator.mediaDevices||!navigator.mediaDevices.getUserMedia)return;
  try{stream=await navigator.mediaDevices.getUserMedia({video:{facingMode:'environment'},audio:false})}catch(e){ov.querySelector('p').textContent=tx('الكاميرا غير متاحة — اختر صورة للكود أو اكتبه.','No camera — pick a photo of the code or type it.');return}
  if(done){stream.getTracks().forEach(x=>x.stop());return}
  const vid=ov.querySelector('video');vid.srcObject=stream;await vid.play().catch(()=>{});const det=await det91();if(!det){try{await needZX91()}catch(e){ov.querySelector('p').textContent=tx('تعذر تحميل قارئ الأكواد — تحقق من الاتصال.','The code reader could not load.');return}}
  const cv=document.createElement('canvas'),cx=cv.getContext('2d',{willReadFrequently:true});
  const tick=async()=>{if(done)return;try{if(vid.readyState>=2){let t=null;if(det){const r=await det.detect(vid);if(r&&r[0])t=r[0].rawValue}else{const w=vid.videoWidth,h=vid.videoHeight,k=Math.min(1,960/Math.max(w,h));cv.width=w*k;cv.height=h*k;cx.drawImage(vid,0,0,cv.width,cv.height);t=zxRead91(cv)}
    if(t)return end(t)}}catch(e){}setTimeout(tick,220)};tick()})}
window.scanCode=scanCode;window.readCodeImage=readCodeImage;
const norm91=v=>NV38.norm(v);
const tagOwner91=(code,self)=>S.collections.find(x=>x!==self&&x.tag&&norm91(x.tag)===norm91(code));
const SRC91={existing:['كود موجود على الأصل','Code already on the asset'],pre:['ملصق مطبوع مسبقاً','Pre-printed label']};
/* check a read code and bind it to the asset (form, before or after saving) */
async function bind91(c,src,text){text=String(text||'').trim();if(!text)return false;
  if(text.length>120)return alert(tx('هذا الرمز طويل ويحمل بيانات وليس كوداً لأصل. اقرأ الملصق الذي يحمل رقم الأصل فقط.','This code carries data, not an asset code.')),false;
  const lb=labelFromQR(text),other=lb&&S.collections.find(x=>x!==c&&labelIs(x,lb));if(other)return alert(tx(`هذا ملصق Solvix للأصل ${lb} وليس لهذا الأصل.`,`This is the Solvix label of asset ${lb}.`)),false;
  const own=tagOwner91(text,c);if(own)return alert(tx(`الكود «${text}» مربوط بأصل آخر (${assetLabel(own)||own.id}). لا يُستخدم كود لأصلين.`,`The code is already bound to another asset.`)),false;
  /* the column comes with migration 069: without it the code would block the upload */
  if(Cloud.on&&!localStorage.getItem('nv91_ok_'+Cloud.scope())){try{const {error}=await (await Cloud.sb()).from('nv_collections').select('tag_src').limit(1);
    if(error){if(/tag_src|schema cache|Could not find|does not exist/.test(error.message||''))return alert(tx('قاعدة بيانات المشروع تحتاج ترقية (الترحيل 069) قبل ربط الأكواد. أبلغ مدير النظام.','The project database needs migration 069 first.')),false}else localStorage.setItem('nv91_ok_'+Cloud.scope(),'1')}catch(e){}}
  if(Cloud.on&&navigator.onLine!==false){try{const r=Cloud.chk(await (await Cloud.sb()).rpc('nv_duplicate_check',{p_rows:[{id:c.id,tag:text,serial:'',no:null}]}));const it=r&&r.items&&r.items[0];
    if(it&&Number(it.tag_count)>0)return alert(tx(`الكود «${text}» مستخدم لأصل آخر في بيانات المشروع. لا يُستخدم كود لأصلين.`,'The code is used by another asset.')),false}catch(e){if(!confirm(tx('تعذر التحقق من الكود في الخادم الآن. سيُتحقق منه عند الرفع. متابعة؟','The server check failed; it is checked on upload. Continue?')))return false}}
  Object.assign(c,{tag:text,tag_src:src,label_at:now(),label_check:'ok',label_note:null,updated_at:now()});save('collections');return true}
function unbind91(c){Object.assign(c,{tag:'',tag_src:null,updated_at:now()});if(c.label_check==='ok'&&!c.label_photo){c.label_at=null;c.label_check=null}save('collections')}
function tagBox91(c){const s=c.tag_src&&c.tag?SRC91[c.tag_src]:null;
  return `<b>🔖 ${tx('الكود الملصق على الأصل (اختياري)','The code stuck on the asset (optional)')}</b><small>${tx('إذا كان على الأصل ملصق أو باركود سابق، أو ألصقت الآن ملصقاً مطبوعاً مسبقاً، اقرأه هنا فيُعتمد كوداً لهذا الأصل ولا يحتاج طباعة ملصق جديد.','If the asset already carries a label or barcode, or you stuck a pre-printed label, read it here: it becomes this asset\'s code and no new label is printed.')}</small>
   ${s?`<div class="cur" data-kpi="tag91" data-val="${esc(c.tag_src)}"><code>${esc(c.tag)}</code><em>✓ ${tx(s[0],s[1])}</em><button type="button" data-t91x title="${tx('إلغاء الربط','Unbind')}">✕</button></div>`:''}
   <div class="b91"><button type="button" class="${s?'':'p'}" data-t91="existing">📷 ${tx('قراءة كود موجود على الأصل','Read a code already on the asset')}</button><button type="button" data-t91="pre">🏷️ ${tx('ربط ملصق مطبوع مسبقاً','Bind a pre-printed label')}</button></div>`}
const paintTag91=()=>{const c=curColl(),b=$('#tag91');if(c&&b)b.innerHTML=tagBox91(c)};
{const _v=vAsset;vAsset=function(){const r=_v.apply(this,arguments);try{const c=curColl(),t=$('#a_type_id');if(c&&t&&!$('#tag91')&&can('collect')){const host=t.closest('div');const d=document.createElement('div');d.id='tag91';d.className='nv-tag91';host.after(d);paintTag91()}}catch(e){console.warn(e)}return r}}
document.addEventListener('click',async e=>{const b=e.target.closest&&e.target.closest('[data-t91],[data-t91x]');if(!b||!b.closest('#tag91'))return;e.preventDefault();const c=curColl();if(!c)return;
  if(b.hasAttribute('data-t91x')){if(confirm(tx('إلغاء ربط الكود بهذا الأصل؟','Unbind the code from this asset?'))){unbind91(c);paintTag91()}return}
  const src=b.dataset.t91,t=await scanCode({title:src==='pre'?tx('وجّه الكاميرا إلى الملصق الذي ألصقته الآن على الأصل','Point the camera at the label you just stuck on the asset'):tx('وجّه الكاميرا إلى الكود أو الباركود الموجود على الأصل','Point the camera at the code already on the asset')});
  if(t&&await bind91(c,src,t)){paintTag91();toast(tx(`✓ اعتُمد الكود ${t} لهذا الأصل — لا حاجة لطباعة ملصق.`,`✓ Code ${t} bound to this asset.`),3500)}});
/* a bound code is the asset's label: no label to print or confirm */
{const _s=savedLabelCard;savedLabelCard=function(c){if(c&&c.tag_src&&c.tag)return `<div class="nv-tag91c" data-kpi="tag91c">🔖 ${tx('هذا الأصل يحمل كوداً معتمداً','This asset carries a bound code')}: <code>${esc(c.tag)}</code> — ${tx(SRC91[c.tag_src][0],SRC91[c.tag_src][1])}. ${tx('لا يحتاج ملصقاً جديداً.','No new label needed.')}</div>`;return _s.apply(this,arguments)}}
{const _l=labelConfirmBox;labelConfirmBox=function(c){if(c&&c.tag_src&&c.tag)return '';return _l.apply(this,arguments)}}
{const _p=printLabels;printLabels=async function(list,title){const L=(list||[]).filter(c=>c.__pre||!(c.tag_src&&c.tag));if((list||[]).length&&!L.length)return alert('كل الأصول المحددة تحمل كوداً موجوداً أو ملصقاً مطبوعاً مسبقاً، ولا تحتاج ملصقاً جديداً.');return _p.call(this,L,title)}}
{const _m=markLabelsPrinted;markLabelsPrinted=function(list){return _m.call(this,(list||[]).filter(c=>!c.__pre))};window.markLabelsPrinted=markLabelsPrinted}
/* scanning a bound code opens its asset (the 📷 of the field header, the asset card) */
{const _o=onScanText;onScanText=function(t){const c=S.collections.find(x=>x.tag_src&&x.tag&&x.no&&norm91(x.tag)===norm91(String(t||'').trim()));if(c)return openAssetLink(assetLabel(c),true);return _o.apply(this,arguments)}}
scanQR=async function(){const t=await scanCode({title:tx('وجّه الكاميرا إلى ملصق الأصل (QR أو باركود)','Point the camera at the asset label (QR or barcode)')});if(t)onScanText(t)};
/* the asset register: two columns at the end once a code was bound */
{const _e=exportCols90;exportCols90=function(){const a=_e();return S.collections.some(c=>c.tag_src)?[...a,['Bound Code',c=>c.tag_src?c.tag:''],['Bound Code Source',c=>c.tag_src==='existing'?'Existing on asset':c.tag_src==='pre'?'Pre-printed label':'']]:a}}
/* labels printed in advance: numbers reserved per prefix (nv_prelabel_reserve), printed with the label design; the label shows / encodes the code */
{const _t=tagOf;tagOf=function(c){return c&&c.__pre?c.__pre:_t.apply(this,arguments)}}
{const _q=qrText;qrText=function(c){return c&&c.__pre?c.__pre:_q.apply(this,arguments)}}
const pre91Code=(px,n,d)=>px+'-'+String(n).padStart(d,'0');
async function pre91Reserve(px,n){if(Cloud.on){const r=Cloud.chk(await (await Cloud.sb()).rpc('nv_prelabel_reserve',{p_prefix:px,p_count:n}));return Number(r.start)}
  const k='nv91_next_'+px,s=Number(localStorage.getItem(k)||1);localStorage.setItem(k,String(s+n));return s}
async function pre91Print(px,n,d){px=String(px||'').trim().toUpperCase();if(!/^[A-Z0-9-]{1,10}$/.test(px))return alert('البادئة من 1 إلى 10 أحرف إنجليزية كبيرة أو أرقام أو «-».');
  n=Math.round(+n);d=Math.round(+d);if(!(n>=1&&n<=500))return alert('العدد من 1 إلى 500 ملصق في المرة.');if(!(d>=3&&d<=10))return alert('عدد الخانات من 3 إلى 10.');
  if(!confirm(`حجز وطباعة ${n} ملصقاً بالبادئة ${px}؟ الأرقام المحجوزة لا تُعاد في دفعة أخرى.`))return;
  let s;try{s=await pre91Reserve(px,n)}catch(e){return alert('تعذر حجز الأرقام: '+e.message+(/nv_prelabel|schema cache|Could not find/.test(e.message)?'\nشغّل solvix_setup.sql المحدَّث (الترحيل 069).':''))}
  try{localStorage.setItem('nv91_px',px);localStorage.setItem('nv91_d',String(d))}catch(e){}
  const list=Array.from({length:n},(_,i)=>{const code=pre91Code(px,s+i,d);return {id:'pre:'+code,__pre:code,no:i+1,school_id:null}});
  await printLabels(list,`مسبقة الطباعة ${list[0].__pre} – ${list[n-1].__pre}`);pre91List()}
async function pre91List(){const box=$('#pre91L');if(!box)return;if(!Cloud.on){box.innerHTML='<span class="text-muted small">بدون الخادم تُحفظ الأرقام على هذا الجهاز فقط.</span>';return}
  try{const r=Cloud.chk(await (await Cloud.sb()).rpc('nv_prelabel_list'));box.innerHTML=r.length?`<table class="table table-sm mb-0"><thead><tr><th>البادئة</th><th>طُبع</th><th>رُبط بأصول</th><th>الرقم التالي</th></tr></thead><tbody>${r.map(x=>`<tr data-pre91="${esc(x.prefix)}"><td dir="ltr">${esc(x.prefix)}</td><td>${x.printed}</td><td>${x.bound}</td><td dir="ltr">${esc(x.next)}</td></tr>`).join('')}</tbody></table>`:'<span class="text-muted small">لم تُطبع دفعات بعد.</span>'}
  catch(e){box.innerHTML=`<span class="text-warning small">${/nv_prelabel|schema cache|Could not find/.test(e.message)?'شغّل solvix_setup.sql المحدَّث (الترحيل 069) لحجز الأرقام في الخادم.':esc(e.message)}</span>`}}
{const _v=vLabelSettings;vLabelSettings=function(){const r=_v.apply(this,arguments);const f=$('#f');if(!f||$('#pre91Card')||!(!Cloud.on||can('edit')))return r;const card=f.closest('.card');let px='SX',d=6;try{px=localStorage.getItem('nv91_px')||'SX';d=+localStorage.getItem('nv91_d')||6}catch(e){}
  card.insertAdjacentHTML('afterend',`<div class="card shadow-sm border-0 mt-3" id="pre91Card"><div class="card-header"><h3 class="card-title"><i class="bi bi-upc-scan me-1"></i>ملصقات مطبوعة مسبقاً للحصر</h3></div><div class="card-body">
   <p class="small text-muted">اطبع دفعة ملصقات بأرقام متسلسلة قبل الزيارة، يلصقها المشرف على الأصل أثناء الحصر ثم يقرؤها من «ربط ملصق مطبوع مسبقاً» فتُعتمد كوداً للأصل. الأرقام محجوزة في الخادم فلا تتكرر بين الدفعات. تُطبع بمقاس الملصق وشعاره أعلاه (QR${labelSize().bc?' + باركود':''}).</p>
   <div class="row g-2 align-items-end"><div class="col-4 col-md-2"><label class="form-label small">البادئة</label><input class="form-control" id="pre91px" dir="ltr" maxlength="10" value="${esc(px)}"></div>
   <div class="col-4 col-md-2"><label class="form-label small">العدد</label><input type="number" class="form-control" id="pre91n" min="1" max="500" value="50"></div>
   <div class="col-4 col-md-2"><label class="form-label small">الخانات</label><input type="number" class="form-control" id="pre91d" min="3" max="10" value="${esc(d)}"></div>
   <div class="col-12 col-md-4"><span class="small text-muted d-block mb-1">مثال: <b dir="ltr" id="pre91ex"></b></span><button class="btn btn-primary w-100" id="pre91go" type="button"><i class="bi bi-printer me-1"></i>حجز وطباعة</button></div></div>
   <div class="mt-3" id="pre91L"></div></div></div>`);
  const ex=()=>{$('#pre91ex').textContent=pre91Code(($('#pre91px').value||'').toUpperCase(),1,Math.max(3,Math.min(10,+$('#pre91d').value||6)))};$$('#pre91px,#pre91d').forEach(x=>x.oninput=ex);ex();
  $('#pre91go').onclick=()=>pre91Print($('#pre91px').value,$('#pre91n').value,$('#pre91d').value);pre91List();return r}}
</script>
