-- Tests réservés à PostgreSQL local jetable. Ne jamais exécuter dans SQL Editor.
begin;
do $$ begin
  if inet_server_addr() is distinct from inet '127.0.0.1' or current_database() not like 'test_%' then
    raise exception 'Base locale de test requise';
  end if;
end $$;
insert into auth.users(id,email_confirmed_at,is_anonymous) values
 ('00000000-0000-4000-8000-000000000001',now(),false),
 ('00000000-0000-4000-8000-000000000002',now(),false);
insert into auth.sessions(id,user_id) values
 ('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000002');
insert into roleap_private.accounts(id) select id from auth.users;
insert into roleap_private.opportunities(id,title,organization_label,category_code,deadline) values
 ('20000000-0000-4000-8000-000000000001','Poste A','Organisme','employment',null),
 ('20000000-0000-4000-8000-000000000002','Poste B','Organisme','employment',null),
 ('20000000-0000-4000-8000-000000000003','Poste C','Organisme','employment',current_date-2);
insert into roleap_private.publications(opportunity_id,source_name,public_url,is_official,deadline) values
 ('20000000-0000-4000-8000-000000000001','Relais','https://example.org/a',false,current_date+4),
 ('20000000-0000-4000-8000-000000000001','Organisme','https://example.org/b',true,current_date+1);
insert into roleap_private.requirements(opportunity_id,kind,label,necessity) values
 ('20000000-0000-4000-8000-000000000001','document','CV','required');

set local role anon;
do $$ begin
  if has_function_privilege('public.read_my_offers(uuid,timestamptz,uuid)','execute')
    or has_function_privilege('public.save_my_offer(uuid,jsonb)','execute')
    or has_function_privilege('public.set_my_favorite(uuid,uuid,boolean,boolean,boolean)','execute')
  then raise exception 'Accès anonyme'; end if;
  begin
    perform public.read_my_offers(null);
    raise exception 'Lecture anonyme';
  exception when insufficient_privilege then null; end;
end $$;

set local role authenticated;
do $$
declare
  a uuid := '00000000-0000-4000-8000-000000000001';
  b uuid := '00000000-0000-4000-8000-000000000002';
  o uuid := '20000000-0000-4000-8000-000000000001';
  draft jsonb := '{"request_id":"30000000-0000-4000-8000-000000000001","version":0,
    "title":"Stage","category_code":"internship","source_note":"Message","organization_label":null,
    "location":null,"description":null,"deadline":null,"url_text":null}';
  p uuid;
  data jsonb;
  t regclass;
