<style id="nv-nv106">
#nt106m{position:fixed;inset:0;z-index:2100;background:rgba(15,23,42,.55);display:flex;align-items:center;justify-content:center;padding:16px;font-family:Cairo,Tahoma,sans-serif}
#nt106m .bx{background:#fff;color:#0f172a;border-radius:18px;max-width:420px;width:100%;padding:22px 20px;box-shadow:0 20px 60px rgba(0,0,0,.3);text-align:center;direction:rtl}
#nt106m .ic{font-size:2.6rem;line-height:1}#nt106m h3{font-size:1.15rem;font-weight:800;margin:.5rem 0}#nt106m p{font-size:.92rem;color:#475569;margin:.3rem 0 1rem}
#nt106m ol{text-align:right;font-size:.88rem;color:#334155;padding-inline-start:1.2rem;margin:0 0 1rem}
#nt106m .go{display:block;width:100%;border:0;border-radius:12px;padding:.75rem;font-weight:800;color:#fff;background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed);font-size:1rem}
#nt106m .lt{background:none;border:0;color:#64748b;margin-top:.6rem;font-size:.85rem}
#nt106bar{position:fixed;inset-inline:12px;bottom:12px;z-index:2050;background:#7f1d1d;color:#fff;border-radius:12px;padding:.6rem .8rem;display:flex;gap:.6rem;align-items:center;font:600 .85rem Cairo,Tahoma,sans-serif;direction:rtl;box-shadow:0 8px 30px rgba(0,0,0,.25)}
#nt106bar button{background:rgba(255,255,255,.18);border:0;color:#fff;border-radius:8px;padding:.2rem .55rem}
.nt106-n{display:inline-block;min-width:1.2em;padding:0 .35em;border-radius:1em;background:#dc2626;color:#fff;font-size:.7rem;font-weight:800;margin-inline-start:.3rem}
.nt106-n:empty{display:none}
#nt106p{position:fixed;inset:0;z-index:2080;background:rgba(15,23,42,.45);display:flex;justify-content:flex-end;font-family:Cairo,Tahoma,sans-serif}
#nt106p .bx{background:#f8fafc;width:min(420px,100%);height:100%;overflow:auto;direction:rtl;display:flex;flex-direction:column}
#nt106p .hd{background:#0f172a;color:#fff;padding:.8rem 1rem;display:flex;align-items:center;gap:.5rem;position:sticky;top:0}
#nt106p .hd b{flex:1}#nt106p .hd button{background:rgba(255,255,255,.15);border:0;color:#fff;border-radius:8px;padding:.25rem .6rem;font-size:.8rem}
#nt106p .dv{padding:.6rem 1rem;background:#eef2ff;font-size:.85rem;display:flex;gap:.5rem;align-items:center;flex-wrap:wrap}
#nt106p .dv button{border:0;border-radius:8px;padding:.25rem .6rem;background:#2563eb;color:#fff;font-size:.8rem}
#nt106p .it{display:block;padding:.7rem 1rem;border-bottom:1px solid #e2e8f0;color:#0f172a;text-decoration:none;background:#fff}
#nt106p .it.un{background:#eff6ff;border-inline-start:4px solid #2563eb}
#nt106p .it small{color:#64748b;display:block}#nt106p .em{padding:2rem 1rem;text-align:center;color:#64748b}
#nt106s{position:fixed;inset:0;z-index:2100;background:rgba(15,23,42,.55);display:flex;align-items:center;justify-content:center;padding:16px;direction:rtl}
#nt106s .bx{background:#fff;border-radius:14px;max-width:440px;width:100%;padding:18px}
.nt106-st{display:grid;grid-template-columns:auto 1fr;gap:.25rem .8rem;font-size:.88rem;margin:.6rem 0}
.nt106-ok{color:#15803d;font-weight:700}.nt106-bad{color:#b91c1c;font-weight:700}
</style>
<script id="nv-nv106">
/* NV106: push notifications — every signed-in person is asked on each visit until notifications are allowed on his device,
   the device is subscribed (Web Push) and every new action / message appears in the notification bar and in the app's bell.
   Server side: migration 079 (queue, recipients, triggers), Edge Function «solvix-push». */
const N106={rows:[],me:null,at:0,busy:false,sent:'',poll:null,asked:false};
const ICON106={appr:'✅',appr_ret:'↩️',review_ret:'📷',assign:'🏢',done:'🏁',signoff:'🖊️',lead:'📥',support:'🛟',msg:'📢',test:'🔔'};
const nt106On=()=>!!(window.Cloud&&Cloud.on&&Cloud.user&&Cloud.user.id&&Cloud.role&&Cloud.role!=='pending');
const nt106Sup=()=>!!(window.__nt106Reg||('serviceWorker' in navigator&&'PushManager' in window&&'Notification' in window));
const nt106iOS=()=>/iphone|ipad|ipod/i.test(navigator.userAgent)&&!(navigator.standalone||matchMedia('(display-mode: standalone)').matches);
const nt106Perm=()=>window.__nt106Perm||('Notification' in window?Notification.permission:'unsupported');
const nt106Tx=(a,e)=>(window.tx?tx(a,e):a);
async function nt106Rpc(fn,args){const c=await Cloud.sb();const r=await c.rpc(fn,args||{});if(r.error)throw Error(r.error.message);return r.data}
function nt106Key(b){const s=String(b).replace(/-/g,'+').replace(/_/g,'/');const t=atob(s+'==='.slice((s.length+3)%4));return Uint8Array.from(t,c=>c.charCodeAt(0))}
async function nt106Reg(){if(window.__nt106Reg)return window.__nt106Reg();await navigator.serviceWorker.register('sw.js');return await navigator.serviceWorker.ready}
const nt106Old=e=>/nv_push|schema cache|does not exist/i.test(String(e&&e.message||e));
// subscribe this device (or refresh its subscription) for the signed-in person
async function nt106Subscribe(){const me=N106.me;if(!me||!me.enabled||!me.vapid_public)throw Error(nt106Tx('الإشعارات لم تُفعَّل بعد من مدير النظام.','Notifications are not set up yet by the system Admin.'));
  const reg=await nt106Reg();const key=lsGet('nv106_key_'+Cloud.scope(),'');let sub=await reg.pushManager.getSubscription();
  if(sub&&key&&key!==me.vapid_public){try{await sub.unsubscribe()}catch(e){}sub=null}
  if(!sub)sub=await reg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:nt106Key(me.vapid_public)});
  const j=sub.toJSON?sub.toJSON():sub;const mark=Cloud.user.id+'|'+j.endpoint;
  if(N106.sent!==mark||!me.devices){const r=await nt106Rpc('nv_push_subscribe',{p_endpoint:j.endpoint,p_p256dh:j.keys.p256dh,p_auth:j.keys.auth,p_ua:navigator.userAgent.slice(0,180),p_app:Cloud.role==='tech'?'field':'admin'});N106.sent=mark;me.devices=r&&r.devices||1}
  lsSet('nv106_key_'+Cloud.scope(),me.vapid_public);return true}
