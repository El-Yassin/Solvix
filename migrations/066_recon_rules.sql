-- NV87 — reconciliation rules (phase 2 of the approved project design). Run in EVERY client database after 055 and 065. Idempotent.
--  (1) a room that could not be entered (locked, no key, no access) is recorded as «locked»: its assets stay «لم تُفحص» (not inspected),
--      never «مدرج ولم يُعثر عليه», even after the session is closed. «اكتمل حصر الغرفة» still turns the unseen assets of an entered room into not found.
--  (2) when the QR points to one unit but the serial read on the nameplate belongs to another unit (or differs from the unit's registered serial),
--      the result is one review item «تحتاج مراجعة»: no observation, no move, no link until a reviewer chooses the real unit.
begin;
alter table public.nv_recon_rooms add column if not exists state text not null default 'done';
alter table public.nv_recon_rooms drop constraint if exists nv_recon_rooms_state_check;
alter table public.nv_recon_rooms add constraint nv_recon_rooms_state_check check(state in ('done','locked'));
alter table public.nv_recon_rooms add column if not exists reason text not null default '';
alter table public.nv_recon_rooms add column if not exists photo text;
alter table public.nv_recon_entries drop constraint if exists nv_recon_entries_kind_check;
alter table public.nv_recon_entries add constraint nv_recon_entries_kind_check check(kind in('manual','unknown_code','dup_code','qr_serial'));
alter table public.nv_recon_entries add column if not exists serial_owner text;

-- a room is «done» (entered and finished) or «locked» (could not be entered: reason required); null reopens it
create or replace function public.nv_recon_room_state(p_cycle uuid,p_floor text,p_room text,p_state text,p_reason text default '',p_photo text default null) returns jsonb
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;r public.nv_recon_rooms;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_state is not null and p_state not in('done','locked') then raise exception 'invalid room state';end if;
 if p_state='locked' and length(btrim(coalesce(p_reason,''))) not between 3 and 300 then raise exception 'LOCK_REASON_REQUIRED: اكتب سبب تعذّر دخول الغرفة';end if;
 if p_state is null then
  delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);
 else
  delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room) and (floor,room_number)<>(btrim(p_floor),btrim(p_room));
  insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor,state,reason,photo) values(c.id,btrim(p_floor),btrim(p_room),auth.uid(),p_state,case when p_state='locked' then btrim(p_reason) else '' end,case when p_state='locked' then nullif(left(coalesce(p_photo,''),120),'') end)
  on conflict (cycle_id,floor,room_number) do update set state=excluded.state,reason=excluded.reason,photo=excluded.photo,done_at=now(),actor=auth.uid() returning * into r;
 end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,reason,actor) values(c.id,case p_state when 'done' then 'recon_room_done' when 'locked' then 'recon_room_locked' else 'recon_room_reopened' end,
  jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room),'state',p_state,'photo',r.photo),btrim(coalesce(p_reason,'')),auth.uid());
 return to_jsonb(r);
end $$;

create or replace function public.nv_recon_room(p_cycle uuid,p_floor text,p_room text,p_done boolean) returns void
language plpgsql security definer set search_path=public as $$
declare c public.nv_inventory_cycles;
begin
 c:=public.nv_recon_cycle(p_cycle,true);
 if length(btrim(coalesce(p_floor,''))) not between 1 and 100 or length(btrim(coalesce(p_room,''))) not between 1 and 100 then raise exception 'room required';end if;
 if p_done then insert into public.nv_recon_rooms(cycle_id,floor,room_number,actor,state) values(c.id,btrim(p_floor),btrim(p_room),auth.uid(),'done') on conflict (cycle_id,floor,room_number) do update set state='done',reason='',photo=null,done_at=now(),actor=auth.uid();
 else delete from public.nv_recon_rooms where cycle_id=c.id and public.nv_identity_norm(floor)=public.nv_identity_norm(p_floor) and public.nv_identity_norm(room_number)=public.nv_identity_norm(p_room);end if;
 insert into public.nv_inventory_events(cycle_id,action,after_data,actor) values(c.id,case when p_done then 'recon_room_done' else 'recon_room_reopened' end,jsonb_build_object('floor',btrim(p_floor),'room_number',btrim(p_room)),auth.uid());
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
   else st:='review';why:='تعارض: الرمز «'||en.code||'» يشير إلى أصل، والرقم التسلسلي «'||en.serial||'» '||case when ow.id is not null then 'يخص أصلاً آخر في السجل' else 'لا يطابق الرقم المسجل لهذا الأصل' end||' — لا نقل ولا ربط تلقائي';end if;
   select coalesce(jsonb_agg(public.nv_inventory_asset44(z) order by z.no),'[]') into cand from public.nv_collections z where z.id in (en.asset_id,en.serial_owner);
   items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',(select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=coalesce(en.linked_asset,en.asset_id)),'seen',seen,'candidates',cand,'kind',en.kind);
   continue;
  elsif en.kind='unknown_code' then st:='review';why:='الرقم «'||en.code||'» غير موجود في السجل المعتمد';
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
  items:=items||jsonb_build_object('key','e:'||en.id,'status',st,'why',why,'ref',case when en.asset_id is not null then (select public.nv_inventory_asset44(z) from public.nv_collections z where z.id=en.asset_id) end,'seen',seen,'candidates',cand,'kind',en.kind);
 end loop;
 return items;
