<style id="nv-nv141">
/* NV141: the Solvix logo on quotations and invoices; the read-only quotation page */
.inv78 .lg141{display:block;height:42px;width:auto;max-width:190px;object-fit:contain;margin-bottom:6px}
.inv78 .qr141{display:flex;flex-direction:column;align-items:center;gap:4px}
.inv78 .qr141 small{font-size:10px;color:#64748b;text-align:center;line-height:1.3}
.ct76 .ro141{display:flex;align-items:center;gap:8px;flex-wrap:wrap;background:#eff6ff;border:1px solid #bfdbfe;color:#1e3a8a;border-radius:12px;padding:10px 14px;font-weight:700;font-size:14px}
@media print{.ct76 .ro141{display:none}}
</style>
<script id="nv-nv141">
/* NV141: (1) the Solvix logo heads every quotation and tax invoice (print, public pages);
   (2) a quotation's QR opens #quote/<view token> — a read-only copy on the platform (migration 099, anon nv_quote_public). */
const logo141=name=>{const n=String(name||'').trim();
  return `<img class="lg141" src="${NV_LOGO}" alt="Solvix">${n&&!/^solvix$/i.test(n)?`<h1>${esc(n)}</h1>`:''}`};
const quoteLink141=vt=>location.origin+location.pathname+'#quote/'+vt;
(function(){
  const q0=qt127Doc;qt127Doc=function(q){const s=(q&&q.seller)||{};
    return q0.apply(this,arguments).replace(`<div class="hd"><div><h1>${esc(s.name||'Solvix')}</h1>`,`<div class="hd"><div>${logo141(s.name)}`)};
  const i0=inv78Doc;inv78Doc=function(v){const s=(v&&v.seller)||{};
    return i0.apply(this,arguments).replace(`<div class="hd"><div><h1>${esc(s.name||'')}</h1>`,`<div class="hd"><div>${logo141(s.name)}`)};
})();
/* the QR of a printed / shown quotation = its read-only link (an older quotation without a token keeps the old text) */
async function qr141(q){try{await needQR()}catch(e){return ''}
  if(q.vt)return `<div class="qr141">${qrSvg(quoteLink141(q.vt))}<small>امسح للاطلاع على العرض<br>نسخة للقراءة فقط</small></div>`;
  return qrSvg(`${q.no}|${q.code}|${(q.quote||{}).total}|${q.hash}`)}
qt127Print=async function(q){const w=window.open('','_blank');if(!w)return toast('اسمح بالنوافذ المنبثقة لطباعة العرض.');
  const qr=await qr141(q);const css=(document.getElementById('nv-nv78')||{}).textContent||'';const css2=(document.getElementById('nv-nv141')||{}).textContent||'';
  w.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>${esc(q.no)}</title><link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;700;800&display=swap" rel="stylesheet"><style>${css}${css2}@page{size:A4;margin:14mm}body{margin:0}</style></head><body>${qt127Doc(q).replace('<div class="qr" data-qr127></div>',`<div class="qr" data-qr127>${qr}</div>`)}<script>Promise.all([document.fonts?document.fonts.ready:0,...[...document.images].map(i=>i.complete?0:new Promise(r=>{i.onload=i.onerror=r}))]).then(()=>setTimeout(()=>print(),300))<\/script></body></html>`);w.document.close()};
/* ---------- public read-only quotation #quote/<view token> (no account; always the site's own provider project) ---------- */
const QT141={};
async function vQuote141(token){const seq=QT141.seq=(QT141.seq||0)+1;
  destroyCharts&&destroyCharts();setMode('auth');document.documentElement.lang='ar';document.documentElement.dir='rtl';document.documentElement.removeAttribute('data-bs-theme');
  document.body.className='ct76-body iv78-body';app().className='';document.title='عرض سعر — '+ct76Name();
  const wrap=h=>`<div class="ct76" dir="rtl"><div class="top noprint"><img src="${NV_LOGO}" alt="${esc(ct76Name())}"><span class="sub">عرض سعر — للاطلاع فقط</span></div>${h}<div class="foot noprint">هذه نسخة للقراءة فقط من عرض السعر كما صدر؛ لا يمكن تعديلها من هذه الصفحة.</div></div>`;
  const bad=m=>app().innerHTML=wrap(`<div class="card"><div class="msg bad">${esc(m)}</div></div>`);
  app().innerHTML=wrap('<div class="card">جارٍ تحميل عرض السعر…</div>');
  if(!/^[0-9a-f]{64}$/.test(token||''))return bad('الرابط غير صحيح أو انتهى.');
  let q;try{const c=await ct76Client();const r=await c.rpc('nv_quote_public',{p_token:token});if(r.error)throw Error(r.error.message);q=r.data}
  catch(e){return bad(/invalid link/.test(e.message)?'الرابط غير صحيح أو انتهى.':/nv_quote_public|schema cache|does not exist/.test(e.message)?'الاطلاع على العروض غير مفعّل بعد على الخادم.':'تعذّر تحميل العرض: '+e.message)}
  if(seq!==QT141.seq)return;q.vt=token;const qr=await qr141(q);if(seq!==QT141.seq)return;
  const st=q.status==='expired'?'⛔ انتهت صلاحية هذا العرض':q.status==='superseded'?'⛔ صدر عرض أحدث بدلاً من هذا':q.status==='ordered'?'✅ تم طلب هذا العرض':'🟢 العرض ساري حتى '+esc(q.valid_until);
  app().innerHTML=wrap(`<div class="ro141" data-ro141="${esc(q.status||'')}">🔒 نسخة للقراءة فقط · ${st}</div>
   <div class="card" data-qt141="${esc(q.no)}">${qt127Doc(q).replace('<div class="qr" data-qr127></div>',`<div class="qr" data-qr127>${qr}</div>`)}</div>
   <div class="card noprint"><button class="btn76 ghost" id="qt141Print">🖨️ طباعة / حفظ PDF</button></div>`);
  const pb=document.getElementById('qt141Print');if(pb)pb.onclick=()=>print()}
window.vQuote141=vQuote141;window.qr141=qr141;window.logo141=logo141;
</script>