async function nt106Enable(){try{if(!nt106Sup())throw Error(nt106Tx('هذا المتصفح لا يدعم الإشعارات.','This browser does not support notifications.'));
    const p=window.__nt106Ask?await window.__nt106Ask():await Notification.requestPermission();
    if(p!=='granted'){nt106Ui();return false}
    await nt106Subscribe();nt106Close('#nt106m');nt106Ui();nt106Toast(nt106Tx('✅ الإشعارات مفعّلة على هذا الجهاز.','✅ Notifications are on for this device.'));return true}
  catch(e){nt106Toast('⚠️ '+e.message);return false}}
function nt106Toast(t){if(window.setAFlash&&Cloud.role!=='tech'&&location.hash.startsWith('#admin')){try{setAFlash(t,/⚠️/.test(t)?'warning':'success');return}catch(e){}}
  let x=document.getElementById('nt106t');if(!x){x=document.createElement('div');x.id='nt106t';x.style.cssText='position:fixed;top:14px;inset-inline:14px;z-index:2200;background:#0f172a;color:#fff;border-radius:12px;padding:.6rem .9rem;font:600 .9rem Cairo,Tahoma,sans-serif;direction:rtl;text-align:center';document.body.appendChild(x)}
  x.textContent=t;x.hidden=false;clearTimeout(x._t);x._t=setTimeout(()=>{x.hidden=true},4000)}
