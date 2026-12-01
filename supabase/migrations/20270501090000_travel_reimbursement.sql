-- Reseersättning (product owner, 2026-11-30): every user keeps a journal of
-- their own trips to trainings, matches and meetings and sends it to the
-- club, which approves and pays.
--
--   own          a trip is written, changed, deleted and sent only by the
--                person's own account (person_account_links). Nobody writes
--                for anyone else, guardians and administrators included;
--   measured     in travel time and/or kilometres, one way, doubled for a
--                return trip;
--   suggested    the person's activities (their teams' events, last 60 days)
--                are offered with a saved standard trip, one tap each;
--   sent         the person picks trips and sends them as a claim. The club's
--                rates (kr per mil, kr per hour) give the amount, which is
--                kept on the claim. A sent trip is locked; a withdrawn or
--                rejected claim frees its trips again;
--   club         the treasurer (economy.approve or economy.manage) or a club
--                administrator approves or rejects, and marks approved claims
--                paid. Never their own claim. The club turns the reporting on
--                and sets the rates (economy.manage or club administrator);
--   kept         approved and paid claims with their trips are bookkeeping
--                and stay when the person is erased (the payee's name is
--                kept on the claim). Open trips, sent and rejected claims and
--                the standard trip go with the person;
--   package      part of the paid package Styrelse & ekonomi (entitlement
--                module.economy, with Ekonomi and Kontrakt). Without it
--                nothing is read or written; after it has ended (read-only)
--                everything is read but nothing changes.

-- The club's access to the package Styrelse & ekonomi: 'write', 'read_only'
-- after it ended, or 'none'.
create function internal.board_economy_access(target_club_id uuid)
returns text language sql stable security definer set search_path='' as $$
 select internal.club_module_access(target_club_id,'module.economy')
$$;

create function internal.require_board_economy(target_club_id uuid,edit boolean)
returns void language plpgsql stable security definer set search_path='' as $$
declare access text:=internal.board_economy_access(target_club_id);
begin
 if access='none' or (edit and access<>'write') then
  raise insufficient_privilege using message=case when access='none' then 'package_missing' else 'package_read_only' end;
 end if;
end$$;

-- What the app shows in the menu: the club's paid packages.
create function internal.get_club_packages_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 if not internal.actor_has_club_access(target_club_id) then raise insufficient_privilege using message='not_found'; end if;
 return jsonb_build_object('board_economy',internal.board_economy_access(target_club_id));
end$$;

create table core.travel_settings(
 club_id uuid primary key references core.clubs(id),
 enabled boolean not null default false,
 per_mil integer not null default 0 check(per_mil between 0 and 1000),
 per_hour integer not null default 0 check(per_hour between 0 and 2000),
 instructions text not null default '' check(length(instructions)<=1000),
 updated_by uuid,
 updated_at timestamptz not null default now()
);
alter table core.travel_settings enable row level security;
revoke all on core.travel_settings from public,anon,authenticated;

create table core.travel_defaults(
 club_person_id uuid primary key references core.club_people(id) on delete cascade,
 club_id uuid not null,
 minutes integer check(minutes between 1 and 1440),
 km numeric(6,1) check(km between 0.1 and 5000),
 round_trip boolean not null default true,
 updated_at timestamptz not null default now()
);
alter table core.travel_defaults enable row level security;
revoke all on core.travel_defaults from public,anon,authenticated;

create table core.travel_claims(
 id uuid primary key,
 club_id uuid not null references core.clubs(id),
 club_person_id uuid references core.club_people(id) on delete set null,
 payee_name text not null,
 first_day date not null,
 last_day date not null,
 trip_count integer not null check(trip_count>0),
 total_minutes integer not null default 0,
 total_km numeric(8,1) not null default 0,
 per_mil integer not null,
 per_hour integer not null,
 amount integer not null check(amount>=0),
 note text not null default '' check(length(note)<=500),
 state text not null default 'submitted' check(state in('submitted','approved','rejected','paid')),
 submitted_by uuid,
 submitted_at timestamptz not null default now(),
 decided_by uuid,
 decided_at timestamptz,
 reject_reason text check(length(reject_reason)<=500),
 paid_by uuid,
 paid_at timestamptz
);
create index travel_claims_club on core.travel_claims(club_id,state,submitted_at desc);
create index travel_claims_person on core.travel_claims(club_person_id,submitted_at desc);
alter table core.travel_claims enable row level security;
revoke all on core.travel_claims from public,anon,authenticated;

