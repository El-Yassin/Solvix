-- NV127 — save with reminders, the formal quotation (QT-YYYY-####) and payment from the client's request page (PROVIDER / site project;
-- does nothing in a client database: everything is guarded by nv_requests).
-- * Save: the client keeps his link and turns e-mail reminders on / off (2, then 5, then 7 days without activity; at most 3).
-- * Quote: once every required file is good, the client issues a formal quotation; it is a frozen copy (input, price, project, seller,
--   buyer, SHA-256) valid 30 days. Issuing again with the same data returns the same quotation; any change supersedes the old one.
-- * Order: from a valid quotation the client chooses (a) a contract accepted with a code sent to his e-mail (NV76 solvix-contract),
--   after which the invoice is issued, or (b) direct payment: he accepts the quotation terms and the invoice is issued at once.
--   The invoice is the NV78 tax invoice (numbering, QR, chained hash) paid on its page through the gateway (solvix-pay / Moyasar).
-- * Paid: the request becomes «paid» and the platform owners are told; preparing the client's space is NV128 (owner approval).
-- Idempotent: safe to run again.

do $m$
declare c record;
begin
if to_regclass('public.nv_requests') is null then return; end if;
for c in select conname from pg_constraint where conrelid = 'public.nv_requests'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%status%' loop
  execute format('alter table public.nv_requests drop constraint %I', c.conname);
end loop;
alter table public.nv_requests add constraint nv_requests_status_check check (status in ('new','contacted','quoted','ordered','paid','won','lost','cancelled'));
alter table public.nv_requests add column if not exists remind boolean not null default true;
alter table public.nv_requests add column if not exists remind_n int not null default 0;
alter table public.nv_requests add column if not exists remind_at timestamptz;
alter table public.nv_requests add column if not exists saved_at timestamptz;
alter table public.nv_requests add column if not exists quote_id uuid;
alter table public.nv_requests add column if not exists contract_id uuid;
alter table public.nv_requests add column if not exists invoice_id uuid;
alter table public.nv_requests add column if not exists pay_mode text;
alter table public.nv_requests add column if not exists ordered_at timestamptz;
alter table public.nv_requests add column if not exists paid_at timestamptz;
alter table public.nv_requests add column if not exists accept jsonb;
alter table public.nv_requests add column if not exists buyer jsonb not null default '{}';
create table if not exists public.nv_quotes(
  id uuid primary key default gen_random_uuid(),
  no text not null unique,
  request_id uuid not null references public.nv_requests(id) on delete restrict,
  ver int not null,
  status text not null default 'issued' check (status in ('issued','superseded','ordered')),
  issued_at timestamptz not null default now(),
  valid_until date not null,
  input jsonb not null, quote jsonb not null, price_ver int not null default 0,
  project jsonb not null default '{}', buyer jsonb not null, seller jsonb not null,
  hash text not null,
  unique (request_id, ver));
alter table public.nv_quotes enable row level security;
revoke all on public.nv_quotes from public, anon, authenticated;
grant all on public.nv_quotes to service_role;
if to_regclass('public.nv_invoices') is not null then
  alter table public.nv_invoices alter column client_id drop not null;
  alter table public.nv_invoices add column if not exists request_id uuid;
end if;
if to_regclass('public.nv_contracts') is not null then
  alter table public.nv_contracts add column if not exists request_id uuid;
  alter table public.nv_contracts add column if not exists customer text;
end if;
end $m$;

-- the seller block of a quotation (the NV78 billing data; «Solvix» until it is filled)
create or replace function public.nv_req_seller() returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare b record;
begin
  begin select * into b from public.nv_billing where id = 1; exception when others then b := null; end;
  if b is null then return jsonb_build_object('name', 'Solvix', 'ready', false); end if;
  return jsonb_build_object('name', coalesce(nullif(b.seller_ar, ''), 'Solvix'), 'name_en', b.seller_en, 'vat_no', b.vat_no, 'cr_no', b.cr_no,
    'address', b.address, 'city', b.city, 'bank', b.bank, 'iban', b.iban, 'footer', b.footer, 'ready', public.nv_vat_ok(b.vat_no) and length(trim(b.seller_ar)) > 0);
end $f$;

-- the public view of one quotation
create or replace function public.nv_req_quote_view(q public.nv_quotes) returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('no', q.no, 'ver', q.ver, 'status', case when q.status = 'issued' and q.valid_until < (now() at time zone 'Asia/Riyadh')::date then 'expired' else q.status end,
    'issued_at', q.issued_at, 'valid_until', q.valid_until, 'input', q.input, 'quote', q.quote, 'project', q.project, 'buyer', q.buyer, 'seller', q.seller, 'hash', q.hash,
    'code', (select code from public.nv_requests where id = q.request_id), 'owner_code', (select owner_code from public.nv_requests where id = q.request_id)) $$;

