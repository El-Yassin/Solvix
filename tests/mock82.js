// NV82 mock: the client profile archive (nv_client_files) of the provider project.
const crypto=require('crypto');
module.exports=function({clients,err,files}){
 const docs=[],audit=[];
 const fn=(s,me)=>{if(s.op!=='rpc')return null;const a=s.args||{};
  const own=()=>me.sys;
  switch(s.fn){
   case 'nv_client_files_list':if(!own())return err('not allowed');return {data:docs.filter(f=>f.client_id===a.p_client).slice().sort((x,y)=>(!!x.deleted_at-!!y.deleted_at)||(y.created_at<x.created_at?-1:1)),error:null};
   case 'nv_client_file_add':{if(!own())return err('not allowed');if(!clients.some(c=>c.id===a.p_client))return err('invalid client');const p=a.p||{};
    if(!new RegExp('^'+a.p_client+'/[A-Za-z0-9._-]{1,250}$').test(p.path||''))return err('invalid path');if(!(p.path in files))return err('file not uploaded');
    const r={id:crypto.randomUUID(),client_id:a.p_client,kind:p.kind||'other',title:(p.title||p.name||'ملف').slice(0,200),note:p.note||'',path:p.path,name:p.name,mime:p.mime||'',size:+p.size||0,created_at:new Date().toISOString(),created_email:me.email||'',deleted_at:null,delete_reason:null};
    docs.push(r);audit.push({at:r.created_at,op:'FILE_ADDED',client:a.p_client,d:{title:r.title}});return {data:r,error:null}}
   case 'nv_client_file_archive':{if(!own())return err('not allowed');if(String(a.p_reason||'').trim().length<3)return err('reason required');const r=docs.find(f=>f.id===a.p_id&&!f.deleted_at);if(!r)return err('file not found');
    r.deleted_at=new Date().toISOString();r.delete_reason=a.p_reason.trim();audit.push({at:r.deleted_at,op:'FILE_ARCHIVED',client:r.client_id,d:{title:r.title,reason:r.delete_reason}});return {data:null,error:null}}
   case 'nv_client_file_restore':{if(!own())return err('not allowed');const r=docs.find(f=>f.id===a.p_id);if(!r)return err('file not found');r.deleted_at=null;r.delete_reason=null;audit.push({at:new Date().toISOString(),op:'FILE_RESTORED',client:r.client_id,d:{title:r.title}});return {data:null,error:null}}
   case 'nv_client_history':if(!own())return err('not allowed');return {data:audit.filter(x=>x.client===a.p_client).slice().reverse().map(x=>({at:x.at,op:x.op,by:'sys@x.com',d:x.d})),error:null};
  }return null};
 fn.docs=docs;return fn;
};
