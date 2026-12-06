-- Live Analysis 2.0, step 3b (2026-12-06): the tactical experience bank.
--
-- One row per evaluated decision (§17): the match, the moment, the
-- opponent's picture (the answers the decision was made on and the
-- tactical factors they point to), the solution and its version, what
-- was expected and seen, how it was carried out, in how many situations,
-- negative side effects, what was decided next, and a comment.
--
-- The server takes everything it can from the registrations themselves
-- (the decision and its deep evaluation); the device adds only what needs
-- the content package: factors, which effects were negative, the expected
-- effect's text. Saving again for the same decision updates the row.
--
-- Classification (§16) is computed here, from effect × carried out ×
-- situations, so every device and later report agrees on it:
--   positive              worked, carried out well or partly
--   adjust                worked partly, carried out well
--   reconsider            did not work, carried out well
--   insufficiently_tested did not work fully and was carried out only
--                         partly, or how it was carried out is unknown
--   not_fair_test         not carried out (poor)
--   insufficient_data     no relevant situations, or too early to say
-- Only positive, adjust and reconsider count as tests (§18).
--
-- Access only through the RPCs. Saving needs the match's analysis right
-- (match.analysis) and a writable workspace; reading needs match.analysis
-- for the team, or club.teams.read (Sportansvarig) in the club. Never
-- across clubs (§21). An experience whose evaluation was undone is not
-- listed. Additive: no existing data is touched.

create table core.tactical_experiences(
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references core.clubs(id) on delete cascade,
  team_id uuid not null references core.teams(id) on delete cascade,
  event_id uuid references core.events(id) on delete set null,
  decision_item_id uuid not null unique,
  evaluation_item_id uuid not null,
  opponent text check(char_length(opponent)<=160),
  match_date date,
  period smallint check(period between 1 and 6),
  minute text check(char_length(minute)<=10),
  score jsonb not null default '{}'::jsonb check(jsonb_typeof(score)='object'),
  response_key text not null check(response_key ~ '^[a-z0-9][a-z0-9_.-]{0,79}$'),
  response_version integer,
  instruction text check(char_length(instruction)<=500),
  own boolean not null default false,
  factors text[] not null default '{}' check(cardinality(factors)<=100),
  observations jsonb not null default '{}'::jsonb check(jsonb_typeof(observations)='object'
    and octet_length(observations::text)<=4096),
  own_setup jsonb not null default '{}'::jsonb check(jsonb_typeof(own_setup)='object'
    and octet_length(own_setup::text)<=2048),
  expected_effect text check(char_length(expected_effect)<=500),
  result text not null check(result in ('working','partly','not_working','too_early')),
  execution text check(execution in ('good','partly','poor')),
  situations text check(situations in ('0','1-2','3-5','6+')),
  effects text[] not null default '{}' check(cardinality(effects)<=30),
  side_effects text[] not null default '{}' check(cardinality(side_effects)<=30),
  next_step text check(next_step in ('keep','change','stop')),
  comment text check(char_length(comment)<=500),
  classification text not null check(classification in ('positive','adjust','reconsider',
    'insufficiently_tested','not_fair_test','insufficient_data')),
  content_version text check(char_length(content_version)<=120),
  created_by uuid not null references core.profiles(id),
  created_at timestamptz not null default now(),
  updated_by uuid not null references core.profiles(id),
  updated_at timestamptz not null default now(),
  revision bigint not null default 1
);
create index tactical_experiences_team on core.tactical_experiences(team_id, response_key);
create index tactical_experiences_club on core.tactical_experiences(club_id);
alter table core.tactical_experiences enable row level security;
revoke all on core.tactical_experiences from public, anon, authenticated;

-- §16, in one place.
create or replace function internal.tactical_classification(result text, execution text, situations text)
returns text language sql immutable set search_path='' as $$
  select case
    when result='too_early' or situations='0' then 'insufficient_data'
    when execution='poor' then 'not_fair_test'
    when execution is null then 'insufficiently_tested'
    when result='working' then 'positive'
    when execution='partly' then 'insufficiently_tested'
    when result='partly' then 'adjust'
    else 'reconsider'
  end
$$;