const nt106Close=s=>{const x=document.querySelector(s);if(x)x.remove()};
// the request on every visit: a window while permission is not given yet; a red bar when the browser blocks it
function nt106Ask(){if(!nt106On()||!N106.me||!N106.me.enabled)return;if(sessionStorage.getItem('nv106_later')==='1'||document.getElementById('nt106m'))return;
  const ios=nt106iOS()&&!window.__nt106Reg,perm=nt106Perm();
  if(perm==='granted'){nt106Subscribe().catch(e=>console.warn('push',e));return}
  if(perm==='denied'){nt106Bar();return}
  if(!nt106Sup()&&!ios)return;
  const m=document.createElement('div');m.id='nt106m';
  m.innerHTML=`<div class="bx" role="dialog" aria-modal="true"><div class="ic">🔔</div><h3>${nt106Tx('فعّل الإشعارات','Turn on notifications')}</h3>
   ${ios?`<p>${nt106Tx('على iPhone تصل الإشعارات للتطبيق المثبّت فقط:','On iPhone, notifications reach the installed app only:')}</p><ol><li>${nt106Tx('افتح Solvix في Safari واضغط «مشاركة» ثم «إضافة إلى الشاشة الرئيسية».','Open Solvix in Safari, tap Share, then «Add to Home Screen».')}</li><li>${nt106Tx('افتح التطبيق من أيقونته وسجّل الدخول.','Open the app from its icon and sign in.')}</li><li>${nt106Tx('اضغط «فعّل الإشعارات» ثم «سماح».','Tap «Turn on notifications», then «Allow».')}</li></ol>
     <button type="button" class="go" id="nt106inst">📲 ${nt106Tx('طريقة التثبيت','How to install')}</button>`
   :`<p>${nt106Tx('الإشعارات مطلوبة لتصلك المهام الجديدة والأصول المُعادة ورسائل الإدارة فور حدوثها، حتى والتطبيق مغلق.','Notifications are required so new tasks, returned assets and messages reach you at once, even when the app is closed.')}</p>
     <button type="button" class="go" id="nt106go">🔔 ${nt106Tx('فعّل الإشعارات','Turn on notifications')}</button>`}
   <button type="button" class="lt" id="nt106later">${nt106Tx('لاحقاً (سيُطلب مجدداً في الزيارة القادمة)','Later (asked again next visit)')}</button></div>`;
  document.body.appendChild(m);
  const g=m.querySelector('#nt106go');if(g)g.onclick=()=>nt106Enable();
  const i=m.querySelector('#nt106inst');if(i)i.onclick=()=>{m.remove();if(window.nv85Install)nv85Install()};
  m.querySelector('#nt106later').onclick=()=>{sessionStorage.setItem('nv106_later','1');m.remove()}}
function nt106Bar(){if(document.getElementById('nt106bar')||sessionStorage.getItem('nv106_bar')==='1')return;const b=document.createElement('div');b.id='nt106bar';
  b.innerHTML=`<span>🔕</span><span style="flex:1">${nt106Tx('الإشعارات محظورة في هذا المتصفح. اضغط رمز القفل 🔒 بجانب العنوان ← الإشعارات ← سماح، ثم أعد تحميل الصفحة.','Notifications are blocked in this browser. Tap the lock 🔒 next to the address → Notifications → Allow, then reload.')}</span><button type="button" data-x>✕</button>`;
  document.body.appendChild(b);b.querySelector('[data-x]').onclick=()=>{sessionStorage.setItem('nv106_bar','1');b.remove()}}
// inbox
async function nt106Load(force){if(!nt106On()||N106.busy)return;if(!force&&Date.now()-N106.at<20000)return;N106.busy=true;
  try{N106.me=await nt106Rpc('nv_push_me');N106.rows=await nt106Rpc('nv_push_inbox',{p_limit:40})||[];N106.at=Date.now();N106.old=false}
  catch(e){if(nt106Old(e))N106.old=true}finally{N106.busy=false}nt106Ui()}
const nt106Unread=()=>N106.rows.filter(r=>!r.read_at).length;
const nt106When=t=>{try{return new Date(t).toLocaleString('ar-SA-u-ca-gregory',{dateStyle:'short',timeStyle:'short'})}catch(e){return t}};
function nt106Ui(){const n=nt106Unread();document.querySelectorAll('[data-nt106n]').forEach(x=>x.textContent=n?(n>9?'9+':String(n)):'');
  const li=document.querySelector('[data-nv-notif]');if(li&&!li.classList.contains('show')){const w=li.closest('li.nav-item');if(w&&w.dataset.nt106!==String(N106.at)+':'+n){const t=document.createElement('div');t.innerHTML=notifBell();const nw=t.firstElementChild;if(nw){nw.dataset.nt106=String(N106.at)+':'+n;w.replaceWith(nw)}}}
  const p=document.getElementById('nt106p');if(p)nt106Panel(true)}
