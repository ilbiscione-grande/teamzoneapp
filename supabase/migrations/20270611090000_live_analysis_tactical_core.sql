-- Live Analysis, tactical core 1.0 (2026-12-14, approved by the user the
-- same day; docs/implementation/live-analysis-tactical-core.md).
--
-- 1. The deep evaluation (spec §25): execution Ja / Delvis / Nej / Oklart
--    (good, partly, poor, unclear) and situations 1, 2, 3, 4, 5+ or
--    Oklart. Oklart execution is kept apart from not registered (null);
--    both count as insufficiently tested. The old values stay valid.
-- 2. An experience remembers the solution's variant (variant_key), so
--    history belongs to the right variant (§26).
-- 3. One content version per match, for every leader (approval point
--    11): the first analysis item that names its content locks the match
--    to that version and to the server packages active then. Every later
--    item must name the same version (else PT409
--    content_version_conflict), and get_analysis_content returns the
--    locked packages, also after a newer one is imported.
--
-- Additive: two checks widened, one column, one table, one trigger,
-- functions replaced. No row is changed or removed; every row valid before
-- is valid after. Matches analysed before this lock themselves at their
-- next item.

alter table core.tactical_experiences drop constraint tactical_experiences_execution_check;
alter table core.tactical_experiences add constraint tactical_experiences_execution_check
  check(execution in ('good','partly','poor','unclear'));
alter table core.tactical_experiences drop constraint tactical_experiences_situations_check;
alter table core.tactical_experiences add constraint tactical_experiences_situations_check
  check(situations in ('0','1-2','3-5','6+','1','2','3','4','5+','unclear'));
alter table core.tactical_experiences add column variant_key text
  check(variant_key ~ '^[a-z0-9][a-z0-9_.-]{0,79}$');

create or replace function internal.tactical_classification(result text, execution text, situations text)
returns text language sql immutable set search_path='' as $$
  select case
    when result='too_early' or situations='0' then 'insufficient_data'
    when execution='poor' then 'not_fair_test'
    when execution is null or execution='unclear' then 'insufficiently_tested'
    when result='working' then 'positive'
    when execution='partly' then 'insufficiently_tested'
    when result='partly' then 'adjust'
    else 'reconsider'
  end
$$;

create or replace function internal.tactical_experience_json(row_ core.tactical_experiences)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object('id',row_.id,'team_id',row_.team_id,'event_id',row_.event_id,
    'decision_item_id',row_.decision_item_id,'evaluation_item_id',row_.evaluation_item_id,
    'opponent',row_.opponent,'match_date',row_.match_date,'period',row_.period,'minute',row_.minute,
    'score',row_.score,'response_key',row_.response_key,'response_version',row_.response_version,
    'variant_key',row_.variant_key,
    'instruction',row_.instruction,'own',row_.own,'factors',to_jsonb(row_.factors),
    'observations',row_.observations,'expected_effect',row_.expected_effect,'result',row_.result,
    'execution',row_.execution,'situations',row_.situations,'effects',to_jsonb(row_.effects),
    'side_effects',to_jsonb(row_.side_effects),'next_step',row_.next_step,'comment',row_.comment,
    'classification',row_.classification,'content_version',row_.content_version,
    'revision',row_.revision,'updated_at',row_.updated_at)
$$;

-- As in 20270610090000, with the variant.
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
    opponent,match_date,period,minute,score,response_key,response_version,variant_key,instruction,own,factors,
    observations,expected_effect,result,execution,situations,effects,side_effects,next_step,comment,
    classification,content_version,created_by,updated_by)
  values(decision.club_id,decision.team_id,decision.event_id,decision.id,evaluation.id,
    event_row.opponent_name,(event_row.starts_at at time zone 'Europe/Stockholm')::date,
    coalesce(evaluation.period,decision.period),coalesce(evaluation.display_minute,decision.display_minute),
    case when jsonb_typeof(context->'score')='object' then context->'score' else '{}'::jsonb end,
    decision.detail->>'response',
    case when jsonb_typeof(decision.detail->'version')='number' then (decision.detail->>'version')::integer end,
    nullif(coalesce(decision.detail->>'variant',context->>'variant'),''),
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
    content_version=excluded.content_version,variant_key=excluded.variant_key,
    updated_by=auth.uid(),updated_at=now(),revision=t.revision+1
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

-- 3. The match's content version.
create table core.match_analysis_content_locks(
  event_id uuid primary key references core.events(id) on delete cascade,
  content_key text not null check(char_length(content_key) between 1 and 200),
  package_ids uuid[] not null default '{}' check(cardinality(package_ids)<=20),
  locked_by uuid references core.profiles(id),
  locked_at timestamptz not null default now()
);
alter table core.match_analysis_content_locks enable row level security;
revoke all on core.match_analysis_content_locks from public, anon, authenticated;

-- The server packages a match is analysed with now.
create or replace function internal.analysis_content_active_ids(event_row core.events)
returns uuid[] language sql stable security definer set search_path='' as $$
  select coalesce(array_agg(p.id order by array_position(array['global','club','team'],p.scope),
      p.package_key,p.imported_at),'{}')
  from core.analysis_content_packages p
  where p.status='active' and (p.scope='global'
    or (p.scope='club' and p.club_id=event_row.club_id)
    or (p.scope='team' and p.team_id=event_row.owning_team_id))
$$;

-- Runs inside record_match_analysis_item, which holds the match's
-- advisory lock: two first items cannot both lock.
create or replace function internal.match_analysis_content_lock()
returns trigger language plpgsql security definer set search_path='' as $$
declare lock_ core.match_analysis_content_locks; event_row core.events;
begin
  if coalesce(new.detail->>'content','')='' then return new; end if;
  select * into lock_ from core.match_analysis_content_locks where event_id=new.event_id;
  if lock_.event_id is null then
    select * into event_row from core.events where id=new.event_id;
    insert into core.match_analysis_content_locks(event_id,content_key,package_ids,locked_by)
    values(new.event_id,new.detail->>'content',internal.analysis_content_active_ids(event_row),new.created_by);
    return new;
  end if;
  if lock_.content_key<>new.detail->>'content' then
    raise sqlstate 'PT409' using message='content_version_conflict';
  end if;
  return new;
end$$;

create trigger match_analysis_items_content_lock before insert on core.match_analysis_items
for each row execute function internal.match_analysis_content_lock();

-- The match's packages: the locked ones once locked (whatever has been
-- imported since), else the active ones. `locked` is the version every
-- item of the match must name.
create or replace function internal.get_analysis_content_for_actor(target_event_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare event_row core.events; lock_ core.match_analysis_content_locks; ids uuid[];
begin
  event_row := internal.match_analysis_event(target_event_id, false);
  select * into lock_ from core.match_analysis_content_locks where event_id=event_row.id;
  ids := case when lock_.event_id is null then internal.analysis_content_active_ids(event_row)
    else lock_.package_ids end;
  return jsonb_build_object('event_id',event_row.id,'locked',lock_.content_key,'packages',coalesce((
    select jsonb_agg(jsonb_build_object('id',p.id,'scope',p.scope,'key',p.package_key,'version',p.version,
        'checksum',p.checksum,'content',p.content)
      order by array_position(ids,p.id))
    from core.analysis_content_packages p where p.id=any(ids)),'[]'::jsonb));
end$$;

revoke all on function internal.analysis_content_active_ids(core.events),
  internal.match_analysis_content_lock() from public, anon, authenticated;
