# Solvix NV138 local staging acceptance
Use from the NV138 release feature branch with Node 20.11+ (Linux x64).
From repository root:
```sh
cd tests/staging
npm ci --ignore-scripts --no-audit --no-fund
npm test
```
The pinned Chromium package supplies a local executable. For another OS or installed Chromium, set CHROMIUM_PATH explicitly.
The runner creates an ephemeral PostgreSQL WASM database using PGlite and pgcrypto. Supabase-specific roles, Auth/Storage metadata are synthetic stubs, and browser calls are intercepted locally. No production credentials, projects, emails, invoices or live API calls are required.
The SQL suites check both migrations, role grants, code replay, failed/expired codes, per-email rate and attempts, duplicate email allocation, billing snapshot (partial/mismatched/credited rejected and matching paid invoice accepted), active/expired/paid metrics. The browser suites test demo, UI signup and journey stages.
Do not run synthetic SQL fixtures against a production Supabase database. These tests are not an exact substitute for a live isolated Supabase project, actual concurrent requests, cross-project data and Edge Function integration, mail provider, or payment sandbox. PGlite 0.6.3 reports PostgreSQL 19.0; production engine/version may differ.
