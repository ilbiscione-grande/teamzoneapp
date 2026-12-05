-- Live analysis, step 2b: the club's tactical response bank.
--
-- A response links observations of the opponent to a possible action of
-- ours. TeamZone's general responses live in the app (as the observation
-- bank does), the team's own in its analysis profile, and the club's here,
-- so every team in the club can use them. Club admins (club.admin) keep
-- them; leaders with match.analysis read them with the match's analysis.
-- A copy of a general response keeps its `source_key`; the original is
-- never changed. Nothing is deleted: a response is archived, and the
-- registrations it led to keep the text they were made with.

create table core.club_analysis_responses(
  id uuid primary key,
  club_id uuid not null references core.clubs(id) on delete cascade,
  response jsonb not null check(jsonb_typeof(response)='object'),
  revision bigint not null default 1,
  state text not null default 'active' check(state in ('active','archived')),
  created_at timestamptz not null default now(),
  created_by uuid references core.profiles(id) on delete set null,
  updated_at timestamptz not null default now(),
  updated_by uuid references core.profiles(id) on delete set null
);
create index club_analysis_responses_club on core.club_analysis_responses(club_id) where state='active';
alter table core.club_analysis_responses enable row level security;
revoke all on core.club_analysis_responses from public, anon, authenticated;

