-- Étape 3 · À exécuter une seule fois après le profil. Pas de données initiales.
begin;

create domain roleap_private.offer_category as text check (value in (
  'employment','internship','apprenticeship','freelance','civilService',
  'scholarship','training','international','volunteering'));

-- Un identifiant canonique ne rapproche que des copies déjà confirmées.
-- La date civile reste valable toute la journée au Mali. Une heure connue
-- est un instant absolu et prévaut sur la date civile.
create table roleap_private.opportunities (
  id uuid primary key default gen_random_uuid(),
  canonical_key text unique,
  title text not null check (length(btrim(title)) between 1 and 180),
  organization_label text not null check (length(btrim(organization_label)) between 1 and 160),
  category_code roleap_private.offer_category not null,
  location text, country text, description text,
  remote_mode text check (remote_mode in ('remote','hybrid','onsite')),
  pay_state text not null default 'unknown' check (pay_state in ('paid','unpaid','unknown')),
  compensation text, duration_label text, experience_label text,
  published_at timestamptz,
  deadline date, deadline_at timestamptz,
  state text not null default 'open' check (state in ('open','closed','suspended')),
  created_at timestamptz not null default now()
);
alter table roleap_private.opportunities enable row level security;
create index catalog_order on roleap_private.opportunities(created_at desc,id desc);
create index catalog_category on roleap_private.opportunities(category_code,published_at desc)
  where state='open';

-- Une publication pointe vers une seule fiche. Rien ici ne contacte la source.
create table roleap_private.publications (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references roleap_private.opportunities on delete cascade,
  source_name text not null, public_url text not null check (public_url ~ '^https://[^[:space:]]+$'),
  is_official boolean not null default false,
  deadline date, deadline_at timestamptz,
  published_at timestamptz, checked_at timestamptz,
  available boolean not null default true,
  unique(opportunity_id,public_url)
);
alter table roleap_private.publications enable row level security;

-- L'échéance de la publication officielle la plus récemment vérifiée prime.
-- Une date absente ne remplace jamais une échéance déjà établie.
create function roleap_private.sync_official_deadline() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if new.is_official then
    update roleap_private.opportunities o
    set (deadline,deadline_at)=(p.deadline,p.deadline_at)
    from (select deadline,deadline_at from roleap_private.publications
          where opportunity_id=new.opportunity_id and is_official
            and (deadline is not null or deadline_at is not null)
          order by checked_at desc nulls last,id limit 1) p
    where o.id=new.opportunity_id;
  end if;
  return new;
end $$;
revoke all on function roleap_private.sync_official_deadline() from public,anon,authenticated;
create trigger official_deadline after insert or update on roleap_private.publications
  for each row execute function roleap_private.sync_official_deadline();

create table roleap_private.requirements (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references roleap_private.opportunities on delete cascade,
  kind text not null check (kind in ('condition','document','instruction')),
  label text not null,
  necessity text not null check (necessity in ('required','optional','uncertain')),
  source_quote text
);
alter table roleap_private.requirements enable row level security;
create index requirements_by_offer on roleap_private.requirements(opportunity_id);

