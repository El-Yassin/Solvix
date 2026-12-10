-- NV88 — project reference copy (phase 3 of the approved project design). Run in EVERY client database after 065 and 066. Idempotent.
--  (1) a validation / reconciliation project works against a FIXED, DATED reference copy of the register: taken from the register
--      (nv_project_ref_take) or imported from the customer's own Excel register (begin → add in chunks → seal). Once sealed it is
--      never changed: rows cannot be updated or deleted, its SHA-256 is stored and can be re-checked (nv_project_ref_verify).
--      Building a reference NEVER writes nv_collections.
--  (2) an inventory / matching plan may name a project and its sealed reference: the session then takes its expected list from the
--      reference (that building, category and rooms), not from the live register. An imported reference is matched on its own
--      numbers (customer asset number / Solvix number) and serials.
--  (3) a session of a validation project never changes the register: «تحديث الموقع» and «إضافة للسجل» are refused; the reviewer
--      records the decision only. A session of a paused / closed project accepts no new results.
begin;
-- ---------- 1) the reference copy ----------
create table if not exists public.nv_project_refs(
 id uuid primary key default gen_random_uuid(),
 project_id text not null references public.nv_projects(id),
 no int not null,
 source text not null check(source in('register','import')),
 status text not null default 'draft' check(status in('draft','sealed')),
 file_name text not null default '', note text not null default '',
 as_of date not null default current_date,
 total int not null default 0, n int not null default 0, buildings int not null default 0,
 sha256 text,
 created_at timestamptz not null default now(), created_by uuid, created_label text not null default '',
 sealed_at timestamptz);
create unique index if not exists nv_project_refs_no on public.nv_project_refs(project_id,no);
create table if not exists public.nv_project_ref_rows(
 ref_id uuid not null references public.nv_project_refs(id) on delete cascade,
 seq int not null, school_id text not null, data jsonb not null,
 primary key(ref_id,seq));
create index if not exists nv_project_ref_rows_school on public.nv_project_ref_rows(ref_id,school_id);
alter table public.nv_project_refs enable row level security;
alter table public.nv_project_ref_rows enable row level security;
revoke all on public.nv_project_refs, public.nv_project_ref_rows from public, anon, authenticated;
grant select on public.nv_project_refs to authenticated;
drop policy if exists p_nv_refs_read on public.nv_project_refs;
create policy p_nv_refs_read on public.nv_project_refs for select to authenticated using (public.nv_can_read() and public.nv_proj_in(project_id));

-- sealed = frozen: no row is added, changed or removed, and the header never changes
create or replace function public.nv_ref_rows_guard() returns trigger language plpgsql security definer set search_path = public as $$
declare st text;
begin
  select status into st from public.nv_project_refs where id = case when tg_op = 'DELETE' then old.ref_id else new.ref_id end;
  if st = 'sealed' and coalesce(current_setting('solvix.refdrop', true), '') <> 'on' then
    raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_ref_rows_guard_t on public.nv_project_ref_rows;
create trigger nv_ref_rows_guard_t before insert or update or delete on public.nv_project_ref_rows for each row execute function public.nv_ref_rows_guard();
create or replace function public.nv_refs_guard() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and old.status = 'sealed' then raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  if tg_op = 'DELETE' and old.status = 'sealed' and coalesce(current_setting('solvix.refdrop', true), '') <> 'on' then
    raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists nv_refs_guard_t on public.nv_project_refs;
create trigger nv_refs_guard_t before update or delete on public.nv_project_refs for each row execute function public.nv_refs_guard();

-- the plans and sessions carry the project and its reference
alter table public.nv_inventory_plans add column if not exists project_id text references public.nv_projects(id);
alter table public.nv_inventory_plans add column if not exists ref_id uuid references public.nv_project_refs(id);
alter table public.nv_inventory_cycles add column if not exists project_id text references public.nv_projects(id);
alter table public.nv_inventory_cycles add column if not exists ref_id uuid references public.nv_project_refs(id);

-- ---------- 2) helpers ----------
create or replace function public.nv_ref_hash(p_ref uuid) returns text language sql stable security definer set search_path = public, extensions as $$
  select encode(digest(coalesce(string_agg(r.seq::text || '|' || r.school_id || '|' || r.data::text, E'\n' order by r.seq), ''), 'sha256'), 'hex')
  from public.nv_project_ref_rows r where r.ref_id = p_ref $$;
-- the buildings a project works on: its own (writing) buildings and the linked ones
create or replace function public.nv_proj_has_school(p_project text, p_school text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_project_buildings l where l.project_id = p_project and l.school_id = p_school)
      or exists(select 1 from public.nv_schools b where b.id = p_school and b.project_id = p_project) $$;
create or replace function public.nv_ref_proj(p_project text, p_write boolean) returns public.nv_projects
language plpgsql stable security definer set search_path = public as $$
declare pr public.nv_projects;
begin
  if p_write and (not public.nv_perm('edit') or not public.nv_sub_ok()) then raise exception 'not allowed' using errcode = '42501'; end if;
  if not p_write and not public.nv_can_read() then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into pr from public.nv_projects where id = p_project;
  if pr.id is null or not public.nv_proj_in(p_project) then raise exception 'project not found'; end if;
  if p_write and pr.status <> 'active' and not public.nv_is_sys() then raise exception 'project closed'; end if;
  if p_write and pr.kind not in ('validation','reconciliation') then raise exception 'REF_KIND: النسخة المرجعية لمشاريع التدقيق والمطابقة فقط'; end if;
  return pr;
end $$;
create or replace function public.nv_ref_label() returns text language sql stable security definer set search_path = public as $$
  select coalesce((select coalesce(nullif(s.name,''), s.email) from public.nv_staff s where s.user_id = auth.uid()),
                  (select e.name from public.nv_employees e where e.user_id = auth.uid()), '') $$;
