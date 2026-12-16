-- Profil minimal. Appliquer en une fois dans roleap-dev uniquement.
-- Aucun déclencheur sur auth.users : l'inscription reste indépendante du profil.
begin;
create schema roleap_private;
revoke all on schema roleap_private from public, anon, authenticated;
grant usage on schema roleap_private to authenticated;

create table roleap_private.accounts (
  id uuid primary key references auth.users(id) on delete cascade,
  state text not null default 'active' check (state in ('active','suspended')),
  created_at timestamptz not null default now()
);
alter table roleap_private.accounts enable row level security;

create table roleap_private.profiles (
  owner_id uuid primary key references roleap_private.accounts(id) on delete cascade,
  exploration boolean not null,
  mobility text not null check (mobility in ('places','anywhere','remote')),
  places text[] not null,
  include_remote boolean not null,
  urgency text check (urgency in ('soon','flexible')),
  display_name text check (char_length(display_name) between 1 and 80),
  home_area text check (char_length(home_area) between 1 and 120),
  occupation text check (char_length(occupation) between 1 and 120),
  bio text check (char_length(bio) between 1 and 500),
  experience text check (char_length(experience) between 1 and 2000),
  education text check (char_length(education) between 1 and 2000),
  skills text check (char_length(skills) between 1 and 1000),
  show_help boolean not null,
  version integer not null default 1 check (version > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((mobility = 'places') = (cardinality(places) > 0)),
  check (cardinality(places) <= 20 and (mobility <> 'remote' or not include_remote))
);
alter table roleap_private.profiles enable row level security;

-- Une catégorie retirée est archivée. Son identifiant est stable lors de sa
-- réactivation et pourra être référencé par les futures candidatures.
create table roleap_private.goals (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references roleap_private.profiles(owner_id) on delete cascade,
  category_code text not null check (category_code in (
    'employment','internship','apprenticeship','freelance','civilService',
    'scholarship','training','international','volunteering')),
  rank smallint not null check (rank between 1 and 9),
  is_primary boolean generated always as (rank = 1 and archived_at is null) stored,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (owner_id,id),
  unique (owner_id,category_code)
);
alter table roleap_private.goals enable row level security;
-- Un seul rang 1 et aucun doublon parmi les objectifs secondaires.
create unique index active_goal_rank on roleap_private.goals(owner_id,rank)
  where archived_at is null;

revoke all on all tables in schema roleap_private from public, anon, authenticated;
grant select on roleap_private.accounts, roleap_private.profiles, roleap_private.goals to authenticated;

-- Le JWT est signé, mais une session peut avoir été fermée depuis son émission.
-- Cette fonction privée vérifie sa présence sans exposer auth.sessions.
create function roleap_private.current_owner() returns uuid
language sql stable security definer set search_path = '' as $$
  select s.user_id from auth.sessions s
  join auth.users u on u.id = s.user_id
  left join roleap_private.accounts a on a.id = u.id
  where s.id = (auth.jwt()->>'session_id')::uuid and s.user_id = auth.uid()
    and (s.not_after is null or s.not_after > now())
    and u.is_anonymous is false and u.email_confirmed_at is not null
    and (u.banned_until is null or u.banned_until <= now())
    and (a.id is null or a.state = 'active')
$$;
revoke all on function roleap_private.current_owner() from public, anon, authenticated;
grant execute on function roleap_private.current_owner() to authenticated;

create policy own_account on roleap_private.accounts for select to authenticated
  using (id = (select roleap_private.current_owner()));
create policy own_profile on roleap_private.profiles for select to authenticated
  using (owner_id = (select roleap_private.current_owner()));
create policy own_goals on roleap_private.goals for select to authenticated
  using (owner_id = (select roleap_private.current_owner()));

-- L'identifiant attendu empêche une requête retardée de changer de compte.
-- La réponse distingue explicitement un profil absent d'un refus d'accès.
create function public.read_my_profile(expected_account uuid) returns jsonb
language plpgsql stable security invoker set search_path = '' as $$
declare
  uid uuid := roleap_private.current_owner();
  result jsonb;
begin
  if uid is null or uid is distinct from expected_account then
    raise insufficient_privilege;
  end if;

  select jsonb_build_object(
    'version',p.version, 'exploration',p.exploration,
    'mobility',p.mobility, 'places',p.places, 'include_remote',p.include_remote,
    'urgency',p.urgency, 'show_help',p.show_help,
    'details',jsonb_strip_nulls(jsonb_build_object(
      'displayName',p.display_name, 'residence',p.home_area, 'occupation',p.occupation,
      'bio',p.bio, 'experience',p.experience, 'education',p.education, 'skills',p.skills)),
    'goals',coalesce((select jsonb_agg(g.category_code order by g.rank)
      from roleap_private.goals g where g.owner_id = uid and g.archived_at is null),'[]'::jsonb)
  ) into result from roleap_private.profiles p where p.owner_id = uid;
  return jsonb_build_object('owner_id',uid,'profile',result);
end
$$;

-- Seul ce chemin peut écrire. Aucun droit INSERT, UPDATE ou DELETE côté mobile.
-- Les colonnes techniques ne sont jamais déduites des champs libres du profil.
create function roleap_private.persist_profile(expected_account uuid, payload jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := roleap_private.current_owner();
  info jsonb := payload->'details';
  destinations text[];
  categories text[];
  previous_version integer;
begin
  if uid is null or uid is distinct from expected_account then
    raise insufficient_privilege;
  end if;
  if payload is null or jsonb_typeof(payload) <> 'object'
    or octet_length(payload::text) > 65536
    or jsonb_typeof(payload->'version') is distinct from 'number'
    or jsonb_typeof(payload->'goals') is distinct from 'array'
    or jsonb_typeof(payload->'places') is distinct from 'array'
    or jsonb_typeof(payload->'exploration') is distinct from 'boolean'
    or jsonb_typeof(payload->'include_remote') is distinct from 'boolean'
    or jsonb_typeof(payload->'show_help') is distinct from 'boolean'
    or jsonb_typeof(payload->'mobility') is distinct from 'string'
    or not (payload ? 'urgency')
    or jsonb_typeof(info) is distinct from 'object' then
    raise invalid_parameter_value;
  end if;
  if exists (select from jsonb_each(info) where jsonb_typeof(value) <> 'string'
    or btrim(value #>> '{}') = '' or key not in
    ('displayName','residence','occupation','bio','experience','education','skills'))
    or exists (select from jsonb_array_elements(payload->'places')
      where jsonb_typeof(value) <> 'string') then
    raise invalid_parameter_value;
  end if;
  destinations := array(select btrim(value) from jsonb_array_elements_text(payload->'places'));
  categories := array(select value from jsonb_array_elements_text(payload->'goals'));
  if (cardinality(categories) = 0) <> (payload->>'exploration')::boolean
    or cardinality(categories) <> (select count(distinct x) from unnest(categories) x)
    or cardinality(destinations) <> (select count(distinct lower(x)) from unnest(destinations) x)
    or exists (select from unnest(destinations) x where char_length(x) not between 1 and 100
               or x !~ '[^[:space:]]') then
    raise invalid_parameter_value;
  end if;

  -- Le verrou sur le compte sérialise aussi deux premières créations.
  insert into roleap_private.accounts(id) values (uid) on conflict (id) do nothing;
  perform 1 from roleap_private.accounts where id = uid and state = 'active' for update;
  if not found then raise insufficient_privilege; end if;
  select version into previous_version from roleap_private.profiles where owner_id = uid;
  if coalesce(previous_version,0) <> (payload->>'version')::integer then
    raise sqlstate 'PT409' using message = 'profile_version_conflict';
  end if;

  insert into roleap_private.profiles as p
    (owner_id,exploration,mobility,places,include_remote,urgency,show_help,
     display_name,home_area,occupation,bio,experience,education,skills)
  values (uid,(payload->>'exploration')::boolean,payload->>'mobility',destinations,
    (payload->>'include_remote')::boolean,payload->>'urgency',(payload->>'show_help')::boolean,
    info->>'displayName',info->>'residence',info->>'occupation',info->>'bio',
    info->>'experience',info->>'education',info->>'skills')
  on conflict (owner_id) do update set
    exploration=excluded.exploration, mobility=excluded.mobility, places=excluded.places,
    include_remote=excluded.include_remote, urgency=excluded.urgency, show_help=excluded.show_help,
    display_name=excluded.display_name, home_area=excluded.home_area, occupation=excluded.occupation,
    bio=excluded.bio, experience=excluded.experience, education=excluded.education, skills=excluded.skills,
    version=p.version+1,updated_at=now();

  -- Libérer les rangs avant une permutation. En cas d'erreur tout est annulé.
  update roleap_private.goals set archived_at=now(),updated_at=now()
    where owner_id=uid and archived_at is null;
  insert into roleap_private.goals(owner_id,category_code,rank)
    select uid,code,position from unnest(categories) with ordinality as selected(code,position)
  on conflict (owner_id,category_code) do update set
    rank=excluded.rank,archived_at=null,updated_at=now();
end
$$;

create function public.save_my_profile(expected_account uuid, payload jsonb) returns jsonb
language plpgsql security invoker set search_path = '' as $$
begin
  perform roleap_private.persist_profile(expected_account,payload);
  return public.read_my_profile(expected_account);
end
$$;

revoke all on function roleap_private.persist_profile(uuid,jsonb),
  public.read_my_profile(uuid), public.save_my_profile(uuid,jsonb) from public, anon, authenticated;
grant execute on function roleap_private.persist_profile(uuid,jsonb),
  public.read_my_profile(uuid), public.save_my_profile(uuid,jsonb) to authenticated;
commit;
