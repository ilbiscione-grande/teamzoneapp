-- Live Analysis, step 1a (2026-12-04): the backend for tactical live
-- analysis in the Match module (docs/implementation/live-analysis.md).
--
-- * A new leader capability match.analysis (Taktisk liveanalys). It is in
--   the head coach, assistant coach and standard templates and the standard
--   set new leaders get; everyone who holds match.plan today gets it.
-- * The analysis is kept apart from core.match_facts: the match snapshot
--   and the event:live topic are readable by players, the analysis never.
-- * core.match_analysis_items holds every registration (observation,
--   structure, insight, adjustment, evaluation, pattern review, window,
--   summary). The client makes the id, so sending it again (offline queue,
--   retry) never makes a duplicate. Edits carry the revision; a stale one
--   is PT409. Nothing is deleted: undo voids.
-- * Reading and registering need match.analysis; deciding (an adjustment
--   past proposed, a summary, the team's analysis profile) also match.plan.
-- * A private topic match:analysis:<event_id> carries invalidations only,
--   for those who may read the analysis.

-- Capability ----------------------------------------------------------------

create or replace function internal.leader_permission_catalog()
returns text[] language sql immutable set search_path='' as $$
 select array['team.roster.manage','team.leaders.manage','event.manage','event.squad.manage',
  'event.attendance.manage','event.attendance.correct_late','event.logistics','training.plan',
  'match.plan','match.live','match.analysis','development.manage','publication.manage','player.sensitive']::text[]
$$;

create or replace function internal.leader_standard_capabilities()
returns text[] language sql immutable set search_path='' as $$
 select array['team.roster.view','team.roster.manage','event.manage','event.squad.manage',
  'event.attendance.manage','event.attendance.correct_late','event.logistics','training.plan',
  'match.plan','match.live','match.analysis']::text[]
$$;

-- Panel capabilities per template; the app keeps the same list in
-- lib/src/features/roster/leader_permissions.dart.
create or replace function internal.leader_template_capabilities(template text)
returns text[] language sql immutable set search_path='' as $$
 select array(select v from unnest(case template
  when 'head_coach' then internal.leader_permission_catalog()
  when 'assistant_coach' then array['event.attendance.manage','event.logistics','training.plan',
   'match.plan','match.live','match.analysis','development.manage']
  when 'team_manager' then array['team.roster.manage','event.manage','event.squad.manage',
   'event.attendance.manage','event.attendance.correct_late','event.logistics','match.live','publication.manage']
  when 'specialist_coach' then array['event.attendance.manage','training.plan','development.manage']
  when 'standard' then array['team.roster.manage','event.manage','event.squad.manage',
   'event.attendance.manage','event.attendance.correct_late','event.logistics','training.plan',
   'match.plan','match.live','match.analysis']
  end::text[]) v order by 1)
$$;

-- Backfill: whoever prepares matches today may analyse them, at the same
-- scope and for as long.
insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at,ends_at,created_by)
select g.club_id,g.assignment_id,'match.analysis',g.scope_type,g.scope_id,greatest(g.starts_at,now()),g.ends_at,g.created_by
from core.capability_grants g join core.assignments a on a.id=g.assignment_id
where g.capability='match.plan' and a.state='active' and (a.ends_at is null or a.ends_at>now())
 and (g.ends_at is null or g.ends_at>now())
on conflict(assignment_id,capability,scope_type,scope_id) do nothing;

-- Tables --------------------------------------------------------------------

create table core.match_analysis_items(
  id uuid primary key,
  event_id uuid not null,
  club_id uuid not null,
  team_id uuid not null,
  kind text not null check(kind in ('observation','structure','insight','adjustment','evaluation',
    'pattern_review','window','summary')),
  phase text check(phase ~ '^[a-z0-9_.]{1,40}$'),
  definition_key text check(definition_key ~ '^[a-z0-9_.:-]{1,80}$'),
  definition_snapshot jsonb not null default '{}'::jsonb check(jsonb_typeof(definition_snapshot)='object'),
  period smallint check(period between 1 and 6),
  elapsed_seconds integer check(elapsed_seconds between 0 and 21600),
  display_minute text check(length(display_minute)<=10),
  clock_source text not null default 'device' check(clock_source in ('match_clock','manual','device')),
  recorded_at timestamptz not null,
  received_at timestamptz not null default now(),
  detail jsonb not null default '{}'::jsonb check(jsonb_typeof(detail)='object'),
  related_ids uuid[] not null default '{}' check(cardinality(related_ids)<=20),
  status text,
  state text not null default 'active' check(state in ('active','voided')),
  revision bigint not null default 1 check(revision>0),
  created_by uuid not null references core.profiles(id),
  updated_at timestamptz not null default now(),
  updated_by uuid not null references core.profiles(id),
  voided_at timestamptz, voided_by uuid references core.profiles(id),
  foreign key(event_id,club_id,team_id) references core.events(id,club_id,owning_team_id) on delete cascade,
  check(state='active' or (voided_at is not null and voided_by is not null))
);
create index match_analysis_items_event_updated_idx on core.match_analysis_items(event_id,updated_at,id);
create index match_analysis_items_team_kind_idx on core.match_analysis_items(team_id,kind) where state='active';

