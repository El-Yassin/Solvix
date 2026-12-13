<style id="nv-nv108">
.c108-conn{margin-top:.7rem;text-align:center;font-size:.78rem;color:#64748b;direction:rtl}
.c108-conn b{color:#0f172a}.c108-conn code{font-size:.72rem;direction:ltr;unicode-bidi:embed;color:#64748b}
.c108-hint{display:block;margin-top:.35rem;font-weight:600}
</style>
<script id="nv-nv108">
/* NV108: sign-in help.
   1) «نسيت كلمة المرور؟» = a 6-digit code by e-mail (client-manager public actions pw_send / pw_reset on the site project, which reaches the
      project this page is connected to). No reset link, so no «Redirect URLs» setting is needed in a new project.
   3) A failed sign-in says which case it is (login_check): no account in this project (and which company has the e-mail), wrong password,
      account stopped, account not linked.
   4) A new password set by the owner / manager for a person opens the «send the sign-in data» window (WhatsApp / e-mail), and its link
      keeps the company project.
   5) Under the sign-in form: «🔌 متصل بمشروع: …» — the project this device signs in to. */
const P108={url:()=>{try{return Cloud.cfg().url}catch(e){return ''}}};
async function cm108(body){const c=await ct76Client();const {data,error}=await c.functions.invoke('client-manager',{body:{...body,project_url:P108.url()}});
  if(error){let j=null;try{j=await error.context.json()}catch(e){}if(j&&typeof j==='object'&&'ok' in j)return j;const x=Error(error.message||'network');x.net=true;throw x}return data}
const name108=()=>{const p=window.c107Proj&&c107Proj();if(p&&p.name)return p.name;try{const n=appName();if(n)return n}catch(e){}try{return new URL(P108.url()).hostname}catch(e){return 'Solvix'}};
const ST108={
  none:(r)=>tx(`لا يوجد حساب بهذا البريد في مشروع «${r.project}».`,`No account with this e-mail in «${r.project}».`)+(r.others&&r.others.length?' '+tx(`البريد مسجّل لدى: ${r.others.map(o=>o.name+(o.code?` (رمز الشركة ${o.code})`:'')).join('، ')} — ادخل برمز الشركة من الأسفل.`,`It is registered with: ${r.others.map(o=>o.name).join(', ')} — use the company code below.`):' '+tx('تأكد من البريد، أو اطلب من مدير المشروع إضافتك.','Check the e-mail, or ask the project manager to add you.')),
  ok:(r)=>tx(`كلمة المرور غير صحيحة لهذا الحساب في مشروع «${r.project}». اضغط «نسيت كلمة المرور؟» ليصلك رمز على بريدك.`,`Wrong password for this account in «${r.project}». Use «Forgot your password?» to get a code by e-mail.`),
  stopped:(r)=>tx(`الحساب موقوف في مشروع «${r.project}» — راجع مدير المشروع.`,`This account is stopped in «${r.project}» — ask the project manager.`),
  nologin:(r)=>tx(`الحساب موجود في مشروع «${r.project}» لكنه غير مرتبط بأي صلاحية — راجع مدير المشروع.`,`The account exists in «${r.project}» but has no role — ask the project manager.`)};
// 3) the failed sign-in names its case (after NV107 has tried the e-mail's company project)
{const _si=Cloud.signIn.bind(Cloud);Cloud.signIn=async function(email,pw){try{return await _si(email,pw)}catch(er){
  if(!/Invalid login/i.test(er&&er.message||'')||!String(email).includes('@')||/@novaro\.local$/i.test(email))throw er;
  let r=null;try{r=await cm108({action:'login_check',email:String(email).trim().toLowerCase()})}catch(e){throw er}
  if(!r||!r.ok||!ST108[r.state])throw er;const x=Error(ST108[r.state](r));x.c108=r.state;throw x}}}
// 1) password reset by a code
const _vForgot108=vForgot;
vForgot=function(ok,err){
  authPage({kind:'all',title:tx('استعادة كلمة المرور','Reset your password'),sub:tx(`اكتب بريدك المسجّل في «${name108()}» وسيصلك رمز من 6 أرقام`,`Enter your e-mail registered in «${name108()}»; a 6-digit code will be sent`),ok,err,
    alt:`<a href="#login">${tx('العودة لتسجيل الدخول','Back to sign in')}</a>`,
    fields:[{id:'em',label:tx('البريد الإلكتروني','E-mail'),type:'email',icon:'bi-envelope',ph:'name@example.com',value:(lsGet('nv_remember_all','')||'').includes('@')?lsGet('nv_remember_all',''):'',auto:'username',dir:'ltr',bad:1}],
    submit:tx('إرسال الرمز','Send the code'),
    onSubmit:async()=>{const em=$('#em').value.trim().toLowerCase();
      if(!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(em)||em.endsWith('@novaro.local'))return vForgot('',tx('اكتب بريدك الإلكتروني الصحيح. إن لم يكن لحسابك بريد فاطلب من مدير المشروع كلمة مرور جديدة.','Enter your e-mail. Without one, ask the project manager for a new password.'));
      let r;try{r=await cm108({action:'pw_send',email:em})}catch(e){
        /* the code service is not deployed / reachable: fall back to Supabase's reset link (needs Redirect URLs in that project) */
        try{const c=await Cloud.sb();Cloud.chk(await c.auth.resetPasswordForEmail(em,{redirectTo:location.origin+location.pathname+location.search}));
          return _vForgot108(tx(`إذا كان البريد <b dir="ltr">${esc(em)}</b> مسجلاً فستصله رسالة فيها رابط تعيين كلمة مرور جديدة. راجع البريد غير الهام.`,`If <b dir="ltr">${esc(em)}</b> is registered, a reset link is on its way.`))}
        catch(er){return _vForgot108('',/rate|too many|security purposes/i.test(er.message)?tx('طلبات كثيرة — انتظر دقيقة ثم حاول مرة أخرى.','Too many requests — wait a minute.'):er.message)}}
      if(r&&r.ok)return vForgot2(em,'',r.minutes||15);
      if(r&&ST108[r.state]&&r.state!=='ok')return vForgot('',ST108[r.state](r));
      return vForgot('',r&&r.error==='too many attempts'?tx('طلبات كثيرة لهذا البريد — حاول بعد ساعة.','Too many requests — try in an hour.'):r&&r.state==='project'?tx('هذا المشروع غير معروف للمنصة — راجع مدير المشروع.','Unknown project — ask the project manager.'):tx('تعذر إرسال الرمز: ','Could not send the code: ')+((r&&r.error)||''))}})};
function vForgot2(em,err,min){
  authPage({kind:'all',title:tx('أدخل الرمز وكلمة المرور الجديدة','Enter the code and a new password'),sub:tx(`أرسلنا رمزاً من 6 أرقام إلى ${esc(em)} — صالح ${min||15} دقيقة. راجع البريد غير الهام إن لم يصل.`,`A 6-digit code was sent to ${esc(em)} — valid ${min||15} minutes.`),err,
    alt:`<a href="#forgot">${tx('إرسال رمز جديد','Send a new code')}</a>`,
    fields:[{id:'c108',label:tx('الرمز','Code'),type:'text',icon:'bi-123',ph:'000000',auto:'one-time-code',dir:'ltr',bad:1},
      {id:'pw',label:tx('كلمة المرور الجديدة (8 أحرف على الأقل)','New password (8+ characters)'),type:'password',icon:'bi-lock',auto:'new-password',dir:'ltr',bad:1},
      {id:'pw2',label:tx('تأكيد كلمة المرور','Confirm the password'),type:'password',icon:'bi-lock',auto:'new-password',dir:'ltr',bad:1}],
    submit:tx('حفظ والدخول','Save and sign in'),
    onSubmit:async()=>{const code=($('#c108').value||'').replace(/[٠-٩]/g,d=>'٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/\D/g,''),pw=$('#pw').value,pw2=$('#pw2').value;
      if(code.length!==6)return vForgot2(em,tx('اكتب الرمز المكوّن من 6 أرقام.','Enter the 6-digit code.'),min);
      if(pw.length<8)return vForgot2(em,tx('كلمة المرور 8 أحرف على الأقل.','At least 8 characters.'),min);
      if(pw!==pw2)return vForgot2(em,tx('كلمتا المرور غير متطابقتين.','The passwords do not match.'),min);
      let r;try{r=await cm108({action:'pw_reset',email:em,code,password:pw})}catch(e){return vForgot2(em,tx('تعذر الاتصال — تحقق من الإنترنت.','Cannot reach the server.'),min)}
      if(!r||!r.ok){const m={'wrong code':tx(`الرمز غير صحيح${r&&r.left>=0?` — بقيت ${r.left} محاولات`:''}.`,'Wrong code.'),expired:tx('انتهت صلاحية الرمز أو استُخدم — اطلب رمزاً جديداً.','The code expired — request a new one.'),locked:tx('محاولات كثيرة بهذا الرمز — اطلب رمزاً جديداً.','Too many tries — request a new code.'),'too many attempts':tx('محاولات كثيرة — حاول بعد ساعة.','Too many attempts — try in an hour.'),'weak password':tx('كلمة المرور 8 أحرف على الأقل.','At least 8 characters.')}[r&&r.error]||((r&&r.error)||'');return vForgot2(em,m,min)}
      try{const me=await Cloud.signIn(em,pw);return afterSignIn(me,em)}catch(e){return vCloudLogin(tx('تم تغيير كلمة المرور — ادخل بها الآن.','Password changed — sign in now.'),em)}}})}
window.vForgot2=vForgot2;
// 4) the sign-in link sent with a new password keeps the company project
{const _l=window.cr105Link;if(_l)window.cr105Link=cr105Link=function(){try{const c=Cloud.cfg();if(c&&SOLVIX_CFG&&c.url!==SOLVIX_CFG.url)return Cloud.link()}catch(e){}return _l()}}
// 5) the project this device signs in to
function c108Conn(){const f=document.querySelector('.sx-auth form');if(!f||!window.Cloud||!Cloud.on)return;const card=f.parentElement;let el=card.querySelector('[data-c108]');
  const n=name108();let host='';try{host=new URL(P108.url()).hostname.split('.')[0]}catch(e){}
  const html=`🔌 ${tx('متصل بمشروع','Connected to')}: <b>${esc(n)}</b> <code>${esc(host)}</code>`;
  if(!el){card.insertAdjacentHTML('beforeend',`<div class="c108-conn" data-c108>${html}</div>`);return}if(el.innerHTML!==html)el.innerHTML=html}
setInterval(c108Conn,900);addEventListener('hashchange',()=>setTimeout(c108Conn,150));
</script>
