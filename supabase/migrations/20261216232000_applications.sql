-- Étape 4 · Une seule exécution après le profil et les opportunités.
-- Les dossiers, événements et reçus sont privés. Aucun envoi externe.
begin;

create domain roleap_private.application_status as text check (value in (
 'planned','preparing','ready','partial','sent','received','review','shortlisted',
 'test','interview','waiting','silent','proposal','accepted','declined','rejected',
 'abandoned','withdrawn','cancelled'));

-- Une date incomplète conserve sa précision. NULL signifie « inconnue ».
create function roleap_private.first_day(d text) returns date
language plpgsql immutable strict security invoker set search_path='' as $$
begin
  if d !~ '^(19|20|21)[0-9]{2}(-[0-9]{2}(-[0-9]{2})?)?$' then raise invalid_parameter_value; end if;
  return (d || substring('2000-01-01' from length(d)+1))::date;
end $$;
revoke all on function roleap_private.first_day(text) from public,anon,authenticated;

create table roleap_private.applications (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references roleap_private.accounts on delete cascade,
 opportunity_id uuid references roleap_private.opportunities,
 personal_offer_id uuid, previous_attempt_id uuid, goal_id uuid,
 title text not null check (title ~ '[^[:space:]]' and length(title)<=180),
 organization_label text check (length(organization_label)<=160),
 category_code roleap_private.offer_category,
 origin text not null check (origin in ('personal','catalog','manual','history')),
 status_code roleap_private.application_status not null,
 prepared_at timestamptz, sent_confirmed boolean not null default false, sent_date text,
 archived_at timestamptz, followup_delay_days int check (followup_delay_days between 1 and 3650),
 next_action text check (length(next_action)<=240), action_date date,
 version int not null default 1, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 check (num_nonnulls(opportunity_id,personal_offer_id)<=1),
 check (sent_confirmed or sent_date is null),
 unique(owner_id,id),
 foreign key(owner_id,personal_offer_id) references roleap_private.personal_offers(owner_id,id),
 foreign key(owner_id,previous_attempt_id) references roleap_private.applications(owner_id,id),
 foreign key(owner_id,goal_id) references roleap_private.goals(owner_id,id)
);
create index applications_recent on roleap_private.applications(owner_id,created_at desc,id desc);
create index applications_status on roleap_private.applications(owner_id,status_code,updated_at desc);
create index linked_catalog on roleap_private.applications(opportunity_id,owner_id) where opportunity_id is not null;
create index linked_personal on roleap_private.applications(personal_offer_id,owner_id) where personal_offer_id is not null;
create unique index one_preparation on roleap_private.applications
 (owner_id,(personal_offer_id is not null),coalesce(personal_offer_id,opportunity_id))
 where archived_at is null and status_code in ('planned','preparing','ready','partial');

create table roleap_private.application_steps (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null, application_id uuid not null,
 channel text not null check (channel in ('email','whatsapp','form','portal','contest','referral','physical','other')),
 label text not null check (label ~ '[^[:space:]]' and length(label)<=180),
 required boolean not null, position int not null, deadline date,
 state text not null default 'pending' check (state in ('pending','verify','confirmed')),
 confirmed_date text, note text check (length(note)<=1000),
 check (state='confirmed' or confirmed_date is null),
 unique(owner_id,application_id,id), unique(owner_id,application_id,position),
 foreign key(owner_id,application_id) references roleap_private.applications(owner_id,id) on delete cascade
);
create table roleap_private.application_items (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null, application_id uuid not null,
 kind text not null check (kind in ('condition','document','instruction')),
 label text not null check (label ~ '[^[:space:]]'),
 necessity text not null check (necessity in ('required','optional','uncertain')),
 stage text not null default 'deposit' check (stage in ('deposit','later')),
 ready boolean not null default false, source_quote text,
 foreign key(owner_id,application_id) references roleap_private.applications(owner_id,id) on delete cascade
);
create index items_by_application on roleap_private.application_items(owner_id,application_id);
create table roleap_private.application_events (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null, application_id uuid not null,
 operation_id uuid not null, revision int not null,
 event_kind text not null, event_ref uuid not null, correction_of uuid, step_id uuid,
 old_status roleap_private.application_status, new_status roleap_private.application_status not null,
 occurrence_date text, appointment_at timestamptz, respond_by date,
 source text not null check (length(source) between 1 and 120),
 note text check (length(note)<=1000), recorded_at timestamptz not null default now(),
 unique(owner_id,application_id,id), unique(owner_id,application_id,revision),
 foreign key(owner_id,application_id) references roleap_private.applications(owner_id,id) on delete cascade,
 foreign key(owner_id,application_id,step_id) references roleap_private.application_steps(owner_id,application_id,id),
 foreign key(owner_id,application_id,correction_of) references roleap_private.application_events(owner_id,application_id,id)
);
create table roleap_private.operation_receipts (
 owner_id uuid not null, operation_id uuid not null, application_id uuid not null,
 fingerprint bytea not null, created_at timestamptz not null default now(),
 primary key(owner_id,operation_id),
 foreign key(owner_id,application_id) references roleap_private.applications(owner_id,id) on delete cascade
);
create index application_receipts on roleap_private.operation_receipts(owner_id,application_id);

