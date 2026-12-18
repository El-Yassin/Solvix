#!/usr/bin/env bash
# NV65: runs the Edge Function «solvix-mail» locally (Deno) against a fake Supabase + fake Resend (tests/nv65_mail_mock.ts):
# the customer-request mail (no sign-in, once, escaped, recipients), the weekly report (due / once / from the daily call / cron / manual).
# Needs deno (e.g. `npm i deno` → node_modules/.bin/deno); set DENO to its path.
set -u
export DENO_NO_UPDATE_CHECK=1
DENO=${DENO:-deno}; H=$(cd "$(dirname "$0")/.." && pwd); F=http://127.0.0.1:8000; M=http://127.0.0.1:9912; export NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost
$DENO run -A "$H/tests/nv65_mail_mock.ts" >/dev/null 2>&1 & MP=$!
SUPABASE_URL=$M SUPABASE_ANON_KEY=anon SUPABASE_SERVICE_ROLE_KEY=svc RESEND_API_KEY=re MAIL_FROM='Solvix <r@x.test>' CRON_SECRET=cs RESEND_URL=$M/emails \
  $DENO run -A "$H/supabase/functions/solvix-mail/index.ts" >/dev/null 2>&1 & FP=$!
trap 'kill $MP $FP 2>/dev/null' EXIT
for i in $(seq 1 90); do curl -s -o /dev/null $M/log && curl -s -o /dev/null -X OPTIONS $F && break; sleep 1; done
fail=0; ok(){ if [ "$1" = 1 ]; then echo "PASS $2"; else echo "FAIL $2"; fail=1; fi; }
c(){ curl -s -X POST $F -H "Authorization: Bearer $1" -H 'content-type: application/json' ${3:+-H "x-cron-secret: $3"} -d "$2"; }
has(){ case "$1" in *"$2"*) echo 1;; *) echo 0;; esac; }
L(){ curl -s $M/log; }
ok $(has "$(c anon '{"kind":"lead","id":"x"}')" 'invalid request') 'lead: a malformed id is refused'
r=$(c anon '{"kind":"lead","id":"11111111-2222-3333-4444-555555555555"}'); l=$(L)
ok $(has "$r" '"sent":true') 'lead: a visitor (no sign-in) triggers the mail'
ok $(( $(has "$l" '"to":["admin@x.test","sales@x.test"]') )) 'lead: to the Admins + the contact e-mail (no @novaro.local)'
h=$(printf '%s' "$l" | python3 -c 'import sys,json;print("".join(x["mail"]["html"] for x in json.load(sys.stdin) if "mail" in x))')
ok $(( $(has "$h" '&lt;script&gt;') && ! $(has "$h" '<script>') )) 'lead: the visitor text is escaped in the mail body'
ok $(has "$(c anon '{"kind":"lead","id":"11111111-2222-3333-4444-555555555555"}')" '"sent":false') 'lead: mailed only once'
r=$(c anon '{"kind":"request","id":"99999999-2222-3333-4444-555555555555"}'); l=$(L)
h=$(printf '%s' "$l" | python3 -c 'import sys,json;print("".join(x["mail"]["html"] for x in json.load(sys.stdin) if "mail" in x and "RQ-" in x["mail"].get("subject","")))')
ok $(( $(has "$r" '"sent":true') && $(has "$l" '"to":["client@y.test"]') )) 'request (NV125): the visitor gets his own mail, no sign-in'
ok $(( $(has "$h" 'CL-0042') && $(has "$h" 'https://el-yassin.github.io/Solvix/#req/aaaa') && $(has "$h" 'أحمد &lt;i&gt;') )) 'request: owner code + private link on the site address, name escaped'
ok $(has "$(c anon '{"kind":"request","id":"99999999-2222-3333-4444-555555555555"}')" '"sent":false') 'request: mailed only once'
r=$(c anon '{"kind":"req_remind"}'); l=$(L)
h=$(printf '%s' "$l" | python3 -c 'import sys,json;print("".join(x["mail"]["html"] for x in json.load(sys.stdin) if "mail" in x))')
ok $(( $(has "$r" '"sent":1') && $(has "$l" '"to":["noura@y.test"]') && ! $(has "$l" 'not-a-mail') )) 'req_remind (NV127): the due reminders go out, no sign-in, bad addresses skipped'
ok $(( $(has "$h" 'بقي <b>1</b> ملف مطلوب') && $(has "$h" '#req/bbbb') && $(has "$h" 'نورة &lt;u&gt;') )) 'req_remind: what is left, the private link, the name escaped'
ok $(has "$(c anon '{"kind":"req_remind"}')" '"sent":0') 'req_remind: a claimed reminder is not sent again'
ok $(has "$(c tech '{"kind":"weekly_now"}')" 'not allowed') 'weekly_now: a field supervisor is refused'
r=$(c owner '{"kind":"weekly_now"}'); l=$(L)
ok $(( $(has "$r" '"ok":true') && $(has "$l" 'التقرير الأسبوعي') && $(has "$l" '40%') && $(has "$l" 'أحمد &lt;b&gt;') )) 'weekly_now: the report is sent (40% done, supervisors, escaped)'
ok $(has "$(c owner '{"kind":"weekly_now"}')" 'wait 10 minutes') 'weekly_now: at most every 10 minutes'
ok $(has "$(c anon '{"kind":"weekly"}' bad)" 'not allowed') 'weekly: cron without the right secret is refused'
r=$(c anon '{"kind":"sub_reminder"}' cs); l=$(L)
ok $(( $(has "$r" '"weekly":{"sent":true') && $(has "$l" '"mark"') )) 'the daily call also sends the weekly report when due'
ok $(has "$(c anon '{"kind":"weekly"}' cs)" '"sent":false') 'weekly: not sent twice in the same week'
curl -s $M/reset >/dev/null
ok $(has "$(c anon '{"kind":"weekly"}' cs)" '"sent":true') 'weekly: pg_cron with the secret sends it'
exit $fail
