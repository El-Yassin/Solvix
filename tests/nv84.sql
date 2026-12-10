-- NV84 (migration 064): job titles + matrix, every person on his projects, platform team page by page / client by client.
\set ON_ERROR_STOP 1
insert into auth.users(id,email) values
 ('00000000-0000-0000-0000-0000000084a1','sys84@x.com'),('00000000-0000-0000-0000-0000000084a2','mgr84@x.com'),
 ('00000000-0000-0000-0000-0000000084a3','aud84@x.com'),('00000000-0000-0000-0000-0000000084a4','sup84@x.com'),
 ('00000000-0000-0000-0000-0000000084a5','ld84@x.com'),('00000000-0000-0000-0000-0000000084a6','orep84@x.com'),
 ('00000000-0000-0000-0000-0000000084a7','plt84@x.com') on conflict do nothing;
update nv_subscription set stage='work',ends_at=null,max_staff=null,max_client=null,modules=null where id=1;
delete from nv_staff where email like '%84@x.com';
insert into nv_staff(user_id,email,name,role,platform) values ('00000000-0000-0000-0000-0000000084a1','sys84@x.com','Admin 84','sysadmin',true);
insert into nv_staff(user_id,email,name,role) values ('00000000-0000-0000-0000-0000000084a2','mgr84@x.com','مدير 84','manager'),
 ('00000000-0000-0000-0000-0000000084a3','aud84@x.com','مدقق 84','auditor'),('00000000-0000-0000-0000-0000000084a4','sup84@x.com','مشرف 84','supervisor'),
 ('00000000-0000-0000-0000-0000000084a5','ld84@x.com','قائد 84','leader'),('00000000-0000-0000-0000-0000000084a6','orep84@x.com','ممثل مالك 84','owner_rep'),
 ('00000000-0000-0000-0000-0000000084a7','plt84@x.com','فريق المنصة 84','reader');
