<style id="nv-nv114">
#g114 .sx36-page{padding:0}#g114 .sx36-row:first-child{display:none}
details.s111-adv.g114>summary{font-weight:700;color:#2563eb}
</style>
<script id="nv-nv114">
/* NV114 — one place for the approval cycle: the stepper of «خطة الحصر ← مسار الاعتماد» (NV111). The old settings page
   «مسار اعتماد الحصر» (#admin/approval-path) now opens the stepper on «المسار الافتراضي (المباني بلا مشروع)»; its form (stages of the
   general path, final-approval conditions, versions and moving waiting assets) is shown there inside a folded box (opsShell captured). */
const _vAP114=vApprovalPath;
vApprovalPath=window.vApprovalPath=async function(){if(!/[?&]form=1/.test(location.hash))return go('#admin/survey?t=appr&p=none');return _vAP114.apply(this,arguments)};
async function gen114(box){const o=opsShell;let html=null;opsShell=window.opsShell=(k,t,h)=>{html=h;box.innerHTML=`<section class="sx36-page">${h}</section>`};
  try{await _vAP114()}finally{opsShell=window.opsShell=o}if(html==null)box.innerHTML=''}
(function(){const dr=window.draw100;if(typeof dr!=='function')return;window.draw100=draw100=function(){const r=dr.apply(this,arguments);try{deco114()}catch(e){console.warn(e)}return r}})();
function deco114(){const box=$('#v100');if(!box)return;
  const sel=$('#v100P');if(sel){const o=sel.querySelector('option[value=none]');if(o)o.textContent='المسار الافتراضي (المباني بلا مشروع)'}
  if(pkey99()!==''||!can('settings')||!Cloud.on||box.querySelector('#g114'))return;
  const d=document.createElement('details');d.className='s111-adv g114';d.innerHTML='<summary>⚙️ المسار الافتراضي: مراحله وشروط الاعتماد النهائي وإصداراته</summary><p class="small text-muted mb-2">يُطبَّق على كل أصل في مبنى بلا مشروع، وعلى كل مشروع لم تُحدَّد له مراحل خاصة.</p><div id="g114"></div>';
  const w=box.querySelector('#s111w');(w||box.firstElementChild).after(d);let done=false;
  d.addEventListener('toggle',()=>{if(d.open&&!done){done=true;$('#g114').innerHTML=skel(160);gen114($('#g114'))}});
  if(/[?&]gen=1/.test(location.hash)){d.open=true}}
window.gen114=gen114;
</script>
