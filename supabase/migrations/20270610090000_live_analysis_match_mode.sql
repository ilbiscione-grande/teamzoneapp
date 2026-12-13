-- Live Analysis Matchläge, step M2 (2026-12-13).
--
-- 1. "De har ändrat sig" is shared: a flag of type `change` in an area
--    tells every leader's device to ask that area's questions again.
-- 2. A quick evaluation (one tap) is kept as a preliminary experience
--    (`preliminary`). It counts for less than a deep evaluation in the
--    ranking (on the device). One row per decision, as before: repeated
--    evaluations of the same instruction in a match are not independent
--    tests. A later quick evaluation never replaces a deep one; a deep one
--    always replaces a quick one. Too early stays insufficient_data:
--    neither positive nor negative.
--
-- Additive: two checks widened, one function replaced. No data is
-- touched; every row valid before is valid after.

alter table core.match_analysis_items drop constraint match_analysis_items_flag_shape;
alter table core.match_analysis_items add constraint match_analysis_items_flag_shape
  check(kind<>'flag' or (detail->>'type' in ('problem','opportunity','change')
    and coalesce(detail->>'area','') ~ '^[a-z0-9][a-z0-9_.-]{0,79}$'));

alter table core.tactical_experiences drop constraint tactical_experiences_classification_check;
alter table core.tactical_experiences add constraint tactical_experiences_classification_check
  check(classification in ('positive','adjust','reconsider','insufficiently_tested','not_fair_test',
    'insufficient_data','preliminary'));

-- Saves the experience of [decision] as its [evaluation] gives it: a deep
-- one as before, a quick one as preliminary.
create or replace function internal.save_tactical_experience_for_actor(
  decision_id uuid, evaluation_id uuid, extra jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  decision core.match_analysis_items; evaluation core.match_analysis_items;
  event_row core.events; context jsonb; effects text[]; side text[]; saved core.tactical_experiences;
  quick boolean; classification_ text;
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
    or coalesce(evaluation.detail->>'type','') not in ('deep','quick') then
    raise invalid_parameter_value using message='invalid_experience';
  end if;
  quick := evaluation.detail->>'type'='quick';
  classification_ := case
    when quick and evaluation.status='too_early' then 'insufficient_data'
    when quick then 'preliminary'
    else internal.tactical_classification(evaluation.status,evaluation.detail->>'execution',
      evaluation.detail->>'situations')
  end;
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
    left(evaluation.detail->>'note',500),classification_,
    nullif(coalesce(extra->>'content_version',evaluation.detail->>'content'),''),auth.uid(),auth.uid())
  on conflict(decision_item_id) do update set evaluation_item_id=excluded.evaluation_item_id,
    period=excluded.period,minute=excluded.minute,instruction=excluded.instruction,factors=excluded.factors,
    expected_effect=excluded.expected_effect,result=excluded.result,execution=excluded.execution,
    situations=excluded.situations,effects=excluded.effects,side_effects=excluded.side_effects,
    next_step=excluded.next_step,comment=excluded.comment,classification=excluded.classification,
    content_version=excluded.content_version,updated_by=auth.uid(),updated_at=now(),revision=t.revision+1
  -- A quick evaluation does not replace a deep one still standing.
  where not quick or not exists(select 1 from core.match_analysis_items e
    where e.id=t.evaluation_item_id and e.state='active' and e.detail->>'type'='deep')
  returning * into saved;
  if saved.id is null then
    select * into saved from core.tactical_experiences where decision_item_id=decision.id;
  end if;
  return internal.tactical_experience_json(saved);
exception when check_violation then
  raise invalid_parameter_value using message='invalid_experience';
end$$;
