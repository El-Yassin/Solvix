-- NV122 — «خريطة المنصة»: flowcharts of the whole platform, readable and editable ONLY by the platform owner (nv_platform()).
-- PROVIDER / site project only (does nothing in a client database: there is no nv_clients there).
-- The charts live in the database, never inside index.html (the app file is public: anyone can read its text).
-- Every save keeps the previous text as a version; built-in charts are refreshed by a later run of this file only while the owner has not edited them.
do $m$ begin
if to_regclass('public.nv_clients') is null then return; end if;

create table if not exists public.nv_plat_maps(
  id text primary key check (id ~ '^[a-z0-9_-]{1,40}$'),
  title text not null check (length(btrim(title)) between 1 and 120),
  grp text not null default 'other' check (length(grp) between 1 and 40),
  ord int not null default 100,
  body text not null check (length(body) between 1 and 60000),
  note text check (note is null or length(note) <= 4000),
  ver int not null default 1,
  builtin boolean not null default false,
  edited boolean not null default false,
  archived boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid,
  updated_name text);
create table if not exists public.nv_plat_map_vers(
  map_id text not null references public.nv_plat_maps(id) on delete cascade,
  ver int not null,
  title text not null,
  body text not null,
  note text,
  at timestamptz not null default now(),
  by_id uuid,
  by_name text,
  primary key (map_id, ver));
alter table public.nv_plat_maps enable row level security;
alter table public.nv_plat_map_vers enable row level security;
revoke all on public.nv_plat_maps from public, anon, authenticated;
revoke all on public.nv_plat_map_vers from public, anon, authenticated;
end $m$;

create or replace function public.nv_pmap_ok() returns void language plpgsql stable security definer set search_path = public as $f$
begin
  if to_regclass('public.nv_plat_maps') is null then raise exception 'platform map not available here'; end if;
  if not coalesce(public.nv_platform(), false) then raise exception 'only the platform owner' using errcode = '42501'; end if;
end $f$;
revoke all on function public.nv_pmap_ok() from public, anon, authenticated;

-- every chart (archived too) with its text
create or replace function public.nv_pmap_list() returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_pmap_ok();
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('id', id, 'title', title, 'grp', grp, 'ord', ord, 'body', body, 'note', note, 'ver', ver,
      'builtin', builtin, 'edited', edited, 'archived', archived, 'updated_at', updated_at, 'updated_name', updated_name) order by ord, title), '[]'::jsonb)
    from public.nv_plat_maps $q$ into r;
  return r;
end $f$;

