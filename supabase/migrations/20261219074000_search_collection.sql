-- Étape 6. Aucun abonnement, connecteur, compte ou travail planifié activé.
begin;

-- Les informations techniques de collecte restent hors de la projection
-- publique des publications existantes, y compris pour les favoris.
alter table roleap_private.opportunities
  add column occupation text check(length(occupation) between 1 and 120),
  add column experience_min smallint check(experience_min between 0 and 80),
  add column amount_min bigint check(amount_min between 0 and 999999999999),
  add column amount_max bigint check(amount_max between 0 and 999999999999),
  add column currency text check(currency ~ '^[A-Z]{3}$'),
  add column pay_period text check(pay_period in ('hour','day','month','year','mission')),
  add constraint comparable_pay check(
    (amount_min is null and amount_max is null and currency is null and pay_period is null)
    or (pay_state='paid' and currency is not null and pay_period is not null
      and num_nonnulls(amount_min,amount_max)>0 and coalesce(amount_min<=amount_max,true)));

create table roleap_private.sources (
  id uuid primary key default gen_random_uuid(),
  label text not null check(length(btrim(label)) between 1 and 120),
  kind text not null check(kind in ('api','feed','page')),
  public_origin text not null check(public_origin ~ '^https://[a-z0-9][a-z0-9.-]*[.][a-z]{2,}$'),
  endpoint text not null unique,
  check (starts_with(endpoint,public_origin||'/') and endpoint !~ '[[:space:]?#]'),
  official boolean not null default false,
  enabled boolean not null default false,
  authorization_version uuid not null default gen_random_uuid(),
  authorization_ref text not null check(length(btrim(authorization_ref))>0),
  scope text not null check(length(btrim(scope))>0),
  allowed_fields text[] not null check(array_ndims(allowed_fields)=1 and array_position(allowed_fields,null) is null
    and allowed_fields @> array['external_key','url','title','organization','category']),
  allowed_from timestamptz not null,
  allowed_until timestamptz check(allowed_until>allowed_from),
  cadence_min integer not null default 360 check(cadence_min between 1 and 43200),
  next_run_at timestamptz not null default now(),
  last_success_at timestamptz,
  cursor_value text check(length(cursor_value)<=512),
  fail_count integer not null default 0 check(fail_count>=0)
);
create index due_sources on roleap_private.sources(next_run_at,id) where enabled;

-- Une désactivation, même suivie d’une réactivation, invalide le lot en vol.
-- Une nouvelle origine utilise une autre entrée pour ne pas réaffecter les clés.
create function roleap_private.revise_source() returns trigger
language plpgsql security invoker set search_path='' as $$
begin
  if old.public_origin<>new.public_origin then raise invalid_parameter_value; end if;
  new.authorization_version:=gen_random_uuid();
  new.last_success_at:=null;
  if old.endpoint<>new.endpoint then new.cursor_value:=null; end if;
  return new;
end $$;
revoke all on function roleap_private.revise_source() from public,anon,authenticated,service_role;
create trigger source_authorization before update of label,kind,public_origin,endpoint,official,enabled,
  authorization_ref,scope,allowed_from,allowed_until,allowed_fields on roleap_private.sources
  for each row execute function roleap_private.revise_source();

create table roleap_private.collection_runs (
  id uuid primary key default gen_random_uuid(),
  source_id uuid not null references roleap_private.sources,
  authorization_version uuid not null,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  outcome text not null default 'running' check(outcome in ('running','success','failed','cancelled')),
  received_count int not null default 0, upserts int not null default 0,
  reason_code text
);
create unique index one_running_collection on roleap_private.collection_runs(source_id) where finished_at is null;

