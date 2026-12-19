<style id="nv-nv58">
/* NV58 — the public front page (visitors not signed in, the site's own connection). Scoped to .lp58; no framework CSS is active (setMode('auth')). */
body.lp58-body{margin:0;background:#f6f8fc}
.lp58{--n0:#0f172a;--n1:#0b1f4d;--n2:#1e3a8a;--vio:#4c1d95;--pri:#2563eb;--sky:#0ea5e9;--pur:#7c3aed;--ink:#0f172a;--mut:#5b6b82;--line:#e2e8f0;--card:#fff;
  font-family:Cairo,Tahoma,sans-serif;color:var(--ink);line-height:1.75;overflow-x:clip;-webkit-font-smoothing:antialiased}
.lp58 *,.lp58 *::before,.lp58 *::after{box-sizing:border-box}
.lp58 a{color:inherit}
.lp58 img{max-width:100%;height:auto;display:block}
.lp58 button,.lp58 input,.lp58 textarea,.lp58 select{font-family:inherit;font-size:inherit}
.lp58 .w{width:100%;max-width:1180px;margin-inline:auto;padding-inline:clamp(16px,3vw,32px)}
.lp58 .bar{position:sticky;top:0;z-index:20;background:rgba(255,255,255,.92);backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);border-bottom:1px solid var(--line)}
.lp58 .bar .w{display:flex;align-items:center;gap:14px;height:68px}
.lp58 .brand{display:flex;align-items:center;gap:10px;text-decoration:none;flex-shrink:0}
.lp58 .brand img{height:38px;width:auto}
.lp58 .nav{display:flex;gap:2px;margin-inline-start:auto}
.lp58 .nav a{color:#334155;font-weight:700;font-size:14.5px;padding:8px 12px;border-radius:10px;text-decoration:none;white-space:nowrap}
.lp58 .nav a.on{color:var(--pri);background:#eef2ff}
.lp58 .nav .mo{display:none}
.lp58 .nav a:hover{background:#eef2ff;color:var(--pri)}
.lp58 .btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;border:0;border-radius:12px;padding:11px 20px;font-weight:800;font-size:15px;text-decoration:none;cursor:pointer;white-space:nowrap;transition:transform .15s,box-shadow .15s}
.lp58 .btn:hover{transform:translateY(-1px)}
.lp58 .btn.pri{background:linear-gradient(135deg,var(--sky),var(--pri) 55%,var(--pur));color:#fff;box-shadow:0 10px 24px rgba(37,99,235,.28)}
.lp58 .btn.out{background:#fff;color:var(--n1);border:1.5px solid #cbd5e1}
.lp58 .btn.ghost{background:rgba(255,255,255,.12);color:#fff;border:1.5px solid rgba(255,255,255,.35)}
.lp58 .btn.wa{background:#16a34a;color:#fff}
.lp58 .bar .btn{padding:9px 16px;font-size:14px}
/* hero */
.lp58 .hero{position:relative;background:linear-gradient(150deg,var(--n0) 0%,var(--n2) 55%,var(--vio) 100%);color:#fff;overflow:hidden}
.lp58 .hero::before{content:"";position:absolute;inset:0;background:repeating-linear-gradient(90deg,rgba(255,255,255,.035) 0 1px,transparent 1px 56px),repeating-linear-gradient(0deg,rgba(255,255,255,.03) 0 1px,transparent 1px 56px);pointer-events:none}
.lp58 .hero::after{content:"";position:absolute;width:620px;height:620px;inset-inline-end:-160px;top:-200px;background:radial-gradient(closest-side,rgba(14,165,233,.35),transparent);pointer-events:none}
.lp58 .hero .w{position:relative;z-index:1;display:grid;grid-template-columns:minmax(0,1.05fr) minmax(0,1fr);gap:clamp(24px,4vw,56px);align-items:center;padding-block:clamp(40px,7vw,88px)}
.lp58 .pill{display:inline-flex;align-items:center;gap:8px;background:rgba(255,255,255,.1);border:1px solid rgba(255,255,255,.22);border-radius:999px;padding:5px 14px;font-size:13.5px;font-weight:700}
.lp58 .pill i{width:8px;height:8px;border-radius:50%;background:#34d399;box-shadow:0 0 0 4px rgba(52,211,153,.2)}
.lp58 h1{font-size:clamp(30px,4.4vw,50px);line-height:1.3;margin:18px 0 14px;font-weight:800;letter-spacing:-.3px}
.lp58 h1 em{font-style:normal;background:linear-gradient(90deg,#7dd3fc,#c4b5fd);-webkit-background-clip:text;background-clip:text;color:transparent}
.lp58 .lead{font-size:clamp(16px,1.6vw,18.5px);color:#dbe4f5;margin:0 0 26px;max-width:600px}
.lp58 .ctas{display:flex;flex-wrap:wrap;gap:12px}
.lp58 .chips{display:flex;flex-wrap:wrap;gap:8px 18px;margin-top:28px;padding:0;list-style:none;font-size:14px;color:#c7d2fe;font-weight:600}
.lp58 .chips li::before{content:"✓";color:#34d399;font-weight:900;margin-inline-end:6px}
.lp58 .shot{position:relative;min-height:340px}
.lp58 .lap{border-radius:14px;background:#fff;padding:8px 8px 0;box-shadow:0 30px 70px rgba(2,6,23,.55);border:1px solid rgba(255,255,255,.4)}
.lp58 .lap .dots{display:flex;gap:5px;padding:2px 4px 7px}.lp58 .lap .dots i{width:8px;height:8px;border-radius:50%;background:#cbd5e1}
.lp58 .lap img{border-radius:6px 6px 0 0}
.lp58 .phone{position:absolute;inset-inline-start:-26px;bottom:-34px;width:clamp(110px,27%,160px);border-radius:24px;border:6px solid #0b1220;background:#0b1220;box-shadow:0 24px 50px rgba(2,6,23,.6);overflow:hidden}
.lp58 .phone img{border-radius:17px}
/* sections */
.lp58 section.s{padding-block:clamp(52px,7vw,92px)}
.lp58 section.alt{background:#fff;border-block:1px solid var(--line)}
.lp58 .hd{text-align:center;max-width:720px;margin:0 auto clamp(28px,4vw,46px)}
.lp58 .hd small{display:inline-block;color:var(--pri);font-weight:800;font-size:13.5px;letter-spacing:.3px;margin-bottom:6px}
.lp58 h2{font-size:clamp(24px,3vw,34px);line-height:1.35;margin:0 0 10px;font-weight:800;color:var(--n1)}
.lp58 .hd p{color:var(--mut);margin:0;font-size:16.5px}
.lp58 .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(250px,1fr));gap:16px}
.lp58 .f{position:relative;background:var(--card);border:1px solid var(--line);border-radius:16px;padding:22px 20px 20px;overflow:hidden;transition:box-shadow .2s,transform .2s}
.lp58 .f::before{content:"";position:absolute;inset:0 0 auto 0;height:3px;background:linear-gradient(90deg,var(--sky),var(--pri),var(--pur));opacity:.85}
.lp58 .f:hover{box-shadow:0 16px 36px rgba(15,23,42,.09);transform:translateY(-2px)}
.lp58 .f .ic{width:46px;height:46px;border-radius:12px;display:grid;place-items:center;font-size:23px;background:#eef4ff;margin-bottom:12px}
.lp58 .f h3{font-size:17px;margin:0 0 6px;color:var(--n1);font-weight:800}
.lp58 .f p{margin:0;color:var(--mut);font-size:14.5px}
.lp58 .steps{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:14px;counter-reset:st}
.lp58 .steps li{counter-increment:st;background:#f8fafc;border:1px solid var(--line);border-radius:16px;padding:18px 16px;position:relative}
.lp58 .steps li::before{content:counter(st);display:grid;place-items:center;width:34px;height:34px;border-radius:10px;background:linear-gradient(135deg,var(--pri),var(--pur));color:#fff;font-weight:800;margin-bottom:10px}
.lp58 .steps b{display:block;color:var(--n1);font-size:16px;margin-bottom:4px}
.lp58 .steps span{color:var(--mut);font-size:14px;display:block}
.lp58 .show{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:clamp(24px,4vw,56px);align-items:center}
.lp58 .show+.show{margin-top:clamp(44px,6vw,76px)}
.lp58 .show.rev>.txt{order:2}
.lp58 .show h3{font-size:clamp(20px,2.3vw,26px);color:var(--n1);margin:0 0 10px;font-weight:800}
.lp58 .show p{color:var(--mut);margin:0 0 12px}
.lp58 .show ul{margin:0;padding:0;list-style:none}
.lp58 .show li{padding:5px 0;padding-inline-start:26px;position:relative;color:#334155;font-size:15px}
.lp58 .show li::before{content:"✓";position:absolute;inset-inline-start:0;top:5px;color:var(--pri);font-weight:900}
.lp58 .frame{border-radius:14px;border:1px solid var(--line);background:#fff;box-shadow:0 22px 50px rgba(15,23,42,.12);overflow:hidden}
.lp58 .phones{display:flex;gap:16px;justify-content:center}
.lp58 .phones .phone{position:static;width:min(46%,210px);box-shadow:0 20px 44px rgba(15,23,42,.25)}
.lp58 .who{display:grid;grid-template-columns:repeat(auto-fit,minmax(165px,1fr));gap:12px}
.lp58 .dl{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px;margin-top:22px}
.lp58 .dl div{border-radius:14px;padding:16px;background:linear-gradient(160deg,#eff6ff,#f5f3ff);border:1px solid #dbeafe}
.lp58 .dl b{display:block;color:var(--n1);margin-bottom:2px}
.lp58 .dl span{color:var(--mut);font-size:14px}
.lp58 .ph{background:linear-gradient(150deg,var(--n0) 0%,var(--n2) 60%,var(--vio) 100%);color:#fff;padding-block:clamp(30px,5vw,58px)}
.lp58 .ph h1{font-size:clamp(26px,3.4vw,40px);margin:8px 0 8px}
.lp58 .ph p{color:#dbe4f5;margin:0;max-width:720px;font-size:16.5px}
.lp58 .crumb{font-size:13.5px;color:#c7d2fe}.lp58 .crumb a{color:#fff;text-decoration:none;font-weight:700}
.lp58 .more{text-align:center;margin-top:26px}
.lp58 .sub{color:var(--n1);font-size:20px;margin:34px 0 0}
.lp58 .cta{background:linear-gradient(150deg,var(--n0) 0%,var(--n2) 60%,var(--vio) 100%);color:#fff}
.lp58 .cta .w{display:flex;flex-wrap:wrap;gap:20px;align-items:center;justify-content:space-between;padding-block:clamp(34px,5vw,54px)}
.lp58 .cta h2{color:#fff;margin:0 0 4px}.lp58 .cta p{margin:0;color:#dbe4f5}
.lp58 .reqg{display:grid;grid-template-columns:minmax(0,.85fr) minmax(0,1.15fr);gap:clamp(24px,4vw,56px);align-items:start}
.lp58 .reqg h3{color:var(--n1);margin:0 0 10px;font-size:20px}
.lp58 .next{margin:0;padding-inline-start:20px;color:#334155}.lp58 .next li{padding:4px 0}
.lp58 .reqg .contact a{background:#fff;border-color:var(--line);color:var(--n1)}
.lp58 .reqg form.card,.lp58 .reqg .done{box-shadow:0 20px 50px rgba(15,23,42,.12);border:1px solid var(--line)}
.lp58 .faq{max-width:820px;margin-inline:auto;display:grid;gap:10px}
.lp58 details{background:#fff;border:1px solid var(--line);border-radius:14px;padding:0 18px}
.lp58 summary{cursor:pointer;list-style:none;padding:15px 0;font-weight:800;color:var(--n1);display:flex;align-items:center;gap:10px}
.lp58 summary::-webkit-details-marker{display:none}
.lp58 summary::after{content:"+";margin-inline-start:auto;font-size:22px;color:var(--pri);line-height:1}
.lp58 details[open] summary::after{content:"−"}
.lp58 details p{margin:0 0 16px;color:var(--mut)}
/* request form */
.lp58 .req{background:linear-gradient(150deg,var(--n0) 0%,var(--n2) 60%,var(--vio) 100%);color:#fff}
.lp58 .req .w{display:grid;grid-template-columns:minmax(0,.9fr) minmax(0,1.1fr);gap:clamp(24px,4vw,56px);align-items:start}
.lp58 .req h2{color:#fff}
.lp58 .req .intro p{color:#dbe4f5}
.lp58 .contact{display:grid;gap:10px;margin-top:22px}
.lp58 .contact a{display:flex;align-items:center;gap:12px;text-decoration:none;background:rgba(255,255,255,.08);border:1px solid rgba(255,255,255,.18);border-radius:12px;padding:12px 14px;font-weight:700}
.lp58 .contact a span{font-size:20px}
.lp58 .contact a bdi{direction:ltr;unicode-bidi:isolate}
.lp58 form.card,.lp58 .done{background:#fff;color:var(--ink);border-radius:18px;padding:clamp(18px,3vw,28px);box-shadow:0 30px 70px rgba(2,6,23,.4)}
.lp58 .row{display:grid;grid-template-columns:1fr 1fr;gap:12px}
.lp58 label{display:block;font-weight:700;font-size:14px;margin:0 0 4px;color:#334155}
.lp58 label i{font-style:normal;color:#dc2626}
.lp58 .fld{margin-bottom:12px}
.lp58 .fld input,.lp58 .fld textarea{width:100%;border:1.5px solid #d6dee9;border-radius:11px;padding:10px 12px;background:#f8fafc;color:var(--ink);outline:none}
.lp58 .fld input:focus,.lp58 .fld textarea:focus{border-color:var(--pri);background:#fff;box-shadow:0 0 0 4px rgba(37,99,235,.12)}
.lp58 .fld textarea{min-height:92px;resize:vertical}
.lp58 .hp{position:absolute;inset-inline-start:-9999px;width:1px;height:1px;overflow:hidden}
.lp58 .msg{margin-top:10px;font-weight:700;font-size:14px}.lp58 .msg.bad{color:#dc2626}
.lp58 .note{color:var(--mut);font-size:12.5px;margin-top:10px}
.lp58 .done{text-align:center}
.lp58 .done .big{font-size:46px;line-height:1}
.lp58 .done h3{color:var(--n1);margin:10px 0 6px;font-size:22px}
.lp58 .done p{color:var(--mut);margin:0 0 16px}
.lp58 .done .ctas{justify-content:center}
.lp58 footer{background:var(--n0);color:#94a3b8;font-size:14px}
.lp58 footer .w{display:flex;flex-wrap:wrap;gap:10px 20px;align-items:center;padding-block:22px}
.lp58 footer a{color:#cbd5e1;text-decoration:none;font-weight:700}
.lp58 footer .sp{margin-inline-start:auto}
@media (max-width:980px){.lp58 .steps{grid-template-columns:repeat(2,minmax(0,1fr))}.lp58 .steps li:last-child{grid-column:1/-1}}
@media (max-width:900px){
 .lp58 .hero .w,.lp58 .show,.lp58 .req .w,.lp58 .reqg{grid-template-columns:minmax(0,1fr)}
 .lp58 .show.rev>.txt{order:0}
 .lp58 .shot{margin:8px 26px 34px 0}
 [dir=ltr] .lp58 .shot{margin:8px 0 34px 26px}
 .lp58 .bar .w{flex-wrap:wrap;height:auto;row-gap:0;padding-top:10px}
 .lp58 .bar .btn.out{margin-inline-start:auto}
 .lp58 .nav{order:3;flex:0 0 calc(100% + 2 * clamp(16px,3vw,32px));margin-inline:calc(-1 * clamp(16px,3vw,32px));margin-top:8px;padding:8px clamp(16px,3vw,32px) 10px;gap:8px;overflow-x:auto;scrollbar-width:none;-webkit-overflow-scrolling:touch;border-top:1px solid var(--line);scroll-padding-inline:16px;
   -webkit-mask-image:linear-gradient(to left,#000 calc(100% - 28px),transparent);mask-image:linear-gradient(to left,#000 calc(100% - 28px),transparent)}
 .lp58 .nav::-webkit-scrollbar{display:none}
 .lp58 .nav a{flex-shrink:0;padding:8px 14px;border-radius:999px;background:#f1f5f9;border:1px solid var(--line);font-size:14px}
 .lp58 .nav a.on{background:linear-gradient(135deg,var(--sky),var(--pri) 55%,var(--pur));color:#fff;border-color:transparent;box-shadow:0 6px 14px rgba(37,99,235,.25)}
 .lp58 .nav .mo{display:block;color:var(--pri);background:#eef2ff;border-color:#c7d2fe}
 .lp58 .nav .mo.on{color:#fff}
 .lp58 .bar .btn.pri{display:none}
}
@media (max-width:560px){.lp58 .row{grid-template-columns:minmax(0,1fr)}.lp58 .steps{grid-template-columns:minmax(0,1fr)}.lp58 .bar .btn.out{padding:8px 12px;font-size:13px}.lp58 .brand img{height:32px}.lp58 .ctas .btn{flex:1 1 100%}}
@media (prefers-reduced-motion:reduce){.lp58 *{transition:none!important}}
/* NV60 — layout of the home page and the sub-pages */
.lp58 main{animation:lp58in .35s ease both}
@keyframes lp58in{from{opacity:0;transform:translateY(6px)}to{opacity:1;transform:none}}
.lp58 .float{position:absolute;z-index:2;background:#fff;color:var(--ink);border-radius:14px;padding:10px 14px;box-shadow:0 18px 40px rgba(2,6,23,.35);display:grid;gap:0;line-height:1.5;animation:lp58f 5s ease-in-out infinite}
.lp58 .float b{font-size:14px;color:var(--n1)}.lp58 .float small{font-size:12px;color:var(--mut)}
.lp58 .float.f1{top:-18px;inset-inline-end:18px}.lp58 .float.f1 b{color:#15803d}
.lp58 .float.f2{bottom:28px;inset-inline-end:-14px;animation-delay:-2.5s}
@keyframes lp58f{0%,100%{transform:translateY(0)}50%{transform:translateY(-6px)}}
.lp58 .vs{display:grid;grid-template-columns:1fr 1fr;gap:18px;max-width:980px;margin-inline:auto}
.lp58 .vs .col{border-radius:18px;padding:24px 24px 18px;border:1px solid var(--line);background:#fff}
.lp58 .vs h3{margin:0 0 12px;font-size:19px;font-weight:800}
.lp58 .vs ul{list-style:none;margin:0;padding:0}
.lp58 .vs li{position:relative;padding:10px 0;padding-inline-start:32px;border-top:1px dashed var(--line);font-size:15.5px}
.lp58 .vs li:first-child{border-top:0}
.lp58 .vs li::before{position:absolute;inset-inline-start:0;top:10px;width:22px;height:22px;border-radius:50%;display:grid;place-items:center;font-size:12px;font-weight:900}
.lp58 .vs .old{background:#fbfcfe}.lp58 .vs .old h3{color:#64748b}.lp58 .vs .old li{color:#64748b}.lp58 .vs .old li::before{content:"✕";background:#fee2e2;color:#dc2626}
.lp58 .vs .new{border:0;background:linear-gradient(160deg,#eff6ff,#f5f3ff);box-shadow:0 0 0 2px #c7d2fe inset,0 20px 44px rgba(37,99,235,.12)}.lp58 .vs .new h3{color:var(--pri)}.lp58 .vs .new li{color:var(--n1);font-weight:700}.lp58 .vs .new li::before{content:"✓";background:linear-gradient(135deg,var(--pri),var(--pur));color:#fff}
.lp58 .explore{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:14px}
.lp58 .ex{position:relative;display:flex;flex-direction:column;gap:4px;padding:22px 20px 44px;border-radius:18px;background:#fff;border:1px solid var(--line);text-decoration:none;transition:transform .2s,box-shadow .2s,border-color .2s}
.lp58 .ex:hover{transform:translateY(-3px);box-shadow:0 18px 40px rgba(15,23,42,.1);border-color:#c7d2fe}
.lp58 .ex .ei{width:48px;height:48px;border-radius:14px;display:grid;place-items:center;font-size:24px;background:#eef4ff;margin-bottom:8px}
.lp58 .ex b{font-size:17.5px;color:var(--n1)}.lp58 .ex small{font-size:14px;color:var(--mut);line-height:1.6}
.lp58 .ex i{position:absolute;bottom:14px;inset-inline-end:20px;font-style:normal;font-weight:900;color:var(--pri);transition:transform .2s}
.lp58 .ex:hover i{transform:translateX(-4px)}
.lp58 .ph .w{display:flex;align-items:center;gap:24px}.lp58 .ph .w>div{flex:1}
.lp58 .phi{font-size:clamp(46px,7vw,86px);line-height:1;width:clamp(84px,11vw,140px);height:clamp(84px,11vw,140px);display:grid;place-items:center;border-radius:28px;background:rgba(255,255,255,.08);border:1px solid rgba(255,255,255,.18);flex-shrink:0}
.lp58 .fg+.fg{margin-top:clamp(36px,5vw,56px)}
.lp58 .fgh{display:flex;align-items:center;gap:14px;margin-bottom:16px}
.lp58 .fgh>span{width:52px;height:52px;border-radius:16px;display:grid;place-items:center;font-size:26px;background:linear-gradient(135deg,var(--sky),var(--pur));box-shadow:0 10px 22px rgba(37,99,235,.25)}
.lp58 .fgh h2{margin:0;font-size:clamp(20px,2.3vw,25px)}.lp58 .fgh p{margin:0;color:var(--mut)}
.lp58 .fg .grid{grid-template-columns:repeat(auto-fit,minmax(250px,1fr))}
.lp58 .fg .f{display:flex;gap:14px;align-items:flex-start}
.lp58 .fg .f .ic{flex-shrink:0;margin:0}
.lp58 .steps.tl{display:block;max-width:860px;margin-inline:auto;position:relative}
.lp58 .steps.tl::after{content:"";position:absolute;top:28px;bottom:28px;inset-inline-start:27px;width:2px;background:linear-gradient(var(--sky),var(--pur));opacity:.35}
.lp58 .steps.tl li{display:flex;gap:18px;align-items:flex-start;background:none;border:0;padding:0 0 22px;position:relative;z-index:1}
.lp58 .steps.tl li::before{display:none}
.lp58 .steps.tl .dot{width:56px;height:56px;flex-shrink:0;border-radius:16px;display:grid;place-items:center;font-size:25px;background:#fff;border:2px solid #c7d2fe;box-shadow:0 8px 20px rgba(37,99,235,.12);position:relative}
.lp58 .steps.tl .dot::after{content:counter(st);position:absolute;top:-8px;inset-inline-end:-8px;width:22px;height:22px;border-radius:50%;background:linear-gradient(135deg,var(--pri),var(--pur));color:#fff;font-size:12px;font-weight:800;display:grid;place-items:center}
.lp58 .steps.tl .bx{flex:1;background:#fff;border:1px solid var(--line);border-radius:16px;padding:16px 20px}
.lp58 .steps.tl .tt{display:flex;align-items:center;gap:10px;flex-wrap:wrap;margin-bottom:4px}
.lp58 .steps.tl .tt b{font-size:18px;margin:0}
.lp58 .who-t{font-size:12.5px;font-weight:800;color:var(--pri);background:#eef2ff;border-radius:999px;padding:2px 10px}
.lp58 .steps.tl .bx>span{color:var(--mut);font-size:15px}
.lp58 .tag{display:inline-block;font-size:13px;font-weight:800;color:var(--pri);background:#eef2ff;border-radius:999px;padding:4px 12px;margin-bottom:10px}
.lp58 .frame .dots{display:flex;gap:5px;padding:9px 12px;border-bottom:1px solid var(--line)}.lp58 .frame .dots i{width:8px;height:8px;border-radius:50%;background:#cbd5e1}
.lp58 .who{grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:14px}
.lp58 .who article{background:#fff;border:1px solid var(--line);border-radius:18px;padding:22px 20px;transition:transform .2s,box-shadow .2s}
.lp58 .who article:hover{transform:translateY(-2px);box-shadow:0 16px 36px rgba(15,23,42,.08)}
.lp58 .who .wi{font-size:30px;display:block;margin-bottom:8px}
.lp58 .who h3{margin:0 0 4px;font-size:17px;color:var(--n1)}.lp58 .who p{margin:0;color:var(--mut);font-size:14.5px}
.lp58 .dlw{margin-top:clamp(40px,6vw,64px);border-radius:22px;padding:clamp(22px,3vw,34px);background:linear-gradient(150deg,var(--n0),var(--n2) 60%,var(--vio));color:#fff}
.lp58 .dlw h2{color:#fff;font-size:clamp(20px,2.3vw,26px);margin:0 0 16px}
.lp58 .dlw .dl{margin:0}
.lp58 .dlw .dl div{background:rgba(255,255,255,.08);border:1px solid rgba(255,255,255,.16);display:grid;gap:2px}
.lp58 .dlw .dl span{font-size:24px}.lp58 .dlw .dl b{color:#fff}.lp58 .dlw .dl small{color:#c7d2fe;font-size:14px}
.lp58 .faqg{display:grid;grid-template-columns:minmax(0,1fr) 300px;gap:24px;align-items:start}
.lp58 .faqg .faq{max-width:none;margin:0}
.lp58 .ask{position:sticky;top:90px;background:linear-gradient(160deg,#eff6ff,#f5f3ff);border:1px solid #c7d2fe;border-radius:18px;padding:22px;display:grid;gap:10px}
.lp58 .ask>span{font-size:32px}.lp58 .ask h3{margin:0;color:var(--n1)}.lp58 .ask p{margin:0;color:var(--mut);font-size:14.5px}
.lp58 .next{list-style:none;padding:0;counter-reset:nx}.lp58 .next li{counter-increment:nx;position:relative;padding:8px 0;padding-inline-start:40px}
.lp58 .next li::before{content:counter(nx);position:absolute;inset-inline-start:0;top:8px;width:28px;height:28px;border-radius:9px;display:grid;place-items:center;background:linear-gradient(135deg,var(--pri),var(--pur));color:#fff;font-weight:800;font-size:13px}
.lp58 footer .w{display:grid;grid-template-columns:auto 1fr auto;gap:12px 28px;align-items:center;padding-block:28px}
.lp58 .fb{display:flex;align-items:center;gap:10px}.lp58 .fl{height:28px;width:auto;background:#fff;border-radius:8px;padding:3px 8px}
.lp58 .fn{display:flex;flex-wrap:wrap;gap:6px 18px;justify-content:center}
@media (max-width:900px){.lp58 .vs,.lp58 .faqg{grid-template-columns:minmax(0,1fr)}.lp58 .ask{position:static}.lp58 .float.f2{inset-inline-end:6px}.lp58 .phi{display:none}.lp58 footer .w{grid-template-columns:minmax(0,1fr);text-align:center}.lp58 .fb{justify-content:center}}
@media (max-width:560px){.lp58 .float{display:none}.lp58 .steps.tl::after{inset-inline-start:21px}.lp58 .steps.tl .dot{width:44px;height:44px;font-size:20px}.lp58 .steps.tl li{gap:12px}}
@media (min-width:901px){.lp58 .who{grid-template-columns:repeat(3,minmax(0,1fr))}}
@media (max-width:560px){.lp58 .explore{grid-template-columns:repeat(2,minmax(0,1fr));gap:10px}.lp58 .ex{padding:16px 14px 38px}.lp58 .ex b{font-size:16px}.lp58 .ex small{font-size:13px}}
@media (prefers-reduced-motion:reduce){.lp58 main,.lp58 .float{animation:none}}
/* NV62 — sign-in page: the product image in place of the drawn hero */
.sx-hero.sx-hero62{padding:0;max-width:640px;text-align:center}
.sx-hero62 img{display:block;width:100%;height:auto;max-height:calc(100svh - 140px);object-fit:contain;margin-inline:auto;
  -webkit-mask-image:linear-gradient(to bottom,transparent,#000 7%,#000 93%,transparent),linear-gradient(to right,transparent,#000 7%,#000 93%,transparent);-webkit-mask-composite:source-in;
  mask-image:linear-gradient(to bottom,transparent,#000 7%,#000 93%,transparent),linear-gradient(to right,transparent,#000 7%,#000 93%,transparent);mask-composite:intersect}
@media (max-width:900px){.sx-hero62 img{max-width:440px;max-height:none}}
.lp58 .f .rk{display:grid;gap:6px;margin-top:8px}.lp58 .f .rk>span{display:block;background:#f8fafc;border:1px solid var(--line);border-radius:10px;padding:6px 10px;font-size:13.5px}.lp58 .f .rk b{display:block;color:var(--n1);font-size:14px}

.journey58-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:18px}
.journey58-grid article{display:flex;flex-direction:column;gap:12px;padding:24px;border:1px solid #dbe4f0;border-radius:18px;background:#fff;color:#172b4d;box-shadow:0 8px 24px #182a4b0c}
.journey58-grid article>span{font-size:32px}.journey58-grid h3{margin:0;font-size:22px}.journey58-grid p{flex:1;margin:0;line-height:1.8;color:#52647e}
.journey58-grid .btn{text-align:center;justify-content:center}.journey58-select{width:100%;padding:12px;border:1px solid #cbd5e1;border-radius:9px;background:white;color:#172b4d;font:inherit}
@media(max-width:800px){.journey58-grid{grid-template-columns:1fr}}
</style>
<script id="nv-nv58">
/* NV58 — the public front page of Solvix and the customers' requests.
   1) vHome58(): what a visitor who is not signed in sees at the site address (hash '' or #home) — only on the site's own
      connection (SOLVIX_CFG), never on a customer project opened through its own link (there '' stays the sign-in page);
      «دخول العملاء» opens #login. Product sections, then «اطلب عرضاً» → nv_lead_new(p) with the public key (migration 053),
      and a WhatsApp button that opens a chat with the number set in the settings (S.settings.contact.whatsapp).
   2) settings card «صفحة العملاء — بيانات التواصل» in «الإعدادات العامة» (system Admin): S.settings.contact {company, phone, whatsapp, email}.
   3) page «طلبات العملاء» #admin/leads (system Admin): nv_leads_list / nv_lead_set (status + note), new-requests badge in the sidebar. */
window.SCHEMA_EXPECT=(window.SCHEMA_EXPECT||[]).concat([{m:'053',name:'الصفحة الأمامية وطلبات العملاء'}]);
PAGE_META.leads=['bi-inbox','طلبات العرض والتجربة التي أرسلها الزوار من الصفحة الأمامية للموقع'];
const LP58_IMG={login:'__LP58_LOGIN__',prod:'__LP58_PROD__',home:'__LP58_HOME__',ai:'__LP58_AI__',bmap:'__LP58_BMAP__'};
function land58On(){try{return !!(Cloud.on&&Cloud.cfg()&&Cloud.cfg().url===SOLVIX_CFG.url)}catch(e){return false}}
function contact58(){const c=S.settings.contact||{};return {company:String(c.company||'').trim(),phone:String(c.phone||'').trim(),whatsapp:String(c.whatsapp||'').replace(/[^0-9]/g,''),email:String(c.email||'').trim()}}
function wa58(text){const n=contact58().whatsapp;return n?`https://wa.me/${n}${text?'?text='+encodeURIComponent(text):''}`:''}
const LP58_F=[['🗂️','دليل أصول من أربعة مستويات','فئة ← مستوى ثانٍ ← مستوى ثالث ← وصف موحّد برمز من 12 رقماً وعلامة «أصل حرج». يُستورد من Excel ويُعتمد مرة واحدة.'],
 ['📸','توثيق مصوّر من الموقع','صورة الأصل في مكانه وصورة لوحة البيانات، يُطبع عليها الوقت والمبنى والغرفة والموقع، مع التحقق من المسافة عن المبنى.'],
 ['🏷️','رقم دائم وملصق QR','لكل أصل رقم لا يتكرر، وملصق QR وباركود يُطبع من الجوال أو المكتب، ثم يؤكَّد لصقه بصورة يقرأ النظام رمزها.'],
 ['🤖','مساعدك الذكي','صوّر الأصل فيقترح النوع والشركة والموديل والرقم التسلسلي من لوحة البيانات، واسأله عن المنصة أو عن أرقام عملك.'],
 ['📶','يعمل بلا إنترنت','نزّل بيانات المبنى قبل الدخول للمواقع المغلقة والأقبية، واجرد بلا شبكة، وتُرسل البيانات والصور عند عودة الاتصال.'],
 ['📡','متابعة مباشرة للفرق','من يعمل الآن وأين، إنتاج كل مُقيِّم مقابل الهدف اليومي، والغرف المكتملة، والتنبيه عند التوقف.'],
 ['✅','مراجعة واعتماد','مراجعة الصور وإرجاع الأصل بملاحظة، مسار اعتماد للمبنى، وكشف الأرقام التسلسلية المكررة وجودة البيانات.'],
 ['🚧','سجل تعذّر الوصول','غرفة مغلقة أو أصل يتعذر الوصول إليه أو ملصق لا يلتصق: يُسجَّل بسببه وصورته بدل أن يضيع من الحصر.'],
 ['📊','تقارير جاهزة للتسليم','ثلاثة أنواع تغطي كل احتياج:<span class="rk"><span><b>📌 تقارير ثابتة</b>Excel كامل بالصور ورموز QR، تقرير PDF لكل مبنى، وملف صور منظّم.</span><span><b>🧩 تقارير متغيرة حسب طلب العميل</b>يختار النطاق والمنطقة والفئة والحالة والمُقيِّم، فيُبنى التقرير بما يحتاجه.</span><span><b>📈 لوحة تحكم Dashboard</b>مؤشرات مباشرة وتحليل حسب المدينة والفئة والحالة.</span></span>'],
 ['🔐','بيانات كل عميل منفصلة','قاعدة بيانات مستقلة لكل عميل، صلاحيات لكل مستخدم، وسجل تدقيق لكل تعديل بعد الإرسال.']];
const LP58_Q=[['هل نحتاج أجهزة خاصة؟','لا. المُقيِّم يعمل من جواله عبر المتصفح، والإدارة من أي حاسب. طباعة الملصقات من أي طابعة ملصقات أو ورق A4.'],
 ['هل تعمل المنصة في المواقع التي لا يتوفر فيها إنترنت؟','نعم. تُنزَّل بيانات المبنى مسبقاً، ويُحفظ كل ما يُسجَّل على الجهاز ثم يُرسل تلقائياً عند عودة الاتصال.'],
 ['هل يمكن استخدام دليل الأصول الخاص بنا؟','نعم. يُستورد الدليل من Excel بالمستويات الأربعة والرموز، ويمكن تعديل نموذج بيانات المباني بالحقول التي تحتاجها.'],
 ['من يرى بياناتنا؟','لكل عميل قاعدة بيانات مستقلة، ولكل مستخدم صلاحيات محددة، وكل تعديل بعد الإرسال يُسجَّل باسم صاحبه ووقته.'],
 ['ما الذي نستلمه في النهاية؟','ملف Excel بكل البيانات والصور ورموز QR، وتقرير لكل مبنى، والصور مرتبة حسب المبنى ورقم الأصل، وسجل الاستثناءات.'],
 ['كيف نبدأ؟','أرسل طلب العرض في هذه الصفحة، وسنتواصل معك لعرض المنصة على بياناتك وتحديد الباقة المناسبة لعدد المباني والمستخدمين.']];
/* each tab is its own page with its own address: #home (or the bare address), #home/features, #home/how, #home/tour, #home/who, #home/faq, #home/request */
const LP58_P=[['','الرئيسية'],['features','المميزات'],['how','كيف يعمل'],['tour','جولة في المنصة'],['who','لمن'],['faq','الأسئلة الشائعة'],['request','اطلب عرضاً']];
const LP58_H={features:['المميزات','كل ما يحتاجه مشروع حصر الأصول في مكان واحد','من تجهيز الدليل حتى تسليم التقرير النهائي، بدون جداول متفرقة وصور ضائعة في الجوالات.'],
 how:['كيف يعمل','خمس خطوات من المبنى إلى التقرير','نفس المسار في كل مبنى، فيبقى العمل منظماً مهما كبر المشروع.'],
 tour:['جولة في المنصة','تطبيق للميدان ولوحة للإدارة','صور حقيقية من المنصة كما يستخدمها المُقيِّمون والإدارة.'],
 who:['لمن','لكل جهة تدير مباني وأصولاً كثيرة','من مشروع حصر لعدد محدود من المباني إلى آلاف المواقع في عدة مدن.'],
 faq:['الأسئلة الشائعة','أسئلة تصلنا كثيراً','إن لم تجد إجابة سؤالك فاطلب عرضاً وسنجيبك مباشرة.'],
 request:['اطلب عرضاً','اطلب عرضاً مباشراً للمنصة','اترك بياناتك وسنتواصل معك لعرض المنصة على مثال من مبانيك واقتراح الباقة المناسبة.']};
const href58=k=>k?'#home/'+k:'#home';
/* NV60: every page has its own content — the home page no longer repeats the sub-pages (hero, «قبل / بعد», «استكشف المنصة» cards, call to action). */
const LP58_IC={features:'✨',how:'🧭',tour:'🖥️',who:'🏢',faq:'💬',request:'📝'};
const LP58_T={features:'عشر مميزات للميدان والمتابعة والتسليم',how:'خمس خطوات من تجهيز المشروع حتى التسليم',tour:'صور حقيقية من تطبيق المُقيِّم ولوحة الإدارة والمساعد الذكي',who:'الجهات التي صُممت لها المنصة وما تستلمه في النهاية',faq:'الأجهزة، العمل بلا إنترنت، دليل الأصول، والبيانات'};
const LP58_G=[['📱','في الميدان','ما يستخدمه المُقيِّم من جواله',[1,2,4,3]],['📈','المتابعة والجودة','ما تتابع به الإدارة العمل يومياً',[5,6,7]],['📦','البيانات والتسليم','ما يضمن بيانات صحيحة وتقارير جاهزة',[0,8,9]]];
const LP58_S2=[['⚙️','تجهيز المشروع','الإدارة','تُستورد المباني ودليل الأصول وأسماء الغرف والمُقيِّمون من Excel، وتُحدَّد الصلاحيات والهدف اليومي لكل مُقيِّم.'],
 ['📸','الحصر في الميدان','المُقيِّم','يختار المُقيِّم المبنى والدور والغرفة، ويسجّل كل أصل بصورته ولوحة بياناته — حتى في المواقع التي لا يتوفر فيها إنترنت.'],
 ['🏷️','الملصق','المُقيِّم','يُطبع ملصق QR برقم الأصل الدائم، ثم يُلصق ويُصوَّر ليتأكد النظام أنه الملصق الصحيح لهذا الأصل.'],
 ['✅','المراجعة والاعتماد','الإدارة','تراجع الإدارة الصور والبيانات، فتعتمد أو تعيد الأصل للمُقيِّم بملاحظة، وتتابع إنتاج كل مُقيِّم وكل غرفة يومياً.'],
 ['📦','التسليم','الإدارة','تُصدَّر البيانات في Excel كامل بالصور ورموز QR، مع تقرير PDF لكل مبنى وملف صور مرتب حسب المبنى ورقم الأصل.']];
const LP58_W2=[['🏫','المدارس والجهات التعليمية','حصر أصول مئات المدارس في عدة مدن بفرق ميدانية تعمل بالتوازي.'],['🏥','المستشفيات والمراكز الصحية','توثيق الأجهزة والأثاث في كل قسم مع تمييز الأصول الحرجة.'],
 ['🎓','الجامعات والمجمعات','مبانٍ متعددة الأدوار والقاعات، مع خريطة لكل مبنى ونسبة إنجاز كل غرفة.'],['🏛️','الجهات الحكومية','سجل أصول موحد بأرقام دائمة وسجل تدقيق لكل تعديل.'],
 ['🏢','الشركات والمحافظ العقارية','معرفة ما في كل عقار وحالته وقيمته التقديرية.'],['🛠️','شركات التشغيل والصيانة','استلام المواقع وبناء سجل الأصول قبل بدء عقود الصيانة.']];
const LP58_VS=[['جداول Excel متفرقة لكل فريق','قاعدة واحدة يسجّل فيها الجميع'],['صور في جوالات المُقيِّمين بلا ربط بالأصل','كل صورة مرتبطة بأصلها ومبناها وغرفتها'],
 ['أرقام مكررة أو مفقودة','رقم دائم وملصق QR لكل أصل'],['لا تعرف الإنجاز إلا في نهاية الأسبوع','إنتاج كل مُقيِّم وكل غرفة أولاً بأول'],['تجميع التقرير يدوياً يستغرق أياماً','التقرير جاهز من المنصة بضغطة']];
function sec58(k){const c=contact58(),ph=c.phone.replace(/[^0-9+]/g,'');
  const feat=([i,t,d])=>`<article class="f"><div class="ic" aria-hidden="true">${i}</div><div><h3>${t}</h3><p>${d}</p></div></article>`;
  if(k==='features')return LP58_G.map(([i,t,d,ix])=>`<div class="fg"><div class="fgh"><span aria-hidden="true">${i}</span><div><h2>${t}</h2><p>${d}</p></div></div><div class="grid">${ix.map(n=>feat(LP58_F[n])).join('')}</div></div>`).join('');
  if(k==='how')return `<ol class="steps tl">${LP58_S2.map(([i,t,w,d])=>`<li><div class="dot" aria-hidden="true">${i}</div><div class="bx"><div class="tt"><b>${t}</b><span class="who-t">${w}</span></div><span>${d}</span></div></li>`).join('')}</ol>`;
  if(k==='tour'){const tag=(t)=>`<span class="tag">${t}</span>`;
    return `<div class="show"><div class="txt">${tag('📱 تطبيق الميدان — من الجوال')}<h3>تطبيق المُقيِّم</h3><p>صفحة رئيسية تعرض إنتاج اليوم وما يحتاج إجراء، وخريطة للمبنى بالأدوار والغرف ونسبة إنجاز كل غرفة.</p>
     <ul><li>اختيار المبنى والغرفة ثم تسجيل الأصل بصورته</li><li>مسح ملصق QR لفتح بطاقة الأصل مباشرة</li><li>طباعة الملصق وتأكيد لصقه بصورة</li><li>العمل بلا إنترنت والإرسال لاحقاً</li></ul></div>
    <div class="phones"><div class="phone"><img src="${LP58_IMG.home}" alt="تطبيق المُقيِّم — الرئيسية" loading="lazy" width="420" height="909"></div><div class="phone"><img src="${LP58_IMG.bmap}" alt="تطبيق المُقيِّم — خريطة المبنى والغرف" loading="lazy" width="420" height="909"></div></div></div>
   <div class="show rev"><div class="txt">${tag('🖥️ لوحة الإدارة — من الحاسب')}<h3>لوحة الإدارة</h3><p>إنتاج كل مُقيِّم يومياً مقابل الهدف، الغرف المكتملة، الملصقات المؤكدة، والنواقص وتعذّر الوصول — مع تصدير Excel بضغطة.</p>
     <ul><li>لوحة تحكم وتحليل حسب المدينة والفئة والحالة</li><li>مراجعة الصور واعتماد كل مبنى</li><li>متابعة مباشرة لمكان كل مُقيِّم وآخر نشاط</li><li>تقرير PDF شامل لكل مبنى</li></ul></div>
    <div class="frame"><div class="dots"><i></i><i></i><i></i></div><img src="${LP58_IMG.prod}" alt="الإنتاج اليومي والغرف" loading="lazy" width="1100" height="688"></div></div>
   <div class="show"><div class="txt">${tag('🤖 الذكاء الاصطناعي')}<h3>مساعدك الذكي</h3><p>صوّر الأصل ولوحة بياناته، فيملأ المساعد نوع الأصل والشركة المصنعة والموديل والسعة والرقم التسلسلي، ويبقى القرار للمُقيِّم قبل الحفظ.</p>
     <ul><li>يقترح النوع من دليل أصولك نفسه</li><li>يجيب عن أسئلة طريقة العمل وأرقامك اليومية</li><li>حد يومي للاستخدام تتحكم فيه الإدارة</li></ul></div>
    <div class="frame"><img src="${LP58_IMG.ai}" alt="مساعدك الذكي يملأ بيانات الأصل من الصورة" loading="lazy" width="1000" height="707"></div></div>`}
  if(k==='who')return `<div class="who">${LP58_W2.map(([i,t,d])=>`<article><span class="wi" aria-hidden="true">${i}</span><h3>${t}</h3><p>${d}</p></article>`).join('')}</div>
   <div class="dlw"><h2>ما الذي تستلمه في نهاية المشروع</h2><div class="dl">${[['📊','Excel كامل','كل البيانات مع الصور ورموز QR'],['📄','تقرير لكل مبنى','PDF بالملخص والأصول والصور'],['🗂️','صور منظمة','حسب المبنى ورقم الأصل'],['🚧','سجل تعذّر الوصول','ما تعذر حصره وسببه']].map(([i,t,d])=>`<div><span aria-hidden="true">${i}</span><b>${t}</b><small>${d}</small></div>`).join('')}</div></div>`;
  if(k==='faq'){const w=wa58('مرحباً، لدي سؤال عن منصة '+appName()+'.');
    return `<div class="faqg"><div class="faq">${LP58_Q.map(([q,a])=>`<details><summary>${q}</summary><p>${a}</p></details>`).join('')}</div>
     <aside class="ask"><span aria-hidden="true">💬</span><h3>لم تجد إجابة سؤالك؟</h3><p>أرسل طلبك وسنجيبك مباشرة ونعرض لك المنصة على مثال من مبانيك.</p><a class="btn pri" href="#home/request">اطلب عرضاً</a>${w?`<a class="btn wa" href="${esc(w)}" target="_blank" rel="noopener">💬 واتساب</a>`:''}</aside></div>`}
  if(k==='request'){const links=[c.whatsapp?`<a href="${esc(wa58('مرحباً، أرغب في معرفة المزيد عن منصة '+appName()+' لحصر الأصول.'))}" target="_blank" rel="noopener" data-lp58-wa><span>💬</span>واتساب <bdi>+${esc(c.whatsapp)}</bdi></a>`:'',
     ph?`<a href="tel:${esc(ph)}"><span>📞</span>اتصل بنا <bdi>${esc(c.phone)}</bdi></a>`:'',c.email?`<a href="mailto:${esc(c.email)}"><span>✉️</span><bdi>${esc(c.email)}</bdi></a>`:''].join('');
    return `<div class="reqg"><div class="intro"><h3>ماذا يحدث بعد الإرسال؟</h3><ol class="next"><li><b>نراجع طلبك</b> ونتواصل معك على الجوال.</li><li><b>نعرض لك المنصة</b> على مثال من مبانيك.</li><li><b>نقترح الباقة</b> المناسبة لعدد الأصول والمستخدمين.</li></ol><div class="contact"><a href="#home/price?mode=rent">اختر اشتراكك والملحقات</a><a href="#home/price?mode=service">اختر خدمات الحصر والملحقات</a></div>
      ${links?`<div class="contact">${links}</div>`:''}</div><div id="lp58Box">${form58()}</div></div>`}
  return ''}
function cta58(){return `<section class="cta"><div class="w"><div><h2>جاهز تبدأ حصر أصولك؟</h2><p>اطلب عرضاً مباشراً وسنريك المنصة على مثال من مبانيك.</p></div><div class="ctas"><a class="btn pri" href="#home/request">اطلب عرضاً مباشراً</a><a class="btn ghost" href="#login">دخول العملاء</a></div></div></section>`}
const LEAD58_SOURCE={site:'استفسار عام','saas-trial':'طلب تجربة مجانية – 7 أيام','enterprise':'اجتماع المؤسسات'};
function lead58Source(){const s=qp().get('path');return Object.hasOwn(LEAD58_SOURCE,s)?s:'site'}
function journey58Paths(){return `<section class="s" id="journey58"><div class="w"><div class="hd"><h2>اختر طريقك للبدء مع Solvix</h2><p>ثلاثة مسارات حسب احتياجك — يمكنك الاطلاع على الأسعار قبل التواصل معنا.</p></div>
<div class="journey58-grid">
<article><span>🖥️</span><h3>اشترك في المنصة</h3><p>لفريقك الخاص: سجل الأصول، التطبيق الميداني، QR، التقارير والاعتمادات.</p><a class="btn pri" href="#home/price?mode=rent">احسب اشتراكك</a><a class="btn out" href="#home/demo">جرّب المنصة الآن</a><a class="btn out" href="#home/signup">ابدأ 7 أيام مجاناً</a><a class="btn out" href="#home/request?path=saas-trial">اطلب مساعدة في التفعيل</a></article>
<article><span>📋</span><h3>خدمة حصر الأصول</h3><p>ننفذ الحصر أو التحقق والمطابقة، ونجهز سجل الأصول والتقارير.</p><a class="btn pri" href="#home/price?mode=service">احسب تكلفة المشروع</a><a class="btn out" href="#home/projects">أنواع الحصر</a></article>
<article><span>🏢</span><h3>حلول المؤسسات</h3><p>للجهات متعددة المواقع والمشاريع والتكاملات والمتطلبات الخاصة.</p><a class="btn pri" href="#home/request?path=enterprise">اطلب اجتماعاً</a><a class="btn out" href="#home/price?mode=rent&amp;host=enterprise">خصص باقة المؤسسات والملحقات</a><a class="btn out" href="#home/tour">شاهد المنصة</a></article>
</div></div></section>`}
function home58(){return `<section class="hero"><div class="w"><div class="htxt">
    <span class="pill"><i></i>منصة حصر الأصول وتوثيقها</span>
    <h1>كل أصل في مبانيك… <em>مصوَّر ومرقَّم وموثَّق</em> من الميدان إلى التقرير</h1>
    <p class="lead">${esc(appName())} تجمع فرق الحصر والإدارة في منصة واحدة: المُقيِّم يسجّل الأصل بصورته وملصق QR من جواله — حتى بلا إنترنت — والإدارة تتابع وتعتمد وتستلم تقارير جاهزة لكل مبنى.</p>
    <div class="ctas"><button class="btn pri" type="button" onclick="document.getElementById('journey58').scrollIntoView({behavior:'smooth'})">اختر طريقة البدء</button><a class="btn ghost" href="#home/tour">شاهد المنصة</a></div></div>
   <div class="shot"><div class="lap"><div class="dots"><i></i><i></i><i></i></div><img src="${LP58_IMG.prod}" alt="لوحة الإنتاج اليومي في المنصة" width="1100" height="688"></div>
    <div class="phone"><img src="${LP58_IMG.home}" alt="الصفحة الرئيسية لتطبيق المُقيِّم" width="420" height="909"></div>
    <div class="float f1" aria-hidden="true"><b>✓ تم حفظ الأصل</b><small>رقم دائم · ملصق QR · صورتان</small></div>
    <div class="float f2" aria-hidden="true"><b>📶 بلا إنترنت</b><small>يُرسل تلقائياً عند عودة الاتصال</small></div></div></div></section>
  ${journey58Paths()}
  <section class="s"><div class="w"><div class="hd"><small>لماذا ${esc(appName())}</small><h2>من فوضى الجداول إلى سجل أصول موثوق</h2><p>الفرق بين حصر يعتمد على الجداول والصور المتفرقة، وحصر يُدار من منصة واحدة.</p></div>
   <div class="vs"><div class="col old"><h3>الحصر التقليدي</h3><ul>${LP58_VS.map(([a])=>`<li>${a}</li>`).join('')}</ul></div>
    <div class="col new"><h3>مع ${esc(appName())}</h3><ul>${LP58_VS.map(([,b])=>`<li>${b}</li>`).join('')}</ul></div></div></div></section>
  <section class="s alt"><div class="w"><div class="hd"><small>استكشف المنصة</small><h2>اختر ما تريد معرفته</h2><p>كل قسم في صفحة مستقلة.</p></div>
   <div class="explore">${LP58_P.filter(([k])=>k&&k!=='request').map(([k,l])=>`<a class="ex" href="${href58(k)}" data-ex="${k}"><span class="ei" aria-hidden="true">${LP58_IC[k]}</span><b>${l}</b><small>${LP58_T[k]}</small><i aria-hidden="true">←</i></a>`).join('')}</div></div></section>${cta58()}`}
function vHome58(sub){sub=LP58_H[sub]?sub:'';destroyCharts&&destroyCharts();setMode('auth');document.documentElement.lang='ar';document.documentElement.dir='rtl';document.documentElement.removeAttribute('data-bs-theme');
  document.body.className='lp58-body';app().className='';const H=LP58_H[sub];document.title=(H?H[0]+' — ':'')+appName()+(H?'':' — حصر الأصول وتوثيقها من الميدان إلى التقرير');
  const c=contact58();
  const nav=LP58_P.map(([k,l])=>`<a href="${href58(k)}" class="${k===sub?'on':''}${k==='request'?' mo':''}" ${k===sub?'aria-current="page"':''} data-lp58="${k||'home'}">${l}</a>`).join('');
  const body=!sub?home58():`<section class="ph"><div class="w"><div><nav class="crumb" aria-label="المسار"><a href="#home">الرئيسية</a> / <span>${H[0]}</span></nav><h1>${H[1]}</h1><p>${H[2]}</p></div><span class="phi" aria-hidden="true">${LP58_IC[sub]}</span></div></section>
  <section class="s"><div class="w">${sec58(sub)}</div></section>${sub==='request'?'':cta58()}`;
  app().innerHTML=`<div class="lp58" dir="rtl" data-page="${sub||'home'}">
  <header class="bar"><div class="w"><a class="brand" href="#home" aria-label="${esc(appName())}"><img src="${esc(NV_LOGO)}" alt="${esc(appName())}"></a>
   <nav class="nav" id="lp58Nav" aria-label="صفحات الموقع">${nav}</nav>
   <a class="btn pri" href="#home/request">اطلب عرضاً</a>
   <a class="btn out" href="#login" id="lp58Login">دخول العملاء</a></div></header>
  <main>${body}</main>
  <footer><div class="w"><div class="fb"><img src="${esc(NV_LOGO)}" alt="" class="fl"><span>منصة حصر الأصول وتوثيقها</span></div>
   <nav class="fn" aria-label="روابط">${LP58_P.filter(([k])=>k).map(([k,l])=>`<a href="${href58(k)}">${l}</a>`).join('')}<a href="#login">دخول العملاء</a></nav>
   <span class="cp">© ${new Date().getFullYear()} ${esc(c.company||appName())}</span></div></footer></div>`;
  /* phones: the tabs are a strip that scrolls sideways; bring the active tab into view */
  const nv=$('#lp58Nav'),on=nv.querySelector('a.on');if(on&&nv.scrollWidth>nv.clientWidth)nv.scrollLeft+=on.getBoundingClientRect().left+on.offsetWidth/2-(nv.getBoundingClientRect().left+nv.clientWidth/2);
  bind58();if(sub==='request'&&matchMedia('(min-width:900px)').matches){const n=$('#lp58Name');n&&n.focus({preventScroll:true})}}
function form58(){const fld=(id,l,o={})=>`<div class="fld"><label for="${id}">${l}${o.req?' <i>*</i>':''}</label>${o.area?`<textarea id="${id}" maxlength="2000" placeholder="${esc(o.ph||'')}"></textarea>`:`<input id="${id}" type="${o.type||'text'}" ${o.req?'required':''} ${o.mode?`inputmode="${o.mode}"`:''} ${o.max?`maxlength="${o.max}"`:''} ${o.min!=null?`min="${o.min}"`:''} autocomplete="${o.auto||'off'}" dir="${o.dir||'auto'}" placeholder="${esc(o.ph||'')}">`}</div>`;
  return `<form class="card" id="lp58Form" novalidate>
   <div class="fld"><label for="lp58Path">كيف تريد البدء؟</label><select id="lp58Path" class="journey58-select">${Object.entries(LEAD58_SOURCE).map(([k,l])=>`<option value="${k}" ${lead58Source()===k?'selected':''}>${l}</option>`).join('')}</select><small>التجربة المجانية: 7 أيام تبدأ عند تفعيل مساحة العميل، ويمكن لفريق Solvix تمديدها بموافقة المالك. إرسال الطلب لا يفعّل الحساب تلقائياً ولا يلزمك بالدفع.</small></div>
   <div class="row">${fld('lp58Name','الاسم',{req:1,max:120,auto:'name'})}${fld('lp58Company','الجهة / الشركة',{max:160,auto:'organization'})}</div>
   <div class="row">${fld('lp58Phone','رقم الجوال',{req:1,type:'tel',mode:'tel',max:20,auto:'tel',dir:'ltr',ph:'05xxxxxxxx'})}${fld('lp58Email','البريد الإلكتروني',{type:'email',max:160,auto:'email',dir:'ltr'})}</div>
   <div class="row">${fld('lp58City','المدينة',{max:80})}${fld('lp58Bld','عدد المباني (تقريباً)',{type:'number',mode:'numeric',min:0})}</div>
   ${fld('lp58Assets','عدد الأصول المتوقع (تقريباً، اختياري)',{type:'number',mode:'numeric',min:0})}
   ${fld('lp58Msg','ما الذي تحتاجه؟',{area:1,ph:'مثال: حصر أصول 40 مدرسة في مدينتين خلال 3 أشهر'})}
   <div class="hp" aria-hidden="true"><label for="lp58Web">Website</label><input id="lp58Web" tabindex="-1" autocomplete="off"></div>
   <button type="submit" class="btn pri" id="lp58Send" style="width:100%">إرسال الطلب</button>
   <div class="msg" id="lp58Msg2" role="status" aria-live="polite"></div>
   <div class="note">نستخدم بياناتك للتواصل معك بخصوص هذا الطلب فقط.</div></form>`}
function bind58(){const f=$('#lp58Form');if(!f)return;const msg=$('#lp58Msg2'),bad=t=>{msg.className='msg bad';msg.textContent=t};
  f.onsubmit=async e=>{e.preventDefault();const v=id=>($('#'+id).value||'').trim();
    const p={name:v('lp58Name'),company:v('lp58Company'),phone:v('lp58Phone'),email:v('lp58Email'),city:v('lp58City'),buildings:v('lp58Bld'),assets:v('lp58Assets'),message:v('lp58Msg'),website:v('lp58Web'),source:Object.hasOwn(LEAD58_SOURCE,v('lp58Path'))?v('lp58Path'):'site'};
    if(p.name.length<2){$('#lp58Name').focus();return bad('اكتب اسمك.')}
    const d=p.phone.replace(/[^0-9]/g,'');if(d.length<7||d.length>16){$('#lp58Phone').focus();return bad('اكتب رقم جوال صحيحاً.')}
    if((p.source==='saas-trial'&&!p.email)||(p.email&&!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(p.email))){$('#lp58Email').focus();return bad('البريد الإلكتروني غير صحيح.')}
    const btn=$('#lp58Send');btn.disabled=true;btn.textContent='جارٍ الإرسال…';msg.className='msg';msg.textContent='';
    let ok=false,err='';try{const c=await Cloud.sb();const r=await c.rpc('nv_lead_new',{p});if(r.error)throw new Error(r.error.message);ok=true;
      /* NV65: the server mails the new request once to the Admins + the contact e-mail */if(r.data&&r.data.id)c.functions.invoke('solvix-mail',{body:{kind:'lead',id:r.data.id}}).catch(()=>{})}catch(er){err=er.message||String(er)}
    if(ok)return done58(p);
    btn.disabled=false;btn.textContent='إرسال الطلب';
    if(/too many/.test(err))return bad('استلمنا طلبك من هذا الرقم اليوم، وسنتواصل معك قريباً.');
    if(/busy/.test(err))return bad('عدد الطلبات كبير الآن — أعد المحاولة بعد قليل.');
    if(/invalid email/.test(err))return bad('البريد الإلكتروني غير صحيح.');
    if(/phone/.test(err))return bad('اكتب رقم جوال صحيحاً.');
    const w=wa58(lead58Text(p));bad('تعذر إرسال الطلب الآن'+(w?' — يمكنك إرساله عبر واتساب.':'. تحقق من الاتصال وأعد المحاولة.'));
    if(w&&!$('#lp58WaFallback'))msg.insertAdjacentHTML('afterend',`<a class="btn wa" id="lp58WaFallback" style="width:100%;margin-top:10px" href="${esc(w)}" target="_blank" rel="noopener">💬 أرسل الطلب عبر واتساب</a>`)}}
function lead58Text(p){return ['مرحباً، '+(LEAD58_SOURCE[p.source]||LEAD58_SOURCE.site)+' — '+appName(),'الاسم: '+p.name,p.company&&'الجهة: '+p.company,'الجوال: '+p.phone,p.city&&'المدينة: '+p.city,p.buildings&&'عدد المباني: '+p.buildings,p.assets&&'عدد الأصول: '+p.assets,p.message&&'التفاصيل: '+p.message].filter(Boolean).join('\n')}
function done58(p){const w=wa58(lead58Text(p)),c=contact58();
  $('#lp58Box').innerHTML=`<div class="done" id="lp58Done"><div class="big" aria-hidden="true">✅</div><h3>شكراً ${esc(p.name)}، وصلنا طلبك</h3>
   <p>سنتواصل معك على <bdi dir="ltr">${esc(p.phone)}</bdi> في أقرب وقت.${w?' وإن أردت التواصل الآن فراسلنا على واتساب.':''}</p>
   <div class="ctas">${w?`<a class="btn wa" id="lp58Wa" href="${esc(w)}" target="_blank" rel="noopener">💬 تواصل عبر واتساب الآن</a>`:''}${c.email?`<a class="btn out" href="mailto:${esc(c.email)}">✉️ راسلنا بالبريد</a>`:''}<a class="btn out" href="#login">دخول العملاء</a></div></div>`}
/* settings card (system Admin): the contact details shown on the front page */
{const _vSettings58=vSettings;vSettings=function(){const h=location.hash;const r=_vSettings58.apply(this,arguments);
  if(location.hash!==h||!isSys()||!$('#aiCard')||$('#lp58Card'))return r;const c=contact58();
  $('#aiCard').insertAdjacentHTML('afterend',`<div class="mb-3 p-3 border rounded-3 bg-body-tertiary" id="lp58Card"><b class="d-block mb-1"><i class="bi bi-window me-1 text-primary"></i>الصفحة الأمامية للموقع — بيانات التواصل</b>
   <div class="form-text mt-0 mb-2">تظهر للزوار في الصفحة الأمامية (قبل تسجيل الدخول) مع نموذج «اطلب عرضاً». رقم واتساب يُكتب بالصيغة الدولية بلا أصفار في أوله (مثل 9665xxxxxxxx)، ويظهر بعده زر «تواصل عبر واتساب» بعد إرسال الطلب. الطلبات تصل إلى «طلبات العملاء».</div>
   <div class="row g-2"><div class="col-md-6"><label class="form-label small mb-0" for="lp58_company">الاسم الظاهر في أسفل الصفحة</label><input id="lp58_company" class="form-control form-control-sm" maxlength="80" value="${esc(c.company)}" placeholder="${esc(appName())}"></div>
    <div class="col-md-6"><label class="form-label small mb-0" for="lp58_wa">رقم واتساب</label><input id="lp58_wa" class="form-control form-control-sm" dir="ltr" inputmode="numeric" maxlength="16" value="${esc(c.whatsapp)}" placeholder="9665xxxxxxxx"></div>
    <div class="col-md-6"><label class="form-label small mb-0" for="lp58_phone">رقم الهاتف</label><input id="lp58_phone" class="form-control form-control-sm" dir="ltr" maxlength="24" value="${esc(c.phone)}"></div>
    <div class="col-md-6"><label class="form-label small mb-0" for="lp58_email">البريد الإلكتروني</label><input id="lp58_email" type="email" class="form-control form-control-sm" dir="ltr" maxlength="120" value="${esc(c.email)}"></div></div>
   <div class="mt-2 d-flex gap-2 flex-wrap"><a class="btn btn-sm btn-outline-primary" href="#home" target="_blank" rel="noopener"><i class="bi bi-box-arrow-up-left me-1"></i>معاينة الصفحة الأمامية</a><a class="btn btn-sm btn-outline-secondary" href="#admin/leads"><i class="bi bi-inbox me-1"></i>طلبات العملاء</a></div></div>`);
  const f=$('#f'),prev=f.onsubmit;f.onsubmit=e=>{const v=id=>$('#'+id).value.trim();const n={company:v('lp58_company'),whatsapp:v('lp58_wa').replace(/[^0-9]/g,'').replace(/^0+/,''),phone:v('lp58_phone'),email:v('lp58_email')};
    if(n.email&&!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(n.email)){e.preventDefault();return alert('البريد الإلكتروني غير صحيح.')}
    if(n.whatsapp&&(n.whatsapp.length<9||n.whatsapp.length>15)){e.preventDefault();return alert('رقم واتساب غير صحيح: اكتبه بالصيغة الدولية مثل 9665xxxxxxxx.')}
    if(Object.values(n).some(Boolean)||S.settings.contact)S.settings.contact=n;return prev.call(f,e)};return r}}
/* «طلبات العملاء» (#admin/leads, system Admin) */
const L58={rows:null,st:'',q:'',t:0};const LST58={new:['جديد','primary'],contacted:['تم التواصل','warning'],won:['تم التعاقد','success'],lost:['غير مهتم','secondary']};
function leads58Badge(){const n=L58.rows?L58.rows.filter(x=>x.status==='new').length:0;if(platOn()&&Cloud.on&&Date.now()-L58.t>300000){L58.t=Date.now();setTimeout(leads58Load,1500)}return n?` <span class="badge text-bg-primary ms-1" data-l58n>${n}</span>`:'<span data-l58n></span>'}
async function leads58Load(){try{const c=await Cloud.sb();L58.rows=Cloud.chk(await c.rpc('nv_leads_list'))||[];L58.err='';L58.t=Date.now()}catch(e){L58.err=e.message;return}
  const n=L58.rows.filter(x=>x.status==='new').length;$$('[data-l58n]').forEach(el=>{el.textContent=n||'';el.className=n?'badge text-bg-primary ms-1':''})}
async function vLeads58(){if(!platOn())return go('#admin');const h=location.hash;
  adminShell('leads','طلبات العملاء',`<div class="card shadow-sm border-0"><div class="card-body" id="l58Body">${skel(220)}</div></div>`);
  if(!Cloud.on){$('#l58Body').innerHTML=emptyBox('bi-cloud-slash','يحتاج الاتصال بقاعدة البيانات','طلبات العملاء تُحفظ في قاعدة بيانات Solvix.');return}
  await leads58Load();if(location.hash!==h)return;
  if(L58.err){$('#l58Body').innerHTML=`<div class="alert alert-warning mb-0">${/nv_leads_list|schema cache|does not exist|Could not find/.test(L58.err)?'قاعدة البيانات تحتاج تحديث NV58: شغّل <code>migrations/053_leads.sql</code> في Supabase ← SQL Editor.':'تعذر تحميل الطلبات: '+esc(L58.err)}</div>`;return}
  leads58Draw()}
function leads58Draw(){const R=L58.rows||[],cnt=k=>R.filter(x=>x.status===k).length;const q=L58.q.toLowerCase();
  const list=R.filter(x=>(!L58.st||x.status===L58.st)&&(!q||[x.id,x.name,x.company,x.phone,x.email,x.city,x.message,x.note,LEAD58_SOURCE[x.source]].join(' ').toLowerCase().includes(q)));
  const dt=s=>s?new Date(s).toLocaleString('ar-SA-u-ca-gregory',{year:'numeric',month:'short',day:'numeric',hour:'2-digit',minute:'2-digit'}):'';
  const waL=x=>{const d=String(x.phone||'').replace(/[^0-9]/g,'').replace(/^00/,'');const n=/^05\d{8}$/.test(d)?'966'+d.slice(1):d;return `https://wa.me/${n}?text=${encodeURIComponent('مرحباً '+x.name+'، شكراً لطلبك عرض منصة '+appName()+'.')}`};
  $('#l58Body').innerHTML=`<div class="row g-2 mb-3" data-kpi="leads" data-val="${R.length},${cnt('new')},${cnt('contacted')},${cnt('won')},${cnt('lost')}">
    ${[['','الكل',R.length,'bi-inbox','secondary'],['new','جديد',cnt('new'),'bi-envelope-exclamation','primary'],['contacted','تم التواصل',cnt('contacted'),'bi-telephone','warning'],['won','تم التعاقد',cnt('won'),'bi-patch-check','success'],['lost','غير مهتم',cnt('lost'),'bi-x-circle','secondary']].map(([k,l,n,i,c])=>
     `<div class="col-6 col-md"><button type="button" class="btn w-100 text-start border ${L58.st===k?'border-'+c+' bg-'+c+'-subtle':'bg-body'}" data-l58st="${k}"><i class="bi ${i} text-${c} me-1"></i><span class="small">${l}</span><div class="fs-4 fw-bold num">${num(n)}</div></button></div>`).join('')}</div>
   <div class="d-flex gap-2 mb-2 flex-wrap"><input class="form-control form-control-sm" style="max-width:320px" id="l58Q" placeholder="بحث بالاسم أو الجهة أو الجوال…" value="${esc(L58.q)}"><a class="btn btn-sm btn-outline-primary ms-auto" href="#home" target="_blank" rel="noopener"><i class="bi bi-window me-1"></i>الصفحة الأمامية</a><button type="button" class="btn btn-sm btn-outline-success" id="l58Xl"><i class="bi bi-file-earmark-excel me-1"></i>Excel</button></div>
   ${!list.length?emptyBox('bi-inbox',R.length?'لا توجد طلبات بهذا الفلتر':'لا توجد طلبات بعد','تصل هنا طلبات «اطلب عرضاً» من الصفحة الأمامية للموقع.'):`<div class="table-responsive"><table class="table table-sm align-middle"><thead><tr><th>التاريخ</th><th>الاسم والجهة</th><th>التواصل</th><th>المدينة</th><th class="text-center">المباني</th><th class="text-center">الأصول</th><th>التفاصيل</th><th style="min-width:230px">الحالة والملاحظة</th></tr></thead><tbody>
    ${list.map(x=>`<tr data-l58row="${esc(x.id)}"><td class="small text-nowrap">${dt(x.created_at)}</td><td><b>${esc(x.name)}</b>${x.company?`<div class="small text-muted">${esc(x.company)}</div>`:''}</td>
     <td class="small text-nowrap"><a href="tel:${esc(x.phone)}" dir="ltr">${esc(x.phone)}</a> <a href="${esc(waL(x))}" target="_blank" rel="noopener" class="text-success" title="واتساب"><i class="bi bi-whatsapp"></i></a>${x.email?`<div><a href="mailto:${esc(x.email)}" dir="ltr">${esc(x.email)}</a></div>`:''}</td>
     <td class="small">${esc(x.city||'')}</td><td class="text-center num">${x.buildings!=null?num(x.buildings):'—'}</td><td class="text-center num">${x.assets!=null?num(x.assets):'—'}</td><td class="small" style="max-width:320px;white-space:pre-wrap"><b>${esc(LEAD58_SOURCE[x.source]||LEAD58_SOURCE.site)}</b><div>${esc(x.message||'')}</div></td>
     <td><div class="d-flex gap-1"><select class="form-select form-select-sm" data-l58s>${Object.entries(LST58).map(([k,[l]])=>`<option value="${k}" ${x.status===k?'selected':''}>${l}</option>`).join('')}</select><button type="button" class="btn btn-sm btn-primary" data-l58save title="حفظ"><i class="bi bi-check2"></i></button></div>
      <input class="form-control form-control-sm mt-1" data-l58note maxlength="2000" placeholder="ملاحظة" value="${esc(x.note||'')}">${x.handled_at?`<div class="small text-muted mt-1">آخر تحديث ${dt(x.handled_at)}</div>`:''}${x.source==='saas-trial'&&x.email&&x.status!=='lost'&&isSys()&&Cloud.platform!==false?`<button type="button" class="btn btn-sm btn-outline-success mt-2" data-135trial="${esc(x.id)}">تهيئة تجربة 7 أيام</button>`:''}</td></tr>`).join('')}</tbody></table></div>`}`;
  $$('[data-l58st]').forEach(b=>b.onclick=()=>{L58.st=b.dataset.l58st;leads58Draw()});
  const qi=$('#l58Q');qi.oninput=()=>{L58.q=qi.value;clearTimeout(L58.qt);L58.qt=setTimeout(()=>{leads58Draw();const n=$('#l58Q');n.focus();n.setSelectionRange(n.value.length,n.value.length)},300)};
  $('#l58Xl').onclick=()=>xlsx58(list);
  $$('[data-135trial]').forEach(b=>b.onclick=()=>{const x=list.find(x=>x.id===b.getAttribute('data-135trial'));if(x&&isSys()&&Cloud.platform!==false){window.trial135Draft={name:x.name,company:x.company,email:x.email};go('#admin/clients')}});
  $$('[data-l58save]').forEach(b=>b.onclick=async()=>{const tr=b.closest('tr'),id=tr.dataset.l58row;b.disabled=true;
    try{const c=await Cloud.sb();Cloud.chk(await c.rpc('nv_lead_set',{p_id:id,p_status:tr.querySelector('[data-l58s]').value,p_note:tr.querySelector('[data-l58note]').value}));toast('تم حفظ حالة الطلب.');await leads58Load();if(typeof J132!=='undefined')J132.at=0;leads58Draw()}
    catch(e){b.disabled=false;alert('تعذر الحفظ: '+e.message)}})}
function xlsx58(list){const H=['التاريخ','الاسم','الجهة','الجوال','البريد','المدينة','عدد المباني','عدد الأصول','التفاصيل','الحالة','الملاحظة'];
  const rows=list.map(x=>[new Date(x.created_at).toISOString().slice(0,16).replace('T',' '),x.name,x.company,x.phone,x.email,x.city,x.buildings,x.assets,x.message,(LST58[x.status]||[x.status])[0],x.note]);
  if(window.XLSX){const ws=XLSX.utils.aoa_to_sheet([H].concat(rows));ws['!views']=[{RTL:true}];const wb=XLSX.utils.book_new();XLSX.utils.book_append_sheet(wb,ws,'طلبات العملاء');XLSX.writeFile(wb,'solvix-leads.xlsx');return}
  const csv='﻿'+[H].concat(rows).map(r=>r.map(v=>'"'+String(v==null?'':v).replace(/"/g,'""')+'"').join(',')).join('\r\n');const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([csv],{type:'text/csv'}));a.download='solvix-leads.csv';a.click()}
/* the sign-in page: no tabs; its logo leads back to the front page */
{const _authPage58=authPage;authPage=function(){const r=_authPage58.apply(this,arguments);/* the owner removed the tabs (الرئيسية، عن النظام، المميزات، الدعم، تواصل معنا) from the sign-in page */const sn=$('.sx-nav');if(sn){sn.remove();const l=$('#langSw');if(l)l.style.marginInlineStart='auto'}/* NV62: the owner's product image replaces the drawn hero (logo, text, icons, laptop) */const hero=$('.sx-hero');if(hero){hero.classList.add('sx-hero62');hero.innerHTML=`<img src="${LP58_IMG.login}" alt="${esc(appName())} — نظام حصر وإدارة الأصول: حصر الأصول، إدارة دورة الحياة، تقارير وتحليلات، مراقبة المواقع" width="1000" height="1179">`}if(land58On()&&!(typeof st85==='function'&&st85())){const b=$('.sx-brand');if(b)b.setAttribute('href','#home')}return r}}
</script>
