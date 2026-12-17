-- Exclusivement sur une base PostgreSQL locale jetable, jamais dans SQL Editor.
begin;
do $$ begin
 if inet_server_addr() is distinct from inet '127.0.0.1' or current_database() !~ '^test_' then
   raise exception 'Base locale de test requise';
 end if;
end $$;
insert into auth.users(id,email_confirmed_at,is_anonymous) values
 ('00000000-0000-4000-8000-000000000001',now(),false),
 ('00000000-0000-4000-8000-000000000002',now(),false);
insert into auth.sessions(id,user_id) select id,id from auth.users;
insert into roleap_private.accounts(id) select id from auth.users;
insert into roleap_private.opportunities(id,title,organization_label,category_code)
 values ('20000000-0000-4000-8000-000000000001','Stage','Organisme','internship');
insert into roleap_private.requirements(opportunity_id,kind,label,necessity)
 select id,'document','CV','required' from roleap_private.opportunities;
insert into roleap_private.publications(opportunity_id,source_name,public_url)
 select id,'Source','https://example.invalid/' from roleap_private.opportunities;
set local role anon;
do $$ begin
 if has_function_privilege('public.change_my_application(uuid,uuid,jsonb)','execute')
   or has_function_privilege('public.read_my_applications(uuid,timestamptz,uuid)','execute')
 then raise exception 'Anonyme'; end if;
end $$;
set local role authenticated;
do $$
declare
 u uuid:='00000000-0000-4000-8000-000000000001';
 b uuid:='00000000-0000-4000-8000-000000000002';
 o uuid:='20000000-0000-4000-8000-000000000001';
 z uuid; op uuid; x jsonb; p jsonb; y jsonb; k int; t regclass; event_id text;
