// NV78 mock: invoices, payments, payment plans (provider project), the solvix-pay function and the onboarding actions of client-manager.
const crypto=require('crypto');
module.exports=function({clients,mails,err,ct}){
 const bill={cfg:{id:1,seller_ar:'',seller_en:'',vat_no:'',cr_no:'',address:'',city:'',bank:'',iban:'',due_days:7,vat_pct:15,footer:'',gateway:false},invoices:[],payments:[],plans:[],seq:{},gwPaid:{},links:[]};
 const r2=x=>Math.round(x*100)/100,tod=()=>new Date(Date.now()+3*3600e3).toISOString().slice(0,10),vatOk=v=>/^3\d{13}3$/.test(v||'');
 const tlv=(t,v)=>{const b=Buffer.from(String(v),'utf8');return Buffer.concat([Buffer.from([t,b.length]),b])};
 const refresh=v=>{v.paid=r2(bill.payments.filter(p=>p.invoice_id===v.id&&p.status==='posted').reduce((a,p)=>a+p.amount,0));if(v.status!=='credited')v.status=v.paid>=v.total?'paid':v.paid>0?'partial':'issued'};
 const make=(c,o)=>{if(!bill.cfg.seller_ar||!vatOk(bill.cfg.vat_no))throw 'seller VAT number required';
  if(!Array.isArray(o.lines)||!o.lines.length)throw 'invoice lines required';
  const L=o.lines.map(l=>{if(!String(l.t||'').trim())throw 'line description required';const q=l.q===''||l.q==null?1:+l.q,p=r2(+l.p||0);if(!(q>0)||p<0)throw 'invalid line amount';return {t:String(l.t).trim(),q,p,a:r2(q*p)}});
  const sub=r2(L.reduce((a,x)=>a+x.a,0));if(sub<=0)throw 'invoice total must be positive';const vp=o.vat_pct===''||o.vat_pct==null?bill.cfg.vat_pct:+o.vat_pct,vat=r2(sub*vp/100),total=r2(sub+vat);
  const k=(o.kind==='credit'?'CRN-':'INV-')+new Date().getFullYear();bill.seq[k]=(bill.seq[k]||0)+1;const at=new Date().toISOString();
  const v={id:'inv-'+(bill.invoices.length+1),no:k+'-'+String(bill.seq[k]).padStart(5,'0'),kind:o.kind||'invoice',ref_id:o.ref||null,client_id:c.id,contract_id:o.contract||null,plan_id:o.plan||null,token:crypto.randomBytes(32).toString('hex'),
   issue_at:at,supply_from:o.from||null,supply_to:o.to||null,due_date:o.due||new Date(Date.now()+3*3600e3+bill.cfg.due_days*864e5).toISOString().slice(0,10),
   seller:{name:bill.cfg.seller_ar,name_en:bill.cfg.seller_en,vat_no:bill.cfg.vat_no,cr_no:bill.cfg.cr_no,address:bill.cfg.address,city:bill.cfg.city,bank:bill.cfg.bank,iban:bill.cfg.iban,footer:bill.cfg.footer},
   buyer:{name:c.name,contact:c.contact_name,email:c.email,vat_no:c.vat_no||'',cr_no:c.cr_no||'',address:c.address||'',city:c.city||''},simplified:!vatOk(c.vat_no),lines:L,subtotal:sub,vat_pct:vp,vat,total,paid:0,status:'issued',note:o.note||'',reason:null,
   qr:Buffer.concat([tlv(1,bill.cfg.seller_ar),tlv(2,bill.cfg.vat_no),tlv(3,at.slice(0,19)+'Z'),tlv(4,total.toFixed(2)),tlv(5,vat.toFixed(2))]).toString('base64'),hash:crypto.randomBytes(32).toString('hex'),created_at:at};
  bill.invoices.unshift(v);return v};
 const view=v=>{const {id,client_id,contract_id,plan_id,token,ref_id,...x}=v;return {...x,remaining:v.kind==='invoice'&&v.status!=='credited'?r2(v.total-v.paid):0,ref_no:(bill.invoices.find(i=>i.id===v.ref_id)||{}).no||null,
   credit_no:(bill.invoices.find(i=>i.ref_id===v.id)||{}).no||null,gateway:bill.cfg.gateway,payments:bill.payments.filter(p=>p.invoice_id===v.id&&p.status==='posted').map(p=>({amount:p.amount,method:p.method,paid_on:p.paid_on}))}};
 const ok=d=>({data:d,error:null});
 const fn=function(s,me){
  try{
   if(s.op==='fn'&&s.name==='solvix-pay'){const b=s.body||{};mails.push({fn:s.name,body:{action:b.action,invoice_id:b.invoice_id},role:me.role});
    if(b.action==='send'){if(!me.sys)return ok({ok:false,error:'only the platform owner'});const v=bill.invoices.find(i=>i.id===b.invoice_id);if(!v)return ok({ok:false,error:'invalid link'});const c=clients.find(x=>x.id===v.client_id)||{};v.sent_at=new Date().toISOString();mails.push({fn:'invoice-mail',to:c.email,no:v.no,link:b.base+'#invoice/'+v.token});return ok({ok:true,to:c.email,cc:[]})}
    const v=bill.invoices.find(i=>i.token===b.token);if(!v)return ok({ok:false,error:'invalid link'});
    if(b.action==='link'){if(!bill.cfg.gateway)return ok({ok:false,error:'gateway off'});if(!(v.total-v.paid>0))return ok({ok:false,error:'invoice paid'});bill.links.push(v.no);return ok({ok:true,url:'about:blank#pay-'+v.no})}
    if(b.action==='verify'){const g=bill.gwPaid[v.token];let added=0;if(g&&!bill.payments.some(p=>p.gateway_id===g.id)){bill.payments.push({id:'pay-'+(bill.payments.length+1),invoice_id:v.id,amount:g.amount,method:g.method,ref:g.id,paid_on:tod(),gateway_id:g.id,status:'posted',created_at:new Date().toISOString()});refresh(v);added=1}return ok({ok:true,added})}
    return ok({ok:false,error:'unknown action'})}
   if(s.op==='fn'&&s.name==='client-manager'&&['onboard_check','project_create','schools_import'].includes((s.body||{}).action)){const b=s.body;if(!me.sys)return err('only the system administrator');mails.push({fn:s.name,body:b,role:me.role});
    const c=clients.find(x=>x.id===b.client_id);if(!c)return ok({ok:false,error:'invalid client id'});const R=c.__remote||(c.__remote={level:'060',projects:[],schools:[]});
    if(b.action==='onboard_check')return ok({ok:true,schema:38,level:R.level,projects:R.projects,staff:1,schools:R.schools.length});
    if(b.action==='project_create'){const p=b.project||{};if(!String(p.code||'').trim()||!String(p.name||'').trim())return ok({ok:false,error:'رمز المشروع واسمه مطلوبان.'});const x={id:'proj-'+(R.projects.length+1),code:p.code.trim(),name:p.name.trim(),status:'active'};R.projects.push(x);return ok({ok:true,project:x})}
    const errors=[];let added=0;for(const r of b.rows||[]){if(!r.ident){errors.push({row:r.row,error:'رقم المبنى مطلوب'});continue}if(!r.name){errors.push({row:r.row,error:'اسم المبنى مطلوب لمبنى جديد'});continue}R.schools.push({...r,project_id:b.project_id||null});added++}
    return ok({ok:true,added,updated:0,errors})}
   if(s.op!=='rpc')return null;const a=s.args||{},P=()=>{if(!me.sys)throw 'only the platform owner'};
   switch(s.fn){
    case 'nv_billing_list':P();return ok({cfg:bill.cfg,invoices:bill.invoices.map(({hash,...x})=>x),payments:bill.payments.map(p=>{const v=bill.invoices.find(i=>i.id===p.invoice_id)||{};return {...p,no:v.no,client_id:v.client_id}}),plans:bill.plans,
      clients:clients.map(c=>({id:c.id,name:c.name,email:c.email,contact_name:c.contact_name,cc:c.cc||[],status:c.status,plan:c.plan,starts_at:c.starts_at,ends_at:c.ends_at,vat_no:c.vat_no||'',cr_no:c.cr_no||'',address:c.address||'',city:c.city||''})),contracts:((ct&&ct.contracts)||[]).filter(x=>x.status==='accepted')});
    case 'nv_billing_get':P();return ok(bill.cfg);
    case 'nv_billing_set':{P();const p=a.p||{},v=String(p.vat_no||'').replace(/\s/g,''),ib=String(p.iban||'').replace(/\s/g,'').toUpperCase();if(v&&!vatOk(v))throw 'invalid VAT number';if(ib&&!/^SA\d{22}$/.test(ib))throw 'invalid IBAN';
      Object.assign(bill.cfg,{seller_ar:String(p.seller_ar||'').trim(),seller_en:String(p.seller_en||'').trim(),vat_no:v,cr_no:String(p.cr_no||'').trim(),address:String(p.address||''),city:String(p.city||''),bank:String(p.bank||''),iban:ib,footer:String(p.footer||''),due_days:+p.due_days||bill.cfg.due_days,vat_pct:p.vat_pct===''||p.vat_pct==null?bill.cfg.vat_pct:+p.vat_pct,gateway:!!p.gateway});return ok(bill.cfg)}
    case 'nv_client_tax_set':{P();const c=clients.find(x=>x.id===a.p_client);if(!c)throw 'client not found';const v=String(a.p.vat_no||'').replace(/\s/g,'');if(v&&!vatOk(v))throw 'invalid VAT number';Object.assign(c,{vat_no:v,cr_no:a.p.cr_no||'',address:a.p.address||'',city:a.p.city||''});return ok({id:c.id,vat_no:v})}
    case 'nv_inv_issue':{P();const p=a.p||{},c=clients.find(x=>x.id===p.client_id);if(!c)throw 'client not found';return ok(make(c,{lines:p.lines,from:p.supply_from||null,to:p.supply_to||null,due:p.due_date||null,vat_pct:p.vat_pct,note:p.note,contract:p.contract_id}))}
    case 'nv_inv_credit':{P();if(String(a.p_reason||'').trim().length<3)throw 'reason required';const o=bill.invoices.find(i=>i.id===a.p_id);if(!o)throw 'invoice not found';if(o.kind!=='invoice'||o.status==='credited')throw 'invoice already credited';
      if(bill.payments.some(p=>p.invoice_id===o.id&&p.status==='posted'))throw 'void payments first';const c=clients.find(x=>x.id===o.client_id);const r=make(c,{lines:o.lines,vat_pct:o.vat_pct,kind:'credit',ref:o.id,note:'إشعار دائن للفاتورة '+o.no+' — '+a.p_reason.trim(),due:tod()});
      o.status='credited';o.reason=a.p_reason.trim();for(const pl of bill.plans)if(pl.invoice_id===o.id){pl.status='planned';pl.invoice_id=null}return ok(r)}
    case 'nv_pay_add':{P();const p=a.p||{},o=bill.invoices.find(i=>i.id===p.invoice_id);if(!o)throw 'invoice not found';if(o.kind!=='invoice'||o.status==='credited')throw 'invoice credited';const amt=r2(+p.amount||0);if(amt<=0)throw 'invalid amount';if(amt>r2(o.total-o.paid))throw 'more than remaining';
      const x={id:'pay-'+(bill.payments.length+1),invoice_id:o.id,amount:amt,method:p.method,ref:p.ref||'',paid_on:p.paid_on||tod(),status:'posted',gateway_id:null,created_at:new Date().toISOString()};bill.payments.unshift(x);refresh(o);return ok(x)}
    case 'nv_pay_void':{P();if(String(a.p_reason||'').trim().length<3)throw 'reason required';const x=bill.payments.find(p=>p.id===a.p_id&&p.status==='posted');if(!x)throw 'payment not found';x.status='void';x.void_reason=a.p_reason;refresh(bill.invoices.find(i=>i.id===x.invoice_id));return ok(x)}
    case 'nv_plan_set':{P();const keep=bill.plans.filter(p=>p.client_id===a.p_client&&p.status==='invoiced');bill.plans=bill.plans.filter(p=>p.client_id!==a.p_client).concat(keep);let base=Math.max(0,...keep.map(p=>p.seq));
      for(const x of a.p_rows||[]){if(!x.due_date||!String(x.label||'').trim())throw 'due date and label required';bill.plans.push({id:'pl-'+Math.random().toString(16).slice(2),client_id:a.p_client,contract_id:a.p_contract||null,seq:++base,due_date:x.due_date,label:x.label,amount:r2(+x.amount),status:'planned',invoice_id:null})}
      return ok(bill.plans.filter(p=>p.client_id===a.p_client))}
    case 'nv_plan_act':{P();const pl=bill.plans.find(p=>p.id===a.p_id);if(!pl)throw 'plan row not found';
      if(a.p_act==='skip'){if(pl.status!=='planned')throw 'plan row not open';pl.status='skipped';return ok(pl)}if(a.p_act==='restore'){pl.status='planned';return ok(pl)}
      if(pl.status!=='planned')throw 'plan row not open';const r=make(clients.find(x=>x.id===pl.client_id),{lines:[{t:pl.label,q:1,p:pl.amount}],plan:pl.id,contract:pl.contract_id,due:pl.due_date>tod()?pl.due_date:tod()});pl.status='invoiced';pl.invoice_id=r.id;return ok(r)}
    case 'nv_onboard_mark':{P();const c=clients.find(x=>x.id===a.p_client);if(!c)throw 'client not found';c.onboard=c.onboard||{};if(a.p_on)c.onboard[a.p_step]=new Date().toISOString();else delete c.onboard[a.p_step];return ok(c.onboard)}
    case 'nv_inv_view':{if(!/^[0-9a-f]{64}$/.test(a.p_token||''))throw 'invalid link';const v=bill.invoices.find(i=>i.token===a.p_token);if(!v)throw 'invalid link';v.viewed_at=v.viewed_at||new Date().toISOString();return ok(view(v))}
   }
   return null;
  }catch(e){if(typeof e==='string')return err(e);throw e}
 };
 fn.bill=bill;return fn;
};