alter table roleap_private.applications enable row level security;
alter table roleap_private.application_steps enable row level security;
alter table roleap_private.application_items enable row level security;
alter table roleap_private.application_events enable row level security;
alter table roleap_private.operation_receipts enable row level security;
revoke all on roleap_private.applications, roleap_private.application_steps, roleap_private.application_items,
 roleap_private.application_events, roleap_private.operation_receipts from public,anon,authenticated;
grant select on roleap_private.applications, roleap_private.application_steps, roleap_private.application_items,
 roleap_private.application_events to authenticated;
create policy my_applications on roleap_private.applications for select to authenticated
 using (owner_id=(select roleap_private.offer_owner()));
create policy my_steps on roleap_private.application_steps for select to authenticated
 using (owner_id=(select roleap_private.offer_owner()));
create policy my_items on roleap_private.application_items for select to authenticated
 using (owner_id=(select roleap_private.offer_owner()));
create policy my_events on roleap_private.application_events for select to authenticated
 using (owner_id=(select roleap_private.offer_owner()));
-- Les reçus ne sont consultés que par la transaction d'écriture.

alter policy visible_catalog on roleap_private.opportunities using (
 (select roleap_private.offer_owner()) is not null and state<>'suspended' and (
 (state='open' and not roleap_private.has_ended(deadline,deadline_at))
 or id in (select opportunity_id from roleap_private.favorites where opportunity_id is not null)
 or id in (select opportunity_id from roleap_private.applications where opportunity_id is not null)));
alter policy my_additions on roleap_private.personal_offers using (
 owner_id=(select roleap_private.offer_owner()) and (
 not roleap_private.has_ended(deadline,null)
 or id in (select personal_offer_id from roleap_private.favorites where personal_offer_id is not null)
 or id in (select personal_offer_id from roleap_private.applications where personal_offer_id is not null)));