async function nt106Read(ids){try{await nt106Rpc('nv_push_read',{p_ids:ids||null});N106.rows.forEach(r=>{if(!ids||ids.includes(r.id))r.read_at=r.read_at||new Date().toISOString()})}catch(e){}nt106Ui()}
function nt106Go(url,id){if(id)nt106Read([id]);nt106Close('#nt106p');const h=String(url||'#');if(h.startsWith('#')&&h.length>1)location.hash=h}
// admin bell (NV12 list + the server inbox)
{const _nl=window.notifBell;if(_nl)window.notifBell=notifBell=function(){const base=_nl.apply(this,arguments);if(!nt106On()||N106.old)return base;
  const n=nt106Unread(),d=document.createElement('div');d.innerHTML=base;const li=d.firstElementChild;if(!li)return base;
  const a=li.querySelector('[data-nv-notif]');const old=a.querySelector('.badge');const on=old?parseInt(old.textContent)||9:0;const tot=on+n;
  if(old)old.remove();if(tot)a.insertAdjacentHTML('beforeend',`<span class="position-absolute top-0 start-0 badge rounded-pill bg-danger" style="font-size:.6rem">${tot>9?'9+':tot}</span>`);
  const list=li.querySelector('.dropdown-menu > div:last-child'),head=li.querySelector('.dropdown-menu > div:first-child');
  const perm=nt106Perm(),dev=perm==='granted'&&N106.me&&N106.me.devices;
  head.insertAdjacentHTML('afterend',`<div class="px-3 py-2 border-bottom small d-flex flex-wrap gap-2 align-items-center bg-light">${N106.me&&N106.me.enabled?(dev?'<span class="text-success">🔔 الإشعارات مفعّلة على هذا الجهاز</span><button type="button" class="btn btn-link btn-sm p-0" data-nt106-test>تجربة</button>':'<span class="text-danger">🔕 غير مفعّلة على هذا الجهاز</span><button type="button" class="btn btn-sm btn-primary py-0" data-nt106-enable>تفعيل</button>'):'<span class="text-muted">الإشعارات على الجوال لم تُفعَّل بعد من مدير النظام.</span>'}
    ${(typeof canUsers==='function'&&canUsers())||(typeof isSys==='function'&&isSys())?'<button type="button" class="btn btn-sm btn-outline-secondary py-0 ms-auto" data-nt106-send>📣 إرسال إشعار</button>':''}</div>`);
  if(n&&!head.querySelector('[data-nv-notif-read]'))head.insertAdjacentHTML('beforeend','<button type="button" class="btn btn-link btn-sm p-0" data-nv-notif-read>تعليم الكل كمقروء</button>');
  if(N106.rows.length){const empty=list.querySelector('p.text-muted');if(empty)empty.remove();
    list.insertAdjacentHTML('afterbegin',N106.rows.map(r=>`<a href="${esc(r.url&&r.url.startsWith('#')?r.url:'javascript:void 0')}" class="dropdown-item d-flex gap-2 py-2 text-wrap ${r.read_at?'':'bg-primary-subtle'}" data-nt106id="${r.id}"><span>${ICON106[r.kind]||'🔔'}</span><span class="small"><b>${esc(r.title)}</b>${r.n>1?` <span class="badge bg-secondary">${r.n}</span>`:''}<br>${esc(r.body||'')}<br><span class="text-muted">${nt106When(r.updated_at)}</span></span></a>`).join(''))}
  return li.outerHTML}}