create table audit.match_analysis_item_versions(
  id bigint generated always as identity primary key,
  item_id uuid not null references core.match_analysis_items(id) on delete cascade,
  event_id uuid not null,
  revision bigint not null,
  action text not null check(action in ('created','updated','voided')),
  snapshot jsonb not null,
  actor_profile_id uuid not null references core.profiles(id),
  created_at timestamptz not null default now(),
  unique(item_id,revision)
);

-- The team's analysis profile: own observations, favourites, responses,
-- commands, formations, thresholds. Its shape belongs to the app; the
-- server only bounds it.
create table core.team_analysis_profiles(
  team_id uuid primary key references core.teams(id) on delete cascade,
  club_id uuid not null references core.clubs(id),
  profile jsonb not null default '{}'::jsonb check(jsonb_typeof(profile)='object'),
  revision bigint not null default 1,
  updated_by uuid references core.profiles(id) on delete set null,
  updated_at timestamptz not null default now()
);

alter table core.match_analysis_items enable row level security;
alter table audit.match_analysis_item_versions enable row level security;
alter table core.team_analysis_profiles enable row level security;
revoke all on core.match_analysis_items, audit.match_analysis_item_versions, core.team_analysis_profiles
from public, anon, authenticated;

-- Access --------------------------------------------------------------------

-- The match whose analysis the actor may read (or change: the module
-- writable and the event not archived). Anyone else: not found.
create or replace function internal.match_analysis_event(target_event_id uuid, edit boolean)
returns core.events language plpgsql stable security definer set search_path='' as $$
declare event_row core.events;
begin
  if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
  select * into event_row from core.events where id=target_event_id;
  if event_row.id is null or event_row.event_type<>'match'
    or not internal.module_allows_read(event_row.club_id,'module.match_workspace')
    or not internal.actor_has_event_capability(target_event_id,'match.analysis') then
    raise insufficient_privilege using message='not_found';
  end if;
  if edit and (event_row.archived_at is not null or event_row.state='cancelled'
    or not internal.module_allows_write(event_row.club_id,'module.match_workspace')) then
    raise insufficient_privilege using message='read_only';
  end if;
  return event_row;
end$$;

