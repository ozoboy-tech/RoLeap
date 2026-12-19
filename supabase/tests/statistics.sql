-- Données simulées uniquement sur PostgreSQL local, jamais dans SQL Editor.
begin;
do $$ begin
  if inet_server_addr() is distinct from inet '127.0.0.1' or current_database() !~ '^test_' then
    raise exception 'Base locale de test requise';
  end if;
end $$;
set local plpgsql.check_asserts=on;
set local timezone='Pacific/Kiritimati';
insert into auth.users(id,email_confirmed_at,is_anonymous) values
 ('00000000-0000-4000-8000-000000000001',now(),false),
 ('00000000-0000-4000-8000-000000000002',now(),false);
insert into auth.sessions(id,user_id) select id,id from auth.users;
insert into roleap_private.accounts(id) select id from auth.users;
insert into roleap_private.opportunities(id,title,organization_label,category_code)
 values ('20000000-0000-4000-8000-000000000001','Stage','École','internship');

create function pg_temp.track(u uuid, a jsonb, changes jsonb) returns jsonb
language sql security invoker as $$
  select public.change_my_application(u,gen_random_uuid(),case when a is null then
    '{"action":"create","title":"Essai","initial":"sent","declared":true}'::jsonb
    else jsonb_build_object('id',a->>'id','version',a->'version','action','status','declared',true)
    end || changes)->'application'
$$;

set local role anon;
do $$ begin
 assert not has_function_privilege('public.read_my_statistics(uuid,text)','execute');
end $$;
set local role authenticated;
do $$
declare
 u uuid:='00000000-0000-4000-8000-000000000001';
 b uuid:='00000000-0000-4000-8000-000000000002';
 o uuid:='20000000-0000-4000-8000-000000000001';
 a jsonb; x jsonb; r jsonb; s text; k int;
 today date:=(now() at time zone 'Africa/Bamako')::date;
