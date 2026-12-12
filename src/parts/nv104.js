<style id="nv-nv104-css">
.g104{font-size:12.5px;margin-top:4px}
.g104.ok{color:#15803d}.g104.wait{color:#2563eb}.g104.bad{color:#b91c1c}
</style>
<script id="nv-nv104">
/* NV104: building coordinates accept every form Google Maps gives: «lat, lng» (comma, space, Arabic comma, Arabic digits),
   degrees-minutes-seconds (24°42'52.1"N 46°40'31.2"E), hemisphere letters, full Google Maps links (@lat,lng / !3d…!4d… / ?q= / ll=),
   and short links maps.app.goo.gl (resolved by the site's solvix-mail function, kind "geo"). Range checked; swapped pairs fixed. */
const G104_SHORT=/^(?:https?:\/\/)?(?:maps\.app\.goo\.gl|goo\.gl\/maps|g\.co\/kgs)\/[A-Za-z0-9_-]+/i;
function geoNorm104(v){let s=String(v??'').trim();
 s=s.replace(/[٠-٩]/g,d=>'٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/[۰-۹]/g,d=>'۰۱۲۳۴۵۶۷۸۹'.indexOf(d)).replace(/٫/g,'.').replace(/[،؛;]/g,',');
 for(let i=0;i<3&&/%[0-9a-f]{2}/i.test(s);i++){try{s=decodeURIComponent(s)}catch(e){break}}
 return s.replace(/\+/g,' ')}
function geoOk104(a,b){if(!isFinite(a)||!isFinite(b))return null;
 if(Math.abs(a)<=90&&Math.abs(b)<=180)return [a,b];
 if(Math.abs(b)<=90&&Math.abs(a)<=180)return [b,a];   // longitude first → swap
 return null}
function parseGeo(v){const s=geoNorm104(v);if(!s)return null;
 const N='(-?\\d{1,3}(?:\\.\\d+)?)',r=x=>Math.round(x*1e7)/1e7,fin=p=>p?[r(p[0]),r(p[1])]:false;
 // 1) links: exact place pin first, then the map centre / query
 for(const re of [/!3d(-?\d{1,3}\.\d+)!4d(-?\d{1,3}\.\d+)/,/@(-?\d{1,3}\.\d+),\s*(-?\d{1,3}\.\d+)/,
   /[?&](?:q|query|ll|sll|center|destination|daddr|saddr)=(?:loc:)?\s*(-?\d{1,3}(?:\.\d+)?)\s*,\s*(-?\d{1,3}(?:\.\d+)?)/i,
   /\/(?:place|search|dir)\/(?:[^/]*\/)?(-?\d{1,3}\.\d+)\s*,\s*(-?\d{1,3}\.\d+)/i]){const m=s.match(re);if(m){const p=geoOk104(+m[1],+m[2]);if(p)return fin(p)}}
 if(/^https?:\/\//i.test(s)||G104_SHORT.test(s))return false;
 // 2) degrees / minutes / seconds with hemispheres (Arabic letters too: ش شمال، ج جنوب، ق شرق، غ غرب)
 const D=/(\d{1,3}(?:\.\d+)?)\s*[°º˚d]\s*(?:(\d{1,2}(?:\.\d+)?)\s*['′’m]\s*)?(?:(\d{1,2}(?:\.\d+)?)\s*(?:["″”]|''|s)\s*)?([NSEWشجقغ])?/gi;
 const dms=[...s.matchAll(D)].filter(m=>m[0].length>2);
 if(dms.length>=2){const val=m=>{let x=+m[1]+(+(m[2]||0))/60+(+(m[3]||0))/3600;const h=(m[4]||'').toUpperCase();if(/[SWجغ]/.test(h))x=-x;return {x,h}};
  let A=val(dms[0]),B=val(dms[1]);if(/[EWقغ]/.test(A.h)&&/[NSشج]/.test(B.h))[A,B]=[B,A];
  const p=geoOk104(A.x,B.x);return fin(p)}
 // 3) two plain numbers (comma, space, or «N»/«E» letters around them)
 const t=s.replace(/[°º]/g,' ').replace(/\b(lat|lng|lon|long|latitude|longitude)\b\s*[:=]?/gi,' ');
 const m=t.match(new RegExp(N+'\\s*([NSشج])?\\s*[,\\s/|]\\s*'+N+'\\s*([EWقغ])?','i'));if(!m)return false;
 let a=+m[1],b=+m[3];if(/[Sج]/i.test(m[2]||''))a=-Math.abs(a);if(/[Wغ]/i.test(m[4]||''))b=-Math.abs(b);
 return fin(geoOk104(a,b))}
window.parseGeo=parseGeo;
async function geoResolve104(link){let u=String(link).trim();if(!/^https?:\/\//i.test(u))u='https://'+u;
 const c=await ct76Client();const {data,error}=await c.functions.invoke('solvix-mail',{body:{kind:'geo',url:u}});
 if(error){let m=error.message;try{const j=await error.context.json();m=j.error||m}catch(e){}throw Error(m)}
 for(const x of [...(data.urls||[]),...(data.hits||[])]){const g=parseGeo(x);if(g)return g}
 throw Error('no coordinates in the link')}
window.geoResolve104=geoResolve104;
// live help under every coordinates box (building form: input[name=geo]; anything marked data-geo)
document.addEventListener('change',e=>{const el=e.target;if(!el||!el.matches||!el.matches('input[name=geo],input[data-geo]'))return;geoField104(el)},true);
document.addEventListener('paste',e=>{const el=e.target;if(el&&el.matches&&el.matches('input[name=geo],input[data-geo]'))setTimeout(()=>geoField104(el),0)},true);
function geoNote104(el,cls,txt){let n=el.parentElement.querySelector('.g104');if(!n){n=document.createElement('div');n.className='g104';el.insertAdjacentElement('afterend',n)}n.className='g104 '+cls;n.textContent=txt;if(!txt)n.remove()}
async function geoField104(el){const v=el.value.trim();el.classList.remove('is-invalid');
 if(!v){geoNote104(el,'','');return}
 if(G104_SHORT.test(v)&&!parseGeo(v)){geoNote104(el,'wait','⏳ جارٍ قراءة الموقع من رابط خرائط Google…');el.dataset.g104='wait';
  try{const g=await geoResolve104(v);if(el.value.trim()!==v)return;el.value=g[0]+', '+g[1];geoNote104(el,'ok','✅ قُرئ الموقع من الرابط: '+g[0]+', '+g[1])}
  catch(e){if(el.value.trim()!==v)return;geoNote104(el,'bad','تعذّرت قراءة الرابط المختصر ('+e.message+'). افتحه في خرائط Google، اضغط مطوّلاً على الموقع، وانسخ الرقمين الظاهرين.')}
  finally{delete el.dataset.g104}return}
 const g=parseGeo(v);
 if(g){if(!/^-?\d+(\.\d+)?, -?\d+(\.\d+)?$/.test(v))el.value=g[0]+', '+g[1];geoNote104(el,'ok','✅ '+g[0]+', '+g[1])}
 else geoNote104(el,'bad','لم أتعرّف على الإحداثيات. الصق رابط خرائط Google أو الرقمين مثل 26.3301, 43.9712')}
// a form submitted while a short link is still being read waits for it
document.addEventListener('submit',e=>{const el=e.target.querySelector&&e.target.querySelector('input[name=geo][data-g104=wait]');if(el){e.preventDefault();e.stopImmediatePropagation();toast('انتظر قليلاً حتى تُقرأ الإحداثيات من الرابط، ثم احفظ.',5000)}},true);
</script>
