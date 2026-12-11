#!/usr/bin/env bash
# NV92: runs «solvix-mail» locally (Deno) against a fake Supabase + fake Resend (tests/nv92_mail_mock.ts): the support-ticket mails.
# Needs deno; set DENO to its path.
set -u
export DENO_NO_UPDATE_CHECK=1
DENO=${DENO:-deno}; H=$(cd "$(dirname "$0")/.." && pwd); F=http://127.0.0.1:8000; M=http://127.0.0.1:9913; export NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost
$DENO run -A "$H/tests/nv92_mail_mock.ts" >/dev/null 2>&1 & MP=$!
SUPABASE_URL=$M SUPABASE_ANON_KEY=anon SUPABASE_SERVICE_ROLE_KEY=svc RESEND_API_KEY=re MAIL_FROM='Solvix <r@x.test>' SUPPORT_EMAIL=help@x.test RESEND_URL=$M/emails \
  $DENO run -A "$H/supabase/functions/solvix-mail/index.ts" >/dev/null 2>&1 & FP=$!
trap 'kill $MP $FP 2>/dev/null' EXIT
for i in $(seq 1 90); do curl -s -o /dev/null $M/log && curl -s -o /dev/null -X OPTIONS $F && break; sleep 1; done
fail=0; ok(){ if [ "$1" = 1 ]; then echo "PASS $2"; else echo "FAIL $2"; fail=1; fi; }
c(){ curl -s -X POST $F -H "Authorization: Bearer $1" -H 'content-type: application/json' -d "$2"; }
has(){ case "$1" in *"$2"*) echo 1;; *) echo 0;; esac; }
L(){ curl -s $M/log; }
ID=aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee
ok $(has "$(c anon '{"kind":"support","id":"x"}')" 'invalid request') 'support: a malformed id is refused'
r=$(c anon "{\"kind\":\"support\",\"id\":\"$ID\"}"); l=$(L)
ok $(has "$r" '"sent":true') 'support: a new ticket (no sign-in) mails the support team'
ok $(has "$l" '"to":["plat@x.test","help@x.test"]') 'support: to the platform team + SUPPORT_EMAIL (no @novaro.local)'
h=$(printf '%s' "$l" | python3 -c 'import sys,json;print("".join(x["mail"]["subject"]+x["mail"]["html"] for x in json.load(sys.stdin) if "mail" in x))')
ok $(( $(has "$h" '&lt;script&gt;') && ! $(has "$h" '<script>') && $(has "$h" 'عاجل') && $(has "$h" 'شركة العميل') )) 'support: escaped, urgent flag, client name'
ok $(has "$(c anon "{\"kind\":\"support\",\"id\":\"$ID\"}")" '"sent":false') 'support: mailed only once'
ok $(has "$(c owner "{\"kind\":\"support_reply\",\"id\":\"$ID\"}")" 'not allowed') 'support_reply: only the support team'
r=$(c team "{\"kind\":\"support_reply\",\"id\":\"$ID\"}"); l=$(L)
ok $(( $(has "$r" '"sent":true') && $(has "$l" '"to":["ahmed@client.test"]') && $(has "$l" 'SUP-2026-0001') && $(has "$l" '&lt;i&gt;') )) 'support_reply: the answer goes to the requester (escaped)'
ok $(has "$(c team "{\"kind\":\"support_reply\",\"id\":\"$ID\"}")" '"sent":false') 'support_reply: each answer mailed once'
exit $fail