-- An id list from the device: known-looking ids only, at most [most].
create or replace function internal.tactical_ids(value jsonb, most integer)
returns text[] language plpgsql immutable set search_path='' as $$
declare found text[];
begin
  if value is null or jsonb_typeof(value)='null' then return '{}'; end if;
  if jsonb_typeof(value)<>'array' or jsonb_array_length(value)>most
    or exists(select 1 from jsonb_array_elements(value) v
      where jsonb_typeof(v)<>'string' or v#>>'{}' !~ '^[a-z0-9][a-z0-9_.-]{0,79}$') then
    raise invalid_parameter_value using message='invalid_experience';
  end if;
  select coalesce(array_agg(distinct v),'{}') into found from jsonb_array_elements_text(value) v;
  return found;
end$$;

create or replace function internal.tactical_experience_json(row_ core.tactical_experiences)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object('id',row_.id,'team_id',row_.team_id,'event_id',row_.event_id,
    'decision_item_id',row_.decision_item_id,'evaluation_item_id',row_.evaluation_item_id,
    'opponent',row_.opponent,'match_date',row_.match_date,'period',row_.period,'minute',row_.minute,
    'score',row_.score,'response_key',row_.response_key,'response_version',row_.response_version,
    'instruction',row_.instruction,'own',row_.own,'factors',to_jsonb(row_.factors),
    'observations',row_.observations,'expected_effect',row_.expected_effect,'result',row_.result,
    'execution',row_.execution,'situations',row_.situations,'effects',to_jsonb(row_.effects),
    'side_effects',to_jsonb(row_.side_effects),'next_step',row_.next_step,'comment',row_.comment,
    'classification',row_.classification,'content_version',row_.content_version,
    'revision',row_.revision,'updated_at',row_.updated_at)
$$;

-- Saves the experience of [decision] as its deep [evaluation] gives it.
-- [extra]: factors, side_effects (ids among the evaluation's effects),
-- expected_effect, content_version.
create or replace function internal.save_tactical_experience_for_actor(
  decision_id uuid, evaluation_id uuid, extra jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  decision core.match_analysis_items; evaluation core.match_analysis_items;
  event_row core.events; context jsonb; effects text[]; side text[]; saved core.tactical_experiences;
begin
  if extra is null or jsonb_typeof(extra)<>'object' then
    raise invalid_parameter_value using message='invalid_experience';
  end if;
  select * into decision from core.match_analysis_items where id=decision_id;
  if decision.id is null then raise insufficient_privilege using message='not_found'; end if;
  event_row := internal.match_analysis_event(decision.event_id, true);
  select * into evaluation from core.match_analysis_items where id=evaluation_id;
  if decision.kind<>'decision' or decision.state<>'active'
    or evaluation.id is null or evaluation.kind<>'evaluation' or evaluation.state<>'active'
    or evaluation.event_id<>decision.event_id or not decision.id=any(evaluation.related_ids)
    or evaluation.detail->>'type' is distinct from 'deep' then
    raise invalid_parameter_value using message='invalid_experience';
  end if;
  context := coalesce(decision.detail->'context','{}'::jsonb);
  effects := internal.tactical_ids(evaluation.detail->'effects', 30);
  side := internal.tactical_ids(extra->'side_effects', 30);
  if not side <@ effects then raise invalid_parameter_value using message='invalid_experience'; end if;
  if char_length(coalesce(extra->>'expected_effect',''))>500
    or char_length(coalesce(extra->>'content_version',''))>120 then
    raise invalid_parameter_value using message='invalid_experience';
  end if;

  insert into core.tactical_experiences as t(club_id,team_id,event_id,decision_item_id,evaluation_item_id,
    opponent,match_date,period,minute,score,response_key,response_version,instruction,own,factors,observations,
    expected_effect,result,execution,situations,effects,side_effects,next_step,comment,classification,
    content_version,created_by,updated_by)
  values(decision.club_id,decision.team_id,decision.event_id,decision.id,evaluation.id,
    event_row.opponent_name,(event_row.starts_at at time zone 'Europe/Stockholm')::date,
    coalesce(evaluation.period,decision.period),coalesce(evaluation.display_minute,decision.display_minute),
    case when jsonb_typeof(context->'score')='object' then context->'score' else '{}'::jsonb end,
    decision.detail->>'response',
    case when jsonb_typeof(decision.detail->'version')='number' then (decision.detail->>'version')::integer end,
    left(decision.detail->>'instruction',500),coalesce((decision.detail->>'own')::boolean,false),
    internal.tactical_ids(extra->'factors',100),
    case when jsonb_typeof(context->'answers')='object' and octet_length((context->'answers')::text)<=4096
      then context->'answers' else '{}'::jsonb end,
    nullif(extra->>'expected_effect',''),evaluation.status,evaluation.detail->>'execution',
    evaluation.detail->>'situations',effects,side,evaluation.detail->>'decision',
    left(evaluation.detail->>'note',500),
    internal.tactical_classification(evaluation.status,evaluation.detail->>'execution',evaluation.detail->>'situations'),
    nullif(coalesce(extra->>'content_version',evaluation.detail->>'content'),''),auth.uid(),auth.uid())
  on conflict(decision_item_id) do update set evaluation_item_id=excluded.evaluation_item_id,
    period=excluded.period,minute=excluded.minute,instruction=excluded.instruction,factors=excluded.factors,
    expected_effect=excluded.expected_effect,result=excluded.result,execution=excluded.execution,
    situations=excluded.situations,effects=excluded.effects,side_effects=excluded.side_effects,
    next_step=excluded.next_step,comment=excluded.comment,classification=excluded.classification,
    content_version=excluded.content_version,updated_by=auth.uid(),updated_at=now(),revision=t.revision+1
  returning * into saved;
  return internal.tactical_experience_json(saved);
exception when check_violation then
  raise invalid_parameter_value using message='invalid_experience';
end$$;

-- A team's experiences, newest first, optionally of some solutions only.
create or replace function internal.list_tactical_experiences_for_actor(target_team_id uuid, response_keys text[])
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare team_row core.teams;
begin
  if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
  select * into team_row from core.teams where id=target_team_id;
  if team_row.id is null or not internal.module_allows_read(team_row.club_id,'module.match_workspace')
    or not (internal.actor_has_capability(team_row.club_id,team_row.id,'match.analysis')
      or internal.actor_has_capability(team_row.club_id,null,'club.teams.read')) then
    raise insufficient_privilege using message='not_found';
  end if;
  return coalesce((
    select jsonb_agg(internal.tactical_experience_json(t) order by t.match_date desc nulls last, t.updated_at desc)
    from core.tactical_experiences t
    join core.match_analysis_items e on e.id=t.evaluation_item_id and e.state='active'
    where t.team_id=team_row.id and t.club_id=team_row.club_id
      and (response_keys is null or t.response_key=any(response_keys))),'[]'::jsonb);
end$$;

create or replace function api.save_tactical_experience(p_decision_item_id uuid, p_evaluation_item_id uuid, p_extra jsonb)
returns jsonb language sql security invoker set search_path='' as
$$ select internal.save_tactical_experience_for_actor(p_decision_item_id, p_evaluation_item_id, p_extra) $$;

create or replace function api.list_tactical_experiences(p_team_id uuid, p_response_keys text[] default null)
returns jsonb language sql stable security invoker set search_path='' as
$$ select internal.list_tactical_experiences_for_actor(p_team_id, p_response_keys) $$;

revoke all on function
  internal.tactical_classification(text,text,text), internal.tactical_ids(jsonb,integer),
  internal.tactical_experience_json(core.tactical_experiences),
  internal.save_tactical_experience_for_actor(uuid,uuid,jsonb),
  internal.list_tactical_experiences_for_actor(uuid,text[]),
  api.save_tactical_experience(uuid,uuid,jsonb), api.list_tactical_experiences(uuid,text[])
from public, anon, authenticated;
grant execute on function
  internal.tactical_classification(text,text,text), internal.tactical_ids(jsonb,integer),
  internal.tactical_experience_json(core.tactical_experiences),
  internal.save_tactical_experience_for_actor(uuid,uuid,jsonb),
  internal.list_tactical_experiences_for_actor(uuid,text[]),
  api.save_tactical_experience(uuid,uuid,jsonb), api.list_tactical_experiences(uuid,text[])
to authenticated;
