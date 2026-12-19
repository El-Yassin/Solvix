-- NV141 (PROVIDER / site project; does nothing where nv_quotes does not exist):
-- a read-only public link per quotation. The QR on a printed quotation opens #quote/<view token>; the page shows the frozen
-- quotation and cannot change anything (the request page, which can, keeps its own private token).
do $m$ begin
if to_regclass('public.nv_quotes') is null then return; end if;
alter table public.nv_quotes add column if not exists view_token text;
update public.nv_quotes set view_token = encode(extensions.gen_random_bytes(32), 'hex') where view_token is null;
alter table public.nv_quotes alter column view_token set default encode(extensions.gen_random_bytes(32), 'hex');
alter table public.nv_quotes alter column view_token set not null;
create unique index if not exists nv_quotes_view_token on public.nv_quotes(view_token);

-- the quotation as the request owner and the team see it, now with its read-only link token
execute $f$
create or replace function public.nv_req_quote_view(q public.nv_quotes) returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('no', q.no, 'ver', q.ver, 'status', case when q.status = 'issued' and q.valid_until < (now() at time zone 'Asia/Riyadh')::date then 'expired' else q.status end,
    'issued_at', q.issued_at, 'valid_until', q.valid_until, 'input', q.input, 'quote', q.quote, 'project', q.project, 'buyer', q.buyer, 'seller', q.seller, 'hash', q.hash,
    'vt', q.view_token,
    'code', (select code from public.nv_requests where id = q.request_id), 'owner_code', (select owner_code from public.nv_requests where id = q.request_id)) $$$f$;
revoke all on function public.nv_req_quote_view(public.nv_quotes) from public, anon, authenticated;

-- anyone holding the link (the printed QR) reads the frozen quotation; the buyer's phone and e-mail are left out
execute $f$
create or replace function public.nv_quote_public(p_token text) returns jsonb language plpgsql stable security definer set search_path=public as $g$
declare q public.nv_quotes; v jsonb;
begin
  if p_token is null or p_token !~ '^[0-9a-f]{64}$' then raise exception 'invalid link'; end if;
  select * into q from public.nv_quotes where view_token = p_token;
  if not found then raise exception 'invalid link'; end if;
  v := public.nv_req_quote_view(q) - 'vt';
  v := jsonb_set(v, '{buyer}', coalesce(v->'buyer', '{}'::jsonb) - 'email' - 'phone');
  return v || jsonb_build_object('readonly', true);
end $g$$f$;
revoke all on function public.nv_quote_public(text) from public;
grant execute on function public.nv_quote_public(text) to anon, authenticated;
end $m$;
notify pgrst, 'reload schema';
