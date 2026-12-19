// Provider control plane. Deploy on the provider project ONLY with --no-verify-jwt.
// Every interactive action verifies the caller using Auth + nv_me().sys.
// Secrets: CLIENTS_ENCRYPTION_KEY (32 random bytes, base64), RESEND_API_KEY, MAIL_FROM,
// CRON_SECRET, and standard SUPABASE_URL/ANON_KEY/SERVICE_ROLE_KEY.
import {createClient} from 'jsr:@supabase/supabase-js@2';
import {clientInput,initialTrial,trialExtension,projectUrl,portalUrl,isPublicKey,clientLink,encryptCredential,decryptCredential,password,welcomeHtml,esc,isMail,isServiceKey,sendMail,pwCode,sha256hex,pwMailHtml} from './shared.js';
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization,apikey,content-type,x-client-info,x-cron-secret','Access-Control-Allow-Methods':'POST,OPTIONS'};
const json=(x,status=200)=>new Response(JSON.stringify(x),{status,headers:{...cors,'Content-Type':'application/json'}});
const checked=({data,error})=>{if(error)throw Error(error.message);return data};
const clean=e=>String(e?.message||e).replace(/sb_secret_[A-Za-z0-9_-]+/g,'[secret]').replace(/eyJ[A-Za-z0-9_.-]{30,}/g,'[token]').slice(0,500);
const adminClient=(url,key)=>createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response('ok',{headers:cors});if(req.method!=='POST')return json({error:'POST only'},405);
 let central,clientId=null,lock=null,contract=null,publicTrial=false;
 try{
  // NV78: a buildings file of the onboarding wizard is sent in chunks of up to 500 rows; every other request stays small
  if(Number(req.headers.get('content-length')||0)>400000)return json({error:'request too large'},413);
  const raw=await req.text();if(raw.length>400000)return json({error:'request too large'},413);const body=JSON.parse(raw);publicTrial=['trial_start','trial_finish'].includes(body.action);
  if(raw.length>(['create','save'].includes(body.action)?700000:24000)&&body.action!=='schools_import')return json({error:'request too large'},413);
  const url=Deno.env.get('SUPABASE_URL'),service=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY'),encryption=Deno.env.get('CLIENTS_ENCRYPTION_KEY');
  if(!encryption)throw Error('CLIENTS_ENCRYPTION_KEY is not configured');
  central=adminClient(url,service);
  // NV108: public sign-in help (no account needed): which case a failed sign-in is, and a password reset by a 6-digit code.
  // The account is looked up in the project the page is connected to (this provider project, or a provisioned client project
  // through its stored service key); the new password is set here, so no reset link / Redirect URL is involved.
  if(['login_check','pw_send','pw_reset'].includes(body.action)){
   const email=String(body.email||'').trim().toLowerCase(),purl=String(body.project_url||'').trim().replace(/\/+$/,''),now=Date.now(),act=body.action;
   if(!isMail(email)||!/^https:\/\/[a-z0-9.-]+$/i.test(purl))return json({ok:false,error:'invalid request'},400);
   const rate=async(k,max)=>{const rows=checked(await central.from('nv_pw_log').select('k,at').eq('k',k))||[];
    if(rows.filter(r=>now-new Date(r.at).getTime()<3600e3).length>=max)throw Error('too many attempts');checked(await central.from('nv_pw_log').insert({k,at:new Date(now).toISOString()}))};
   try{
    let tdb,tname;
    if(purl===url.replace(/\/+$/,'')){tdb=central;tname='Solvix'}
    else{const c=(checked(await central.from('nv_clients').select('*').eq('project_url',purl))||[])[0];
     if(!c||!c.provisioned_at)return json({ok:false,state:'project',error:'unknown project'});
     tdb=adminClient(c.project_url,await decryptCredential(c.credential_cipher,encryption,c.id));tname=c.name}
    const findUser=async()=>{for(let page=1;page<=50;page++){const d=checked(await tdb.auth.admin.listUsers({page,perPage:1000}));
     const u=(d.users||[]).find(x=>String(x.email||'').toLowerCase()===email);if(u)return u;if((d.users||[]).length<1000)return null}return null};
    const stateOf=async()=>{const u=await findUser();if(!u)return {state:'none'};
     if(u.banned_until&&new Date(u.banned_until).getTime()>now)return {state:'stopped',u};
     try{const st=checked(await tdb.from('nv_staff').select('user_id,active').eq('user_id',u.id))||[],em=checked(await tdb.from('nv_employees').select('id').eq('user_id',u.id))||[];
      if(!st.length&&!em.length)return {state:'nologin',u};if(!em.length&&!st.some(x=>x.active!==false))return {state:'stopped',u}}catch(e){}
     return {state:'ok',u}};
    if(act==='login_check'){
     await rate('c:'+purl+'|'+email,20);const st=await stateOf();
     const others=st.state==='none'?(checked(await central.from('nv_clients').select('name,code,project_url,email,provisioned_at').eq('email',email))||[]).filter(x=>x.provisioned_at&&x.project_url!==purl).map(x=>({name:x.name,code:x.code||''})):[];
     return json({ok:true,state:st.state,project:tname,others});
    }
    if(act==='pw_send'){
     await rate('s:'+purl+'|'+email,5);await rate('s:*',300);const st=await stateOf();
     if(st.state!=='ok')return json({ok:false,state:st.state,project:tname});
     const code=pwCode(),salt=crypto.randomUUID(),minutes=15;
     checked(await central.from('nv_pw_codes').insert({id:crypto.randomUUID(),created_at:new Date(now).toISOString(),project_url:purl,email,user_id:st.u.id,salt,hash:await sha256hex(code+':'+salt),expires_at:new Date(now+minutes*60e3).toISOString(),tries:0}));
     await sendMail(Object.fromEntries(['MAIL_FROM','BREVO_API_KEY','BREVO_URL','RESEND_API_KEY','RESEND_URL'].map(k=>[k,Deno.env.get(k)])),fetch,{to:[email],cc:[],subject:`Solvix — رمز استعادة كلمة المرور (${tname})`,html:pwMailHtml(tname,code,minutes)});
     return json({ok:true,sent:true,project:tname,minutes});
    }
    // pw_reset
    const pw=String(body.password||'');if(pw.length<8||pw.length>72)return json({ok:false,error:'weak password'});
    await rate('r:'+purl+'|'+email,20);
    const rows=(checked(await central.from('nv_pw_codes').select('*').eq('project_url',purl).eq('email',email))||[]).filter(r=>!r.used_at).sort((a,b)=>String(b.created_at).localeCompare(String(a.created_at)));
    const r=rows[0];if(!r||new Date(r.expires_at).getTime()<now)return json({ok:false,error:'expired'});
    if(r.tries>=5)return json({ok:false,error:'locked'});
    if(await sha256hex(String(body.code||'').trim()+':'+r.salt)!==r.hash){checked(await central.from('nv_pw_codes').update({tries:r.tries+1}).eq('id',r.id));return json({ok:false,error:'wrong code',left:4-r.tries})}
    checked(await central.from('nv_pw_codes').update({used_at:new Date(now).toISOString()}).eq('id',r.id));
    checked(await tdb.auth.admin.updateUserById(r.user_id,{password:pw,email_confirm:true}));
    try{await central.from('nv_audit').insert({actor:null,table_name:'auth.users',operation:'PW_RESET_CODE',row_id:String(r.user_id),new_data:{project:purl}})}catch(e){}
    return json({ok:true,project:tname});
   }catch(e){const m=clean(e);return json({ok:false,error:/too many/.test(m)?'too many attempts':m})}
  }
  // NV136 self-service is opt-in: only pre-registered, empty client databases can be allocated.
  const selfTrial=body.action==='trial_finish';
  const trialHash=(id,code)=>sha256hex(id+':'+code+':'+encryption);
  if(body.action==='trial_start'){
   const email=String(body.email||'').trim().toLowerCase(),name=String(body.name||'').trim(),company=String(body.company||'').trim();
   if(body.website||!isMail(email)||name.length<2||name.length>120||company.length<2||company.length>160)return json({ok:false,error:'بيانات التسجيل غير صحيحة'},400);
   const id=crypto.randomUUID(),code=pwCode();
   const state=checked(await central.rpc('nv_trial_issue',{p_id:id,p_email:email,p_name:name,p_company:company,p_hash:await trialHash(id,code)}));
   if(state!=='sent')return json({ok:false,state,error:state==='unavailable'?'لا توجد مساحة جاهزة حالياً. اطلب تجربة من فريقنا.':'حاول مرة أخرى لاحقاً.'});
   await sendMail(Object.fromEntries(['MAIL_FROM','BREVO_API_KEY','BREVO_URL','RESEND_API_KEY','RESEND_URL'].map(k=>[k,Deno.env.get(k)])),fetch,{to:[email],cc:[],subject:'Solvix — تأكيد طلب التجربة',html:'<div dir="rtl"><h2>تأكيد بريدك لبدء التجربة</h2><p>رمز التأكيد: <strong>'+code+'</strong></p><p>صالح لمدة 10 دقائق. لن يبدأ الاشتراك قبل تجهيز المساحة.</p></div>'});
   return json({ok:true,id});
  }
  const cron=!!Deno.env.get('CRON_SECRET')&&req.headers.get('x-cron-secret')===Deno.env.get('CRON_SECRET');
  let actor=null,actorEmail=null,delegate=null,platformOwner=false;
  if(selfTrial){if(cron)return json({error:'not allowed'},403)}
  else if(cron){if(!['reminders','usage','contract_activate'].includes(body.action))return json({error:'not allowed'},403)}
  else{
   const sb=createClient(url,Deno.env.get('SUPABASE_ANON_KEY'),{global:{headers:{Authorization:req.headers.get('Authorization')||''}},auth:{persistSession:false}});
   const user=checked(await sb.auth.getUser());if(!user?.user)return json({error:'not allowed'},403);
   const me=checked(await sb.rpc('nv_me'));platformOwner=!!me?.sys&&me.platform!==false;
   // NV77: companies belong to the platform owner (an Admin with the platform flag); a provider database before 059 has no flag: any Admin, as before
   // NV84: a member of the platform team (given «العملاء» by the platform owner) works on his clients only
   const lvl=me?.plat?.pages?.clients;
   if(!me?.sys||me.platform===false){
    if(!lvl)return json({error:me?.sys?'only the platform owner':'only the system administrator'},403);
    const ids=Array.isArray(me.plat.clients)?me.plat.clients.map(String):null,a=body.action;
    if(['reminders','contract_activate','trial_extend','trial_pool_list','trial_pool_add','trial_pool_remove','trial_upgrade'].includes(a))return json({error:'only the platform owner'},403);
    if(a!=='usage'&&lvl!=='edit')return json({error:'view only'},403);
    if(a==='create'&&ids)return json({error:'client not allowed'},403);
    if(ids&&(a!=='usage'||body.client_id)&&a!=='create'&&!ids.includes(String(body.client_id||'')))return json({error:'client not allowed'},403);
    if(ids&&a==='usage')delegate=ids;
   }
   actor=user.user.id;actorEmail=user.user.email;
  }
  const audit=async(op,id,details={})=>checked(await central.from('nv_audit').insert({actor,table_name:'nv_clients',operation:op,row_id:id,new_data:details}));
  const mail=async(to,cc,subject,html)=>sendMail(Object.fromEntries(['MAIL_FROM','BREVO_API_KEY','BREVO_URL','RESEND_API_KEY','RESEND_URL'].map(k=>[k,Deno.env.get(k)])),fetch,{to,cc,subject,html});
  const remote=async c=>adminClient(c.project_url,await decryptCredential(c.credential_cipher,encryption,c.id));
  const welcome=async(c,pw)=>{
   // NV103: the platform owner sees the new password once (never for the cron / contract path, never stored or logged)
   const shown=pw&&!cron?{password:pw,login_email:c.email,login_url:clientLink(c)}:{};
   try{
    await mail([c.email],[],`Solvix — بيانات دخول ${c.name}`,welcomeHtml(c,pw));
    checked(await central.from('nv_clients').update({mail_status:'credentials_sent'}).eq('id',c.id));
    if(c.cc.length)await mail([c.email],c.cc,`Solvix — ملخص اشتراك ${c.name}`,welcomeHtml(c));
    checked(await central.from('nv_clients').update({mail_status:'sent',last_error:null}).eq('id',c.id));
    await audit('WELCOME_SENT',c.id,{to:c.email,cc:c.cc});return {sent:true,...shown};
   }catch(e){checked(await central.from('nv_clients').update({mail_status:'error',last_error:clean(e)}).eq('id',c.id));return {sent:false,error:clean(e),...shown}}
  };
  const subscription=c=>({customer:c.name,contact_name:c.contact_name,contact_email:c.email,mail_cc:c.cc,portal_url:clientLink(c),provider_email:Deno.env.get('SUPPORT_EMAIL')||actorEmail||null,plan:c.plan,starts_at:c.starts_at,ends_at:c.ends_at,grace_days:c.grace_days,max_schools:c.max_schools,max_field:c.max_field,max_staff:c.max_staff,max_assets:c.max_assets,max_projects:c.max_projects??null,modules:c.modules??null,max_client:c.max_client??null,signoff:!!c.signoff,stage:c.stage||'work',closed_note:c.closed_note||'',updated_at:new Date().toISOString(),updated_by:'provider'});
  // an older client database (before NV75) has no modules / max_projects: write the rest and say so
  const subWrite=async(sb,row)=>{
   const r0=await sb.from('nv_subscription').update(row).eq('id',1);if(!r0.error)return null;
   // NV83: a client database before 063 has no stage: a work stage is written without it, another stage is refused
   if(/stage|closed_note/.test(r0.error.message||'')){if(row.stage&&row.stage!=='work')throw Error('قاعدة العميل قبل ترقية 063: شغّل solvix_setup.sql المحدَّث فيها قبل تغيير مرحلة المشروع.');const {stage,closed_note,...r00}=row;row=r00}
   const r=r0.error&&/stage|closed_note/.test(r0.error.message||'')?await sb.from('nv_subscription').update(row).eq('id',1):r0;if(!r.error)return null;
   if(!/modules|max_projects|max_client|signoff/.test(r.error.message||''))throw Error(r.error.message);
   // retry without the newest columns: first those of 059, then those of 056 / 057
   const {max_client,signoff,...r1}=row;const r2=await sb.from('nv_subscription').update(r1).eq('id',1);
   if(!r2.error)return 'قاعدة العميل قبل ترقية 059: لم يُطبَّق عدد حسابات العميل ولا اعتماد التسليم — شغّل solvix_setup.sql المحدَّث فيها.';
   if(!/modules|max_projects/.test(r2.error.message||''))throw Error(r2.error.message);
   const {modules,max_projects,...rest}=r1;checked(await sb.from('nv_subscription').update(rest).eq('id',1));
   return 'قاعدة العميل قديمة: شغّل migrations/056_projects.sql و 057_modules_usage.sql فيها حتى تُطبَّق الأجزاء وحد المشاريع.';
  };
  // NV81: the client's logos go into its own settings (every report of that database prints them)
  const logosWrite=async(sb,c)=>{if(c.logos===undefined)return null;
   const cur=checked(await sb.from('nv_settings').select('data').eq('id',1));const d=cur?.[0]?.data||{};
   const r=await sb.from('nv_settings').update({data:{...d,logos:c.logos}}).eq('id',1);if(r.error)throw Error(r.error.message);return null};
  // usage numbers of one client (counts only), kept on the provider's list for the owner dashboard
  const usage=async c=>{
   try{const sb=await remote(c),u=checked(await sb.rpc('nv_usage_snapshot'));checked(await central.from('nv_clients').update({usage:u,usage_at:new Date().toISOString(),usage_error:null}).eq('id',c.id));return {id:c.id,ok:true}}
   catch(e){const m=/nv_usage_snapshot/.test(String(e?.message||e))?'قاعدة العميل قبل NV75: شغّل 057_modules_usage.sql فيها':clean(e);await central.from('nv_clients').update({usage_error:m,usage_at:new Date().toISOString()}).eq('id',c.id);return {id:c.id,error:m}}
  };
  const provision=async (c,selfPassword=null)=>{
   let trialStart=null;
   const sb=await remote(c);const branding=checked(await sb.rpc('nv_public_settings'));if(branding?.schema_version!==38)throw Error('حدّث قاعدة العميل إلى NV38 أولاً.');
   // Never attach an already populated customer backend to a different client.
   const other=checked(await sb.from('nv_staff').select('user_id').neq('role','sysadmin'))||[];
   if(!c.provisioned_at&&other.some(x=>x.user_id!==c.remote_user_id))throw Error('مشروع العميل يحتوي حسابات عميل موجود؛ استخدم مشروعاً مستقلاً فارغاً.');
   const pw=selfPassword||password();let uid=c.remote_user_id;
   if(selfPassword){if(c.plan!=='trial'||c.provisioned_at)throw Error('invalid self-service client');
    for(const table of ['nv_schools','nv_collections','nv_projects','nv_employees'])if((checked(await sb.from(table).select('id').limit(1))||[]).length)throw Error('trial slot is not empty');
    const staff=checked(await sb.from('nv_staff').select('user_id,role'))||[],users=checked(await sb.auth.admin.listUsers({page:1,perPage:1000}));
    if(staff.some(x=>x.role!=='sysadmin')||users.users.length>=1000||users.users.some(u=>!staff.some(x=>x.user_id===u.id)))throw Error('trial slot contains an existing account');
    trialStart=initialTrial();c={...c,...trialStart};await subWrite(sb,subscription(c));const check=(checked(await sb.from('nv_subscription').select('plan,ends_at,grace_days').eq('id',1))||[])[0];if(!check||check.plan!=='trial'||Date.parse(check.ends_at)!==Date.parse(c.ends_at)||check.grace_days!==0)throw Error('trial activation failed');}
   if(!uid){
    for(let page=1;;page++){
     const data=checked(await sb.auth.admin.listUsers({page,perPage:1000}));
     const found=data.users.find(u=>u.email?.toLowerCase()===c.email);
     if(found){if(found.app_metadata?.solvix_client_id!==c.id)throw Error('البريد موجود مسبقاً في المشروع ولا يرتبط بطلب تجهيز هذا العميل.');uid=found.id;break}
     if(data.users.length<1000)break;
    }
   }
   if(uid)checked(await sb.auth.admin.updateUserById(uid,{password:pw}));
   else{
    const made=checked(await sb.auth.admin.createUser({email:c.email,password:pw,email_confirm:true,user_metadata:{full_name:c.contact_name},app_metadata:{solvix_client_id:c.id}}));uid=made.user.id;
   }
   checked(await central.from('nv_clients').update({remote_user_id:uid}).eq('id',c.id));
   checked(await sb.from('nv_staff').upsert({user_id:uid,email:c.email,name:c.contact_name,role:'owner',active:true},{onConflict:'user_id'}));
   if(c.plan==='trial'&&!c.provisioned_at&&!trialStart){trialStart=initialTrial();c={...c,...trialStart};}
   const subWarn=await subWrite(sb,subscription(c));
   if(trialStart){const check=(checked(await sb.from('nv_subscription').select('plan,starts_at,ends_at,grace_days').eq('id',1))||[])[0];if(!check||check.plan!=='trial'||Date.parse(check.starts_at)!==Date.parse(trialStart.starts_at)||Date.parse(check.ends_at)!==Date.parse(trialStart.ends_at)||check.grace_days!==0)throw Error('لم يتم التحقق من تفعيل مدة التجربة في قاعدة العميل.');}
   await logosWrite(sb,c);
   const currentSettings=checked(await sb.from('nv_settings').select('data').eq('id',1));
   checked(await sb.from('nv_settings').update({data:{...(currentSettings?.[0]?.data||{}),app_name:'Solvix — '+c.name}}).eq('id',1));
   checked(await central.from('nv_clients').update({status:'active',...trialStart,remote_user_id:uid,provisioned_at:new Date().toISOString(),last_error:null,updated_at:new Date().toISOString()}).eq('id',c.id));
   await audit('PROVISIONED',c.id,{email:c.email,project_url:c.project_url});await usage(c);return {user_id:uid,...(subWarn?{warning:subWarn}:{}),...await welcome(c,selfPassword?null:pw)};
  };
  if(selfTrial){
   const id=String(body.id||''),code=String(body.code||''),pw=String(body.password||'');
   if(!/^[0-9a-f-]{36}$/i.test(id)||!/^\d{6}$/.test(code)||new TextEncoder().encode(pw).length<10||new TextEncoder().encode(pw).length>72)return json({ok:false,error:'تحقق من الرمز وكلمة المرور'},400);
   const claim=checked(await central.rpc('nv_trial_claim',{p_id:id,p_hash:await trialHash(id,code)}));
   if(claim.state!=='claimed')return json({ok:false,state:claim.state,error:claim.state==='existing'?'يوجد حساب مرتبط بهذا البريد؛ استخدم تسجيل الدخول أو استعادة كلمة المرور.':claim.state==='unavailable'?'لا توجد مساحة جاهزة، يرجى التواصل معنا.':'الرمز غير صحيح أو انتهت صلاحيته.'});
   clientId=claim.id;lock=crypto.randomUUID();const c=checked(await central.rpc('nv_client_lock',{p_id:clientId,p_token:lock}));if(!c)throw Error('trial reservation pending');
   try{await audit('SELF_TRIAL_CLAIMED',c.id,{email:c.email});await provision(c,pw);return json({ok:true,login_url:clientLink(c)})}
   catch(e){await central.from('nv_clients').update({last_error:clean(e)}).eq('id',c.id).eq('lock_token',lock);return json({ok:false,state:'pending',error:'حُجزت المساحة لكن لم يكتمل تجهيزها. تواصل مع فريق Solvix.'})}
  }
  if(['trial_pool_list','trial_pool_add','trial_pool_remove'].includes(body.action)){
   if(!platformOwner)return json({error:'only the platform owner'},403);
   if(body.action==='trial_pool_list'){const slots=checked(await central.from('nv_trial_pool').select('id,project_url,max_assets,max_schools,max_staff,max_field,created_at,claimed_at').order('created_at'))||[];return json({ok:true,slots:slots.map(({id,project_url,max_assets,max_schools,max_staff,max_field,created_at,claimed_at})=>({id,project_url,max_assets,max_schools,max_staff,max_field,created_at,claimed_at})),metrics:checked(await central.rpc('nv_trial_pool_metrics'))})}
   if(body.action==='trial_pool_remove'){const id=String(body.id||'');const rows=checked(await central.from('nv_trial_pool').delete().eq('id',id).is('claimed_at',null).select('id'))||[];if(!rows.length)throw Error('لا يمكن حذف مساحة محجوزة');return json({ok:true})}
   const raw=body.slot||{},purl=projectUrl(raw.project_url),key=String(raw.publishable_key||''),secret=String(body.service_key||'');
   if(purl===new URL(url).origin||!isPublicKey(key)||!isServiceKey(secret))throw Error('بيانات المشروع المستقل غير صحيحة.');
   const origin=portalUrl(raw.portal_url),used=checked(await central.from('nv_clients').select('id').eq('project_url',purl))||[];
   if(used.length)throw Error('المشروع مرتبط بعميل بالفعل.');
   const sb=adminClient(purl,secret),branding=checked(await sb.rpc('nv_public_settings'));if(branding?.schema_version!==38)throw Error('حدّث قاعدة العميل إلى NV38 أولاً.');
   const publicDb=adminClient(purl,key);if(checked(await publicDb.rpc('nv_public_settings'))?.schema_version!==38)throw Error('مفتاح عام غير صالح للمشروع.');
   for(const table of ['nv_schools','nv_collections','nv_projects','nv_employees'])if((checked(await sb.from(table).select('id').limit(1))||[]).length)throw Error('المشروع ليس فارغاً: '+table);
   const staff=checked(await sb.from('nv_staff').select('user_id,role'))||[];
   if(staff.some(x=>x.role!=='sysadmin'))throw Error('توجد حسابات عميل في المشروع.');
   const users=checked(await sb.auth.admin.listUsers({page:1,perPage:1000}));if(users.users.length>=1000||users.users.some(u=>!staff.some(x=>x.user_id===u.id)))throw Error('يوجد حساب غير مرتبط بمدير النظام في المشروع.');
   const id=crypto.randomUUID(),integer=(v,max,min=1)=>{const n=Number(v);if(!Number.isInteger(n)||n<min||n>max)throw Error('حدود التجربة غير صحيحة');return n};
   const slot={id,project_url:purl,publishable_key:key,portal_url:origin,credential_cipher:await encryptCredential(secret,encryption,id),max_assets:integer(raw.max_assets,10000),max_schools:integer(raw.max_schools,50),max_staff:integer(raw.max_staff,10),max_field:integer(raw.max_field,10,0)};
   checked(await central.from('nv_trial_pool').insert(slot));await audit('TRIAL_SLOT_REGISTERED',id,{project_url:purl});return json({ok:true});
  }
  if(body.action==='reminders'){
   const cutoff=new Date(Date.now()-12*3600e3).toISOString();
   const rows=checked(await central.from('nv_clients').select('*').eq('status','active').or('last_reminder_check.is.null,last_reminder_check.lt.'+cutoff).order('last_reminder_check',{nullsFirst:true}).limit(20))||[];
   const results=[];
   for(let offset=0;offset<rows.length;offset+=4)await Promise.all(rows.slice(offset,offset+4).map(async c=>{
    try{
     checked(await central.from('nv_clients').update({last_reminder_check:new Date().toISOString()}).eq('id',c.id));
     const sb=await remote(c),due=checked(await sb.rpc('nv_sub_reminder_due'));if(!due){checked(await central.from('nv_clients').update({reminder_error:null}).eq('id',c.id));results.push({id:c.id,sent:false});return}
     const to=[...new Set([...(due.to||[]),c.email].filter(isMail))],cc=[...new Set([...(due.cc||[]),...c.cc].filter(isMail))].filter(x=>!to.includes(x));
     if(!checked(await sb.rpc('nv_sub_reminder_claim',{p_stage:due.stage,p_ends_at:due.ends_at}))){results.push({id:c.id,sent:false});return}
     const subject=due.stage===0?'انتهى الاشتراك':`تذكير: انتهاء الاشتراك خلال ${due.days} يوم`;
     await mail(to,cc,`Solvix — ${subject} — ${c.name}`,`<div dir="rtl" style="font-family:Tahoma;line-height:1.9"><h3>${esc(subject)}</h3><p>العميل: ${esc(c.name)}</p><p>ينتهي في: ${esc(new Date(due.ends_at).toLocaleDateString('ar-SA-u-ca-gregory-nu-latn',{timeZone:'Asia/Riyadh'}))}</p><p>فترة السماح: ${esc(due.grace_days)} أيام، ثم يتوقف التعديل وتبقى البيانات متاحة للعرض والتصدير.</p><p><a href="${esc(clientLink(c))}">فتح المنصة وطلب التجديد</a></p></div>`);
     checked(await sb.rpc('nv_sub_reminder_mark',{p_stage:due.stage,p_ends_at:due.ends_at,p_to:to.concat(cc)}));
     checked(await central.from('nv_clients').update({reminder_error:null}).eq('id',c.id));results.push({id:c.id,sent:true});
    }catch(e){await central.from('nv_clients').update({reminder_error:clean(e)}).eq('id',c.id);results.push({id:c.id,error:clean(e)})}
   }));
   for(let offset=0;offset<rows.length;offset+=4)await Promise.all(rows.slice(offset,offset+4).map(usage));
   return json({ok:true,checked:rows.length,results});
  }
  if(body.action==='usage'){
   let q=central.from('nv_clients').select('*').eq('status','active');if(body.client_id)q=q.eq('id',String(body.client_id));if(delegate)q=q.in('id',delegate);
   const rows=checked(await q.order('created_at',{ascending:false}).limit(200))||[],results=[];
   for(let offset=0;offset<rows.length;offset+=4)results.push(...await Promise.all(rows.slice(offset,offset+4).map(usage)));
   return json({ok:true,checked:rows.length,results});
  }
  if(body.action==='create'){
   const c=clientInput(body.client,true);if(c.plan==='trial'){if(!platformOwner)return json({error:'only the platform owner'},403);if(body.defer||body.request_id)throw Error('التجربة المجانية لا ترتبط بعقد أو بطلب مدفوع.');Object.assign(c,{starts_at:null,ends_at:null,grace_days:0});}if(c.project_url===new URL(url).origin)throw Error('لا يمكن استخدام مشروع الإدارة المركزية كقاعدة عميل.');
   const secret=String(body.service_key||'').trim();if(!isServiceKey(secret))throw Error('مفتاح service_role أو secret لمشروع العميل مطلوب.');
   clientId=crypto.randomUUID();c.id=clientId;c.credential_cipher=await encryptCredential(secret,encryption,c.id);if(body.defer)c.status='contract';
   // NV128: a paid and approved price request is checked first, then linked right after the row is made (owner code, tax data, contract, invoice)
   const reqId=body.request_id?String(body.request_id):null;if(reqId&&!/^[0-9a-f-]{36}$/i.test(reqId))throw Error('invalid request id');
   if(reqId){const rq=(checked(await central.from('nv_requests').select('id,status,approved_at,client_id,linked_at').eq('id',reqId))||[])[0];
    if(!rq)throw Error('الطلب غير موجود.');if(rq.status!=='paid')throw Error('الطلب غير مدفوع.');if(!rq.approved_at)throw Error('وافق على الطلب أولاً.');if(rq.linked_at)throw Error('الطلب مرتبط بعميل مسبقاً.')}
   checked(await central.from('nv_clients').insert(c));await audit('CREATED',c.id,{name:c.name,email:c.email,project_url:c.project_url,...(reqId?{request:reqId}:{})});
   if(reqId)checked(await central.rpc('nv_request_client_link_svc',{p_request:reqId,p_client:c.id}));
  }else if(body.action==='contract_activate'){
   // NV76: an accepted contract activates the subscription (called by solvix-contract with the cron secret, or by the system admin to retry)
   contract=checked(await central.rpc('nv_contract_get',{p_id:String(body.contract_id||'')}));if(!contract||contract.status!=='accepted')throw Error('contract not accepted');clientId=contract.client_id;
  }else clientId=String(body.client_id||'');
  if(!/^[0-9a-f-]{36}$/i.test(clientId))throw Error('invalid client id');
  lock=crypto.randomUUID();const c=checked(await central.rpc('nv_client_lock',{p_id:clientId,p_token:lock}));if(!c)throw Error('يوجد إجراء جارٍ لهذا العميل. حاول بعد اكتماله.');
  let result={};
  if(body.action==='create'&&body.defer){result={deferred:true};await audit('AWAITING_CONTRACT',c.id,{})}
  else if(body.action==='contract_activate'){
   try{
    const t=contract.terms||{},day=(d,end)=>d?new Date(d+(end?'T23:59:59+03:00':'T00:00:00+03:00')).toISOString():null;
    if(t.plan==='trial'&&c.provisioned_at)throw Error('استخدم تمديد التجربة من ملف العميل، ولا تعيد تفعيلها بعقد.');
    const changes={plan:t.plan,starts_at:day(t.starts_at,false),ends_at:day(t.ends_at,true),grace_days:t.grace_days??c.grace_days,max_schools:t.max_schools??null,max_field:t.max_field??null,max_staff:t.max_staff??null,max_assets:t.max_assets??null,max_projects:t.max_projects??null,modules:t.modules??null,max_client:t.portal_users??null,signoff:!!t.signoff,contract_id:contract.id};
    checked(await central.from('nv_clients').update({...changes,updated_at:new Date().toISOString()}).eq('id',c.id));const next={...c,...changes};
    if(!c.provisioned_at)result=await provision(next);
    else{const sb=await remote(next),w=await subWrite(sb,subscription(next));await usage(next);result={saved:true,...(w?{warning:w}:{})}}
    checked(await central.rpc('nv_contract_activated',{p_id:contract.id,p_error:null}));await audit('CONTRACT_ACTIVATED',c.id,{contract:contract.no});result.activated=true;
   }catch(e){await central.rpc('nv_contract_activated',{p_id:contract.id,p_error:clean(e)});throw e}
  }
  else if(body.action==='provision'&&c.status==='contract'&&!c.contract_id&&!body.force)throw Error('العميل بانتظار قبول العقد؛ يُجهَّز الحساب تلقائياً عند القبول.');
  else if(body.action==='create'||body.action==='provision')result=await provision(c);
  else if(body.action==='trial_upgrade'){
   if(!platformOwner)return json({error:'only the platform owner'},403);
   const rid=String(body.request_id||'');if(!/^[0-9a-f-]{36}$/i.test(rid))throw Error('invalid request');
   const d=checked(await central.rpc('nv_trial_upgrade_snapshot',{p_request:rid,p_client:c.id})),i=d.input||{},seats=Number(i.users),field=body.field_seats,assets=Number(i.assets);
   if(i.host&&i.host!=='cloud')throw Error('الاستضافة الخاصة تتطلب مراجعة يدوية.');
   if(!Number.isSafeInteger(seats)||seats<1||!Number.isSafeInteger(field)||field<0||field>=seats||!Number.isSafeInteger(assets)||assets<1)throw Error('توزيع المستخدمين أو حد الأصول غير صالح.');
   const starts_at=new Date(d.dates.starts_at+'T00:00:00+03:00').toISOString(),ends_at=new Date(d.dates.ends_at+'T23:59:59+03:00').toISOString();
   if(Date.parse(ends_at)<=Date.now()||Date.parse(ends_at)<=Date.parse(starts_at))throw Error('تواريخ الاشتراك المدفوع تحتاج مراجعة.');
   const mods=Array.isArray(i.modules)?Object.fromEntries(i.modules.map(k=>[String(k),true])):null;
   const changes={plan:'custom',starts_at,ends_at,grace_days:7,max_assets:assets,max_schools:d.max_schools??null,max_staff:seats-field,max_field:field,max_projects:1,modules:mods,stage:'work'};
   if(d.contract_id)changes.contract_id=d.contract_id;
   const sb=await remote(c),before=(checked(await sb.from('nv_subscription').select('plan,ends_at').eq('id',1))||[])[0];
   if(!before||before.plan!=='trial'||Date.parse(before.ends_at)!==Date.parse(c.ends_at))throw Error('اشتراك قاعدة العميل يختلف عن الإدارة؛ راجعه قبل الترقية.');
   const used=checked(await sb.rpc('nv_usage_snapshot'));
   if(Number(used?.assets||0)>assets||(changes.max_schools!=null&&Number(used?.schools||0)>changes.max_schools)||Number(used?.staff||0)>changes.max_staff||Number(used?.field||0)>field)throw Error('الاستخدام الحالي يتجاوز الباقة المشتراة؛ راجع التوزيع أو الباقة قبل الترقية.');
   // No new database, new login, password reset, invoice or charge is created here.
   const next={...c,...changes},warning=await subWrite(sb,subscription(next));
   const after=(checked(await sb.from('nv_subscription').select('plan,ends_at').eq('id',1))||[])[0];
   if(!after||after.plan!=='custom'||Date.parse(after.ends_at)!==Date.parse(ends_at))throw Error('تعذر التحقق من ترقية الاشتراك.');
   checked(await central.from('nv_clients').update({...changes,updated_at:new Date().toISOString(),last_reminder_check:null,last_error:null}).eq('id',c.id));
   checked(await central.from('nv_requests').update({provisioned_at:new Date().toISOString()}).eq('id',rid).eq('client_id',c.id));
   await audit('TRIAL_UPGRADED',c.id,{request_id:rid,invoice_id:d.invoice_id,ends_at});await usage(next);result={saved:true,ends_at,...(warning?{warning}:{})};
  }
  else if(body.action==='trial_extend'){
   if(!platformOwner)return json({error:'only the platform owner'},403);
   const changes=trialExtension(c,body.days);
   const next={...c,...changes},sb=await remote(c);
   const before=(checked(await sb.from('nv_subscription').select('plan,ends_at').eq('id',1))||[])[0];
   if(!before||before.plan!=='trial'||Date.parse(before.ends_at)!==Date.parse(c.ends_at))throw Error('اشتراك قاعدة العميل يختلف عن سجل الإدارة؛ راجعه قبل التمديد.');
   const subWarn=await subWrite(sb,subscription(next));
   const confirmed=(checked(await sb.from('nv_subscription').select('plan,ends_at,grace_days').eq('id',1))||[])[0];
   if(!confirmed||confirmed.plan!=='trial'||Date.parse(confirmed.ends_at)!==Date.parse(changes.ends_at)||confirmed.grace_days!==0)throw Error('لم يتم التحقق من تمديد قاعدة العميل.');
   checked(await central.from('nv_clients').update({...changes,updated_at:new Date().toISOString(),last_error:null,last_reminder_check:null,reminder_error:null}).eq('id',c.id));
   await audit('TRIAL_EXTENDED',c.id,{days:body.days,previous_ends_at:c.ends_at,ends_at:changes.ends_at});await usage(next);result={saved:true,ends_at:changes.ends_at,...(subWarn?{warning:subWarn}:{})};
  }
  else if(body.action==='save'){
   const changes=clientInput(body.client);
   if(changes.plan==='trial'&&c.plan!=='trial')throw Error('لا يمكن تحويل اشتراك قائم إلى تجربة مجانية من نموذج التعديل.');
   if(c.plan==='trial'){if(!c.provisioned_at)throw Error('أكمل تجهيز مساحة التجربة أولاً.');if(!platformOwner&&changes.plan!==c.plan)return json({error:'only the platform owner'},403);
    if(changes.plan==='trial')Object.assign(changes,{starts_at:c.starts_at,ends_at:c.ends_at,grace_days:c.grace_days});}
   if(changes.email!==c.email)throw Error('بريد حساب العميل ثابت؛ عدّل الحساب من إدارة المستخدمين أولاً.');
   const next={...c,...changes};let credential=null;
   if(body.service_key){if(!isServiceKey(String(body.service_key)))throw Error('المفتاح السري الجديد غير صحيح.');credential=await encryptCredential(String(body.service_key),encryption,c.id);next.credential_cipher=credential;}
   const sb=await remote(next);const subWarn=await subWrite(sb,subscription(next));if(changes.logos!==undefined)await logosWrite(sb,next);
   if(c.remote_user_id&&changes.contact_name!==c.contact_name){checked(await sb.auth.admin.updateUserById(c.remote_user_id,{user_metadata:{full_name:changes.contact_name}}));checked(await sb.from('nv_staff').update({name:changes.contact_name}).eq('user_id',c.remote_user_id));}
   checked(await central.from('nv_clients').update({...changes,...(credential?{credential_cipher:credential}:{}),updated_at:new Date().toISOString(),last_error:null,last_reminder_check:null,reminder_error:null}).eq('id',c.id));await audit('SUBSCRIPTION_UPDATED',c.id,changes);await usage(next);result={saved:true,...(subWarn?{warning:subWarn}:{})};
  }else if(body.action==='resend'){
   if(!c.remote_user_id)throw Error('أكمل تجهيز العميل أولاً.');const sb=await remote(c),pw=password();
   checked(await sb.auth.admin.updateUserById(c.remote_user_id,{password:pw}));result=await welcome(c,pw);
  }else if(body.action==='users'){
   const sb=await remote(c),users=[];for(let page=1;;page++){const data=checked(await sb.auth.admin.listUsers({page,perPage:1000}));users.push(...data.users.map(u=>({id:u.id,email:u.email,name:u.user_metadata?.full_name||'',created_at:u.created_at})));if(data.users.length<1000)break;}result={users};
  }else if(body.action==='team'){
   // NV110: the owner page — every sign-in account of the client project with its role / state (no business data) and the subscription row
   const sb=await remote(c),users=[];for(let page=1;;page++){const data=checked(await sb.auth.admin.listUsers({page,perPage:1000}));users.push(...data.users);if(data.users.length<1000)break;}
   let staff=[],emps=[],sub=null,app=null;
   try{staff=checked(await sb.from('nv_staff').select('*'))||[]}catch(e){}
   try{emps=checked(await sb.from('nv_employees').select('id,number,name,email,user_id'))||[]}catch(e){}
   try{sub=(checked(await sb.from('nv_subscription').select('*').eq('id',1))||[])[0]||null}catch(e){}
   try{app=(checked(await sb.from('nv_settings').select('data').eq('id',1))||[])[0]?.data?.app_name||null}catch(e){}
   const now=Date.now();
   result={link:clientLink(c),app_name:app,sub,users:users.map(u=>{const s=staff.find(x=>x.user_id===u.id),e=emps.find(x=>x.user_id===u.id);
    return {id:u.id,email:u.email||'',name:s?.name||e?.name||u.user_metadata?.full_name||'',role:s?s.role:e?'field':null,active:s?s.active!==false:!!e,number:e?.number||null,
     last_sign_in:u.last_sign_in_at||null,created_at:u.created_at||null,banned:!!(u.banned_until&&new Date(u.banned_until).getTime()>now),owner:u.id===c.remote_user_id}})};
  }else if(body.action==='user_pw'){
   // NV110: a new password for any account of the client project; shown once to the platform owner, never stored or logged
   const uid=String(body.user_id||'');if(!/^[0-9a-f-]{36}$/i.test(uid))throw Error('invalid user');
   const sb=await remote(c);let u=null;for(let page=1;!u;page++){const data=checked(await sb.auth.admin.listUsers({page,perPage:1000}));u=data.users.find(x=>x.id===uid)||null;if(data.users.length<1000)break;}
   if(!u)throw Error('الحساب غير موجود في مشروع العميل.');
   const given=String(body.password||'');if(given&&(given.length<8||given.length>72))throw Error('كلمة المرور من 8 إلى 72 حرفاً.');
   const pw=given||password();checked(await sb.auth.admin.updateUserById(uid,{password:pw,email_confirm:true}));
   await audit('REMOTE_USER_PASSWORD',c.id,{user_id:uid,email:u.email||null});
   result={password:pw,login_email:u.email||'',login_url:clientLink(c),name:u.user_metadata?.full_name||''};
  }else if(body.action==='user_set'){
   // NV110: stop / enable a management account of the client project, or change its job title (never a system Admin)
   const uid=String(body.user_id||'');if(!/^[0-9a-f-]{36}$/i.test(uid))throw Error('invalid user');
   const sb=await remote(c),s=(checked(await sb.from('nv_staff').select('*').eq('user_id',uid))||[])[0];
   if(!s)throw Error('هذا ليس حساب إدارة في مشروع العميل (مشرفو الميدان يُدارون من صفحة المستخدمين داخل المشروع).');
   if(s.role==='sysadmin')throw Error('حساب مدير النظام لا يُعدَّل من هنا.');
   const ROLES=['owner','manager','coordinator','reader','supervisor','auditor','leader','client','owner_rep','consultant_rep'],p={};
   if(body.role!=null){if(!ROLES.includes(body.role))throw Error('دور غير معروف.');p.role=body.role}
   if(body.active!=null)p.active=!!body.active;if(!Object.keys(p).length)throw Error('لا يوجد تغيير.');
   if(uid===c.remote_user_id&&(p.active===false||(p.role&&p.role!=='owner')))throw Error('حساب المالك الأساسي للعميل لا يُوقف ولا يتغيّر دوره من هنا.');
   checked(await sb.from('nv_staff').update(p).eq('user_id',uid));
   if(p.active!=null)checked(await sb.auth.admin.updateUserById(uid,{ban_duration:p.active?'none':'876000h'}));
   await audit('REMOTE_USER_SET',c.id,{user_id:uid,...p});result={saved:true};
  }else if(body.action==='delete_user'){
   const sb=await remote(c);result=checked(await sb.rpc('nv_delete_user',{p_user:body.user_id,p_emp:null}));
   if(body.user_id===c.remote_user_id)checked(await central.from('nv_clients').update({remote_user_id:null,mail_status:'owner_deleted'}).eq('id',c.id));
   await audit('REMOTE_USER_DELETED',c.id,{user_id:body.user_id});
  }else if(body.action==='onboard_check'){
   // NV78 onboarding wizard: what the new client database already has (counts and its setup level, no business data)
   const sb=await remote(c);let schema=null,level=null,warn=null;
   try{schema=checked(await sb.rpc('nv_public_settings'))?.schema_version??null}catch(e){warn=clean(e)}
   try{level=checked(await sb.rpc('nv_usage_snapshot'))?.schema??null}catch(e){level=null}
   let projects=[];try{projects=checked(await sb.from('nv_projects').select('id,code,name,status').order('created_at'))||[]}catch(e){projects=null}
   const staff=(checked(await sb.from('nv_staff').select('user_id,role'))||[]).filter(x=>x.role!=='sysadmin').length;
   const schools=(checked(await sb.from('nv_schools').select('id'))||[]).length;
   await usage(c);result={schema,level,projects,staff,schools,...(warn?{warning:warn}:{})};
  }else if(body.action==='project_create'){
   const p=body.project||{},code=String(p.code||'').trim(),name=String(p.name||'').trim();
   if(!code||code.length>40||!name||name.length>160)throw Error('رمز المشروع واسمه مطلوبان.');
   if(p.starts_on&&p.ends_on&&String(p.ends_on)<String(p.starts_on))throw Error('نهاية المشروع قبل بدايته.');
   const sb=await remote(c),list=checked(await sb.from('nv_projects').select('id,code,status'))||[];
   if(list.some(x=>String(x.code).trim().toLowerCase()===code.toLowerCase()))throw Error('رمز المشروع مستخدم في قاعدة العميل.');
   const sub=(checked(await sb.from('nv_subscription').select('max_projects').eq('id',1))||[])[0]||{};
   if(sub.max_projects!=null&&list.filter(x=>x.status!=='closed').length+1>sub.max_projects)throw Error(`وصل العميل إلى حد المشاريع المفتوحة في اشتراكه (${sub.max_projects}).`);
   const row={code,name,client:String(p.client||c.name).slice(0,160),status:'active',starts_on:p.starts_on||null,ends_on:p.ends_on||null,notes:'',updated_by:actorEmail||'provider'};
   const made=checked(await sb.from('nv_projects').insert(row).select('id,code,name,status'));const m0=Array.isArray(made)?made[0]:made;
   // NV98: the platform projects registry follows (a provider database before 073 has no registry: skipped)
   try{checked(await central.from('nv_client_projects').insert({client_id:c.id,code,name,status:'active',starts_on:row.starts_on,ends_on:row.ends_on,remote_id:m0?.id||null,sync_status:'ok',synced_at:new Date().toISOString(),created_by:actor,created_email:actorEmail}))}catch(e){}
   await audit('ONBOARD_PROJECT',c.id,{code,name});await usage(c);result={project:m0};
  }else if(body.action==='project_push'){
   // NV98: a project of the platform registry is created / updated in the owner's own database (registry = what the platform owner agreed)
   const r=(checked(await central.from('nv_client_projects').select('*').eq('id',String(body.project_id||'')))||[])[0];
   if(!r||r.client_id!==c.id)throw Error('المشروع غير موجود لهذا المالك.');
   if(!c.provisioned_at)throw Error('قاعدة المالك لم تُجهَّز بعد؛ يُرسل المشروع بعد التجهيز.');
   const fail=async e=>{try{checked(await central.from('nv_client_projects').update({sync_status:'error',sync_error:clean(e)}).eq('id',r.id))}catch(x){}throw e};
   try{
    const sb=await remote(c);let warn=null;
    const base={code:r.code,name:r.name,client:String(c.name||'').slice(0,160),status:r.status,starts_on:r.starts_on,ends_on:r.ends_on,notes:r.notes||'',updated_by:actorEmail||'provider',updated_at:new Date().toISOString()};
    const extra={agreement:r.agreement||{},owner_code:c.code||null};
    // NV143: the project's report logos and the client's handover sign-off (null = follow the contract)
    const brand=('logos' in r||'signoff' in r)?{logos:r.logos??null,signoff:r.signoff??null}:{};
    const write=async(row,id)=>{const q=id?sb.from('nv_projects').update(row).eq('id',id).select('id,kind'):sb.from('nv_projects').insert(row).select('id,kind');return checked(await q)};
    const tryWrite=async(row,id)=>{
     try{return await write({...row,...extra,...brand},id)}catch(e){if(!Object.keys(brand).length||!/logos|signoff/.test(String(e.message||e)))throw e;warn='قاعدة المالك قبل الترقية 100: لم تُرسل شعارات المشروع واعتماد التسليم.'}
     try{return await write({...row,...extra},id)}catch(e){if(!/agreement|owner_code/.test(String(e.message||e)))throw e;warn='قاعدة المالك قبل الترقية 073: لم يُرسل اتفاق المشروع.';return await write(row,id)}};
    let rid=r.remote_id;
    if(rid&&!(checked(await sb.from('nv_projects').select('id').eq('id',rid))||[]).length)rid=null;
    if(!rid){const same=(checked(await sb.from('nv_projects').select('id,code'))||[]).find(x=>String(x.code).trim().toLowerCase()===r.code.toLowerCase());if(same)rid=same.id}
    if(!rid){const list=checked(await sb.from('nv_projects').select('id,status'))||[];const sub=(checked(await sb.from('nv_subscription').select('max_projects').eq('id',1))||[])[0]||{};
     if(sub.max_projects!=null&&r.status!=='closed'&&list.filter(x=>x.status!=='closed').length+1>sub.max_projects)throw Error(`وصل المالك إلى حد المشاريع المفتوحة في اشتراكه (${sub.max_projects}).`)}
    const out=await tryWrite({...base,kind:r.kind},rid).catch(async e=>{if(rid&&/kind locked/.test(String(e.message||e))){warn='نوع المشروع مقفل في قاعدة المالك (فيه مبانٍ أو أصول) فلم يتغير.';return await tryWrite(base,rid)}throw e});
    const x=Array.isArray(out)?out[0]:out;rid=x?.id||rid;
    checked(await central.from('nv_client_projects').update({remote_id:rid,sync_status:'ok',sync_error:warn,synced_at:new Date().toISOString()}).eq('id',r.id));
    await audit('PROJECT_PUSH',c.id,{project:r.code,remote:rid});result={remote_id:rid,...(warn?{warning:warn}:{})};
   }catch(e){await fail(e)}
  }else if(body.action==='project_delete'){
   // NV148: a project is removed from the owner's database (only when it holds no building / asset there), then from the registry
   const r=(checked(await central.from('nv_client_projects').select('*').eq('id',String(body.project_id||'')))||[])[0];
   if(!r||r.client_id!==c.id)throw Error('المشروع غير موجود لهذا المالك.');
   const why=String(body.reason||'').trim();if(why.length<3)throw Error('اكتب سبب الحذف.');
   if(r.remote_id&&c.provisioned_at){
    const sb=await remote(c),rid=r.remote_id;
    const cnt=async(t,col)=>{try{const q=await sb.from(t).select('id',{count:'exact',head:true}).eq(col,rid);if(q.error)throw q.error;return q.count||0}catch(e){if(/does not exist|Could not find/.test(String(e.message||e)))return 0;throw e}};
    const nb=await cnt('nv_schools','project_id'),nl=await cnt('nv_project_buildings','project_id'),na=await cnt('nv_collections','project_id');
    if(nb||nl||na)throw Error(`في المشروع داخل قاعدة المالك ${nb+nl} مبنى و${na} أصل؛ انقل المباني إلى مشروع آخر أو احذفها أولاً.`);
    checked(await sb.from('nv_projects').delete().eq('id',rid));
   }
   checked(await central.rpc('nv_cproj_delete',{p_id:r.id,p_reason:why}));
   await audit('PROJECT_DELETE',c.id,{project:r.code,remote:r.remote_id||null,reason:why});result={deleted:r.code};
  }else if(body.action==='projects_sync'){
   // NV98: projects made inside the owner's database join the registry; linked ones take the owner's current state
   const sb=await remote(c),list=checked(await sb.from('nv_projects').select('*'))||[],reg=checked(await central.from('nv_client_projects').select('id,code,remote_id').eq('client_id',c.id))||[];
   let added=0,updated=0,skipped=0;const okKind=k=>['baseline','validation','reconciliation'].includes(k)?k:'baseline';
   for(const p of list){const hit=reg.find(x=>x.remote_id===p.id)||reg.find(x=>!x.remote_id&&String(x.code).toLowerCase()===String(p.code).trim().toLowerCase());
    const st={status:['active','paused','closed'].includes(p.status)?p.status:'active',starts_on:p.starts_on||null,ends_on:p.ends_on||null,remote_id:p.id,sync_status:'ok',sync_error:null,synced_at:new Date().toISOString()};
    if(hit){checked(await central.from('nv_client_projects').update({...st,kind:okKind(p.kind)}).eq('id',hit.id));updated++}
    else{const code=String(p.code||'').trim().replace(/[^A-Za-z0-9_.-]/g,'-').replace(/^[^A-Za-z0-9]+/,'').slice(0,40)||('P'+String(p.id).slice(-6));
     try{checked(await central.from('nv_client_projects').insert({client_id:c.id,code,name:String(p.name||code).slice(0,160),kind:okKind(p.kind),notes:String(p.notes||'').slice(0,4000),agreement:p.agreement&&typeof p.agreement==='object'&&!Array.isArray(p.agreement)?p.agreement:{},...st}));added++}catch(e){skipped++}}}
   await audit('PROJECTS_SYNC',c.id,{added,updated,skipped});result={added,updated,skipped,total:list.length};
  }else if(body.action==='schools_import'){
   const rows=Array.isArray(body.rows)?body.rows:[];if(!rows.length||rows.length>500)throw Error('أرسل من 1 إلى 500 مبنى في كل دفعة.');
   const sb=await remote(c),pid=body.project_id?String(body.project_id):null;
   if(pid&&!(checked(await sb.from('nv_projects').select('id').eq('id',pid))||[]).length)throw Error('المشروع غير موجود في قاعدة العميل.');
   const T=(v,n)=>String(v??'').trim().slice(0,n),N=(v,lo,hi)=>{const x=Number(String(v??'').trim());return String(v??'').trim()!==''&&Number.isFinite(x)&&x>=lo&&x<=hi?x:null};
   const clean2=[],errors=[],seen=new Set();
   rows.forEach((r,i)=>{const ident=T(r.ident||r.moe,60);if(!ident){errors.push({row:r.row??i+1,error:'رقم المبنى مطلوب'});return}
    const k=ident.toLowerCase();if(seen.has(k)){errors.push({row:r.row??i+1,error:'رقم مكرر في الملف'});return}seen.add(k);
    clean2.push({row:r.row??i+1,ident,name:T(r.name,200),moe:T(r.moe,60),site:T(r.site,120),district:T(r.district,120),city:T(r.city,120),description:T(r.description,500),lat:N(r.lat,-90,90),lng:N(r.lng,-180,180)})});
   const all=checked(await sb.from('nv_schools').select('id,ident'))||[],have=new Map(all.map(x=>[String(x.ident).toLowerCase(),x.id]));
   const fresh=clean2.filter(x=>!have.has(x.ident.toLowerCase())),old=clean2.filter(x=>have.has(x.ident.toLowerCase()));
   for(const x of fresh)if(!x.name)errors.push({row:x.row,error:'اسم المبنى مطلوب لمبنى جديد'});
   const add=fresh.filter(x=>x.name);
   const sub=(checked(await sb.from('nv_subscription').select('max_schools').eq('id',1))||[])[0]||{};
   if(sub.max_schools!=null&&all.length+add.length>sub.max_schools)throw Error(`الملف يتجاوز حد المباني في اشتراك العميل (${sub.max_schools}؛ الموجود ${all.length}، الجديد ${add.length}).`);
   const hex=()=>[...crypto.getRandomValues(new Uint8Array(6))].map(b=>b.toString(16).padStart(2,'0')).join('');
   if(add.length)checked(await sb.from('nv_schools').insert(add.map(({row,...x})=>({id:'w'+hex(),...x,status:'active',...(pid?{project_id:pid}:{})}))));
   let updated=0;
   for(const x of old){const {row,ident,...f}=x,ch=Object.fromEntries(Object.entries(f).filter(([,v])=>v!==''&&v!=null));if(pid)ch.project_id=pid;if(!Object.keys(ch).length)continue;
    checked(await sb.from('nv_schools').update(ch).eq('id',have.get(ident.toLowerCase())));updated++}
   await audit('ONBOARD_SCHOOLS',c.id,{added:add.length,updated,errors:errors.length});
   result={added:add.length,updated,errors};
  }else throw Error('unknown action');
  return json({ok:true,client_id:clientId,...result});
 }catch(e){
  if(central&&clientId&&lock){await central.from('nv_clients').update({last_error:clean(e)}).eq('id',clientId).eq('lock_token',lock)}
  return publicTrial?json({ok:false,error:'تعذر تجهيز التجربة حالياً. تواصل مع الفريق.'},400):json({ok:false,error:clean(e),client_id:clientId},400);
 }finally{
  if(central&&clientId&&lock)await central.from('nv_clients').update({busy_until:null,lock_token:null}).eq('id',clientId).eq('lock_token',lock);
 }
});
