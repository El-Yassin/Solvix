// NV106 mock: push notifications (nv_push_*) — enough for the request window, the bell, the field panel and the Admin card.
module.exports=function({err}){
 const st={enabled:false,vapid_public:null,has_vapid:false,devices:{},inbox:{},sent:0,last:null,http:null,net:true};let id=0;
 const ok=d=>({data:d,error:null});
 const add=(u,kind,title,body,url)=>{(st.inbox[u]=st.inbox[u]||[]).unshift({id:++id,kind,title,body,url:url||'#',n:1,created_at:new Date().toISOString(),updated_at:new Date().toISOString(),read_at:null})};
 const api={st,add};
 api.handle=(s,me)=>{if(s.op!=='rpc'||!/^nv_push_/.test(s.fn))return null;const u=s.user&&s.user.id,a=s.args||{};if(!u)return err('not allowed');
  switch(s.fn){
   case 'nv_push_me':return ok({enabled:st.enabled&&!!st.vapid_public,vapid_public:st.vapid_public,devices:(st.devices[u]||[]).length,unread:(st.inbox[u]||[]).filter(r=>!r.read_at).length,sys:!!me.sys});
   case 'nv_push_inbox':return ok((st.inbox[u]||[]).slice(0,a.p_limit||40));
   case 'nv_push_read':{let k=0;for(const r of st.inbox[u]||[])if(!r.read_at&&(!a.p_ids||a.p_ids.includes(r.id))){r.read_at=new Date().toISOString();k++}return ok(k)}
   case 'nv_push_subscribe':{if(!/^https:\/\//.test(a.p_endpoint||''))return err('invalid subscription');const L=st.devices[u]=(st.devices[u]||[]).filter(x=>x.endpoint!==a.p_endpoint);L.push({endpoint:a.p_endpoint,p256dh:a.p_p256dh,auth:a.p_auth,app:a.p_app});return ok({ok:true,devices:L.length})}
   case 'nv_push_test':add(u,'test','🔔 تجربة الإشعارات','إذا ظهرت هذه الرسالة فالإشعارات تعمل على هذا الجهاز.','#');return ok({devices:(st.devices[u]||[]).length});
   case 'nv_push_send':{if(!(me.sys||['owner','manager'].includes(me.staff_role)))return err('not allowed');st.sent++;st.last=a.p;return ok({sent:3})}
   case 'nv_push_autoset':{if(!me.sys)return err('not allowed');const p=a.p||{};if(!/^[A-Za-z0-9_-]{80,100}$/.test(p.vapid_public||'')||!/^[0-9a-f]{32,96}$/.test(p.hook||''))return err('invalid push setup');Object.assign(st,{enabled:true,vapid_public:p.vapid_public,has_vapid:true,fn_url:p.fn_url,devices:{}});return ok({ok:true})}
   case 'nv_push_onoff':if(!me.sys)return err('not allowed');st.enabled=!!a.p_on;return ok(null);
   case 'nv_push_check':if(!me.sys)return err('not allowed');st.http={status:200,body:'{"taken":0}'};return ok({req:1,net:st.net});
   case 'nv_push_status':if(!me.sys)return err('not allowed');return ok({enabled:st.enabled,vapid_public:st.vapid_public,has_vapid:st.has_vapid,fn_url:st.fn_url||null,net:st.net,cron:true,devices:Object.values(st.devices).flat().length,people:Object.keys(st.devices).length,waiting:0,sent24:0,failed:0,last_err:null,http:st.http});
  }return null};
 return api};