create table core.travel_trips(
 id uuid primary key,
 club_id uuid not null references core.clubs(id),
 club_person_id uuid not null references core.club_people(id) on delete cascade,
 event_id uuid references core.events(id) on delete set null,
 trip_on date not null,
 purpose text not null check(length(btrim(purpose)) between 1 and 160),
 minutes integer check(minutes between 1 and 1440),
 km numeric(6,1) check(km between 0.1 and 5000),
 round_trip boolean not null default true,
 note text not null default '' check(length(note)<=500),
 claim_id uuid references core.travel_claims(id) on delete set null,
 created_by uuid not null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 revision bigint not null default 1 check(revision>0),
 check(minutes is not null or km is not null)
);
create unique index travel_trips_event on core.travel_trips(club_person_id,event_id) where event_id is not null;
create index travel_trips_person on core.travel_trips(club_person_id,trip_on desc);
create index travel_trips_claim on core.travel_trips(claim_id) where claim_id is not null;
alter table core.travel_trips enable row level security;
revoke all on core.travel_trips from public,anon,authenticated;

-- The signed-in account's own person in the club; nobody else's.
create function internal.travel_person(target_club_id uuid,edit boolean)
returns uuid language plpgsql stable security definer set search_path='' as $$
declare person uuid;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 perform internal.require_board_economy(target_club_id,edit);
 select link.club_person_id into person from core.person_account_links link
 join core.club_people p on p.id=link.club_person_id and p.club_id=target_club_id
 where link.profile_id=auth.uid() and link.club_id=target_club_id and link.state='active'
 order by link.created_at limit 1;
 if person is null then raise insufficient_privilege using message='no_person'; end if;
 return person;
end$$;

-- Approves, rejects and pays the club's claims.
create function internal.travel_approver(target_club_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and (internal.actor_has_capability(target_club_id,null,'economy.approve')
  or internal.actor_has_capability(target_club_id,null,'economy.manage')
  or internal.actor_manages_club(target_club_id))
$$;

-- Turns the reporting on and sets the rates.
create function internal.travel_settings_manager(target_club_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and (internal.actor_has_capability(target_club_id,null,'economy.manage')
  or internal.actor_manages_club(target_club_id))
$$;

create function internal.travel_amount(total_minutes integer,total_km numeric,per_mil integer,per_hour integer)
returns integer language sql immutable set search_path='' as $$
 select round(coalesce(total_km,0)*per_mil/10.0+coalesce(total_minutes,0)*per_hour/60.0)::integer
$$;

create function internal.travel_settings_json(target_club_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('enabled',coalesce(s.enabled,false),'per_mil',coalesce(s.per_mil,0),
  'per_hour',coalesce(s.per_hour,0),'instructions',coalesce(s.instructions,''))
 from (select 1) one left join core.travel_settings s on s.club_id=target_club_id
$$;

create function internal.travel_trip_json(trip core.travel_trips)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',trip.id,'event_id',trip.event_id,'trip_on',trip.trip_on,'purpose',trip.purpose,
  'event_type',(select e.event_type from core.events e where e.id=trip.event_id),
  'minutes',trip.minutes,'km',trip.km,'round_trip',trip.round_trip,'note',trip.note,
  'claim_id',trip.claim_id,'revision',trip.revision)
$$;

create function internal.travel_claim_json(claim core.travel_claims)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',claim.id,'person_id',claim.club_person_id,
  'name',coalesce((select p.display_name from core.club_people p where p.id=claim.club_person_id
   and p.provenance is distinct from 'anonymized'),claim.payee_name),
  'first_day',claim.first_day,'last_day',claim.last_day,'trip_count',claim.trip_count,
  'total_minutes',claim.total_minutes,'total_km',claim.total_km,'per_mil',claim.per_mil,'per_hour',claim.per_hour,
  'amount',claim.amount,'note',claim.note,'state',claim.state,'submitted_at',claim.submitted_at,
  'decided_at',claim.decided_at,'reject_reason',claim.reject_reason,'paid_at',claim.paid_at,
  'trips',coalesce((select jsonb_agg(internal.travel_trip_json(t) order by t.trip_on,t.created_at)
   from core.travel_trips t where t.claim_id=claim.id),'[]'::jsonb))
$$;

create function internal.travel_audit(target_club_id uuid,command text,aggregate uuid,meta jsonb)
returns void language sql security definer set search_path='' as $$
 insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,metadata)
 values(target_club_id,auth.uid(),command,'travel_claim',aggregate,coalesce(meta,'{}'::jsonb))
