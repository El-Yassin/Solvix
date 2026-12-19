// NV146: mail diagnosis (fake Brevo / Resend answers) and the Brevo → Resend fallback. Run: deno run -A tests/nv146_fn_test.ts
Deno.env.set("NV_MAIL_NO_SERVE", "1");
const { mailDiag } = await import("../supabase/functions/solvix-mail/index.ts");
let fail = 0; const ok = (c: unknown, n: string) => { console.log((c ? "PASS " : "FAIL ") + n); if (!c) fail = 1; };
const J = (status: number, d: unknown) => new Response(JSON.stringify(d), { status, headers: { "content-type": "application/json" } });
const brevo = (acct: any, senders: any[] | null) => async (u: string) => u.endsWith("/account") ? (acct.status ? J(acct.status, acct.d) : J(200, acct)) : J(200, { senders });
let d = await mailDiag({}, fetch);
ok(!d.ok && d.issues.includes("no_from") && d.issues.includes("no_key"), "nothing set: no sender, no key");
d = await mailDiag({ MAIL_FROM: "Solvix <noreply@solvix.test>", BREVO_API_KEY: "k" }, brevo({ email: "o@x.test", plan: [{ type: "free" }], relay: { enabled: false } }, [{ email: "noreply@solvix.test", active: true }]));
ok(!d.ok && d.issues.includes("brevo_not_activated") && d.brevo.sender === "active", "Brevo account not activated is reported, sender verified");
ok(!JSON.stringify(d).includes('"k"'), "the key is never returned");
d = await mailDiag({ MAIL_FROM: "noreply@solvix.test", BREVO_API_KEY: "k" }, brevo({ email: "o@x.test", relay: { enabled: true } }, [{ email: "other@solvix.test", active: true }]));
ok(d.issues.includes("brevo_sender_missing") && d.brevo.relay === true, "sender not added in Brevo");
d = await mailDiag({ MAIL_FROM: "noreply@solvix.test", BREVO_API_KEY: "k" }, brevo({ email: "o@x.test", relay: { enabled: true } }, [{ email: "noreply@solvix.test", active: false }]));
ok(d.issues.includes("brevo_sender_inactive"), "sender added but not confirmed");
d = await mailDiag({ MAIL_FROM: "noreply@solvix.test", BREVO_API_KEY: "k" }, brevo({ status: 401, d: { code: "unauthorized", message: "We have detected you are using an unrecognised IP address 1.2.3.4" } }, null));
ok(d.issues.includes("brevo_ip_blocked"), "IP blocking is recognised");
d = await mailDiag({ MAIL_FROM: "noreply@solvix.test", BREVO_API_KEY: "k" }, brevo({ status: 401, d: { code: "unauthorized", message: "Key not found" } }, null));
ok(d.issues.includes("brevo_key_invalid"), "a wrong key is recognised");
d = await mailDiag({ MAIL_FROM: "Solvix <me@gmail.com>", BREVO_API_KEY: "k", CRON_SECRET: "c" }, brevo({ email: "o@x.test", relay: { enabled: true } }, [{ email: "me@gmail.com", active: true }]));
ok(d.ok && d.warn.includes("free_from") && !d.warn.includes("no_cron"), "all good with a Gmail sender: a warning only");
const resend = (status: number, data: unknown) => async () => J(status, data);
d = await mailDiag({ MAIL_FROM: "noreply@solvix.test", RESEND_API_KEY: "r" }, resend(200, { data: [{ name: "solvix.test", status: "pending" }] }));
ok(d.issues.includes("resend_domain_unverified"), "Resend domain not verified");
d = await mailDiag({ MAIL_FROM: "noreply@gmail.com", RESEND_API_KEY: "r" }, resend(200, { data: [] }));
ok(d.issues.includes("resend_domain_missing") && d.warn.includes("free_from_resend"), "Resend cannot send from Gmail");
d = await mailDiag({ MAIL_FROM: "noreply@solvix.test", RESEND_API_KEY: "r" }, resend(401, { name: "restricted_api_key", message: "This API key is restricted to only send emails" }));
ok(d.ok && d.resend.restricted && d.warn.includes("resend_restricted"), "a send-only Resend key is accepted with a note");
// fallback: Brevo fails, Resend sends
const calls: string[] = [];
const fb = async (u: string) => { calls.push(u); return u.includes("brevo") ? J(400, { message: "Your SMTP account is not yet activated" }) : J(200, { id: "re_1" }); };
const sm = (await import("../supabase/functions/client-manager/shared.js")).sendMail;
const id = await sm({ MAIL_FROM: "a@b.test", BREVO_API_KEY: "k", RESEND_API_KEY: "r", BREVO_URL: "https://brevo.test/send", RESEND_URL: "https://resend.test/emails" }, fb, { to: ["x@y.test"], subject: "s", html: "h" });
ok(id === "re_1" && calls.length === 2, "Brevo failure falls back to Resend");
const both = async (u: string) => u.includes("brevo") ? J(400, { message: "Your SMTP account is not yet activated" }) : J(403, { message: "The solvix.test domain is not verified" });
let msg = ""; try { await sm({ MAIL_FROM: "a@b.test", BREVO_API_KEY: "k", RESEND_API_KEY: "r", BREVO_URL: "https://brevo.test/send", RESEND_URL: "https://resend.test/emails" }, both, { to: ["x@y.test"], subject: "s", html: "h" }); } catch (e) { msg = (e as Error).message; }
ok(/not yet activated/.test(msg) && /Resend: .*not verified/.test(msg), "both fail: both reasons are reported");
msg = ""; try { await sm({ MAIL_FROM: "a@b.test", BREVO_API_KEY: "k", BREVO_URL: "https://brevo.test/send" }, both, { to: ["x@y.test"], subject: "s", html: "h" }); } catch (e) { msg = (e as Error).message; }
ok(msg === "Brevo: Your SMTP account is not yet activated", "Brevo only: the same message as before");
Deno.exit(fail);
