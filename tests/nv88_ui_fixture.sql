-- NV88 browser test fixture (tests/nv88_test.js), on top of tests/nv66_ui_fixture.sql: a validation project that reads building s66.
insert into nv_projects(id,code,name,kind) values ('p88u','AUD88','تدقيق سجل العميل','validation') on conflict do nothing;
insert into nv_project_buildings(project_id,school_id,added_by) values ('p88u','s66','fixture') on conflict do nothing;