begin
  foreach t in array array['roleap_private.personal_offers','roleap_private.favorites',
      'roleap_private.opportunities','roleap_private.publications','roleap_private.requirements']::regclass[]
  loop
    if not row_security_active(t) or has_table_privilege(t,'INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER')
      or not has_table_privilege(t,'SELECT') then raise exception 'Droits incorrects %',t; end if;
  end loop;
  if has_function_privilege('roleap_private.purge_expired_offers()','execute') then raise exception 'Purge accessible'; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'session_id','10000000-0000-4000-8000-000000000001')::text,true);
  data:=public.read_my_offers(a)->'offers';
  if jsonb_array_length(data)<>2 or jsonb_array_length(data->1->'sources')<>2
    or data->1->'sources'->0->>'source_name'<>'Organisme'
    or (data->1->>'deadline')::date is distinct from current_date+1
    or jsonb_array_length(data->1->'requirements')<>1 then raise exception 'Regroupement ou échéance'; end if;
  if jsonb_array_length(public.read_my_offers(a,(data->0->>'created_at')::timestamptz,(data->0->>'id')::uuid)->'offers')<>1
    then raise exception 'Curseur'; end if;
  begin
    insert into roleap_private.personal_offers(owner_id,title) values(a,'Interdit');
    raise exception 'Insertion directe';
  exception when insufficient_privilege then null; end;
  begin
    perform public.save_my_offer(a,draft||jsonb_build_object('owner_id',b));
    raise exception 'Propriétaire imposé';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.save_my_offer(a,draft||jsonb_build_object('deadline',current_date-1));
    raise exception 'Annonce déjà invisible';
  exception when invalid_parameter_value then null; end;
  p:=(public.save_my_offer(a,draft)->'offer'->>'id')::uuid;
  if (public.save_my_offer(a,draft)->'offer'->>'id')::uuid is distinct from p
    or (select count(*) from roleap_private.personal_offers)<>1 then raise exception 'Rejeu'; end if;
  draft:=draft||jsonb_build_object('id',p,'version',1,'title','Stage modifié');
  if public.save_my_offer(a,draft)->'offer'->>'title' is distinct from 'Stage modifié' then raise exception 'Édition'; end if;
  begin
    perform public.save_my_offer(a,draft);
    raise exception 'Conflit ignoré';
  exception when sqlstate 'PT409' then null; end;
  perform public.set_my_favorite(a,p,true,true);
  perform public.set_my_favorite(a,p,true,true);
  perform public.set_my_favorite(a,o,false,true);
  if (select count(*) from roleap_private.favorites)<>2 then raise exception 'Signets'; end if;
  perform public.set_my_favorite(a,p,true,false);
  if (select count(*) from roleap_private.personal_offers)<>1 then raise exception 'Perte de la fiche'; end if;
  perform public.set_my_favorite(a,p,true,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'session_id','10000000-0000-4000-8000-000000000002')::text,true);
  if exists(select from roleap_private.personal_offers) or exists(select from roleap_private.favorites)
    or jsonb_array_length(public.read_my_offers(b)->'offers')<>2 then raise exception 'Données de A visibles'; end if;
  begin
    perform public.read_my_offers(a);
    raise exception 'Lecture croisée';
  exception when insufficient_privilege then null; end;
  begin
    perform public.save_my_offer(b,draft||'{"version":2}'::jsonb);
    raise exception 'Édition croisée';
  exception when sqlstate 'PT409' then null; end;
  begin
    perform public.set_my_favorite(b,p,true,true);
    raise exception 'Signet croisé';
  exception when sqlstate 'PT409' then null; end;
end $$;

reset role;
update roleap_private.opportunities set deadline_at=now()-interval '1 second' where title='Poste A';
update roleap_private.personal_offers set deadline=current_date-1;
select roleap_private.purge_expired_offers();
set local role authenticated;
do $$
declare
  a uuid := '00000000-0000-4000-8000-000000000001';
  b uuid := '00000000-0000-4000-8000-000000000002';
  o uuid := '20000000-0000-4000-8000-000000000001';
begin
  if exists(select from roleap_private.publications) or exists(select from roleap_private.requirements)
    or jsonb_array_length(public.read_my_offers(b)->'offers')<>1 then raise exception 'Clôture non respectée'; end if;
  begin
    perform public.set_my_favorite(b,o,false,true);
    raise exception 'Récupération après échéance';
  exception when sqlstate 'PT409' then null; end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'session_id','10000000-0000-4000-8000-000000000001')::text,true);
  if jsonb_array_length(public.read_my_offers(a)->'offers')<>3 or (select count(*) from roleap_private.publications)<>2
    then raise exception 'Favoris expirés perdus'; end if;
  begin
    perform public.set_my_favorite(a,o,false,false);
    raise exception 'Perte du dernier accès sans confirmation';
  exception when sqlstate 'PT409' then null; end;
  perform public.set_my_favorite(a,o,false,false,true);
  perform public.set_my_favorite(a,(select id from roleap_private.personal_offers),true,false,true);
  if jsonb_array_length(public.read_my_offers(a)->'offers')<>1 then raise exception 'Dernier lien'; end if;
end $$;
reset role;
delete from auth.sessions;
do $$ begin
  if (select count(*) from roleap_private.opportunities)<>1 or exists(select from roleap_private.personal_offers)
    or exists(select from roleap_private.publications) then raise exception 'Purge incomplète'; end if;
end $$;
set local role authenticated;
do $$ begin
  if exists(select from roleap_private.opportunities) then raise exception 'Session révoquée'; end if;
  begin
    perform public.read_my_offers('00000000-0000-4000-8000-000000000001');
    raise exception 'RPC après révocation';
  exception when insufficient_privilege then null; end;
  raise notice 'Contrôles des offres réussis';
end $$;
rollback;