-- required files of a request: need / good
create or replace function public.nv_req_files_ok(r public.nv_requests) returns boolean language plpgsql stable security definer set search_path=public as $f$
declare need int; good int;
begin
  select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and exists(select 1 from public.nv_request_files f where f.request_id = r.id and f.tpl_id = x->>'id' and f.ok))
    into need, good from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x;
  return need = good;
end $f$;

-- what the request page shows under the steps: save, quotation, order, payment
create or replace function public.nv_request_deal(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes; kj jsonb; ij jsonb;
begin
  r := public.nv_req_by_token(p_token);
  select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
  select jsonb_build_object('no', k.no, 'token', k.token, 'accepted_at', k.accepted_at, 'status', case when k.status = 'sent' and k.expires_at < now() then 'expired' else k.status end)
    into kj from public.nv_contracts k where k.id = r.contract_id;
  select jsonb_build_object('no', i.no, 'token', i.token, 'status', i.status, 'total', i.total, 'paid', i.paid, 'due_date', i.due_date)
    into ij from public.nv_invoices i where i.id = r.invoice_id;
  return jsonb_build_object('status', r.status, 'remind', r.remind, 'saved_at', r.saved_at, 'remind_n', r.remind_n, 'pay_mode', r.pay_mode,
    'ordered_at', r.ordered_at, 'paid_at', r.paid_at, 'buyer', r.buyer, 'files_ok', public.nv_req_files_ok(r),
    'quote', case when q.id is not null then public.nv_req_quote_view(q) end,
    'quotes', coalesce((select jsonb_agg(jsonb_build_object('no', x.no, 'ver', x.ver, 'issued_at', x.issued_at, 'total', x.quote->'total',
        'status', case when x.status = 'issued' and x.valid_until < (now() at time zone 'Asia/Riyadh')::date then 'expired' else x.status end) order by x.ver desc)
      from public.nv_quotes x where x.request_id = r.id), '[]'),
    'contract', kj, 'invoice', ij,
    'seller_ready', coalesce((public.nv_req_seller()->>'ready')::boolean, false),
    'contract_ok', exists(select 1 from public.nv_contract_templates t where t.active and t.kind = case when r.mode = 'rent' then 'licence' else 'service' end));
end $f$;

-- save: keep the link and choose e-mail reminders
create or replace function public.nv_request_save(p_token text, p_remind boolean) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  r := public.nv_req_by_token(p_token);
  update public.nv_requests set saved_at = coalesce(saved_at, now()), remind = coalesce(p_remind, true), remind_n = case when coalesce(p_remind, true) and not remind then 0 else remind_n end where id = r.id;
  return public.nv_request_deal(p_token);
end $f$;

-- the formal quotation: every required file good, the stored price; same data → the same quotation, a change → a new one
create or replace function public.nv_request_quote(p_token text) returns jsonb language plpgsql security definer set search_path=public, extensions as $f$
declare r public.nv_requests; q public.nv_quotes; v_no text; v_n int; v_key text; v_buyer jsonb; v_seller jsonb; v_until date; v_ver int; u uuid;
begin
  r := public.nv_req_by_token(p_token);
  if r.status not in ('new','contacted','quoted') then raise exception 'request closed'; end if;
  perform public.nv_req_reprice(r.id);
  select * into r from public.nv_requests where id = r.id for update;
  if not public.nv_req_files_ok(r) then raise exception 'files incomplete'; end if;
  if r.quote is null or r.quote ? 'error' or coalesce((r.quote->>'total')::numeric, 0) <= 0 then raise exception 'price unavailable'; end if;
  select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
  if q.id is not null and q.status = 'issued' and q.valid_until >= (now() at time zone 'Asia/Riyadh')::date and q.input = r.input and q.quote = r.quote
     and q.price_ver = coalesce(r.price_ver, 0) and q.project = coalesce(r.project, '{}') then
    return public.nv_req_quote_view(q) || jsonb_build_object('reused', true);
  end if;
  if (select count(*) from public.nv_quotes where request_id = r.id and issued_at > now() - interval '1 day') >= 20 then raise exception 'too many quotes'; end if;
  update public.nv_quotes set status = 'superseded' where request_id = r.id and status = 'issued';
  v_seller := public.nv_req_seller();
  v_buyer := jsonb_build_object('name', r.name, 'company', r.company, 'email', r.email, 'phone', r.phone, 'city', r.city, 'owner_code', r.owner_code) || coalesce(r.buyer, '{}');
  v_until := (now() at time zone 'Asia/Riyadh')::date + 30;
  v_ver := coalesce(q.ver, 0) + 1;
  perform pg_advisory_xact_lock(hashtext('nv_quotes'));
  v_key := 'QT-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY');
  insert into public.nv_inv_seq(k, n) values (v_key, 0) on conflict do nothing;
  update public.nv_inv_seq set n = n + 1 where k = v_key returning n into v_n;
  v_no := v_key || '-' || lpad(v_n::text, 4, '0');
  insert into public.nv_quotes(no, request_id, ver, valid_until, input, quote, price_ver, project, buyer, seller, hash)
  values (v_no, r.id, v_ver, v_until, r.input, r.quote, coalesce(r.price_ver, 0), coalesce(r.project, '{}'), v_buyer, v_seller,
    encode(digest(v_no || '|' || r.code || '|' || r.input::text || '|' || r.quote::text || '|' || coalesce(r.project, '{}')::text || '|' || v_until::text, 'sha256'), 'hex'))
  returning * into q;
  update public.nv_requests set quote_id = q.id, status = 'quoted', updated_at = now() where id = r.id;
  begin
    for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
      perform public.nv_push_add(u, 'lead', '📄 عرض سعر ' || q.no, r.code || ' — ' || coalesce(r.company, r.name) || ' — ' || coalesce(r.quote->>'total', '') || ' SAR', '#admin/requests', 'qt-' || r.code);
    end loop;
  exception when others then null; end;
  return public.nv_req_quote_view(q) || jsonb_build_object('reused', false);
