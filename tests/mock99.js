// NV99 mock: the survey plan (nv_survey_*) — mirrors migration 074 closely enough for the page and the field app.
module.exports=function({db,err}){
 const plan=[],ev=[];const cfg={mode:'warn'};let n=0;
 const ok=d=>({data:d,error:null});
 const row=p=>({...p,assess:p.assess.map(a=>({emp:a.emp,cats:a.cats.slice()}))});
 const accOk=id=>!id||db.nv_staff.some(s=>s.user_id===id)||db.nv_employees.some(e=>e.user_id===id)||id==='u-sys';
 return (s,me)=>{if(s.op!=='rpc'||!/^nv_survey_/.test(s.fn))return null;const a=s.args||{},pr=a.p_project||null,admin=me.role==='admin';
  switch(s.fn){
   case 'nv_survey_people':if(!admin)return err('not allowed');return ok({staff:db.nv_staff.filter(x=>x.active!==false).map(x=>({id:x.user_id,name:x.name||x.email,email:x.email,role:x.role})).concat([{id:'u-sys',name:'System',email:'sys@x.com',role:'sysadmin'}]),emps:db.nv_employees.map(e=>({id:e.id,number:e.number,name:e.name,email:e.email||null,user_id:e.user_id||null}))});
   case 'nv_survey_list':if(!admin)return err('not allowed');return ok({mode:cfg.mode,can:true,can_cfg:true,rows:plan.filter(p=>p.project_id===pr).map(row)});
   case 'nv_survey_save':{if(!admin)return err('not allowed');const seen=[];let i=0;const tmp=[];
    for(const r of a.p_rows){i++;if(!db.nv_schools.some(x=>x.id===r.school_id))return err(`row ${i}: building not found`);if(seen.includes(r.school_id))return err(`row ${i}: building repeated`);seen.push(r.school_id);
     if(![r.leader_id,r.supervisor_id,r.approver_id].every(accOk))return err(`row ${i}: unknown account`);const used=[];
     for(const x of r.assess||[]){if(!db.nv_employees.some(e=>e.id===x.emp))return err(`row ${i}: unknown assessor`);for(const c of x.cats||[]){if(used.includes(c))return err(`row ${i}: category given twice: ${c}`);used.push(c)}}
     if(r.start_on&&r.end_on&&r.end_on<r.start_on)return err('new row violates check constraint');tmp.push(r)}
    for(const r of tmp){let p=plan.find(x=>x.project_id===pr&&x.school_id===r.school_id);if(!p){p={id:'sp'+(++n),project_id:pr,school_id:r.school_id,revision:0};plan.push(p)}
     Object.assign(p,{wave:r.wave||'',start_on:r.start_on||null,end_on:r.end_on||null,leader_id:r.leader_id||null,supervisor_id:r.supervisor_id||null,approver_id:r.approver_id||null,note:r.note||'',assess:(r.assess||[]).map(x=>({emp:x.emp,cats:(x.cats||[]).slice()})),revision:p.revision+1})}
    if(a.p_replace)for(let k=plan.length-1;k>=0;k--)if(plan[k].project_id===pr&&!seen.includes(plan[k].school_id))plan.splice(k,1);
    ev.push({at:new Date().toISOString(),action:a.p_replace?'replace':'save',detail:{rows:tmp.length},actor:'System'});return ok({saved:tmp.length})}
   case 'nv_survey_delete':{let d=0;for(let k=plan.length-1;k>=0;k--)if(plan[k].project_id===pr&&a.p_schools.includes(plan[k].school_id)){plan.splice(k,1);d++}ev.push({at:new Date().toISOString(),action:'delete',detail:{n:d},actor:'System'});return ok({deleted:d})}
   case 'nv_survey_reassign':{if(a.p_from===a.p_to)return err('invalid assessor');if(String(a.p_reason||'').trim().length<3)return err('reason required');let m=0;
    for(const p of plan.filter(x=>x.project_id===pr&&(!a.p_schools||a.p_schools.includes(x.school_id)))){const f=p.assess.find(x=>x.emp===a.p_from);if(!f)continue;const t=p.assess.find(x=>x.emp===a.p_to);
     if(t)t.cats=!t.cats.length||!f.cats.length?[]:[...new Set(t.cats.concat(f.cats))];else p.assess.push({emp:a.p_to,cats:f.cats});p.assess=p.assess.filter(x=>x.emp!==a.p_from);m++}
    ev.push({at:new Date().toISOString(),action:'reassign',detail:{from:a.p_from,to:a.p_to,n:m,reason:a.p_reason},actor:'System'});return ok({moved:m})}
   case 'nv_survey_mode':cfg.mode=a.p_mode;ev.push({at:new Date().toISOString(),action:'mode',detail:{mode:a.p_mode},actor:'System'});return ok({mode:a.p_mode});
   case 'nv_survey_log':return ok(ev.slice().reverse());
   case 'nv_survey_my':{const e=me.emp&&me.emp.id;return ok({mode:cfg.mode,emp:e||null,rows:e?plan.filter(p=>p.assess.some(x=>x.emp===e)).map(p=>({school_id:p.school_id,project_id:p.project_id,wave:p.wave,start_on:p.start_on,end_on:p.end_on,cats:p.assess.find(x=>x.emp===e).cats,
     team:p.assess.map(x=>({emp:x.emp,name:(db.nv_employees.find(y=>y.id===x.emp)||{}).name,cats:x.cats})),leader:null,supervisor:null,approver:p.approver_id==='u-sys'?'System':null})):[]})}}
  return null};
};