-- Aucun regroupement automatique sur le titre ou le nom de l'organisme.
-- Seuls les rapprochements validés dans la base partagent une clé canonique.
create table roleap_private.source_matches (
  source_id uuid not null references roleap_private.sources,
  external_key text not null check(length(external_key) between 1 and 180),
  canonical_key text not null check(length(btrim(canonical_key)) between 1 and 180),
  primary key(source_id,external_key)
);
create table roleap_private.publication_keys (
  source_id uuid not null references roleap_private.sources,
  external_key text not null check(length(external_key) between 1 and 180),
  publication_id uuid not null unique references roleap_private.publications on delete cascade,
  primary key(source_id,external_key)
);
alter table roleap_private.sources enable row level security;
alter table roleap_private.collection_runs enable row level security;
alter table roleap_private.source_matches enable row level security;
alter table roleap_private.publication_keys enable row level security;
revoke all on roleap_private.sources, roleap_private.collection_runs,
  roleap_private.source_matches,roleap_private.publication_keys from public,anon,authenticated,service_role;

-- Une place et ses critères sont modifiés dans la même transaction. Une pause
-- libère le numéro, mais conserve les critères et la préférence d'alerte.
create table roleap_private.saved_searches (
  owner_id uuid not null references roleap_private.accounts on delete cascade,
  id uuid not null,
  name text not null check(name ~ '[^[:space:]]' and length(name)<=80),
  filters jsonb not null,
  frequency text not null check(frequency in ('off','daily','weekly')),
  slot smallint check(slot between 1 and 5),
  version integer not null default 1,
  primary key(owner_id,id), unique(owner_id,slot)
);
alter table roleap_private.saved_searches enable row level security;
revoke all on roleap_private.saved_searches from public,anon,authenticated;
grant select on roleap_private.saved_searches to authenticated;
create policy own_searches on roleap_private.saved_searches for select to authenticated
  using (owner_id=(select roleap_private.offer_owner()));

create function roleap_private.catalog_health() returns jsonb language sql stable
security definer set search_path='' as $$
  select jsonb_build_object('enabled',count(*),
    'healthy',count(*) filter(where fail_count=0 and last_success_at is not null
      and now()<=next_run_at+interval '5 minutes'),
    'last_check',max(last_success_at))
  from roleap_private.sources where enabled and kind in ('api','feed') and allowed_from<=now()
    and (allowed_until is null or allowed_until>now()) and roleap_private.offer_owner() is not null
$$;
create function public.read_my_searches(expected_account uuid) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare u uuid:=roleap_private.offer_owner();
begin
  if u is null or u is distinct from expected_account then raise insufficient_privilege; end if;
  return jsonb_build_object('owner_id',u,'health',roleap_private.catalog_health(),
    'searches',coalesce((select jsonb_agg(to_jsonb(s)-'owner_id' order by slot,name,id)
      from roleap_private.saved_searches s where owner_id=u),'[]'::jsonb));
end $$;

create function roleap_private.valid_search(f jsonb) returns boolean
language sql immutable security invoker set search_path='' as $$
  select jsonb_typeof(f)='object' and octet_length(f::text)<=4096
    and f @> '{"v":1}'::jsonb
    and f ?& array['query','place','occupation','profile','paid','mixed','order']
    and not exists(select from jsonb_each(f) where not coalesce(case
      when key='v' then value='1'::jsonb
      when key in ('query','place','occupation') then jsonb_typeof(value)='string' and length(f->>key)<=120
      when key in ('profile','paid','mixed') then jsonb_typeof(value)='boolean'
      when key='order' then f->>key in ('relevance','recent','deadline')
      when key='category' then (f->>key)::roleap_private.offer_category is not null
      when key='mode' then f->>key in ('remote','hybrid','onsite')
      when key='days' then jsonb_typeof(value)='number' and f->>key in ('1','7','30')
      when key='experience' then jsonb_typeof(value)='number' and f->>key ~ '^[0-9]{1,2}$' and (f->>key)::integer<=80
      when key='amount' then jsonb_typeof(value)='number' and f->>key ~ '^[1-9][0-9]{0,11}$'
      when key='currency' then f->>key ~ '^[A-Z]{3}$'
      when key='period' then f->>key in ('hour','day','month','year','mission')
      else false end,false))
    and (f?'amount')=(f?'period') and (f?'amount')=(f?'currency')
    and (not f?'amount' or f->'paid'='true'::jsonb)
$$;
revoke all on function roleap_private.valid_search(jsonb) from public,anon,authenticated;

