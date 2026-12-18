<style id="nv-nv85">
body.nv52-open .nv85-bar,body.sidebar-open .nv85-bar{display:none}
.nv85-bar{position:fixed;inset-inline:12px;bottom:calc(12px + env(safe-area-inset-bottom));z-index:1080;display:flex;gap:10px;align-items:center;max-width:520px;margin-inline:auto;
  background:#0f172a;color:#fff;border-radius:16px;padding:10px 12px;box-shadow:0 12px 30px rgba(15,23,42,.35);font-family:Cairo,Tahoma,sans-serif;direction:rtl}
.nv85-bar img{width:40px;height:40px;border-radius:10px;flex:none}.nv85-bar div{flex:1;min-width:0;font-size:.84rem;line-height:1.5}.nv85-bar b{display:block;font-size:.95rem}
.nv85-bar button{border:0;border-radius:10px;padding:8px 12px;font:inherit;font-weight:700;cursor:pointer}.nv85-bar .go{background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed);color:#fff}
.nv85-bar .x{background:transparent;color:#cbd5e1;padding:6px 8px;font-size:1.1rem}
body:has(.nv52-bot) .nv85-bar{bottom:calc(74px + env(safe-area-inset-bottom))}
.nv85-ov{position:fixed;inset:0;z-index:1090;background:rgba(15,23,42,.55);display:flex;align-items:flex-end;justify-content:center;font-family:Cairo,Tahoma,sans-serif;direction:rtl}
.nv85-dl{background:#fff;color:#0f172a;width:100%;max-width:520px;border-radius:20px 20px 0 0;padding:18px 18px calc(18px + env(safe-area-inset-bottom));max-height:88vh;overflow:auto}
@media(min-width:700px){.nv85-ov{align-items:center}.nv85-dl{border-radius:20px}}
.nv85-dl h3{font-size:1.1rem;margin:0 0 4px;display:flex;gap:10px;align-items:center}.nv85-dl h3 img{width:36px;height:36px;border-radius:9px}
.nv85-dl ol{padding-inline-start:20px;margin:10px 0;line-height:2}.nv85-dl .k{display:inline-block;border:1px solid #cbd5e1;border-radius:6px;padding:0 6px;background:#f8fafc;font-weight:700}
.nv85-dl .tabs{display:flex;gap:6px;margin:10px 0 4px}.nv85-dl .tabs button{flex:1;border:1px solid #cbd5e1;background:#fff;border-radius:10px;padding:7px;font:inherit;cursor:pointer}
.nv85-dl .tabs button.on{background:#0f172a;color:#fff;border-color:#0f172a}
.nv85-dl .note{font-size:.82rem;color:#475569;background:#f1f5f9;border-radius:10px;padding:8px 10px}
.nv85-dl .act{display:flex;gap:8px;margin-top:12px}.nv85-dl .act button{flex:1;border:0;border-radius:12px;padding:10px;font:inherit;font-weight:700;cursor:pointer}
.nv85-dl .act .go{background:linear-gradient(90deg,#0ea5e9,#2563eb,#7c3aed);color:#fff}.nv85-dl .act .cl{background:#e2e8f0;color:#0f172a}
@media(prefers-color-scheme:dark){.nv85-dl{background:#0f172a;color:#e2e8f0}.nv85-dl .k{background:#1e293b;border-color:#334155}.nv85-dl .note{background:#1e293b;color:#cbd5e1}.nv85-dl .tabs button{background:#0f172a;color:#e2e8f0;border-color:#334155}.nv85-dl .tabs button.on{background:#2563eb}.nv85-dl .act .cl{background:#1e293b;color:#e2e8f0}}
@media print{.nv85-bar,.nv85-ov{display:none!important}}
</style>
<script id="nv-nv85">
/* NV85 — Solvix as a phone app (Android and iPhone), installed from the site (no store):
   manifest.webmanifest + icons/ (icons, full screen, own window), the service worker of NV56 (works offline, updates itself).
   - Android / desktop Chrome / Edge: the browser's own install prompt (beforeinstallprompt) behind «📲 تثبيت التطبيق».
   - iPhone / iPad: Safari has no prompt — a sheet shows «مشاركة ← إضافة إلى الشاشة الرئيسية» (other iPhone browsers: open in Safari first).
   - A customer's own project (link ?project=…): the manifest is replaced by one whose start address keeps ?project=…, so the installed
     app opens on that customer's database (on iPhone the home-screen app does not share Safari's storage).
   Entry points: a dismissible bar on phones (hidden 14 days after ✕), the admin user menu, the field sidebar and «حسابي», window.nv85Install(). */
const PWA85={evt:null,done:false};
const st85=()=>{try{return matchMedia('(display-mode: standalone)').matches||matchMedia('(display-mode: fullscreen)').matches||navigator.standalone===true}catch(e){return false}};
const ios85=()=>/iPad|iPhone|iPod/.test(navigator.userAgent)||(navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1);
const and85=()=>/Android/i.test(navigator.userAgent);
const safari85=()=>ios85()&&!/CriOS|FxiOS|EdgiOS|OPiOS|GSA\//.test(navigator.userAgent);
const phone85=()=>ios85()||and85()||(matchMedia&&matchMedia('(pointer:coarse)').matches&&innerWidth<900);
window.addEventListener('beforeinstallprompt',e=>{e.preventDefault();PWA85.evt=e;bar85()});
window.addEventListener('appinstalled',()=>{PWA85.evt=null;PWA85.done=true;try{localStorage.setItem('nv85_installed','1')}catch(e){}document.getElementById('nv85Bar')?.remove();if(window.toast)toast('تم تثبيت Solvix على جهازك ✓',5000)});
/* a customer's project link: the installed app must open on the same project */
(function(){try{const p=new URLSearchParams(location.search).get('project');if(!p)return;
  const base=location.origin+location.pathname.replace(/index\.html$/,''),start=base+'?project='+encodeURIComponent(p);
  const m={id:start,name:'Solvix — حصر الأصول',short_name:'Solvix',lang:'ar',dir:'rtl',start_url:start,scope:base,display:'standalone',background_color:'#0e2c45',theme_color:'#0f172a',
    icons:[{src:base+'icons/icon-192.png',sizes:'192x192',type:'image/png',purpose:'any'},{src:base+'icons/icon-512.png',sizes:'512x512',type:'image/png',purpose:'any'},{src:base+'icons/maskable-512.png',sizes:'512x512',type:'image/png',purpose:'maskable'}]};
  const l=document.getElementById('nv85-manifest');if(l)l.href='data:application/manifest+json;charset=utf-8,'+encodeURIComponent(JSON.stringify(m))}catch(e){}})();
const ICON85='icons/icon-192.png';
function hidden85(){try{const t=+localStorage.getItem('nv85_hide')||0;return Date.now()<t}catch(e){return false}}
function bar85(){if(st85()||PWA85.done||hidden85()||document.getElementById('nv85Bar'))return;if(!(phone85()||PWA85.evt))return;
  const h=location.hash||'';if(/^#(contract|invoice|reset-password|forgot|req\/|home\/price)/.test(h))return;
  /* NV129: once per visit, on the first page only — it no longer follows every page */try{if(sessionStorage.getItem('nv129_bar'))return;sessionStorage.setItem('nv129_bar','1')}catch(e){}
  document.body.insertAdjacentHTML('beforeend',`<div class="nv85-bar" id="nv85Bar" role="dialog" aria-label="تثبيت التطبيق"><img src="${ICON85}" alt=""><div><b>ثبّت تطبيق Solvix</b>أيقونة على شاشتك، يفتح بملء الشاشة ويعمل بلا إنترنت.</div>
   <button type="button" class="go" data-nv85="go">📲 تثبيت</button><button type="button" class="x" data-nv85="x" aria-label="إغلاق">✕</button></div>`)}
async function nv85Install(){if(st85()){if(window.toast)toast('أنت تستخدم تطبيق Solvix المثبَّت الآن ✓',4000);return 'installed'}
  if(PWA85.evt){const e=PWA85.evt;PWA85.evt=null;try{await e.prompt();const r=await e.userChoice;if(r&&r.outcome==='accepted'){document.getElementById('nv85Bar')?.remove();return 'accepted'}return 'dismissed'}catch(er){}}
  help85();return 'help'}
window.nv85Install=nv85Install;
function help85(tab){document.getElementById('nv85Ov')?.remove();const t=tab||(ios85()?'ios':and85()?'and':'pc');
  const S={ios:`${safari85()?'':'<div class="note">⚠️ افتح هذه الصفحة في متصفح <b>Safari</b> أولاً — التثبيت على الآيفون يتم من Safari فقط.</div>'}
     <ol><li>اضغط زر المشاركة <span class="k">⬆︎</span> أسفل الشاشة (أو أعلاها في الآيباد).</li><li>اختر <span class="k">إضافة إلى الشاشة الرئيسية</span> (<bdi dir="ltr">Add to Home Screen</bdi>).</li><li>اضغط <span class="k">إضافة</span>، وستظهر أيقونة Solvix على شاشتك.</li></ol>
     <div class="note">افتح Solvix بعد ذلك من الأيقونة دائماً. سجّل الدخول مرة واحدة داخل التطبيق.</div>`,
   and:`<ol><li>افتح الصفحة في <b>Chrome</b>.</li><li>اضغط القائمة <span class="k">⋮</span> أعلى الشاشة.</li><li>اختر <span class="k">تثبيت التطبيق</span> أو <span class="k">إضافة إلى الشاشة الرئيسية</span>.</li></ol>
     <div class="note">في متصفح سامسونج: القائمة <span class="k">☰</span> ← <span class="k">إضافة الصفحة إلى</span> ← <span class="k">الشاشة الرئيسية</span>.</div>`,
   pc:`<ol><li>في Chrome أو Edge اضغط أيقونة التثبيت <span class="k">⊕</span> في شريط العنوان.</li><li>أو من القائمة: <span class="k">تثبيت Solvix</span>.</li></ol>`};
  document.body.insertAdjacentHTML('beforeend',`<div class="nv85-ov" id="nv85Ov"><div class="nv85-dl" role="dialog" aria-modal="true"><h3><img src="${ICON85}" alt="">تثبيت تطبيق Solvix</h3>
   <div style="font-size:.88rem;color:inherit;opacity:.8">بدون متجر تطبيقات: يُثبَّت من هذا الموقع ويتحدّث تلقائياً.</div>
   <div class="tabs">${[['ios','آيفون / آيباد'],['and','أندرويد'],['pc','كمبيوتر']].map(([k,l])=>`<button type="button" data-nv85t="${k}" class="${k===t?'on':''}">${l}</button>`).join('')}</div>
   <div data-nv85b>${S[t]}</div><div class="act">${PWA85.evt?'<button type="button" class="go" data-nv85="go">📲 تثبيت الآن</button>':''}<button type="button" class="cl" data-nv85="cl">تم</button></div></div></div>`);
  const ov=document.getElementById('nv85Ov');ov.onclick=e=>{if(e.target===ov)ov.remove()};ov.querySelectorAll('[data-nv85t]').forEach(b=>b.onclick=()=>help85(b.dataset.nv85t))}
window.help85=help85;
document.addEventListener('click',e=>{const b=e.target.closest&&e.target.closest('[data-nv85]');if(!b)return;const a=b.dataset.nv85;
  if(a==='x'){try{localStorage.setItem('nv85_hide',String(Date.now()+14*864e5))}catch(er){}document.getElementById('nv85Bar')?.remove()}
  else if(a==='cl')document.getElementById('nv85Ov')?.remove();
  else if(a==='go'||a==='menu'){e.preventDefault();document.getElementById('nv85Ov')?.remove();nv85Install()}});
/* menu entries: admin user menu, field sidebar, field «حسابي» — added when those parts are on the page */
function entries85(){if(st85())return;
  const um=document.querySelector('.user-menu .user-footer');if(um&&!um.querySelector('[data-nv85]'))um.insertAdjacentHTML('afterbegin','<a href="javascript:void 0" class="btn btn-outline-success" data-nv85="menu"><i class="bi bi-phone me-1"></i>تثبيت التطبيق</a>');
  const sd=document.getElementById('nv52Side');if(sd&&!sd.querySelector('[data-nv85]')){const acc=sd.querySelector('[data-nav52="#account"]');(acc||sd.lastElementChild)?.insertAdjacentHTML('beforebegin','<a data-nv85="menu"><span class="ic">📲</span>تثبيت التطبيق</a>')}
  if(/^#account/.test(location.hash||'')){const m=document.querySelector('main');if(m&&!m.querySelector('[data-nv85acc]'))m.insertAdjacentHTML('beforeend',`<div data-nv85acc style="margin:14px auto;max-width:640px;padding:14px;border-radius:14px;border:1px solid #cbd5e1;display:flex;gap:12px;align-items:center"><img src="${ICON85}" alt="" style="width:44px;height:44px;border-radius:10px"><div style="flex:1"><b>تطبيق Solvix على جوالك</b><div style="font-size:.85rem;opacity:.8">ثبّته على الشاشة الرئيسية ليفتح بملء الشاشة ويعمل بلا إنترنت.</div></div><button type="button" data-nv85="menu" style="border:0;border-radius:10px;padding:8px 12px;background:#2563eb;color:#fff;font-weight:700">📲 تثبيت</button></div>`)}}
window.addEventListener('hashchange',()=>setTimeout(()=>{document.getElementById('nv85Bar')?.remove();entries85();bar85()},80));setInterval(entries85,1500);
window.addEventListener('load',()=>setTimeout(()=>{entries85();bar85()},1500));
</script>