end $$;

create or replace function public.nv_recon_result(p_cycle uuid) returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare c public.nv_inventory_cycles;items jsonb;sett jsonb;out jsonb:='[]';it jsonb;sv jsonb;cnt jsonb;
begin
 c:=public.nv_recon_cycle(p_cycle,false);
 items:=public.nv_recon_items(c.id);
 select coalesce(jsonb_object_agg(k,v),'{}') into sett from (select distinct on (item_key) item_key k,to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) v
  from public.nv_recon_settlements s where s.cycle_id=c.id order by item_key,at desc,id desc) q;
 for it in select * from jsonb_array_elements(items) loop
  sv:=sett->(it->>'key');
  it:=it||jsonb_build_object('settlement',sv,'exception',it->>'status' in('moved','unregistered','not_found','review'),
    'open',it->>'status' in('moved','unregistered','not_found','review') and not (sv is not null and sv->>'decision'='approved' and sv->>'action'<>'keep_open'));
  out:=out||it;
 end loop;
 select jsonb_build_object('matched',count(*) filter(where x->>'status'='matched'),'moved',count(*) filter(where x->>'status'='moved'),'unregistered',count(*) filter(where x->>'status'='unregistered'),
  'not_found',count(*) filter(where x->>'status'='not_found'),'review',count(*) filter(where x->>'status'='review'),'not_checked',count(*) filter(where x->>'status'='not_checked'),'locked',count(*) filter(where (x->>'room_locked')::boolean),
  'exceptions',count(*) filter(where (x->>'exception')::boolean),'open',count(*) filter(where (x->>'open')::boolean),'reference',jsonb_array_length(c.expected)) into cnt from jsonb_array_elements(out) x;
 return jsonb_build_object('cycle',to_jsonb(c)-'previous','items',out,'counts',cnt,
  'project',(select coalesce(nullif(s.customer,''),(select data->>'app_name' from public.nv_settings where id=1),'') from public.nv_subscription s where s.id=1),
  'rooms',coalesce((select jsonb_agg(jsonb_build_object('floor',f,'room_number',r,'assets',n,'done',coalesce(st,'')='done','state',coalesce(st,''),'reason',coalesce(rs,''),'photo',ph,'by',ab,'at',da) order by f,r) from (
     select g.f,g.r,g.n,z.state st,z.reason rs,z.photo ph,coalesce(z.actor_label,public.nv_inventory_actor44(z.actor)) ab,z.done_at da
     from (select x->>'floor' f,x->>'room_number' r,count(*) n from jsonb_array_elements(c.expected) x group by 1,2) g
     left join public.nv_recon_rooms z on z.cycle_id=c.id and public.nv_identity_norm(z.floor)=public.nv_identity_norm(g.f) and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(g.r)
     union all select z.floor,z.room_number,0,z.state,z.reason,z.photo,coalesce(z.actor_label,public.nv_inventory_actor44(z.actor)),z.done_at from public.nv_recon_rooms z where z.cycle_id=c.id and not exists(select 1 from jsonb_array_elements(c.expected) x where public.nv_identity_norm(z.floor)=public.nv_identity_norm(x->>'floor') and public.nv_identity_norm(z.room_number)=public.nv_identity_norm(x->>'room_number'))) q),'[]'),
  'history',coalesce((select jsonb_agg(to_jsonb(s)||jsonb_build_object('actor_label',coalesce(s.actor_label,public.nv_inventory_actor44(s.actor))) order by s.at desc) from public.nv_recon_settlements s where s.cycle_id=c.id),'[]'),
  'can_settle',public.nv_perm('review') and public.nv_sub_ok());
end $$;

do $$declare n text;begin
 for n in select p.oid::regprocedure::text from pg_proc p join pg_namespace s on s.oid=p.pronamespace where s.nspname='public' and p.proname in('nv_recon_items','nv_recon_scan','nv_recon_room','nv_recon_room_state','nv_recon_result') loop
  execute 'revoke all on function '||n||' from public,anon,authenticated';
  if n ~ '^nv_recon_(scan|room|room_state|result)\(' then execute 'grant execute on function '||n||' to authenticated';end if;
 end loop;
end $$;

create or replace function public.nv_schema_level() returns jsonb
language plpgsql stable security definer set search_path=public as $$
declare q text:=''; docs text:='';
begin
  if not (public.nv_is_sys() or public.nv_perm('settings')) then raise exception 'not allowed' using errcode='42501'; end if;
  select coalesce(string_agg(p.prosrc,' '),'') into q from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_quality_page';
  select coalesce(string_agg(p.prosrc,' '),'') into docs from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='nv_document_access45';
  return jsonb_build_object('latest','066','items',jsonb_build_array(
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
    jsonb_build_object('m','066','name','الغرفة المقفلة وتعارض الرمز مع الرقم التسلسلي','ok',exists(select 1 from information_schema.columns where table_schema='public' and table_name='nv_recon_rooms' and column_name='state'))));
end $$;
notify pgrst, 'reload schema';
commit;
