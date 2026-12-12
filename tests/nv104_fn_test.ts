// NV104: geoResolve of solvix-mail follows a Google Maps short link only through Google hosts. Run: deno run -A tests/nv104_fn_test.ts
(Deno as any).serve = () => ({});
const { geoResolve } = await import("../supabase/functions/solvix-mail/index.ts");
let fail = 0; const ok = (c: boolean, m: string) => { console.log((c ? "PASS " : "FAIL ") + m); if (!c) fail++; };
const res = (status: number, loc?: string, body = "") => new Response(body, { status, headers: loc ? { location: loc } : {} });
const seq = (list: Response[]) => { const calls: string[] = []; return { calls, f: async (u: string) => { calls.push(u); return list.shift()!; } }; };
let s = seq([res(302, "https://www.google.com/maps/place/x/@26.3301234,43.9712345,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x1!8m2!3d26.3305!4d43.9715"), res(200, undefined, "<html>")]);
let r = await geoResolve("https://maps.app.goo.gl/LNzeWLLWtHeHDcCh9", s.f);
ok(r.urls.length === 2 && /!3d26\.3305!4d43\.9715/.test(r.urls[1]), "short link → full Google Maps address");
s = seq([res(302, "https://consent.google.com/ml?continue=https://www.google.com/maps/place/@24.7136,46.6753,15z"), res(200, undefined, "")]);
r = await geoResolve("https://maps.app.goo.gl/abc", s.f);
ok(decodeURIComponent(r.urls[1]).includes("@24.7136,46.6753"), "consent page keeps the target address");
s = seq([res(302, "https://www.google.com/maps?cid=123"), res(200, undefined, 'x "https://maps.google.com/maps/api/staticmap?center=21.4225%2C39.8262&zoom=15" y')]);
r = await geoResolve("https://maps.app.goo.gl/c", s.f);
ok(r.hits[0] === "21.4225,39.8262", "coordinates found in the final page");
let err = ""; s = seq([res(302, "https://evil.example/x")]);
try { await geoResolve("https://maps.app.goo.gl/d", s.f); } catch (e) { err = String(e); }
ok(/outside Google/.test(err), "a redirect outside Google is refused");
err = ""; try { await geoResolve("https://example.com/x", s.f); } catch (e) { err = String(e); }
ok(/not a Google Maps short link/.test(err), "only short Google Maps links are accepted");
s = seq(Array.from({ length: 10 }, (_, i) => res(302, "https://maps.app.goo.gl/l" + i)));
r = await geoResolve("https://maps.app.goo.gl/l", s.f);ok(s.calls.length === 6, "at most 6 hops");
console.log(fail ? fail + " failed" : "6 NV104 function tests passed"); if (fail) Deno.exit(1);
