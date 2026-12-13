<style id="nv-nv107">
.c107-box{margin-top:.6rem;text-align:center;font-size:.86rem;color:#475569}
.c107-box a,.c107-box button.lk{color:#2563eb;font-weight:700;background:none;border:0;cursor:pointer;text-decoration:none}
.c107-prj{margin:0 0 .8rem;padding:.55rem .8rem;border-radius:12px;background:#eef2ff;color:#1e3a8a;font-size:.86rem;display:flex;gap:.5rem;align-items:center;justify-content:space-between;flex-wrap:wrap}
.c107-prj b{color:#0f172a}
#c107Wait{position:fixed;inset:0;z-index:2300;background:rgba(15,23,42,.65);display:flex;align-items:center;justify-content:center;color:#fff;font:700 1.05rem Cairo,Tahoma,sans-serif;text-align:center;padding:20px}
#c107Dlg{position:fixed;inset:0;z-index:2100;background:rgba(15,23,42,.55);display:flex;align-items:center;justify-content:center;padding:16px;direction:rtl}
#c107Dlg .bx{background:#fff;border-radius:16px;max-width:520px;width:100%;padding:18px;max-height:92vh;overflow:auto}
#c107Dlg .qr{width:180px;margin:.4rem auto}#c107Dlg .qr svg{width:100%;height:auto}
#c107Dlg code{display:block;word-break:break-all;background:#f1f5f9;border-radius:8px;padding:.5rem;font-size:.75rem;direction:ltr;text-align:left}
</style>
<script id="nv-nv107">
/* NV107: a client project's account signs in from the MAIN Solvix app.
   The main app (and the phone app installed from it) is connected to the site's own project; the owner of a new client project
   has his account only in his company's project. On «wrong e-mail or password» the app asks the site project which client project
   that e-mail belongs to (anon nv_login_route, migration 080), signs in there, remembers that project on this device and reloads.
   «🏢 لديك رمز شركة؟» does the same from the company code (nv_login_code). Only public connections (address + publishable key). */
const C107={k:'nv107_proj'};
const c107Proj=()=>{const p=lsGet(C107.k,null);try{return p&&Cloud.cfg()&&p.url===Cloud.cfg().url?p:null}catch(e){return null}};
const c107Link=()=>!!new URLSearchParams(location.search||'').get('project');
const c107Main=()=>!c107Link()&&!c107Proj();
async function c107Rpc(fn,args){const c=await ct76Client();const r=await c.rpc(fn,args);if(r.error)throw Error(r.error.message);return r.data}
function c107Wait(t){let w=document.getElementById('c107Wait');if(!t){if(w)w.remove();return}if(!w){w=document.createElement('div');w.id='c107Wait';document.body.appendChild(w)}w.textContent=t}
// open a client project on this device: save its public connection, then reload (the session, if any, is already stored under its key)
function c107Open(p,hash){Cloud.setCfg({url:p.url,key:p.key});lsSet(C107.k,{url:String(p.url).replace(/\/+$/,''),name:p.name||'',code:p.code||''});
  c107Wait('🏢 '+tx('جارٍ فتح مشروع','Opening project')+' '+(p.name||'')+'…');location.hash=hash||'#login';setTimeout(()=>location.reload(),60)}
async function c107Try(email,pw){let list=[];try{list=await c107Rpc('nv_login_route',{p_email:email})||[]}catch(e){return false}
  if(!list.length)return false;if(!(window.supabase&&window.supabase.createClient))await loadScript(NV_LIB);
  c107Wait(tx('🔎 حسابك تابع لمشروع شركة — جارٍ الدخول…','🔎 Your account belongs to a company project — signing in…'));
  for(const p of list){try{if(!cfgOk({url:p.url,key:p.key}))continue;
    const c=window.supabase.createClient(p.url,p.key,{auth:{persistSession:true,autoRefreshToken:false,storageKey:'solvix-auth-'+new URL(p.url).hostname}});
    const r=await c.auth.signInWithPassword({email,password:pw});if(r.error||!r.data||!r.data.user)continue;c107Open(p,'#login');return true}catch(e){}}
  c107Wait('');return false}
{const _si=Cloud.signIn.bind(Cloud);Cloud.signIn=async function(email,pw){try{return await _si(email,pw)}catch(er){
  if(!/Invalid login/i.test(er&&er.message||'')||!c107Main()||!String(email).includes('@')||/@novaro\.local$/i.test(email))throw er;
  if(await c107Try(String(email).trim().toLowerCase(),pw))return new Promise(()=>{});throw er}}}
async function c107Code(){const code=(prompt(tx('أدخل رمز الشركة كما وصلك (مثل CL-0001):','Enter your company code (e.g. CL-0001):'))||'').trim();if(!code)return;
  try{const p=await c107Rpc('nv_login_code',{p_code:code});if(!p)return alert(tx('لم يُعثر على شركة بهذا الرمز.','No company with this code.'));c107Open(p,'#login')}catch(e){alert(/too many/i.test(e.message)?tx('محاولات كثيرة — حاول بعد ساعة.','Too many attempts — try in an hour.'):e.message)}}
function c107Back(){localStorage.removeItem(NV_CFG_KEY);localStorage.removeItem(C107.k);location.hash='#login';location.reload()}
function c107Auth(){const f=document.querySelector('.sx-auth form');if(!f||f.parentElement.querySelector('[data-c107]'))return;
  const p=c107Proj();
  if(p)f.insertAdjacentHTML('beforebegin',`<div class="c107-prj" data-c107="prj"><span>🏢 ${tx('مشروع','Project')}: <b>${esc(p.name||p.code||new URL(p.url).hostname)}</b></span><button type="button" class="btn btn-sm btn-link p-0" data-c107-back>↩️ ${tx('الموقع الرئيسي','Main site')}</button></div>`);
  else if(!c107Link())f.insertAdjacentHTML('afterend',`<div class="c107-box" data-c107="code">${tx('حسابك في مشروع شركة؟ ادخل ببريدك مباشرة، أو','Company account? Sign in with your e-mail, or')} <button type="button" class="lk" data-c107-code>🏢 ${tx('ادخل برمز الشركة','use the company code')}</button></div>`)}
setInterval(c107Auth,800);addEventListener('hashchange',()=>setTimeout(c107Auth,150));
document.addEventListener('click',e=>{if(e.target.closest('[data-c107-code]')){e.preventDefault();c107Code()}else if(e.target.closest('[data-c107-back]')){e.preventDefault();c107Back()}});
// clients page: «📲 رابط التطبيق» per client — the install link of his project (opens on his project), company code, QR, WhatsApp
function c107ClientLink(c){const base=location.origin+location.pathname.replace(/index\.html$/,'');return base+'?project='+encodeURIComponent(btoa(unescape(encodeURIComponent(JSON.stringify({url:c.project_url,key:c.publishable_key})))))+'#login'}
async function c107AppDlg(id){let c;try{const c0=await Cloud.sb();const r=await c0.rpc('nv_clients_list');c=(r.data||[]).find(x=>x.id===id)}catch(e){}
  if(!c||!c.project_url||!c.publishable_key)return alert('مشروع العميل لم يُجهَّز بعد.');
  const link=c107ClientLink(c);let qr='';try{await needQR();qr=qrSvg(link)}catch(e){}
  const msg=`مرحباً ${c.contact_name||''}،\nتطبيق Solvix لمشروع «${c.name}»:\n${link}\n\nعلى الجوال: افتح الرابط ثم «تثبيت التطبيق» (iPhone: من Safari ← مشاركة ← إضافة إلى الشاشة الرئيسية).\nأو من تطبيق Solvix الأصلي: ادخل ببريدك وكلمة المرور مباشرة${c.code?`، أو برمز الشركة ${c.code}`:''}.`;
  document.getElementById('c107Dlg')?.remove();const d=document.createElement('div');d.id='c107Dlg';
  d.innerHTML=`<div class="bx"><h5 class="fw-bold">📲 تطبيق الجوال — ${esc(c.name)}</h5>
   <p class="small text-muted mb-2">هذا الرابط يفتح Solvix على مشروع العميل نفسه؛ إذا ثبّته من الرابط بقي التطبيق مرتبطاً بمشروعه.</p>
   ${qr?`<div class="qr">${qr}</div>`:''}<code data-c107l>${esc(link)}</code>
   ${c.code?`<p class="small mt-2 mb-1">رمز الشركة: <b data-c107c>${esc(c.code)}</b> — يدخل به من التطبيق الأصلي، أو ببريده مباشرة.</p>`:''}
   <div class="d-flex flex-wrap gap-2 mt-2"><button class="btn btn-sm btn-primary" data-c107cp>📋 نسخ الرابط</button>
    <a class="btn btn-sm btn-success" target="_blank" rel="noopener" data-c107wa href="https://wa.me/?text=${encodeURIComponent(msg)}">واتساب</a>
    <a class="btn btn-sm btn-outline-primary" target="_blank" rel="noopener" href="${esc(link)}">فتح</a><button class="btn btn-sm btn-outline-secondary ms-auto" data-c107x>إغلاق</button></div></div>`;
  document.body.appendChild(d);d.onclick=e=>{if(e.target===d||e.target.closest('[data-c107x]'))d.remove();if(e.target.closest('[data-c107cp]'))navigator.clipboard.writeText(link).then(()=>alert('نُسخ الرابط.'),()=>{})}}
window.c107AppDlg=c107AppDlg;
setInterval(()=>{if(!/^#admin\/clients/.test(location.hash))return;for(const b of document.querySelectorAll('[data-client-edit]')){if(b.parentElement.querySelector('[data-c107app]'))continue;
  b.insertAdjacentHTML('beforebegin',`<button type="button" class="btn btn-sm btn-outline-success" data-c107app="${esc(b.dataset.clientEdit)}">📲 رابط التطبيق</button>`)}},700);
document.addEventListener('click',e=>{const b=e.target.closest('[data-c107app]');if(b){e.preventDefault();c107AppDlg(b.dataset.c107app)}});
</script>
