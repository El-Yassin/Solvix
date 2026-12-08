-- NV78 — phase 5: tax invoices with VAT (QR of the simplified tax invoice), payments by every method, payment plans, onboarding.
-- Provider (central) project: the seller data, the invoices of every client, their payments and payment plans.
-- Issued invoices are never edited or deleted: a mistake is corrected with a credit note (إشعار دائن); numbers have no gaps.
-- Card / mada / Apple Pay go through the gateway Edge Function solvix-pay (Moyasar); bank transfer and the rest are recorded here.
-- Idempotent: safe to run again. Harmless in a client database (the tables stay empty there).
begin;

create table if not exists public.nv_billing(
  id int primary key default 1 check (id = 1),
  seller_ar text not null default '', seller_en text not null default '',
  vat_no text not null default '', cr_no text not null default '',
  address text not null default '', city text not null default '',
  bank text not null default '', iban text not null default '',
  due_days int not null default 7 check (due_days between 0 and 120),
  vat_pct numeric not null default 15 check (vat_pct between 0 and 100),
  footer text not null default '',
  gateway boolean not null default false,
  updated_at timestamptz not null default now(), updated_by text);
insert into public.nv_billing(id) values (1) on conflict do nothing;

create table if not exists public.nv_inv_seq(k text primary key, n int not null default 0);

do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists vat_no text not null default '';
    alter table public.nv_clients add column if not exists cr_no text not null default '';
    alter table public.nv_clients add column if not exists address text not null default '';
    alter table public.nv_clients add column if not exists city text not null default '';
    alter table public.nv_clients add column if not exists onboard jsonb not null default '{}';
  end if;
end $do$;

create table if not exists public.nv_invoices(
  id uuid primary key default gen_random_uuid(),
  no text not null unique,
  kind text not null default 'invoice' check (kind in ('invoice','credit')),
  ref_id uuid references public.nv_invoices(id),
  client_id uuid not null references public.nv_clients(id) on delete restrict,
  contract_id uuid, plan_id uuid,
  token text not null unique,
  issue_at timestamptz not null default now(),
  supply_from date, supply_to date, due_date date,
  seller jsonb not null, buyer jsonb not null, simplified boolean not null default true,
  lines jsonb not null,
  subtotal numeric(14,2) not null, vat_pct numeric not null, vat numeric(14,2) not null, total numeric(14,2) not null,
  paid numeric(14,2) not null default 0,
  status text not null default 'issued' check (status in ('issued','partial','paid','credited')),
  note text not null default '', reason text,
  qr text not null, hash text not null, prev_hash text,
  sent_at timestamptz, viewed_at timestamptz,
  pay_gid text, pay_url text, pay_amount numeric(14,2), pay_at timestamptz,
  created_at timestamptz not null default now(), created_by text);
create index if not exists nv_invoices_client on public.nv_invoices(client_id);
create index if not exists nv_invoices_gid on public.nv_invoices(pay_gid);

create table if not exists public.nv_payments(
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.nv_invoices(id) on delete restrict,
  amount numeric(14,2) not null check (amount > 0),
  method text not null check (method in ('bank','card','mada','applepay','stcpay','cash','cheque','other')),
  ref text not null default '',
  paid_on date not null default ((now() at time zone 'Asia/Riyadh')::date),
  note text not null default '', gateway_id text unique,
  status text not null default 'posted' check (status in ('posted','void')),
  void_reason text, created_at timestamptz not null default now(), created_by text);
create index if not exists nv_payments_inv on public.nv_payments(invoice_id);

create table if not exists public.nv_pay_plan(
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.nv_clients(id) on delete restrict,
  contract_id uuid, seq int not null, due_date date not null, label text not null,
  amount numeric(14,2) not null check (amount >= 0),
  invoice_id uuid references public.nv_invoices(id),
  status text not null default 'planned' check (status in ('planned','invoiced','skipped')),
  created_at timestamptz not null default now(), created_by text);