end $f$;

-- read a quotation of this request (null = the latest), for printing
create or replace function public.nv_request_quote_get(p_token text, p_no text default null) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes;
begin
  r := public.nv_req_by_token(p_token);
  select * into q from public.nv_quotes where request_id = r.id and (p_no is null or no = p_no) order by ver desc limit 1;
  if q.id is null then raise exception 'quote not found'; end if;
  return public.nv_req_quote_view(q);
end $f$;

-- one NV78 invoice / credit note from ready snapshots (no client account exists yet for a request); internal
create or replace function public.nv_inv_make_snap(p_kind text, p_ref uuid, p_req uuid, p_contract uuid, p_buyer jsonb, p_lines jsonb, p_sub numeric, p_pct numeric,
  p_note text, p_who text) returns public.nv_invoices
language plpgsql security definer set search_path=public, extensions as $f$
declare b public.nv_billing; o public.nv_invoices; v_vat numeric; v_total numeric; v_key text; v_n int; v_no text; v_prev text; v_at timestamptz := now(); v_seller jsonb;
begin
  select * into b from public.nv_billing where id = 1;
  if b.id is null or length(trim(b.seller_ar)) = 0 or not public.nv_vat_ok(b.vat_no) then raise exception 'seller VAT number required'; end if;
  if p_sub is null or p_sub <= 0 then raise exception 'invoice total must be positive'; end if;
  v_vat := round(p_sub * p_pct / 100, 2); v_total := p_sub + v_vat;
  perform pg_advisory_xact_lock(hashtext('nv_invoices'));
  v_key := (case when p_kind = 'credit' then 'CRN-' else 'INV-' end) || to_char(v_at at time zone 'Asia/Riyadh', 'YYYY');
  insert into public.nv_inv_seq(k, n) values (v_key, 0) on conflict do nothing;
  update public.nv_inv_seq set n = n + 1 where k = v_key returning n into v_n;
  v_no := v_key || '-' || lpad(v_n::text, 5, '0');
  select hash into v_prev from public.nv_invoices order by created_at desc, no desc limit 1;
  v_seller := jsonb_build_object('name', b.seller_ar, 'name_en', b.seller_en, 'vat_no', b.vat_no, 'cr_no', b.cr_no, 'address', b.address, 'city', b.city,
    'bank', b.bank, 'iban', b.iban, 'footer', b.footer);
  insert into public.nv_invoices(no, kind, ref_id, client_id, contract_id, request_id, token, issue_at, due_date, seller, buyer, simplified,
      lines, subtotal, vat_pct, vat, total, note, qr, hash, prev_hash, created_by)
    values (v_no, p_kind, p_ref, null, p_contract, p_req, encode(gen_random_bytes(32), 'hex'), v_at, (v_at at time zone 'Asia/Riyadh')::date + b.due_days,
      v_seller, p_buyer, not public.nv_vat_ok(p_buyer->>'vat_no'), p_lines, p_sub, p_pct, v_vat, v_total, coalesce(p_note, ''),
      public.nv_inv_qr(b.seller_ar, b.vat_no, v_at, v_total, v_vat),
      encode(digest(v_no || '|' || to_char(v_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS') || '|' || b.vat_no || '|' || coalesce(p_buyer->>'name', '') || '|' || p_lines::text || '|'
        || v_total::text || '|' || v_vat::text || '|' || coalesce(v_prev, ''), 'sha256'), 'hex'), v_prev, p_who)
    returning * into o;
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_invoices', 'ISSUE', o.id::text, jsonb_build_object('no', o.no, 'total', o.total, 'by', p_who));
  return o;
end $f$;

-- the tax invoice of a request: one line for the quotation total after discounts; internal
create or replace function public.nv_inv_make_req(p_req uuid, p_contract uuid, p_who text) returns public.nv_invoices
language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; q public.nv_quotes; o public.nv_invoices; v_sub numeric; v_name text;
begin
  select * into r from public.nv_requests where id = p_req; if r.id is null then raise exception 'request not found'; end if;
  select * into q from public.nv_quotes where id = r.quote_id; if q.id is null then raise exception 'quote not found'; end if;
  v_sub := round((q.quote->>'after')::numeric, 2);
  v_name := coalesce(nullif(r.buyer->>'legal', ''), nullif(r.company, ''), r.name);
  o := public.nv_inv_make_snap('invoice', null, r.id, p_contract,
    jsonb_build_object('name', v_name, 'contact', r.name, 'email', r.email, 'vat_no', coalesce(r.buyer->>'vat_no', ''), 'cr_no', coalesce(r.buyer->>'cr_no', ''),
      'address', coalesce(r.buyer->>'address', ''), 'city', coalesce(nullif(r.buyer->>'city', ''), r.city, ''), 'owner_code', r.owner_code),
    jsonb_build_array(jsonb_build_object('t', left('خدمات منصة Solvix حسب عرض السعر ' || q.no || ' (الطلب ' || r.code || ')', 200), 'q', 1, 'p', v_sub, 'a', v_sub)),
    v_sub, coalesce((q.quote->>'vat_pct')::numeric, 15), 'عرض السعر ' || q.no || ' — رمز المالك ' || r.owner_code, p_who);
  update public.nv_requests set invoice_id = o.id, updated_at = now() where id = r.id;
  return o;
end $f$;

-- a credit note also works for an invoice issued to a request (no client account yet)
create or replace function public.nv_inv_credit(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; r public.nv_invoices;
begin
  if not public.nv_plat('billing', true) then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not public.nv_plat_cl((select client_id from public.nv_invoices where id = p_id)) then raise exception 'client not allowed' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice already credited'; end if;
  if exists(select 1 from public.nv_payments where invoice_id = o.id and status = 'posted') then raise exception 'void payments first'; end if;
  if o.client_id is null then
    r := public.nv_inv_make_snap('credit', o.id, o.request_id, o.contract_id, o.buyer, o.lines, o.subtotal, o.vat_pct,
      'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), (select email from auth.users where id = auth.uid()));
  else
    r := public.nv_inv_make(o.client_id, o.contract_id, null, o.lines, o.supply_from, o.supply_to, (now() at time zone 'Asia/Riyadh')::date,
      'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), 'credit', o.id, o.vat_pct, (select email from auth.users where id = auth.uid()));
  end if;
  update public.nv_invoices set status = 'credited', reason = trim(p_reason) where id = o.id;
  update public.nv_pay_plan set status = 'planned', invoice_id = null where invoice_id = o.id;
  return to_jsonb(r);
end $$;

-- the client confirms the order from his latest valid quotation: contract (accepted by a code) or direct payment
create or replace function public.nv_request_order(p_token text, p jsonb) returns jsonb language plpgsql security definer set search_path=public, extensions as $f$
declare r public.nv_requests; q public.nv_quotes; tp public.nv_contract_templates; c public.nv_clients; k public.nv_contracts; o public.nv_invoices;
  v_mode text := coalesce(p->>'mode', ''); v_b jsonb; v_legal text; v_vat text; v_sname text := btrim(coalesce(p->'signer'->>'name', '')); v_cap text := left(btrim(coalesce(p->'signer'->>'capacity', '')), 160);
  t jsonb; v_start date; v_end date; v_no text; v_tok text; v_ar text; v_en text; h jsonb; u uuid; v_go text;
begin
  r := public.nv_req_by_token(p_token);
  if v_mode not in ('contract','direct') then raise exception 'invalid mode'; end if;
  select * into r from public.nv_requests where id = r.id for update;
  -- already ordered: the same open step is returned
  if r.status = 'ordered' then
    if r.invoice_id is not null then return public.nv_request_deal(p_token) || jsonb_build_object('go', '#invoice/' || (select token from public.nv_invoices where id = r.invoice_id)); end if;
    if r.contract_id is not null and exists(select 1 from public.nv_contracts where id = r.contract_id and status = 'sent' and expires_at > now()) then
      if v_mode = 'contract' then return public.nv_request_deal(p_token) || jsonb_build_object('go', '#contract/' || (select token from public.nv_contracts where id = r.contract_id)); end if;
      update public.nv_contracts set status = 'void', void_reason = 'اختار العميل الدفع المباشر', otp_hash = null where id = r.contract_id and status = 'sent';
    end if;
  elsif r.status not in ('new','contacted','quoted') then raise exception 'request closed';
  end if;
  select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
  if q.id is null or q.no is distinct from p->>'quote_no' then raise exception 'quote changed'; end if;
  if q.status not in ('issued','ordered') then raise exception 'quote changed'; end if;
  if q.valid_until < (now() at time zone 'Asia/Riyadh')::date then raise exception 'quote expired'; end if;
  if coalesce((p->>'accept')::boolean, false) is not true then raise exception 'acceptance required'; end if;
  if length(v_sname) < 3 then raise exception 'signer name required'; end if;
  v_b := coalesce(p->'buyer', '{}');
  v_legal := left(btrim(coalesce(nullif(v_b->>'legal', ''), nullif(r.company, ''), r.name)), 160);
  v_vat := regexp_replace(coalesce(v_b->>'vat_no', ''), '\s', '', 'g');
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  update public.nv_requests set buyer = jsonb_build_object('legal', v_legal, 'vat_no', v_vat, 'cr_no', left(btrim(coalesce(v_b->>'cr_no', '')), 30),
    'address', left(btrim(coalesce(v_b->>'address', '')), 300), 'city', left(btrim(coalesce(v_b->>'city', r.city, '')), 80)) where id = r.id
    returning * into r;
  begin h := current_setting('request.headers', true)::jsonb; exception when others then h := '{}'; end;
  if v_mode = 'direct' then
    if not coalesce((public.nv_req_seller()->>'ready')::boolean, false) then raise exception 'seller VAT number required'; end if;
    update public.nv_requests set accept = jsonb_build_object('name', left(v_sname, 160), 'capacity', v_cap, 'at', now(), 'quote', q.no, 'hash', q.hash,
      'ip', left(split_part(coalesce(h->>'cf-connecting-ip', h->>'x-forwarded-for', h->>'x-real-ip', ''), ',', 1), 80), 'ua', left(coalesce(h->>'user-agent', ''), 300)) where id = r.id;
    o := public.nv_inv_make_req(r.id, null, 'request ' || r.code);
    update public.nv_requests set status = 'ordered', pay_mode = 'direct', contract_id = null, ordered_at = now(), updated_at = now() where id = r.id;
    v_go := '#invoice/' || o.token;
  else
    select * into tp from public.nv_contract_templates where active and kind = case when r.mode = 'rent' then 'licence' else 'service' end order by version desc limit 1;
    if tp.id is null then raise exception 'contract template missing'; end if;
    v_start := coalesce(case when coalesce(q.project->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$' then (q.project->>'start')::date end, (now() at time zone 'Asia/Riyadh')::date);
    if v_start < (now() at time zone 'Asia/Riyadh')::date then v_start := (now() at time zone 'Asia/Riyadh')::date; end if;
    v_end := case when r.mode = 'rent' then v_start + make_interval(months => greatest(1, coalesce((q.input->>'months')::int, 12)))
      else v_start + make_interval(months => 3 + greatest(0, coalesce((q.input->>'view_months')::int, 0))) end;
    t := public.nv_contract_terms_clean(jsonb_build_object('plan', 'custom', 'model', tp.kind, 'starts_at', v_start, 'ends_at', v_end,
      'modules', case when jsonb_typeof(q.input->'modules') = 'array' then (select jsonb_object_agg(m, true) from jsonb_array_elements_text(q.input->'modules') m) end,
      'fee', q.quote->>'after', 'vat_pct', coalesce(q.quote->>'vat_pct', '15'),
      'payment_method', 'بطاقة / مدى / تحويل', 'payment_schedule', 'دفعة واحدة بعد قبول العقد', 'notes', 'حسب عرض السعر ' || q.no || ' — الطلب ' || r.code)) || jsonb_build_object('model', tp.kind, 'quote_no', q.no, 'request', r.code, 'owner_code', r.owner_code);
    c.name := v_legal; c.contact_name := v_sname;
    perform pg_advisory_xact_lock(hashtext('nv_contract_no'));
    v_no := 'CT-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-' || lpad((coalesce((select count(*) from public.nv_contracts where no like 'CT-' || to_char(now() at time zone 'Asia/Riyadh', 'YYYY') || '-%'), 0) + 1)::text, 4, '0');
    v_tok := encode(gen_random_bytes(32), 'hex');
    v_ar := public.nv_contract_render(tp.body_ar, c, t, v_no); v_en := public.nv_contract_render(tp.body_en, c, t, v_no);
    insert into public.nv_contracts(no, client_id, template_id, kind, token, terms, text_ar, text_en, text_hash, signer_name, signer_capacity, signer_email, signer_mobile, expires_at, created_by, request_id, customer)
    values (v_no, null, tp.id, tp.kind, v_tok, t, v_ar, v_en, encode(digest(v_ar || E'\n--\n' || v_en || E'\n--\n' || t::text, 'sha256'), 'hex'),
      left(v_sname, 160), nullif(v_cap, ''), lower(r.email), r.phone, now() + interval '14 days', 'request ' || r.code, r.id, v_legal)
    returning * into k;
    insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_contracts', 'CREATED', k.id::text, jsonb_build_object('no', k.no, 'request', r.code, 'total', t->>'total'));
    update public.nv_requests set status = 'ordered', pay_mode = 'contract', contract_id = k.id, ordered_at = now(), updated_at = now() where id = r.id;
    v_go := '#contract/' || k.token;
  end if;
  update public.nv_quotes set status = 'ordered' where id = q.id;
  begin
    for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
      perform public.nv_push_add(u, 'lead', '🛒 طلب مؤكد ' || r.code, coalesce(r.company, r.name) || ' — ' || case when v_mode = 'direct' then 'دفع مباشر' else 'عقد بانتظار القبول' end, '#admin/requests', 'ord-' || r.code);
    end loop;
  exception when others then null; end;
  return public.nv_request_deal(p_token) || jsonb_build_object('go', v_go);
end $f$;

-- back to editing before anything was invoiced (a contract not accepted yet is cancelled)
create or replace function public.nv_request_unorder(p_token text) returns jsonb language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests;
begin
  r := public.nv_req_by_token(p_token);
  select * into r from public.nv_requests where id = r.id for update;
  if r.status <> 'ordered' then raise exception 'not ordered'; end if;
  if r.invoice_id is not null then raise exception 'already invoiced'; end if;
  update public.nv_contracts set status = 'void', void_reason = 'عاد العميل لتعديل الطلب', otp_hash = null where id = r.contract_id and status = 'sent';
  update public.nv_quotes set status = 'superseded' where request_id = r.id and status = 'ordered';
  update public.nv_requests set status = 'quoted', pay_mode = null, contract_id = null, ordered_at = null, updated_at = now() where id = r.id;
  return public.nv_request_deal(p_token);
end $f$;

-- solvix-contract (service role): a request's contract was accepted → its invoice (once)
create or replace function public.nv_request_contract_done(p_contract uuid) returns jsonb language plpgsql security definer set search_path=public as $f$
declare k public.nv_contracts; r public.nv_requests; o public.nv_invoices;
begin
  select * into k from public.nv_contracts where id = p_contract;
  if k.id is null or k.request_id is null then raise exception 'not a request contract'; end if;
  if k.status <> 'accepted' then raise exception 'contract not accepted'; end if;
  select * into r from public.nv_requests where id = k.request_id for update;
  if r.invoice_id is not null then select * into o from public.nv_invoices where id = r.invoice_id;
  else o := public.nv_inv_make_req(r.id, k.id, 'contract ' || k.no); end if;
  update public.nv_contracts set activated_at = coalesce(activated_at, now()), activate_error = null where id = k.id;
  return jsonb_build_object('invoice', o.token, 'no', o.no, 'total', o.total);
end $f$;

-- an invoice of a request paid → the request is paid (the owners are told; preparing the space is NV128); credited → back to quoted
create or replace function public.nv_req_inv_trg() returns trigger language plpgsql security definer set search_path=public as $f$
declare r public.nv_requests; u uuid;
begin
  if new.request_id is null or new.status is not distinct from old.status then return new; end if;
  select * into r from public.nv_requests where id = new.request_id;
  if r.id is null then return new; end if;
  if new.status = 'paid' then
    update public.nv_requests set status = 'paid', paid_at = now(), updated_at = now() where id = r.id and status in ('ordered','quoted');
    begin
      for u in select user_id from public.nv_staff where active and role = 'sysadmin' and coalesce(platform, false) loop
        perform public.nv_push_add(u, 'lead', '💳 تم الدفع ' || r.code, coalesce(r.company, r.name) || ' — ' || new.no || ' — بانتظار موافقتك على تجهيز المساحة', '#admin/requests', 'paid-' || r.code);
      end loop;
    exception when others then null; end;
  elsif new.status = 'credited' and r.invoice_id = new.id then
    update public.nv_requests set status = 'quoted', invoice_id = null, contract_id = null, pay_mode = null, ordered_at = null, updated_at = now() where id = r.id and status in ('ordered','paid');
    update public.nv_quotes set status = 'superseded' where request_id = r.id and status = 'ordered';
  end if;
  return new;
end $f$;
do $t$ begin
  if to_regclass('public.nv_invoices') is not null and to_regclass('public.nv_requests') is not null then
    drop trigger if exists nv_req_inv_t on public.nv_invoices;
    create trigger nv_req_inv_t after update of status on public.nv_invoices for each row execute function public.nv_req_inv_trg();
  end if;
end $t$;

-- reminders (solvix-mail, service role): requests without activity for 2, then 5, then 7 days; at most 3; claimed once
create or replace function public.nv_request_remind_claim(p_n int default 20) returns jsonb language plpgsql security definer set search_path=public as $f$
declare out jsonb := '[]'; r public.nv_requests; v_need int; v_good int; q public.nv_quotes;
begin
  for r in select * from public.nv_requests x
      where x.remind and x.status in ('new','contacted','quoted') and x.remind_n < 3 and x.created_at > now() - interval '60 days'
        and x.email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
        and greatest(x.updated_at, coalesce(x.remind_at, '-infinity')) < now() - make_interval(days => case x.remind_n when 0 then 2 when 1 then 5 else 7 end)
      order by x.created_at limit greatest(1, least(100, p_n)) for update skip locked loop
    update public.nv_requests set remind_n = remind_n + 1, remind_at = now() where id = r.id;
    select count(*) filter (where x->>'need' = 'req'), count(*) filter (where x->>'need' = 'req' and exists(select 1 from public.nv_request_files f where f.request_id = r.id and f.tpl_id = x->>'id' and f.ok))
      into v_need, v_good from jsonb_array_elements(public.nv_req_tpls(r.mode, r.kind)) x;
    select * into q from public.nv_quotes where request_id = r.id order by ver desc limit 1;
    out := out || jsonb_build_array(jsonb_build_object('id', r.id, 'code', r.code, 'owner_code', r.owner_code, 'name', r.name, 'to', r.email, 'token', r.token,
      'n', r.remind_n + 1, 'need', v_need, 'good', v_good, 'total', r.quote->'total', 'currency', coalesce(r.quote->>'currency', 'SAR'),
      'quote_no', q.no, 'valid_until', q.valid_until));
  end loop;
  return out;
end $f$;

-- the contract page shows the customer of a request contract and its invoice
create or replace function public.nv_contract_view(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contracts; v_cust text; v_st text; v_pay jsonb;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_contracts where token = p_token; if not found then raise exception 'invalid link'; end if;
  if r.viewed_at is null then update public.nv_contracts set viewed_at = now() where id = r.id; end if;
  select name into v_cust from public.nv_clients where id = r.client_id;
  v_st := case when r.status = 'sent' and r.expires_at < now() then 'expired' else r.status end;
  if r.request_id is not null then
    select jsonb_build_object('request', q.code, 'invoice', i.token, 'invoice_no', i.no, 'status', i.status, 'total', i.total, 'back', '#req/' || q.token)
      into v_pay from public.nv_requests q left join public.nv_invoices i on i.id = q.invoice_id where q.id = r.request_id;
  end if;
  return jsonb_build_object('no', r.no, 'kind', r.kind, 'status', v_st, 'customer', coalesce(v_cust, r.customer), 'terms', r.terms,
    'text_ar', r.text_ar, 'text_en', r.text_en, 'text_hash', r.text_hash, 'expires_at', r.expires_at, 'created_at', r.created_at,
    'signer_name', r.signer_name, 'signer_capacity', r.signer_capacity,
    'signer_email', regexp_replace(r.signer_email, '^(.).*(@.*)$', '\1***\2'),
    'accepted', case when r.status = 'accepted' then jsonb_build_object('at', r.accepted_at, 'name', r.accepted_name, 'capacity', r.accepted_capacity, 'hash', r.accepted_hash, 'activated', r.activated_at is not null) end,
    'pay', v_pay,
    'provider', (select data->'contact' from public.nv_settings where id = 1));
end $$;

-- an invoice mail reaches the request's e-mail when there is no client yet
create or replace function public.nv_inv_mail_get(p_id uuid) returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('id', i.id, 'no', i.no, 'kind', i.kind, 'token', i.token, 'total', i.total, 'vat', i.vat, 'paid', i.paid, 'due_date', i.due_date, 'status', i.status,
    'seller', i.seller->>'name', 'email', coalesce(c.email, i.buyer->>'email'), 'cc', coalesce(c.cc, '{}'), 'name', coalesce(c.name, i.buyer->>'name'), 'contact', coalesce(c.contact_name, i.buyer->>'contact'))
  from public.nv_invoices i left join public.nv_clients c on c.id = i.client_id where i.id = p_id $$;

-- the platform team: the list adds the quotation, the order and the payment
create or replace function public.nv_requests_list(p_days int default 180) returns jsonb language plpgsql stable security definer set search_path=public as $f$
declare r jsonb;
begin
  if not coalesce(public.nv_plat('leads', false), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'code', q.code, 'owner_code', q.owner_code, 'client_id', q.client_id, 'name', q.name, 'company', q.company,
      'email', q.email, 'phone', q.phone, 'city', q.city, 'mode', q.mode, 'kind', q.kind, 'input', q.input, 'total', q.quote->'total', 'quote', q.quote, 'price_ver', q.price_ver,
      'status', q.status, 'note', q.note, 'mailed', q.mailed_at is not null, 'seen_at', q.seen_at, 'created_at', q.created_at, 'handled_at', q.handled_at,
      'project', q.project, 'ready_at', q.ready_at,
      'files', (select coalesce(jsonb_agg(jsonb_build_object('tpl', f.tpl_id, 'ok', f.ok, 'rows', f.rows, 'errors', f.total_errors, 'at', f.at, 'file', f.file_name) order by f.tpl_id), '[]')
                from public.nv_request_files f where f.request_id = q.id),
      'remind', q.remind, 'remind_n', q.remind_n, 'saved_at', q.saved_at, 'pay_mode', q.pay_mode, 'ordered_at', q.ordered_at, 'paid_at', q.paid_at, 'buyer', q.buyer,
      'qt', (select jsonb_build_object('no', x.no, 'status', x.status, 'valid_until', x.valid_until, 'total', x.quote->'total') from public.nv_quotes x where x.request_id = q.id order by x.ver desc limit 1),
      'ct', (select jsonb_build_object('no', k.no, 'status', k.status, 'accepted_at', k.accepted_at) from public.nv_contracts k where k.id = q.contract_id),
      'inv', (select jsonb_build_object('no', i.no, 'status', i.status, 'total', i.total, 'paid', i.paid) from public.nv_invoices i where i.id = q.invoice_id))
      order by q.created_at desc), '[]')
    from public.nv_requests q where q.created_at > now() - make_interval(days => greatest(1, least(3650, $1))) $q$ into r using p_days;
  return r;
end $f$;

do $g$ begin
  revoke all on function public.nv_req_seller(), public.nv_req_quote_view(public.nv_quotes), public.nv_req_files_ok(public.nv_requests),
    public.nv_inv_make_req(uuid, uuid, text), public.nv_inv_make_snap(text, uuid, uuid, uuid, jsonb, jsonb, numeric, numeric, text, text) from public, anon, authenticated;
  revoke all on function public.nv_request_contract_done(uuid), public.nv_request_remind_claim(int) from public, anon, authenticated;
  grant execute on function public.nv_request_contract_done(uuid), public.nv_request_remind_claim(int) to service_role;
  revoke all on function public.nv_request_deal(text), public.nv_request_save(text, boolean), public.nv_request_quote(text), public.nv_request_quote_get(text, text),
    public.nv_request_order(text, jsonb), public.nv_request_unorder(text) from public;
  grant execute on function public.nv_request_deal(text), public.nv_request_save(text, boolean), public.nv_request_quote(text), public.nv_request_quote_get(text, text),
    public.nv_request_order(text, jsonb), public.nv_request_unorder(text) to anon, authenticated;
  revoke all on function public.nv_contract_view(text) from public;
  grant execute on function public.nv_contract_view(text) to anon, authenticated;
  revoke all on function public.nv_inv_mail_get(uuid) from public, anon, authenticated;
  grant execute on function public.nv_inv_mail_get(uuid) to service_role;
  revoke all on function public.nv_requests_list(int) from public, anon;
  grant execute on function public.nv_requests_list(int) to authenticated;
exception when undefined_function or undefined_table or undefined_object then null;
end $g$;
