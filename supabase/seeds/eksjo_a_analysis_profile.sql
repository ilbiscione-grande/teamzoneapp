-- IF Eksjö Fotboll's A team: its play idea in the analysis profile
-- (live analysis step 3d, docs/implementation/live-analysis.md, decision 5).
--
-- Team data, not a default: only this team gets it, from the reference
-- profile in the specification "TeamZone – Live Match Analysis" (section 9):
-- base formation 1-4-3-3, established attack normally 3-2-5, the three
-- principles, the guiding principle and the team's own commands. The
-- commands' meanings and any press traps or attack patterns are for the
-- team to fill in in the app (Taktik → Lagets spelidé).
--
-- Run once per database, in the Supabase SQL editor or with
-- `supabase db query`. Safe to run again: what the team has already set in
-- its profile wins over these values (the profile's other keys are kept).
-- Finds the team by club and team name, so the same script serves the test
-- and the live database; it does nothing unless exactly one team matches.

do $eksjo$
declare
  target record;
  seed jsonb := jsonb_build_object(
    'base_formation', '1-4-3-3',
    'formations', jsonb_build_object(
      'our_attack', jsonb_build_object(
        'formation', '3-2-5',
        'note', 'Normalt 3-2-5: den defensiva mittfältaren kan falla ned '
          'mellan mittbackarna och ytterbackarna tar högre positioner.'
      )
    ),
    'principles', jsonb_build_array(
      jsonb_build_object('id', 'eksjo-principle-tempo', 'text', 'Kontrollera tempot.'),
      jsonb_build_object('id', 'eksjo-principle-transitions', 'text', 'Utnyttja omställningar.'),
      jsonb_build_object('id', 'eksjo-principle-defending', 'text', 'Positivt försvarsspel.')
    ),
    'guiding_principle', 'Spela så långt framåt som möjligt, men kontrollerat.',
    'commands', (
      select jsonb_agg(jsonb_build_object('id', 'eksjo-command-' || ordinality, 'text', command) order by ordinality)
      from unnest(array[
        'Sex hög', 'Sex låg', 'Driv', 'Locka', 'Bakom', 'Isolera', 'Vänd',
        'Fälla kant', 'Fälla mitten', 'Andraboll', 'Säkra'
      ]) with ordinality as item(command, ordinality)
    )
  );
begin
  select t.id, t.club_id into target
  from core.teams t join core.clubs c on c.id = t.club_id
  where c.name = 'IF Eksjö Fotboll' and t.name = 'A';
  if not found or (
    select count(*) from core.teams t join core.clubs c on c.id = t.club_id
    where c.name = 'IF Eksjö Fotboll' and t.name = 'A'
  ) <> 1 then
    raise notice 'IF Eksjö Fotboll A: not exactly one team, nothing done';
    return;
  end if;

  insert into core.team_analysis_profiles(team_id, club_id, profile)
  values (target.id, target.club_id, seed)
  on conflict (team_id) do update
    set profile = seed || core.team_analysis_profiles.profile,
        revision = core.team_analysis_profiles.revision + 1,
        updated_at = now();
  raise notice 'IF Eksjö Fotboll A: play idea set on team %', target.id;
end
$eksjo$;
