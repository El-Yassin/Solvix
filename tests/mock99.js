// NV99 mock: the survey plan (nv_survey_*) — mirrors migration 074 closely enough for the page and the field app.
module.exports=function({db,err}){
 const plan=[],ev=[];const cfg={mode:'warn'};let n=0;
 const ok=d=>({data:d,error:null});
 const row=p=>({...p,assess:p.assess.map(a=>({emp:a.emp,cats:a.cats.slice()}))});
 const accOk=id=>!id||db.nv_staff.some(s=>s.user_id===id)||db.nv_employees.some(e=>e.user_id===id)||id==='u-sys';
 const bld=[];const route={},rlog=[],M99days={};let rrev=0;let pv=100;
 const pathOf=pr=>db.nv_approval_paths.find(x=>x.active&&(x.project_id||'')===pr)||db.nv_approval_paths.find(x=>x.active&&!x.project_id);
 const migrate=(pr,to,first)=>{let n=0;const prj=c=>c.project_id||((db.nv_schools.find(x=>x.id===c.school_id)||{}).project_id)||'';for(const r of db.nv_approval_runs){const c=db.nv_collections.find(x=>x.id===r.asset_id);if(!c||r.status==='approved'||r.path_id===to.id||prj(c)!==pr)continue;const old=db.nv_approval_paths.find(x=>x.id===r.path_id);let ni=null;for(let k=r.stage_index;k<old.stages.length;k++){const i=to.stages.findIndex(s=>s.id===old.stages[k].id);if(i>=0){ni=i;break}}r.path_id=to.id;r.stage_index=ni==null?(first?0:to.stages.length-1):ni;r.revision++;n++}return n};
 return (s,me)=>{if(s.op!=='rpc'||!/^nv_(survey_|appr_route|appr_routes|appr_days|project_path|bld_appr)/.test(s.fn))return null;const a=s.args||{},pr=a.p_project||null,admin=me.role==='admin';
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
   case 'nv_appr_route_get':{const P=pathOf(a.p_project||'');const pr=a.p_project||'';const cf=route[pr]||{};const n=P.stages.length;
    const prj=c=>c.project_id||((db.nv_schools.find(x=>x.id===c.school_id)||{}).project_id)||'';
    return ok({own:!!P.project_id,path:{id:P.id,name:P.name,version:P.version},buildings:db.nv_schools.length,revision:rrev,can:true,log:rlog.filter(l=>l.p===pr).slice().reverse(),stages:P.stages.map((st,i)=>{const c=cf[st.id]||{};const src=c.src||(i===n-1?'approver':'path');const pl=plan.filter(x=>(x.project_id||'')===pr);
     return {idx:i,id:st.id,name:st.name,roles:st.roles||[],path_users:st.users||[],src,set:!!cf[st.id],users:c.users||[],pending:db.nv_approval_runs.filter(r=>r.status==='pending'&&r.stage_index===i&&prj(db.nv_collections.find(c=>c.id===r.asset_id)||{})===pr).length,
      bld:bld.filter(b=>b.p===pr&&b.st===st.id).length,missing:['leader','supervisor','approver'].includes(src)?db.nv_schools.filter(b=>(b.project_id||'')===pr&&!pl.some(x=>x.school_id===b.id&&x[src+'_id'])).length:null,people:['leader','supervisor','approver'].includes(src)?[...new Set(pl.map(x=>x[src+'_id']).filter(Boolean))]:[]}})})}
   case 'nv_appr_route_set':{if(String(a.p_reason||'').trim().length<3)return err('reason required');const pr=a.p_project||'';route[pr]=route[pr]||{};const before=route[pr][a.p_stage]||null;
    if(a.p_set&&a.p_set.src==='users'&&!(a.p_set.users||[]).length)return err('choose 1 to 20 people');if(a.p_set)route[pr][a.p_stage]=a.p_set;else delete route[pr][a.p_stage];rrev++;
    rlog.push({p:pr,at:new Date().toISOString(),stage_id:a.p_stage,action:a.p_set?'set':'reset',before_data:before,after_data:a.p_set,reason:a.p_reason,actor:'System'});return ok({revision:rrev})}
   case 'nv_appr_routes':{const names={};for(const x of db.nv_staff)names[x.user_id]=x.name;for(const e of db.nv_employees)if(e.user_id)names[e.user_id]=e.name;names['u-sys']='System';
    return ok({cfg:route,bld:bld.map(b=>({p:b.p,s:b.s,st:b.st,users:b.users})),plan:plan.map(x=>({p:x.project_id||'',s:x.school_id,leader:x.leader_id,supervisor:x.supervisor_id,approver:x.approver_id})),names})}
   case 'nv_survey_role_swap':{if(String(a.p_reason||'').trim().length<3)return err('reason required');let c=0;for(const x of plan)if((x.project_id||null)===(a.p_project||null)&&(x[a.p_role+'_id']||null)===(a.p_from||null)){x[a.p_role+'_id']=a.p_to;c++}return ok({changed:c})}
   case 'nv_project_path_set':{if(!a.p_project)return err('choose a project');if(String(a.p_reason||'').trim().length<3)return err('reason required');const cur=pathOf(a.p_project);const fromGen=!cur.project_id;if(a.p_base&&a.p_base!==cur.id)return err('APPROVAL_CONFLICT');
    if(!a.p_stages.length||a.p_stages.length>8)return err('approval path needs 1 to 8 stages');const cf=route[a.p_project]=route[a.p_project]||{};const nc={};
    for(const st of a.p_stages){const o=st.owner!==undefined?st.owner:cf[st.id];if(o&&o.src==='users'&&!(o.users||[]).length)return err('choose 1 to 20 people');if(!(st.roles||[]).length&&!(st.users||[]).length&&(!o||o.src!=='users'))return err('stage requires an owner: '+st.name);if(o&&o.src!=='path')nc[st.id]=o}
    route[a.p_project]=nc;db.nv_approval_paths.forEach(x=>{if(x.active&&x.project_id===a.p_project)x.active=false});const np={id:'pp'+(++pv),version:pv,name:'مسار المشروع',active:true,requirements:{},project_id:a.p_project,stages:a.p_stages.map(x=>({id:x.id,name:x.name,roles:x.roles||[],users:x.users||[]}))};db.nv_approval_paths.push(np);
    rlog.push({p:a.p_project,at:new Date().toISOString(),stage_id:null,action:'path',before_data:null,after_data:null,reason:a.p_reason,actor:'System'});return ok({path_id:np.id,version:np.version,moved:migrate(a.p_project,np,fromGen)})}
   case 'nv_project_path_reset':{const own=db.nv_approval_paths.find(x=>x.active&&x.project_id===a.p_project);if(!own)return ok({moved:0});own.active=false;return ok({moved:migrate(a.p_project,pathOf(''),true)})}
   case 'nv_appr_route_summary':{const o={};for(const pr of [...(db.nv_projects||[]).map(x=>x.id),'']){const P=pathOf(pr),cf=route[pr]||{},n=P.stages.length;o[pr]={own:!!P.project_id,stages:P.stages.map((st,i)=>({name:st.name,src:(cf[st.id]||{}).src||(i===n-1?'approver':'path')}))}}return ok(o)}
   case 'nv_bld_appr_set':{if(String(a.p_reason||'').trim().length<3)return err('reason required');const pr=a.p_project||'';const i=bld.findIndex(b=>b.p===pr&&b.s===a.p_school&&b.st===a.p_stage);if(i>=0)bld.splice(i,1);
    if((a.p_users||[]).length)bld.push({p:pr,s:a.p_school,st:a.p_stage,users:a.p_users});rlog.push({p:pr,at:new Date().toISOString(),stage_id:a.p_stage,action:'building',before_data:null,after_data:{school:a.p_school,users:a.p_users},reason:a.p_reason,actor:'System'});return ok({ok:true})}
   case 'nv_appr_days_all':return ok(M99days);
   case 'nv_appr_days_set':{if(!a.p_reason||a.p_reason.trim().length<3)return err('reason required');const pr=a.p_project||'';M99days[pr]=M99days[pr]||{};if(a.p_days==null)delete M99days[pr][a.p_stage];else M99days[pr][a.p_stage]=Math.round(a.p_days*2)/2;rlog.push({p:pr,at:new Date().toISOString(),stage_id:a.p_stage,action:'days',before_data:null,after_data:{days:a.p_days},reason:a.p_reason,actor:'System'});return ok({ok:true})}
   case 'nv_bld_appr_list':return ok(bld.filter(b=>b.p===(a.p_project||'')).map(b=>({school:b.s,stage:b.st,users:b.users})));
   case 'nv_survey_my':{const e=me.emp&&me.emp.id;return ok({mode:cfg.mode,emp:e||null,rows:e?plan.filter(p=>p.assess.some(x=>x.emp===e)).map(p=>({school_id:p.school_id,project_id:p.project_id,wave:p.wave,start_on:p.start_on,end_on:p.end_on,cats:p.assess.find(x=>x.emp===e).cats,
     team:p.assess.map(x=>({emp:x.emp,name:(db.nv_employees.find(y=>y.id===x.emp)||{}).name,cats:x.cats})),leader:null,supervisor:null,approver:p.approver_id==='u-sys'?'System':null})):[]})}}
  return null};
};