begin
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'session_id',u)::text,true);
 foreach t in array array['roleap_private.applications','roleap_private.application_steps',
     'roleap_private.application_items','roleap_private.application_events']::regclass[]
 loop
   if not row_security_active(t) or has_table_privilege(t,'INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER')
     or not has_table_privilege(t,'SELECT') then raise exception 'Droits incorrects %',t; end if;
 end loop;
 if has_table_privilege('roleap_private.operation_receipts','SELECT,INSERT,UPDATE,DELETE') or
   has_function_privilege('roleap_private.begin_application(uuid,jsonb)','execute')
 then raise exception 'Accès interne'; end if;
 perform public.set_my_favorite(u,o,false,true);
 assert public.read_my_applications(u)->'applications'='[]'::jsonb;
 p:=jsonb_build_object('action','create','opportunity_id',o);
 x:=public.change_my_application(u,gen_random_uuid(),p)->'application';
 assert x->>'status_code'='preparing' and x#>>'{items,0,label}'='CV';
 assert public.change_my_application(u,gen_random_uuid(),p)->'application'=x;
 assert jsonb_array_length(public.read_my_applications(u)->'applications')=1;
 for k in 1..4 loop
   p:=jsonb_build_object('action','step','id',x->>'id','version',x->'version','label','Dépôt '||k,
     'channel',(array['form','email','physical','other'])[k],'required',k<4);
   x:=public.change_my_application(u,gen_random_uuid(),p)->'application';
 end loop;
 assert not (x->>'sent_confirmed')::boolean;
 for k in 0..2 loop
   op:=gen_random_uuid();
   p:=jsonb_build_object('action','confirm','id',x->>'id','version',x->'version',
     'child',x->'steps'->k->>'id','date',(array['2024-02','2024-09-19','2024-04-01'])[k+1]);
   begin
     perform public.change_my_application(u,op,p);
     raise exception 'Confirmation implicite';
   exception when invalid_parameter_value then null; end;
   p:=p||'{"declared":true}'::jsonb;
   x:=public.change_my_application(u,op,p)->'application';
   assert (x->>'sent_confirmed')::boolean=(k=2);
   assert x->>'status_code'=case when k=2 then 'sent' else 'partial' end;
   assert public.change_my_application(u,op,p)->'application'=x;
   begin
     perform public.change_my_application(u,gen_random_uuid(),p);
     raise exception 'Version périmée';
   exception when sqlstate 'PT409' then null; end;
   begin
     perform public.change_my_application(u,op,p||'{"note":"Différent"}'::jsonb);
     raise exception 'Clé réutilisée';
   exception when sqlstate 'PT409' then null; end;
 end loop;
 assert x->>'sent_date'='2024-09-19';
 assert jsonb_array_length(x->'events')=8;
 assert public.change_my_application(u,gen_random_uuid(),p||jsonb_build_object('version',x->'version'))->'application'=x;
 x:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','undo',
     'id',x->>'id','version',x->'version','child',x#>>'{steps,2,id}'))->'application';
 assert x->>'status_code'='partial' and x->>'sent_date' is null;
 x:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','confirm','declared',true,
     'id',x->>'id','version',x->'version','child',x#>>'{steps,2,id}'))->'application';
 assert x->>'status_code'='sent' and x->>'sent_date' is null;
 for k in 1..5 loop
   p:=jsonb_build_object('action','status','id',x->>'id','version',x->'version',
     'status',(array['silent','interview','interview','interview','withdrawn'])[k],'declared',true);
   if k=3 then p:=p||jsonb_build_object('correction_of',x#>>'{events,0,id}','appointment_at','2026-11-01T09:00:00Z'); end if;
   x:=public.change_my_application(u,gen_random_uuid(),p)->'application';
 end loop;
 assert x->>'status_code'='withdrawn' and (x->>'sent_confirmed')::boolean;
 assert x#>>'{events,4,new_status}'='silent';
 assert (select count(distinct event_ref) from roleap_private.application_events where new_status='interview')=2;
 x:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','archive',
    'id',x->>'id','version',x->'version','archived',true))->'application';
 assert x->>'status_code'='withdrawn' and x->>'archived_at' is not null;
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','create',
    'opportunity_id',o,'previous_attempt_id',x->>'id','initial','sent','declared',true,'date','2025'))->'application';
 assert y->>'previous_attempt_id'=x->>'id' and y->>'sent_date'='2025';
 begin
   perform public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','undo',
     'id',y->>'id','version',1,'child',x#>>'{steps,0,id}'));
   raise exception 'Démarche étrangère';
 exception when sqlstate 'PT409' then null; end;
 z:=(public.save_my_offer(u,jsonb_build_object('title','Privée','request_id',gen_random_uuid(),'version',0))#>>'{offer,id}')::uuid;
 perform public.set_my_favorite(u,z,true,true);
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','create','personal_offer_id',z))->'application';
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','item','id',y->>'id',
   'version',1,'label','Diplôme','kind','document','stage','later','necessity','required','ready',false))->'application';
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','item','id',y->>'id',
   'version',2,'child',y#>>'{items,0,id}','label','Diplôme','kind','document','stage','later','necessity','required','ready',true))->'application';
 assert y#>>'{items,0,ready}'='true' and not (y->>'sent_confirmed')::boolean;
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','followup','id',y->>'id',
   'version',3,'delay',15,'action_date','2026-12-20','next_action','Vérifier'))->'application';
 assert y->>'followup_delay_days'='15';
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','edit','id',y->>'id',
   'version',4,'title','Stage complet','category_code','training'))->'application';
 assert y->>'title'='Stage complet' and y->>'category_code'='training';
 begin
   perform public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','status',
     'id',y->>'id','version',5,'status','sent'));
   raise exception 'Dépôt inventé';
 exception when invalid_parameter_value then null; end;
 begin
   perform public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','step',
     'id',y->>'id','version',5,'deadline','infinity','label','F','required',true,'channel','physical'));
   raise exception 'Date invalide';
 exception when invalid_parameter_value then null; end;
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','step','id',y->>'id',
   'version',5,'channel','form','label','Autre','required',false))->'application';
 y:=public.change_my_application(u,gen_random_uuid(),jsonb_build_object('action','confirm','id',y->>'id',
   'version',6,'child',y#>>'{steps,0,id}','declared',true))->'application';
 assert y->>'status_code'='preparing' and y->>'sent_confirmed'='false';
 p:='{"action":"create","initial":"partial","declared":true,"title":"Historique","date":"2025-04"}';
 y:=public.change_my_application(u,gen_random_uuid(),p)->'application';
 assert y->>'status_code'='partial' and y->>'sent_confirmed'='false';
 assert jsonb_array_length(y->'steps')=2;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'session_id',b)::text,true);
 assert public.read_my_applications(b)->'applications'='[]'::jsonb;
 assert not exists(select from roleap_private.application_steps);
 assert not exists(select from roleap_private.application_items);
 assert not exists(select from roleap_private.application_events);
 begin
   perform public.change_my_application(b,gen_random_uuid(),jsonb_build_object('action','create','personal_offer_id',z));
   raise exception 'Accès à une annonce privée tierce';
 exception when sqlstate 'PT409' then null; end;
 begin
   perform public.change_my_application(b,gen_random_uuid(),jsonb_build_object('action','archive','id',y->>'id','version',1,'archived',true));
   raise exception 'Écriture croisée';
 exception when sqlstate 'PT409' then null; end;
 begin
   perform public.read_my_applications(u);
   raise exception 'Compte inattendu';
 exception when insufficient_privilege then null; end;
end $$;
reset role;
update roleap_private.opportunities set state='closed';
update roleap_private.personal_offers set deadline=current_date-1;
set local role authenticated;
do $$
declare u uuid:='00000000-0000-4000-8000-000000000001'; f record;
begin
 assert not exists(select from roleap_private.opportunities);
 assert not exists(select from roleap_private.publications);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'session_id',u)::text,true);
 for f in select * from roleap_private.favorites loop
   assert public.set_my_favorite(u,coalesce(f.opportunity_id,f.personal_offer_id),
     f.personal_offer_id is not null,false)->>'removed'='false';
 end loop;
 assert not exists(select from roleap_private.favorites);
end $$;
reset role;
select roleap_private.purge_expired_offers();
set local role authenticated;
do $$ begin
 assert (select count(*) from roleap_private.applications)=4;
 assert (select count(*) from roleap_private.personal_offers)=1;
 assert (select count(*) from roleap_private.publications)=1;
 assert (select count(*) from roleap_private.requirements)=1;
end $$;
reset role;
delete from auth.sessions;
set local role authenticated;
do $$ begin
 assert not exists(select from roleap_private.applications);
 begin
   perform public.read_my_applications('00000000-0000-4000-8000-000000000001');
   raise exception 'Session révoquée';
 exception when insufficient_privilege then null; end;
end $$;
rollback;
