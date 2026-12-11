// fake Supabase (rpc) + fake Resend for the solvix-mail NV92 test (support tickets)
const log: any[] = []; let newClaimed = false, replied = false;
const T = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee";
const ticket = { id: T, code: "SUP-2026-0001", subject: "الصور <b>عالقة</b>", body: "لا ترفع <script>x</script>", category: "bug", priority: "urgent", name: "أحمد", email: "ahmed@client.test",
  phone: "0501234567", role: "tech", project_host: "abcd.supabase.co", project_name: "عميل أ", client_name: "شركة العميل", diag: { version: "NV92", page: "#asset", err: "network" } };
Deno.serve({ port: 9913 }, async (req) => {
  const u = new URL(req.url); const body = req.method === "POST" ? await req.json().catch(() => ({})) : {};
  const J = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "content-type": "application/json" } });
  const auth = req.headers.get("authorization"), svc = auth === "Bearer svc";
  if (u.pathname === "/log") return J(log.splice(0));
  if (u.pathname === "/emails") { log.push({ mail: body }); return J({ id: "m" + log.length }); }
  const fn = u.pathname.replace("/rest/v1/rpc/", "");
  if (fn === "nv_support_team") return J(auth === "Bearer team" ? [{ id: "u1", name: "فني" }] : []);
  if (!svc && fn.startsWith("nv_")) return J({ message: "permission denied" }, 403);
  if (fn === "nv_support_mail_new") { if (newClaimed || body.p_id !== T) return J(null); newClaimed = true; return J({ ...ticket, to: ["plat@x.test", "nv1@novaro.local"] }); }
  if (fn === "nv_support_mail_replies") { const m = replied ? [] : [{ body: "أعد فتح <i>التطبيق</i>", at: "2026-12-11T10:00:00Z" }]; replied = true; return J({ ticket, msgs: m }); }
  return J({ message: "unknown " + fn }, 404);
});