-- A response the app can use: a name, the observations that trigger it
-- (stable keys, as on the registrations) and a sound rule. Texts are free.
create or replace function internal.club_analysis_response_ok(response jsonb)
returns boolean language sql immutable set search_path='' as $$
  select jsonb_typeof(response)='object' and length(response::text)<=16384
    and length(btrim(coalesce(response->>'name','')))between 1 and 120
    and jsonb_typeof(response->'triggers')='array'
    and jsonb_array_length(response->'triggers') between 1 and 12
    and not exists(select 1 from jsonb_array_elements(response->'triggers') t
      where jsonb_typeof(t)<>'string' or t#>>'{}' !~ '^[a-z0-9_.:-]{1,80}$')
    and coalesce(response->>'combination','all') in ('all','any')
    and coalesce(response->>'insight','opportunity') in ('opportunity','threat')
    and (response->'min_count' is null or (jsonb_typeof(response->'min_count')='number'
      and (response->>'min_count')::numeric between 1 and 30))
    and (response->'window_minutes' is null or jsonb_typeof(response->'window_minutes')='null'
      or (jsonb_typeof(response->'window_minutes')='number' and (response->>'window_minutes')::numeric between 1 and 130))
    and (response->>'phase' is null or response->>'phase' ~ '^[a-z0-9_.]{1,40}$')
    and (response->>'source_key' is null or response->>'source_key' ~ '^[a-z0-9_.:-]{1,80}$')
$$;

create or replace function internal.club_analysis_response_json(row_value core.club_analysis_responses)
returns jsonb language sql stable set search_path='' as $$
  select row_value.response || jsonb_build_object('id',row_value.id,'revision',row_value.revision,'state',row_value.state)
$$;

-- The match's analysis, now with the club's responses and whether the
-- reader may keep them (unchanged otherwise, see 20270521090000).
create or replace function internal.get_match_analysis_for_actor(target_event_id uuid, since timestamptz)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare event_row core.events; profile_row core.team_analysis_profiles;
begin
  event_row := internal.match_analysis_event(target_event_id, false);
  select * into profile_row from core.team_analysis_profiles where team_id=event_row.owning_team_id;
  return jsonb_build_object(
    'event_id',event_row.id,'team_id',event_row.owning_team_id,'club_id',event_row.club_id,'server_now',now(),
    'can_edit',event_row.archived_at is null and event_row.state<>'cancelled'
      and internal.module_allows_write(event_row.club_id,'module.match_workspace'),
    'can_decide',internal.match_analysis_can_decide(event_row.id),
    'since',since,
    'cursor',coalesce((select max(item.updated_at) from core.match_analysis_items item where item.event_id=event_row.id),since),
    'items',coalesce((select jsonb_agg(internal.match_analysis_item_json(item) order by item.received_at,item.id)
      from core.match_analysis_items item where item.event_id=event_row.id
        and (since is null or item.updated_at>since-interval '10 seconds')),'[]'::jsonb),
    'profile',coalesce(profile_row.profile,'{}'::jsonb),
    'profile_revision',coalesce(profile_row.revision,0),
    'club_responses',coalesce((select jsonb_agg(internal.club_analysis_response_json(r) order by r.created_at,r.id)
      from core.club_analysis_responses r where r.club_id=event_row.club_id and r.state='active'),'[]'::jsonb),
    'can_manage_club_responses',internal.actor_has_capability(event_row.club_id,null,'club.admin')
      and internal.module_allows_write(event_row.club_id,'module.match_workspace'));
end$$;

-- Saves one of the club's responses under the id made on the device: a
-- new one with expected revision 0, a change with the revision read. A
-- stale revision is a conflict (PT409).
create or replace function internal.save_club_analysis_response_for_actor(
  target_club_id uuid, response_id uuid, new_response jsonb, expected_revision bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
declare current core.club_analysis_responses; saved core.club_analysis_responses; clean jsonb;
begin
  if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
  if target_club_id is null or response_id is null
    or not internal.module_allows_read(target_club_id,'module.match_workspace') then
    raise insufficient_privilege using message='not_found';
  end if;
  if not internal.actor_has_capability(target_club_id,null,'club.admin') then
    raise insufficient_privilege using message='not_allowed';
  end if;
  if not internal.module_allows_write(target_club_id,'module.match_workspace') then
    raise insufficient_privilege using message='read_only';
  end if;
  if not internal.club_analysis_response_ok(new_response) then
    raise invalid_parameter_value using message='invalid_response';
  end if;
  clean := new_response - 'id' - 'revision' - 'state';
  select * into current from core.club_analysis_responses where id=response_id for update;
  if current.id is null then
    if coalesce(expected_revision,0)<>0 then raise sqlstate 'PT409' using message='stale_revision'; end if;
    insert into core.club_analysis_responses(id,club_id,response,created_by,updated_by)
    values(response_id,target_club_id,clean,auth.uid(),auth.uid()) returning * into saved;
  else
    if current.club_id<>target_club_id then raise insufficient_privilege using message='not_found'; end if;
    if current.revision<>coalesce(expected_revision,0) or current.state<>'active' then
      raise sqlstate 'PT409' using message='stale_revision';
    end if;
    update core.club_analysis_responses set response=clean,revision=revision+1,updated_at=now(),updated_by=auth.uid()
      where id=response_id returning * into saved;
  end if;
  return internal.club_analysis_response_json(saved);
end$$;

-- Takes a response out of the club's bank; it is kept, archived.
create or replace function internal.archive_club_analysis_response_for_actor(response_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare current core.club_analysis_responses; saved core.club_analysis_responses;
begin
  if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
  select * into current from core.club_analysis_responses where id=response_id for update;
  if current.id is null or not internal.module_allows_read(current.club_id,'module.match_workspace') then
    raise insufficient_privilege using message='not_found';
  end if;
  if not internal.actor_has_capability(current.club_id,null,'club.admin') then
    raise insufficient_privilege using message='not_allowed';
  end if;
  if not internal.module_allows_write(current.club_id,'module.match_workspace') then
    raise insufficient_privilege using message='read_only';
  end if;
  if current.state='archived' then return internal.club_analysis_response_json(current); end if;
  update core.club_analysis_responses set state='archived',revision=revision+1,updated_at=now(),updated_by=auth.uid()
    where id=response_id returning * into saved;
  return internal.club_analysis_response_json(saved);
end$$;

create or replace function api.save_club_analysis_response(p_club_id uuid, p_id uuid, p_response jsonb, p_expected_revision bigint)
returns jsonb language sql security invoker set search_path='' as
$$ select internal.save_club_analysis_response_for_actor(p_club_id,p_id,p_response,p_expected_revision) $$;
create or replace function api.archive_club_analysis_response(p_id uuid)
returns jsonb language sql security invoker set search_path='' as
$$ select internal.archive_club_analysis_response_for_actor(p_id) $$;

revoke all on function
  internal.club_analysis_response_ok(jsonb), internal.club_analysis_response_json(core.club_analysis_responses),
  internal.save_club_analysis_response_for_actor(uuid,uuid,jsonb,bigint),
  internal.archive_club_analysis_response_for_actor(uuid),
  api.save_club_analysis_response(uuid,uuid,jsonb,bigint), api.archive_club_analysis_response(uuid)
from public, anon, authenticated;
grant execute on function
  internal.club_analysis_response_ok(jsonb), internal.club_analysis_response_json(core.club_analysis_responses),
  internal.save_club_analysis_response_for_actor(uuid,uuid,jsonb,bigint),
  internal.archive_club_analysis_response_for_actor(uuid),
  api.save_club_analysis_response(uuid,uuid,jsonb,bigint), api.archive_club_analysis_response(uuid)
to authenticated;