$$;

-- The person's events that a trip can be logged for: their teams' trainings,
-- matches and meetings of the last 60 days that they can see.
create function internal.travel_suggestions(target_club_id uuid,person uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('event_id',picked.id,'title',picked.title,
   'event_type',picked.event_type,'starts_at',picked.starts_at,'team_name',picked.team_name)
   order by picked.starts_at desc),'[]'::jsonb)
 from (select e.id,e.title,e.event_type,e.starts_at,team.name team_name
  from core.events e join core.teams team on team.id=e.owning_team_id
  where e.club_id=target_club_id and e.state in('scheduled','completed')
   and e.starts_at>=now()-interval '60 days' and e.starts_at<=now()+interval '12 hours'
   and exists(select 1 from core.assignments a where a.club_id=target_club_id and a.club_person_id=person
    and a.state='active' and a.starts_at<=now() and (a.ends_at is null or a.ends_at>now())
    and (a.team_id=e.owning_team_id or exists(select 1 from core.event_teams et
     where et.event_id=e.id and et.team_id=a.team_id)))
   and not exists(select 1 from core.travel_trips t where t.club_person_id=person and t.event_id=e.id)
   and internal.actor_can_read_event(e.id)
  order by e.starts_at desc limit 60) picked
$$;

create function internal.get_my_travel_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare person uuid;
begin
 person:=internal.travel_person(target_club_id,false);
 return jsonb_build_object(
  'person_id',person,
  'name',(select p.display_name from core.club_people p where p.id=person),
  'settings',internal.travel_settings_json(target_club_id),
  'can_decide',internal.travel_approver(target_club_id),
  'can_edit',internal.board_economy_access(target_club_id)='write',
  'defaults',(select jsonb_build_object('minutes',d.minutes,'km',d.km,'round_trip',d.round_trip)
   from core.travel_defaults d where d.club_person_id=person),
  'trips',coalesce((select jsonb_agg(internal.travel_trip_json(t) order by t.trip_on desc,t.created_at desc)
   from core.travel_trips t where t.club_person_id=person and t.claim_id is null),'[]'::jsonb),
  'claims',coalesce((select jsonb_agg(internal.travel_claim_json(c) order by c.submitted_at desc)
   from core.travel_claims c where c.club_person_id=person and c.club_id=target_club_id
    and c.submitted_at>now()-interval '2 years'),'[]'::jsonb),
  'suggestions',internal.travel_suggestions(target_club_id,person));
end$$;