-- Étendre les trois opérations de l'étape 3 sans changer leurs signatures.
create or replace function roleap_private.persist_offer(expected_account uuid, payload jsonb)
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
       and not exists (select from roleap_private.applications where owner_id=uid and personal_offer_id=target)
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
create or replace function roleap_private.mark_offer(expected_account uuid,target uuid,personal boolean,wanted boolean,accept_loss boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := roleap_private.offer_owner();
  ended boolean;
  linked boolean;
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
  select exists(select from roleap_private.applications where owner_id=uid
    and (case when personal then personal_offer_id else opportunity_id end)=target) into linked;
  if wanted then
    if not ended or linked then
      insert into roleap_private.favorites(owner_id,personal_offer_id,opportunity_id)
      values(uid,case when personal then target end,case when not personal then target end)
      on conflict do nothing;
    end if;
    select created_at into bookmark from roleap_private.favorites where owner_id=uid
      and (case when personal then personal_offer_id else opportunity_id end)=target;
    if bookmark is null then raise sqlstate 'PT409'; end if;
  else
    -- L'offre a pu se clôturer après l'ouverture du panneau de confirmation.
    if ended and not linked and accept_loss is not true then raise sqlstate 'PT409'; end if;
    delete from roleap_private.favorites where owner_id=uid
      and (case when personal then personal_offer_id else opportunity_id end)=target;
    if ended and not found then raise sqlstate 'PT409'; end if;
    if ended and not linked and personal then
      delete from roleap_private.personal_offers where id=target and owner_id=uid;
    elsif ended and not linked then
      delete from roleap_private.opportunities where id=target
        and not exists (select from roleap_private.favorites where opportunity_id=target)
        and not exists (select from roleap_private.applications where opportunity_id=target);
    end if;
  end if;
  return jsonb_build_object('owner_id',uid,'favorite_at',bookmark,'removed',ended and not linked and not wanted);
end $$;

-- Entretien réservé à la base. La visibilité est coupée par RLS dès
-- l'échéance, même sans planificateur. Aucun service à activer ici.
create or replace function roleap_private.purge_expired_offers() returns void
language sql security invoker set search_path = '' as $$
  delete from roleap_private.personal_offers p where roleap_private.has_ended(p.deadline,null)
    and not exists(select from roleap_private.favorites f where f.personal_offer_id=p.id and f.owner_id=p.owner_id)
    and not exists(select from roleap_private.applications a where a.personal_offer_id=p.id);
  delete from roleap_private.opportunities o
    where (o.state='closed' or (o.state='open' and roleap_private.has_ended(o.deadline,o.deadline_at)))
      and not exists(select from roleap_private.favorites f where f.opportunity_id=o.id)
      and not exists(select from roleap_private.applications a where a.opportunity_id=o.id);
$$;
revoke all on function roleap_private.purge_expired_offers() from public,anon,authenticated;


-- Commencer ou reprendre. La cible est relue sous verrou, y compris quand
-- l'offre a expiré entre la lecture et la première action de préparation.
create function roleap_private.begin_application(u uuid, p jsonb)
returns uuid language plpgsql security invoker set search_path='' as $$
declare
  catalog uuid := (p->>'opportunity_id')::uuid;
  personal uuid := (p->>'personal_offer_id')::uuid;
  previous uuid := (p->>'previous_attempt_id')::uuid;
  name text := nullif(btrim(p->>'title'),'');
  org text := nullif(btrim(p->>'organization_label'),'');
  category text := p->>'category_code';
  starting text := coalesce(p->>'initial','preparing');
  historical boolean := starting in ('sent','partial');
  ended boolean;
  target uuid;
  known uuid;
begin
  if num_nonnulls(personal,catalog)>1 or starting not in ('preparing','partial','sent')
    or (historical and (p->'declared') is distinct from 'true'::jsonb)
    or (not historical and p->>'date' is not null) then raise invalid_parameter_value; end if;
  if previous is not null and not exists (select from roleap_private.applications
      where owner_id=u and id=previous) then raise insufficient_privilege; end if;
  if personal is not null then
    select title,organization_label,category_code,roleap_private.has_ended(deadline,null)
      into name,org,category,ended from roleap_private.personal_offers
      where owner_id=u and id=personal for update;
  elsif catalog is not null then
    select title,organization_label,category_code,state='closed' or roleap_private.has_ended(deadline,deadline_at)
      into name,org,category,ended from roleap_private.opportunities
      where id=catalog and state<>'suspended' for update;
  end if;
  if coalesce(personal,catalog) is not null then
    select id into known from roleap_private.applications where owner_id=u
      and (personal_offer_id=personal or opportunity_id=catalog)
      order by (archived_at is null and status_code in ('planned','preparing','ready','partial')) desc,
        created_at desc,id desc limit 1;
    if ended is null or (ended and known is null and not exists (
      select from roleap_private.favorites where owner_id=u
        and (personal_offer_id=personal or opportunity_id=catalog)))
    then raise sqlstate 'PT409'; end if;
    if known is not null and previous is null then
      if historical then raise sqlstate 'PT409'; end if;
      return known;
    end if;
    if known is not null and (known<>previous or exists(select from roleap_private.applications
        where owner_id=u and id=known and archived_at is null
          and status_code in ('planned','preparing','ready','partial')))
    then raise sqlstate 'PT409'; end if;
    if ended and not historical then raise invalid_parameter_value; end if;
  end if;

  insert into roleap_private.applications(owner_id,opportunity_id,personal_offer_id,
    previous_attempt_id,title,organization_label,category_code,goal_id,origin,status_code,prepared_at)
  values(u,catalog,personal,previous,coalesce(name,org),org,category,
    (select id from roleap_private.goals where owner_id=u and category_code=category and archived_at is null),
    case when personal is not null then 'personal' when catalog is not null then 'catalog'
      when historical then 'history' else 'manual' end, 'preparing',
    case when not historical then now() end)
  returning id into target;
  insert into roleap_private.application_items(owner_id,application_id,kind,label,necessity,source_quote)
    select u,target,kind,label,necessity,source_quote from roleap_private.requirements where opportunity_id=catalog;
  if historical then
    insert into roleap_private.application_steps(owner_id,application_id,position,channel,label,required,state,confirmed_date,note)
      values(u,target,1,coalesce(p->>'channel','other'),'Dépôt déjà effectué',true,'confirmed',p->>'date',p->>'note');
    if starting='partial' then
      insert into roleap_private.application_steps(owner_id,application_id,position,channel,label,required)
        values(u,target,2,'other','Démarche restante à préciser',true);
    end if;
  end if;
  return target;
end $$;
revoke all on function roleap_private.begin_application(uuid,jsonb) from public,anon,authenticated;

-- Seules les obligations comptent. Pour deux périodes qui se chevauchent,
-- conserver la précision commune sans inventer le jour du dernier dépôt.
create function roleap_private.transmission(u uuid, target uuid)
returns table(complete boolean, started boolean, actual_date text)
language sql stable security invoker set search_path='' as $$
  with dates as (
    select state,confirmed_date,roleap_private.first_day(confirmed_date) as lower_day
    from roleap_private.application_steps where owner_id=u and application_id=target and required
  ), total as (
    select count(*)>0 and bool_and(state='confirmed') as done,
      coalesce(bool_or(state='confirmed'),false) as part,
      bool_and(confirmed_date is not null) as dated,
      max(lower_day) as earliest,
      max(lower_day + case length(confirmed_date) when 4 then interval '1 year'
        when 7 then interval '1 month' else interval '1 day' end - interval '1 day')::date as latest
    from dates
  )
  select done,part, case when done and dated then
    case when earliest=latest then to_char(latest,'YYYY-MM-DD')
         when date_trunc('month',earliest)=date_trunc('month',latest) then to_char(latest,'YYYY-MM')
         else to_char(latest,'YYYY') end end
  from total
$$;
revoke all on function roleap_private.transmission(uuid,uuid) from public,anon,authenticated;

create function roleap_private.apply_change(expected_account uuid, operation uuid, payload jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare
  u uuid := roleap_private.offer_owner();
  p jsonb := payload;
  action text := p->>'action';
  target uuid := (p->>'id')::uuid;
  child uuid := (p->>'child')::uuid;
  correction uuid := (p->>'correction_of')::uuid;
  d text := p->>'date';
  fingerprint_value bytea := sha256(convert_to(p::text,'UTF8'));
  receipt roleap_private.operation_receipts;
  a roleap_private.applications;
  s roleap_private.application_steps;
  e roleap_private.application_events;
  ref uuid := gen_random_uuid();
  prior text;
  status text;
  event_note text := nullif(btrim(p->>'note'),'');
  source_label text := coalesce(nullif(btrim(p->>'source'),''),'Saisie manuelle');
  appointment timestamptz;
  response_date date;
  tx record;
begin
  if u is null or u is distinct from expected_account then raise insufficient_privilege; end if;
  if operation is null or jsonb_typeof(p) is distinct from 'object' or octet_length(p::text)>32768
     or action is null or (action='create')<>(target is null)
     or (correction is not null and action<>'status')
     or exists(select from jsonb_each_text(p) where key in ('deadline','respond_by','action_date')
       and value !~ '^(19|20|21)[0-9]{2}-[0-9]{2}-[0-9]{2}$')
     or exists(select from jsonb_each(p) where value<>'null'::jsonb and jsonb_typeof(value)<>
       case when key in ('declared','ready','archived','required') then 'boolean'
            when key in ('version','delay') then 'number' else 'string' end)
     or exists(select from jsonb_each(p) where jsonb_typeof(value) in ('object','array')
       or key not in ('action','id','child','version','opportunity_id','personal_offer_id',
        'previous_attempt_id','title','organization_label','category_code','initial','declared',
        'date','channel','label','required','deadline','note','kind','stage','necessity','ready',
        'status','source','appointment_at','respond_by','correction_of','archived','delay',
        'next_action','action_date'))
  then raise invalid_parameter_value; end if;
  -- Sérialiser les créations et les rejeux du même compte, jamais les comptes entre eux.
  perform 1 from roleap_private.accounts where id=u and state='active' for update;
  if not found then raise insufficient_privilege; end if;
  select * into receipt from roleap_private.operation_receipts where owner_id=u and operation_id=operation;
  if found then
    if fingerprint_value<>receipt.fingerprint then raise sqlstate 'PT409'; end if;
    return receipt.application_id;
  end if;
  if roleap_private.first_day(d)>(now() at time zone 'Africa/Bamako')::date then raise invalid_parameter_value; end if;
  if action='create' then
    target:=roleap_private.begin_application(u,p);
    if exists(select from roleap_private.application_events where owner_id=u and application_id=target) then
      insert into roleap_private.operation_receipts(owner_id,operation_id,application_id,fingerprint)
        values(u,operation,target,fingerprint_value);
      return target;
    end if;
  end if;
  select * into a from roleap_private.applications where owner_id=u and id=target for update;
  if not found or (action<>'create' and a.version is distinct from (p->>'version')::int)
    or (a.archived_at is not null and action<>'archive') then raise sqlstate 'PT409'; end if;
  prior:=case when action<>'create' then a.status_code end;
  status:=a.status_code;
  case action
    when 'create' then
      select * into s from roleap_private.application_steps where owner_id=u and application_id=target and position=1;
    when 'edit' then
      a.title:=coalesce(nullif(btrim(p->>'title'),''),nullif(btrim(p->>'organization_label'),''));
      a.organization_label:=nullif(btrim(p->>'organization_label'),'');
      a.category_code:=p->>'category_code';
      if a.category_code is distinct from (select category_code from roleap_private.applications where id=target) then
        select id into a.goal_id from roleap_private.goals where owner_id=u and category_code=a.category_code and archived_at is null;
      end if;
    when 'followup' then
      a.followup_delay_days:=(p->>'delay')::int;
      a.next_action:=nullif(btrim(p->>'next_action'),'');
      a.action_date:=(p->>'action_date')::date;
    when 'archive' then
      if jsonb_typeof(p->'archived') is distinct from 'boolean' then raise invalid_parameter_value; end if;
      a.archived_at:=case when (p->>'archived')::boolean then now() end;
      if a.archived_at is null then action:='restore'; end if;
    when 'item' then
      if length(p->>'label')>240 or jsonb_typeof(p->'ready') is distinct from 'boolean' then raise invalid_parameter_value; end if;
      if child is null then
        insert into roleap_private.application_items(owner_id,application_id,kind,label,necessity,stage,ready)
          values(u,target,p->>'kind',btrim(p->>'label'),p->>'necessity',p->>'stage',(p->>'ready')::boolean);
      else
        update roleap_private.application_items set kind=p->>'kind',label=btrim(p->>'label'),
          necessity=p->>'necessity',stage=p->>'stage',ready=(p->>'ready')::boolean
          where owner_id=u and application_id=target and id=child;
        if not found then raise sqlstate 'PT409'; end if;
      end if;
      event_note:=p->>'label';
    when 'step' then
      if jsonb_typeof(p->'required') is distinct from 'boolean' then raise invalid_parameter_value; end if;
      if child is null then
        insert into roleap_private.application_steps(owner_id,application_id,channel,label,required,deadline,note,position)
          values(u,target,p->>'channel',btrim(p->>'label'),(p->>'required')::boolean,(p->>'deadline')::date,event_note,
            (select coalesce(max(position),0)+1 from roleap_private.application_steps where owner_id=u and application_id=target))
          returning * into s;
      else
        update roleap_private.application_steps set channel=p->>'channel',label=btrim(p->>'label'),
          required=(p->>'required')::boolean,deadline=(p->>'deadline')::date,note=event_note
          where owner_id=u and application_id=target and id=child and state<>'confirmed' returning * into s;
        if not found then raise sqlstate 'PT409'; end if;
      end if;
      event_note:=s.label;
    when 'confirm','undo','verify' then
      select * into s from roleap_private.application_steps where owner_id=u and application_id=target and id=child;
      if not found or (action='undo' and s.state<>'confirmed') or (action='verify' and s.state='confirmed')
        then raise sqlstate 'PT409'; end if;
      if action='confirm' and p->'declared' is distinct from 'true'::jsonb then raise invalid_parameter_value; end if;
      if action='confirm' and s.state='confirmed' and d is not distinct from s.confirmed_date
         and (not (p?'note') or event_note is not distinct from s.note) then
        -- Une confirmation inchangée n'est ni un nouveau dépôt ni une correction.
        insert into roleap_private.operation_receipts(owner_id,operation_id,application_id,fingerprint)
          values(u,operation,target,fingerprint_value);
        return target;
      end if;
      if s.state='confirmed' then
        select id,event_ref into correction,ref from roleap_private.application_events where owner_id=u
          and application_id=target and step_id=child and event_kind in ('create','confirm') order by revision desc limit 1;
      end if;
      update roleap_private.application_steps set
        state=case action when 'confirm' then 'confirmed' when 'undo' then 'pending' else 'verify' end,
        confirmed_date=case when action='confirm' then d end,
        note=case when p?'note' then event_note else note end
        where owner_id=u and application_id=target and id=child;
    when 'status' then
      status:=p->>'status';
      if status is null or status in ('sent','partial')
        or (status in ('preparing','ready','planned','abandoned') and a.sent_confirmed)
        or (status not in ('preparing','ready','planned','abandoned','cancelled') and not a.sent_confirmed)
        or (status in ('accepted','declined','silent') and p->'declared' is distinct from 'true'::jsonb)
        then raise invalid_parameter_value; end if;
      if status in ('test','interview') then
        if p->>'appointment_at' is not null and (p->>'appointment_at') !~ '^(19|20|21)[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?Z$'
          then raise invalid_parameter_value; end if;
        appointment:=(p->>'appointment_at')::timestamptz;
      elsif status='proposal' then response_date:=(p->>'respond_by')::date; end if;
      if correction is not null then
        select * into e from roleap_private.application_events where owner_id=u and application_id=target
          and id=correction and event_kind='status';
        if not found or exists(select from roleap_private.application_events where owner_id=u
          and application_id=target and correction_of=correction) then raise sqlstate 'PT409'; end if;
        ref:=e.event_ref;
      end if;
    else raise invalid_parameter_value;
  end case;

  select * into tx from roleap_private.transmission(u,target);
  -- Changer la liste ne doit jamais déclarer implicitement un dépôt.
  if action='step' and tx.complete<>a.sent_confirmed and p->'declared' is distinct from 'true'::jsonb
    then raise invalid_parameter_value; end if;
  if action in ('create','step','confirm','undo','verify')
      and (action='create' or s.required or a.sent_confirmed<>tx.complete
           or (prior='partial' and not tx.started)) then
    if tx.complete and not a.sent_confirmed then status:='sent';
    elsif not tx.complete and (tx.started or a.sent_confirmed or prior='partial') then
      status:=case when tx.started then 'partial' else 'preparing' end;
    end if;
  elsif action='status' and tx.started and not tx.complete and status in ('planned','preparing','ready')
    then status:='partial';
  end if;

  -- Une correction d'un ancien entretien ne remplace pas la décision ultérieure.
  insert into roleap_private.application_events(owner_id,application_id,operation_id,revision,event_kind,
    event_ref,correction_of,step_id,old_status,new_status,occurrence_date,appointment_at,respond_by,source,note)
  values(u,target,operation,case when action='create' then 1 else a.version+1 end,action,
    ref,correction,s.id,prior,status,d,appointment,response_date,source_label,event_note);
  if action='status' and correction is not null and exists(
    select from roleap_private.application_events later
    where later.owner_id=u and later.application_id=target and later.correction_of is null
      and (later.event_kind='status' or later.new_status is distinct from later.old_status)
      and later.revision>(select min(revision) from roleap_private.application_events
        where owner_id=u and application_id=target and event_ref=ref))
  then status:=prior; end if;
  update roleap_private.applications set status_code=status,
    sent_confirmed=tx.complete, sent_date=tx.actual_date,
    title=a.title,organization_label=a.organization_label,category_code=a.category_code,goal_id=a.goal_id,
    archived_at=a.archived_at,followup_delay_days=a.followup_delay_days,next_action=a.next_action,
    action_date=a.action_date,updated_at=now(),version=case when action='create' then 1 else a.version+1 end
    where owner_id=u and id=target;
  insert into roleap_private.operation_receipts(owner_id,operation_id,application_id,fingerprint)
    values(u,operation,target,fingerprint_value);
  return target;
end $$;
revoke all on function roleap_private.apply_change(uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function roleap_private.apply_change(uuid,uuid,jsonb) to authenticated;

-- La lecture s'exécute avec les politiques du candidat, même après une écriture.
create function roleap_private.application_data(a roleap_private.applications)
returns jsonb language sql stable security invoker set search_path='' as $$
  select (to_jsonb(a)-'owner_id') || jsonb_build_object(
    'steps',coalesce((select jsonb_agg(to_jsonb(s)-'owner_id'-'application_id' order by position)
      from roleap_private.application_steps s where s.owner_id=a.owner_id and s.application_id=a.id),'[]'::jsonb),
    'items',coalesce((select jsonb_agg(to_jsonb(i)-'owner_id'-'application_id' order by kind,label,id)
      from roleap_private.application_items i where i.owner_id=a.owner_id and i.application_id=a.id),'[]'::jsonb),
    'events',coalesce((select jsonb_agg(to_jsonb(e)-'owner_id'-'application_id'-'operation_id' order by revision desc)
      from roleap_private.application_events e where e.owner_id=a.owner_id and e.application_id=a.id),'[]'::jsonb))
$$;
revoke all on function roleap_private.application_data(roleap_private.applications) from public,anon,authenticated;
grant execute on function roleap_private.application_data(roleap_private.applications) to authenticated;

create function public.read_my_applications(expected_account uuid,before_time timestamptz default null,
  before_id uuid default null) returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare
  u uuid:=roleap_private.offer_owner();
  page jsonb;
begin
  if u is null or u is distinct from expected_account then raise insufficient_privilege; end if;
  if (before_time is null)<>(before_id is null) then raise invalid_parameter_value; end if;
  select coalesce(jsonb_agg(roleap_private.application_data(t.a)
    order by (t.a).created_at desc,(t.a).id desc),'[]'::jsonb) into page
  from (select a from roleap_private.applications a where a.owner_id=u
    and (before_time is null or (a.created_at,a.id)<(before_time,before_id))
    order by a.created_at desc,a.id desc limit 30) t;
  return jsonb_build_object('owner_id',u,'applications',page,'more',jsonb_array_length(page)=30);
end $$;
create function public.change_my_application(expected_account uuid,operation uuid,payload jsonb)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare target uuid; result jsonb;
begin
  target:=roleap_private.apply_change(expected_account,operation,payload);
  select roleap_private.application_data(a) into strict result from roleap_private.applications a
    where a.owner_id=expected_account and a.id=target;
  return jsonb_build_object('owner_id',expected_account,'application',result);
end $$;
revoke all on function public.read_my_applications(uuid,timestamptz,uuid),
 public.change_my_application(uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.read_my_applications(uuid,timestamptz,uuid),
 public.change_my_application(uuid,uuid,jsonb) to authenticated;
commit;
