-- Beslutspaket 14, PRD-06 (avgjort 2026-12-05): Tacticsboard per lag.
--
-- Klubben har ett antal lagplatser. Klubbadmin ger lag en plats på sidan
-- Klubb och kan flytta den. Den som har en aktiv ledarroll i ett lag med
-- plats har Tacticsboard fullt ut, även för egna tavlor. Spelare,
-- vårdnadshavare och klubbroller får det inte via platsen.
--
-- Antalet platser = det supporten satt (betan, innan priset finns) + det
-- klubben betalar för (club_entitlements.quantity för
-- webtool.tacticsboard_link, när betalningen kopplas på). Sjunker antalet
-- behåller de lag som fick plats först sina; de andra väntar på en plats,
-- så ingen rad behöver tas bort.
--
-- Mjuk gräns: en plats täcker upp till 6 ledare. Över den förlorar ingen
-- tillgången; klubbadmin och supporten ser laget markerat.

create table core.tacticsboard_club_seats (
  club_id uuid primary key references core.clubs(id) on delete cascade,
  seats integer not null check (seats between 0 and 500),
  reason text check (reason is null or length(reason) <= 500),
  set_by uuid references core.profiles(id) on delete set null,
  updated_at timestamptz not null default now()
);

create table core.tacticsboard_team_seats (
  team_id uuid primary key references core.teams(id) on delete cascade,
  club_id uuid not null references core.clubs(id) on delete cascade,
  assigned_by uuid references core.profiles(id) on delete set null,
  assigned_at timestamptz not null default clock_timestamp()
);
create index tacticsboard_team_seats_club on core.tacticsboard_team_seats(club_id, assigned_at);

alter table core.tacticsboard_club_seats enable row level security;
alter table core.tacticsboard_team_seats enable row level security;
revoke all on core.tacticsboard_club_seats, core.tacticsboard_team_seats from public, anon, authenticated;

update core.module_catalog
set title = 'Tacticsboard för laget',
    description = 'Alla ledare i laget får Tacticsboard när klubben ger laget en lagplats'
where key = 'webtool.tacticsboard_link';

-- 1. Platser och vilka lag som har en.

create function internal.tacticsboard_leader_limit() returns integer
language sql immutable set search_path = '' as $$ select 6 $$;

create function internal.tacticsboard_seat_count(target_club_id uuid) returns integer
language sql stable security definer set search_path = '' as $$
  select (coalesce((select seat.seats from core.tacticsboard_club_seats seat where seat.club_id = target_club_id), 0)
    + coalesce((select sum(entitlement.quantity) from core.club_entitlements entitlement
        where entitlement.club_id = target_club_id and entitlement.entitlement_key = 'webtool.tacticsboard_link'
          and entitlement.access_mode = 'write'
          and (entitlement.expires_at is null or entitlement.expires_at > now())), 0))::integer
$$;