-- Deciding (adjustments past proposed, summaries, the profile) also needs
-- match.plan.
create or replace function internal.match_analysis_can_decide(target_event_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
  select internal.actor_has_event_capability(target_event_id,'match.plan')
$$;

create or replace function internal.match_analysis_item_json(item core.match_analysis_items)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object('id',item.id,'kind',item.kind,'phase',item.phase,'definition_key',item.definition_key,
    'definition_snapshot',item.definition_snapshot,'period',item.period,'elapsed_seconds',item.elapsed_seconds,
    'display_minute',item.display_minute,'clock_source',item.clock_source,'recorded_at',item.recorded_at,
    'received_at',item.received_at,'detail',item.detail,'related_ids',to_jsonb(item.related_ids),'status',item.status,
    'state',item.state,'revision',item.revision,'created_by',item.created_by,
    'created_by_name',(select p.display_name from core.profiles p where p.id=item.created_by),
    'updated_at',item.updated_at)
$$;

-- Which statuses a kind may have; null where it has none.
create or replace function internal.match_analysis_status_ok(kind text, status text)
returns boolean language sql immutable set search_path='' as $$
  select case kind
    when 'structure' then status in ('current','replaced')
    when 'insight' then status in ('open','confirmed','dismissed','resolved')
    when 'adjustment' then status in ('proposed','decided','communicated','active','evaluated','closed','replaced')
    when 'evaluation' then status in ('not_evaluated','working','partly','not_working','too_early')
    when 'pattern_review' then status in ('confirmed','dismissed','outdated')
    when 'window' then status in ('open','closed')
    else status is null
  end
$$;

-- Whether a change needs the deciding right: a summary, an adjustment past
-- proposed.
create or replace function internal.match_analysis_needs_decide(kind text, status text)
returns boolean language sql immutable set search_path='' as $$
  select kind='summary' or (kind='adjustment' and coalesce(status,'proposed')<>'proposed')
$$;

-- The optional fields, bounded: a note of at most 500 characters, the whole
-- detail at most 4 kB. Opponent players by shirt number only.
create or replace function internal.match_analysis_detail_ok(detail jsonb)
returns boolean language sql immutable set search_path='' as $$
  select jsonb_typeof(detail)='object' and length(detail::text)<=4096
    and coalesce(length(detail->>'note'),0)<=500
    and not (detail ? 'player_name')
    and (not (detail ? 'shirt_number') or (jsonb_typeof(detail->'shirt_number')='number'
      and (detail->>'shirt_number')::numeric between 0 and 99))
$$;

-- Reading ------------------------------------------------------------------

-- The match's analysis: everything, or what changed since [since] (with a
-- ten-second overlap for transactions committed out of order; the client
-- merges by id and revision). The team's profile comes with it.
create or replace function internal.get_match_analysis_for_actor(target_event_id uuid, since timestamptz)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare event_row core.events; profile_row core.team_analysis_profiles;
begin
  event_row := internal.match_analysis_event(target_event_id, false);
  select * into profile_row from core.team_analysis_profiles where team_id=event_row.owning_team_id;
  return jsonb_build_object(
    'event_id',event_row.id,'team_id',event_row.owning_team_id,'server_now',now(),
    'can_edit',event_row.archived_at is null and event_row.state<>'cancelled'
      and internal.module_allows_write(event_row.club_id,'module.match_workspace'),
    'can_decide',internal.match_analysis_can_decide(event_row.id),
    'since',since,
    'cursor',coalesce((select max(item.updated_at) from core.match_analysis_items item where item.event_id=event_row.id),since),
    'items',coalesce((select jsonb_agg(internal.match_analysis_item_json(item) order by item.received_at,item.id)
      from core.match_analysis_items item where item.event_id=event_row.id
        and (since is null or item.updated_at>since-interval '10 seconds')),'[]'::jsonb),
    'profile',coalesce(profile_row.profile,'{}'::jsonb),
    'profile_revision',coalesce(profile_row.revision,0));
end$$;

-- Writing ------------------------------------------------------------------