// field: panel opened from the sidebar
function nt106Panel(redraw){let p=document.getElementById('nt106p');if(!p){if(redraw)return;p=document.createElement('div');p.id='nt106p';document.body.appendChild(p);p.onclick=e=>{if(e.target===p)p.remove()}}
  const perm=nt106Perm(),dev=perm==='granted'&&N106.me&&N106.me.devices,on=N106.me&&N106.me.enabled;
  p.innerHTML=`<div class="bx"><div class="hd"><b>🔔 ${nt106Tx('الإشعارات','Notifications')}</b>${nt106Unread()?`<button type="button" data-nt106-all>${nt106Tx('قراءة الكل','Mark all read')}</button>`:''}<button type="button" data-nt106-x>✕</button></div>
   <div class="dv">${!on?nt106Tx('لم يُفعّل مدير النظام الإشعارات بعد.','The system Admin has not set up notifications yet.'):dev?`<span>✅ ${nt106Tx('مفعّلة على هذا الجهاز','On for this device')}</span><button type="button" data-nt106-test>${nt106Tx('تجربة','Test')}</button>`:`<span>🔕 ${nt106Tx('غير مفعّلة على هذا الجهاز','Off on this device')}</span><button type="button" data-nt106-enable>${nt106Tx('فعّل الآن','Turn on')}</button>`}</div>
   ${N106.rows.map(r=>`<a class="it ${r.read_at?'':'un'}" href="javascript:void 0" data-nt106id="${r.id}" data-url="${esc(r.url||'#')}"><b>${ICON106[r.kind]||'🔔'} ${esc(r.title)}</b>${r.n>1?` (${r.n})`:''}<small>${esc(r.body||'')}</small><small>${nt106When(r.updated_at)}</small></a>`).join('')||`<div class="em">${nt106Tx('لا توجد إشعارات خلال آخر 60 يوماً.','No notifications in the last 60 days.')}</div>`}</div>`}
// broadcast dialog (owner / manager / system Admin)
function nt106SendDlg(){nt106Close('#nt106s');const d=document.createElement('div');d.id='nt106s';
  d.innerHTML=`<form class="bx"><h5 class="fw-bold mb-3">📣 إرسال إشعار</h5>
   <label class="form-label small">إلى</label><select class="form-select mb-2" id="nt106to"><option value="all">الجميع</option><option value="staff">حسابات الإدارة</option><option value="field">مشرفو الميدان</option></select>
   <label class="form-label small">العنوان</label><input class="form-control mb-2" id="nt106ti" maxlength="80" required>
   <label class="form-label small">الرسالة</label><textarea class="form-control mb-3" id="nt106bo" maxlength="400" rows="3"></textarea>
   <div class="d-flex gap-2"><button class="btn btn-primary" id="nt106sgo">إرسال</button><button type="button" class="btn btn-outline-secondary" data-x>إلغاء</button></div></form>`;
  document.body.appendChild(d);d.querySelector('[data-x]').onclick=()=>d.remove();d.onclick=e=>{if(e.target===d)d.remove()};
  d.querySelector('form').onsubmit=async e=>{e.preventDefault();try{const r=await nt106Rpc('nv_push_send',{p:{to:d.querySelector('#nt106to').value,title:d.querySelector('#nt106ti').value,body:d.querySelector('#nt106bo').value}});d.remove();nt106Toast(`✅ أُرسل الإشعار إلى ${r.sent} شخص.`)}catch(er){nt106Toast('⚠️ '+er.message)}}}
document.addEventListener('click',e=>{const t=e.target;
  const it=t.closest('[data-nt106id]');if(it){e.preventDefault();nt106Go(it.dataset.url||it.getAttribute('href'),Number(it.dataset.nt106id));return}
  if(t.closest('[data-nt106-open]')){e.preventDefault();nt106Panel();nt106Load(true);return}
  if(t.closest('[data-nt106-x]')){nt106Close('#nt106p');return}
  if(t.closest('[data-nt106-all]')){nt106Read(null);return}
  if(t.closest('[data-nt106-enable]')){e.preventDefault();e.stopPropagation();nt106Enable();return}
  if(t.closest('[data-nt106-send]')){e.preventDefault();nt106SendDlg();return}
  if(t.closest('[data-nt106-test]')){e.preventDefault();e.stopPropagation();nt106Rpc('nv_push_test').then(()=>{nt106Toast(nt106Tx('📨 أُرسلت رسالة تجربة؛ ستظهر خلال ثوانٍ.','📨 A test was sent; it appears in a few seconds.'));setTimeout(()=>nt106Load(true),2500)}).catch(er=>nt106Toast('⚠️ '+er.message));return}
  if(t.closest('[data-nv-notif-read]')&&nt106On())nt106Read(null)},true);
if('serviceWorker' in navigator)navigator.serviceWorker.addEventListener('message',e=>{const d=e.data||{};if(d.type==='nv106-push')nt106Load(true);if(d.type==='nv106-open')nt106Go(d.url,d.id)});
// start: after sign-in, on every visit and when the app returns to the screen
async function nt106Tick(){if(!nt106On()){N106.me=null;N106.rows=[];N106.sent='';return}
  await nt106Load(false);if(!N106.old&&!N106.asked){N106.asked=true;setTimeout(nt106Ask,1200)}}
