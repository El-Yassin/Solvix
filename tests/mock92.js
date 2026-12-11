// NV92 mock: support tickets of the platform project (nv_support / nv_support_msgs, anon RPCs + the support team).
const crypto=require('crypto');
module.exports=function({mails,err}){
 const T=[],M=[];let seq=0;const now=()=>new Date().toISOString();
 const team=me=>!!me.sys;
 const pub=t=>{const o=Object.assign({},t);delete o.token;delete o.shot;return o};
 const fn=(s,me)=>{
  if(s.op==='fn'&&s.name==='solvix-mail'&&s.body&&/^support/.test(s.body.kind||'')){if(s.body.kind==='support_reply'&&!team(me))return err('not allowed');mails.push({fn:s.name,body:s.body,role:me.role||null});return {data:{ok:true,sent:true},error:null}}
  if(s.op!=='rpc'||!/^nv_support/.test(s.fn||''))return null;const a=s.args||{};
  switch(s.fn){
   case 'nv_support_new':{const p=a.p||{};if(p.website)return {data:{ok:true},error:null};
    if(String(p.name||'').trim().length<2)return err('name required');if(!p.email&&String(p.phone||'').replace(/\D/g,'').length<7)return err('contact required');
    if(String(p.subject||'').trim().length<3)return err('subject required');if(String(p.body||'').trim().length<10)return err('description required');
    if(p.shot&&!/^data:image\/(png|jpeg|webp);base64,/.test(p.shot))return err('invalid screenshot');
    const t={id:crypto.randomUUID(),code:'SUP-2026-'+String(++seq).padStart(4,'0'),token:crypto.randomBytes(32).toString('hex'),created_at:now(),updated_at:now(),category:p.category||'other',priority:p.priority||'normal',status:'open',
     subject:p.subject,body:p.body,shot:p.shot||null,name:p.name,email:String(p.email||'').toLowerCase(),phone:p.phone||'',role:p.role||'',project_host:p.project_host||'',project_name:p.project_name||'',diag:p.diag||{},source:p.source||'app',assignee:null,assignee_name:null};
    T.push(t);M.push({id:crypto.randomUUID(),ticket:t.id,at:now(),by_kind:'system',by_name:'',body:'تم استلام طلبك برقم '+t.code+'. سيتواصل معك فريق الدعم.'});return {data:{ok:true,id:t.id,code:t.code,token:t.token},error:null}}
   case 'nv_support_mine':{const L=T.filter(t=>(a.p_tokens||[]).includes(t.token)).map(t=>({code:t.code,token:t.token,status:t.status,subject:t.subject,category:t.category,priority:t.priority,created_at:t.created_at,updated_at:t.updated_at,
     unread:M.some(m=>m.ticket===t.id&&m.by_kind==='staff'&&m.at>(t.user_seen_at||'')),msgs:M.filter(m=>m.ticket===t.id&&m.by_kind!=='note').map(m=>({at:m.at,by:m.by_kind,name:m.by_kind==='staff'?'فريق الدعم':m.by_name,body:m.body,shot:!!m.shot}))}));return {data:L,error:null}}
   case 'nv_support_seen':{const t=T.find(x=>x.token===a.p_token);if(t)t.user_seen_at=now();return {data:null,error:null}}
   case 'nv_support_user_reply':{const t=T.find(x=>x.token===a.p_token);if(!t)return err('ticket not found');if(String(a.p_body||'').trim().length<2)return err('message required');
    M.push({id:crypto.randomUUID(),ticket:t.id,at:now(),by_kind:'user',by_name:t.name,body:a.p_body,shot:a.p_shot||null});if(['pending','resolved','closed'].includes(t.status))t.status='open';t.updated_at=now();t.user_seen_at=now();return {data:{ok:true},error:null}}
   case 'nv_support_list':{if(!team(me))return err('not allowed');return {data:T.filter(t=>!a.p_status||t.status===a.p_status).slice().sort((x,y)=>y.updated_at<x.updated_at?-1:1).map(t=>Object.assign(pub(t),{has_shot:!!t.shot,client_name:null,
     last_by:(M.filter(m=>m.ticket===t.id&&['user','staff'].includes(m.by_kind)).pop()||{}).by_kind||null,unread:M.some(m=>m.ticket===t.id&&m.by_kind==='user'&&m.at>(t.staff_seen_at||''))})),error:null}}
   case 'nv_support_get':{if(!team(me))return err('not allowed');const t=T.find(x=>x.id===a.p_id);if(!t)return err('ticket not found');t.staff_seen_at=now();
    return {data:Object.assign(pub(t),{shot:t.shot,msgs:M.filter(m=>m.ticket===t.id)}),error:null}}
   case 'nv_support_act':{if(!team(me))return err('not allowed');const t=T.find(x=>x.id===a.p_id);if(!t)return err('ticket not found');const p=a.p||{};let st=p.status||null;
    if(p.body){M.push({id:crypto.randomUUID(),ticket:t.id,at:now(),by_kind:p.kind,by_name:me.email||'',body:p.body});if(p.kind==='staff'){t.first_reply_at=t.first_reply_at||now();if(!st&&t.status==='open')st='pending'}}
    if('assignee' in p){t.assignee=p.assignee||null;t.assignee_name=p.assignee?'مالك المنصة':null}if(p.priority)t.priority=p.priority;
    if(st&&st!==t.status){t.status=st;t.resolved_at=['resolved','closed'].includes(st)?now():null;M.push({id:crypto.randomUUID(),ticket:t.id,at:now(),by_kind:'system',by_name:'',body:{pending:'بانتظار ردك',resolved:'تم الحل',closed:'أُغلق الطلب',open:'أُعيد فتح الطلب'}[st]})}
    t.updated_at=now();t.staff_seen_at=now();return {data:{ok:true},error:null}}
   case 'nv_support_shot':{if(!team(me))return err('not allowed');const t=T.find(x=>x.id===a.p_id);return {data:t?(a.p_msg?(M.find(m=>m.id===a.p_msg)||{}).shot||null:t.shot):null,error:null}}
   case 'nv_support_team':return {data:team(me)?[{id:'u-sys',name:'مالك المنصة'}]:[],error:null};
  }
  return err('unknown '+s.fn)};
 fn.T=T;fn.M=M;return fn};
