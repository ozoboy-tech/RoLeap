-- Étape 5 · Bilan privé. Aucune modification des dossiers ni des autorisations
-- sur les tables. La session, les politiques et le compte restent obligatoires.
begin;

create function public.read_my_statistics(expected_account uuid, period text)
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare
  u uuid := roleap_private.offer_owner();
  today date := (now() at time zone 'Africa/Bamako')::date;
  first_day date;
  last_day date := today;
  window_days daterange;
  previous_days daterange;
  result jsonb;
begin
  if u is null or u is distinct from expected_account then raise insufficient_privilege; end if;
  if period in ('7','30') then
    first_day := today - (period::int - 1);
  elsif period ~ '^(19|20|21)[0-9]{2}(-(0[1-9]|1[0-2]))?$' then
    first_day := (period || substring('2000-01-01' from length(period)+1))::date;
    if first_day > today then raise invalid_parameter_value; end if;
    last_day := least(today, (first_day + case length(period)
      when 4 then interval '1 year' else interval '1 month' end)::date - 1);
  elsif period is distinct from 'all' then
    raise invalid_parameter_value;
  end if;
  if first_day is not null then
    window_days := daterange(first_day,last_day+1);
    previous_days := daterange(first_day-(last_day-first_day+1),first_day);
  end if;

  with dossiers as (
    select id, status_code, prepared_at, sent_confirmed, sent_date, archived_at
      from roleap_private.applications where owner_id=u
  ), changes as (
    -- Une correction garde sa place d'origine, même si elle est saisie après
    -- la décision finale. Les autres opérations ne sont pas des décisions.
    select distinct on (application_id,event_ref)
      application_id, id, new_status as kind, occurrence_date,
      min(revision) over (partition by application_id,event_ref) as seq
    from roleap_private.application_events
    where owner_id=u and event_kind='status'
    order by application_id,event_ref,revision desc
  ), timeline as (
    select c.*,
      max(seq) filter (where kind='proposal') over
        (partition by application_id order by seq) as proposal_seq,
      row_number() over (partition by application_id,kind order by seq desc) as latest
    from changes c
  ), decisions as (
    -- Une acceptation se rapporte à la dernière proposition déclarée.
    -- Une décision saisie directement ne crée pas de réception fictive.
    select t.*, row_number() over
      (partition by application_id,kind,proposal_seq order by seq) as decision_no
    from timeline t
  ), facts(metric, dossier, event_id, actual) as (
    -- Une annonce personnelle également favorite compte à sa date d'ajout.
    select 'saved',null::uuid,null::uuid,to_char(created_at at time zone 'Africa/Bamako','YYYY-MM-DD')
      from roleap_private.personal_offers where owner_id=u
    union all
    select 'saved',null,null,to_char(created_at at time zone 'Africa/Bamako','YYYY-MM-DD')
      from roleap_private.favorites where owner_id=u and opportunity_id is not null
    union all
    select 'started',id,null,to_char(prepared_at at time zone 'Africa/Bamako','YYYY-MM-DD')
      from dossiers where prepared_at is not null
    union all
    select 'sent',id,null,sent_date from dossiers where sent_confirmed
    union all
    select e.kind,a.id,e.id,e.occurrence_date from decisions e
      join dossiers a on a.id=e.application_id
    where (e.kind='abandoned' and e.latest=1 and not a.sent_confirmed)
       or (e.kind='silent' and e.latest=1 and a.status_code='silent')
       or (e.kind='rejected' and e.latest=1)
       or e.kind in ('interview','proposal')
       or (e.kind='accepted' and e.decision_no=1)
  ), bounds as (
    select f.*, (actual || substring('2000-01-01' from length(actual)+1))::date as lo
    from facts f
  ), spans as (
    select b.*, case when lo is not null then daterange(lo,
      (lo + case length(actual) when 4 then interval '1 year'
             when 7 then interval '1 month' else interval '1 day' end)::date) end as days
    from bounds b
  ), marked as (
    select s.*, window_days is null or coalesce(days <@ window_days,false) as included,
      days is null or (days && window_days and not days <@ window_days) as uncertain
    from spans s
  ), cohort as (
    select dossier, days from marked where metric='sent' and included
  ), outcomes as (
    -- Suites connues aujourd'hui, même après la fin de la période d'envoi.
    -- Ignorer les événements qui précèdent avec certitude le dépôt.
    select c.dossier, bool_or(e.kind in ('shortlisted','test','interview','rejected',
      'proposal','accepted','declined')) as replied,
      bool_or(e.kind='interview') as interviewed, bool_or(e.kind='accepted') as succeeded
    from cohort c left join changes e on e.application_id=c.dossier
      and (c.days is null or e.occurrence_date is null
           or e.occurrence_date >= left(to_char(lower(c.days),'YYYY-MM-DD'),length(e.occurrence_date)))
    group by c.dossier
  )
  select jsonb_build_object(
    'owner_id',u,'period',period,'observed_on',today,'start_on',first_day,'end_on',last_day,
    'previous_on',lower(previous_days),
    'active',(select count(*) from dossiers where archived_at is null and status_code not in
      ('accepted','declined','rejected','abandoned','withdrawn','cancelled')),
    'saved',count(*) filter (where included and metric='saved'),
    'started',count(*) filter (where included and metric='started'),
    'sent',count(*) filter (where included and metric='sent'),
    'abandoned',count(*) filter (where included and metric='abandoned'),
    'silent',count(*) filter (where included and metric='silent'),
    'rejected',count(*) filter (where included and metric='rejected'),
    'interviews',count(*) filter (where included and metric='interview'),
    'proposals',count(*) filter (where included and metric='proposal'),
    'accepted',count(*) filter (where included and metric='accepted'),
    'replies',(select count(*) from outcomes where replied),
    'interviewed',(select count(*) from outcomes where interviewed),
    'succeeded',(select count(*) from outcomes where succeeded),
    'previous_sent',case when previous_days is not null then
      count(*) filter (where metric='sent' and days <@ previous_days) end,
    'comparison_excluded',count(*) filter (where metric='sent' and previous_days is not null and
      (uncertain or (days && previous_days and not days <@ previous_days))),
    'dates', coalesce(jsonb_agg(jsonb_build_object(
        'dossier',dossier,'event',event_id,'metric',metric,'date',actual)
        order by metric,dossier,event_id)
      filter (where (window_days is not null and uncertain)
        or (window_days is null and (actual is null or length(actual)<10))), '[]'::jsonb)
  ) into result from marked;
  return result;
end $$;

revoke all on function public.read_my_statistics(uuid,text) from public,anon,authenticated;
grant execute on function public.read_my_statistics(uuid,text) to authenticated;
commit;
