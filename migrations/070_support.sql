-- NV92 — help and support. Tickets live in the PLATFORM's own project (the site's SOLVIX_CFG), so the platform team sees the problems of
--  every client database in one place. Run in every database (harmless in a client database: nobody there opens the support page).
--  A user (signed in to any client project, or not) raises a ticket through anon nv_support_new → code SUP-YYYY-#### + a private 64-hex
--  token kept on his device; he follows it and replies with the token (nv_support_mine / nv_support_user_reply). The platform team
--  (nv_plat('support')) lists, answers, changes the status and assigns. No direct table access.
begin;
create table if not exists public.nv_support(
  id uuid primary key default gen_random_uuid(), code text not null unique, token text not null unique,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  category text not null check (category in ('bug','howto','access','billing','feature','other')),
  priority text not null default 'normal' check (priority in ('normal','urgent')),
  status text not null default 'open' check (status in ('open','pending','resolved','closed')),
  subject text not null, body text not null, shot text,
  name text not null, email text not null default '', phone text not null default '', role text not null default '',
  project_host text not null default '', project_name text not null default '', client_id uuid,
  diag jsonb not null default '{}', source text not null default 'app',
  assignee uuid, assignee_name text, first_reply_at timestamptz, resolved_at timestamptz,
  user_seen_at timestamptz, staff_seen_at timestamptz, mail_new_at timestamptz);
create index if not exists nv_support_status on public.nv_support(status, updated_at desc);
create table if not exists public.nv_support_msgs(
  id uuid primary key default gen_random_uuid(), ticket uuid not null references public.nv_support(id) on delete cascade,
  at timestamptz not null default now(), by_kind text not null check (by_kind in ('user','staff','note','system')),
  by_name text not null default '', body text not null, shot text, mailed_at timestamptz);
create index if not exists nv_support_msgs_t on public.nv_support_msgs(ticket, at);
alter table public.nv_support enable row level security;
alter table public.nv_support_msgs enable row level security;
revoke all on public.nv_support, public.nv_support_msgs from anon, authenticated;
create sequence if not exists public.nv_support_seq;

-- the support page is a platform page: allow the key «support» in the platform team's pages
create or replace function public.nv_plat_pages_ok(p jsonb) returns boolean language sql immutable as $$
  select p is null or (jsonb_typeof(p) = 'object' and not exists(select 1 from jsonb_each(p) e where e.key not in ('clients','contracts','billing','leads','support') or e.value not in ('"view"'::jsonb,'"edit"'::jsonb))) $$;

