// Solvix — «solvix-mail» Edge Function (NV18).
// Sends the school report (Excel with the data, asset photos and QR codes) when a field supervisor finishes a school,
// and a test message from «الإعدادات». The caller is checked with nv_me(); the recipients are decided HERE, never by the page:
// the supervisor's own e-mail + «بريد المستلمين» (nv_settings.data.admin_email). Mail goes out through Resend (https://resend.com).
// Secrets (Supabase → Edge Functions → Secrets): RESEND_API_KEY, MAIL_FROM (e.g. "Solvix <reports@your-domain.com>"), CRON_SECRET (optional, NV29).
// NV29: kind "sub_reminder" (subscription ends in 14 / 7 / 1 days, or ended: to the owners, copy to the system Admins; once per stage — decided
// by nv_sub_reminder_due() with the service role) and kind "renew_request" (the owner asks for a renewal: to the system Admins).
// "sub_reminder" may be called by a signed-in member (the platform calls it once a day) or by pg_cron with the header x-cron-secret = CRON_SECRET.
// NV65: kind "lead" — a visitor of the front page sent a request: no sign-in, the request id is checked with the service role
// (nv_lead_mail_claim: created in the last 30 minutes, mailed only once) and goes to the system Admins + the contact e-mail.
// NV92: kind "support" — a support ticket was raised (no sign-in): nv_support_mail_new (service role; created in the last 30 minutes,
// mailed once) → the platform support team (+ SUPPORT_EMAIL). Kind "support_reply" — the support team answered: each new answer
// (nv_support_mail_replies, once) goes to the requester's e-mail with his ticket code; the caller must be on the support team.
// The weekly progress report (settings «report») goes out from every "sub_reminder" call (daily) and from kind "weekly" (pg_cron) when
// nv_weekly_due() says so; kind "weekly_now" (a member with the settings permission) sends it at once, at most every 10 minutes.
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-cron-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { ...cors, "Content-Type": "application/json" } });
const esc = (s: unknown) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
const isMail = (s: string) => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(s) && !s.endsWith("@novaro.local");