delete from nv_title_perms;
update nv_schools set project_id=null where id in ('s84a','s84b');delete from nv_projects where code in ('P84A','P84B');
insert into nv_projects(id,code,name) values ('p84a','P84A','مشروع أ'),('p84b','P84B','مشروع ب');
insert into nv_schools(id,ident,name,project_id) values ('s84a','B84A','مبنى أ','p84a'),('s84b','B84B','مبنى ب','p84b') on conflict (id) do update set project_id=excluded.project_id;
create or replace function pg_temp.ok(c boolean,m text) returns void language plpgsql as $$ begin if c is not true then raise exception 'FAIL %',m; end if; raise notice 'PASS %',m; end $$;
create or replace function pg_temp.fails(q text,pat text) returns boolean language plpgsql as $$ begin execute q; return false; exception when others then if sqlerrm ~ pat then return true; end if; raise notice 'other error: %',sqlerrm; return false; end $$;
create or replace function pg_temp.as_(u text) returns void language sql as $$ select set_config('request.jwt.claim.sub',u,false) $$;
grant execute on function pg_temp.as_(text) to authenticated;
set role authenticated;
-- (1) the default matrix by title
select pg_temp.as_('00000000-0000-0000-0000-0000000084a3');
select pg_temp.ok(public.nv_perm('review') and public.nv_perm('export') and not public.nv_perm('edit') and public.nv_can_read(),'auditor: view / review / export, no edit');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a4');
select pg_temp.ok(public.nv_perm('edit') and public.nv_perm('review') and not public.nv_perm('delete') and not public.nv_perm('users'),'supervisor: edit + review, no delete / users');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a5');
select pg_temp.ok(public.nv_perm('review') and not public.nv_perm('edit'),'team leader: review');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a6');
select pg_temp.ok(not public.nv_can_read() and public.nv_is_client() and public.nv_client_school('s84a'),'owner representative: client portal only');
-- (2) the system Admin changes the matrix of a title
select pg_temp.as_('00000000-0000-0000-0000-0000000084a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_title_perms_set('auditor',array['view','export'])$q$,'only the system Admin'),'only the system Admin changes the matrix');
select pg_temp.ok(jsonb_array_length(public.nv_title_perms_get())=10,'the manager reads the matrix');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a1');
select public.nv_title_perms_set('auditor',array['view','export']);
select pg_temp.ok(pg_temp.fails($q$select public.nv_title_perms_set('owner_rep',array['view','edit'])$q$,'reads only'),'a representative title cannot edit');
select pg_temp.ok(pg_temp.fails($q$select public.nv_title_perms_set('auditor',array['export'])$q$,'view is required'),'view is required');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a3');
select pg_temp.ok(not public.nv_perm('review') and public.nv_perm('export'),'the auditor follows the new matrix');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a1');
select public.nv_title_perms_set('auditor',null);
select pg_temp.as_('00000000-0000-0000-0000-0000000084a3');
select pg_temp.ok(public.nv_perm('review'),'reset gives back the default');
-- (3) projects per person
select pg_temp.as_('00000000-0000-0000-0000-0000000084a2');
select public.nv_staff_projects('00000000-0000-0000-0000-0000000084a4',array['p84a']);
select pg_temp.as_('00000000-0000-0000-0000-0000000084a4');
select pg_temp.ok((select count(*) from nv_schools where id in ('s84a','s84b'))=1 and exists(select 1 from nv_schools where id='s84a'),'the supervisor sees only his project''s building');
select pg_temp.ok((select count(*) from nv_projects where code in ('P84A','P84B'))=1,'and only his project');
update nv_schools set name='x' where id='s84b';
reset role;select pg_temp.ok((select name from nv_schools where id='s84b')='مبنى ب','cannot change a building of another project');set role authenticated;
select pg_temp.ok(pg_temp.fails($q$insert into nv_schools(id,ident,name,project_id) values('s84c','B84C','ج','p84b')$q$,'row-level security|policy'),'cannot add a building to another project');
select pg_temp.ok(pg_temp.fails($q$select public.nv_staff_projects('00000000-0000-0000-0000-0000000084a3',array['p84b'])$q$,'not allowed|outside'),'a scoped person cannot give another project');
select pg_temp.ok((public.nv_me()->'projects')=to_jsonb(array['p84a']),'nv_me lists his projects');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a2');
select pg_temp.ok((select count(*) from nv_schools where id in ('s84a','s84b'))=2,'the manager without projects sees all');
select public.nv_staff_projects('00000000-0000-0000-0000-0000000084a6',array['p84b']);
select pg_temp.as_('00000000-0000-0000-0000-0000000084a6');
select pg_temp.ok(public.nv_client_school('s84b') and not public.nv_client_school('s84a'),'the owner representative reads only his project');
-- (4) staff create with the new titles
select pg_temp.as_('00000000-0000-0000-0000-0000000084a1');
select pg_temp.ok(pg_temp.fails($q$select public.nv_staff_set('00000000-0000-0000-0000-0000000084a3','boss',true)$q$,'invalid role'),'unknown title refused');
select public.nv_staff_set('00000000-0000-0000-0000-0000000084a3','consultant_rep',true);
reset role;select pg_temp.ok((select role from nv_staff where user_id='00000000-0000-0000-0000-0000000084a3')='consultant_rep','consultant representative set');set role authenticated;
-- (5) platform team
select pg_temp.as_('00000000-0000-0000-0000-0000000084a7');
select pg_temp.ok(not public.nv_plat('billing',false),'no platform pages by default');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a2');
select pg_temp.ok(pg_temp.fails($q$select public.nv_plat_team_set('00000000-0000-0000-0000-0000000084a7','{"billing":"view"}',null)$q$,'only the platform owner'),'only the platform owner gives platform pages');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a1');
select public.nv_plat_team_set('00000000-0000-0000-0000-0000000084a7','{"billing":"view","leads":"edit","contracts":"none"}',null);
select pg_temp.ok(pg_temp.fails($q$select public.nv_plat_team_set('00000000-0000-0000-0000-0000000084a7','{"billing":"all"}',null)$q$,'check|plat_pages'),'invalid level refused');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a7');
select pg_temp.ok(public.nv_plat('billing',false) and not public.nv_plat('billing',true) and public.nv_plat('leads',true) and not public.nv_plat('contracts',false),'pages: billing view, leads edit, no contracts');
select pg_temp.ok((public.nv_me()->'plat'->'pages'->>'billing')='view' and not (public.nv_me()->>'platform')::boolean,'nv_me returns the platform access');
select pg_temp.as_('00000000-0000-0000-0000-0000000084a1');
select pg_temp.ok(jsonb_array_length(public.nv_plat_team_list())>=2,'the platform owner lists the team');
select public.nv_plat_team_set('00000000-0000-0000-0000-0000000084a7',null,null);
select pg_temp.as_('00000000-0000-0000-0000-0000000084a7');
select pg_temp.ok(not public.nv_plat('leads',false),'access removed');
reset role;
delete from nv_title_perms;
