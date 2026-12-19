// NV98 mock: owner codes and the platform projects registry (nv_client_projects) + client-manager project_push / projects_sync.
const crypto=require('crypto');
module.exports=function({clients,err,mails}){
 const reg=[],remote={};
 const code=()=>{let n=0;for(const c of clients){if(!c.code){n=Math.max(0,...clients.map(x=>+(String(x.code||'').match(/^CL-(\d+)$/)||[0,0])[1]));c.code='CL-'+String(n+1).padStart(4,'0')}}};
 const row=r=>{const c=clients.find(x=>x.id===r.client_id)||{};return {...r,client_name:c.name,client_code:c.code,client_status:c.status,client_ready:!!c.provisioned_at}};
 const ok=d=>({data:d,error:null}),agrOk=a=>a&&typeof a==='object'&&!Array.isArray(a)&&Object.keys(a).every(k=>['ok','approver','levels','scope','kind_note','owner','other','agreed_at','agreed_by'].includes(k));
 const fn=(s,me)=>{
  if(s.op==='fn'&&s.name==='client-manager'&&(s.body||{}).action==='project_delete'){const b=s.body;if(!me.sys)return err('only the system administrator');mails.push({fn:s.name,body:b,role:me.role});
   const c=clients.find(x=>x.id===b.client_id),r=reg.find(x=>x.id===b.project_id&&x.client_id===b.client_id);if(!c||!r)return ok({ok:false,error:'المشروع غير موجود لهذا المالك.'});
   if(String(b.reason||'').trim().length<3)return ok({ok:false,error:'اكتب سبب الحذف.'});const R=remote[c.id]||[],p=R.find(x=>x.id===r.remote_id);
   if(p&&p.buildings)return ok({ok:false,error:`في المشروع داخل قاعدة المالك ${p.buildings} مبنى و0 أصل؛ انقل المباني إلى مشروع آخر أو احذفها أولاً.`});
   if(p)R.splice(R.indexOf(p),1);reg.splice(reg.indexOf(r),1);return ok({ok:true,deleted:r.code})}
  if(s.op==='fn'&&s.name==='client-manager'&&['project_push','projects_sync'].includes((s.body||{}).action)){const b=s.body;if(!me.sys)return err('only the system administrator');mails.push({fn:s.name,body:b,role:me.role});
   const c=clients.find(x=>x.id===b.client_id);if(!c)return ok({ok:false,error:'invalid client id'});const R=remote[c.id]||(remote[c.id]=[]);
   if(b.action==='project_push'){const r=reg.find(x=>x.id===b.project_id&&x.client_id===c.id);if(!r)return ok({ok:false,error:'المشروع غير موجود لهذا المالك.'});
    if(!c.provisioned_at)return ok({ok:false,error:'قاعدة المالك لم تُجهَّز بعد؛ يُرسل المشروع بعد التجهيز.'});
    let p=R.find(x=>x.id===r.remote_id)||R.find(x=>x.code.toLowerCase()===r.code.toLowerCase());if(!p){p={id:'rp-'+crypto.randomUUID().slice(0,8)};R.push(p)}
    Object.assign(p,{code:r.code,name:r.name,kind:r.kind,status:r.status,starts_on:r.starts_on,ends_on:r.ends_on,agreement:r.agreement,owner_code:c.code,logos:r.logos??null,signoff:r.signoff??null});Object.assign(r,{remote_id:p.id,sync_status:'ok',sync_error:null});return ok({ok:true,remote_id:p.id})}
   let added=0,updated=0;for(const p of R){const h=reg.find(x=>x.client_id===c.id&&(x.remote_id===p.id||(!x.remote_id&&x.code.toLowerCase()===p.code.toLowerCase())));
    if(h){Object.assign(h,{status:p.status,kind:p.kind,remote_id:p.id,sync_status:'ok'});updated++}else{reg.push({id:crypto.randomUUID(),client_id:c.id,code:p.code,name:p.name,kind:p.kind||'baseline',status:p.status||'active',starts_on:null,ends_on:null,notes:'',agreement:{},remote_id:p.id,sync_status:'ok',created_at:new Date().toISOString()});added++}}
   return ok({ok:true,added,updated,total:R.length})}
  if(s.op!=='rpc')return null;const a=s.args||{};
  switch(s.fn){
   case 'nv_clients_list':code();return null;
   case 'nv_client_set_code':{if(!me.sys)return err('only the platform owner');const v=String(a.p_code||'').trim();if(!/^[A-Za-z0-9][A-Za-z0-9_-]{1,19}$/.test(v))return err('invalid owner code');
    if(clients.some(c=>c.id!==a.p_client&&String(c.code||'').toLowerCase()===v.toLowerCase()))return err('owner code in use');const c=clients.find(x=>x.id===a.p_client);if(!c)return err('invalid client');c.code=v;return ok(v)}
   case 'nv_cproj_list':code();if(!me.sys)return err('only the platform owner');return ok(reg.slice().sort((x,y)=>x.created_at<y.created_at?1:-1).map(row));
   case 'nv_cproj_save':{if(!me.sys)return err('only the platform owner');code();const p=a.p||{},cur=p.id?reg.find(x=>x.id===p.id):null;if(p.id&&!cur)return err('project not found');
    const cid=cur?cur.client_id:p.client_id;if(!cid||!clients.some(c=>c.id===cid))return err('owner required');const nx147=()=>{const oc=(clients.find(c=>c.id===cid)||{}).code||'CL';const n=reg.filter(x=>x.client_id===cid&&/-P\d{1,4}$/.test(x.code)).reduce((m,x)=>Math.max(m,+x.code.match(/-P(\d+)$/)[1]),0)+1;return oc+'-P'+String(n).padStart(2,'0')};const cd=cur?cur.code:nx147(),nm=String(p.name||'').trim(),kind=p.kind||'baseline',st=p.status||'active';
    if(!/^[A-Za-z0-9][A-Za-z0-9_.-]{0,39}$/.test(cd))return err('invalid project code');if(!nm)return err('project name required');if(!['baseline','validation','reconciliation'].includes(kind))return err('invalid project kind');
    if(p.starts_on&&p.ends_on&&p.ends_on<p.starts_on)return err('end before start');if(reg.some(x=>x.client_id===cid&&x.code.toLowerCase()===cd.toLowerCase()&&x.id!==p.id))return err('project code in use for this owner');
    if(cur){if(cur.kind!==kind&&(cur.agreement||{}).agreed_at)return err('agreement approved: kind locked');Object.assign(cur,{name:nm,kind,status:st,starts_on:p.starts_on||null,ends_on:p.ends_on||null,notes:p.notes??cur.notes,sync_status:'pending'});return ok(row(cur))}
    const r={id:crypto.randomUUID(),client_id:cid,code:cd,name:nm,kind,status:st,starts_on:p.starts_on||null,ends_on:p.ends_on||null,notes:p.notes||'',agreement:{},remote_id:null,sync_status:'pending',sync_error:null,created_at:new Date().toISOString()};reg.push(r);return ok(row(r))}
   case 'nv_cproj_delete':{if(!me.sys)return err('only the platform owner');const r=reg.find(x=>x.id===a.p_id);if(!r)return err('project not found');if(String(a.p_reason||'').trim().length<3)return err('reason required');if(r.remote_id)return err('project exists in the owner database');reg.splice(reg.indexOf(r),1);return ok({ok:true,code:r.code})}
   case 'nv_client_ties':{if(!me.sys)return err('only the platform owner');code();const c=clients.find(x=>x.id===a.p_id);if(!c)return err('client not found');return ok({name:c.name,code:c.code,provisioned:!!c.provisioned_at,project_url:c.project_url,projects:reg.filter(x=>x.client_id===c.id).length,contracts:0,contracts_open:0,invoices:0,plan:0,files:0,requests:0})}
   case 'nv_client_delete':{if(!me.sys)return err('only the platform owner');code();const c=clients.find(x=>x.id===a.p_id);if(!c)return err('client not found');if(String(a.p_reason||'').trim().length<3)return err('reason required');
    if(![String(c.code||'').toLowerCase(),String(c.name).trim().toLowerCase()].includes(String(a.p_confirm||'').trim().toLowerCase())||!String(a.p_confirm||'').trim())return err('confirmation does not match');if(reg.some(x=>x.client_id===c.id))return err('owner has projects');
    clients.splice(clients.indexOf(c),1);return ok({ok:true,code:c.code,name:c.name,provisioned:!!c.provisioned_at})}
   case 'nv_cproj_code_preview':{if(!me.sys)return err('only the platform owner');const oc=(clients.find(c=>c.id===a.p_client)||{}).code||'CL';const n=reg.filter(x=>x.client_id===a.p_client&&/-P\d{1,4}$/.test(x.code)).reduce((m,x)=>Math.max(m,+x.code.match(/-P(\d+)$/)[1]),0)+1;return ok(oc+'-P'+String(n).padStart(2,'0'))}
   case 'nv_cproj_brand':{if(!me.sys)return err('only the platform owner');const r=reg.find(x=>x.id===a.p_id);if(!r)return err('project not found');if(!['on','off','default'].includes(a.p_signoff||'default'))return err('invalid sign-off');
    const L=a.p_logos;Object.assign(r,{logos:L&&(L.client||L.consultant||L.owner)?L:null,signoff:a.p_signoff==='on'?true:a.p_signoff==='off'?false:null,sync_status:'pending'});return ok(row(r))}
   case 'nv_cproj_agreement':{if(!me.sys)return err('only the platform owner');const r=reg.find(x=>x.id===a.p_id);if(!r)return err('project not found');let g={...(a.p_agreement||{})};delete g.agreed_at;delete g.agreed_by;
    if(!agrOk(g))return err('invalid agreement');const n=Object.values(g.ok||{}).filter(v=>v===true).length;
    if(a.p_agree){if(n<6)return err('agreement incomplete: '+n);if(String(a.p_name||'').trim().length<2)return err('approver name required');g={...g,agreed_at:new Date().toISOString(),agreed_by:String(a.p_name).trim()}}
    else{const old={...(r.agreement||{})};const at=old.agreed_at,by=old.agreed_by;delete old.agreed_at;delete old.agreed_by;if(at&&JSON.stringify(old)===JSON.stringify(g))g={...g,agreed_at:at,agreed_by:by}}
    r.agreement=g;r.sync_status='pending';return ok(row(r))}
  }
  return null};
 fn.reg=reg;fn.remote=remote;return fn};
