<style id="nv-nv81">
.l81{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px}
.l81 .it{border:1px dashed #cbd5e1;border-radius:12px;padding:10px;background:#fff;text-align:center}
.l81 .it b{display:block;font-size:.85rem;margin-bottom:6px}
.l81 .pv{height:70px;display:grid;place-items:center;border-radius:8px;background:#f8fafc;margin-bottom:6px;overflow:hidden}
.l81 .pv img{max-height:64px;max-width:100%;object-fit:contain}.l81 .pv span{color:#94a3b8;font-size:.8rem}
[data-bs-theme=dark] .l81 .it{background:transparent}[data-bs-theme=dark] .l81 .pv{background:#1e293b}
</style>
<script id="nv-nv81">
/* NV81 — logos of the client (the company the survey is for), its consultant and the project owner on every report.
   Stored in the client database settings key «logos» {client, consultant, owner: PNG data URL | null, names:{…}} (migration 061);
   set by the platform owner in the client form (client-manager copies it into the client database) or in «الإعدادات العامة».
   logosHtml81() = the header strip used by every printed report; cover81(wb) = a cover sheet with the logos for the full Excel. */
const LOGO81=[['owner','مالك المشروع','Project owner'],['consultant','الاستشاري','Consultant'],['client','العميل','Client']];
function logos81(src){const L=src||S.settings.logos||{},N=L.names||{};return LOGO81.filter(([k])=>L[k]).map(([k,l,en])=>({k,l,en,img:L[k],name:N[k]||''}))}
function logosHtml81(src){const a=logos81(src);if(!a.length)return '';
  return `<div class="lg81" style="display:flex;justify-content:space-between;align-items:flex-end;gap:14px;border-bottom:2px solid #1e3a8a;padding:0 0 8px;margin:0 0 12px;direction:rtl">${a.map(x=>`<figure style="margin:0;flex:1;text-align:center;min-width:0"><img src="${esc(x.img)}" alt="${esc(x.name||x.l)}" style="max-height:58px;max-width:100%;object-fit:contain;display:block;margin:0 auto 3px"><figcaption style="font-size:9px;color:#475569;line-height:1.3">${esc(x.name||x.l)}<br><span style="color:#94a3b8">${x.l}</span></figcaption></figure>`).join('')}</div>`}
/* a cover sheet in the ExcelJS workbook (first sheet) with the logos, the title, the date and the count */
async function cover81(wb,title,n){const a=logos81();if(!a.length)return;const ws=wb.addWorksheet('الغلاف',{views:[{rightToLeft:true,showGridLines:false}]});
  ws.columns=[{width:4},{width:30},{width:4},{width:30},{width:4},{width:30},{width:4}];
  for(let i=0;i<a.length;i++){const x=a[i],m=/^data:image\/(png|jpeg);base64,/.exec(x.img);if(!m)continue;const id=wb.addImage({base64:x.img,extension:m[1]==='jpeg'?'jpeg':'png'});
    const dim=await new Promise(r=>{const im=new Image();im.onload=()=>r([im.naturalWidth,im.naturalHeight]);im.onerror=()=>r([200,100]);im.src=x.img});const z=Math.min(200/dim[0],90/dim[1],1);
    ws.addImage(id,{tl:{col:1+i*2+.05,row:1.2},ext:{width:Math.round(dim[0]*z),height:Math.round(dim[1]*z)},editAs:'oneCell'});ws.getCell(8,2+i*2).value=x.name||x.l;ws.getCell(8,2+i*2).alignment={horizontal:'center'};ws.getCell(9,2+i*2).value=x.l;ws.getCell(9,2+i*2).alignment={horizontal:'center'};ws.getCell(9,2+i*2).font={color:{argb:'FF64748B'},size:9}}
  ws.mergeCells('B11:F11');ws.getCell('B11').value=title||'سجل الأصول';ws.getCell('B11').font={bold:true,size:18,color:{argb:'FF1E3A8A'}};ws.getCell('B11').alignment={horizontal:'center'};
  ws.mergeCells('B12:F12');ws.getCell('B12').value=[appName(),new Date().toLocaleDateString('ar-SA-u-ca-gregory',{year:'numeric',month:'long',day:'numeric'}),n!=null?nf(n)+' سجل':''].filter(Boolean).join(' · ');ws.getCell('B12').alignment={horizontal:'center'};ws.getCell('B12').font={color:{argb:'FF475569'}};}
/* the logo pickers (shared by the client form and the settings card); st = {client, consultant, owner, names} */
function logoFields81(st,pre){return `<div class="l81">${LOGO81.map(([k,l])=>`<div class="it"><b>شعار ${l}</b><div class="pv" data-l81pv="${k}">${st[k]?`<img src="${esc(st[k])}" alt="">`:'<span>لا يوجد</span>'}</div>
  <input class="form-control form-control-sm mb-1" placeholder="اسم ${l} (يظهر تحت الشعار)" maxlength="120" data-l81n="${k}" value="${esc((st.names||{})[k]||'')}">
  <label class="btn btn-sm btn-outline-primary mb-0"><i class="bi bi-upload me-1"></i>اختيار<input type="file" accept="image/png,image/jpeg,image/webp" hidden data-l81f="${k}"></label> <button type="button" class="btn btn-sm btn-outline-danger" data-l81x="${k}" ${st[k]?'':'hidden'}>إزالة</button></div>`).join('')}</div>
  <div class="form-text">تظهر الشعارات المتاحة أعلى كل التقارير المطبوعة (تقرير المبنى، صفحة التقارير، كشف الملصقات) وفي غلاف ملف Excel الكامل. PNG بخلفية شفافة أفضل.</div>`}
function bindLogos81(root,st,onChange){
  $$('[data-l81f]',root).forEach(i=>i.onchange=async()=>{const f=i.files[0];if(!f)return;try{const u=await logoPng(f,360);if(u.length>200000)throw new Error('الشعار كبير جداً بعد التصغير؛ اختر صورة أبسط.');st[i.dataset.l81f]=u;
    root.querySelector(`[data-l81pv="${i.dataset.l81f}"]`).innerHTML=`<img src="${esc(u)}" alt="">`;root.querySelector(`[data-l81x="${i.dataset.l81f}"]`).hidden=false;onChange&&onChange()}catch(e){toast(e.message,5000)}i.value=''});
  $$('[data-l81x]',root).forEach(b=>b.onclick=()=>{st[b.dataset.l81x]=null;root.querySelector(`[data-l81pv="${b.dataset.l81x}"]`).innerHTML='<span>لا يوجد</span>';b.hidden=true;onChange&&onChange()});
  $$('[data-l81n]',root).forEach(i=>i.oninput=()=>{st.names=st.names||{};st.names[i.dataset.l81n]=i.value.trim();onChange&&onChange()})}
const logosClean81=st=>{const names={};for(const [k] of LOGO81){const v=((st.names||{})[k]||'').trim();if(v)names[k]=v}return {client:st.client||null,consultant:st.consultant||null,owner:st.owner||null,names}};
/* «الإعدادات العامة»: the client's own copy (the platform owner may overwrite it from the client form) */
{const _vS81=vSettings;vSettings=function(){const h=location.hash;const r=_vS81.apply(this,arguments);
  if(location.hash!==h||!$('#f')||$('#lg81Card'))return r;const st=JSON.parse(JSON.stringify(S.settings.logos||{}));
  const host=$('#aiCard')||$('#f').lastElementChild;
  host.insertAdjacentHTML('beforebegin',`<div class="mb-3 p-3 border rounded-3 bg-body-tertiary" id="lg81Card"><b class="d-block mb-1"><i class="bi bi-images me-1 text-primary"></i>شعارات التقارير</b>
   <div class="form-text mt-0 mb-2">شعار مالك المشروع والاستشاري والعميل — يظهر المتاح منها أعلى كل التقارير.</div>${logoFields81(st)}
   <button type="button" class="btn btn-sm btn-primary mt-2" id="lg81Save"><i class="bi bi-check2 me-1"></i>اعتماد الشعارات</button> <span class="small" id="lg81Msg"></span></div>`);
  const card=$('#lg81Card');bindLogos81(card,st,()=>{$('#lg81Msg').textContent='تغييرات غير محفوظة';$('#lg81Msg').className='small text-warning'});
  $('#lg81Save').onclick=()=>{const v=logosClean81(st);S.settings.logos=(v.client||v.consultant||v.owner||Object.keys(v.names).length)?v:null;save('settings');$('#lg81Msg').textContent='حُفظت الشعارات.';$('#lg81Msg').className='small text-success'};
  return r}}
/* the platform owner's client form: logos sent with the client only when changed (client-manager writes them into the client database) */
const L81={st:null,dirty:false};
{const _vc81=vClients;vClients=async function(){await _vc81.apply(this,arguments);const f=$('#clientForm');if(!f||$('#cl_logos81'))return;
  let list=[];try{list=Cloud.chk(await (await Cloud.sb()).rpc('nv_clients_list'))||[]}catch(e){}
  const draw=c=>{L81.st=JSON.parse(JSON.stringify((c&&c.logos)||{}));L81.dirty=false;const box=$('#cl_logos81');box.innerHTML=`<div class="small fw-bold mb-1">شعارات تقارير العميل</div>${logoFields81(L81.st)}`;bindLogos81(box,L81.st,()=>{L81.dirty=true})};
  const anchor=$('#cl_signoff')?$('#cl_signoff').closest('.col-md-4'):f.querySelector('.row');
  anchor.insertAdjacentHTML('afterend','<div class="col-12" id="cl_logos81"></div>');draw(null);
  $$('[data-client-edit]').forEach(b=>b.addEventListener('click',()=>draw(list.find(x=>x.id===b.dataset.clientEdit))));
  $('#clientReset')?.addEventListener('click',()=>setTimeout(()=>draw(null)))}}
{const _ca81=clientAction;clientAction=async function(action,values={}){if((action==='create'||action==='save')&&values.client&&L81.st&&(L81.dirty||action==='create')){const v=logosClean81(L81.st);if(action==='save'||v.client||v.consultant||v.owner)values={...values,client:{...values.client,logos:v}}}
  const r=await _ca81.call(this,action,values);if(action==='create'||action==='save')L81.dirty=false;return r}}
</script>