-- One registration, made with its id on the device. The same id again is
-- the same registration (a resend): its current state comes back.
create or replace function internal.record_match_analysis_item_for_actor(target_event_id uuid, item jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare event_row core.events; existing core.match_analysis_items; saved core.match_analysis_items;
  item_id uuid; item_kind text; item_status text; related uuid[];
begin
  event_row := internal.match_analysis_event(target_event_id, true);
  if jsonb_typeof(item)<>'object' then raise invalid_parameter_value using message='invalid_item'; end if;
  begin
    item_id := (item->>'id')::uuid;
    related := coalesce(array(select value::uuid from jsonb_array_elements_text(coalesce(item->'related_ids','[]'::jsonb))),'{}');
  exception when others then raise invalid_parameter_value using message='invalid_item';
  end;
  if item_id is null then raise invalid_parameter_value using message='invalid_item'; end if;
  perform pg_advisory_xact_lock(hashtextextended(target_event_id::text, 7));
  select * into existing from core.match_analysis_items where id=item_id;
  if existing.id is not null then
    if existing.event_id<>target_event_id or existing.created_by<>auth.uid() then
      raise invalid_parameter_value using message='item_id_taken';
    end if;
    return internal.match_analysis_item_json(existing);
  end if;
  item_kind := item->>'kind';
  item_status := nullif(item->>'status','');
  if item_kind is null or not internal.match_analysis_status_ok(item_kind,item_status)
    or not internal.match_analysis_detail_ok(coalesce(item->'detail','{}'::jsonb))
    or jsonb_typeof(coalesce(item->'definition_snapshot','{}'::jsonb))<>'object'
    or length(coalesce(item->'definition_snapshot','{}'::jsonb)::text)>2048
    or (item_kind in ('observation','structure') and nullif(item->>'phase','') is null)
    or exists(select 1 from unnest(related) r where not exists(
      select 1 from core.match_analysis_items other where other.id=r and other.event_id=target_event_id)) then
    raise invalid_parameter_value using message='invalid_item';
  end if;
  if internal.match_analysis_needs_decide(item_kind,item_status)
    and not internal.match_analysis_can_decide(target_event_id) then
    raise insufficient_privilege using message='not_allowed';
  end if;
  begin
    insert into core.match_analysis_items(id,event_id,club_id,team_id,kind,phase,definition_key,definition_snapshot,
      period,elapsed_seconds,display_minute,clock_source,recorded_at,detail,related_ids,status,created_by,updated_by)
    values(item_id,target_event_id,event_row.club_id,event_row.owning_team_id,item_kind,nullif(item->>'phase',''),
      nullif(item->>'definition_key',''),coalesce(item->'definition_snapshot','{}'::jsonb),
      (item->>'period')::smallint,(item->>'elapsed_seconds')::integer,nullif(item->>'display_minute',''),
      coalesce(nullif(item->>'clock_source',''),'device'),coalesce((item->>'recorded_at')::timestamptz,now()),
      coalesce(item->'detail','{}'::jsonb),related,item_status,auth.uid(),auth.uid())
    returning * into saved;
  exception when check_violation or invalid_text_representation or numeric_value_out_of_range
    or invalid_datetime_format or datetime_field_overflow then
    raise invalid_parameter_value using message='invalid_item';
  end;
  insert into audit.match_analysis_item_versions(item_id,event_id,revision,action,snapshot,actor_profile_id)
  values(saved.id,saved.event_id,1,'created',to_jsonb(saved),auth.uid());
  -- A new structure replaces the ones it names.
  if item_kind='structure' and cardinality(related)>0 then
    perform internal.match_analysis_replace_structures(target_event_id, related);
  end if;
  return internal.match_analysis_item_json(saved);
end$$;

create or replace function internal.match_analysis_replace_structures(target_event_id uuid, ids uuid[])
returns void language plpgsql security definer set search_path='' as $$
declare old core.match_analysis_items;
begin
  for old in update core.match_analysis_items set status='replaced',revision=revision+1,updated_at=now(),updated_by=auth.uid()
    where event_id=target_event_id and id=any(ids) and kind='structure' and state='active' and status is distinct from 'replaced'
    returning * loop
    insert into audit.match_analysis_item_versions(item_id,event_id,revision,action,snapshot,actor_profile_id)
    values(old.id,old.event_id,old.revision,'updated',to_jsonb(old),auth.uid());
  end loop;
end$$;

-- A change to one registration: the time (then marked manual), the
-- details, the links and the status. A stale revision is a conflict.
create or replace function internal.update_match_analysis_item_for_actor(target_item_id uuid, expected_revision bigint, changes jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare current core.match_analysis_items; saved core.match_analysis_items; next_status text; related uuid[];
begin
  select * into current from core.match_analysis_items where id=target_item_id;
  if current.id is null then raise insufficient_privilege using message='not_found'; end if;
  perform internal.match_analysis_event(current.event_id, true);
  if jsonb_typeof(changes)<>'object'
    or exists(select 1 from jsonb_object_keys(changes) k where k not in
      ('phase','period','elapsed_seconds','display_minute','detail','related_ids','status')) then
    raise invalid_parameter_value using message='invalid_item';
  end if;
  select * into current from core.match_analysis_items where id=target_item_id for update;
  if current.state<>'active' then raise invalid_parameter_value using message='item_voided'; end if;
  if current.revision<>expected_revision then raise sqlstate 'PT409' using message='stale_revision'; end if;
  next_status := case when changes ? 'status' then nullif(changes->>'status','') else current.status end;
  begin
    related := case when changes ? 'related_ids'
      then coalesce(array(select value::uuid from jsonb_array_elements_text(changes->'related_ids')),'{}')
      else current.related_ids end;
  exception when others then raise invalid_parameter_value using message='invalid_item';
  end;
  if not internal.match_analysis_status_ok(current.kind,next_status)
    or (changes ? 'detail' and not internal.match_analysis_detail_ok(changes->'detail'))
    or (current.kind in ('observation','structure') and changes ? 'phase' and nullif(changes->>'phase','') is null)
    or exists(select 1 from unnest(related) r where r=current.id or not exists(
      select 1 from core.match_analysis_items other where other.id=r and other.event_id=current.event_id)) then
    raise invalid_parameter_value using message='invalid_item';
  end if;
  if (internal.match_analysis_needs_decide(current.kind,next_status) or internal.match_analysis_needs_decide(current.kind,current.status))
    and not internal.match_analysis_can_decide(current.event_id) then
    raise insufficient_privilege using message='not_allowed';
  end if;
  begin
    update core.match_analysis_items set
      phase=case when changes ? 'phase' then nullif(changes->>'phase','') else phase end,
      period=case when changes ? 'period' then (changes->>'period')::smallint else period end,
      elapsed_seconds=case when changes ? 'elapsed_seconds' then (changes->>'elapsed_seconds')::integer else elapsed_seconds end,
      display_minute=case when changes ? 'display_minute' then nullif(changes->>'display_minute','') else display_minute end,
      clock_source=case when changes ?| array['period','elapsed_seconds','display_minute'] then 'manual' else clock_source end,
      detail=case when changes ? 'detail' then changes->'detail' else detail end,
      related_ids=related, status=next_status,
      revision=revision+1, updated_at=now(), updated_by=auth.uid()
    where id=target_item_id returning * into saved;
  exception when check_violation or invalid_text_representation or numeric_value_out_of_range then
    raise invalid_parameter_value using message='invalid_item';
  end;
  insert into audit.match_analysis_item_versions(item_id,event_id,revision,action,snapshot,actor_profile_id)
  values(saved.id,saved.event_id,saved.revision,'updated',to_jsonb(saved),auth.uid());
  return internal.match_analysis_item_json(saved);
end$$;

-- Undo and delete: the registration is voided, never removed. Voiding it
-- again is the same.
create or replace function internal.void_match_analysis_item_for_actor(target_item_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare current core.match_analysis_items; saved core.match_analysis_items;
begin
  select * into current from core.match_analysis_items where id=target_item_id;
  if current.id is null then raise insufficient_privilege using message='not_found'; end if;
  perform internal.match_analysis_event(current.event_id, true);
  select * into current from core.match_analysis_items where id=target_item_id for update;
  if current.state='voided' then return internal.match_analysis_item_json(current); end if;
  if internal.match_analysis_needs_decide(current.kind,current.status)
    and not internal.match_analysis_can_decide(current.event_id) then
    raise insufficient_privilege using message='not_allowed';
  end if;
  update core.match_analysis_items set state='voided',voided_at=now(),voided_by=auth.uid(),
    revision=revision+1,updated_at=now(),updated_by=auth.uid()
  where id=target_item_id returning * into saved;
  insert into audit.match_analysis_item_versions(item_id,event_id,revision,action,snapshot,actor_profile_id)
  values(saved.id,saved.event_id,saved.revision,'voided',to_jsonb(saved),auth.uid());
  return internal.match_analysis_item_json(saved);
end$$;

-- The team's analysis profile, for those who analyse and prepare matches.
create or replace function internal.save_team_analysis_profile_for_actor(target_team_id uuid, new_profile jsonb, expected_revision bigint)
returns bigint language plpgsql security definer set search_path='' as $$
declare team_club uuid; current_revision bigint; saved bigint;
begin
  if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
  select club_id into team_club from core.teams where id=target_team_id;
  if team_club is null or not internal.module_allows_read(team_club,'module.match_workspace')
    or not internal.actor_has_capability(team_club,target_team_id,'match.analysis') then
    raise insufficient_privilege using message='not_found';
  end if;
  if not internal.module_allows_write(team_club,'module.match_workspace') then
    raise insufficient_privilege using message='read_only';
  end if;
  if not internal.actor_has_capability(team_club,target_team_id,'match.plan') then
    raise insufficient_privilege using message='not_allowed';
  end if;
  if jsonb_typeof(coalesce(new_profile,'null'))<>'object' or length(new_profile::text)>65536 then
    raise invalid_parameter_value using message='invalid_profile';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(target_team_id::text, 7));
  select revision into current_revision from core.team_analysis_profiles where team_id=target_team_id;
  if coalesce(current_revision,0)<>coalesce(expected_revision,0) then
    raise sqlstate 'PT409' using message='stale_revision';
  end if;
  insert into core.team_analysis_profiles(team_id,club_id,profile,updated_by)
  values(target_team_id,team_club,new_profile,auth.uid())
  on conflict(team_id) do update set profile=excluded.profile,revision=core.team_analysis_profiles.revision+1,
    updated_by=excluded.updated_by,updated_at=now()
  returning revision into saved;
  return saved;
end$$;

-- Realtime ------------------------------------------------------------------

create or replace function internal.broadcast_match_analysis_invalidation()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform realtime.send(jsonb_build_object('event_id',new.event_id),'invalidate','match:analysis:'||new.event_id::text,true);
  return null;
end$$;
create trigger match_analysis_items_live after insert or update on core.match_analysis_items
for each row execute function internal.broadcast_match_analysis_invalidation();

create or replace function internal.actor_can_subscribe_match_analysis_topic(target_event_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
  select auth.uid() is not null and exists(select 1 from core.events event_row
    where event_row.id=target_event_id and event_row.event_type='match'
      and internal.module_allows_read(event_row.club_id,'module.match_workspace'))
    and internal.actor_has_event_capability(target_event_id,'match.analysis')
$$;
create policy teamzone_match_analysis_broadcast_select on realtime.messages for select to authenticated using(
  realtime.messages.extension='broadcast' and (select realtime.topic()) ~ '^match:analysis:[0-9a-fA-F-]{36}$'
  and internal.actor_can_subscribe_match_analysis_topic(
    substring((select realtime.topic()) from '^match:analysis:([0-9a-fA-F-]{36})$')::uuid));

-- API -----------------------------------------------------------------------

create or replace function api.get_match_analysis(p_event_id uuid, p_since timestamptz default null) returns jsonb
language sql stable security invoker set search_path='' as $$ select internal.get_match_analysis_for_actor(p_event_id,p_since) $$;
create or replace function api.record_match_analysis_item(p_event_id uuid, p_item jsonb) returns jsonb
language sql security invoker set search_path='' as $$ select internal.record_match_analysis_item_for_actor(p_event_id,p_item) $$;
create or replace function api.update_match_analysis_item(p_item_id uuid, p_expected_revision bigint, p_changes jsonb) returns jsonb
language sql security invoker set search_path='' as $$ select internal.update_match_analysis_item_for_actor(p_item_id,p_expected_revision,p_changes) $$;
create or replace function api.void_match_analysis_item(p_item_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select internal.void_match_analysis_item_for_actor(p_item_id) $$;
create or replace function api.save_team_analysis_profile(p_team_id uuid, p_profile jsonb, p_expected_revision bigint) returns bigint
language sql security invoker set search_path='' as $$ select internal.save_team_analysis_profile_for_actor(p_team_id,p_profile,p_expected_revision) $$;

revoke all on function
  internal.match_analysis_event(uuid,boolean), internal.match_analysis_can_decide(uuid),
  internal.match_analysis_item_json(core.match_analysis_items), internal.match_analysis_status_ok(text,text),
  internal.match_analysis_needs_decide(text,text), internal.match_analysis_detail_ok(jsonb),
  internal.get_match_analysis_for_actor(uuid,timestamptz), internal.record_match_analysis_item_for_actor(uuid,jsonb),
  internal.match_analysis_replace_structures(uuid,uuid[]), internal.update_match_analysis_item_for_actor(uuid,bigint,jsonb),
  internal.void_match_analysis_item_for_actor(uuid), internal.save_team_analysis_profile_for_actor(uuid,jsonb,bigint),
  internal.broadcast_match_analysis_invalidation(), internal.actor_can_subscribe_match_analysis_topic(uuid),
  api.get_match_analysis(uuid,timestamptz), api.record_match_analysis_item(uuid,jsonb),
  api.update_match_analysis_item(uuid,bigint,jsonb), api.void_match_analysis_item(uuid),
  api.save_team_analysis_profile(uuid,jsonb,bigint)
from public, anon, authenticated;
grant execute on function
  internal.match_analysis_event(uuid,boolean), internal.match_analysis_can_decide(uuid),
  internal.match_analysis_item_json(core.match_analysis_items), internal.match_analysis_status_ok(text,text),
  internal.match_analysis_needs_decide(text,text), internal.match_analysis_detail_ok(jsonb),
  internal.get_match_analysis_for_actor(uuid,timestamptz), internal.record_match_analysis_item_for_actor(uuid,jsonb),
  internal.match_analysis_replace_structures(uuid,uuid[]), internal.update_match_analysis_item_for_actor(uuid,bigint,jsonb),
  internal.void_match_analysis_item_for_actor(uuid), internal.save_team_analysis_profile_for_actor(uuid,jsonb,bigint),
  internal.actor_can_subscribe_match_analysis_topic(uuid),
  api.get_match_analysis(uuid,timestamptz), api.record_match_analysis_item(uuid,jsonb),
  api.update_match_analysis_item(uuid,bigint,jsonb), api.void_match_analysis_item(uuid),
  api.save_team_analysis_profile(uuid,jsonb,bigint)
to authenticated;
