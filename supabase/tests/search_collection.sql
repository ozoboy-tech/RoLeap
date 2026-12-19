-- Base locale jetable avec Auth simulé uniquement. Aucune source réelle.
begin;
do $$ begin
 if inet_server_addr() is distinct from inet '127.0.0.1' or current_database() !~ '^test_' then
   raise exception 'Base locale de test requise';
 end if;
end $$;
set local plpgsql.check_asserts=on;
insert into auth.users(id,email_confirmed_at,is_anonymous) values
 ('00000000-0000-4000-8000-000000000001',now(),false),
 ('00000000-0000-4000-8000-000000000002',now(),false);
insert into auth.sessions(id,user_id) select id,id from auth.users;
insert into roleap_private.accounts(id) select id from auth.users;
set local role anon;
do $$ begin
 assert not has_function_privilege('public.read_my_searches(uuid)','execute');
 assert not has_function_privilege('public.change_my_search(uuid,jsonb)','execute');
 assert not has_function_privilege('public.claim_collection()','execute');
end $$;

set local role authenticated;
do $$
declare
 u uuid:='00000000-0000-4000-8000-000000000001';
 b uuid:='00000000-0000-4000-8000-000000000002';
 p jsonb:='{"version":0,"name":"Stage","frequency":"weekly","active":true,
   "filters":{"v":1,"profile":false,"mixed":false,"paid":true,"category":"internship",
   "order":"recent","place":"Ségou","query":"analyse","occupation":"","amount":50000,"currency":"XOF","period":"month"}}';
 rows_before jsonb; r jsonb; old_id text; target uuid:=gen_random_uuid();
begin
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'session_id',u)::text,true);
 assert not has_function_privilege('public.claim_collection()','execute');
 assert not has_function_privilege('public.finish_collection(uuid,jsonb)','execute');
 assert not has_table_privilege('roleap_private.sources','SELECT,UPDATE,INSERT,DELETE');
 assert not has_table_privilege('roleap_private.saved_searches','UPDATE,INSERT,DELETE');
 assert row_security_active('roleap_private.saved_searches');
 assert public.read_my_searches(u)#>>'{health,enabled}'='0';
 for i in 1..5 loop
   r:=public.change_my_search(u,p||jsonb_build_object('id',gen_random_uuid()));
 end loop;
 rows_before:=r->'searches';
 assert jsonb_array_length(rows_before)=5;
 old_id:=rows_before#>>'{1,id}';
 p:=p||jsonb_build_object('id',target);
 begin
   perform public.change_my_search(u,p);
   raise exception 'Dépassement du plafond';
 exception when sqlstate 'PT409' then null; end;
 p:=p||jsonb_build_object('pause_id',old_id,'pause_version',1);
 begin
   perform public.change_my_search(u,p);
   raise exception 'Remplacement sans accord';
 exception when sqlstate 'PT409' then null; end;
 assert public.read_my_searches(u)->'searches'=rows_before;
 p:=p||'{"confirmed":true}';
 begin
   perform public.change_my_search(u,p||'{"frequency":"invalide"}');
   raise exception 'Fréquence invalide';
 exception when check_violation then null; end;
 assert public.read_my_searches(u)->'searches'=rows_before;
 r:=public.change_my_search(u,p)->'searches';
 assert jsonb_array_length(r)=6 and r#>>'{1,id}'=target::text and r#>>'{5,id}'=old_id and r#>>'{5,slot}' is null;
 for i in 0..4 loop
   if i<>1 then assert r->i=rows_before->i; end if;
 end loop;
 p:=(p-'pause_id'-'pause_version'-'confirmed')||'{"version":1,"frequency":"off"}';
 r:=public.change_my_search(u,p)->'searches';
 assert r#>>'{1,slot}'='2' and r#>>'{1,frequency}'='off';
 begin
   perform public.change_my_search(u,p);
   raise exception 'Version obsolète';
 exception when sqlstate 'PT409' then null; end;
 r:=public.change_my_search(u,p||'{"version":2,"active":false}')->'searches';
 assert (select count(*) from roleap_private.saved_searches where slot is not null)=4;
 p:=p||jsonb_build_object('version',2,'id',old_id);
 r:=public.change_my_search(u,p)->'searches';
 assert r#>>'{1,id}'=old_id;
 begin
   perform public.change_my_search(u,p||'{"version":3,"filters":{"v":2}}');
   raise exception 'Filtre non reconnu';
 exception when invalid_parameter_value then null; end;
 begin
   perform public.change_my_search(u,jsonb_build_object('id',target,'version',3,'delete',true));
   raise exception 'Suppression sans confirmation';
 exception when invalid_parameter_value then null; end;
 perform public.change_my_search(u,jsonb_build_object('id',target,'version',3,'delete',true,'confirmed',true));
 assert jsonb_array_length(public.read_my_searches(u)->'searches')=5;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'session_id',b)::text,true);
 assert public.read_my_searches(b)->'searches'='[]'::jsonb;
 begin
   perform public.change_my_search(u,p);
   raise exception 'Compte étranger';
 exception when insufficient_privilege then null; end;
end $$;
reset role;

insert into roleap_private.sources(label,kind,public_origin,endpoint,official,
  authorization_ref,scope,allowed_from,allowed_fields)