setInterval(()=>{if(!document.hidden)nt106Tick()},60000);
setInterval(()=>{if(nt106On()&&!N106.me&&!N106.busy)nt106Tick()},3000);
document.addEventListener('visibilitychange',()=>{if(!document.hidden){N106.asked=false;nt106Tick()}});
window.nt106Enable=nt106Enable;window.nt106Load=nt106Load;window.N106=N106;
// system Admin: setup card in «إدارة النظام»
const nt106b64=b=>btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');
async function nt106Setup(){const k=await crypto.subtle.generateKey({name:'ECDSA',namedCurve:'P-256'},true,['sign','verify']);
  const pub=nt106b64(await crypto.subtle.exportKey('raw',k.publicKey)),priv=(await crypto.subtle.exportKey('jwk',k.privateKey)).d;
  const hook=[...crypto.getRandomValues(new Uint8Array(24))].map(x=>x.toString(16).padStart(2,'0')).join('');const cfg=Cloud.cfg();
  await nt106Rpc('nv_push_autoset',{p:{vapid_public:pub,vapid_private:priv,hook,fn_url:cfg.url.replace(/\/+$/,'')+'/functions/v1/solvix-push',anon_key:cfg.key,subject:'mailto:'+(Cloud.user.email||'support@solvix.app')}});
  lsSet('nv106_key_'+Cloud.scope(),'');N106.sent='';await nt106Load(true);return pub}
async function nt106Code(){for(const u of ['deploy/solvix-push.ts','https://raw.githubusercontent.com/El-Yassin/Solvix/main/deploy/solvix-push.ts']){try{const r=await fetch(u,{cache:'no-store'});if(r.ok){const t=await r.text();if(/nv_push_claim/.test(t))return t}}catch(e){}}throw Error('تعذّر جلب كود الدالة')}
function nt106Http(s){if(!s.net)return ['bad','امتداد pg_net غير مفعّل: Supabase ← Database ← Extensions ← فعّل pg_net، ثم أعد الفحص.'];const h=s.http;if(!h)return ['','لا يوجد رد بعد — اضغط «افحص الربط».'];
  if(h.status===200)return ['ok','✅ الدالة تعمل والربط سليم.'];if(h.status===404)return ['bad','الدالة غير منشورة باسم solvix-push.'];
  if(h.status===401)return ['bad','أغلق «Verify JWT» في إعدادات الدالة solvix-push ثم أعد الفحص.'];if(h.status===403)return ['bad','مفتاح الربط لا يطابق: اضغط «جهّز الآن» مرة أخرى أو احذف السر NV_PUSH_HOOK من الدالة.'];
  if(h.error)return ['bad','لم يصل الطلب: '+h.error];return ['bad',`ردّت الدالة ${h.status}: ${(h.body||'').slice(0,160)}`]}