create table roleap_private.personal_offers (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references roleap_private.accounts on delete cascade,
  request_id uuid not null,
  title text not null check (length(title) between 1 and 180 and title ~ '[^[:space:]]'),
  organization_label text check (length(organization_label)<=160),
  category_code roleap_private.offer_category,
  location text check (length(location)<=160),
  source_note text check (length(source_note)<=400),
  url_text text check (length(url_text)<=2048),
  description text check (length(description)<=6000),
  deadline date check (deadline between date '1900-01-01' and date '2200-12-31'),
  version int not null default 1 check (version>0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(owner_id,id), unique(owner_id,request_id)
);
alter table roleap_private.personal_offers enable row level security;
create index personal_order on roleap_private.personal_offers(owner_id,created_at desc,id desc);

create table roleap_private.favorites (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references roleap_private.accounts on delete cascade,
  opportunity_id uuid references roleap_private.opportunities on delete cascade,
  personal_offer_id uuid,
  created_at timestamptz not null default now(),
  check (num_nonnulls(opportunity_id,personal_offer_id)=1),
  foreign key(owner_id,personal_offer_id)
    references roleap_private.personal_offers(owner_id,id) on delete cascade
);
alter table roleap_private.favorites enable row level security;
create unique index bookmark_public on roleap_private.favorites(owner_id,opportunity_id)
  where opportunity_id is not null;
create unique index bookmark_personal on roleap_private.favorites(owner_id,personal_offer_id)
  where personal_offer_id is not null;
create index retained_catalog on roleap_private.favorites(opportunity_id)
  where opportunity_id is not null;

revoke all on roleap_private.opportunities,roleap_private.publications,
  roleap_private.requirements,roleap_private.personal_offers,roleap_private.favorites
  from public,anon,authenticated;
grant select on roleap_private.opportunities,roleap_private.publications,
  roleap_private.requirements,roleap_private.personal_offers,roleap_private.favorites to authenticated;

create function roleap_private.has_ended(d date, instant timestamptz) returns boolean
language sql stable security invoker set search_path = '' as $$
  select coalesce(instant <= now(), d < (now() at time zone 'Africa/Bamako')::date, false)
$$;

-- La session doit être valide ET le compte créé par le parcours profil.
create function roleap_private.offer_owner() returns uuid
language sql stable security invoker set search_path = '' as $$
  select id from roleap_private.accounts where id=(select roleap_private.current_owner())
$$;

create policy my_bookmarks on roleap_private.favorites for select to authenticated
  using (owner_id=(select roleap_private.offer_owner()));
-- Les signets sont eux-mêmes filtrés par RLS. Les futures candidatures
-- devront être prises en compte ici et dans la purge avant leur activation.
create policy visible_catalog on roleap_private.opportunities for select to authenticated
  using ((select roleap_private.offer_owner()) is not null and state <> 'suspended' and (
    (state='open' and not roleap_private.has_ended(deadline,deadline_at))
    or id in (select opportunity_id from roleap_private.favorites where opportunity_id is not null)));
create policy my_additions on roleap_private.personal_offers for select to authenticated
  using (owner_id=(select roleap_private.offer_owner()) and (
    not roleap_private.has_ended(deadline,null)
    or id in (select personal_offer_id from roleap_private.favorites where personal_offer_id is not null)));
create policy visible_sources on roleap_private.publications for select to authenticated
  using (exists (select from roleap_private.opportunities o where o.id=opportunity_id));
create policy visible_requirements on roleap_private.requirements for select to authenticated
  using (exists (select from roleap_private.opportunities o where o.id=opportunity_id));

-- Pagination stable. Les données de collecte internes et les autres signets
-- ne font pas partie du contrat mobile. Une annonce apparaît une seule fois.
create function public.read_my_offers(expected_account uuid, before_time timestamptz default null,
    before_id uuid default null) returns jsonb
language plpgsql stable security invoker set search_path = '' as $$
declare
  uid uuid := roleap_private.offer_owner();
  rows_json jsonb;
begin
  if uid is null or uid is distinct from expected_account then raise insufficient_privilege; end if;
  if (before_time is null) <> (before_id is null) then raise invalid_parameter_value; end if;
  with page as (
    select * from (
      select id,created_at,false as personal from roleap_private.opportunities
      where before_time is null or (created_at,id)<(before_time,before_id)
      union all
      select id,created_at,true from roleap_private.personal_offers
      where before_time is null or (created_at,id)<(before_time,before_id)
    ) both_types order by created_at desc,id desc limit 40
  )
  select coalesce(jsonb_agg(
    jsonb_build_object('personal',q.personal,'favorite_at',f.created_at)
    || case when q.personal then to_jsonb(p)-'owner_id'-'request_id'
       else (to_jsonb(o)-'canonical_key') || jsonb_build_object(
        'sources',coalesce((select jsonb_agg(to_jsonb(s)-'id'-'opportunity_id'
          order by is_official desc, checked_at desc nulls last,id)
          from roleap_private.publications s where s.opportunity_id=o.id),'[]'::jsonb),
        'requirements',coalesce((select jsonb_agg(to_jsonb(r)-'id'-'opportunity_id' order by kind,label)
          from roleap_private.requirements r where r.opportunity_id=o.id),'[]'::jsonb))
       end order by q.created_at desc,q.id desc),'[]'::jsonb)
  into rows_json from page q
  left join roleap_private.opportunities o on not q.personal and o.id=q.id
  left join roleap_private.personal_offers p on q.personal and p.id=q.id
  left join roleap_private.favorites f on f.owner_id=uid
    and (f.opportunity_id=o.id or f.personal_offer_id=p.id);
  return jsonb_build_object('owner_id',uid,'offers',rows_json,'server_time',now(),
    'more',jsonb_array_length(rows_json)=40);
end $$;

-- Une tentative de création rejouée après une coupure retrouve son identifiant.
-- L'édition exige la version lue pour ne pas écraser une modification distante.
create function roleap_private.persist_offer(expected_account uuid, payload jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := roleap_private.offer_owner();
  target uuid := (payload->>'id')::uuid;
  revision integer := (payload->>'version')::integer;
  request_key uuid := (payload->>'request_id')::uuid;
  saved roleap_private.personal_offers;
  d date;
  bookmark timestamptz;
begin
  if uid is null or uid is distinct from expected_account then raise insufficient_privilege; end if;
  if jsonb_typeof(payload) is distinct from 'object' or octet_length(payload::text)>65536
     or jsonb_typeof(payload->'title') is distinct from 'string'
     or jsonb_typeof(payload->'version') is distinct from 'number'
     or request_key is null or revision is null or revision<0 or (revision=0)<>(target is null)
     or exists (select from jsonb_each(payload-'version') where
       key not in ('id','request_id','title','organization_label','category_code','location',
                   'source_note','url_text','description','deadline')
       or jsonb_typeof(value) not in ('string','null'))
     or (payload->>'deadline') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
  then raise invalid_parameter_value; end if;
  d := (payload->>'deadline')::date;

  if target is null then
    if roleap_private.has_ended(d,null) then raise invalid_parameter_value; end if;
    insert into roleap_private.personal_offers(owner_id,request_id,title,organization_label,
      category_code,location,source_note,url_text,description,deadline)
    values(uid,request_key,btrim(payload->>'title'),payload->>'organization_label',
      payload->>'category_code',payload->>'location',payload->>'source_note',
      payload->>'url_text',payload->>'description',d)
    on conflict(owner_id,request_id) do nothing returning * into saved;
    if not found then
      select * into saved from roleap_private.personal_offers
        where owner_id=uid and request_id=request_key for update;
      if not found or saved.version<>1 or roleap_private.has_ended(saved.deadline,null)
        or (to_jsonb(saved)-'owner_id'-'request_id'-'id'-'version'-'created_at'-'updated_at')
           is distinct from (payload-'id'-'version'-'request_id')
      then raise sqlstate 'PT409'; end if;
    end if;
  else
    select * into saved from roleap_private.personal_offers
      where owner_id=uid and id=target and version=revision for update;
    if not found then raise sqlstate 'PT409'; end if;
    if (roleap_private.has_ended(saved.deadline,null) or roleap_private.has_ended(d,null))
       and not exists (select from roleap_private.favorites where owner_id=uid and personal_offer_id=target)
    then raise invalid_parameter_value; end if;
    update roleap_private.personal_offers set title=btrim(payload->>'title'),
      organization_label=payload->>'organization_label',category_code=payload->>'category_code',
      location=payload->>'location',source_note=payload->>'source_note',url_text=payload->>'url_text',
      description=payload->>'description',deadline=d,version=version+1,updated_at=now()
    where owner_id=uid and id=target returning * into saved;
  end if;
  select created_at into bookmark from roleap_private.favorites
    where owner_id=uid and personal_offer_id=saved.id;
  return jsonb_build_object('owner_id',uid,'offer',(to_jsonb(saved)-'owner_id'-'request_id')
    || jsonb_build_object('personal',true,'favorite_at',bookmark));
end $$;

-- On transmet l'état voulu, jamais une bascule. Rejouer une demande ne peut
-- donc pas inverser le choix. Une offre clôturée ne peut pas être récupérée
-- en devinant son identifiant.
create function roleap_private.mark_offer(expected_account uuid,target uuid,personal boolean,wanted boolean,accept_loss boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := roleap_private.offer_owner();
  ended boolean;
  bookmark timestamptz;
begin
  if uid is null or uid is distinct from expected_account then raise insufficient_privilege; end if;
  if personal is null or wanted is null or target is null then raise invalid_parameter_value; end if;
  if personal then
    select roleap_private.has_ended(deadline,null) into ended
      from roleap_private.personal_offers where owner_id=uid and id=target for update;
  else
    select state='closed' or roleap_private.has_ended(deadline,deadline_at) into ended
      from roleap_private.opportunities where id=target and state<>'suspended' for update;
  end if;
  if ended is null then raise sqlstate 'PT409'; end if;
  if wanted then
    if not ended then
      insert into roleap_private.favorites(owner_id,personal_offer_id,opportunity_id)
      values(uid,case when personal then target end,case when not personal then target end)
      on conflict do nothing;
    end if;
    select created_at into bookmark from roleap_private.favorites where owner_id=uid
      and (case when personal then personal_offer_id else opportunity_id end)=target;
    if bookmark is null then raise sqlstate 'PT409'; end if;
  else
    -- L'offre a pu se clôturer après l'ouverture du panneau de confirmation.
    if ended and accept_loss is not true then raise sqlstate 'PT409'; end if;
    delete from roleap_private.favorites where owner_id=uid
      and (case when personal then personal_offer_id else opportunity_id end)=target;
    if ended and not found then raise sqlstate 'PT409'; end if;
    if ended and personal then
      delete from roleap_private.personal_offers where id=target and owner_id=uid;
    elsif ended then
      delete from roleap_private.opportunities where id=target
        and not exists (select from roleap_private.favorites where opportunity_id=target);
    end if;
  end if;
  return jsonb_build_object('owner_id',uid,'favorite_at',bookmark,'removed',ended and not wanted);
end $$;

-- Entretien réservé à la base. La visibilité est coupée par RLS dès
-- l'échéance, même sans planificateur. Aucun service à activer ici.
create function roleap_private.purge_expired_offers() returns void
language sql security invoker set search_path = '' as $$
  delete from roleap_private.personal_offers p where roleap_private.has_ended(p.deadline,null)
    and not exists(select from roleap_private.favorites f where f.personal_offer_id=p.id and f.owner_id=p.owner_id);
  delete from roleap_private.opportunities o
    where (o.state='closed' or (o.state='open' and roleap_private.has_ended(o.deadline,o.deadline_at)))
      and not exists(select from roleap_private.favorites f where f.opportunity_id=o.id);
$$;
revoke all on function roleap_private.purge_expired_offers() from public,anon,authenticated;

create function public.save_my_offer(expected_account uuid,payload jsonb) returns jsonb
language sql security invoker set search_path = '' as $$
  select roleap_private.persist_offer(expected_account,payload)
$$;
create function public.set_my_favorite(expected_account uuid,target uuid,personal boolean,wanted boolean,accept_loss boolean default false)
returns jsonb language sql security invoker set search_path = '' as $$
  select roleap_private.mark_offer(expected_account,target,personal,wanted,accept_loss)
$$;

revoke all on function roleap_private.has_ended(date,timestamptz),roleap_private.offer_owner(),
  roleap_private.persist_offer(uuid,jsonb),roleap_private.mark_offer(uuid,uuid,boolean,boolean,boolean),
  public.read_my_offers(uuid,timestamptz,uuid),public.save_my_offer(uuid,jsonb),
  public.set_my_favorite(uuid,uuid,boolean,boolean,boolean) from public,anon,authenticated;
grant execute on function roleap_private.has_ended(date,timestamptz),roleap_private.offer_owner(),
  roleap_private.persist_offer(uuid,jsonb),roleap_private.mark_offer(uuid,uuid,boolean,boolean,boolean),
  public.read_my_offers(uuid,timestamptz,uuid),public.save_my_offer(uuid,jsonb),
  public.set_my_favorite(uuid,uuid,boolean,boolean,boolean) to authenticated;
commit;
