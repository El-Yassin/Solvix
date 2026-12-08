-- NV76 — phase 3: contracts accepted electronically activate the subscription.
-- Provider (central) project: templates + contracts; the client reads and accepts on a public page with a code sent to the signatory's e-mail
-- (Edge Function solvix-contract); acceptance freezes the text fingerprint and activates the subscription through client-manager.
-- Idempotent: safe to run again. Harmless in a client database (the tables stay empty there).
begin;

create table if not exists public.nv_contract_templates(
  id uuid primary key default gen_random_uuid(),
  code text not null, version int not null default 1,
  kind text not null default 'licence' check (kind in ('licence','service')),
  title text not null, body_ar text not null default '', body_en text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now(), created_by text,
  unique (code, version));
create table if not exists public.nv_contracts(
  id uuid primary key default gen_random_uuid(),
  no text unique,
  client_id uuid references public.nv_clients(id) on delete restrict,
  template_id uuid references public.nv_contract_templates(id),
  kind text not null default 'licence',
  token text not null unique,
  status text not null default 'sent' check (status in ('sent','accepted','void','expired')),
  terms jsonb not null,
  text_ar text not null default '', text_en text not null default '', text_hash text not null,
  signer_name text, signer_capacity text, signer_email text not null, signer_mobile text,
  expires_at timestamptz not null,
  viewed_at timestamptz,
  otp_hash text, otp_expires timestamptz, otp_tries int not null default 0, otp_sent int not null default 0, otp_window timestamptz,
  accepted_at timestamptz, accepted_name text, accepted_capacity text, accepted_ip text, accepted_ua text, accepted_hash text,
  activated_at timestamptz, activate_error text,
  void_reason text,
  created_at timestamptz not null default now(), created_by text);
alter table public.nv_contract_templates enable row level security;
alter table public.nv_contracts enable row level security;
revoke all on public.nv_contract_templates, public.nv_contracts from public, anon, authenticated;
grant all on public.nv_contract_templates, public.nv_contracts to service_role;
do $do$ begin
  if to_regclass('public.nv_clients') is not null then
    alter table public.nv_clients add column if not exists contract_id uuid;
  end if;
end $do$;

-- the plans a contract may carry (same list as the clients page)
create or replace function public.nv_contract_terms_clean(t jsonb) returns jsonb
language plpgsql immutable as $$
declare o jsonb := '{}'; k text; v numeric; fee numeric; vat numeric;
begin
  if t is null or jsonb_typeof(t) <> 'object' then raise exception 'invalid terms'; end if;
  if coalesce(t->>'plan','') not in ('trial','quarterly','half','yearly','custom') then raise exception 'invalid plan'; end if;
  if coalesce(t->>'model','licence') not in ('licence','service') then raise exception 'invalid model'; end if;
  if nullif(t->>'ends_at','') is null then raise exception 'end date required'; end if;
  if nullif(t->>'starts_at','') is not null and (t->>'ends_at')::date < (t->>'starts_at')::date then raise exception 'end before start'; end if;
  o := jsonb_build_object('model', coalesce(t->>'model','licence'), 'plan', t->>'plan',
    'starts_at', nullif(t->>'starts_at',''), 'ends_at', t->>'ends_at',
    'grace_days', greatest(0, least(90, coalesce(nullif(t->>'grace_days','')::int, 7))),
    'modules', public.nv_mods_clean(t->'modules'),
    'signoff', coalesce((t->>'signoff')::boolean, false),
    'portal_users', nullif(t->>'portal_users','')::int,
    'payment_method', coalesce(t->>'payment_method',''), 'payment_schedule', coalesce(t->>'payment_schedule',''),
    'notes', coalesce(t->>'notes',''));
  foreach k in array array['max_schools','max_field','max_staff','max_assets','max_projects'] loop
    if nullif(t->>k,'') is null then o := o || jsonb_build_object(k, null);
    else v := (t->>k)::numeric; if v < 0 or v <> trunc(v) then raise exception 'invalid limit %', k; end if; o := o || jsonb_build_object(k, v::int); end if;
  end loop;
  fee := coalesce(nullif(t->>'fee','')::numeric, 0); if fee < 0 then raise exception 'invalid fee'; end if;
  vat := coalesce(nullif(t->>'vat_pct','')::numeric, 15); if vat < 0 or vat > 100 then raise exception 'invalid vat'; end if;
  return o || jsonb_build_object('fee', round(fee, 2), 'vat_pct', vat, 'vat', round(fee * vat / 100, 2), 'total', round(fee + round(fee * vat / 100, 2), 2));