-- A new trip when [expected_revision] is null. The caller chooses the id, so
-- a save sent again after a lost answer does not make a second trip.
create function internal.save_my_trip_for_actor(target_club_id uuid,target_trip_id uuid,expected_revision bigint,
 new_event_id uuid,new_trip_on date,new_purpose text,new_minutes integer,new_km numeric,new_round_trip boolean,new_note text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare person uuid; trip core.travel_trips; clean_purpose text:=btrim(coalesce(new_purpose,''));
begin
 person:=internal.travel_person(target_club_id,true);
 if target_trip_id is null then raise invalid_parameter_value using message='invalid_trip'; end if;
 if new_trip_on is null or new_trip_on not between current_date-400 and current_date+1 then
  raise invalid_parameter_value using message='invalid_date'; end if;
 if (new_minutes is null and new_km is null) or new_minutes not between 1 and 1440 or new_km not between 0.1 and 5000 then
  raise invalid_parameter_value using message='invalid_distance'; end if;
 if length(clean_purpose) not between 1 and 160 or length(coalesce(new_note,''))>500 then
  raise invalid_parameter_value using message='invalid_text'; end if;
 perform pg_advisory_xact_lock(hashtextextended('travel_trip:'||target_trip_id::text,0));
 select * into trip from core.travel_trips t where t.id=target_trip_id for update;
 if trip.id is not null and trip.club_person_id<>person then
  raise insufficient_privilege using message='not_found'; end if;
 if trip.id is null and expected_revision is not null then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if trip.id is not null and not (trip.revision is not distinct from expected_revision
   or (expected_revision is null and trip.revision=1)) then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if trip.claim_id is not null then raise check_violation using message='trip_locked'; end if;
 if new_event_id is not null and new_event_id is distinct from trip.event_id then
  if not exists(select 1 from core.events e where e.id=new_event_id and e.club_id=target_club_id)
    or not internal.actor_can_read_event(new_event_id) then
   raise check_violation using message='invalid_event'; end if;
  if exists(select 1 from core.travel_trips t where t.club_person_id=person and t.event_id=new_event_id
    and t.id<>target_trip_id) then
   raise check_violation using message='event_already_logged'; end if;
 end if;
 if trip.id is null then
  insert into core.travel_trips(id,club_id,club_person_id,event_id,trip_on,purpose,minutes,km,round_trip,note,created_by)
  values(target_trip_id,target_club_id,person,new_event_id,new_trip_on,clean_purpose,new_minutes,round(new_km,1),
   coalesce(new_round_trip,true),coalesce(new_note,''),auth.uid()) returning * into trip;
 else
  update core.travel_trips t set event_id=new_event_id,trip_on=new_trip_on,purpose=clean_purpose,minutes=new_minutes,
   km=round(new_km,1),round_trip=coalesce(new_round_trip,true),note=coalesce(new_note,''),updated_at=now(),
   revision=t.revision+1 where t.id=trip.id returning * into trip;
 end if;
 return jsonb_build_object('id',trip.id,'revision',trip.revision);
end$$;

create function internal.delete_my_trip_for_actor(target_trip_id uuid,expected_revision bigint)
returns void language plpgsql security definer set search_path='' as $$
declare trip core.travel_trips;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select * into trip from core.travel_trips t where t.id=target_trip_id for update;
 if trip.id is null or trip.club_person_id<>internal.travel_person(trip.club_id,true) then
  raise insufficient_privilege using message='not_found'; end if;
 if trip.revision is distinct from expected_revision then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if trip.claim_id is not null then raise check_violation using message='trip_locked'; end if;
 delete from core.travel_trips t where t.id=trip.id;
end$$;

-- The standard trip; null for both clears it.
create function internal.save_my_travel_defaults_for_actor(target_club_id uuid,new_minutes integer,new_km numeric,
 new_round_trip boolean)
returns void language plpgsql security definer set search_path='' as $$
declare person uuid;
begin
 person:=internal.travel_person(target_club_id,true);
 if new_minutes not between 1 and 1440 or new_km not between 0.1 and 5000 then
  raise invalid_parameter_value using message='invalid_distance'; end if;
 if new_minutes is null and new_km is null then
  delete from core.travel_defaults d where d.club_person_id=person; return; end if;
 insert into core.travel_defaults(club_person_id,club_id,minutes,km,round_trip)
 values(person,target_club_id,new_minutes,round(new_km,1),coalesce(new_round_trip,true))
 on conflict(club_person_id) do update set minutes=excluded.minutes,km=excluded.km,
  round_trip=excluded.round_trip,updated_at=now();
end$$;

-- Sends open trips to the club as one claim. The caller chooses the id, so
-- a send sent again does not make a second claim.
create function internal.submit_my_travel_claim_for_actor(target_club_id uuid,target_claim_id uuid,trip_ids uuid[],
 new_note text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare person uuid; settings core.travel_settings; claim core.travel_claims; picked integer;
 sum_minutes integer; sum_km numeric; first_trip date; last_trip date;
begin
 person:=internal.travel_person(target_club_id,true);
 select * into settings from core.travel_settings s where s.club_id=target_club_id;
 if not coalesce(settings.enabled,false) then raise check_violation using message='travel_off'; end if;
 if target_claim_id is null or trip_ids is null or cardinality(trip_ids) not between 1 and 200 then
  raise invalid_parameter_value using message='invalid_trips'; end if;
 if length(coalesce(new_note,''))>500 then raise invalid_parameter_value using message='invalid_text'; end if;
 perform pg_advisory_xact_lock(hashtextextended('travel_claim:'||person::text,0));
 select * into claim from core.travel_claims c where c.id=target_claim_id;
 if claim.id is not null then
  if claim.club_person_id is distinct from person then raise insufficient_privilege using message='not_found'; end if;
  return internal.travel_claim_json(claim);
 end if;
 perform 1 from core.travel_trips t where t.id=any(trip_ids) for update;
 select count(*),sum(t.minutes*case when t.round_trip then 2 else 1 end),
  sum(t.km*case when t.round_trip then 2 else 1 end),min(t.trip_on),max(t.trip_on)
 into picked,sum_minutes,sum_km,first_trip,last_trip
 from core.travel_trips t where t.id=any(trip_ids) and t.club_person_id=person and t.club_id=target_club_id
  and t.claim_id is null;
 if picked<>(select count(distinct x) from unnest(trip_ids) x) then
  raise check_violation using message='invalid_trips'; end if;
 insert into core.travel_claims(id,club_id,club_person_id,payee_name,first_day,last_day,trip_count,total_minutes,
  total_km,per_mil,per_hour,amount,note,submitted_by)
 values(target_claim_id,target_club_id,person,(select p.display_name from core.club_people p where p.id=person),
  first_trip,last_trip,picked,coalesce(sum_minutes,0),coalesce(sum_km,0),settings.per_mil,settings.per_hour,
  internal.travel_amount(coalesce(sum_minutes,0),coalesce(sum_km,0),settings.per_mil,settings.per_hour),
  btrim(coalesce(new_note,'')),auth.uid())
 returning * into claim;
 update core.travel_trips t set claim_id=claim.id where t.id=any(trip_ids);
 perform internal.travel_audit(target_club_id,'travel.claim.submitted.v1',claim.id,
  jsonb_build_object('club_person_id',person,'trip_count',picked,'amount',claim.amount));
 return internal.travel_claim_json(claim);
end$$;

-- Takes a claim back before the club has decided; its trips are open again.
create function internal.withdraw_my_travel_claim_for_actor(target_claim_id uuid)
returns void language plpgsql security definer set search_path='' as $$
declare claim core.travel_claims;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select * into claim from core.travel_claims c where c.id=target_claim_id for update;
 if claim.id is null or claim.club_person_id is null
   or claim.club_person_id<>internal.travel_person(claim.club_id,true) then
  raise insufficient_privilege using message='not_found'; end if;
 if claim.state<>'submitted' then raise check_violation using message='claim_decided'; end if;
 update core.travel_trips t set claim_id=null where t.claim_id=claim.id;
 delete from core.travel_claims c where c.id=claim.id;
 perform internal.travel_audit(claim.club_id,'travel.claim.withdrawn.v1',claim.id,
  jsonb_build_object('club_person_id',claim.club_person_id));
end$$;

-- The club's claims: everything not paid, or one state.
create function internal.list_travel_claims_for_actor(target_club_id uuid,target_state text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not internal.travel_approver(target_club_id) then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_board_economy(target_club_id,false);
 if target_state is not null and target_state not in('submitted','approved','rejected','paid') then
  raise invalid_parameter_value using message='invalid_input'; end if;
 return jsonb_build_object(
  'settings',internal.travel_settings_json(target_club_id),
  'can_manage_settings',internal.travel_settings_manager(target_club_id),
  'own_person_ids',coalesce((select jsonb_agg(link.club_person_id) from core.person_account_links link
   where link.profile_id=auth.uid() and link.club_id=target_club_id and link.state='active'),'[]'::jsonb),
  'counts',coalesce((select jsonb_object_agg(counted.state,counted.n) from (select c.state,count(*) n
   from core.travel_claims c where c.club_id=target_club_id group by c.state) counted),'{}'::jsonb),
  'claims',coalesce((select jsonb_agg(internal.travel_claim_json(picked) order by picked.submitted_at desc)
   from (select * from core.travel_claims c where c.club_id=target_club_id
    and case when target_state is null then c.state<>'paid' else c.state=target_state end
    order by c.submitted_at desc limit 300) picked),'[]'::jsonb));
end$$;

-- Approves submitted claims, or rejects submitted or approved ones (their
-- trips are open again). Never one's own claim.
create function internal.decide_travel_claims_for_actor(target_club_id uuid,claim_ids uuid[],approve boolean,reason text)
returns integer language plpgsql security definer set search_path='' as $$
declare clean text:=nullif(btrim(coalesce(reason,'')),''); changed uuid[]; item uuid;
begin
 if not internal.travel_approver(target_club_id) then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_board_economy(target_club_id,true);
 if approve is null or claim_ids is null or cardinality(claim_ids) not between 1 and 300 or length(clean)>500 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 if exists(select 1 from core.travel_claims c where c.id=any(claim_ids) and c.club_id=target_club_id
   and c.club_person_id is not null and internal.actor_owns_club_person(c.club_id,c.club_person_id)) then
  raise check_violation using message='own_claim'; end if;
 with updated as(
  update core.travel_claims c set state=case when approve then 'approved' else 'rejected' end,
   decided_by=auth.uid(),decided_at=now(),reject_reason=case when approve then null else clean end
  where c.id=any(claim_ids) and c.club_id=target_club_id
   and c.state=any(case when approve then array['submitted'] else array['submitted','approved'] end)
  returning c.id)
 select coalesce(array_agg(id),'{}') into changed from updated;
 if not approve then update core.travel_trips t set claim_id=null where t.claim_id=any(changed); end if;
 foreach item in array changed loop
  perform internal.travel_audit(target_club_id,
   case when approve then 'travel.claim.approved.v1' else 'travel.claim.rejected.v1' end,item,'{}'::jsonb);
 end loop;
 return cardinality(changed);
end$$;

create function internal.mark_travel_claims_paid_for_actor(target_club_id uuid,claim_ids uuid[])
returns integer language plpgsql security definer set search_path='' as $$
declare changed uuid[]; item uuid;
begin
 if not internal.travel_approver(target_club_id) then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_board_economy(target_club_id,true);
 if claim_ids is null or cardinality(claim_ids) not between 1 and 300 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 if exists(select 1 from core.travel_claims c where c.id=any(claim_ids) and c.club_id=target_club_id
   and c.club_person_id is not null and internal.actor_owns_club_person(c.club_id,c.club_person_id)) then
  raise check_violation using message='own_claim'; end if;
 with updated as(
  update core.travel_claims c set state='paid',paid_by=auth.uid(),paid_at=now()
  where c.id=any(claim_ids) and c.club_id=target_club_id and c.state='approved' returning c.id)
 select coalesce(array_agg(id),'{}') into changed from updated;
 foreach item in array changed loop
  perform internal.travel_audit(target_club_id,'travel.claim.paid.v1',item,'{}'::jsonb);
 end loop;
 return cardinality(changed);
end$$;

create function internal.save_travel_settings_for_actor(target_club_id uuid,new_enabled boolean,new_per_mil integer,
 new_per_hour integer,new_instructions text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not internal.travel_settings_manager(target_club_id) then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_board_economy(target_club_id,true);
 if new_enabled is null or new_per_mil is null or new_per_hour is null or new_per_mil not between 0 and 1000
   or new_per_hour not between 0 and 2000 or length(coalesce(new_instructions,''))>1000 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 insert into core.travel_settings(club_id,enabled,per_mil,per_hour,instructions,updated_by)
 values(target_club_id,new_enabled,new_per_mil,new_per_hour,btrim(coalesce(new_instructions,'')),auth.uid())
 on conflict(club_id) do update set enabled=excluded.enabled,per_mil=excluded.per_mil,per_hour=excluded.per_hour,
  instructions=excluded.instructions,updated_by=excluded.updated_by,updated_at=now();
end$$;

-- An erased person's open trips, unsettled claims and standard trip go;
-- approved and paid claims are bookkeeping and stay.
create function internal.erase_travel()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 delete from core.travel_claims where club_person_id=new.id and state in('submitted','rejected');
 delete from core.travel_trips where club_person_id=new.id and claim_id is null;
 delete from core.travel_defaults where club_person_id=new.id;
 return null;
end$$;
create trigger erase_travel after update of provenance on core.club_people
 for each row when (new.provenance='anonymized' and old.provenance is distinct from new.provenance)
 execute function internal.erase_travel();

create function api.get_club_packages(target_club_id uuid) returns jsonb language sql stable security invoker
 set search_path='' as $$select internal.get_club_packages_for_actor(target_club_id)$$;
create function api.get_my_travel(target_club_id uuid) returns jsonb language sql stable security invoker
 set search_path='' as $$select internal.get_my_travel_for_actor(target_club_id)$$;
create function api.save_my_trip(target_club_id uuid,target_trip_id uuid,expected_revision bigint,new_event_id uuid,
 new_trip_on date,new_purpose text,new_minutes integer,new_km numeric,new_round_trip boolean,new_note text)
 returns jsonb language sql security invoker set search_path='' as $$select internal.save_my_trip_for_actor(
  target_club_id,target_trip_id,expected_revision,new_event_id,new_trip_on,new_purpose,new_minutes,new_km,
  new_round_trip,new_note)$$;
create function api.delete_my_trip(target_trip_id uuid,expected_revision bigint) returns void language sql
 security invoker set search_path='' as $$select internal.delete_my_trip_for_actor(target_trip_id,expected_revision)$$;
create function api.save_my_travel_defaults(target_club_id uuid,new_minutes integer,new_km numeric,new_round_trip boolean)
 returns void language sql security invoker set search_path='' as $$select internal.save_my_travel_defaults_for_actor(
  target_club_id,new_minutes,new_km,new_round_trip)$$;
create function api.submit_my_travel_claim(target_club_id uuid,target_claim_id uuid,trip_ids uuid[],new_note text)
 returns jsonb language sql security invoker set search_path='' as $$select internal.submit_my_travel_claim_for_actor(
  target_club_id,target_claim_id,trip_ids,new_note)$$;
create function api.withdraw_my_travel_claim(target_claim_id uuid) returns void language sql security invoker
 set search_path='' as $$select internal.withdraw_my_travel_claim_for_actor(target_claim_id)$$;
create function api.list_travel_claims(target_club_id uuid,target_state text) returns jsonb language sql stable
 security invoker set search_path='' as $$select internal.list_travel_claims_for_actor(target_club_id,target_state)$$;
create function api.decide_travel_claims(target_club_id uuid,claim_ids uuid[],approve boolean,reason text)
 returns integer language sql security invoker set search_path='' as $$select internal.decide_travel_claims_for_actor(
  target_club_id,claim_ids,approve,reason)$$;
create function api.mark_travel_claims_paid(target_club_id uuid,claim_ids uuid[]) returns integer language sql
 security invoker set search_path='' as $$select internal.mark_travel_claims_paid_for_actor(target_club_id,claim_ids)$$;
create function api.save_travel_settings(target_club_id uuid,new_enabled boolean,new_per_mil integer,
 new_per_hour integer,new_instructions text) returns void language sql security invoker set search_path='' as
 $$select internal.save_travel_settings_for_actor(target_club_id,new_enabled,new_per_mil,new_per_hour,new_instructions)$$;

revoke all on function internal.board_economy_access(uuid),internal.require_board_economy(uuid,boolean),
 internal.get_club_packages_for_actor(uuid),api.get_club_packages(uuid),internal.travel_person(uuid,boolean),internal.travel_approver(uuid),
 internal.travel_settings_manager(uuid),internal.travel_amount(integer,numeric,integer,integer),
 internal.travel_settings_json(uuid),internal.travel_trip_json(core.travel_trips),
 internal.travel_claim_json(core.travel_claims),internal.travel_audit(uuid,text,uuid,jsonb),
 internal.travel_suggestions(uuid,uuid),internal.get_my_travel_for_actor(uuid),
 internal.save_my_trip_for_actor(uuid,uuid,bigint,uuid,date,text,integer,numeric,boolean,text),
 internal.delete_my_trip_for_actor(uuid,bigint),internal.save_my_travel_defaults_for_actor(uuid,integer,numeric,boolean),
 internal.submit_my_travel_claim_for_actor(uuid,uuid,uuid[],text),internal.withdraw_my_travel_claim_for_actor(uuid),
 internal.list_travel_claims_for_actor(uuid,text),internal.decide_travel_claims_for_actor(uuid,uuid[],boolean,text),
 internal.mark_travel_claims_paid_for_actor(uuid,uuid[]),
 internal.save_travel_settings_for_actor(uuid,boolean,integer,integer,text),internal.erase_travel(),
 api.get_my_travel(uuid),api.save_my_trip(uuid,uuid,bigint,uuid,date,text,integer,numeric,boolean,text),
 api.delete_my_trip(uuid,bigint),api.save_my_travel_defaults(uuid,integer,numeric,boolean),
 api.submit_my_travel_claim(uuid,uuid,uuid[],text),api.withdraw_my_travel_claim(uuid),
 api.list_travel_claims(uuid,text),api.decide_travel_claims(uuid,uuid[],boolean,text),
 api.mark_travel_claims_paid(uuid,uuid[]),api.save_travel_settings(uuid,boolean,integer,integer,text)
 from public,anon,authenticated;
grant execute on function internal.get_club_packages_for_actor(uuid),api.get_club_packages(uuid),
 internal.get_my_travel_for_actor(uuid),
 internal.save_my_trip_for_actor(uuid,uuid,bigint,uuid,date,text,integer,numeric,boolean,text),
 internal.delete_my_trip_for_actor(uuid,bigint),internal.save_my_travel_defaults_for_actor(uuid,integer,numeric,boolean),
 internal.submit_my_travel_claim_for_actor(uuid,uuid,uuid[],text),internal.withdraw_my_travel_claim_for_actor(uuid),
 internal.list_travel_claims_for_actor(uuid,text),internal.decide_travel_claims_for_actor(uuid,uuid[],boolean,text),
 internal.mark_travel_claims_paid_for_actor(uuid,uuid[]),
 internal.save_travel_settings_for_actor(uuid,boolean,integer,integer,text),
 api.get_my_travel(uuid),api.save_my_trip(uuid,uuid,bigint,uuid,date,text,integer,numeric,boolean,text),
 api.delete_my_trip(uuid,bigint),api.save_my_travel_defaults(uuid,integer,numeric,boolean),
 api.submit_my_travel_claim(uuid,uuid,uuid[],text),api.withdraw_my_travel_claim(uuid),
 api.list_travel_claims(uuid,text),api.decide_travel_claims(uuid,uuid[],boolean,text),
 api.mark_travel_claims_paid(uuid,uuid[]),api.save_travel_settings(uuid,boolean,integer,integer,text)
 to authenticated;
