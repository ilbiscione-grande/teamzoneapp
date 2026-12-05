-- Beslutspaket 14, PRD-06 (produktägaren 2026-12-05): att länka en tavla
-- från Tacticsboard till lagets träningar och matchplaner kräver att den som
-- länkar har Tacticsboard, med eget abonnemang eller som ledare i ett lag med
-- lagplats (internal.actor_has_tacticsboard). Tidigare krävdes inget.
--
-- Bara nya länkar spärras: tavlor som redan är länkade får sparas om, flyttas
-- och tas bort, och alla som såg dem ser dem som förut. Svaret är samma
-- tacticsboard_locked som i Tacticsboard.

do $patch$
declare
  definition text;
  anchor text;
begin
  -- Träning: en tavla på ett block som blocket inte redan hade.
  definition := pg_get_functiondef('internal.save_training_session_roster_for_actor(uuid,bigint,text,text,boolean,jsonb,jsonb)'::regprocedure);
  anchor := '  perform internal.save_training_session_blocks_for_actor(';
  if position(anchor in definition) = 0 then raise exception 'save_training_session_roster_for_actor changed'; end if;
  execute replace(definition, anchor,
'  -- A board the session did not already have needs Tacticsboard (PRD-06).
  if jsonb_typeof(session_blocks) = ''array'' and not internal.actor_has_tacticsboard() and exists (
    select 1 from jsonb_array_elements(session_blocks) entry
    where jsonb_typeof(entry.value->''board'') = ''object''
      and not exists (select 1 from core.training_blocks linked
        where linked.event_id = (internal.training_session_event(target_event_id)).id
          and linked.board_source = entry.value->''board''->>''source''
          and linked.board_ref = (entry.value->''board''->>''ref'')::uuid
          and linked.board_id = entry.value->''board''->>''board_id'')) then
    raise insufficient_privilege using message = ''tacticsboard_locked'';
  end if;
' || anchor);

  -- Matchplan: varje ny tavla.
  definition := pg_get_functiondef('internal.add_match_plan_board_for_actor(uuid,uuid,text,boolean)'::regprocedure);
  anchor := '  select * into project from core.tactics_projects where id = target_project_id;';
  if position(anchor in definition) = 0 then raise exception 'add_match_plan_board_for_actor changed'; end if;
  execute replace(definition, anchor,
'  if not internal.actor_has_tacticsboard() then raise insufficient_privilege using message = ''tacticsboard_locked''; end if;
' || anchor);
end
$patch$;

notify pgrst, 'reload schema';