end $$;

create or replace function public.nv_contract_render(body text, c public.nv_clients, t jsonb, no text) returns text
language sql immutable as $$
  select replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(coalesce(body,''),
    '{{no}}', coalesce(no,'')), '{{customer}}', coalesce(c.name,'')), '{{contact}}', coalesce(c.contact_name,'')),
    '{{plan}}', coalesce(t->>'plan','')), '{{starts_at}}', coalesce(t->>'starts_at','—')), '{{ends_at}}', coalesce(t->>'ends_at','')),
    '{{fee}}', to_char((t->>'fee')::numeric,'FM999,999,999,990.00')), '{{vat}}', to_char((t->>'vat')::numeric,'FM999,999,999,990.00')),
    '{{total}}', to_char((t->>'total')::numeric,'FM999,999,999,990.00')), '{{payment}}', coalesce(t->>'payment_schedule','')) $$;

-- ---------- system Admin of the provider project ----------
create or replace function public.nv_contract_tpl_list() returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.code, t.version desc) from public.nv_contract_templates t), '[]');
end $$;
create or replace function public.nv_contract_tpl_save(p jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contract_templates; v_code text := lower(trim(coalesce(p->>'code','')));
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  if v_code !~ '^[a-z0-9_-]{2,40}$' then raise exception 'invalid template code'; end if;
  if length(trim(coalesce(p->>'title',''))) = 0 or length(trim(coalesce(p->>'body_ar',''))) = 0 then raise exception 'title and arabic text required'; end if;
  if coalesce(p->>'kind','licence') not in ('licence','service') then raise exception 'invalid model'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_tpl:'||v_code));
  update public.nv_contract_templates set active = false where code = v_code;
  insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en, active, created_by)
  values (v_code, coalesce((select max(version) from public.nv_contract_templates where code = v_code), 0) + 1, coalesce(p->>'kind','licence'),
    trim(p->>'title'), p->>'body_ar', coalesce(p->>'body_en',''), true, (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_contract_create(p jsonb) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare c public.nv_clients; tp public.nv_contract_templates; t jsonb; v_no text; v_tok text; v_ar text; v_en text; r public.nv_contracts;
  v_mail text := lower(trim(coalesce(p->'signer'->>'email','')));
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  select * into c from public.nv_clients where id = nullif(p->>'client_id','')::uuid; if not found then raise exception 'client not found'; end if;
  select * into tp from public.nv_contract_templates where id = nullif(p->>'template_id','')::uuid; if not found then raise exception 'template not found'; end if;
  if v_mail !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'signer e-mail required'; end if;
  if length(trim(coalesce(p->'signer'->>'name',''))) = 0 then raise exception 'signer name required'; end if;
  t := public.nv_contract_terms_clean(p->'terms') || jsonb_build_object('model', tp.kind);
  perform pg_advisory_xact_lock(hashtext('nv_contract_no'));
  v_no := 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-'||lpad((coalesce((select count(*) from public.nv_contracts where no like 'CT-'||to_char(now() at time zone 'Asia/Riyadh','YYYY')||'-%'),0)+1)::text, 4, '0');
  v_tok := encode(gen_random_bytes(32), 'hex');
  v_ar := public.nv_contract_render(tp.body_ar, c, t, v_no); v_en := public.nv_contract_render(tp.body_en, c, t, v_no);
  insert into public.nv_contracts(no, client_id, template_id, kind, token, terms, text_ar, text_en, text_hash, signer_name, signer_capacity, signer_email, signer_mobile, expires_at, created_by)
  values (v_no, c.id, tp.id, tp.kind, v_tok, t, v_ar, v_en,
    encode(digest(v_ar||E'\n--\n'||v_en||E'\n--\n'||t::text, 'sha256'), 'hex'),
    trim(p->'signer'->>'name'), nullif(trim(coalesce(p->'signer'->>'capacity','')),''), v_mail, nullif(trim(coalesce(p->'signer'->>'mobile','')),''),
    now() + make_interval(days => greatest(1, least(90, coalesce(nullif(p->>'days','')::int, 14)))),
    (select email from public.nv_staff where user_id = auth.uid()))
  returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'CREATED', r.id::text, jsonb_build_object('no', r.no, 'client', c.name, 'total', t->>'total'));
  return jsonb_build_object('id', r.id, 'no', r.no, 'token', r.token, 'expires_at', r.expires_at, 'text_hash', r.text_hash);
end $$;
create or replace function public.nv_contracts_list(p_client uuid default null) returns jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(x) - array['otp_hash','text_ar','text_en'] || jsonb_build_object('status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end) order by x.created_at desc)
    from public.nv_contracts x where p_client is null or x.client_id = p_client), '[]');