export const handler = async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "POST only" }, 405);
  // NV104: kind "geo" — follows a Google Maps short link (maps.app.goo.gl …) to its full address so the page can read the coordinates.
  // No sign-in and no mail settings needed; only Google hosts are followed, at most 6 hops, 8 s each.
  const peek = await req.clone().json().catch(() => ({}));
  if (peek && peek.kind === "geo") {
    try { return json(await geoResolve(String(peek.url || ""), fetch)); }
    catch (e) { return json({ error: String((e as Error)?.message || e) }, 400); }
  }
  // NV146: kind "diag" — explains why mail cannot be sent (settings, key, account activation, sender / domain). Never returns a key.
  if (peek && peek.kind === "diag") {
    try {
      const sb0 = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } }, auth: { persistSession: false } });
      const { data: me } = await sb0.rpc("nv_me");
      const m: any = me;
      if (!m || !(m.sys || (m.perms || []).includes("settings"))) return json({ error: "not allowed" }, 403);
      const env: any = Object.fromEntries(["MAIL_FROM", "BREVO_API_KEY", "RESEND_API_KEY", "BREVO_API_BASE", "RESEND_API_BASE", "CRON_SECRET", "SUPPORT_EMAIL", "SITE_URL"].map((k) => [k, Deno.env.get(k)]));
      return json(await mailDiag(env, fetch));
    } catch (e) { return json({ error: String((e as Error)?.message || e) }, 500); }
  }
  try {
    const env: any = Object.fromEntries(["MAIL_FROM", "BREVO_API_KEY", "BREVO_URL", "RESEND_API_KEY", "RESEND_URL"].map((k) => [k, Deno.env.get(k)]));
    if (!env.MAIL_FROM || !(env.BREVO_API_KEY || env.RESEND_API_KEY)) return json({ error: "MAIL_FROM and BREVO_API_KEY or RESEND_API_KEY are not set" }, 500);
    const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      auth: { persistSession: false },
    });
    const body = await req.json().catch(() => ({}));
    // service-role client (the key lives only in the Edge Function environment, never in a page)
    const adm = () => createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
    const send = (to: string[], cc: string[], subject: string, html: string) => sendMail(env, fetch, { to, cc, subject, html });
    if (body.kind === "lead") {
      const id = String(body.id || "");
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) return json({ error: "invalid request" }, 400);
      const { data: l, error } = await adm().rpc("nv_lead_mail_claim", { p_id: id });
      if (error) return json({ error: error.message }, 500);
      if (!l) return json({ ok: true, sent: false });
      const to = [...new Set(((l.to || []) as string[]).filter(isMail))];
      if (!to.length) return json({ ok: true, sent: false, reason: "no recipients" });
      const row = (k: string, v: unknown) => v === null || v === undefined || v === "" ? "" : `<tr><td style="color:#64748b">${k}</td><td><b>${esc(v)}</b></td></tr>`;
      const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
        <h3 style="margin:0 0 8px">طلب عرض جديد من الصفحة الأمامية لـ ${esc(l.app)}</h3>
        <table cellpadding="5" style="border-collapse:collapse">${row("الاسم", l.name)}${row("الجهة", l.company)}${row("الجوال", l.phone)}${row("البريد", l.email)}${row("المدينة", l.city)}${row("عدد المباني", l.buildings)}${row("عدد الأصول", l.assets)}</table>
        ${l.message ? `<p style="background:#f1f5f9;padding:8px 12px;border-radius:8px;white-space:pre-wrap">${esc(l.message)}</p>` : ""}
        <p>تابع الطلب من ${esc(l.app)} ← «طلبات العملاء».</p></div>`;
      const sid = await send(to, [], `${l.app} — طلب عرض جديد: ${l.name}${l.company ? " (" + l.company + ")" : ""}`, html);
      return json({ ok: true, sent: true, id: sid });
    }
    // NV125: a visitor sent a price request from the front page — his request code, his fixed owner code and his private link, once
    // (nv_request_mail_claim: created in the last 30 minutes, mailed only once). The link base is the site (env SITE_URL), never the page.
    if (body.kind === "request") {
      const id = String(body.id || "");
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) return json({ error: "invalid request" }, 400);
      const { data: r, error } = await adm().rpc("nv_request_mail_claim", { p_id: id });
      if (error) return json({ error: error.message }, 500);
      if (!r || !isMail(String(r.to || ""))) return json({ ok: true, sent: false });
      const site = String(Deno.env.get("SITE_URL") || "https://el-yassin.github.io/Solvix/").replace(/#.*$/, "");
      const link = site + "#req/" + r.token;
      const c = r.contact || {};
      const wa = String(c.whatsapp || "").replace(/[^0-9]/g, "");
      const money = (n: unknown) => Number(n || 0).toLocaleString("en-US", { maximumFractionDigits: 2 });
      const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
        <h3 style="margin:0 0 8px">شكراً ${esc(r.name)}، استلمنا طلبك</h3>
        <table cellpadding="5" style="border-collapse:collapse">
          <tr><td style="color:#64748b">رقم الطلب</td><td><b>${esc(r.code)}</b></td></tr>
          <tr><td style="color:#64748b">رمز المالك (ثابت لجهتكم)</td><td><b>${esc(r.owner_code)}</b></td></tr>
          <tr><td style="color:#64748b">السعر التقديري</td><td><b>${money(r.total)} ${esc(r.currency || "SAR")}</b> شامل الضريبة</td></tr></table>
        <p><a href="${esc(link)}" style="display:inline-block;background:#2563eb;color:#fff;padding:10px 18px;border-radius:10px;text-decoration:none;font-weight:bold">فتح طلبي</a></p>
        <p style="color:#64748b;font-size:13px">احتفظ برمز المالك: يعرّف جهتكم في كل طلب وعقد وفاتورة. هذا الرابط خاص بك فلا تشاركه.</p>
        ${wa ? `<p>للتواصل عبر واتساب: <a href="https://wa.me/${wa}">+${wa}</a></p>` : ""}</div>`;
      const sid = await send([String(r.to)], [], `طلب السعر ${r.code} — رمز المالك ${r.owner_code}`, html);
      return json({ ok: true, sent: true, id: sid });
    }
    // NV127: reminders of price requests left without activity (nv_request_remind_claim: 2, then 5, then 7 days; at most 3; claimed once).
    // Called by kind "req_remind" (no sign-in: it only sends what is due) and from every "sub_reminder" / "weekly" run.
    const reqRemind = async () => {
      const { data: L, error } = await adm().rpc("nv_request_remind_claim", { p_n: 20 });
      if (error) return { sent: 0, reason: error.message };
      const site = String(Deno.env.get("SITE_URL") || "https://el-yassin.github.io/Solvix/").replace(/#.*$/, "");
      const money = (n: unknown) => Number(n || 0).toLocaleString("en-US", { maximumFractionDigits: 2 });
      let sent = 0;
      for (const r of (L || []) as any[]) {
        if (!isMail(String(r.to || ""))) continue;
        const link = site + "#req/" + r.token, left = Number(r.need || 0) - Number(r.good || 0);
        const next = r.quote_no ? `عرض السعر <b>${esc(r.quote_no)}</b> جاهز${r.valid_until ? " وصالح حتى " + esc(r.valid_until) : ""} — أكّد الطلب وادفع من الصفحة.`
          : left > 0 ? `بقي <b>${left}</b> ${left === 1 ? "ملف مطلوب" : "ملفات مطلوبة"} لإصدار عرض السعر الرسمي.` : `ملفاتك مكتملة — أصدر عرض السعر الرسمي من الصفحة.`;
        const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
          <h3 style="margin:0 0 8px">مرحباً ${esc(r.name)}، طلبك ${esc(r.code)} بانتظارك</h3>
          <p>${next}</p><p>السعر الحالي: <b>${money(r.total)} ${esc(r.currency || "SAR")}</b> شامل الضريبة.</p>
          <p><a href="${esc(link)}" style="display:inline-block;background:#2563eb;color:#fff;padding:10px 18px;border-radius:10px;text-decoration:none;font-weight:bold">متابعة طلبي</a></p>
          <p style="color:#64748b;font-size:12px">لإيقاف هذه التذكيرات افتح الطلب واضغط «إيقاف التذكير». الرابط خاص بك فلا تشاركه.</p></div>`;
        try { await send([String(r.to)], [], `تذكير بطلبك ${r.code} — رمز المالك ${r.owner_code}`, html); sent++; } catch (_e) { /* the next run does not retry a claimed reminder */ }
      }
      return { sent };
    };
    if (body.kind === "req_remind") return json({ ok: true, ...(await reqRemind()) });
    // NV118: a client rejected a building / project — the management and that building's team, once (nv_signoff_mail_claim)
    if (body.kind === "signoff") {
      const id = String(body.id || "");
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) return json({ error: "invalid request" }, 400);
      const { data: r, error } = await adm().rpc("nv_signoff_mail_claim", { p_id: id });
      if (error) return json({ error: error.message }, 500);
      if (!r) return json({ ok: true, sent: false });
      const to = [...new Set(((r.to || []) as string[]).filter(isMail))];
      if (!to.length) return json({ ok: true, sent: false, reason: "no recipients" });
      const t = r.target || {};
      const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
        <h3 style="margin:0 0 8px;color:#b91c1c">⛔ رفض ممثل العميل ${esc(t.kind || "")}: ${esc(t.name || r.ref)}</h3>
        <table cellpadding="5" style="border-collapse:collapse"><tr><td style="color:#64748b">بواسطة</td><td><b>${esc(r.by_name || "")}</b></td></tr>
        <tr><td style="color:#64748b">الوقت</td><td>${esc(String(r.at || "").slice(0, 16).replace("T", " "))}</td></tr></table>
        <p style="background:#fef2f2;border:1px solid #fecaca;padding:8px 12px;border-radius:8px;white-space:pre-wrap"><b>السبب:</b> ${esc(r.note || "—")}</p>
        <p>راجع الملاحظة وصحّح ما يلزم، ثم اطلب من العميل الاعتماد مرة أخرى من «بوابة العميل».</p></div>`;
      const sid = await send(to, [], `${r.app} — رفض العميل ${t.kind || ""}: ${t.name || r.ref}`, html);
      return json({ ok: true, sent: true, id: sid });
    }
    if (body.kind === "support" || body.kind === "support_reply") {
      const id = String(body.id || "");
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) return json({ error: "invalid request" }, 400);
      const CAT: Record<string, string> = { bug: "مشكلة تقنية", howto: "سؤال عن الاستخدام", access: "الدخول والحسابات", billing: "الاشتراك والفواتير", feature: "اقتراح ميزة", other: "أخرى" };
      if (body.kind === "support") {
        const { data: t, error } = await adm().rpc("nv_support_mail_new", { p_id: id });
        if (error) return json({ error: error.message }, 500);
        if (!t) return json({ ok: true, sent: false });
        const sup = Deno.env.get("SUPPORT_EMAIL") || "";
        const to = [...new Set([...((t.to || []) as string[]), ...(isMail(sup) ? [sup] : [])].filter(isMail))];
        if (!to.length) return json({ ok: true, sent: false, reason: "no recipients" });
        const row = (k: string, v: unknown) => v === null || v === undefined || v === "" ? "" : `<tr><td style="color:#64748b">${k}</td><td><b>${esc(v)}</b></td></tr>`;
        const d = (t.diag || {}) as Record<string, string>;
        const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
          <h3 style="margin:0 0 8px">${t.priority === "urgent" ? "🔴 عاجل — " : ""}طلب دعم جديد ${esc(t.code)}</h3>
          <table cellpadding="5" style="border-collapse:collapse">${row("الموضوع", t.subject)}${row("النوع", CAT[t.category] || t.category)}${row("العميل", t.client_name || t.project_name)}${row("المشروع", t.project_host)}
          ${row("مقدّم الطلب", t.name)}${row("الدور", t.role)}${row("البريد", t.email)}${row("الجوال", t.phone)}${row("الإصدار", d.version)}${row("الصفحة", d.page)}${row("آخر خطأ", d.err)}</table>
          <p style="background:#f1f5f9;padding:8px 12px;border-radius:8px;white-space:pre-wrap">${esc(t.body)}</p>
          <p>تابع الطلب من Solvix ← «الدعم الفني».</p></div>`;
        const sid = await send(to, [], `Solvix — ${t.priority === "urgent" ? "عاجل: " : ""}طلب دعم ${t.code}: ${t.subject}`, html);
        return json({ ok: true, sent: true, id: sid });
      }
      const { data: ok0, error: e0 } = await sb.rpc("nv_support_team");
      if (e0 || !Array.isArray(ok0) || !ok0.length) return json({ error: "not allowed" }, 403);
      const { data: r, error } = await adm().rpc("nv_support_mail_replies", { p_id: id });
      if (error) return json({ error: error.message }, 500);
      const t = r?.ticket, msgs = (r?.msgs || []) as any[];
      if (!t || !msgs.length) return json({ ok: true, sent: false });
      if (!isMail(String(t.email || ""))) return json({ ok: true, sent: false, reason: "no e-mail" });
      const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
        <p>مرحباً ${esc(t.name)}،</p><p>ردّ فريق الدعم على طلبك <b>${esc(t.code)}</b> — ${esc(t.subject)}:</p>
        ${msgs.map((m) => `<p style="background:#eff6ff;border-right:4px solid #2563eb;padding:8px 12px;border-radius:8px;white-space:pre-wrap">${esc(m.body)}</p>`).join("")}
        <p>للرد أو متابعة الطلب افتح Solvix ← «المساعدة والدعم» ← «طلباتي».</p></div>`;
      const sid = await send([t.email], [], `Solvix — رد على طلبك ${t.code}`, html);
      return json({ ok: true, sent: true, id: sid });
    }
    const cron = !!Deno.env.get("CRON_SECRET") && req.headers.get("x-cron-secret") === Deno.env.get("CRON_SECRET");
    const { data: me0, error: meErr } = cron ? { data: null, error: null } : await sb.rpc("nv_me");
    const me = me0 as any;
    if (!cron && (meErr || !me || !me.role)) return json({ error: "not allowed" }, 403);
    if (cron && body.kind !== "sub_reminder" && body.kind !== "weekly") return json({ error: "not allowed" }, 403);
    const fmtD = (x: string) => new Date(x).toLocaleDateString("ar-SA-u-ca-gregory-nu-latn", { day: "numeric", month: "long", year: "numeric", timeZone: "Asia/Riyadh" });
    // NV65 — the weekly progress report
    const fmtN = (n: unknown) => Number(n || 0).toLocaleString("en-US");
    const weeklyHtml = (r: any) => {
      const pct = r.buildings ? Math.round((r.done / r.buildings) * 100) : 0, diff = Number(r.week) - Number(r.prev);
      const card = (l: string, v: string, s = "") => `<td style="background:#f8fafc;border:1px solid #e2e8f0;border-radius:10px;padding:10px 14px;text-align:center"><div style="color:#64748b;font-size:13px">${l}</div><div style="font-size:22px;font-weight:bold;color:#0f172a">${v}</div>${s ? `<div style="font-size:12px;color:#64748b">${s}</div>` : ""}</td>`;
      const sup = (r.supervisors || []) as any[];
      return `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.8;color:#0f172a">
        <h2 style="margin:0 0 4px">${esc(r.app)} — التقرير الأسبوعي</h2>
        <div style="color:#64748b;margin-bottom:12px">من ${esc(fmtD(r.from))} إلى ${esc(fmtD(r.to))}</div>
        <table cellspacing="8"><tr>${card("نسبة إنجاز المباني", pct + "%", `${fmtN(r.done)} من ${fmtN(r.buildings)} مبنى`)}${card("أصول هذا الأسبوع", fmtN(r.week), `${diff >= 0 ? "▲" : "▼"} ${fmtN(Math.abs(diff))} عن الأسبوع السابق`)}${card("إجمالي الأصول", fmtN(r.assets))}</tr>
        <tr>${card("مبانٍ اكتملت هذا الأسبوع", fmtN(r.done_week))}${card("مبانٍ قيد العمل", fmtN(r.started))}${card("استثناءات هذا الأسبوع", fmtN(r.exceptions))}</tr>
        <tr>${card("بانتظار مراجعة الصور", fmtN(r.pending_review))}${card("أُعيدت للمشرفين", fmtN(r.returned))}${card("ملصقات مؤكدة", fmtN(r.labels))}</tr></table>
        ${sup.length ? `<h3 style="margin:16px 0 6px">إنتاج مشرفي الميدان هذا الأسبوع</h3><table cellpadding="6" style="border-collapse:collapse;border:1px solid #e2e8f0"><tr style="background:#f8fafc"><th>المشرف</th><th>الأصول</th><th>المباني</th></tr>
          ${sup.map((x) => `<tr><td>${esc(x.name)}</td><td style="text-align:center">${fmtN(x.n)}</td><td style="text-align:center">${fmtN(x.buildings)}</td></tr>`).join("")}</table>` : `<p>لم تُسجَّل أصول هذا الأسبوع.</p>`}
        <p style="color:#64748b;font-size:13px">يصلك هذا التقرير أسبوعياً من ${esc(r.app)}. لإيقافه أو تغيير يومه: الإعدادات العامة ← «التقرير الأسبوعي بالبريد».</p></div>`;
    };
    const weeklyDue = async () => {
      const a = adm();
      const { data: due, error } = await a.rpc("nv_weekly_due");
      if (error || !due) return { sent: false, reason: error?.message };
      const to = [...new Set(((due.to || []) as string[]).filter(isMail))];
      if (!to.length) return { sent: false, reason: "no recipients" };
      const { data: claimed } = await a.rpc("nv_report_claim", { p_key: due.key });
      if (!claimed) return { sent: false };
      await send(to, [], `${due.report.app} — التقرير الأسبوعي`, weeklyHtml(due.report));
      await a.rpc("nv_report_mark", { p_key: due.key, p_to: to });
      return { sent: true, to };
    };
    if (body.kind === "weekly") { let rq: unknown = null; try { rq = await reqRemind(); } catch (_e) { /* not the provider project */ } return json({ ok: true, weekly: await weeklyDue(), requests: rq }); }
    if (body.kind === "weekly_now") {
      if (!me.sys && !(me.perms || []).includes("settings")) return json({ error: "not allowed" }, 403);
      const a = adm();
      const { data: u } = await sb.auth.getUser();
      const { data: claimed } = await a.rpc("nv_report_claim", { p_key: "manual:" + (u?.user?.id || "") });
      if (!claimed) return json({ error: "Please wait 10 minutes before sending the report again" }, 429);
      const { data: r, error } = await a.rpc("nv_weekly_report");
      if (error) return json({ error: error.message }, 500);
      const { data: rc } = await a.rpc("nv_weekly_recipients");
      const to = [...new Set(((rc || []) as string[]).filter(isMail))];
      if (!to.length) return json({ error: "no recipients: add the owner's e-mail or «إرسال أيضاً إلى»" }, 422);
      const id = await send(to, [], `${r.app} — التقرير الأسبوعي`, weeklyHtml(r));
      return json({ ok: true, to, id });
    }
    if (body.kind === "sub_reminder") {
      const a = adm();
      let weekly: unknown = null;
      try { weekly = await weeklyDue(); } catch (e) { weekly = { sent: false, reason: String((e as Error)?.message || e) }; }
      try { await reqRemind(); } catch (_e) { /* NV127: only the provider project has price requests */ }
      const { data: due, error } = await a.rpc("nv_sub_reminder_due");
      if (error) return json({ error: error.message }, 500);
      if (!due) return json({ ok: true, sent: false, weekly });
      const to = ((due.to || []) as string[]).filter(isMail), cc = ((due.cc || []) as string[]).filter(isMail).filter((x) => !to.includes(x));
      if (!to.length && !cc.length) return json({ ok: true, sent: false, reason: "no recipients" });
      const { data: st0 } = await a.from("nv_settings").select("data").eq("id", 1).maybeSingle();
      const app0 = (st0?.data?.app_name) || "Solvix";
      const end = fmtD(due.ends_at), stage = Number(due.stage);
      const subject = stage === 0 ? `${app0} — انتهى الاشتراك` : `${app0} — ينتهي الاشتراك خلال ${stage === 1 ? "يوم واحد" : stage + " أيام"}`;
      const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
        <h3 style="margin:0 0 8px">${stage === 0 ? "انتهى اشتراك " + esc(app0) : "تذكير بموعد انتهاء اشتراك " + esc(app0)}</h3>
        <div>الجهة: ${esc(due.customer || "—")}</div><div>تاريخ الانتهاء: <b>${esc(end)}</b></div>
        ${stage === 0 ? `<p>يعمل النظام الآن في فترة السماح (${esc(due.grace_days)} أيام)، ثم يصبح <b>للقراءة فقط</b>: يبقى العرض والتصدير متاحين ولا يُحذف أي شيء، ويتوقف الجرد والتعديل حتى التجديد.</p>`
          : `<p>متبقٍ <b>${esc(due.days)}</b> ${Number(due.days) === 1 ? "يوم" : "أيام"}. بعد الانتهاء وفترة السماح يصبح النظام للقراءة فقط حتى التجديد.</p>`}
        <p>للتجديد: من ${esc(app0)} ← الإعدادات العامة ← «طلب تجديد»، أو تواصل مع مزوّد الخدمة.</p></div>`;
      const { data: claimed, error: claimError } = await a.rpc("nv_sub_reminder_claim", { p_stage: stage, p_ends_at: due.ends_at });
      if (claimError) return json({ error: claimError.message }, 500);
      if (!claimed) return json({ ok: true, sent: false });
      const id = await send(to.length ? to : cc, to.length ? cc : [], subject, html);
      const { error: markError } = await a.rpc("nv_sub_reminder_mark", { p_stage: stage, p_ends_at: due.ends_at, p_to: to.concat(cc) });
      if (markError) return json({ error: markError.message }, 500);
      return json({ ok: true, sent: true, stage, to, cc, id });
    }
    if (body.kind === "renew_request") {
      const { data: rq, error } = await sb.rpc("nv_renew_request", { p_note: String(body.note || "").slice(0, 1000) });
      if (error) return json({ error: error.message }, 409);
      const { data: admins } = await adm().rpc("nv_sys_emails");
      const to = ((admins || []) as string[]).filter(isMail);
      if (!to.length) return json({ error: "no Admin e-mail" }, 422);
      const u = rq.usage || {}, L = (k: string, l: string) => `<tr><td>${l}</td><td>${esc(u[k])}</td><td>${rq["max_" + k] ?? "بلا حد"}</td></tr>`;
      const html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.9">
        <h3 style="margin:0 0 8px">طلب تجديد اشتراك</h3>
        <div>الجهة: <b>${esc(rq.customer || "—")}</b> · الباقة: ${esc(rq.plan)}</div>
        <div>مقدّم الطلب: ${esc(rq.name)} (${esc(rq.by)})</div>
        <div>تاريخ الانتهاء الحالي: ${rq.ends_at ? esc(fmtD(rq.ends_at)) : "—"} ${rq.ok ? "" : "· <b style='color:#b91c1c'>منتهٍ (قراءة فقط)</b>"}</div>
        ${rq.note ? `<p style="background:#f1f5f9;padding:8px 12px;border-radius:8px">${esc(rq.note)}</p>` : ""}
        <table cellpadding="6" style="border-collapse:collapse;border:1px solid #e2e8f0"><tr style="background:#f8fafc"><th>البند</th><th>المستخدم</th><th>الحد</th></tr>
        ${L("schools", "المباني")}${L("field", "مشرفو الميدان")}${L("staff", "حسابات الإدارة")}${L("assets", "الأصول")}</table>
        <p>جدّد من «الإعدادات ← إدارة النظام (Admin)».</p></div>`;
      const id = await send(to, [], `Solvix — طلب تجديد من ${rq.customer || rq.by}`, html);
      return json({ ok: true, to, id });
    }
    const { data: st } = await adm().from("nv_settings").select("data").eq("id", 1).maybeSingle();
    const cfg = (st && st.data) || {};
    const app = cfg.app_name || "Solvix";
    let to: string[] = String(cfg.admin_email || "").split(/[,;\s]+/).map((x: string) => x.trim().toLowerCase()).filter(isMail);
    let subject = "", html = "";
    let attachments: { filename: string; content: string }[] | undefined;

    if (body.kind === "test") {
      if (!me.sys && !(me.perms || []).includes("settings")) return json({ error: "not allowed" }, 403);
      const { data: u } = await sb.auth.getUser();
      const em = (u?.user?.email || "").toLowerCase();
      if (isMail(em)) to.push(em);
      subject = `${app} — رسالة تجريبية`;
      html = `<div dir="rtl" style="font-family:Tahoma,Arial">تم ضبط إرسال البريد في ${esc(app)} بنجاح ✅<br>تصل تقارير المباني إلى: ${esc(to.join("، "))}</div>`;
    } else if (body.kind === "school") {
      const { data: s } = await sb.from("nv_schools").select("id,name,moe,ident,city,district,completed_at,completed_by").eq("id", body.school_id).maybeSingle();
      if (!s) return json({ error: "building not found" }, 404);
      if (!s.completed_at) return json({ error: "building not completed" }, 409);
      if (me.role === "tech" && s.completed_by !== me.emp?.id) return json({ error: "not your building" }, 403);
      if (me.role !== "tech" && me.role !== "admin") return json({ error: "not allowed" }, 403);
      const empId = me.role === "tech" ? me.emp.id : (body.emp_id || s.completed_by);
      const { data: emp } = await sb.from("nv_employees").select("name,number,email").eq("id", empId).maybeSingle();
      if (emp?.email && isMail(String(emp.email).toLowerCase())) to.push(String(emp.email).toLowerCase());
      const b64 = String(body.file_b64 || "");
      if (!b64 || b64.length > 34_000_000) return json({ error: "file missing or larger than 25 MB" }, 413);
      const fname = String(body.filename || "report.xlsx").replace(/[\\/:*?"<>|\r\n]/g, "-").slice(0, 120);
      const { data: totals, error: totalsError } = await sb.rpc("nv_school_report_totals", { p_school: s.id });
      if (totalsError) return json({ error: totalsError.message }, 500);
      const assetCount = totals?.count || 0, assetQty = totals?.qty || 0;
      subject = `${app} — اكتمل جرد ${s.name}`;
      html = `<div dir="rtl" style="font-family:Tahoma,Arial;line-height:1.8">
        <h3 style="margin:0 0 8px">اكتمل جرد مبنى: ${esc(s.name)}</h3>
        <div>رقم المبنى: ${esc(s.moe)} · المعرّف: ${esc(s.ident)} · ${esc(s.city)} ${esc(s.district)}</div>
        <div>مشرف الميدان: ${esc(emp?.name)} (${esc(emp?.number)})</div>
        <div>عدد الأصول: ${esc(assetCount)} · إجمالي الكمية: ${esc(assetQty)}</div>
        <div>تاريخ الإنهاء: ${esc(new Date(s.completed_at).toLocaleString("ar-SA-u-ca-gregory", { timeZone: "Asia/Riyadh" }))}</div>
        <p>مرفق ملف Excel: ورقة «البيانات» وورقة «صور الأصول» (صورة كل أصل ورمز QR ورقمه).</p></div>`;
      attachments = [{ filename: fname, content: b64 }];
    } else return json({ error: "unknown kind" }, 400);

    to = [...new Set(to)];
    if (!to.length) return json({ error: "no recipients: add «بريد المستلمين» in the settings or the supervisor's e-mail" }, 422);
    const { data: claimed, error: claimError } = await sb.rpc("nv_mail_claim", { p_kind: body.kind, p_school: body.kind === "school" ? String(body.school_id) : "" });
    if (claimError) return json({ error: claimError.message }, 403);
    if (!claimed) return json({ error: "Please wait 10 minutes before sending this report again" }, 429);
    let sentId = "";
    try { sentId = await sendMail(env, fetch, { to, cc: [], subject, html, attachments }); } catch (e) {
      // NV146: a failed send frees the 10-minute slot, so the next try is not refused with «wait 10 minutes».
      try { const { data: u } = await sb.auth.getUser(); if (u?.user?.id) await adm().from("nv_mail_rate").delete().eq("actor", u.user.id).eq("kind", body.kind).eq("scope", body.kind === "school" ? String(body.school_id) : ""); } catch (_e) { /* keep the original error */ }
      return json({ error: String((e as Error)?.message || e) }, 502);
    }
    return json({ ok: true, to, id: sentId });
  } catch (e) {
    return json({ error: String((e as Error)?.message || e) }, 500);
  }
};
if (!Deno.env.get("NV_MAIL_NO_SERVE")) Deno.serve(handler);


// NV146 — mail diagnosis: what is set, whether the provider accepts the key, the account can send and the sender is verified.
const FREE_MAIL = /@(gmail|googlemail|yahoo|hotmail|outlook|live|icloud|aol|proton(mail)?)\.[a-z.]+$/i;
// deno-lint-ignore no-explicit-any
export async function mailDiag(env: any, fetchImpl: any): Promise<any> {
  const raw = String(env.MAIL_FROM || "").trim(), x = raw.match(/^(.*?)\s*<([^<>\s]+@[^<>\s]+)>$/);
  const email = (x ? x[2] : raw).toLowerCase(), domain = email.split("@")[1] || "";
  const from_ok = /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email);
  const issues: string[] = [], warn: string[] = [];
  if (!raw) issues.push("no_from"); else if (!from_ok) issues.push("bad_from");
  if (!env.BREVO_API_KEY && !env.RESEND_API_KEY) issues.push("no_key");
  const out: any = { from: raw ? (x ? `${x[1].trim()} <${email}>` : email) : "", from_ok, domain, provider: env.BREVO_API_KEY ? "brevo" : env.RESEND_API_KEY ? "resend" : "", fallback: !!(env.BREVO_API_KEY && env.RESEND_API_KEY),
    cron: !!env.CRON_SECRET, support: !!env.SUPPORT_EMAIL, site: env.SITE_URL || "", issues, warn };
  const get = async (url: string, headers: Record<string, string>) => {
    const ac = new AbortController(), t = setTimeout(() => ac.abort(), 10000);
    try { const r = await fetchImpl(url, { headers, signal: ac.signal }); const d = await r.json().catch(() => ({})); return { status: r.status, d }; }
    catch (e) { return { status: 0, d: { message: String((e as Error)?.message || e) } }; } finally { clearTimeout(t); }
  };
  if (env.BREVO_API_KEY) {
    const B = env.BREVO_API_BASE || "https://api.brevo.com/v3", h = { "api-key": env.BREVO_API_KEY, accept: "application/json" };
    const a = await get(B + "/account", h), b: any = { set: true, status: a.status };
    if (a.status === 200) {
      b.account = a.d.email || ""; b.plan = (a.d.plan || []).map((p: any) => p.type).filter(Boolean).join(", ");
      b.relay = a.d.relay ? !!a.d.relay.enabled : null;
      if (b.relay === false) issues.push("brevo_not_activated");
      const s = await get(B + "/senders", h), list = ((s.d && s.d.senders) || []) as any[];
      b.senders = list.map((z) => ({ email: String(z.email || "").toLowerCase(), active: !!z.active }));
      const me = b.senders.find((z: any) => z.email === email);
      b.sender = me ? (me.active ? "active" : "inactive") : "missing";
      if (from_ok && !me) issues.push("brevo_sender_missing"); else if (me && !me.active) issues.push("brevo_sender_inactive");
    } else {
      const msg = String(a.d.message || a.d.code || a.status); b.err = msg;
      if (/unrecogni[sz]ed ip|authorised ip|authorized ip/i.test(msg)) issues.push("brevo_ip_blocked");
      else if (a.status === 401 || /key not found|unauthori[sz]ed|invalid/i.test(msg)) issues.push("brevo_key_invalid");
      else if (/not.*activated|suspend|under review/i.test(msg)) issues.push("brevo_not_activated");
      else issues.push("brevo_unreachable");
    }
    out.brevo = b;
  }
  if (env.RESEND_API_KEY) {
    const L = out.provider === "resend" ? issues : warn, R = env.RESEND_API_BASE || "https://api.resend.com", a = await get(R + "/domains", { Authorization: `Bearer ${env.RESEND_API_KEY}` }), r: any = { set: true, status: a.status };
    if (a.status === 200) {
      const list = ((a.d && a.d.data) || []) as any[], dm = list.find((z) => String(z.name || "").toLowerCase() === domain);
      r.domains = list.map((z) => ({ name: z.name, status: z.status }));
      r.domain = dm ? dm.status : "missing";
      if (from_ok && !dm) L.push("resend_domain_missing");
      else if (dm && dm.status !== "verified") L.push("resend_domain_unverified");
    } else if (a.status === 401 && /restricted/i.test(String(a.d.name || a.d.message || ""))) { r.restricted = true; warn.push("resend_restricted"); }
    else { r.err = String(a.d.message || a.d.name || a.status); L.push(a.status === 401 || a.status === 403 ? "resend_key_invalid" : "resend_unreachable"); }
    out.resend = r;
  }
  if (from_ok && FREE_MAIL.test(email)) warn.push(out.provider === "resend" ? "free_from_resend" : "free_from");
  if (!env.CRON_SECRET) warn.push("no_cron");
  out.ok = !issues.length;
  return out;
}
// deno-lint-ignore no-explicit-any
// NV146: Brevo first; if it fails and a Resend key is also set, Resend is tried before giving up.
async function sendMail(env: any, fetchImpl: any, m: any): Promise<string> {
 if(env.BREVO_API_KEY&&env.RESEND_API_KEY){
  try{return await sendMail0(env,fetchImpl,m)}catch(e){
   try{return await sendMail0({...env,BREVO_API_KEY:''},fetchImpl,m)}catch(e2){throw Error(String((e as Error)?.message||e)+' | Resend: '+String((e2 as Error)?.message||e2))}}
 }
 return sendMail0(env,fetchImpl,m);
}
// NV103: one sender for every mail — Brevo (free plan; BREVO_API_KEY, the MAIL_FROM address verified in Brevo → Senders) when set, else Resend.
async function sendMail0(env: any, fetchImpl: any, m: any): Promise<string> {
 const from=String(env.MAIL_FROM||'').trim();if(!from)throw Error('mail not configured: MAIL_FROM');
 const cc=(m.cc||[]).filter((x: string)=>x&&!(m.to||[]).includes(x)),att=m.attachments||[];
 if(env.BREVO_API_KEY){
  const x=from.match(/^(.*?)\s*<([^<>\s]+@[^<>\s]+)>$/),sender=x?{name:x[1].replace(/^"|"$/g,'').trim()||'Solvix',email:x[2]}:{name:'Solvix',email:from};
  const r=await fetchImpl(env.BREVO_URL||'https://api.brevo.com/v3/smtp/email',{method:'POST',headers:{'api-key':env.BREVO_API_KEY,'Content-Type':'application/json',accept:'application/json'},
   body:JSON.stringify({sender,to:m.to.map((email: string)=>({email})),...(cc.length?{cc:cc.map((email: string)=>({email}))}:{}),subject:m.subject,htmlContent:m.html,...(att.length?{attachment:att.map((a: any)=>({name:a.filename,content:a.content}))}:{})})});
  const d=await r.json().catch(()=>({}));if(!r.ok)throw Error('Brevo: '+(d.message||d.code||r.status));return d.messageId||'brevo';
 }
 if(!env.RESEND_API_KEY)throw Error('mail not configured: BREVO_API_KEY or RESEND_API_KEY');
 const r=await fetchImpl(env.RESEND_URL||'https://api.resend.com/emails',{method:'POST',headers:{Authorization:`Bearer ${env.RESEND_API_KEY}`,'Content-Type':'application/json'},
  body:JSON.stringify({from,to:m.to,...(cc.length?{cc}:{}),subject:m.subject,html:m.html,...(att.length?{attachments:att}:{})})});
 const d=await r.json().catch(()=>({}));if(!r.ok)throw Error(d.message||'mail delivery failed');return d.id;
}

// NV104 — Google Maps short link → the addresses it redirects to (+ coordinates found in the final page), never other hosts.
const GEO_START = /^https:\/\/(?:maps\.app\.goo\.gl|goo\.gl\/maps|g\.co\/kgs)\/[A-Za-z0-9_-]+(?:\?[^\s]*)?$/i;
const GEO_HOST = /^https:\/\/(?:[a-z0-9-]+\.)*(?:google\.[a-z.]{2,6}|goo\.gl|g\.co)(?:[/?#]|$)/i;
export async function geoResolve(link: string, fetchImpl: any): Promise<{ urls: string[]; hits: string[] }> {
  if (link.length > 400 || !GEO_START.test(link)) throw new Error("not a Google Maps short link");
  const urls = [link], hits: string[] = [];
  let url = link;
  for (let i = 0; i < 6; i++) {
    const ac = new AbortController(), t = setTimeout(() => ac.abort(), 8000);
    let r: Response;
    try { r = await fetchImpl(url, { redirect: "manual", signal: ac.signal, headers: { "user-agent": "Mozilla/5.0 (Solvix)", "accept-language": "en" } }); }
    finally { clearTimeout(t); }
    const loc = r.headers.get("location");
    if (loc && r.status >= 300 && r.status < 400) {
      const next = new URL(loc, url).href;
      if (!GEO_HOST.test(next)) throw new Error("redirect outside Google");
      urls.push(next); url = next; continue;
    }
    const body = (await r.text().catch(() => "")).slice(0, 600000);
    const re = /(?:!3d(-?\d{1,3}\.\d+)!4d(-?\d{1,3}\.\d+))|(?:@(-?\d{1,3}\.\d+),(-?\d{1,3}\.\d+))|(?:center=(-?\d{1,3}\.\d+)(?:%2C|,)(-?\d{1,3}\.\d+))|(?:[?&]ll=(-?\d{1,3}\.\d+)(?:%2C|,)(-?\d{1,3}\.\d+))/g;
    for (const m of body.matchAll(re)) { const v = m.slice(1).filter(Boolean); if (v.length === 2) hits.push(v[0] + "," + v[1]); if (hits.length >= 5) break; }
    break;
  }
  return { urls, hits };
}
