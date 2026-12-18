// fake Supabase (rpc, auth) + fake Resend for the solvix-mail NV65 test
const log: any[] = []; let remindLeft = 1, reqClaimed = false, leadClaimed = false, weekSent = false, manual = false;
const report = { app: "Solvix", from: "2026-11-25T00:00:00Z", to: "2026-12-02T00:00:00Z", buildings: 10, done: 4, done_week: 1, started: 3, assets: 120, week: 30, prev: 20, exceptions: 2, pending_review: 5, returned: 1, labels: 80, supervisors: [{ name: "أحمد <b>", n: 30, buildings: 2 }] };
Deno.serve({ port: 9912 }, async (req) => {
  const u = new URL(req.url); const body = req.method === "POST" ? await req.json().catch(() => ({})) : {};
  const J = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "content-type": "application/json" } });
  const svc = req.headers.get("authorization") === "Bearer svc";
  if (u.pathname === "/log") return J(log.splice(0));
  if (u.pathname === "/reset") { remindLeft = 1; reqClaimed = false; leadClaimed = false; weekSent = false; manual = false; return J({}); }
  if (u.pathname === "/emails") { log.push({ mail: body }); return J({ id: "m" + log.length }); }
  if (u.pathname === "/auth/v1/user") return J({ id: "u1", email: "owner@x.test" });
  const fn = u.pathname.replace("/rest/v1/rpc/", "");
  if (fn === "nv_me") return J(req.headers.get("authorization") === "Bearer owner" ? { role: "admin", perms: ["settings"] } : req.headers.get("authorization") === "Bearer tech" ? { role: "tech", perms: [] } : null);
  if (!svc && fn.startsWith("nv_") && !["nv_me"].includes(fn)) return J({ message: "permission denied" }, 403);
  if (fn === "nv_request_mail_claim") { if (reqClaimed || body.p_id !== "99999999-2222-3333-4444-555555555555") return J(null); reqClaimed = true;
    return J({ to: "client@y.test", name: "أحمد <i>", company: "", code: "RQ-2026-0007", owner_code: "CL-0042", token: "a".repeat(64), mode: "service", kind: "baseline", total: 5750, currency: "SAR", contact: { whatsapp: "966500000001" } }); }
  if (fn === "nv_lead_mail_claim") { if (leadClaimed || body.p_id !== "11111111-2222-3333-4444-555555555555") return J(null); leadClaimed = true;
    return J({ id: body.p_id, name: "سالم <script>", company: "جهة", phone: "0501234567", email: "s@x.test", city: "جدة", buildings: 12, assets: null, message: "نحتاج عرضاً", app: "Solvix", to: ["admin@x.test", "sales@x.test", "nv1@novaro.local"] }); }
  if (fn === "nv_weekly_due") return J(weekSent ? null : { key: "week:2026-49", report, to: ["owner@x.test", "mgr@x.test"] });
  if (fn === "nv_report_claim") { if (body.p_key.startsWith("manual:")) { if (manual) return J(false); manual = true; return J(true); } return J(!weekSent); }
  if (fn === "nv_report_mark") { weekSent = true; log.push({ mark: body }); return J(null); }
  if (fn === "nv_weekly_report") return J(report);
  if (fn === "nv_weekly_recipients") return J(["owner@x.test"]);
  if (fn === "nv_sub_reminder_due") return J(null);
  if (fn === "nv_request_remind_claim") { if (!remindLeft) return J([]); remindLeft--;
    return J([{ id: "r1", code: "RQ-2026-0009", owner_code: "CL-0042", name: "نورة <u>", to: "noura@y.test", token: "b".repeat(64), n: 1, need: 2, good: 1, total: 9200, currency: "SAR", quote_no: null }, { id: "r2", code: "RQ-2026-0010", name: "x", to: "not-a-mail", token: "c".repeat(64) }]); }
  return J({ message: "nf " + u.pathname }, 404);
});