create function roleap_private.write_search(expected_account uuid, payload jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare
  u uuid:=roleap_private.offer_owner();
  target uuid:=(payload->>'id')::uuid;
  revision int:=(payload->>'version')::integer;
  replacement uuid:=(payload->>'pause_id')::uuid;
  place smallint;
  prior roleap_private.saved_searches;
begin
  if u is null or u is distinct from expected_account then raise insufficient_privilege; end if;
  if target is null or revision is null or revision<0 or octet_length(payload::text)>8192
    or jsonb_typeof(payload->'version') is distinct from 'number'
    or exists(select from jsonb_object_keys(payload) k where k not in
      ('id','version','name','filters','frequency','active','pause_id','pause_version','confirmed','delete'))
    then raise invalid_parameter_value; end if;

  -- Deux activations concurrentes pour la dernière place sont sérialisées.
  perform 1 from roleap_private.accounts where id=u and state='active' for update;
  if not found then raise insufficient_privilege; end if;
  if not found then raise insufficient_privilege; end if;
  select * into prior from roleap_private.saved_searches where owner_id=u and id=target;
  if revision<>coalesce(prior.version,0) then raise sqlstate 'PT409'; end if;

  if payload?'delete' then
    if payload->'delete' is distinct from 'true'::jsonb or revision=0 or replacement is not null
      or payload->'confirmed' is distinct from 'true'::jsonb then raise invalid_parameter_value; end if;
    delete from roleap_private.saved_searches where owner_id=u and id=target;
    return;
  end if;
  if jsonb_typeof(payload->'active') is distinct from 'boolean'
    or jsonb_typeof(payload->'name') is distinct from 'string'
    or jsonb_typeof(payload->'frequency') is distinct from 'string'
    or roleap_private.valid_search(payload->'filters') is not true then raise invalid_parameter_value; end if;

  if payload->'active'='true'::jsonb then
    place:=prior.slot;
    if place is null then
      select n into place from generate_series(1,5) n where not exists(
        select from roleap_private.saved_searches where owner_id=u and slot=n) order by n limit 1;
    end if;
    if replacement is not null then
      if place is not null or replacement=target or payload->'confirmed' is distinct from 'true'::jsonb
        then raise sqlstate 'PT409'; end if;
      select slot into place from roleap_private.saved_searches where owner_id=u and id=replacement
        and version=(payload->>'pause_version')::int;
      if place is null then raise sqlstate 'PT409'; end if;
      update roleap_private.saved_searches set slot=null,version=version+1 where owner_id=u and id=replacement;
    end if;
    if place is null then raise sqlstate 'PT409'; end if;
  elsif replacement is not null then raise invalid_parameter_value;
  end if;
  insert into roleap_private.saved_searches(owner_id,id,name,filters,frequency,slot)
    values(u,target,btrim(payload->>'name'),payload->'filters',payload->>'frequency',place)
    on conflict(owner_id,id) do update set name=excluded.name,filters=excluded.filters,
      frequency=excluded.frequency,slot=excluded.slot,version=prior.version+1;
end $$;

create function public.change_my_search(expected_account uuid,payload jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
begin
  perform roleap_private.write_search(expected_account,payload);
  return public.read_my_searches(expected_account);
end $$;
revoke all on function roleap_private.catalog_health(),roleap_private.write_search(uuid,jsonb),
  public.read_my_searches(uuid),public.change_my_search(uuid,jsonb) from public,anon,authenticated;
grant execute on function roleap_private.catalog_health(),roleap_private.write_search(uuid,jsonb),
  public.read_my_searches(uuid),public.change_my_search(uuid,jsonb) to authenticated;

-- Une invocation serveur traite au plus une source autorisée et un petit lot.
-- La preuve, la cadence et l'identité officielle viennent du registre privé.
create function roleap_private.claim_source() returns jsonb
language plpgsql security definer set search_path='' as $$
declare s roleap_private.sources; ticket uuid;
begin
  -- Une tâche interrompue ne réserve pas indéfiniment sa source.
  with expired as (
    update roleap_private.collection_runs set finished_at=now(),outcome='failed',reason_code='timeout'
    where finished_at is null and started_at<=now()-interval '5 minutes' returning source_id
  ) update roleap_private.sources set fail_count=fail_count+1,
      next_run_at=now()+make_interval(mins=>cadence_min*2)
    where id in (select source_id from expired);

  select * into s from roleap_private.sources src
    where enabled and kind in ('api','feed') and next_run_at<=now()
      and allowed_from<=now() and (allowed_until is null or allowed_until>now()+interval '30 seconds')
      and not exists(select from roleap_private.collection_runs where source_id=src.id and finished_at is null)
    order by next_run_at,id limit 1 for update skip locked;
  if not found then return null; end if;
  insert into roleap_private.collection_runs(source_id,authorization_version)
    values(s.id,s.authorization_version) returning id into ticket;
  update roleap_private.sources set next_run_at=now()+make_interval(mins=>cadence_min) where id=s.id;
  return jsonb_build_object('ticket',ticket,'endpoint',s.endpoint,'cursor',s.cursor_value,
    'fields',s.allowed_fields);
end $$;

create function roleap_private.import_publication(s roleap_private.sources, p jsonb)
returns void language plpgsql security invoker set search_path='' as $$
declare
  external_id text:=p->>'external_key';
  canonical text;
  target uuid;
  publication uuid;
  link text:=p->>'url';
  due date:=(p->>'deadline')::date;
  instant timestamptz:=(p->>'deadline_at')::timestamptz;
  issued timestamptz:=(p->>'published_at')::timestamptz;
  is_primary boolean;
begin
  if jsonb_typeof(p) is distinct from 'object' or octet_length(p::text)>32768
     or not p ?& array['external_key','url','title','organization','category']
     or exists(select from jsonb_each(p) where not (key=any(s.allowed_fields))
       or key not in ('external_key','url','title','organization','category','location','country',
         'occupation','description','mode','pay','experience','amount_min','amount_max','currency',
         'period','duration','deadline','deadline_at','published_at')
       or case when key in ('amount_min','amount_max','experience')
               then jsonb_typeof(value)<>'number' or (p->>key)!~'^[0-9]+$'
               else jsonb_typeof(value)<>'string' or (p->>key)!~'[^[:space:]]' end)
     or length(external_id)>180 or length(link)>2048 or not starts_with(link,s.public_origin||'/')
     or link ~ '[[:space:][:cntrl:]\\]' or link ~ '[?#]'
     or (p->>'deadline') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
     or exists(select from jsonb_each_text(p) where key in ('deadline_at','published_at')
         and value !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]+)?Z$')
     or (instant at time zone 'Africa/Bamako')::date<>due or issued>now()
  then raise invalid_parameter_value; end if;

  select canonical_key into canonical from roleap_private.source_matches
    where source_id=s.id and external_key=external_id;
  select pub.id,pub.opportunity_id into publication,target
    from roleap_private.publication_keys k join roleap_private.publications pub on pub.id=k.publication_id
    where k.source_id=s.id and k.external_key=external_id;
  if target is null then
    insert into roleap_private.opportunities(canonical_key,title,organization_label,category_code)
      values(canonical,p->>'title',p->>'organization',p->>'category')
      on conflict(canonical_key) do update set canonical_key=excluded.canonical_key
      returning id into target;
  else
    -- Un changement de rapprochement ne déplace jamais un dossier existant.
    perform 1 from roleap_private.opportunities where id=target and canonical_key is not distinct from canonical for update;
    if not found then raise invalid_parameter_value; end if;
  end if;
  if publication is null then
    insert into roleap_private.publications(opportunity_id,source_name,public_url,is_official,
      deadline,deadline_at,published_at,checked_at)
      values(target,s.label,link,s.official,due,instant,issued,now()) returning id into publication;
    insert into roleap_private.publication_keys values(s.id,external_id,publication);
  else
    update roleap_private.publications set source_name=s.label,public_url=link,is_official=s.official,
      deadline=due,deadline_at=instant,published_at=issued,checked_at=now(),available=true where id=publication;
  end if;
  select id=publication into is_primary from roleap_private.publications where opportunity_id=target
    order by is_official desc,checked_at desc nulls last,id limit 1;
  if is_primary then
    update roleap_private.opportunities set title=p->>'title',organization_label=p->>'organization',
      category_code=p->>'category',location=p->>'location',country=p->>'country',occupation=p->>'occupation',
      description=p->>'description',remote_mode=p->>'mode',pay_state=coalesce(p->>'pay','unknown'),
      experience_min=(p->>'experience')::smallint,amount_min=(p->>'amount_min')::bigint,
      amount_max=(p->>'amount_max')::bigint,currency=p->>'currency',pay_period=p->>'period',
      duration_label=p->>'duration',published_at=issued
    where id=target;
  end if;
  -- Ne jamais effacer une échéance connue par simple absence dans un flux.
  update roleap_private.opportunities set (deadline,deadline_at)=(d.deadline,d.deadline_at) from
    (select deadline,deadline_at from roleap_private.publications
     where opportunity_id=target and (deadline is not null or deadline_at is not null)
     order by is_official desc,checked_at desc nulls last,id limit 1) d where id=target;
end $$;
revoke all on function roleap_private.import_publication(roleap_private.sources,jsonb)
  from public,anon,authenticated,service_role;

create function roleap_private.finish_source(ticket uuid, batch jsonb) returns text
language plpgsql security definer set search_path='' as $$
declare
  job roleap_private.collection_runs;
  s roleap_private.sources;
  p jsonb;
  reason text:=batch->>'error';
  n int:=0;
begin
  select * into job from roleap_private.collection_runs where id=ticket for update;
  if not found then raise invalid_parameter_value; end if;
  if job.finished_at is not null then return job.outcome; end if;
  select * into strict s from roleap_private.sources where id=job.source_id for update;
  if not s.enabled or s.authorization_version<>job.authorization_version
    or s.allowed_from>now() or s.allowed_until<=now() then
    update roleap_private.collection_runs set outcome='cancelled',finished_at=now() where id=ticket;
    return 'cancelled';
  end if;
  if job.started_at<=now()-interval '5 minutes' then reason:='timeout';
  elsif reason is not null then
    if reason not in ('unavailable','timeout','invalid','forbidden') then reason:='invalid'; end if;
  else
    -- Une ligne invalide annule le lot entier et laisse le curseur intact.
    begin
      if jsonb_typeof(batch->'items') is distinct from 'array' or jsonb_array_length(batch->'items')>50
        or octet_length(batch::text)>1048576 or length(batch->>'cursor')>512
        or jsonb_typeof(batch->'cursor') not in ('string','null')
        or exists(select from jsonb_array_elements(batch->'items') t group by t->>'external_key' having count(*)>1)
        then raise invalid_parameter_value; end if;
      n:=jsonb_array_length(batch->'items');
      for p in select value from jsonb_array_elements(batch->'items') loop
        perform roleap_private.import_publication(s,p);
      end loop;
    exception when data_exception or integrity_constraint_violation then reason:='invalid';
    end;
  end if;
  if reason is not null then
    update roleap_private.collection_runs set outcome='failed',finished_at=now(),reason_code=reason,
      received_count=n where id=ticket;
    update roleap_private.sources set fail_count=fail_count+1,
      next_run_at=now()+make_interval(mins=>cadence_min*(1 << least(fail_count+1,4))) where id=s.id;
    return 'failed';
  end if;
  update roleap_private.collection_runs set outcome='success',finished_at=now(),received_count=n,upserts=n where id=ticket;
  update roleap_private.sources set fail_count=0,last_success_at=now(),cursor_value=batch->>'cursor',
    next_run_at=now()+make_interval(mins=>cadence_min) where id=s.id;
  return 'success';
end $$;

create function public.claim_collection() returns jsonb language sql security invoker set search_path='' as $$
  select roleap_private.claim_source()
$$;
create function public.finish_collection(ticket uuid,batch jsonb) returns text
language sql security invoker set search_path='' as $$
  select roleap_private.finish_source(ticket,batch)
$$;
revoke all on function roleap_private.claim_source(),roleap_private.finish_source(uuid,jsonb),
 public.claim_collection(),public.finish_collection(uuid,jsonb) from public,anon,authenticated;
grant usage on schema roleap_private to service_role;
grant execute on function roleap_private.claim_source(),roleap_private.finish_source(uuid,jsonb),
 public.claim_collection(),public.finish_collection(uuid,jsonb) to service_role;
commit;
