-- Decision package 14, step 5b (2026-12-04): ROL-07 Sportansvarig.
--
-- A new club right club.teams.read (Sportansvarig/ungdomsansvarig) reads
-- every team's activities in the club, with squad, attendance, preparation
-- and follow-up, the plan the team shares, and Säsongsplanering read-only.
-- It changes nothing and sees no sensitive player data: no talks, survey
-- answers, attributes, injuries or per-player load (those need
-- player.sensitive or development.manage in the team, as before).
-- It is given on Klubbens roller, as the subrole Sportansvarig.

-- Klubbens roller.
create or replace function internal.club_permission_catalog()
returns text[] language sql immutable set search_path='' as $$
 select array['club.admin','club.register.manage','club.teams.read','publication.manage','club.messaging.manage',
  'club.referees.manage','club.referees.pay','club.safeguarding.manage','message.moderate',
  'club.billing.manage','economy.read','economy.post','economy.approve']::text[]
$$;

-- Activities: a team's event is readable for club.teams.read in its club.
create or replace function internal.actor_reads_club_teams_event(target_event_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from core.events event_row
  where event_row.id=target_event_id
   and internal.actor_has_capability(event_row.club_id,null,'club.teams.read'))
$$;

do $do$ declare definition text; patched text;
begin
 definition:=pg_get_functiondef('internal.actor_can_read_event(uuid)'::regprocedure);
 patched:=replace(definition,
  'or internal.visible_as_team_event(target_event_id) and exists (',
  'or internal.visible_as_team_event(target_event_id) and (internal.actor_reads_club_teams_event(target_event_id) or exists (');
 if patched=definition then raise exception 'event read contract changed'; end if;
 patched:=regexp_replace(patched,E'\\)\\s*;\\s*\\$function\\$\\s*$',E'));\n$function$');
 if position('club_teams_event(target_event_id) or exists' in patched)=0
  or patched !~ E'\\)\\);\\n\\$function\\$$' then raise exception 'event read patch failed'; end if;
 execute patched;

 -- The plan the team shares.
 definition:=pg_get_functiondef('internal.get_shared_team_development_for_actor(uuid)'::regprocedure);
 patched:=replace(definition,
  'or internal.actor_has_capability(club, target_team_id, ''development.manage'')) then',
  'or internal.actor_has_capability(club, target_team_id, ''development.manage'')
      or internal.actor_has_capability(club, null, ''club.teams.read'')) then');
 if patched=definition then raise exception 'shared plan contract changed'; end if;
 execute patched;
end$do$;

-- Säsongsplanering read-only: the plan and a block's exercises. Writes keep
-- internal.tdp_team_club (development.manage).
create or replace function internal.tdp_read_club(target_team_id uuid)
returns uuid language plpgsql stable security definer set search_path='' as $$
declare club uuid;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select team.club_id into club from core.teams team where team.id=target_team_id;
 if club is null or not internal.module_allows_read(club,'module.team_development')
  or not (internal.actor_has_capability(club,target_team_id,'development.manage')
   or internal.actor_has_capability(club,null,'club.teams.read')) then
  raise insufficient_privilege using message='not_found';
 end if;
 return club;
end$$;

do $$ declare definition text; patched text;
begin
 definition:=pg_get_functiondef('internal.get_team_development_for_actor(uuid,uuid)'::regprocedure);
 patched:=replace(definition,'club := internal.tdp_team_club(target_team_id);',
  'club := internal.tdp_read_club(target_team_id);');
 patched:=replace(patched,'''can_edit'', internal.tdp_can_edit(club),',
  '''can_edit'', internal.tdp_can_edit(club) and internal.actor_has_capability(club, target_team_id, ''development.manage''),');
 if position('tdp_read_club(target_team_id)' in patched)=0
  or position('''development.manage''),' in patched)=0 then raise exception 'season plan contract changed'; end if;
 execute patched;
end$$;

create or replace function internal.get_team_development_block_exercises_for_actor(target_plan_id uuid,target_block_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare plan core.development_plans; block core.team_development_blocks;
begin
 select * into plan from core.development_plans
 where id=target_plan_id and plan_type='team' and season_starts_on is not null;
 if plan.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.tdp_read_club(plan.team_id);
 select * into block from core.team_development_blocks where id=target_block_id and plan_id=plan.id;
 if block.id is null then raise insufficient_privilege using message='not_found'; end if;
 return internal.tdp_block_exercises(block.id);
end$$;

revoke all on function internal.actor_reads_club_teams_event(uuid),internal.tdp_read_club(uuid)
 from public,anon,authenticated;

notify pgrst, 'reload schema';