create index if not exists nv_pay_plan_client on public.nv_pay_plan(client_id);

alter table public.nv_billing enable row level security;
alter table public.nv_inv_seq enable row level security;
alter table public.nv_invoices enable row level security;
alter table public.nv_payments enable row level security;
alter table public.nv_pay_plan enable row level security;
revoke all on public.nv_billing, public.nv_inv_seq, public.nv_invoices, public.nv_payments, public.nv_pay_plan from public, anon, authenticated;
grant all on public.nv_billing, public.nv_inv_seq, public.nv_invoices, public.nv_payments, public.nv_pay_plan to service_role;

-- ---------- helpers ----------
create or replace function public.nv_vat_ok(v text) returns boolean language sql immutable as $$ select coalesce(v,'') ~ '^3[0-9]{13}3$' $$;
-- one TLV field of the e-invoice QR (tag, byte length, UTF-8 value); every value here is < 256 bytes
create or replace function public.nv_tlv(p_tag int, p_v text) returns bytea language sql immutable as $$
  select set_byte('\x00'::bytea, 0, p_tag) || set_byte('\x00'::bytea, 0, octet_length(convert_to(coalesce(p_v,''),'UTF8'))) || convert_to(coalesce(p_v,''),'UTF8') $$;
-- QR of a simplified tax invoice (phase 1 fields): seller name, VAT number, time stamp, total with VAT, VAT
create or replace function public.nv_inv_qr(p_seller text, p_vat_no text, p_at timestamptz, p_total numeric, p_vat numeric) returns text
language sql immutable as $$
  select replace(encode(public.nv_tlv(1, left(coalesce(p_seller,''), 100)) || public.nv_tlv(2, p_vat_no)
    || public.nv_tlv(3, to_char(p_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
    || public.nv_tlv(4, to_char(p_total, 'FM9999999999990.00')) || public.nv_tlv(5, to_char(p_vat, 'FM9999999999990.00')), 'base64'), E'\n', '') $$;

create or replace function public.nv_inv_refresh(p_id uuid) returns void
language plpgsql security definer set search_path=public as $$
declare v_paid numeric;
begin
  select coalesce(sum(amount),0) into v_paid from public.nv_payments where invoice_id = p_id and status = 'posted';
  update public.nv_invoices set paid = v_paid,
    status = case when status = 'credited' then 'credited' when v_paid >= total then 'paid' when v_paid > 0 then 'partial' else 'issued' end
  where id = p_id;
end $$;

-- makes one invoice / credit note: cleaned lines, VAT, sequential number, chained fingerprint, QR
create or replace function public.nv_inv_make(p_client uuid, p_contract uuid, p_plan uuid, p_lines jsonb, p_from date, p_to date, p_due date,
  p_note text, p_kind text, p_ref uuid, p_vat_pct numeric, p_who text) returns public.nv_invoices
language plpgsql security definer set search_path=public, extensions as $$
declare b public.nv_billing; c public.nv_clients; r public.nv_invoices; l jsonb; v_lines jsonb := '[]'; v_sub numeric := 0; v_q numeric; v_p numeric; v_a numeric;
  v_pct numeric; v_vat numeric; v_total numeric; v_key text; v_n int; v_no text; v_prev text; v_at timestamptz := now(); v_buyer jsonb; v_seller jsonb;
begin
  select * into b from public.nv_billing where id = 1;
  if b.id is null or length(trim(b.seller_ar)) = 0 or not public.nv_vat_ok(b.vat_no) then raise exception 'seller VAT number required'; end if;
  select * into c from public.nv_clients where id = p_client; if c.id is null then raise exception 'client not found'; end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 or jsonb_array_length(p_lines) > 50 then raise exception 'invoice lines required'; end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    if length(trim(coalesce(l->>'t',''))) = 0 then raise exception 'line description required'; end if;
    v_q := coalesce(nullif(l->>'q','')::numeric, 1); v_p := coalesce(nullif(l->>'p','')::numeric, 0);
    if v_q <= 0 or v_p < 0 then raise exception 'invalid line amount'; end if;
    v_p := round(v_p, 2); v_a := round(v_q * v_p, 2); v_sub := v_sub + v_a;
    v_lines := v_lines || jsonb_build_array(jsonb_build_object('t', left(trim(l->>'t'), 200), 'q', v_q, 'p', v_p, 'a', v_a));
  end loop;
  if v_sub <= 0 then raise exception 'invoice total must be positive'; end if;
  v_pct := coalesce(p_vat_pct, b.vat_pct); if v_pct < 0 or v_pct > 100 then raise exception 'invalid vat'; end if;
  v_vat := round(v_sub * v_pct / 100, 2); v_total := v_sub + v_vat;
  if p_from is not null and p_to is not null and p_to < p_from then raise exception 'end before start'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_invoices'));
  v_key := (case when p_kind = 'credit' then 'CRN-' else 'INV-' end) || to_char(v_at at time zone 'Asia/Riyadh', 'YYYY');
  insert into public.nv_inv_seq(k, n) values (v_key, 0) on conflict do nothing;
  update public.nv_inv_seq set n = n + 1 where k = v_key returning n into v_n;
  v_no := v_key || '-' || lpad(v_n::text, 5, '0');
  select hash into v_prev from public.nv_invoices order by created_at desc, no desc limit 1;
  v_seller := jsonb_build_object('name', b.seller_ar, 'name_en', b.seller_en, 'vat_no', b.vat_no, 'cr_no', b.cr_no, 'address', b.address, 'city', b.city,
    'bank', b.bank, 'iban', b.iban, 'footer', b.footer);
  v_buyer := jsonb_build_object('name', c.name, 'contact', c.contact_name, 'email', c.email, 'vat_no', coalesce(c.vat_no,''), 'cr_no', coalesce(c.cr_no,''),
    'address', coalesce(c.address,''), 'city', coalesce(c.city,''));
  insert into public.nv_invoices(no, kind, ref_id, client_id, contract_id, plan_id, token, issue_at, supply_from, supply_to, due_date, seller, buyer, simplified,
      lines, subtotal, vat_pct, vat, total, note, qr, hash, prev_hash, created_by)
    values (v_no, coalesce(p_kind,'invoice'), p_ref, c.id, p_contract, p_plan, encode(gen_random_bytes(32), 'hex'), v_at, p_from, p_to,
      coalesce(p_due, ((v_at at time zone 'Asia/Riyadh')::date + b.due_days)), v_seller, v_buyer, not public.nv_vat_ok(c.vat_no),
      v_lines, v_sub, v_pct, v_vat, v_total, coalesce(p_note,''),
      public.nv_inv_qr(b.seller_ar, b.vat_no, v_at, v_total, v_vat),
      encode(digest(v_no || '|' || to_char(v_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS') || '|' || b.vat_no || '|' || c.name || '|' || v_lines::text || '|'
        || v_total::text || '|' || v_vat::text || '|' || coalesce(v_prev,''), 'sha256'), 'hex'), v_prev, p_who)
    returning * into r;
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_invoices', 'ISSUE', r.id::text, jsonb_build_object('no', r.no, 'total', r.total, 'by', p_who));
  return r;
end $$;
revoke all on function public.nv_inv_make(uuid,uuid,uuid,jsonb,date,date,date,text,text,uuid,numeric,text) from public, anon, authenticated;
revoke all on function public.nv_inv_refresh(uuid) from public, anon, authenticated;

-- ---------- platform owner ----------
create or replace function public.nv_billing_get() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return (select to_jsonb(b) from public.nv_billing b where id = 1);
end $$;
create or replace function public.nv_billing_set(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_vat text := regexp_replace(coalesce(p->>'vat_no',''), '\s', '', 'g'); v_iban text := upper(regexp_replace(coalesce(p->>'iban',''), '\s', '', 'g'));
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  if v_iban <> '' and v_iban !~ '^SA[0-9]{22}$' then raise exception 'invalid IBAN'; end if;
  update public.nv_billing set seller_ar = left(trim(coalesce(p->>'seller_ar', seller_ar)), 160), seller_en = left(trim(coalesce(p->>'seller_en', seller_en)), 160),
    vat_no = v_vat, cr_no = left(trim(coalesce(p->>'cr_no', cr_no)), 30), address = left(trim(coalesce(p->>'address', address)), 300), city = left(trim(coalesce(p->>'city', city)), 80),
    bank = left(trim(coalesce(p->>'bank', bank)), 120), iban = v_iban, footer = left(coalesce(p->>'footer', footer), 600),
    due_days = coalesce(nullif(p->>'due_days','')::int, due_days), vat_pct = coalesce(nullif(p->>'vat_pct','')::numeric, vat_pct),
    gateway = coalesce((p->>'gateway')::boolean, gateway), updated_at = now(), updated_by = (select email from auth.users where id = auth.uid())
  where id = 1;
  return public.nv_billing_get();
end $$;
-- the buyer's tax data (a buyer with a VAT number gets a standard tax invoice, else a simplified one)
create or replace function public.nv_client_tax_set(p_client uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v_vat text := regexp_replace(coalesce(p->>'vat_no',''), '\s', '', 'g');
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_vat <> '' and not public.nv_vat_ok(v_vat) then raise exception 'invalid VAT number'; end if;
  update public.nv_clients set vat_no = v_vat, cr_no = left(trim(coalesce(p->>'cr_no','')), 30), address = left(trim(coalesce(p->>'address','')), 300),
    city = left(trim(coalesce(p->>'city','')), 80) where id = p_client;
  if not found then raise exception 'client not found'; end if;
  return (select jsonb_build_object('id', id, 'vat_no', vat_no, 'cr_no', cr_no, 'address', address, 'city', city) from public.nv_clients where id = p_client);
end $$;
create or replace function public.nv_inv_issue(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices; v_client uuid := nullif(p->>'client_id','')::uuid; v_contract uuid := nullif(p->>'contract_id','')::uuid;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if v_contract is not null and not exists(select 1 from public.nv_contracts where id = v_contract and client_id = v_client) then raise exception 'contract not found'; end if;
  r := public.nv_inv_make(v_client, v_contract, null, p->'lines', nullif(p->>'supply_from','')::date, nullif(p->>'supply_to','')::date, nullif(p->>'due_date','')::date,
    p->>'note', 'invoice', null, nullif(p->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
  return to_jsonb(r);
end $$;
-- a credit note cancels an unpaid invoice (issued invoices are never edited or deleted)
create or replace function public.nv_inv_credit(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; r public.nv_invoices;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice already credited'; end if;
  if exists(select 1 from public.nv_payments where invoice_id = o.id and status = 'posted') then raise exception 'void payments first'; end if;
  r := public.nv_inv_make(o.client_id, o.contract_id, null, o.lines, o.supply_from, o.supply_to, (now() at time zone 'Asia/Riyadh')::date,
    'إشعار دائن للفاتورة ' || o.no || ' — ' || trim(p_reason), 'credit', o.id, o.vat_pct, (select email from auth.users where id = auth.uid()));
  update public.nv_invoices set status = 'credited', reason = trim(p_reason) where id = o.id;
  update public.nv_pay_plan set status = 'planned', invoice_id = null where invoice_id = o.id;
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_add(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; v_amt numeric := round(coalesce(nullif(p->>'amount','')::numeric, 0), 2); r public.nv_payments;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  select * into o from public.nv_invoices where id = nullif(p->>'invoice_id','')::uuid for update; if o.id is null then raise exception 'invoice not found'; end if;
  if o.kind <> 'invoice' or o.status = 'credited' then raise exception 'invoice credited'; end if;
  if v_amt <= 0 then raise exception 'invalid amount'; end if;
  if v_amt > o.total - o.paid then raise exception 'more than remaining'; end if;
  if coalesce(p->>'method','') not in ('bank','card','mada','applepay','stcpay','cash','cheque','other') then raise exception 'invalid method'; end if;
  insert into public.nv_payments(invoice_id, amount, method, ref, paid_on, note, created_by)
    values (o.id, v_amt, p->>'method', left(trim(coalesce(p->>'ref','')), 120), coalesce(nullif(p->>'paid_on','')::date, (now() at time zone 'Asia/Riyadh')::date),
      left(coalesce(p->>'note',''), 300), (select email from auth.users where id = auth.uid())) returning * into r;
  perform public.nv_inv_refresh(o.id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT', r.id::text, jsonb_build_object('invoice', o.no, 'amount', v_amt, 'method', r.method));
  return to_jsonb(r);
end $$;
create or replace function public.nv_pay_void(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_payments;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_payments set status = 'void', void_reason = trim(p_reason) where id = p_id and status = 'posted' returning * into r;
  if r.id is null then raise exception 'payment not found'; end if;
  perform public.nv_inv_refresh(r.invoice_id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'PAYMENT_VOID', r.id::text, jsonb_build_object('reason', p_reason));
  return to_jsonb(r);
end $$;
-- payment plan of one client (rows already invoiced stay; planned / skipped ones are replaced)
create or replace function public.nv_plan_set(p_client uuid, p_contract uuid, p_rows jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare x jsonb; i int := 0; v_base int;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if not exists(select 1 from public.nv_clients where id = p_client) then raise exception 'client not found'; end if;
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 60 then raise exception 'invalid plan'; end if;
  delete from public.nv_pay_plan where client_id = p_client and status <> 'invoiced';
  select coalesce(max(seq),0) into v_base from public.nv_pay_plan where client_id = p_client;
  for x in select * from jsonb_array_elements(p_rows) loop
    i := i + 1;
    if nullif(x->>'due_date','') is null or length(trim(coalesce(x->>'label',''))) = 0 then raise exception 'due date and label required'; end if;
    if coalesce(nullif(x->>'amount','')::numeric, -1) < 0 then raise exception 'invalid amount'; end if;
    insert into public.nv_pay_plan(client_id, contract_id, seq, due_date, label, amount, created_by)
      values (p_client, p_contract, v_base + i, (x->>'due_date')::date, left(trim(x->>'label'), 200), round((x->>'amount')::numeric, 2), (select email from auth.users where id = auth.uid()));
  end loop;
  return coalesce((select jsonb_agg(to_jsonb(r) order by r.seq) from public.nv_pay_plan r where client_id = p_client), '[]');
end $$;
create or replace function public.nv_plan_act(p_id uuid, p_act text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare pl public.nv_pay_plan; r public.nv_invoices; c public.nv_contracts;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  select * into pl from public.nv_pay_plan where id = p_id for update; if pl.id is null then raise exception 'plan row not found'; end if;
  if p_act = 'skip' then if pl.status <> 'planned' then raise exception 'plan row not open'; end if; update public.nv_pay_plan set status = 'skipped' where id = p_id;
  elsif p_act = 'restore' then if pl.status <> 'skipped' then raise exception 'plan row not skipped'; end if; update public.nv_pay_plan set status = 'planned' where id = p_id;
  elsif p_act = 'invoice' then
    if pl.status <> 'planned' then raise exception 'plan row not open'; end if;
    if pl.amount <= 0 then raise exception 'invoice total must be positive'; end if;
    if pl.contract_id is not null then select * into c from public.nv_contracts where id = pl.contract_id; end if;
    r := public.nv_inv_make(pl.client_id, pl.contract_id, pl.id, jsonb_build_array(jsonb_build_object('t', pl.label, 'q', 1, 'p', pl.amount)),
      null, null, greatest(pl.due_date, (now() at time zone 'Asia/Riyadh')::date), case when c.no is not null then 'العقد ' || c.no else '' end,
      'invoice', null, nullif(c.terms->>'vat_pct','')::numeric, (select email from auth.users where id = auth.uid()));
    update public.nv_pay_plan set status = 'invoiced', invoice_id = r.id where id = p_id;
    return to_jsonb(r);
  else raise exception 'invalid action'; end if;
  return (select to_jsonb(x) from public.nv_pay_plan x where id = p_id);
end $$;
create or replace function public.nv_billing_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  return jsonb_build_object('cfg', (select to_jsonb(b) from public.nv_billing b where id = 1),
    'invoices', coalesce((select jsonb_agg(to_jsonb(i) - 'hash' order by i.issue_at desc) from public.nv_invoices i), '[]'),
    'payments', coalesce((select jsonb_agg(to_jsonb(x) || jsonb_build_object('no', i.no, 'client_id', i.client_id) order by x.created_at desc)
      from public.nv_payments x join public.nv_invoices i on i.id = x.invoice_id), '[]'),
    'plans', coalesce((select jsonb_agg(to_jsonb(x) order by x.client_id, x.seq) from public.nv_pay_plan x), '[]'),
    'clients', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'email', c.email, 'contact_name', c.contact_name, 'cc', c.cc, 'status', c.status,
       'plan', c.plan, 'starts_at', c.starts_at, 'ends_at', c.ends_at, 'vat_no', c.vat_no, 'cr_no', c.cr_no, 'address', c.address, 'city', c.city) order by c.name) from public.nv_clients c), '[]'),
    'contracts', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'no', x.no, 'client_id', x.client_id, 'status', x.status, 'terms', x.terms, 'accepted_at', x.accepted_at) order by x.created_at desc)
      from public.nv_contracts x where x.status = 'accepted'), '[]'));
end $$;
create or replace function public.nv_onboard_mark(p_client uuid, p_step text, p_on boolean) returns jsonb
language plpgsql security definer set search_path=public as $$
declare v jsonb;
begin
  if not public.nv_platform() then raise exception 'only the platform owner' using errcode='42501'; end if;
  if coalesce(p_step,'') !~ '^[a-z_]{2,20}$' then raise exception 'invalid step'; end if;
  update public.nv_clients set onboard = case when p_on then coalesce(onboard,'{}') || jsonb_build_object(p_step, now()) else coalesce(onboard,'{}') - p_step end
    where id = p_client returning onboard into v;
  if not found then raise exception 'client not found'; end if;
  return v;
end $$;
revoke all on function public.nv_billing_get(), public.nv_billing_set(jsonb), public.nv_client_tax_set(uuid,jsonb), public.nv_inv_issue(jsonb), public.nv_inv_credit(uuid,text),
  public.nv_pay_add(jsonb), public.nv_pay_void(uuid,text), public.nv_plan_set(uuid,uuid,jsonb), public.nv_plan_act(uuid,text), public.nv_billing_list(),
  public.nv_onboard_mark(uuid,text,boolean) from public, anon;
grant execute on function public.nv_billing_get(), public.nv_billing_set(jsonb), public.nv_client_tax_set(uuid,jsonb), public.nv_inv_issue(jsonb), public.nv_inv_credit(uuid,text),
  public.nv_pay_add(jsonb), public.nv_pay_void(uuid,text), public.nv_plan_set(uuid,uuid,jsonb), public.nv_plan_act(uuid,text), public.nv_billing_list(),
  public.nv_onboard_mark(uuid,text,boolean) to authenticated;

-- ---------- public invoice page (private link, no account) ----------
create or replace function public.nv_inv_view(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_invoices where token = p_token; if r.id is null then raise exception 'invalid link'; end if;
  if r.viewed_at is null then update public.nv_invoices set viewed_at = now() where id = r.id; end if;
  return to_jsonb(r) - array['id','client_id','contract_id','plan_id','token','created_by','pay_gid','pay_url','prev_hash','ref_id']
    || jsonb_build_object('remaining', case when r.kind = 'invoice' and r.status <> 'credited' then r.total - r.paid else 0 end,
      'ref_no', (select no from public.nv_invoices where id = r.ref_id),
      'credit_no', (select no from public.nv_invoices where ref_id = r.id and kind = 'credit' limit 1),
      'gateway', (select gateway from public.nv_billing where id = 1),
      'payments', coalesce((select jsonb_agg(jsonb_build_object('amount', x.amount, 'method', x.method, 'paid_on', x.paid_on) order by x.paid_on)
        from public.nv_payments x where x.invoice_id = r.id and x.status = 'posted'), '[]'));
end $$;
revoke all on function public.nv_inv_view(text) from public;
grant execute on function public.nv_inv_view(text) to anon, authenticated;

-- ---------- Edge Function solvix-pay (service role only) ----------
create or replace function public.nv_inv_pay_get(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_invoices;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_invoices where token = p_token; if r.id is null then raise exception 'invalid link'; end if;
  return jsonb_build_object('id', r.id, 'no', r.no, 'kind', r.kind, 'status', r.status, 'total', r.total, 'paid', r.paid,
    'remaining', case when r.kind = 'invoice' and r.status <> 'credited' then r.total - r.paid else 0 end,
    'gid', r.pay_gid, 'url', r.pay_url, 'pay_amount', r.pay_amount, 'pay_at', r.pay_at, 'buyer', r.buyer->>'name',
    'gateway', (select gateway from public.nv_billing where id = 1), 'seller', r.seller->>'name');
end $$;
create or replace function public.nv_inv_pay_link(p_id uuid, p_gid text, p_url text, p_amount numeric) returns void
language sql security definer set search_path=public as $$
  update public.nv_invoices set pay_gid = p_gid, pay_url = p_url, pay_amount = p_amount, pay_at = now() where id = p_id $$;
-- a gateway payment verified by the function against the gateway's API; one row per gateway payment id
create or replace function public.nv_inv_gateway_paid(p_id uuid, p_payment text, p_amount numeric, p_method text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare o public.nv_invoices; v_amt numeric := round(p_amount, 2);
begin
  select * into o from public.nv_invoices where id = p_id for update; if o.id is null then raise exception 'invoice not found'; end if;
  if exists(select 1 from public.nv_payments where gateway_id = p_payment) then return jsonb_build_object('ok', true, 'dup', true); end if;
  if v_amt <= 0 then raise exception 'invalid amount'; end if;
  insert into public.nv_payments(invoice_id, amount, method, ref, note, gateway_id, created_by)
    values (o.id, v_amt, case when p_method in ('card','mada','applepay','stcpay') then p_method else 'card' end, p_payment, 'بوابة الدفع', p_payment, 'gateway');
  perform public.nv_inv_refresh(o.id);
  insert into public.nv_audit(table_name, operation, row_id, new_data) values ('nv_payments', 'GATEWAY_PAYMENT', o.id::text, jsonb_build_object('invoice', o.no, 'amount', v_amt, 'payment', p_payment));
  return jsonb_build_object('ok', true, 'dup', false, 'over', v_amt > o.total - o.paid);
end $$;
create or replace function public.nv_inv_by_gid(p_gid text) returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('id', id, 'token', token, 'no', no) from public.nv_invoices where pay_gid = p_gid limit 1 $$;
create or replace function public.nv_inv_mail_get(p_id uuid) returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object('id', i.id, 'no', i.no, 'kind', i.kind, 'token', i.token, 'total', i.total, 'vat', i.vat, 'paid', i.paid, 'due_date', i.due_date, 'status', i.status,
    'seller', i.seller->>'name', 'email', c.email, 'cc', c.cc, 'name', c.name, 'contact', c.contact_name)
  from public.nv_invoices i join public.nv_clients c on c.id = i.client_id where i.id = p_id $$;
create or replace function public.nv_inv_sent(p_id uuid) returns void
language sql security definer set search_path=public as $$ update public.nv_invoices set sent_at = now() where id = p_id $$;
revoke all on function public.nv_inv_pay_get(text), public.nv_inv_pay_link(uuid,text,text,numeric), public.nv_inv_gateway_paid(uuid,text,numeric,text),
  public.nv_inv_by_gid(text), public.nv_inv_mail_get(uuid), public.nv_inv_sent(uuid) from public, anon, authenticated;
grant execute on function public.nv_inv_pay_get(text), public.nv_inv_pay_link(uuid,text,text,numeric), public.nv_inv_gateway_paid(uuid,text,numeric,text),
  public.nv_inv_by_gid(text), public.nv_inv_mail_get(uuid), public.nv_inv_sent(uuid) to service_role;

-- ---------- the client database reports this level (read by the onboarding wizard of the provider) ----------
create or replace function public.nv_usage_snapshot() returns jsonb
language sql stable security definer set search_path=public as $$
  select jsonb_build_object(
    'at', now(),
    'schools', (select count(*) from public.nv_schools),
    'schools_done', (select count(*) from public.nv_schools where completed_at is not null),
    'field', (select count(*) from public.nv_employees),
    'staff', (select count(*) from public.nv_staff where role <> 'sysadmin' and active),
    'assets', (select count(*) from public.nv_collections where type_id is not null),
    'assets_7', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '7 days'),
    'assets_30', (select count(*) from public.nv_collections where type_id is not null and submitted_at > now() - interval '30 days'),
    'projects', (select count(*) from public.nv_projects where status <> 'closed'),
    'active_7', (select count(*) from public.nv_presence where at > now() - interval '7 days'),
    'last_asset', (select max(submitted_at) from public.nv_collections),
    'last_seen', (select max(at) from public.nv_presence),
    'sub', (select jsonb_build_object('ends_at', s.ends_at, 'grace_days', s.grace_days, 'ok', public.nv_sub_ok(), 'plan', s.plan, 'modules', s.modules,
        'max_schools', s.max_schools, 'max_field', s.max_field, 'max_staff', s.max_staff, 'max_assets', s.max_assets, 'max_projects', s.max_projects)
      from public.nv_subscription s where s.id = 1),
    'schema', '060') $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','060','items',jsonb_build_array(
    jsonb_build_object('m','044','name','دورات الجرد ونقل الأصول','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_asset_move44')),
    jsonb_build_object('m','045','name','صلاحيات الدليل والإصدارات','ok',docs<>''),
    jsonb_build_object('m','046','name','نموذج بيانات المباني','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_schools' and column_name='extra')),
    jsonb_build_object('m','047','name','صورة لوحة البيانات اختيارية','ok',q<>'' and position('missing_photo or missing_nameplate' in q)=0 and position('or missing_nameplate' in q)=0),
    jsonb_build_object('m','048','name','الاستثناءات والغرف والمنطقة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_room_done') and exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='zone')),
    jsonb_build_object('m','049','name','الدليل والإصدارات لمدير النظام','ok',position('nv_is_sys' in docs)>0),
    jsonb_build_object('m','050','name','مساعدك الذكي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_ai_usage')),
    jsonb_build_object('m','051','name','المتابعة المباشرة للمشرفين','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_presence')),
    jsonb_build_object('m','052','name','حذف الاشتراك وكل بياناته','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_project_reset')),
    jsonb_build_object('m','053','name','الصفحة الأمامية وطلبات العملاء','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_leads')),
    jsonb_build_object('m','054','name','تنبيهات الرفع وبريد الطلبات والتقرير الأسبوعي','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_report_sent')),
    jsonb_build_object('m','055','name','مطابقة الحصر الميداني مع سجل الأصول','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_recon_entries')),
    jsonb_build_object('m','056','name','المشاريع داخل قاعدة العميل','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_projects')),
    jsonb_build_object('m','057','name','أجزاء المنصة لكل عميل ونبض الاستخدام','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_usage_snapshot')),
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts')),
    jsonb_build_object('m','059','name','بوابة العميل واعتماد التسليم','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_signoffs')),
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices'))));
end $$;
notify pgrst, 'reload schema';
commit;
