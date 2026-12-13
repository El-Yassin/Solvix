// NV106: Edge Function solvix-push — payload encryption (decrypted back per RFC 8291), VAPID signature, claim → send → result, hook check.
// Run: deno run -A tests/nv106_fn_test.ts
Deno.env.set('NV_PUSH_NO_SERVE', '1');
const { encrypt, vapidHeader, vapidKey, run, handle } = await import('../supabase/functions/solvix-push/index.ts');
let pass = 0, fail = 0;
const ok = (c, m) => { if (c) { pass++; console.log('PASS ' + m); } else { fail++; console.log('FAIL ' + m); } };
const enc = new TextEncoder(), dec = new TextDecoder();
const b64u = (b) => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const unb64u = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4)), (c) => c.charCodeAt(0));
const cat = (...a) => { const o = new Uint8Array(a.reduce((s, x) => s + x.length, 0)); let p = 0; for (const x of a) { o.set(x, p); p += x.length; } return o; };
async function hkdf(salt, ikm, info, len) { const k = await crypto.subtle.importKey('raw', ikm, 'HKDF', false, ['deriveBits']); return new Uint8Array(await crypto.subtle.deriveBits({ name: 'HKDF', hash: 'SHA-256', salt, info }, k, len * 8)); }
// a browser subscription: ECDH key pair + 16-byte auth secret
const ua = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveBits']);
const uaPub = new Uint8Array(await crypto.subtle.exportKey('raw', ua.publicKey)); const authS = crypto.getRandomValues(new Uint8Array(16));
const sub = { endpoint: 'https://push.test/abc', p256dh: b64u(uaPub), auth: b64u(authS) };
async function decrypt(body) {
  const salt = body.slice(0, 16), idlen = body[20], as = body.slice(21, 21 + idlen), ct = body.slice(21 + idlen);
  const asKey = await crypto.subtle.importKey('raw', as, { name: 'ECDH', namedCurve: 'P-256' }, false, []);
  const shared = new Uint8Array(await crypto.subtle.deriveBits({ name: 'ECDH', public: asKey }, ua.privateKey, 256));
  const ikm = await hkdf(authS, shared, cat(enc.encode('WebPush: info\0'), uaPub, as), 32);
  const cek = await hkdf(salt, ikm, enc.encode('Content-Encoding: aes128gcm\0'), 16), nonce = await hkdf(salt, ikm, enc.encode('Content-Encoding: nonce\0'), 12);
  const k = await crypto.subtle.importKey('raw', cek, 'AES-GCM', false, ['decrypt']);
  const pt = new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: nonce }, k, ct));
  return dec.decode(pt.slice(0, pt.lastIndexOf(2)));
}
const msg = JSON.stringify({ title: '✅ أصول بانتظار اعتمادك', body: 'مكيف — مدرسة النور' });
ok(await decrypt(await encrypt(msg, sub.p256dh, sub.auth)) === msg, 'the browser can decrypt the Arabic payload (aes128gcm)');
// VAPID keys as the browser setup makes them
const vk = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
const pub = b64u(await crypto.subtle.exportKey('raw', vk.publicKey)), priv = (await crypto.subtle.exportKey('jwk', vk.privateKey)).d;
const h = await vapidHeader(sub.endpoint, await vapidKey(pub, priv), pub, 'mailto:a@b.c');
const [t, k] = h.slice(6).split(', k='); const [a, b, s] = t.slice(2).split('.');
ok(k === pub && JSON.parse(dec.decode(unb64u(b))).aud === 'https://push.test', 'VAPID header carries the public key and the push service origin');
ok(await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, vk.publicKey, unb64u(s), enc.encode(a + '.' + b)), 'the VAPID token is signed with the private key');
// the whole run against a fake database and push service
const calls = [], results = [];
const goneSub = { endpoint: 'https://push.test/gone', p256dh: sub.p256dh, auth: sub.auth };
let claimed = 0;
const fake = async (url, o) => {
  calls.push(url);
  if (url.endsWith('/rpc/nv_push_secrets')) return Response.json({ hook: 'h'.repeat(48), vapid: priv, pub, subject: 'mailto:x@y.z', enabled: true });
  if (url.endsWith('/rpc/nv_push_claim')) return Response.json(claimed++ ? [] : [{ id: 7, kind: 'appr', title: 'T', body: 'B', url: '#admin/approvals', tag: 'appr', subs: [sub, goneSub] }]);
  if (url.endsWith('/rpc/nv_push_result')) { results.push(JSON.parse(o.body).p); return Response.json({ ok: 1 }); }
  if (url === sub.endpoint) { ok(o.headers['Content-Encoding'] === 'aes128gcm' && o.headers.Authorization.startsWith('vapid t='), 'sent encrypted with a VAPID header');
    const p = JSON.parse(await decrypt(new Uint8Array(o.body))); ok(p.title === 'T' && p.url === '#admin/approvals' && p.id === 7, 'the device receives title, link and id'); return new Response('', { status: 201 }); }
  if (url === goneSub.endpoint) return new Response('gone', { status: 410 });
  return new Response('?', { status: 404 });
};
const env = { SUPABASE_URL: 'https://db.test', SUPABASE_SERVICE_ROLE_KEY: 'service' };
const r = await run(env, fake);
ok(r.taken === 1 && r.delivered === 1, 'one row taken and delivered');
ok(results[0][0].ok === true && results[0][0].gone[0] === goneSub.endpoint, 'the result reports the delivery and the gone device');
ok((await handle(new Request('https://f/', { method: 'POST', headers: { 'x-nv-hook': 'wrong' } }), env, fake)).status === 403, 'a call without the right hook secret is refused');
claimed = 0;
ok((await handle(new Request('https://f/', { method: 'POST', headers: { 'x-nv-hook': 'h'.repeat(48) } }), env, fake)).status === 200, 'the database call with the hook secret runs');
console.log(`${pass} passed, ${fail} failed`); if (fail) Deno.exit(1);
