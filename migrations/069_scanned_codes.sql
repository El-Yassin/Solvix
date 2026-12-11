-- NV91 — the code already stuck on an asset (QR / barcode) becomes its code in the system. Run in EVERY client database after 068. Idempotent.
--  nv_collections.tag (the external code, unique through nv_identity_guard) gains tag_src: 'existing' = a code that was on the asset,
--  'pre' = a label printed in advance and stuck during the survey. A bound code counts as a confirmed label (label_at / label_check 'ok'),
--  so no new label is printed for it. Pre-printed numbers are reserved per prefix (nv_prelabel_reserve) so two batches never repeat.
begin;
alter table public.nv_collections add column if not exists tag_src text;
do $c$ begin alter table public.nv_collections add constraint nv_coll_tag_src_chk check (tag_src is null or tag_src in ('existing','pre')); exception when duplicate_object then null; end $c$;
create index if not exists nv_collections_tag_norm on public.nv_collections(public.nv_identity_norm(tag)) where tag<>'';

-- binding a code = the label is done; removing it undoes only what the binding set (a label photo stays)
create or replace function public.nv_tag_bind_trg() returns trigger language plpgsql security definer set search_path=public as $$
begin
  new.tag := left(btrim(coalesce(new.tag,'')),120);
  if new.tag = '' then new.tag_src := null; end if;
  if new.tag_src is not null and (tg_op='INSERT' or new.tag is distinct from old.tag or old.tag_src is null) then
    new.label_at := now(); new.label_check := 'ok'; new.label_note := null;
    new.label_by := case when public.nv_my_emp() is not null and not public.nv_can_read() then 'emp:'||public.nv_my_emp() else 'admin' end;
  elsif tg_op='UPDATE' and new.tag_src is null and old.tag_src is not null and new.label_photo is null and new.label_check='ok' then
    new.label_at := null; new.label_check := null; new.label_by := null;
  end if;
  return new;
end $$;
drop trigger if exists zz_nv_tag_bind_t on public.nv_collections;
-- named after nv_coll_t / nv_identity_guard so it runs last among the BEFORE triggers
create trigger zz_nv_tag_bind_t before insert or update on public.nv_collections for each row execute function public.nv_tag_bind_trg();

-- reserved numbers of labels printed in advance
create table if not exists public.nv_prelabels(prefix text primary key check (prefix ~ '^[A-Z0-9-]{1,10}$'), next bigint not null default 1 check (next >= 1),
  printed bigint not null default 0, updated_at timestamptz not null default now(), updated_by text);
alter table public.nv_prelabels enable row level security;
revoke all on public.nv_prelabels from anon, authenticated;
create or replace function public.nv_prelabel_reserve(p_prefix text, p_count int) returns jsonb
language plpgsql security definer set search_path=public as $$
declare px text := upper(btrim(coalesce(p_prefix,''))); s bigint;
begin
  if not public.nv_perm('edit') then raise exception 'not allowed' using errcode='42501'; end if;
  if px !~ '^[A-Z0-9-]{1,10}$' then raise exception 'invalid prefix'; end if;
  if p_count is null or p_count < 1 or p_count > 2000 then raise exception 'invalid count'; end if;
  insert into public.nv_prelabels(prefix) values (px) on conflict (prefix) do nothing;
  update public.nv_prelabels set next = next + p_count, printed = printed + p_count, updated_at = now(), updated_by = coalesce(auth.uid()::text,'')
    where prefix = px returning next - p_count into s;
  return jsonb_build_object('prefix',px,'start',s,'count',p_count);
end $$;
create or replace function public.nv_prelabel_list() returns jsonb language sql stable security definer set search_path=public as $$
  select case when public.nv_perm('edit') then coalesce(jsonb_agg(jsonb_build_object('prefix',prefix,'next',next,'printed',printed,
    'bound',(select count(*) from public.nv_collections c where c.tag_src='pre' and c.tag like p.prefix||'%')) order by prefix),'[]'::jsonb) else '[]'::jsonb end
  from public.nv_prelabels p $$;
revoke all on function public.nv_prelabel_reserve(text,int), public.nv_prelabel_list() from public, anon;
grant execute on function public.nv_prelabel_reserve(text,int), public.nv_prelabel_list() to authenticated;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','069','items',jsonb_build_array(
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
    jsonb_build_object('m','067','name','النسخة المرجعية المختومة للمشروع','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_project_refs')),
    jsonb_build_object('m','068','name','مستويات تصنيف الأصول حسب العميل','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_types' and column_name='l5')),
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src'))));
end $$;
notify pgrst, 'reload schema';
commit;