select i,'feed','https://'||i||'.invalid','https://'||i||'.invalid/jobs',i='direct',
 'simulation','tests',now()-interval '1 day',
 array['external_key','url','title','organization','category','deadline','pay','amount_min','currency','period','experience']
 from unnest(array['relay','direct']) i;
insert into roleap_private.source_matches select id,'01','verified' from roleap_private.sources;
do $$ begin
 begin
  update roleap_private.sources set allowed_fields=array_append(allowed_fields,null);
  raise exception 'Champ indéfini admis';
 exception when check_violation then null; end;
end $$;
set local role service_role;
do $$ begin assert public.claim_collection() is null; end $$;
reset role;
update roleap_private.sources set enabled=true where label='relay';
set local role service_role;
do $$
declare
 ticket uuid:=(public.claim_collection()->>'ticket')::uuid;
 item jsonb:='{"external_key":"01","title":"Copie","url":"https://relay.invalid/1",
   "organization":"Formation","category":"training","deadline":"2098-06-12"}';
begin
 assert ticket is not null and public.claim_collection() is null;
 assert public.finish_collection(ticket,jsonb_build_object('items',jsonb_build_array(item,
    item||'{"external_key":"02","url":"https://relay.invalid/2"}'),'cursor','suite'))='success';
 assert public.finish_collection(ticket,'{"error":"invalid"}')='success';
 assert public.claim_collection() is null;
end $$;
reset role;
update roleap_private.sources set enabled=true where label='direct';
set local role service_role;
do $$
declare j jsonb:=public.claim_collection();
begin
 assert public.finish_collection((j->>'ticket')::uuid,'{"items":[{"external_key":"01","title":"Officielle",
  "organization":"Formation","category":"training","url":"https://direct.invalid/1","deadline":"2098-06-14",
  "pay":"paid","currency":"XOF","period":"month","amount_min":50000,"experience":2}]}')='success';
end $$;
reset role;
do $$ begin
 assert (select count(*) from roleap_private.opportunities)=2;
 assert (select count(*) from roleap_private.publications)=3;
 assert (select deadline='2098-06-14' and title='Officielle' and experience_min=2 and amount_min=50000
    from roleap_private.opportunities where canonical_key='verified');
end $$;
update roleap_private.sources set next_run_at=now() where label='relay';
do $$
declare j jsonb:=public.claim_collection();
begin
 assert j->>'cursor'='suite';
 assert public.finish_collection((j->>'ticket')::uuid,'{"items":[{"external_key":"01","title":"Nouvelle copie",
  "organization":"Formation","category":"training","url":"https://relay.invalid/1","deadline":"2098-06-16"}]}')='success';
 assert (select count(*) from roleap_private.publications)=3;
 assert (select deadline='2098-06-14' and title='Officielle' from roleap_private.opportunities where canonical_key='verified');
 update roleap_private.sources set next_run_at=now() where label='relay';
 j:=public.claim_collection();
 assert public.finish_collection((j->>'ticket')::uuid,'{"items":[
   {"external_key":"03","title":"Annulée","organization":"X","category":"training","url":"https://relay.invalid/3"},
   {"external_key":"04","title":"Invalide","organization":"X","category":"training","url":"https://other.invalid/4"}]}')='failed';
 assert (select count(*) from roleap_private.opportunities)=2;
 assert (select fail_count=1 and next_run_at>=now()+interval '12 hours' from roleap_private.sources where label='relay');
end $$;
set local role authenticated;
do $$
declare b uuid:='00000000-0000-4000-8000-000000000002'; r jsonb;
begin
 r:=public.read_my_searches(b);
 assert r#>>'{health,healthy}'='1' and r#>>'{health,enabled}'='2';
 r:=public.read_my_offers(b);
 assert jsonb_array_length(r->'offers')=2 and position('authorization_ref' in r::text)=0;
 assert exists(select from jsonb_array_elements(r->'offers') f where f->>'amount_min'='50000'
   and f->>'pay_period'='month' and f->>'experience_min'='2' and jsonb_array_length(f->'sources')=2);
 perform public.change_my_application(b,gen_random_uuid(),jsonb_build_object('action','create','opportunity_id',r#>>'{offers,0,id}'));
end $$;
reset role;
do $$
declare j jsonb;
begin
 update roleap_private.sources set next_run_at=now() where label='direct';
 j:=public.claim_collection();
 update roleap_private.sources set enabled=false;
 assert public.finish_collection((j->>'ticket')::uuid,'{"items":[]}')='cancelled';
 assert public.claim_collection() is null;
 assert (select count(*) from roleap_private.applications)=1;
 update roleap_private.sources set enabled=true,next_run_at=now() where label='relay';
 j:=public.claim_collection();
 update roleap_private.sources set scope='réduit' where label='relay';
 assert public.finish_collection((j->>'ticket')::uuid,'{"items":[]}')='cancelled';
 update roleap_private.sources set allowed_until=now(),next_run_at=now() where label='relay';
 assert public.claim_collection() is null;
end $$;
delete from auth.sessions;
set local role authenticated;
do $$ begin
 begin
  perform public.read_my_searches('00000000-0000-4000-8000-000000000002');
  raise exception 'Session révoquée';
 exception when insufficient_privilege then null; end;
end $$;
rollback;