begin
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'session_id',u)::text,true);
 assert not (select prosecdef from pg_proc where oid='public.read_my_statistics(uuid,text)'::regprocedure);
 foreach s in array array[null,'','-1','2025-13','2199','2020-01-01','31'] loop
   begin
     perform public.read_my_statistics(u,s);
     raise exception 'Période incorrecte acceptée';
   exception when invalid_parameter_value then null; end;
 end loop;
 begin
   perform public.read_my_statistics(b,'all');
   raise exception 'Compte étranger accepté';
 exception when insufficient_privilege then null; end;
 r:=public.read_my_statistics(u,'7');
 assert r @> '{"sent":0,"replies":0,"previous_sent":0,"dates":[]}'::jsonb;
 assert (r->>'start_on')::date=today-6 and (r->>'previous_on')::date=today-13;
 assert (r->>'end_on')::date=today and (r->>'observed_on')::date=today;

 perform public.set_my_favorite(u,o,false,true);
 x:=public.save_my_offer(u,jsonb_build_object('request_id',gen_random_uuid(),'title','Offre privée','version',0));
 perform public.set_my_favorite(u,(x#>>'{offer,id}')::uuid,true,true);
 assert public.read_my_statistics(u,'all')->>'saved'='2';
 a:=pg_temp.track(u,null,'{"initial":"preparing"}');
 a:=pg_temp.track(u,a,'{"status":"abandoned","date":"2024-01-02"}');
 x:=pg_temp.track(u,null,'{"initial":"partial","date":"2024-01"}');
 assert public.read_my_statistics(u,'all') @> '{"started":1,"abandoned":1,"sent":0}'::jsonb;

 -- Quatre envois. Deux invitations sur une tentative et un report corrigé
 -- après acceptation. Un accusé de réception et un retrait restent distincts.
 a:=pg_temp.track(u,null,'{"date":"2024-01-01"}');
 a:=pg_temp.track(u,a,'{"status":"interview","date":"2024-01-03","appointment_at":"2024-01-08T12:00:00Z"}');
 s:=a#>>'{events,0,id}';
 a:=pg_temp.track(u,a,'{"status":"interview","date":"2024-01-04"}');
 a:=pg_temp.track(u,a,'{"status":"proposal","date":"2024-01-21"}');
 a:=pg_temp.track(u,a,'{"status":"accepted","date":"2024-02-01"}');
 a:=pg_temp.track(u,a,jsonb_build_object('correction_of',s,'status','interview',
   'date','2024-01-05','appointment_at','2024-02-03T10:00:00Z'));
 a:=pg_temp.track(u,a,'{"action":"archive","archived":true}');
 x:=pg_temp.track(u,null,jsonb_build_object('previous_attempt_id',a->>'id','date','2024-01-31'));
 x:=pg_temp.track(u,x,'{"status":"rejected","date":"2024-02-08"}');
 a:=pg_temp.track(u,null,'{"date":"2024-01"}');
 a:=pg_temp.track(u,a,'{"status":"received","date":"2024-01"}');
 a:=pg_temp.track(u,null,'{"date":"2024-01-30"}');
 a:=pg_temp.track(u,a,'{"status":"withdrawn","date":"2024-01-31"}');
 r:=public.read_my_statistics(u,'2024-01');
 assert r @> '{"sent":4,"replies":2,"interviewed":1,"succeeded":1,"interviews":2,
   "proposals":1,"accepted":0,"abandoned":1,"rejected":0,"previous_on":"2023-12-01"}'::jsonb, r::text;
 assert public.read_my_statistics(u,'2024-02') @>
   '{"sent":0,"accepted":1,"rejected":1,"succeeded":0,"end_on":"2024-02-29","previous_on":"2024-01-03"}'::jsonb;
 for k in 1..6 loop
   a:=pg_temp.track(u,null,'{"date":"2024-01-10"}');
   if k=1 then
     a:=pg_temp.track(u,a,'{"status":"silent","date":"2024-01-12"}');
     assert public.read_my_statistics(u,'2024-01')->>'silent'='1';
     a:=pg_temp.track(u,a,'{"status":"interview","date":"2024-01-15"}');
   elsif k=2 then
     a:=pg_temp.track(u,a,'{"status":"proposal","date":"2024-01-18"}');
     a:=pg_temp.track(u,a,'{"status":"declined","date":"2024-01-19"}');
   end if;
 end loop;
 r:=public.read_my_statistics(u,'2024-01');
 assert r @> '{"sent":10,"replies":4,"interviewed":2,"succeeded":1,"interviews":3,
   "silent":0,"rejected":0,"proposals":2,"accepted":0}'::jsonb, r::text;
 assert public.read_my_statistics(u,'all') @> '{"sent":10,"accepted":1,"rejected":1,"previous_sent":null}'::jsonb;
 x:=pg_temp.track(u,x,jsonb_build_object('status','waiting','correction_of',x#>>'{events,0,id}'));
 assert public.read_my_statistics(u,'all') @> '{"rejected":0,"replies":3}'::jsonb;

 -- Une année, un mois et une date inconnue. Ne jamais substituer created_at.
 a:=pg_temp.track(u,null,'{"date":"2023"}');
 a:=pg_temp.track(u,null,'{"date":"2023-12"}');
 a:=pg_temp.track(u,null,'{}');
 r:=public.read_my_statistics(u,'2023-12');
 assert r->>'sent'='1' and jsonb_array_length(r->'dates')=2;
 assert public.read_my_statistics(u,'2023')->>'sent'='2';
 assert public.read_my_statistics(u,'all')->>'sent'='13';
 assert public.read_my_statistics(u,'2024-01') @> '{"previous_sent":1,"comparison_excluded":2}'::jsonb;
 a:=pg_temp.track(u,a,jsonb_build_object('action','confirm','child',a#>>'{steps,0,id}','date','2023-12-31'));
 assert public.read_my_statistics(u,'2023-12')->>'sent'='2';
 a:=pg_temp.track(u,a,jsonb_build_object('action','undo','child',a#>>'{steps,0,id}'));
 assert public.read_my_statistics(u,'all')->>'sent'='12';

 foreach k in array array[0,6,7,13,14,29,30,59,60] loop
   a:=pg_temp.track(u,null,jsonb_build_object('date',today-k));
 end loop;
 assert public.read_my_statistics(u,'7') @> '{"sent":2,"previous_sent":2}'::jsonb;
 assert public.read_my_statistics(u,'30') @> '{"sent":6,"previous_sent":2}'::jsonb;

 perform set_config('request.jwt.claims',jsonb_build_object('sub',b,'session_id',b)::text,true);
 assert public.read_my_statistics(b,'all') @> '{"sent":0,"active":0,"saved":0,"dates":[],"interviews":0}'::jsonb;
 -- Une invitation sans date reste connue pour le taux, puis rejoint son mois
 -- par correction. Une action datée avant l'envoi ne devient pas une suite.
 a:=pg_temp.track(b,null,'{"date":"2024-02-29"}');
 a:=pg_temp.track(b,a,'{"status":"rejected","date":"2024-01-30"}');
 assert public.read_my_statistics(b,'2024-02') @> '{"sent":1,"replies":0}'::jsonb;
 a:=pg_temp.track(b,a,'{"status":"interview"}');
 r:=public.read_my_statistics(b,'2024-02');
 assert r @> '{"interviews":0,"replies":1,"interviewed":1}'::jsonb;
 assert r#>>'{dates,0,event}'=a#>>'{events,0,id}';
 a:=pg_temp.track(b,a,jsonb_build_object('status','interview','date','2024-02-29',
   'correction_of',r#>>'{dates,0,event}'));
 assert public.read_my_statistics(b,'2024-02') @> '{"interviews":1,"dates":[]}'::jsonb;
 a:=pg_temp.track(b,a,'{"status":"proposal","date":"2024-03-01"}');
 a:=pg_temp.track(b,a,'{"status":"accepted","date":"2024-03-02"}');
 a:=pg_temp.track(b,a,'{"status":"accepted","date":"2024-03-02"}');
 assert public.read_my_statistics(b,'2024-03') @> '{"proposals":1,"accepted":1,"succeeded":0}'::jsonb;
 a:=pg_temp.track(b,a,'{"status":"proposal","date":"2024-03-04"}');
 a:=pg_temp.track(b,a,'{"status":"accepted","date":"2024-03-05"}');
 assert public.read_my_statistics(b,'2024-03') @> '{"proposals":2,"accepted":2}'::jsonb;
 assert public.read_my_statistics(b,'2024-02') @> '{"succeeded":1}'::jsonb;
 assert public.read_my_statistics(b,'all') @> '{"succeeded":1,"active":0,"interviewed":1}'::jsonb;
end $$;
reset role;
delete from auth.sessions;
set local role authenticated;
do $$ begin
 begin
   perform public.read_my_statistics('00000000-0000-4000-8000-000000000002','all');
   raise exception 'Session révoquée acceptée';
 exception when insufficient_privilege then null; end;
end $$;
rollback;