create or replace function public.nv_ref_seal_i(p_ref uuid) returns public.nv_project_refs language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs; v_n int; v_b int;
begin
  select * into r from public.nv_project_refs where id = p_ref for update;
  select count(*), count(distinct school_id) into v_n, v_b from public.nv_project_ref_rows where ref_id = p_ref;
  if v_n <> r.total then raise exception 'REF_INCOMPLETE: وصل % من % سطر — أعد رفع الأجزاء الناقصة', v_n, r.total; end if;
  update public.nv_project_refs set status = 'sealed', n = v_n, buildings = v_b, sha256 = public.nv_ref_hash(p_ref), sealed_at = now() where id = p_ref returning * into r;
  insert into public.nv_audit(actor, table_name, operation, row_id, new_data)
    values (auth.uid(), 'nv_project_refs', 'SEAL', p_ref::text, jsonb_build_object('project', r.project_id, 'no', r.no, 'source', r.source, 'n', r.n, 'sha256', r.sha256, 'as_of', r.as_of));
  return r;
end $$;

-- ---------- 3) RPCs ----------
-- (a) a copy of the register of the project's buildings, now. Sealed at once.
create or replace function public.nv_project_ref_take(p_project text, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare pr public.nv_projects; r public.nv_project_refs; v_n int;
begin
  pr := public.nv_ref_proj(p_project, true);
  perform pg_advisory_xact_lock(hashtext('nv_ref:' || p_project));
  select count(*) into v_n from public.nv_collections a where a.type_id is not null and a.submitted_at is not null and public.nv_proj_has_school(p_project, a.school_id);
  if v_n = 0 then raise exception 'REF_EMPTY: لا توجد أصول مرسلة في مباني المشروع'; end if;
  if v_n > 50000 then raise exception 'REF_TOO_BIG: أكثر من 50000 أصل'; end if;
  insert into public.nv_project_refs(project_id, no, source, note, as_of, total, created_by, created_label)
    values (p_project, coalesce((select max(no) from public.nv_project_refs where project_id = p_project), 0) + 1, 'register', left(btrim(coalesce(p_note,'')), 500),
            (now() at time zone 'Asia/Riyadh')::date, v_n, auth.uid(), public.nv_ref_label()) returning * into r;
  insert into public.nv_project_ref_rows(ref_id, seq, school_id, data)
    select r.id, row_number() over (order by a.school_id, a.no), a.school_id, public.nv_inventory_asset44(a)
    from public.nv_collections a where a.type_id is not null and a.submitted_at is not null and public.nv_proj_has_school(p_project, a.school_id);
  r := public.nv_ref_seal_i(r.id);
  return to_jsonb(r);
end $$;

-- (b) the customer's own register from Excel: begin → add (≤ 1000 rows a call, retry-safe by position) → seal
create or replace function public.nv_project_ref_begin(p_project text, p_file text, p_total int, p_as_of date, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare pr public.nv_projects; r public.nv_project_refs;
begin
  pr := public.nv_ref_proj(p_project, true);
  if coalesce(p_total, 0) not between 1 and 50000 then raise exception 'REF_TOO_BIG: من 1 إلى 50000 سطر'; end if;
  if p_as_of is null or p_as_of > current_date + 1 then raise exception 'REF_DATE: حدد تاريخ السجل (لا يكون في المستقبل)'; end if;
  perform pg_advisory_xact_lock(hashtext('nv_ref:' || p_project));
  delete from public.nv_project_refs where project_id = p_project and status = 'draft' and created_by = auth.uid();
  insert into public.nv_project_refs(project_id, no, source, file_name, note, as_of, total, created_by, created_label)
    values (p_project, coalesce((select max(no) from public.nv_project_refs where project_id = p_project), 0) + 1, 'import', left(btrim(coalesce(p_file,'')), 200),
            left(btrim(coalesce(p_note,'')), 500), p_as_of, p_total, auth.uid(), public.nv_ref_label()) returning * into r;
  return to_jsonb(r);
end $$;
create or replace function public.nv_project_ref_add(p_ref uuid, p_start int, p_rows jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs; x jsonb; i int; v_seq int; d jsonb; q text;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or r.status <> 'draft' then raise exception 'REF_SEALED: النسخة المرجعية مختومة ولا تُعدّل'; end if;
  perform public.nv_ref_proj(r.project_id, true);
  if r.created_by is distinct from auth.uid() then raise exception 'not allowed' using errcode = '42501'; end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 1000 then raise exception 'invalid rows'; end if;
  if coalesce(p_start, 0) < 1 or p_start + jsonb_array_length(p_rows) - 1 > r.total then raise exception 'invalid row position'; end if;
  for x, i in select e, o from jsonb_array_elements(p_rows) with ordinality t(e, o) loop
    v_seq := p_start + i - 1;
    if jsonb_typeof(x) is distinct from 'object' then raise exception 'السطر %: بيانات غير صالحة', v_seq; end if;
    if not public.nv_proj_has_school(r.project_id, x->>'school_id') then raise exception 'السطر %: المبنى ليس ضمن مباني المشروع', v_seq; end if;
    if length(btrim(coalesce(x->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(x->>'room_number',''))) not between 1 and 100 then raise exception 'السطر %: الدور والغرفة مطلوبان', v_seq; end if;
    if coalesce(x->>'type_id','') <> '' and not exists(select 1 from public.nv_types where id = x->>'type_id') then raise exception 'السطر %: نوع الأصل غير موجود', v_seq; end if;
    if coalesce(x->>'category_id','') <> '' and not exists(select 1 from public.nv_categories where id = x->>'category_id') then raise exception 'السطر %: الفئة غير موجودة', v_seq; end if;
    if coalesce(x->>'room_name_id','') <> '' and not exists(select 1 from public.nv_rooms where id = x->>'room_name_id') then raise exception 'السطر %: اسم الغرفة غير موجود', v_seq; end if;
    if coalesce(x->>'condition_id','') <> '' and not exists(select 1 from public.nv_conditions where id = x->>'condition_id') then raise exception 'السطر %: الحالة غير موجودة', v_seq; end if;
    q := coalesce(nullif(x->>'quantity',''), '1');
    if q !~ '^\d{1,6}$' then raise exception 'السطر %: الكمية غير صالحة', v_seq; end if;
    if coalesce(x->>'no','') <> '' and x->>'no' !~ '^\d{1,15}$' then raise exception 'السطر %: رقم Solvix غير صالح', v_seq; end if;
    -- the same shape as a register snapshot (nv_inventory_asset44); the id is the position in the file
    d := jsonb_build_object('id', 'R' || v_seq, 'no', nullif(x->>'no','')::bigint, 'type_id', nullif(x->>'type_id',''), 'school_id', x->>'school_id',
      'floor', btrim(x->>'floor'), 'room_number', btrim(x->>'room_number'), 'room_name_id', nullif(x->>'room_name_id',''), 'condition_id', nullif(x->>'condition_id',''),
      'quantity', q::int, 'serial', left(btrim(coalesce(x->>'serial','')), 256), 'brand', left(btrim(coalesce(x->>'brand','')), 120), 'model', left(btrim(coalesce(x->>'model','')), 120),
      'category_id', nullif(x->>'category_id',''), 'tag', left(btrim(coalesce(x->>'tag','')), 120), 'desc', left(btrim(coalesce(x->>'desc','')), 300));
    insert into public.nv_project_ref_rows(ref_id, seq, school_id, data) values (p_ref, v_seq, x->>'school_id', d)
      on conflict (ref_id, seq) do update set school_id = excluded.school_id, data = excluded.data;
  end loop;
  return (select count(*) from public.nv_project_ref_rows where ref_id = p_ref);
end $$;
create or replace function public.nv_project_ref_seal(p_ref uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null then raise exception 'reference not found'; end if;
  if r.status = 'sealed' then return to_jsonb(r); end if;
  perform public.nv_ref_proj(r.project_id, true);
  if r.created_by is distinct from auth.uid() then raise exception 'not allowed' using errcode = '42501'; end if;
  if exists(select 1 from public.nv_project_ref_rows a join public.nv_project_ref_rows b on b.ref_id = a.ref_id and b.seq > a.seq
     and public.nv_identity_norm(b.data->>'tag') = public.nv_identity_norm(a.data->>'tag') where a.ref_id = p_ref and public.nv_identity_norm(a.data->>'tag') <> '') then
    raise exception 'REF_DUP_TAG: رقم أصل مكرر في الملف'; end if;
  return to_jsonb(public.nv_ref_seal_i(p_ref));
end $$;
-- the stored hash against the rows now (proof that nothing changed)
create or replace function public.nv_project_ref_verify(p_ref uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.nv_project_refs; h text;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or not public.nv_can_read() or not public.nv_proj_in(r.project_id) then raise exception 'reference not found'; end if;
  h := public.nv_ref_hash(p_ref);
  return jsonb_build_object('ok', r.status = 'sealed' and h = r.sha256, 'sha256', r.sha256, 'now', h, 'n', (select count(*) from public.nv_project_ref_rows where ref_id = p_ref));
end $$;
create or replace function public.nv_project_ref_rows(p_ref uuid, p_offset int default 0, p_limit int default 1000) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref;
  if r.id is null or not public.nv_can_read() or not public.nv_proj_in(r.project_id) then raise exception 'reference not found'; end if;
  return coalesce((select jsonb_agg(data order by seq) from (select seq, data from public.nv_project_ref_rows where ref_id = p_ref order by seq
    offset greatest(coalesce(p_offset,0),0) limit least(greatest(coalesce(p_limit,1000),1),2000)) q), '[]');
end $$;
create or replace function public.nv_project_refs_list(p_project text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.nv_ref_proj(p_project, false);
  return coalesce((select jsonb_agg(to_jsonb(r) || jsonb_build_object('used', (select count(*) from public.nv_inventory_plans p where p.ref_id = r.id)
      + (select count(*) from public.nv_inventory_cycles c where c.ref_id = r.id)) order by r.no desc)
    from public.nv_project_refs r where r.project_id = p_project and (r.status = 'sealed' or r.created_by = auth.uid())), '[]');
end $$;
-- a draft goes at any time; a sealed copy only when no plan or session used it (with a reason, kept in the audit log)
create or replace function public.nv_project_ref_drop(p_ref uuid, p_reason text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r public.nv_project_refs;
begin
  select * into r from public.nv_project_refs where id = p_ref for update;
  if r.id is null then raise exception 'reference not found'; end if;
  if r.status = 'draft' then
    perform public.nv_ref_proj(r.project_id, true);
    if r.created_by is distinct from auth.uid() and not public.nv_perm('delete') then raise exception 'not allowed' using errcode = '42501'; end if;
  else
    if not public.nv_perm('delete') or not public.nv_proj_in(r.project_id) then raise exception 'not allowed' using errcode = '42501'; end if;
    if exists(select 1 from public.nv_inventory_plans where ref_id = p_ref) or exists(select 1 from public.nv_inventory_cycles where ref_id = p_ref) then
      raise exception 'REF_USED: استُخدمت هذه النسخة في خطة أو جلسة ولا تُحذف'; end if;
    if length(btrim(coalesce(p_reason,''))) < 3 then raise exception 'DELETE_REASON_REQUIRED: اكتب سبب الحذف'; end if;
  end if;
  insert into public.nv_audit(actor, table_name, operation, row_id, old_data)
    values (auth.uid(), 'nv_project_refs', 'DELETE', p_ref::text, to_jsonb(r) || jsonb_build_object('reason', btrim(coalesce(p_reason,''))));
  perform set_config('solvix.refdrop', 'on', true);
  delete from public.nv_project_refs where id = p_ref;
  perform set_config('solvix.refdrop', '', true);
end $$;

-- ---------- 4) sessions on a project ----------
-- a plan / session of an active project that works on the building is allowed even when the building's writing project is closed
create or replace function public.nv_sch_ref_p86() returns trigger language plpgsql security definer set search_path = public as $$
declare v text; pj text;
begin
  if public.nv_is_sys() then return case when tg_op = 'DELETE' then old else new end; end if;
  v := case when tg_op = 'DELETE' then to_jsonb(old)->>tg_argv[0] else to_jsonb(new)->>tg_argv[0] end;
  pj := case when tg_op = 'DELETE' then to_jsonb(old)->>'project_id' else to_jsonb(new)->>'project_id' end;
  if pj is not null then
    if public.nv_proj_locked(pj) then raise exception 'project closed'; end if;
    if public.nv_proj_has_school(pj, v) then return case when tg_op = 'DELETE' then old else new end; end if;
  end if;
  if public.nv_sch_locked(v) then raise exception 'project closed'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
-- a session of a paused / closed project accepts no new results
create or replace function public.nv_cycle_res_p88() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not public.nv_is_sys() and exists(select 1 from public.nv_inventory_cycles c where c.id = new.cycle_id and public.nv_proj_locked(c.project_id)) then
    raise exception 'project closed'; end if;
  return new;
end $$;
drop trigger if exists nv_obs_p88_t on public.nv_inventory_observations;
create trigger nv_obs_p88_t before insert or update on public.nv_inventory_observations for each row execute function public.nv_cycle_res_p88();
drop trigger if exists nv_rent_p88_t on public.nv_recon_entries;
create trigger nv_rent_p88_t before insert or update on public.nv_recon_entries for each row execute function public.nv_cycle_res_p88();
drop trigger if exists nv_rroom_p88_t on public.nv_recon_rooms;
create trigger nv_rroom_p88_t before insert or update on public.nv_recon_rooms for each row execute function public.nv_cycle_res_p88();

-- the session takes its expected list from the reference: that building, category and rooms
create or replace function public.nv_inventory_start44(p_plan uuid) returns jsonb
language plpgsql security definer set search_path=public as $$
declare p public.nv_inventory_plans;c public.nv_inventory_cycles;prev public.nv_inventory_cycles;expected jsonb;begin
 select * into p from public.nv_inventory_plans where id=p_plan for update;
 if not found or not public.nv_inventory_access44(p.owner_id,true) then raise exception 'not permitted' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where plan_id=p.id and status='open';if found then return to_jsonb(c);end if;
 if p.ref_id is not null then
  if not exists(select 1 from public.nv_project_refs where id=p.ref_id and status='sealed') then raise exception 'REF_NOT_SEALED: النسخة المرجعية غير مختومة';end if;
  select coalesce(jsonb_agg(r.data order by r.seq),'[]') into expected from public.nv_project_ref_rows r where r.ref_id=p.ref_id and r.school_id=p.building_id
   and (p.category_id is null or r.data->>'category_id'=p.category_id or (r.data->>'category_id' is null and exists(select 1 from public.nv_types t where t.id=r.data->>'type_id' and t.cat=p.category_id)))
   and (jsonb_array_length(p.rooms)=0 or exists(select 1 from jsonb_array_elements(p.rooms) m where public.nv_identity_norm(m->>'floor')=public.nv_identity_norm(r.data->>'floor') and public.nv_identity_norm(m->>'room_number')=public.nv_identity_norm(r.data->>'room_number')));
 else
  select coalesce(jsonb_agg(public.nv_inventory_asset44(a) order by a.no),'[]') into expected from public.nv_collections a where public.nv_inventory_scope44(a,p.building_id,p.rooms,p.asset_ids) and (p.category_id is null or a.category_id=p.category_id);
 end if;
 if jsonb_array_length(expected)>5000 then raise exception 'نطاق الدورة أكبر من 5000 سجل؛ قسّم الخطة إلى غرف أو مجموعات أصغر';end if;
 select * into prev from public.nv_inventory_cycles where plan_id=p.id and status='closed' order by closed_at desc,id desc limit 1;
 insert into public.nv_inventory_cycles(plan_id,building_id,owner_id,name,due_date,rooms,asset_ids,expected,previous,previous_id,actor,recon,category_id,project_id,ref_id)
 values(p.id,p.building_id,p.owner_id,p.name,p.due_date,p.rooms,p.asset_ids,expected,coalesce(prev.snapshot,'[]'),prev.id,auth.uid(),coalesce(p.recon,false),p.category_id,p.project_id,p.ref_id) returning * into c;
 insert into public.nv_inventory_events(cycle_id,action,actor) values(c.id,'cycle_opened',auth.uid());return to_jsonb(c);
end $$;

-- an imported reference is matched on its own numbers and serials (the live register is not read)
create or replace function public.nv_recon_scan_ref(c public.nv_inventory_cycles,code text,p_no bigint,actual jsonb,p_serial text) returns jsonb
language plpgsql security definer set search_path=public as $$
declare n int;x jsonb;o public.nv_inventory_observations;e public.nv_recon_entries;sr text:=public.nv_identity_norm(p_serial);other text;
begin
 if p_no is null and public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
 select count(*) into n from jsonb_array_elements(c.expected) z where (p_no is not null and (z->>'no')::bigint=p_no) or (p_no is null and public.nv_identity_norm(z->>'tag')=public.nv_identity_norm(code));
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مكرر في النسخة المرجعية' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 select z into x from jsonb_array_elements(c.expected) z where (p_no is not null and (z->>'no')::bigint=p_no) or (p_no is null and public.nv_identity_norm(z->>'tag')=public.nv_identity_norm(code));
 if sr<>'' then
  select z->>'id' into other from jsonb_array_elements(c.expected) z where z->>'id'<>x->>'id' and public.nv_identity_norm(z->>'serial')=sr limit 1;
  if other is not null or (public.nv_identity_norm(x->>'serial')<>'' and public.nv_identity_norm(x->>'serial')<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=x->>'id' and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),x->>'id',left(btrim(p_serial),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_serial),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=x->>'id';
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),x->>'id',actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,x->>'id',x,actual||jsonb_build_object('quantity',coalesce((x->>'quantity')::int,1)),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',x->>'id',to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;
revoke all on function public.nv_recon_scan_ref(public.nv_inventory_cycles,text,bigint,jsonb,text) from public, anon, authenticated;
-- a session that never writes the register: a validation project, or an imported reference
create or replace function public.nv_cycle_audit_only(c public.nv_inventory_cycles) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.nv_projects p where p.id = c.project_id and p.kind = 'validation')
      or exists(select 1 from public.nv_project_refs r where r.id = c.ref_id and r.source = 'import') $$;

-- ---------- 5) the session functions, now reading the reference ----------
create or replace function public.nv_inventory_plan44(p_id uuid,p_revision int,p_data jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare p public.nv_inventory_plans;r jsonb;v_recon boolean:=coalesce((p_data->>'recon')::boolean,false);v_cat text:=nullif(p_data->>'category_id','');ids jsonb:=coalesce(p_data->'asset_ids','[]');rooms jsonb:=coalesce(p_data->'rooms','[]');v_ref uuid:=nullif(p_data->>'ref_id','')::uuid;v_proj text:=null;rf public.nv_project_refs;begin
 if not public.nv_perm('edit') or not public.nv_sub_ok() then raise exception 'edit permission required' using errcode='42501';end if;
 if length(btrim(coalesce(p_data->>'name',''))) not between 1 and 120 or jsonb_typeof(rooms)<>'array' or jsonb_array_length(rooms)>100 or jsonb_typeof(ids)<>'array' or jsonb_array_length(ids)>5000 then raise exception 'invalid plan';end if;
 if not exists(select 1 from public.nv_schools where id=p_data->>'building_id') or not exists(select 1 from public.nv_employees where id=p_data->>'owner_id') or nullif(p_data->>'due_date','') is null then raise exception 'building, owner and deadline required';end if;
 for r in select * from jsonb_array_elements(rooms) loop
 if jsonb_typeof(r)<>'object' or length(btrim(coalesce(r->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(r->>'room_number',''))) not between 1 and 100 or (coalesce(r->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=r->>'room_name_id')) then raise exception 'invalid target room';end if;
 end loop;
 if exists(select 1 from jsonb_array_elements_text(ids) x where not exists(select 1 from public.nv_collections c where c.id=x and public.nv_inventory_scope44(c,p_data->>'building_id',rooms,'[]'))) then raise exception 'target asset outside building/rooms or not submitted';end if;
 if v_cat is not null and not exists(select 1 from public.nv_categories where id=v_cat) then raise exception 'invalid asset category';end if;
 -- NV88: a plan on a project's sealed reference copy (a matching session of that project)
 if v_ref is not null then
  select * into rf from public.nv_project_refs where id=v_ref;
  if rf.id is null or rf.status<>'sealed' or not public.nv_proj_in(rf.project_id) then raise exception 'REF_NOT_SEALED: النسخة المرجعية غير مختومة';end if;
  if not public.nv_proj_has_school(rf.project_id,p_data->>'building_id') then raise exception 'REF_BUILDING: المبنى ليس ضمن مباني المشروع';end if;
  if not v_recon then raise exception 'REF_RECON: النسخة المرجعية تُستخدم في جلسات المطابقة فقط';end if;
  v_proj:=rf.project_id;ids:='[]';
 end if;
 if p_id is null then
 insert into public.nv_inventory_plans(building_id,owner_id,name,due_date,rooms,asset_ids,actor,recon,category_id,project_id,ref_id) values(p_data->>'building_id',p_data->>'owner_id',btrim(p_data->>'name'),(p_data->>'due_date')::date,rooms,ids,auth.uid(),v_recon,v_cat,v_proj,v_ref) returning * into p;
 else
 select * into p from public.nv_inventory_plans where id=p_id for update;
 if not found or p.revision is distinct from p_revision then raise exception 'PLAN_CONFLICT: حدّث الخطة قبل تعديلها';end if;
 update public.nv_inventory_plans set building_id=p_data->>'building_id',owner_id=p_data->>'owner_id',name=btrim(p_data->>'name'),due_date=(p_data->>'due_date')::date,rooms=rooms,asset_ids=ids,recon=v_recon,category_id=v_cat,project_id=v_proj,ref_id=v_ref,revision=revision+1,updated_at=now(),actor=auth.uid() where id=p_id returning * into p;
 end if;
 insert into public.nv_inventory_events(action,after_data,actor) values('plan_saved',to_jsonb(p),auth.uid());return to_jsonb(p);
end $$;

create or replace function public.nv_recon_scan(p_cycle uuid,p_code text,p_no bigint,p_actual jsonb) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;a public.nv_collections;n int;o public.nv_inventory_observations;actual jsonb;code text:=left(btrim(coalesce(p_code,'')),120);e public.nv_recon_entries;sr text;other text;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_actual->>'floor',''))) not between 1 and 100 or length(btrim(coalesce(p_actual->>'room_number',''))) not between 1 and 100 then raise exception 'ACTUAL_LOCATION_REQUIRED: حدد الدور والغرفة الفعليين';end if;
 if coalesce(p_actual->>'condition_id','')<>'' and not exists(select 1 from public.nv_conditions where id=p_actual->>'condition_id') then raise exception 'invalid condition';end if;
 if coalesce(p_actual->>'room_name_id','')<>'' and not exists(select 1 from public.nv_rooms where id=p_actual->>'room_name_id') then raise exception 'invalid room name';end if;
 actual:=jsonb_build_object('school_id',c.building_id,'floor',btrim(p_actual->>'floor'),'room_number',btrim(p_actual->>'room_number'),'room_name_id',nullif(p_actual->>'room_name_id',''),'condition_id',nullif(p_actual->>'condition_id',''),'note',left(coalesce(p_actual->>'note',''),1000));
 -- NV88: an imported reference copy is matched on its own numbers and serials
 if exists(select 1 from public.nv_project_refs r where r.id=c.ref_id and r.source='import') then return public.nv_recon_scan_ref(c,code,p_no,actual,coalesce(p_actual->>'serial',''));end if;
 -- the unique number first: the Solvix number (QR) or the customer's asset number
 if p_no is not null then select count(*) into n from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else
  if public.nv_identity_norm(code)='' then raise exception 'CODE_REQUIRED: امسح QR أو اكتب رقم الأصل';end if;
  select count(*) into n from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;
 end if;
 if n<>1 then
  insert into public.nv_recon_entries(cycle_id,kind,code,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,case when n=0 then 'unknown_code' else 'dup_code' end,coalesce(nullif(code,''),p_no::text),actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',
    case when n>1 then 'الرقم مسجل لأكثر من أصل في السجل' else '' end||coalesce(nullif(' '||(actual->>'note'),' '),''),auth.uid()) returning * into e;
  return jsonb_build_object('result',case when n=0 then 'unknown' else 'ambiguous' end,'entry',to_jsonb(e));
 end if;
 if p_no is not null then select * into a from public.nv_collections where no=p_no and type_id is not null and submitted_at is not null;
 else select * into a from public.nv_collections where public.nv_identity_norm(tag)=public.nv_identity_norm(code) and type_id is not null and submitted_at is not null;end if;
 -- NV87: the serial read on the nameplate must belong to the unit the QR points to; otherwise review, never an automatic link or move
 sr:=public.nv_identity_norm(p_actual->>'serial');
 if sr<>'' then
  select z.id into other from public.nv_collections z where z.id<>a.id and z.type_id is not null and z.submitted_at is not null and public.nv_identity_norm(z.serial)=sr order by z.no limit 1;
  if other is not null or (public.nv_identity_norm(a.serial)<>'' and public.nv_identity_norm(a.serial)<>sr) then
   select * into e from public.nv_recon_entries where cycle_id=c.id and kind='qr_serial' and asset_id=a.id and public.nv_identity_norm(serial)=sr and linked_asset is null limit 1;
   if not found then
    insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,serial,serial_owner,floor,room_number,room_name_id,condition_id,label_state,note,actor)
    values(c.id,'qr_serial',coalesce(nullif(code,''),p_no::text),a.id,left(btrim(p_actual->>'serial'),256),other,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
   end if;
   return jsonb_build_object('result','conflict','entry',to_jsonb(e),'owner',other);
  end if;
  actual:=actual||jsonb_build_object('serial',left(btrim(p_actual->>'serial'),256));
 end if;
 select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=a.id;
 if found then
  if public.nv_recon_loc(o.actual)=public.nv_recon_loc(actual) then return to_jsonb(o)||jsonb_build_object('result','duplicate');end if;
  -- the same QR in a second place: never merged, goes to review
  insert into public.nv_recon_entries(cycle_id,kind,code,asset_id,floor,room_number,room_name_id,condition_id,label_state,note,actor)
  values(c.id,'dup_code',coalesce(nullif(code,''),p_no::text),a.id,actual->>'floor',actual->>'room_number',actual->>'room_name_id',actual->>'condition_id','ok',actual->>'note',auth.uid()) returning * into e;
  return jsonb_build_object('result','dup_code','entry',to_jsonb(e));
 end if;
 insert into public.nv_inventory_observations(cycle_id,asset_id,snapshot,actual,actor) values(c.id,a.id,public.nv_inventory_asset44(a),actual||jsonb_build_object('quantity',a.quantity),auth.uid()) returning * into o;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,after_data,actor) values(c.id,'asset_seen',a.id,to_jsonb(o),auth.uid());
 return to_jsonb(o)||jsonb_build_object('result','seen');
end $$;

create or replace function public.nv_recon_items(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb:='[]';e jsonb;o public.nv_inventory_observations;en public.nv_recon_entries;a public.nv_collections;
 st text;why text;seen jsonb;cand jsonb;ids jsonb;rm public.nv_recon_rooms;ow public.nv_collections;
begin
 select * into c from public.nv_inventory_cycles where id=p_cycle;
 select coalesce(jsonb_agg(x->>'id'),'[]') into ids from jsonb_array_elements(c.expected) x;
 for e in select * from jsonb_array_elements(c.expected) loop
  seen:=null;why:='';
  select * into o from public.nv_inventory_observations where cycle_id=c.id and asset_id=e->>'id';
  if found then seen:=o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code');
  else
   select * into en from public.nv_recon_entries where cycle_id=c.id and linked_asset=e->>'id' and kind in('manual','qr_serial') order by at limit 1;
   if found then seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,'via','serial','entry',en.id);end if;
  end if;
  -- NV87: a unit whose QR was read with another unit's serial waits for the review item of that conflict
  if seen is null and exists(select 1 from public.nv_recon_entries x where x.cycle_id=c.id and x.kind='qr_serial' and x.asset_id=e->>'id' and x.linked_asset is null) then continue;end if;
  select * into rm from public.nv_recon_rooms r where r.cycle_id=c.id and public.nv_identity_norm(r.floor)=public.nv_identity_norm(e->>'floor') and public.nv_identity_norm(r.room_number)=public.nv_identity_norm(e->>'room_number');
  if seen is not null then st:=case when public.nv_recon_loc(e)=public.nv_recon_loc(seen) then 'matched' else 'moved' end;
  -- NV87: a locked room is «not inspected», never «empty» — not even after the session is closed
  elsif rm.state='locked' then st:='not_checked';why:='الغرفة مقفلة / تعذّر الوصول — لم تُفحص'||coalesce(nullif(': '||rm.reason,': '),'');
  elsif c.status='closed' or rm.state='done' then
   st:='not_found';why:=case when c.status='closed' then 'لم يُعثر عليه حتى إغلاق الجلسة' else 'لم يُعثر عليه بعد اكتمال حصر غرفته' end;
  else st:='not_checked';end if;
  items:=items||jsonb_build_object('key','a:'||(e->>'id'),'status',st,'why',why,'ref',e,'seen',seen,'room_locked',coalesce(rm.state='locked',false));
 end loop;
 -- an asset read by its code but registered outside the session's reference
 for o in select * from public.nv_inventory_observations x where x.cycle_id=c.id and not ids ? x.asset_id loop
  select * into a from public.nv_collections where id=o.asset_id;
  if c.category_id is null or a.category_id=c.category_id then st:='moved';why:='مسجل في السجل بموقع آخر خارج نطاق الجلسة';
  else st:='review';why:='الأصل من فئة أخرى غير فئة الجلسة';end if;
  items:=items||jsonb_build_object('key','o:'||o.asset_id,'status',st,'why',why,'ref',o.snapshot,'seen',o.actual||jsonb_build_object('by',coalesce(o.actor_label,''),'at',o.seen_at,'via','code'));
 end loop;
 for en in select * from public.nv_recon_entries x where x.cycle_id=c.id order by x.at,x.id loop
  if en.kind in('manual','qr_serial') and en.linked_asset is not null and ids ? en.linked_asset then continue;end if;
  seen:=jsonb_build_object('school_id',c.building_id,'floor',en.floor,'room_number',en.room_number,'room_name_id',en.room_name_id,'condition_id',en.condition_id,'note',en.note,'by',coalesce(en.actor_label,''),'at',en.at,
    'serial',en.serial,'type_id',en.type_id,'brand',en.brand,'model',en.model,'label_state',en.label_state,'plate_state',en.plate_state,'photo',en.photo,'code',en.code);
  cand:='[]';
  if en.kind='qr_serial' then
   select * into ow from public.nv_collections where id=en.serial_owner;
   if en.linked_asset is not null then st:='moved';why:='رُبط بأصل مسجل خارج نطاق الجلسة';
   else st:='review';why:='تعارض: الرمز «'||en.code||'» يشير إلى أصل، والرقم التسلسلي «'||en.serial||'» '||case when en.serial_owner is not null then 'يخص أصلاً آخر في السجل' else 'لا يطابق الرقم المسجل لهذا الأصل' end||' — لا نقل ولا ربط تلقائي';end if;
   select coalesce(jsonb_agg(public.nv_inventory_asset44(z) order by z.no),'[]') into cand from public.nv_collections z where z.id in (en.asset_id,en.serial_owner);
   if jsonb_array_length(cand)=0 then select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x where x->>'id' in (en.asset_id,en.serial_owner);end if;
   items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',coalesce((select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=coalesce(en.linked_asset,en.asset_id)),(select x from jsonb_array_elements(c.expected) x where x->>'id'=coalesce(en.linked_asset,en.asset_id) limit 1)),'seen',seen,'candidates',cand,'kind',en.kind);
   continue;
  elsif en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في '||case when c.ref_id is not null then 'النسخة المرجعية' else 'السجل المعتمد' end;
  elsif en.kind='dup_code' then st:='review';why:=case when en.asset_id is null then 'الرقم «'||en.code||'» مسجل لأكثر من أصل' else 'رمز مكرر: نفس الرمز قُرئ في موقع آخر في هذه الجلسة' end;
  elsif en.linked_asset is not null then st:='unregistered';why:='أضيف للسجل بعد الاعتماد';
  else
   -- a proposed match needs the serial AND a supporting field (type, brand or model); never the name or the place alone
   select coalesce(jsonb_agg(x),'[]') into cand from jsonb_array_elements(c.expected) x
    where public.nv_identity_norm(en.serial)<>'' and public.nv_identity_norm(x->>'serial')=public.nv_identity_norm(en.serial)
      and ((en.type_id is not null and x->>'type_id'=en.type_id) or (en.brand<>'' and public.nv_identity_norm(x->>'brand')=public.nv_identity_norm(en.brand)) or (en.model<>'' and public.nv_identity_norm(x->>'model')=public.nv_identity_norm(en.model)));
   if jsonb_array_length(cand)=1 then st:='review';why:='مطابقة مقترحة بالرقم التسلسلي — تحتاج تأكيد المراجع';
   elsif jsonb_array_length(cand)>1 then st:='review';why:='الرقم التسلسلي يطابق أكثر من أصل — لا ربط تلقائي';
   elsif public.nv_identity_norm(en.serial)='' and (en.label_state='unreadable' or en.plate_state='unreadable') then st:='review';why:='الملصق أو لوحة البيانات غير مقروءة';
   else st:='unregistered';why:='موجود ميدانيًا وغير مسجل في السجل';end if;
  end if;
  items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',case when en.asset_id is not null then coalesce((select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=en.asset_id),(select x from jsonb_array_elements(c.expected) x where x->>'id'=en.asset_id limit 1)) end,'seen',seen,'candidates',cand,'kind',en.kind);
 end loop;
 return items;
end $$;

create or replace function public.nv_recon_settle(p_cycle uuid,p_key text,p_action text,p_decision text,p_note text,p_photo text default null,p_target text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
#variable_conflict use_variable
declare c public.nv_inventory_cycles;it jsonb;prev public.nv_recon_settlements;r public.nv_recon_settlements;a public.nv_collections;before_data jsonb;after_data jsonb;
 en public.nv_recon_entries;st text;target text;emp text;loc jsonb;
begin
 if not public.nv_member() or not public.nv_perm('review') or not public.nv_sub_ok() then raise exception 'review permission required' using errcode='42501';end if;
 select * into c from public.nv_inventory_cycles where id=p_cycle for update;
 if not found or not c.recon then raise exception 'NOT_RECON: هذه الدورة ليست جلسة مطابقة';end if;
 if p_decision not in('approved','rejected') then raise exception 'invalid decision';end if;
 if length(btrim(coalesce(p_note,''))) not between 3 and 1000 then raise exception 'NOTE_REQUIRED: اكتب ملاحظة التسوية (3 أحرف على الأقل)';end if;
 select x into it from jsonb_array_elements(public.nv_recon_items(c.id)) x where x->>'key'=p_key;
 if it is null then raise exception 'item not found';end if;
 st:=it->>'status';
 -- NV88: a validation project (or an imported reference) never changes the register: the decision is recorded only
 if p_decision='approved' and p_action in('update_location','add_asset') and public.nv_cycle_audit_only(c) then
  raise exception 'AUDIT_ONLY: جلسة تدقيق — لا تغيّر السجل؛ سجّل القرار بـ«إبقاء مفتوح» أو «تأكيد عدم الوجود»';end if;
 if not (p_action='keep_open' or (st='moved' and p_action='update_location') or (st='unregistered' and p_action='add_asset' and p_key like 'e:%')
   or (st='not_found' and p_action='confirm_missing') or (st='review' and p_action='confirm_match' and jsonb_array_length(coalesce(it->'candidates','[]'))>0)) then
  raise exception 'INVALID_ACTION: هذا الإجراء لا يناسب حالة «%»',st;end if;
 select * into prev from public.nv_recon_settlements where cycle_id=c.id and item_key=p_key and decision='approved' and action in('confirm_match','update_location','add_asset') order by at desc limit 1;
 if found then raise exception 'ALREADY_SETTLED: سُوّي هذا البند سابقًا';end if;
 if p_decision='approved' then
  if p_action='confirm_match' then
   target:=p_target;
   if target is null or not exists(select 1 from jsonb_array_elements(it->'candidates') x where x->>'id'=target) then raise exception 'اختر الأصل المطابق من المرشحين';end if;
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   before_data:=to_jsonb(en);update public.nv_recon_entries set linked_asset=target where id=en.id returning to_jsonb(nv_recon_entries.*) into after_data;
  elsif p_action='update_location' then
   select * into a from public.nv_collections where id=coalesce(it->'ref'->>'id','') for update;
   if not found or a.submitted_at is null then raise exception 'submitted asset required';end if;
   loc:=it->'seen';before_data:=to_jsonb(a);
   if public.nv_recon_loc(to_jsonb(a))=public.nv_recon_loc(loc) then raise exception 'الموقع في السجل مطابق للموقع الميداني';end if;
   perform set_config('solvix.transfer44','on',true);
   update public.nv_collections set school_id=c.building_id,floor=loc->>'floor',room_number=loc->>'room_number',room_name_id=coalesce(nullif(loc->>'room_name_id',''),room_name_id),
    review_status=null,review_note='',reviewed_by=null,reviewed_at=null where id=a.id returning * into a;
   perform set_config('solvix.transfer44','',true);
   after_data:=to_jsonb(a);
   insert into public.nv_asset_movements(id,asset_id,from_data,to_data,reason,actor) values(gen_random_uuid(),a.id,before_data,after_data,'مطابقة الحصر: '||btrim(p_note),auth.uid());
  elsif p_action='add_asset' then
   select * into en from public.nv_recon_entries where id=substr(p_key,3)::uuid for update;
   if en.type_id is null then raise exception 'TYPE_REQUIRED: نوع الأصل مطلوب لإضافته للسجل';end if;
   select id into emp from public.nv_employees where user_id=en.actor;if emp is null then emp:=c.owner_id;end if;
   insert into public.nv_collections(id,employee_id,school_id,floor,room_number,room_name_id,category_id,type_id,condition_id,quantity,brand,model,serial,asset_image,notes,submitted_at)
   values(gen_random_uuid()::text,emp,c.building_id,en.floor,en.room_number,en.room_name_id,(select cat from public.nv_types where id=en.type_id),en.type_id,en.condition_id,1,en.brand,en.model,en.serial,en.photo,
     'أضيف من مطابقة الحصر: '||btrim(p_note),now()) returning * into a;
   update public.nv_recon_entries set linked_asset=a.id where id=en.id;
   before_data:=null;after_data:=to_jsonb(a);
  end if;
 end if;
 insert into public.nv_recon_settlements(cycle_id,item_key,action,decision,note,photo,target_asset,before_data,after_data,actor)
 values(c.id,p_key,p_action,p_decision,btrim(p_note),nullif(left(coalesce(p_photo,''),120),''),coalesce(target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,auth.uid()) returning * into r;
 insert into public.nv_inventory_events(cycle_id,action,asset_id,before_data,after_data,reason,actor)
 values(c.id,'recon_'||p_action||'_'||p_decision,coalesce(a.id,target,case when p_key like 'a:%' or p_key like 'o:%' then substr(p_key,3) end),before_data,after_data,btrim(p_note),auth.uid());
 return to_jsonb(r);
end $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','067','items',jsonb_build_array(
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
    jsonb_build_object('m','060','name','الفواتير الضريبية والمدفوعات والتهيئة','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_invoices')),
    jsonb_build_object('m','061','name','شعارات التقارير','ok',exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_logos_ok')),
    jsonb_build_object('m','063','name','نهاية المشروع والتسليم','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_subscription' and column_name='stage')),
    jsonb_build_object('m','064','name','المسميات الوظيفية ومشاريع كل شخص','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_title_perms')),
    jsonb_build_object('m','065','name','فصل المشاريع وربط المبنى بأكثر من مشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_buildings')),
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state')),
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs'))));
end $$;

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in(
   'nv_project_ref_take','nv_project_ref_begin','nv_project_ref_add','nv_project_ref_seal','nv_project_ref_verify','nv_project_ref_rows','nv_project_refs_list','nv_project_ref_drop',
   'nv_ref_hash','nv_proj_has_school','nv_ref_proj','nv_ref_label','nv_ref_seal_i','nv_cycle_audit_only','nv_recon_scan_ref','nv_recon_items','nv_recon_scan','nv_recon_settle','nv_inventory_plan44','nv_inventory_start44') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_(project_ref_(take|begin|add|seal|verify|rows|drop)|project_refs_list|recon_(scan|settle)|inventory_(plan44|start44))\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;
notify pgrst, 'reload schema';
commit;