async function nt106Card(box){box.innerHTML='<div class="card mb-3"><div class="card-body text-muted small">… الإشعارات</div></div>';let s;
  try{s=await nt106Rpc('nv_push_status')}catch(e){box.innerHTML=`<div class="card mb-3 border-warning"><div class="card-body"><h5 class="fw-bold">🔔 الإشعارات على الجوال</h5><p class="small mb-0">${nt106Old(e)?'شغّل ملف SQL رقم 079 (migrations/079_push.sql) في Supabase ← SQL Editor أولاً.':esc(e.message)}</p></div></div>`;return}
  const [hc,ht]=nt106Http(s);const ref=(Cloud.cfg().url.match(/https:\/\/([a-z0-9]+)\.supabase\.co/)||[])[1]||'';
  box.innerHTML=`<div class="card mb-3" id="nt106Card"><div class="card-body"><h5 class="fw-bold mb-1">🔔 الإشعارات على الجوال والكمبيوتر</h5>
   <p class="small text-muted mb-2">كل إجراء جديد (أصل بانتظار الاعتماد، أصل مُعاد، مبنى مُسند، اكتمال مبنى، رسالة من الإدارة) يصل صاحبه في شريط الإشعارات فوراً.</p>
   <div class="nt106-st"><span>الحالة</span><span class="${s.enabled?'nt106-ok':'nt106-bad'}" data-kpi="nt106">${s.enabled?'مفعّلة':'غير مفعّلة'}</span>
   <span>الأجهزة المشتركة</span><span>${s.devices} جهاز لـ ${s.people} شخص</span>
   <span>آخر 24 ساعة</span><span>أُرسل ${s.sent24} • بالانتظار ${s.waiting}${s.failed?` • <span class="nt106-bad">فشل ${s.failed}</span>`:''}</span>
   <span>الربط</span><span class="${hc==='ok'?'nt106-ok':hc==='bad'?'nt106-bad':''}" id="nt106Http">${esc(ht)}</span>
   ${s.last_err?`<span>آخر خطأ</span><span class="small text-danger">${esc(s.last_err)}</span>`:''}</div>
   <ol class="small mb-2 ps-3"><li><button type="button" class="btn btn-sm btn-primary" id="nt106Setup">⚡ ${s.has_vapid?'أعد التجهيز (مفاتيح جديدة)':'جهّز الآن'}</button> — تُنشأ المفاتيح في المتصفح وتُحفظ في قاعدة البيانات.</li>
    <li>انشر الدالة <code>solvix-push</code>: <button type="button" class="btn btn-sm btn-outline-secondary" id="nt106Code">📋 انسخ كود الدالة</button>${ref?` <a class="btn btn-sm btn-outline-secondary" target="_blank" rel="noopener" href="https://supabase.com/dashboard/project/${ref}/functions">فتح Edge Functions</a>`:''} — الاسم <b>solvix-push</b>، وأغلق «Verify JWT».</li>
    <li><button type="button" class="btn btn-sm btn-outline-primary" id="nt106Check">🔍 افحص الربط</button></li>
    <li><button type="button" class="btn btn-sm btn-outline-success" data-nt106-enable>🔔 فعّل على جهازي</button> <button type="button" class="btn btn-sm btn-outline-success" data-nt106-test>📨 تجربة</button> <button type="button" class="btn btn-sm btn-outline-secondary" data-nt106-send>📣 إرسال إشعار للجميع</button></li></ol>
   ${s.has_vapid?`<div class="form-check form-switch"><input class="form-check-input" type="checkbox" id="nt106On" ${s.enabled?'checked':''}><label class="form-check-label small" for="nt106On">إرسال الإشعارات مفعّل</label></div>`:''}</div></div>`;
  box.querySelector('#nt106Setup').onclick=async()=>{if(s.has_vapid&&!confirm('مفاتيح جديدة تُلغي اشتراكات كل الأجهزة الحالية، وسيُطلب من الجميع التفعيل مرة أخرى. متابعة؟'))return;try{await nt106Setup();nt106Toast('✅ تم التجهيز. انشر الدالة ثم افحص الربط.')}catch(e){nt106Toast('⚠️ '+e.message)}nt106Card(box)};
  box.querySelector('#nt106Code').onclick=async()=>{try{await navigator.clipboard.writeText(await nt106Code());nt106Toast('📋 نُسخ كود الدالة solvix-push.')}catch(e){nt106Toast('⚠️ '+e.message)}};
  box.querySelector('#nt106Check').onclick=async()=>{const el=box.querySelector('#nt106Http');el.textContent='… جارٍ الفحص';try{const r=await nt106Rpc('nv_push_check');if(!r.net){el.textContent=nt106Http({net:false})[1];return}
    for(let i=0;i<8;i++){await new Promise(z=>setTimeout(z,1500));const st=await nt106Rpc('nv_push_status');if(st.http){const [c,t]=nt106Http(st);el.className=c==='ok'?'nt106-ok':'nt106-bad';el.textContent=t;return}}el.textContent='لم يصل رد بعد — أعد الفحص بعد دقيقة.'}catch(e){el.textContent=e.message}};
  const sw=box.querySelector('#nt106On');if(sw)sw.onchange=async()=>{try{await nt106Rpc('nv_push_onoff',{p_on:sw.checked})}catch(e){nt106Toast('⚠️ '+e.message)}nt106Card(box)}}
{const _vSystem106=vSystem;vSystem=async function(){const h=location.hash;const r=await _vSystem106.apply(this,arguments);
  setTimeout(()=>{if(location.hash!==h||!isSys()||!Cloud.on||document.getElementById('nt106Box'))return;const at=document.getElementById('schemaBox')||document.getElementById('documentSettings45');if(!at)return;
    at.insertAdjacentHTML('beforebegin','<div id="nt106Box"></div>');nt106Card(document.getElementById('nt106Box'))},30);return r}}
</script>
