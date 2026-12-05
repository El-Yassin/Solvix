-- NV66 browser test fixture (tests/nv66_test.js): the system Admin + a field supervisor, one building, 10 air conditioners + 1 chair.
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000066a1','sys@x.com'),('00000000-0000-0000-0000-0000000066a2','fe66@x.com') on conflict do nothing;
insert into nv_staff(user_id,email,role) values ('00000000-0000-0000-0000-0000000066a1','sys@x.com','sysadmin') on conflict do nothing;
insert into nv_employees(id,number,name,email,user_id) values ('fe66','6601','مشرف 66','fe66@x.com','00000000-0000-0000-0000-0000000066a2') on conflict do nothing;
insert into nv_settings(id,data) values (1,'{}') on conflict do nothing;
update nv_subscription set customer='مشروع الاختبار',ends_at=null where id=1;
insert into nv_schools(id,ident,name,status) values ('s66','B66','مبنى 66','active') on conflict do nothing;
insert into nv_categories(id,ar,en) values ('k66','التكييف','HVAC'),('k66b','الأثاث','Furniture') on conflict do nothing;
insert into nv_types(id,cat,ar,en) values ('t66','k66','مكيف سبليت','Split AC'),('t66b','k66b','كرسي','Chair') on conflict do nothing;
insert into nv_rooms(id,ar,en) values ('r66','فصل','Class') on conflict do nothing;
insert into nv_collections(id,employee_id,school_id,floor,room_number,room_name_id,type_id,category_id,quantity,serial,brand,tag,submitted_at)
select 'c66-'||i,'fe66','s66',case when i<=5 then 'الأرضي' else 'الأول' end,case when i<=5 then '1' else '2' end,'r66','t66','k66',1,'SN-'||i,'LG','AC-'||i,now() from generate_series(1,10) i on conflict do nothing;
insert into nv_collections(id,employee_id,school_id,floor,room_number,type_id,category_id,quantity,submitted_at) values ('c66-chair','fe66','s66','الأرضي','1','t66b','k66b',1,now()) on conflict do nothing;
