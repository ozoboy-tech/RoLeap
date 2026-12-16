-- Base LOCALE jetable uniquement, sans envoi d'e-mail ni véritable session.
-- Les deux identités et toutes leurs modifications sont annulées à la fin.
begin;
insert into auth.users(id,email_confirmed_at,is_anonymous) values
 ('00000000-0000-4000-8000-000000000001',now(),false),
 ('00000000-0000-4000-8000-000000000002',now(),false);
insert into auth.sessions(id,user_id) values
 ('10000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001'),
 ('10000000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000002');

set local role anon;
do $$
begin
  if has_function_privilege('public.read_my_profile(uuid)','execute') or
     has_function_privilege('public.save_my_profile(uuid,jsonb)','execute') then
    raise exception 'RPC ouverte au rôle anonyme';
  end if;
end $$;

set local role authenticated;
do $$
declare
  a uuid := '00000000-0000-4000-8000-000000000001';
  b uuid := '00000000-0000-4000-8000-000000000002';
  choice jsonb := '{"version":0,"goals":["employment","freelance"],"exploration":false,
    "mobility":"places","places":["Ville A","Ville B"],"include_remote":true,
    "urgency":null,"show_help":true,"details":{}}';
  response jsonb;
  first_id uuid;
begin
  -- Le mode mono-utilisateur de PostgreSQL contourne les politiques même
  -- après SET ROLE. Refuser tout test dont le rôle serait privilégié.
  if not row_security_active('roleap_private.accounts') or
     not row_security_active('roleap_private.profiles') or
     not row_security_active('roleap_private.goals') then
    raise exception 'Lancer les tests avec un serveur PostgreSQL normal et RLS active';
  end if;
  if exists (
    select from pg_class t join pg_namespace n on n.oid=t.relnamespace
    where n.nspname='roleap_private' and t.relname in ('accounts','profiles','goals')
      and has_table_privilege(t.oid,'INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER')
  ) then raise exception 'Droit direct sur une table privée'; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a,
    'session_id','10000000-0000-4000-8000-000000000001')::text,true);
  if public.read_my_profile(a)->'profile' is distinct from 'null'::jsonb then
    raise exception 'Nouveau compte mal identifié';
  end if;
  response := public.save_my_profile(a,choice);
  if response->'profile' is distinct from (choice || '{"version":1}'::jsonb) then
    raise exception 'Création incohérente';
  end if;
  select id into strict first_id from roleap_private.goals where is_primary;
  begin
    perform public.save_my_profile(a,choice);
    raise exception 'Ancienne version acceptée';
  exception when sqlstate 'PT409' then null;
  end;
  choice := choice || '{"version":1,"urgency":"soon","goals":["freelance","employment"],
    "details":{"displayName":"Test","education":"Formation","skills":"Compétence"}}'::jsonb;
  response := public.save_my_profile(a,choice);
  if response->'profile' is distinct from (choice || '{"version":2}'::jsonb)
    or not exists (select from roleap_private.goals where id=first_id and rank=2)
    or (select count(*) from roleap_private.goals where is_primary) <> 1 then
    raise exception 'Priorité ou identité modifiée à tort';
  end if;
  choice := choice || '{"version":2}'::jsonb;
  begin
    perform public.save_my_profile(a,choice || '{"goals":["unknown"]}'::jsonb);
    raise exception 'Catégorie inconnue acceptée';
  exception when check_violation then null;
  end;
  begin
    perform public.save_my_profile(a,choice || '{"places":[]}'::jsonb);
    raise exception 'Recherche sans destination acceptée';
  exception when check_violation then null;
  end;
  begin
    perform public.save_my_profile(a,choice || '{"goals":[]}'::jsonb);
    raise exception 'Exploration implicite';
  exception when invalid_parameter_value then null;
  end;
  if public.read_my_profile(a) is distinct from response then
    raise exception 'Écriture partielle';
  end if;
  -- Une chaîne contenant des caractères SQL doit rester du texte.
  response := public.save_my_profile(a, choice ||
    jsonb_build_object('details', jsonb_build_object('bio','L''équipe — (A) ; ''B''')));
  if (response#>>'{profile,details,bio}') is distinct from 'L''équipe — (A) ; ''B''' then
    raise exception 'Texte altéré';
  end if;
  choice := choice || '{"version":3}'::jsonb;
  response := public.save_my_profile(a,choice || '{"goals":[],"exploration":true,
    "places":[],"mobility":"remote","include_remote":false,"show_help":false}'::jsonb);
  if exists(select from roleap_private.goals where archived_at is null)
    or (response#>>'{profile,show_help}')::boolean then raise exception 'Exploration invalide'; end if;

  perform set_config('request.jwt.claims',jsonb_build_object('sub',b,
    'session_id','10000000-0000-4000-8000-000000000002')::text,true);
  if exists(select from roleap_private.accounts) or exists(select from roleap_private.profiles)
     or exists(select from roleap_private.goals) then raise exception 'Données visibles par B'; end if;
  begin
    perform public.read_my_profile(a);
    raise exception 'Lecture croisée';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.save_my_profile(a,choice);
    raise exception 'Écriture croisée';
  exception when insufficient_privilege then null;
  end;
  begin
    update roleap_private.profiles set owner_id=b;
    raise exception 'Modification directe';
  exception when insufficient_privilege then null;
  end;
  perform public.save_my_profile(b,choice || '{"version":0}'::jsonb);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',b,
    'session_id','10000000-0000-4000-8000-000000000001')::text,true);
  begin
    perform public.read_my_profile(b);
    raise exception 'Session étrangère acceptée';
  exception when insufficient_privilege then null;
  end;
end $$;

-- Même avec un jeton non expiré, une session fermée n'ouvre plus le profil.
reset role;
delete from auth.sessions where id='10000000-0000-4000-8000-000000000001';
update roleap_private.accounts set state='suspended' where id='00000000-0000-4000-8000-000000000002';
set local role authenticated;
do $$
declare
  subject uuid;
begin
  for i in 1..2 loop
    subject := ('00000000-0000-4000-8000-00000000000' || i)::uuid;
    perform set_config('request.jwt.claims',jsonb_build_object('sub',subject,
      'session_id','10000000-0000-4000-8000-00000000000' || i)::text,true);
    if exists(select from roleap_private.profiles) or exists(select from roleap_private.goals)
      then raise exception 'Lecture toujours possible après révocation'; end if;
    begin
      perform public.read_my_profile(subject);
      raise exception 'RPC de lecture toujours ouverte';
    exception when insufficient_privilege then null;
    end;
    begin
      perform public.save_my_profile(subject,'{}'::jsonb);
      raise exception 'RPC de modification toujours ouverte';
    exception when insufficient_privilege then null;
    end;
  end loop;
  raise notice 'Contrôles du profil réussis';
end $$;
rollback;