end $$;
create or replace function public.nv_contract_void(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 3 then raise exception 'reason required'; end if;
  update public.nv_contracts set status = 'void', void_reason = trim(p_reason), otp_hash = null where id = p_id and status = 'sent';
  if not found then raise exception 'only a contract waiting for acceptance can be cancelled'; end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (auth.uid(), 'nv_contracts', 'VOID', p_id::text, jsonb_build_object('reason', p_reason));
end $$;

-- ---------- public page (no sign-in): read by its private link ----------
create or replace function public.nv_contract_view(p_token text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare r public.nv_contracts; v_cust text; v_st text;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into r from public.nv_contracts where token = p_token; if not found then raise exception 'invalid link'; end if;
  if r.viewed_at is null then update public.nv_contracts set viewed_at = now() where id = r.id; end if;
  select name into v_cust from public.nv_clients where id = r.client_id;
  v_st := case when r.status = 'sent' and r.expires_at < now() then 'expired' else r.status end;
  return jsonb_build_object('no', r.no, 'kind', r.kind, 'status', v_st, 'customer', v_cust, 'terms', r.terms,
    'text_ar', r.text_ar, 'text_en', r.text_en, 'text_hash', r.text_hash, 'expires_at', r.expires_at, 'created_at', r.created_at,
    'signer_name', r.signer_name, 'signer_capacity', r.signer_capacity,
    'signer_email', regexp_replace(r.signer_email, '^(.).*(@.*)$', '\1***\2'),
    'accepted', case when r.status = 'accepted' then jsonb_build_object('at', r.accepted_at, 'name', r.accepted_name, 'capacity', r.accepted_capacity, 'hash', r.accepted_hash, 'activated', r.activated_at is not null) end,
    'provider', (select data->'contact' from public.nv_settings where id = 1));
end $$;
revoke all on function public.nv_contract_view(text) from public;
grant execute on function public.nv_contract_view(text) to anon, authenticated;

-- ---------- Edge Function solvix-contract (service role only) ----------
create or replace function public.nv_contract_otp(p_token text) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare r public.nv_contracts; v_code text;
begin
  select * into r from public.nv_contracts where token = p_token for update; if not found then raise exception 'invalid link'; end if;
  if r.status <> 'sent' then raise exception 'contract not open'; end if;
  if r.expires_at < now() then raise exception 'contract expired'; end if;
  if r.otp_window is not null and r.otp_window > now() - interval '1 hour' and r.otp_sent >= 5 then raise exception 'too many codes'; end if;
  v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
  update public.nv_contracts set otp_hash = encode(digest(v_code || r.id::text, 'sha256'), 'hex'), otp_expires = now() + interval '10 minutes', otp_tries = 0,
    otp_sent = case when otp_window is null or otp_window < now() - interval '1 hour' then 1 else otp_sent + 1 end,
    otp_window = case when otp_window is null or otp_window < now() - interval '1 hour' then now() else otp_window end
  where id = r.id;
  return jsonb_build_object('code', v_code, 'email', r.signer_email, 'name', r.signer_name, 'no', r.no);
end $$;
create or replace function public.nv_contract_accept(p_token text, p_code text, p_name text, p_capacity text, p_hash text, p_ip text, p_ua text) returns jsonb
language plpgsql security definer set search_path=public, extensions as $$
declare r public.nv_contracts;
begin
  select * into r from public.nv_contracts where token = p_token for update; if not found then raise exception 'invalid link'; end if;
  if r.status <> 'sent' then raise exception 'contract not open'; end if;
  if r.expires_at < now() then raise exception 'contract expired'; end if;
  if r.otp_hash is null or r.otp_expires < now() then raise exception 'code expired'; end if;
  if r.otp_tries >= 5 then raise exception 'too many attempts'; end if;
  if coalesce(p_hash,'') <> r.text_hash then raise exception 'text changed'; end if;
  if length(trim(coalesce(p_name,''))) < 3 then raise exception 'signer name required'; end if;
  if encode(digest(coalesce(p_code,'') || r.id::text, 'sha256'), 'hex') <> r.otp_hash then
    update public.nv_contracts set otp_tries = otp_tries + 1 where id = r.id;
    return jsonb_build_object('ok', false, 'error', 'invalid code', 'left', greatest(0, 4 - r.otp_tries));
  end if;
  update public.nv_contracts set status = 'accepted', accepted_at = now(), accepted_name = trim(p_name), accepted_capacity = nullif(trim(coalesce(p_capacity,'')),''),
    accepted_ip = left(coalesce(p_ip,''), 80), accepted_ua = left(coalesce(p_ua,''), 300), accepted_hash = r.text_hash, otp_hash = null
  where id = r.id returning * into r;
  update public.nv_clients set contract_id = r.id where id = r.client_id;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data) values (null, 'nv_contracts', 'ACCEPTED', r.id::text,
    jsonb_build_object('no', r.no, 'name', r.accepted_name, 'ip', r.accepted_ip, 'hash', r.accepted_hash));
  return jsonb_build_object('ok', true) || (to_jsonb(r) - array['otp_hash','token']);
end $$;
create or replace function public.nv_contract_activated(p_id uuid, p_error text) returns void
language sql security definer set search_path=public as $$
  update public.nv_contracts set activated_at = case when p_error is null then now() else activated_at end, activate_error = p_error where id = p_id and status = 'accepted' $$;
create or replace function public.nv_contract_get(p_id uuid) returns jsonb
language sql stable security definer set search_path=public as $$
  select to_jsonb(r) - array['otp_hash','token'] from public.nv_contracts r where r.id = p_id $$;
revoke all on function public.nv_contract_otp(text), public.nv_contract_accept(text,text,text,text,text,text,text), public.nv_contract_activated(uuid,text), public.nv_contract_get(uuid) from public, anon, authenticated;
grant execute on function public.nv_contract_otp(text), public.nv_contract_accept(text,text,text,text,text,text,text), public.nv_contract_activated(uuid,text), public.nv_contract_get(uuid) to service_role;
revoke all on function public.nv_contract_tpl_list(), public.nv_contract_tpl_save(jsonb), public.nv_contract_create(jsonb), public.nv_contracts_list(uuid), public.nv_contract_void(uuid,text) from public, anon;
grant execute on function public.nv_contract_tpl_list(), public.nv_contract_tpl_save(jsonb), public.nv_contract_create(jsonb), public.nv_contracts_list(uuid), public.nv_contract_void(uuid,text) to authenticated;

-- the clients list shows the contract state
create or replace function public.nv_clients_list() returns setof jsonb
language plpgsql stable security definer set search_path=public as $$
begin
  if not public.nv_is_sys() then raise exception 'only the system administrator' using errcode='42501'; end if;
  return query select to_jsonb(c)-array['credential_cipher','lock_token'] || jsonb_build_object('contract',
      (select jsonb_build_object('id', x.id, 'no', x.no, 'status', case when x.status='sent' and x.expires_at < now() then 'expired' else x.status end, 'accepted_at', x.accepted_at, 'activated_at', x.activated_at, 'activate_error', x.activate_error)
       from public.nv_contracts x where x.client_id = c.id order by x.created_at desc limit 1))
    from public.nv_clients c order by c.created_at desc;
end $$;

-- starter templates (a draft until counsel approves the final text; edit them from the clients page — every save is a new version)
insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en)
select 'licence', 1, 'licence', 'اتفاقية ترخيص استخدام منصة Solvix',
$ar$# اتفاقية ترخيص استخدام منصة Solvix — رقم {{no}}
أُبرمت هذه الاتفاقية بين مزوّد منصة Solvix («المزوّد») و{{customer}} («العميل»)، ويمثله {{contact}}.
## 1. الترخيص
يمنح المزوّد العميل ترخيصاً غير حصري وغير قابل للتنازل لاستخدام المنصة لإدارة حصر أصوله بفرقه، ضمن الباقة والأجزاء والحدود المذكورة في نموذج الطلب أدناه، من {{starts_at}} حتى {{ends_at}}.
## 2. قاعدة البيانات والبيانات
تُحفظ بيانات العميل في قاعدة بيانات مستقلة خاصة به، وهي ملك له، ويحق له تصديرها خلال 60 يوماً من انتهاء الاتفاقية.
## 3. الرسوم والضريبة
الرسوم {{fee}} ريال قبل ضريبة القيمة المضافة، والضريبة {{vat}} ريال، والإجمالي {{total}} ريال. جدول الدفع: {{payment}}.
## 4. القبول الإلكتروني
يُعد قبول هذه الاتفاقية إلكترونياً عبر المنصة، بعد التحقق برمز يُرسل إلى بريد المفوّض بالتوقيع، توقيعاً ملزماً للعميل، ويُفعَّل الاشتراك تلقائياً بعده.
## 5. الشروط العامة
تسري الشروط العامة لمنصة Solvix (السرية، حماية البيانات الشخصية، حدود المسؤولية، المدة والإنهاء، النظام الحاكم) بالصيغة المعتمدة لدى الطرفين.$ar$,
$en$# Solvix Platform Licence Agreement — No. {{no}}
This agreement is made between the provider of the Solvix platform (the "Provider") and {{customer}} (the "Client"), represented by {{contact}}.
## 1. Licence
The Provider grants the Client a non-exclusive, non-transferable licence to use the Platform to run its own asset inventory with its own teams, within the plan, modules and limits in the order form below, from {{starts_at}} to {{ends_at}}.
## 2. Database and data
Client data is kept in a separate database dedicated to the Client; it belongs to the Client, who may export it within 60 days after the agreement ends.
## 3. Fees and VAT
Fees are SAR {{fee}} before VAT, VAT SAR {{vat}}, total SAR {{total}}. Payment schedule: {{payment}}.
## 4. Electronic acceptance
Accepting this agreement electronically on the Platform, after verification by a code sent to the authorised signatory's e-mail, is a binding signature of the Client and activates the subscription automatically.
## 5. General terms
The Solvix general terms (confidentiality, personal data protection, limitation of liability, term and termination, governing law) apply as approved by both parties.$en$
where not exists (select 1 from public.nv_contract_templates where code = 'licence');
insert into public.nv_contract_templates(code, version, kind, title, body_ar, body_en)
select 'service', 1, 'service', 'اتفاقية خدمة الحصر المُدارة',
$ar$# اتفاقية خدمة الحصر المُدارة — رقم {{no}}
أُبرمت هذه الاتفاقية بين مزوّد منصة Solvix («المزوّد») و{{customer}} («العميل»)، ويمثله {{contact}}.
## 1. النطاق
ينفّذ المزوّد بفرقه حصر أصول المباني المحددة في نطاق الخدمة، ويسلّم السجل والصور والملصقات والتقارير عبر المنصة، من {{starts_at}} حتى {{ends_at}}.
## 2. بوابة العميل والاعتماد
يتابع العميل التنفيذ من حسابات المتابعة المذكورة في نموذج الطلب، ويعتمد التسليم إذا نص نموذج الطلب على ذلك.
## 3. القيمة والضريبة
القيمة {{fee}} ريال قبل ضريبة القيمة المضافة، والضريبة {{vat}} ريال، والإجمالي {{total}} ريال. جدول الدفع: {{payment}}.
## 4. القبول الإلكتروني
يُعد قبول هذه الاتفاقية إلكترونياً عبر المنصة، بعد التحقق برمز يُرسل إلى بريد المفوّض بالتوقيع، توقيعاً ملزماً للعميل.
## 5. الشروط العامة
تسري الشروط العامة لمنصة Solvix بالصيغة المعتمدة لدى الطرفين.$ar$,
$en$# Managed Inventory Service Agreement — No. {{no}}
This agreement is made between the provider of the Solvix platform (the "Provider") and {{customer}} (the "Client"), represented by {{contact}}.
## 1. Scope
The Provider's teams carry out the asset inventory of the buildings in the service scope and deliver the register, photos, labels and reports through the Platform, from {{starts_at}} to {{ends_at}}.
## 2. Client portal and sign-off
The Client follows the work through the follow-up accounts in the order form and signs off the deliverables where the order form requires it.
## 3. Price and VAT
Price SAR {{fee}} before VAT, VAT SAR {{vat}}, total SAR {{total}}. Payment schedule: {{payment}}.
## 4. Electronic acceptance
Accepting this agreement electronically on the Platform, after verification by a code sent to the authorised signatory's e-mail, is a binding signature of the Client.
## 5. General terms
The Solvix general terms apply as approved by both parties.$en$
where not exists (select 1 from public.nv_contract_templates where code = 'service');

-- the database status card knows this upgrade
create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','058','items',jsonb_build_array(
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
    jsonb_build_object('m','058','name','العقود والقبول الإلكتروني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_contracts'))));
end $$;
revoke all on function public.nv_schema_level() from public,anon;
grant execute on function public.nv_schema_level() to authenticated;
notify pgrst,'reload schema';
commit;