-- add (no id) or change a chart; p.base = the version the editor started from (stale → «version conflict»)
create or replace function public.nv_pmap_save(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v_id text := nullif(btrim(coalesce(p->>'id', '')), ''); v_t text := btrim(coalesce(p->>'title', '')); v_b text := coalesce(p->>'body', '');
  v_g text := coalesce(nullif(btrim(p->>'grp'), ''), 'other'); v_o int; v_n text := nullif(btrim(coalesce(p->>'note', '')), '');
  v_name text; v_cur record; v_ver int;
begin
  perform public.nv_pmap_ok();
  if length(v_t) < 1 or length(v_t) > 120 then raise exception 'title required'; end if;
  if length(btrim(v_b)) < 1 or length(v_b) > 60000 then raise exception 'chart text required'; end if;
  if v_n is not null and length(v_n) > 4000 then raise exception 'note too long'; end if;
  if length(v_g) > 40 then raise exception 'invalid group'; end if;
  begin v_o := coalesce((p->>'ord')::int, 100); exception when others then v_o := 100; end;
  select coalesce(nullif(name, ''), email) into v_name from public.nv_staff where user_id = auth.uid();
  if v_id is null then
    v_id := 'm' || substr(md5(random()::text || clock_timestamp()::text), 1, 10);
    insert into public.nv_plat_maps(id, title, grp, ord, body, note, ver, edited, updated_by, updated_name)
    values (v_id, v_t, v_g, v_o, v_b, v_n, 1, true, auth.uid(), v_name);
    insert into public.nv_plat_map_vers values (v_id, 1, v_t, v_b, v_n, now(), auth.uid(), v_name);
    return jsonb_build_object('id', v_id, 'ver', 1);
  end if;
  select * into v_cur from public.nv_plat_maps where id = v_id for update;
  if not found then raise exception 'chart not found'; end if;
  if p ? 'base' and (p->>'base')::int <> v_cur.ver then raise exception 'version conflict'; end if;
  if v_cur.title = v_t and v_cur.body = v_b and coalesce(v_cur.note, '') = coalesce(v_n, '') and v_cur.grp = v_g and v_cur.ord = v_o then
    return jsonb_build_object('id', v_id, 'ver', v_cur.ver, 'same', true); end if;
  v_ver := v_cur.ver + 1;
  update public.nv_plat_maps set title = v_t, grp = v_g, ord = v_o, body = v_b, note = v_n, ver = v_ver, edited = true,
    updated_at = now(), updated_by = auth.uid(), updated_name = v_name where id = v_id;
  insert into public.nv_plat_map_vers values (v_id, v_ver, v_t, v_b, v_n, now(), auth.uid(), v_name);
  return jsonb_build_object('id', v_id, 'ver', v_ver);
end $f$;

create or replace function public.nv_pmap_versions(p_id text) returns jsonb language plpgsql stable security definer set search_path = public as $f$
declare r jsonb;
begin
  perform public.nv_pmap_ok();
  execute $q$ select coalesce(jsonb_agg(jsonb_build_object('ver', ver, 'title', title, 'body', body, 'note', note, 'at', at, 'by_name', by_name) order by ver desc), '[]'::jsonb)
    from public.nv_plat_map_vers where map_id = $1 $q$ into r using p_id;
  return r;
end $f$;

-- bring an older version back as a NEW version (nothing is lost)
create or replace function public.nv_pmap_restore(p_id text, p_ver int) returns jsonb language plpgsql security definer set search_path = public as $f$
declare v record; c record;
begin
  perform public.nv_pmap_ok();
  select * into v from public.nv_plat_map_vers where map_id = p_id and ver = p_ver;
  if not found then raise exception 'version not found'; end if;
  select * into c from public.nv_plat_maps where id = p_id;
  return public.nv_pmap_save(jsonb_build_object('id', p_id, 'title', v.title, 'body', v.body, 'note', v.note, 'grp', c.grp, 'ord', c.ord));
end $f$;

create or replace function public.nv_pmap_archive(p_id text, p_on boolean) returns void language plpgsql security definer set search_path = public as $f$
begin
  perform public.nv_pmap_ok();
  update public.nv_plat_maps set archived = coalesce(p_on, true), updated_at = now() where id = p_id;
  if not found then raise exception 'chart not found'; end if;
end $f$;

do $g$ begin
  revoke all on function public.nv_pmap_list() from public, anon;
  revoke all on function public.nv_pmap_save(jsonb) from public, anon;
  revoke all on function public.nv_pmap_versions(text) from public, anon;
  revoke all on function public.nv_pmap_restore(text, int) from public, anon;
  revoke all on function public.nv_pmap_archive(text, boolean) from public, anon;
  grant execute on function public.nv_pmap_list() to authenticated;
  grant execute on function public.nv_pmap_save(jsonb) to authenticated;
  grant execute on function public.nv_pmap_versions(text) to authenticated;
  grant execute on function public.nv_pmap_restore(text, int) to authenticated;
  grant execute on function public.nv_pmap_archive(text, boolean) to authenticated;
end $g$;

-- built-in charts (refreshed on a re-run only while the owner has not edited them; added only where nv_clients has rows)
do $s$
declare r record;
begin
-- only the platform's own project has clients; a client database (same setup file) gets the table but no charts
if to_regclass('public.nv_plat_maps') is null or not exists(select 1 from public.nv_clients) then return; end if;
for r in select * from (values
('journey', 'رحلة العميل الجديدة (مقترح NV123–NV128)', 'plan', 10, $mm$flowchart TD
  A["زائر يفتح صفحة الأسعار في الموقع"] --> M0{"ماذا يريد العميل؟"}
  M0 -->|"تأجير المنصة: فريقه يعمل"| B["حاسبة: نوع المشروع + المباني والأصول التقديرية"]
  M0 -->|"خدمة كاملة: فرقنا تعمل وتسلّم التقارير"| B
  B --> C["سعر تقديري فوري"]
  C --> D["بيانات العميل والشركة والمشروع"]
  D --> E["عميل محتمل + كود ثابت CL-####"]
  E --> F["بريد برابط خاص + واتساب"]
  F --> G["صفحة الطلب بالرابط"]
  G --> H{"نوع المشروع"}
  H -->|"حصر"| I1["قالب المباني"]
  H -->|"تدقيق / مطابقة"| I2["قالب المباني + قالب سجل الأصول"]
  I1 --> J["تنزيل القالب المحمي ← تعبئته ← رفعه"]
  I2 --> J
  J --> K{"فحص الملف"}
  K -->|"معدّل أو أخطاء"| L["رفض مع السبب لكل صف"] --> J
  K -->|"سليم"| N["السعر يُعاد حسابه + طلبات إضافية (المستويات، الوحدات، المدة)"]
  N --> P{"الخيار"}
  P -->|"حفظ"| Q["يرجع بنفس الرابط + تذكير"] --> G
  P -->|"عرض سعر"| R["PDF برقم QT ← متابعة المبيعات"]
  P -->|"دفع"| S["عقد بكود على البريد أو دفع مباشر"] --> T["فاتورة ← ميسر"]
  T --> U["تجهيز المشروع بموافقة المالك"]
  U --> X{"طريقة العمل"}
  X -->|"تأجير"| X1["حسابات فريق العميل"]
  X -->|"خدمة كاملة"| X2["قاعدة مستقلة للعميل ← فرقنا تنفذ فيها ← ممثله يتابع ويعتمد ← التقارير وشهادة التسليم"]$mm$,
 'مقترح معتمد بقرارات المالك: سعر الحصر بالمبنى والأصل معاً، مستويات التصنيف يختارها العميل وتؤثر في السعر، الدفع بالعقد أو مباشرة، التجهيز بموافقة المالك، واتساب زر + مزوّد آلي، المطابقة ظاهرة للعملاء، والخدمة الكاملة تُنفَّذ في قاعدة مستقلة للعميل يدخل عليها ممثله.'),
('sales', 'البيع وإنشاء المشاريع', 'sales', 20, $mm$flowchart TD
  A0["حاسبة الموقع: احسب السعر"] --> A1["طلب سعر RQ برمز مالك ثابت CL + بريد ورابط خاص"]
  A1 --> B1["طلبات الأسعار: جديد ← تم التواصل ← أُرسل العرض ← اتفاق"]
  B1 --> C
  A["طلب من الموقع (nv_leads)"] --> B["طلبات العملاء: جديد ← تم التواصل ← فاز / خسر"]
  B --> C["العملاء: عميل جديد + كود ثابت CL-####"]
  C --> D["العقود: قالب ترخيص أو خدمة ← إرسال الرابط"]
  D --> E["العميل يفتح العقد ← كود على البريد ← قبول"]
  E --> F["client-manager: تجهيز قاعدة العميل + حساب المالك"]
  C -->|"بدون عقد"| F
  F --> G["بيانات الدخول: واتساب / بريد / نسخ"]
  F --> H["خطة الفواتير ← فاتورة ضريبية برمز QR"]
  H --> I{"الدفع"}
  I -->|"ميسر"| J["رابط دفع ← تأكيد من البوابة"]
  I -->|"تحويل / نقدي"| K["تسجيل دفعة يدوياً"]
  C --> L["سجل المشاريع: مشروع بنوعه + اتفاق من 6 بنود"]
  L --> M["دفع المشروع إلى قاعدة العميل"]
  C --> N["ملف العميل: المستندات، العقود، الفواتير، الحسابات، الاستخدام الشهري"]$mm$, null),
('prep', 'التحضير للمشروع', 'prep', 30, $mm$flowchart TD
  A["مشروع بنوعه: حصر / تدقيق / مطابقة"] --> B["اتفاق المشروع مع المالك: 6 خطوات"]
  B --> B1["المعتمد"]
  B --> B2["مستويات التصنيف 1–6"]
  B --> B3["نطاق الأصول"]
  B --> B4["نوع المشروع"]
  B --> B5["بيانات المالك والشعارات"]
  B --> B6["بيانات أخرى: نموذج المباني، الحقول، الملصق"]
  B2 --> C["دليل الأصول (الأكواد والأهمية)"]
  B6 --> D["المباني: إضافة أو Excel + الإحداثيات + ربط بالمشروع"]
  D --> E["المستخدمون: المسمى ← الصلاحيات ← المشاريع لكل شخص"]
  E --> F["خطة الحصر: موجة، تواريخ، قائد، مشرف، معتمد، مُقيِّمون وفئاتهم"]
  F --> G["دورة الاعتماد: مراحل المشروع ← مسؤول كل مرحلة ← مهلة"]
  G --> H["إعدادات الملصق والأكواد المطبوعة مسبقاً"]
  H --> I["جاهز للميدان"]$mm$, null),
('field', 'العمل الميداني (المُقيِّم)', 'field', 40, $mm$flowchart TD
  A["دخول المُقيِّم"] --> B["الرئيسية: اليوم مقابل الهدف + يحتاج إجراء"]
  B --> C["مبانيي: مباني الخطة أولاً"]
  C --> D["الدور ← الغرفة ← المنطقة"]
  D --> E{"الغرفة متاحة؟"}
  E -->|"لا"| E1["تعذّر الوصول: سبب + صورة"]
  E -->|"نعم"| F["أصل جديد: التصنيف بالمستويات"]
  F --> G["الحالة، الكمية، الماركة، الموديل، الرقم التسلسلي"]
  G --> H["صورة الأصل (مطلوبة) + لوحة البيانات (اختيارية)"]
  H --> H1["فحص المسافة من المبنى GPS"]
  H --> H2["قراءة اللوحة / المساعد الذكي"]
  H1 --> I["حفظ: يعمل دون اتصال"]
  H2 --> I
  I --> J["الرفع عند الاتصال ← رقم Tag"]
  J --> K{"الملصق"}
  K -->|"كود موجود على الأصل"| K1["ربط الكود"]
  K -->|"ملصق جديد"| K2["طباعة ← لصق ← تصوير للتأكيد"]
  K1 --> L["الغرفة مكتملة"]
  K2 --> L
  L --> M["إنهاء المبنى ← بريد بالتقرير الكامل"]$mm$, null),
('review', 'المراجعة والاعتماد', 'review', 50, $mm$flowchart TD
  A["أصل مرسل"] --> B["مراجعة الصور: اعتماد أو إرجاع بملاحظة"]
  A --> C["مسار اعتماد المشروع (أو المسار الافتراضي)"]
  C --> D["المرحلة الحالية ← مسؤولها: المسار / أشخاص / قائد / مشرف / معتمد الخطة / تخصيص للمبنى"]
  D --> E{"قرار المرحلة"}
  E -->|"اعتماد"| F{"آخر مرحلة؟"}
  F -->|"لا"| D
  F -->|"نعم"| G["معتمد نهائياً"]
  E -->|"إرجاع"| H["إشعار للمُقيِّم + سبب"]
  H --> I["تعديل وإعادة إرسال"] --> D
  D --> J["مهلة المرحلة ← متأخر يظهر بالأحمر"]
  G --> K["مهامي + لوحة التحكم + الإجراء التالي"]$mm$, null),
('inventory', 'الجرد والتدقيق والمطابقة', 'inv', 60, $mm$flowchart TD
  A["نسخة مرجعية: من السجل أو من ملف"] --> B["ختم النسخة + بصمة SHA-256"]
  B --> C["خطة جرد ← جلسة"]
  C --> D["مسح كود Solvix أو كود العميل"]
  C --> E["أصل بلا كود: رقم تسلسلي + بيانات + صورة"]
  C --> F["حالة الغرفة: مكتملة / مقفلة بسبب"]
  D --> G{"التصنيف"}
  E --> G
  F --> G
  G --> G1["مطابق"]
  G --> G2["منقول"]
  G --> G3["غير مسجل"]
  G --> G4["غير موجود"]
  G --> G5["يحتاج مراجعة / تعارض رقم تسلسلي"]
  G --> G6["لم يُفحص"]
  G2 --> H["التسوية: تأكيد، تحديث موقع، إضافة، إبقاء مفتوح، تأكيد فقد"]
  G3 --> H
  G4 --> H
  G5 --> H
  H --> I{"نوع المشروع"}
  I -->|"تدقيق"| I1["تقرير فقط: السجل لا يتغير"]
  I -->|"مطابقة"| I2["السجل يُحدَّث بموافقة موثقة"]$mm$, null),
('deliver', 'التسليم ونهاية المشروع', 'deliver', 70, $mm$flowchart TD
  A["التقارير: الحالة، الصيانة، الملصقات، المُقيِّمون، الفئات، تعذّر الوصول"] --> B["Excel كامل بالصور و QR"]
  A --> C["تقرير المبنى الشامل PDF"]
  A --> D["ملف الصور ZIP"]
  B --> E["بوابة العميل: ممثل المالك أو الاستشاري"]
  C --> E
  E --> F{"قرار العميل على المبنى أو المشروع"}
  F -->|"رفض بسبب"| G["إشعار جوال + بريد للفريق"] --> H["تصحيح"] --> E
  F -->|"اعتماد"| I["شهادة التسليم برمز تحقق و QR"]
  I --> J["حزمة نهاية المشروع ← تأكيد الاستلام"]
  J --> K{"بعد التسليم"}
  K -->|"إغلاق"| K1["المشروع مغلق"]
  K -->|"مشاهدة"| K2["قراءة وتصدير فقط حتى نهاية المدة"]$mm$, null),
('system', 'النظام: الاشتراك والصلاحيات والإشعارات والدعم', 'system', 80, $mm$flowchart TD
  S["الاشتراك"] --> S1["مرحلة: عمل / مشاهدة / مغلق"]
  S --> S2["الحدود: مباني، مُقيِّمون، إدارة، أصول، مشاريع"]
  S --> S3["تذكير 14 / 7 / 1 / 0 يوم ← طلب تجديد"]
  S --> S4["الوحدات لكل عميل + حالة الميزات: متاح / تجريبي / قريباً"]
  P["الصلاحيات"] --> P1["المسمى الوظيفي ← مصفوفة الصلاحيات"]
  P1 --> P2["استثناء لكل شخص"]
  P2 --> P3["المشاريع لكل شخص + إخفاء صفحات"]
  N["حدث في المنصة"] --> N1["طابور الإشعارات"]
  N1 --> N2["الجرس داخل المنصة"]
  N1 --> N3["وظيفة الإشعارات ← الجوال"]
  N1 --> N4["بريد: إنهاء مبنى، رفض العميل، تقرير أسبوعي"]
  T["الدعم الفني"] --> T1["تذكرة من أي مشروع ← فريق المنصة"]
  T1 --> T2["رد ← بريد للعميل ← إغلاق"]
  B["النسخ والبيانات"] --> B1["نسخ احتياطي / استيراد"]
  B --> B2["حذف الاشتراك وكل بياناته (مدير النظام)"]$mm$, null),
('access', 'الدخول والحسابات', 'system', 90, $mm$flowchart TD
  A["صفحة الدخول"] --> B{"الحساب"}
  B -->|"بريد + كلمة مرور"| C["الموقع الرئيسي"]
  B -->|"رقم موظف"| C
  C -->|"الحساب في مشروع عميل"| D["البحث بالبريد أو كود الشركة ← فتح مشروعه"]
  A --> E["نسيت كلمة المرور ← كود 6 أرقام بالبريد ← كلمة جديدة"]
  C --> F{"الدور"}
  D --> F
  F -->|"مُقيِّم / قائد فريق (وضع ميداني)"| G["تطبيق الميدان"]
  F -->|"إدارة"| H["لوحة التحكم"]
  F -->|"ممثل العميل"| I["بوابة العميل"]
  F -->|"مالك المنصة"| J["البيع وإنشاء المشاريع + خريطة المنصة"]
  G --> K["التطبيق المثبت على الجوال ← يعمل دون اتصال"]$mm$, null)
) as t(id, title, grp, ord, body, note)
loop
  insert into public.nv_plat_maps(id, title, grp, ord, body, note, ver, builtin, updated_name)
  values (r.id, r.title, r.grp, r.ord, r.body, r.note, 1, true, 'Solvix')
  on conflict (id) do update set title = excluded.title, grp = excluded.grp, ord = excluded.ord, body = excluded.body, note = excluded.note,
    ver = public.nv_plat_maps.ver + 1, updated_at = now(), updated_name = 'Solvix'
    where public.nv_plat_maps.builtin and not public.nv_plat_maps.edited and public.nv_plat_maps.body is distinct from excluded.body;
  insert into public.nv_plat_map_vers(map_id, ver, title, body, note, by_name)
  select id, ver, title, body, note, 'Solvix' from public.nv_plat_maps where id = r.id
  on conflict (map_id, ver) do nothing;
end loop;
end $s$;