create or replace function public.nv_support_shot_ok(s text) returns boolean language sql immutable as $$
  select s is null or (length(s) <= 600000 and s ~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$') $$;

create or replace function public.nv_support_new(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_name text := left(btrim(coalesce(p->>'name','')),120); v_email text := lower(btrim(coalesce(p->>'email','')));
  v_phone text := left(regexp_replace(coalesce(p->>'phone',''),'[^0-9+]','','g'),20); v_sub text := left(btrim(coalesce(p->>'subject','')),160);
  v_body text := left(btrim(coalesce(p->>'body','')),5000); v_cat text := coalesce(p->>'category','other'); v_pri text := coalesce(p->>'priority','normal');
  v_shot text := nullif(p->>'shot',''); v_host text := lower(left(btrim(coalesce(p->>'project_host','')),200)); v_cl uuid; v_id uuid; v_code text; v_tok text; d jsonb;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid request'; end if;
  if coalesce(p->>'website','') <> '' then return jsonb_build_object('ok', true); end if;   -- honeypot
  if length(v_name) < 2 then raise exception 'name required'; end if;
  if v_email = '' and length(regexp_replace(v_phone,'[^0-9]','','g')) < 7 then raise exception 'contact required'; end if;
  if v_email <> '' and (length(v_email) > 160 or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') then raise exception 'invalid email'; end if;
  if length(v_sub) < 3 then raise exception 'subject required'; end if;
  if length(v_body) < 10 then raise exception 'description required'; end if;
  if v_cat not in ('bug','howto','access','billing','feature','other') then raise exception 'invalid category'; end if;
  if v_pri not in ('normal','urgent') then raise exception 'invalid priority'; end if;
  if not public.nv_support_shot_ok(v_shot) then raise exception 'invalid screenshot'; end if;
  if (select count(*) from public.nv_support where created_at > now() - interval '1 hour'
        and ((v_email <> '' and email = v_email) or (v_phone <> '' and phone = v_phone))) >= 5 then raise exception 'too many requests'; end if;
  if (select count(*) from public.nv_support where created_at > now() - interval '1 hour') >= 120 then raise exception 'busy'; end if;
  -- diagnostics: a flat object of short values only
  select coalesce(jsonb_object_agg(left(key,40), to_jsonb(left(value #>> '{}',300))),'{}'::jsonb) into d
    from (select * from jsonb_each(case when jsonb_typeof(p->'diag') = 'object' then p->'diag' else '{}'::jsonb end) limit 30) x;
  if to_regclass('public.nv_clients') is not null and v_host <> '' then
    execute 'select id from public.nv_clients where lower(project_url) like $1 limit 1' into v_cl using '%'||v_host||'%';
  end if;
  v_code := 'SUP-'||to_char(now(),'YYYY')||'-'||lpad(nextval('public.nv_support_seq')::text,4,'0');
  v_tok := md5(gen_random_uuid()::text)||md5(gen_random_uuid()::text);
  insert into public.nv_support(code,token,category,priority,subject,body,shot,name,email,phone,role,project_host,project_name,client_id,diag,source)
  values (v_code,v_tok,v_cat,v_pri,v_sub,v_body,v_shot,v_name,v_email,v_phone,left(coalesce(p->>'role',''),40),v_host,
          left(btrim(coalesce(p->>'project_name','')),160),v_cl,d,left(coalesce(nullif(p->>'source',''),'app'),20))
  returning id into v_id;
  insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (v_id,'system','','تم استلام طلبك برقم '||v_code||'. سيتواصل معك فريق الدعم.');
  return jsonb_build_object('ok', true, 'id', v_id, 'code', v_code, 'token', v_tok);
end $$;

-- the requester follows his tickets with their tokens (≤ 50)
create or replace function public.nv_support_mine(p_tokens text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if p_tokens is null or cardinality(p_tokens) > 50 then raise exception 'invalid request'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('code',s.code,'token',s.token,'status',s.status,'subject',s.subject,'category',s.category,'priority',s.priority,
      'created_at',s.created_at,'updated_at',s.updated_at,'unread',exists(select 1 from public.nv_support_msgs m where m.ticket = s.id and m.by_kind = 'staff' and m.at > coalesce(s.user_seen_at,'epoch')),
      'msgs',(select coalesce(jsonb_agg(jsonb_build_object('at',m.at,'by',m.by_kind,'name',case when m.by_kind = 'staff' then 'فريق الدعم' else m.by_name end,'body',m.body,'shot',m.shot is not null) order by m.at),'[]'::jsonb)
              from public.nv_support_msgs m where m.ticket = s.id and m.by_kind <> 'note')) order by s.updated_at desc),'[]'::jsonb)
    into r from public.nv_support s where s.token = any(p_tokens) and p_tokens <> '{}';
  return r;
end $$;
create or replace function public.nv_support_seen(p_token text) returns void language sql security definer set search_path = public as $$
  update public.nv_support set user_seen_at = now() where token = p_token and length(p_token) = 64 $$;

create or replace function public.nv_support_user_reply(p_token text, p_body text, p_shot text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.nv_support; v text := left(btrim(coalesce(p_body,'')),5000);
begin
  select * into t from public.nv_support where token = p_token and length(p_token) = 64 for update;
  if t.id is null then raise exception 'ticket not found'; end if;
  if length(v) < 2 then raise exception 'message required'; end if;
  if not public.nv_support_shot_ok(nullif(p_shot,'')) then raise exception 'invalid screenshot'; end if;
  if (select count(*) from public.nv_support_msgs where ticket = t.id and by_kind = 'user' and at > now() - interval '1 hour') >= 20 then raise exception 'too many requests'; end if;
  insert into public.nv_support_msgs(ticket,by_kind,by_name,body,shot) values (t.id,'user',t.name,v,nullif(p_shot,''));
  -- a reply reopens a ticket that was answered or solved
  update public.nv_support set updated_at = now(), user_seen_at = now(), status = case when status in ('pending','resolved','closed') then 'open' else status end,
    resolved_at = case when status in ('resolved','closed') then null else resolved_at end where id = t.id;
  return jsonb_build_object('ok', true);
end $$;

-- the platform team
create or replace function public.nv_support_list(p_status text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(x order by x->>'updated_at' desc) from (
    select to_jsonb(s) - 'token' - 'shot' || jsonb_build_object('has_shot', s.shot is not null,
      'client_name', (case when to_regclass('public.nv_clients') is not null and s.client_id is not null then (select c.name from public.nv_clients c where c.id = s.client_id) end),
      'last_by', (select m.by_kind from public.nv_support_msgs m where m.ticket = s.id and m.by_kind in ('user','staff') order by m.at desc limit 1),
      'unread', exists(select 1 from public.nv_support_msgs m where m.ticket = s.id and m.by_kind = 'user' and m.at > coalesce(s.staff_seen_at,'epoch'))) x
    from public.nv_support s where p_status is null or s.status = p_status order by s.updated_at desc limit 1000) q),'[]'::jsonb);
end $$;
create or replace function public.nv_support_get(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  update public.nv_support set staff_seen_at = now() where id = p_id;
  select to_jsonb(s) - 'token' || jsonb_build_object('msgs',(select coalesce(jsonb_agg(to_jsonb(m) order by m.at),'[]'::jsonb) from public.nv_support_msgs m where m.ticket = s.id))
    into r from public.nv_support s where s.id = p_id;
  if r is null then raise exception 'ticket not found'; end if;
  return r;
end $$;
create or replace function public.nv_support_act(p_id uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.nv_support; v_body text := left(btrim(coalesce(p->>'body','')),5000); v_kind text := coalesce(p->>'kind',''); v_st text := nullif(p->>'status','');
  me text := coalesce((select coalesce(nullif(s.name,''),s.email) from public.nv_staff s where s.user_id = auth.uid()),'');
begin
  if not public.nv_plat('support', true) then raise exception 'not allowed' using errcode = '42501'; end if;
  select * into t from public.nv_support where id = p_id for update;
  if t.id is null then raise exception 'ticket not found'; end if;
  if v_st is not null and v_st not in ('open','pending','resolved','closed') then raise exception 'invalid status'; end if;
  if v_body <> '' then
    if v_kind not in ('staff','note') then raise exception 'invalid message kind'; end if;
    insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (t.id,v_kind,me,v_body);
    if v_kind = 'staff' then
      update public.nv_support set first_reply_at = coalesce(first_reply_at, now()) where id = t.id;
      -- an answer waits for the user unless another status was chosen
      if v_st is null and t.status = 'open' then v_st := 'pending'; end if;
    end if;
  end if;
  if p ? 'assignee' then
    update public.nv_support set assignee = nullif(p->>'assignee','')::uuid,
      assignee_name = (select coalesce(nullif(s.name,''),s.email) from public.nv_staff s where s.user_id = nullif(p->>'assignee','')::uuid) where id = t.id;
  end if;
  if p ? 'priority' and p->>'priority' in ('normal','urgent') then update public.nv_support set priority = p->>'priority' where id = t.id; end if;
  if v_st is not null and v_st <> t.status then
    update public.nv_support set status = v_st, resolved_at = case when v_st in ('resolved','closed') then now() else null end where id = t.id;
    insert into public.nv_support_msgs(ticket,by_kind,by_name,body) values (t.id,'system',me,
      case v_st when 'pending' then 'بانتظار ردك' when 'resolved' then 'تم الحل' when 'closed' then 'أُغلق الطلب' else 'أُعيد فتح الطلب' end);
  end if;
  update public.nv_support set updated_at = now(), staff_seen_at = now() where id = t.id;
  return jsonb_build_object('ok', true);
end $$;
create or replace function public.nv_support_shot(p_id uuid, p_msg uuid default null) returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.nv_plat('support', false) then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_msg is null then return (select shot from public.nv_support where id = p_id); end if;
  return (select shot from public.nv_support_msgs where id = p_msg and ticket = p_id);
end $$;
create or replace function public.nv_support_team() returns jsonb language sql stable security definer set search_path = public as $$
  select case when public.nv_plat('support', false) then coalesce(jsonb_agg(jsonb_build_object('id',s.user_id,'name',coalesce(nullif(s.name,''),s.email)) order by s.email),'[]'::jsonb) else '[]'::jsonb end
  from public.nv_staff s where s.active and (s.platform or s.plat_pages ? 'support') $$;
-- mails (service role, from solvix-mail): a new ticket once to the platform team, each staff answer once to the requester
create or replace function public.nv_support_mail_new(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  update public.nv_support set mail_new_at = now() where id = p_id and mail_new_at is null and created_at > now() - interval '30 minutes'
    returning to_jsonb(nv_support.*) - 'token' - 'shot' into r;
  if r is null then return null; end if;
  return r || jsonb_build_object('to',(select coalesce(jsonb_agg(distinct s.email),'[]'::jsonb) from public.nv_staff s where s.active and (s.platform or s.plat_pages ? 'support')),
    'client_name',(case when to_regclass('public.nv_clients') is not null and (r->>'client_id') is not null then (select c.name from public.nv_clients c where c.id = (r->>'client_id')::uuid) end));
end $$;
create or replace function public.nv_support_mail_replies(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  with u as (update public.nv_support_msgs set mailed_at = now() where ticket = p_id and by_kind = 'staff' and mailed_at is null and at > now() - interval '1 day' returning body, at)
  select jsonb_build_object('ticket',(select to_jsonb(s) - 'shot' from public.nv_support s where s.id = p_id),'msgs',coalesce((select jsonb_agg(jsonb_build_object('body',body,'at',at) order by at) from u),'[]'::jsonb)) into r;
  return r;
end $$;
revoke all on function public.nv_support_new(jsonb), public.nv_support_mine(text[]), public.nv_support_seen(text), public.nv_support_user_reply(text,text,text),
  public.nv_support_list(text), public.nv_support_get(uuid), public.nv_support_act(uuid,jsonb), public.nv_support_shot(uuid,uuid), public.nv_support_team(),
  public.nv_support_mail_new(uuid), public.nv_support_mail_replies(uuid) from public, anon, authenticated;
grant execute on function public.nv_support_new(jsonb), public.nv_support_mine(text[]), public.nv_support_seen(text), public.nv_support_user_reply(text,text,text) to anon, authenticated;
grant execute on function public.nv_support_list(text), public.nv_support_get(uuid), public.nv_support_act(uuid,jsonb), public.nv_support_shot(uuid,uuid), public.nv_support_team() to authenticated;
grant execute on function public.nv_support_mail_new(uuid), public.nv_support_mail_replies(uuid) to service_role;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','070','items',jsonb_build_array(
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
    jsonb_build_object('m','069','name','قراءة الكود الموجود على الأصل والملصقات المطبوعة مسبقاً','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_collections' and column_name='tag_src')),
    jsonb_build_object('m','070','name','المساعدة والدعم الفني','ok',exists(select 1 from information_schema.tables where table_schema='public' and table_name='nv_support'))));
end $$;
notify pgrst, 'reload schema';
commit;