-- The club's teams with a seat that counts: the first ones to get a seat,
-- as many as the club has, among active teams.
create function internal.tacticsboard_active_seat_teams(target_club_id uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select ranked.team_id from (
    select seat.team_id, row_number() over (order by seat.assigned_at, seat.team_id) as place
    from core.tacticsboard_team_seats seat
    join core.teams team on team.id = seat.team_id and team.status = 'active'
    where seat.club_id = target_club_id) ranked
  where ranked.place <= internal.tacticsboard_seat_count(target_club_id)
$$;

create function internal.team_has_tacticsboard(target_team_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from core.teams team
    join core.clubs club on club.id = team.club_id and club.status = 'active'
    where team.id = target_team_id
      and target_team_id in (select internal.tacticsboard_active_seat_teams(team.club_id)))
$$;

create function internal.team_leader_count(target_team_id uuid) returns integer
language sql stable security definer set search_path = '' as $$
  select count(distinct assignment.club_person_id)::integer
  from core.assignments assignment
  where assignment.team_id = target_team_id and assignment.role_package = 'leader'
    and assignment.state = 'active' and assignment.starts_at <= now()
    and (assignment.ends_at is null or assignment.ends_at > now())
$$;

-- The teams where the person is an active leader and the team has a seat.
create function internal.tacticsboard_seat_teams_for(target_profile_id uuid)
returns table(team_id uuid, team_name text, club_name text)
language sql stable security definer set search_path = '' as $$
  select distinct team.id, team.name, club.name
  from core.person_account_links link
  join core.assignments assignment on assignment.club_id = link.club_id
    and assignment.club_person_id = link.club_person_id
    and assignment.role_package = 'leader' and assignment.team_id is not null
    and assignment.state = 'active' and assignment.starts_at <= now()
    and (assignment.ends_at is null or assignment.ends_at > now())
  join core.teams team on team.id = assignment.team_id
  join core.clubs club on club.id = team.club_id
  where link.profile_id = target_profile_id and link.state = 'active'
    and internal.team_has_tacticsboard(team.id)
$$;

-- 2. Tillgången: eget abonnemang eller ledare i ett lag med plats.

-- The personal status, plus the teams that give access. Without a personal
-- trial or subscription a seat gives source 'team'.
create function internal.tacticsboard_access_status(target_profile_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  personal jsonb := internal.personal_entitlement_status(target_profile_id, 'webtool.tacticsboard');
  teams jsonb;
begin
  select coalesce(jsonb_agg(jsonb_build_object('team_id', seat.team_id, 'team_name', seat.team_name,
      'club_name', seat.club_name) order by seat.club_name, seat.team_name), '[]'::jsonb)
  into teams from internal.tacticsboard_seat_teams_for(target_profile_id) seat;
  if personal ->> 'access_mode' <> 'write' and jsonb_array_length(teams) > 0 then
    personal := personal || jsonb_build_object('access_mode', 'write', 'source', 'team');
  end if;
  return personal || jsonb_build_object('team_seats', teams);
end;
$$;

create or replace function internal.actor_has_tacticsboard()
returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null
    and (internal.personal_entitlement_status(auth.uid(), 'webtool.tacticsboard') ->> 'access_mode' = 'write'
      or exists (select 1 from internal.tacticsboard_seat_teams_for(auth.uid())))
$$;

create or replace function internal.get_my_tacticsboard_access_for_actor()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not internal.billing_actor_is_person() then raise insufficient_privilege using message = 'not_signed_in'; end if;
  return internal.tacticsboard_access_status(auth.uid());
end;
$$;

-- The trial's answer says the same as the status.
do $$
declare
  definition text := pg_get_functiondef('internal.start_tacticsboard_trial_for_actor()'::regprocedure);
  old_return text := 'return internal.personal_entitlement_status(auth.uid(), ''webtool.tacticsboard'');';
begin
  if position(old_return in definition) = 0 then raise exception 'start_tacticsboard_trial_for_actor changed'; end if;
  execute replace(definition, old_return, 'return internal.tacticsboard_access_status(auth.uid());');
end $$;

-- The team's areas show Tacticsboard when the team has a seat.
do $$
declare
  definition text := pg_get_functiondef('internal.get_team_modules_for_actor(uuid)'::regprocedure);
  old_linked text := 'linked := internal.club_module_access(club, ''webtool.tacticsboard_link'') = ''write'';';
  old_access text := '''access'', internal.club_module_access(club, catalog.key)';
begin
  if position(old_linked in definition) = 0 or position(old_access in definition) = 0 then
    raise exception 'get_team_modules_for_actor changed';
  end if;
  definition := replace(definition, old_linked, 'linked := internal.team_has_tacticsboard(target_team_id);');
  definition := replace(definition, old_access, '''access'', case when catalog.key = ''webtool.tacticsboard_link''
          then case when linked then ''write'' else ''none'' end
          else internal.club_module_access(club, catalog.key) end');
  execute definition;
end $$;

-- 3. Klubb: lagplatserna (klubbadmin, och supporten).

create function internal.club_tacticsboard_seats_view(target_club_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  with active as (select internal.tacticsboard_active_seat_teams(target_club_id) as team_id)
  select jsonb_build_object(
    'club_id', target_club_id,
    'seats', internal.tacticsboard_seat_count(target_club_id),
    'support_seats', coalesce((select seat.seats from core.tacticsboard_club_seats seat where seat.club_id = target_club_id), 0),
    'leader_limit', internal.tacticsboard_leader_limit(),
    'teams', coalesce((select jsonb_agg(jsonb_build_object(
        'team_id', team.id, 'name', team.name,
        'assigned', seat.team_id is not null,
        'active', team.id in (select active.team_id from active),
        'leaders', internal.team_leader_count(team.id),
        'over_limit', internal.team_leader_count(team.id) > internal.tacticsboard_leader_limit())
        order by (seat.team_id is null), seat.assigned_at, team.name)
      from core.teams team
      left join core.tacticsboard_team_seats seat on seat.team_id = team.id
      where team.club_id = target_club_id and team.status = 'active'), '[]'::jsonb))
$$;

create function internal.get_club_tacticsboard_seats_for_actor(target_club_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not (internal.actor_has_capability(target_club_id, null, 'club.admin') or internal.actor_is_support_admin()) then
    raise insufficient_privilege using message = 'not_found';
  end if;
  return internal.club_tacticsboard_seats_view(target_club_id);
end;
$$;

-- Gives the team a seat or takes it away. A seat is given only when one is free.
create function internal.set_team_tacticsboard_seat_for_actor(target_team_id uuid, has_seat boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  club uuid;
  used integer;
  changed integer;
begin
  if auth.uid() is null then raise insufficient_privilege using message = 'unauthenticated'; end if;
  select team.club_id into club from core.teams team where team.id = target_team_id and team.status = 'active';
  if club is null or not internal.actor_has_capability(club, null, 'club.admin') then
    raise insufficient_privilege using message = 'not_found';
  end if;
  -- One change at a time per club, so two admins cannot take the last seat together.
  perform 1 from core.clubs where id = club for update;
  if has_seat then
    select count(*) into used from core.tacticsboard_team_seats seat
      join core.teams team on team.id = seat.team_id and team.status = 'active'
      where seat.club_id = club;
    if not exists (select 1 from core.tacticsboard_team_seats where team_id = target_team_id) then
      if used >= internal.tacticsboard_seat_count(club) then
        raise sqlstate 'PT409' using message = 'no_free_seat';
      end if;
      insert into core.tacticsboard_team_seats (team_id, club_id, assigned_by) values (target_team_id, club, auth.uid());
      get diagnostics changed = row_count;
    end if;
  else
    delete from core.tacticsboard_team_seats where team_id = target_team_id;
    get diagnostics changed = row_count;
  end if;
  if coalesce(changed, 0) > 0 then
    insert into audit.command_events (actor_profile_id, club_id, command_type, aggregate_type, aggregate_id, metadata)
    values (auth.uid(), club, case when has_seat then 'tacticsboard.team_seat.assigned.v1' else 'tacticsboard.team_seat.removed.v1' end,
      'team', target_team_id, jsonb_build_object('leaders', internal.team_leader_count(target_team_id)));
  end if;
  return internal.club_tacticsboard_seats_view(club);
end;
$$;

-- 4. Supporten: antal platser per klubb, och en översikt.

create function internal.support_set_tacticsboard_seats_for_actor(target_club_id uuid, seat_count integer, reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
#variable_conflict use_variable
declare
  before integer;
begin
  if not internal.actor_is_support_admin() then raise insufficient_privilege using message = 'not_found'; end if;
  if length(btrim(coalesce(reason, ''))) not between 5 and 500 then
    raise invalid_parameter_value using message = 'reason_required';
  end if;
  if seat_count is null or seat_count not between 0 and 500 then
    raise invalid_parameter_value using message = 'invalid_seat_count';
  end if;
  if not exists (select 1 from core.clubs where id = target_club_id) then
    raise invalid_parameter_value using message = 'not_found';
  end if;
  select seat.seats into before from core.tacticsboard_club_seats seat where seat.club_id = target_club_id;
  insert into core.tacticsboard_club_seats (club_id, seats, reason, set_by, updated_at)
  values (target_club_id, seat_count, btrim(reason), auth.uid(), now())
  on conflict (club_id) do update set seats = excluded.seats, reason = excluded.reason,
    set_by = excluded.set_by, updated_at = excluded.updated_at;
  insert into audit.command_events (actor_profile_id, club_id, command_type, aggregate_type, aggregate_id, reason, metadata)
  values (auth.uid(), target_club_id, 'support.tacticsboard_seats_set', 'club', target_club_id, btrim(reason),
    jsonb_build_object('seats', seat_count, 'before', coalesce(before, 0)));
  return internal.club_tacticsboard_seats_view(target_club_id);
end;
$$;

-- Every club with seats or seated teams: how many are used, and the teams
-- above the leader limit.
create function internal.support_list_tacticsboard_seats_for_actor() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not internal.actor_is_support_admin() then raise insufficient_privilege using message = 'not_found'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'club_id', club.id, 'club_name', club.name,
      'seats', internal.tacticsboard_seat_count(club.id),
      'used', (select count(*) from internal.tacticsboard_active_seat_teams(club.id)),
      'waiting', (select count(*) from core.tacticsboard_team_seats seat
        join core.teams team on team.id = seat.team_id and team.status = 'active'
        where seat.club_id = club.id) - (select count(*) from internal.tacticsboard_active_seat_teams(club.id)),
      'over_limit', coalesce((select jsonb_agg(jsonb_build_object('team_id', team.id, 'name', team.name,
          'leaders', internal.team_leader_count(team.id)) order by team.name)
        from core.teams team
        where team.id in (select internal.tacticsboard_active_seat_teams(club.id))
          and internal.team_leader_count(team.id) > internal.tacticsboard_leader_limit()), '[]'::jsonb))
    order by club.name)
    from core.clubs club
    where exists (select 1 from core.tacticsboard_club_seats seat where seat.club_id = club.id and seat.seats > 0)
       or exists (select 1 from core.tacticsboard_team_seats seat where seat.club_id = club.id)
       or internal.tacticsboard_seat_count(club.id) > 0), '[]'::jsonb);
end;
$$;

create function api.get_club_tacticsboard_seats(target_club_id uuid) returns jsonb
language sql stable security invoker set search_path = ''
as $$ select internal.get_club_tacticsboard_seats_for_actor(target_club_id) $$;
create function api.set_team_tacticsboard_seat(target_team_id uuid, has_seat boolean) returns jsonb
language sql security invoker set search_path = ''
as $$ select internal.set_team_tacticsboard_seat_for_actor(target_team_id, has_seat) $$;
create function api.support_set_tacticsboard_seats(target_club_id uuid, seat_count integer, reason text) returns jsonb
language sql security invoker set search_path = ''
as $$ select internal.support_set_tacticsboard_seats_for_actor(target_club_id, seat_count, reason) $$;
create function api.support_list_tacticsboard_seats() returns jsonb
language sql stable security invoker set search_path = ''
as $$ select internal.support_list_tacticsboard_seats_for_actor() $$;

revoke all on function
  internal.tacticsboard_leader_limit(),
  internal.tacticsboard_seat_count(uuid),
  internal.tacticsboard_active_seat_teams(uuid),
  internal.team_has_tacticsboard(uuid),
  internal.team_leader_count(uuid),
  internal.tacticsboard_seat_teams_for(uuid),
  internal.tacticsboard_access_status(uuid),
  internal.club_tacticsboard_seats_view(uuid),
  internal.get_club_tacticsboard_seats_for_actor(uuid),
  internal.set_team_tacticsboard_seat_for_actor(uuid, boolean),
  internal.support_set_tacticsboard_seats_for_actor(uuid, integer, text),
  internal.support_list_tacticsboard_seats_for_actor(),
  api.get_club_tacticsboard_seats(uuid),
  api.set_team_tacticsboard_seat(uuid, boolean),
  api.support_set_tacticsboard_seats(uuid, integer, text),
  api.support_list_tacticsboard_seats()
from public, anon, authenticated;

-- The api wrappers are security invoker, so the internal functions they call
-- need execute for authenticated; each checks the actor itself.
grant execute on function
  internal.get_club_tacticsboard_seats_for_actor(uuid),
  internal.set_team_tacticsboard_seat_for_actor(uuid, boolean),
  internal.support_set_tacticsboard_seats_for_actor(uuid, integer, text),
  internal.support_list_tacticsboard_seats_for_actor(),
  api.get_club_tacticsboard_seats(uuid),
  api.set_team_tacticsboard_seat(uuid, boolean),
  api.support_set_tacticsboard_seats(uuid, integer, text),
  api.support_list_tacticsboard_seats()
to authenticated;

notify pgrst, 'reload schema';
