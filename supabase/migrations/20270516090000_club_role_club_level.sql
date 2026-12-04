-- Decision package 14, step 3 (2026-12-04): ROL-01 and D5.1.
--
-- The base role Klubb (club_functionary) lives at club level only. Until now
-- the one who created a club or a team got a club functionary role *in the
-- team*, which is where the team-bound functionaries came from (10 on test,
-- 2 on live). This migration
-- 1. moves every active team-bound functionary role to one club-level role
--    per person, with the same club rights (team-scoped rights go to the
--    person's leader role in that team; without one they end, which on
--    2026-12-04 concerned one test person who is a player there);
-- 2. lets the creator choose their role in the team: club admin always, plus
--    Huvudtränare, Assisterande tränare, Lagledare or no role in the team
--    (product owner 2026-12-04). Board posts are not offered: they start
--    when approved in the board register. Old clients get Huvudtränare when
--    creating a club and no team role when creating a team;
-- 3. refuses new team-bound functionary roles;
-- 4. gives every context the rights the server already counts across all
--    the person's roles in the club: club-scoped rights from every role, and
--    team-scoped rights for the context's team (not in guardian contexts,
--    which show a child's team).

-- 1. Move the team-bound functionary roles.
do $$
declare person record; club_role uuid; old_role record; team_leader uuid; dropped text[];
begin
  for person in
    select a.club_id, a.club_person_id, min(a.starts_at) first_start,
      (array_agg(a.created_by order by a.starts_at))[1] creator
    from core.assignments a
    where a.role_package = 'club_functionary' and a.team_id is not null and a.state = 'active'
      and (a.ends_at is null or a.ends_at > now())
    group by a.club_id, a.club_person_id
  loop
    select a.id into club_role from core.assignments a
    where a.club_id = person.club_id and a.club_person_id = person.club_person_id
      and a.role_package = 'club_functionary' and a.team_id is null and a.state = 'active'
      and (a.ends_at is null or a.ends_at > now())
    order by a.starts_at limit 1;
    if club_role is null then
      insert into core.assignments (club_id, team_id, club_person_id, role_package, state, starts_at, created_by)
      values (person.club_id, null, person.club_person_id, 'club_functionary', 'active',
        least(person.first_start, now()), person.creator)
      returning id into club_role;
    end if;
    for old_role in
      select a.id, a.team_id from core.assignments a
      where a.club_id = person.club_id and a.club_person_id = person.club_person_id
        and a.role_package = 'club_functionary' and a.team_id is not null and a.state = 'active'
        and (a.ends_at is null or a.ends_at > now())
    loop
      -- Club rights follow the person to the club role.
      insert into core.capability_grants (club_id, assignment_id, capability, scope_type, scope_id, starts_at, ends_at, created_by)
      select g.club_id, club_role, g.capability, g.scope_type, g.scope_id, g.starts_at, g.ends_at, g.created_by
      from core.capability_grants g
      where g.assignment_id = old_role.id and g.scope_type = 'club' and (g.ends_at is null or g.ends_at > now())
      on conflict (assignment_id, capability, scope_type, scope_id) do nothing;
      -- Team rights go to the person's leader role in that team (a team
      -- right must sit on a role in the team). Without one they end with
      -- the old role, and the audit row lists them.
      select l.id into team_leader from core.assignments l
      where l.club_id = person.club_id and l.team_id = old_role.team_id and l.club_person_id = person.club_person_id
        and l.role_package = 'leader' and l.state = 'active' and (l.ends_at is null or l.ends_at > now())
      order by l.starts_at limit 1;
      dropped := '{}';
      if team_leader is not null then
        insert into core.capability_grants (club_id, assignment_id, capability, scope_type, scope_id, starts_at, ends_at, created_by)
        select g.club_id, team_leader, g.capability, g.scope_type, g.scope_id, g.starts_at, g.ends_at, g.created_by
        from core.capability_grants g
        where g.assignment_id = old_role.id and g.scope_type = 'team' and (g.ends_at is null or g.ends_at > now())
        on conflict (assignment_id, capability, scope_type, scope_id) do nothing;
      else
        dropped := coalesce(array(select g.capability from core.capability_grants g
          where g.assignment_id = old_role.id and g.scope_type = 'team' and (g.ends_at is null or g.ends_at > now())
          order by 1), '{}');
      end if;
      update core.board_mandates set assignment_id = club_role where assignment_id = old_role.id;
      update core.assignments set state = 'ended', ends_at = now(), revision = revision + 1
      where id = old_role.id;
      insert into audit.command_events (club_id, actor_profile_id, command_type, aggregate_type, aggregate_id, aggregate_revision, metadata)
      values (person.club_id, null, 'club.functionary.moved_to_club.v1', 'assignment', old_role.id, 1,
        jsonb_build_object('team_id', old_role.team_id, 'club_assignment_id', club_role,
          'team_rights_ended', to_jsonb(dropped)));
    end loop;
  end loop;
end
$$;

-- 3. Klubb only at club level, whichever flow creates or moves the role.
create or replace function internal.enforce_functionary_club_level()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.role_package = 'club_functionary' and new.team_id is not null and new.state = 'active' then
    raise check_violation using message = 'functionary_club_level';
  end if;
  return new;
end
$$;
drop trigger if exists assignments_functionary_club_level on core.assignments;
create trigger assignments_functionary_club_level before insert or update of role_package, team_id, state
on core.assignments for each row execute function internal.enforce_functionary_club_level();

-- 2. The creator's role in the team. Returns the leader role, or null.
create or replace function internal.give_creator_team_role(target_club_id uuid, target_team_id uuid, team_role text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare actor_id uuid := auth.uid(); person_id uuid; leader_id uuid;
begin
  if team_role is null then return null; end if;
  if team_role not in ('head_coach', 'assistant_coach', 'team_manager') then
    raise invalid_parameter_value using message = 'invalid_team_role';
  end if;
  select link.club_person_id into person_id from core.person_account_links link
  where link.profile_id = actor_id and link.club_id = target_club_id and link.state = 'active'
  order by link.created_at limit 1;
  if person_id is null or not internal.actor_has_capability(target_club_id, target_team_id, 'team.leaders.manage') then
    raise insufficient_privilege using message = 'leaders_manage_required';
  end if;
  select a.id into leader_id from core.assignments a
  where a.club_id = target_club_id and a.team_id = target_team_id and a.club_person_id = person_id
    and a.role_package = 'leader' and a.state = 'active' and (a.ends_at is null or a.ends_at > now());
  if leader_id is not null then return leader_id; end if; -- a retry
  insert into core.assignments (club_id, team_id, club_person_id, role_package, state, starts_at, created_by)
  values (target_club_id, target_team_id, person_id, 'leader', 'active', now(), actor_id)
  returning id into leader_id;
  -- The title gives its template (step 2's trigger on the titles).
  insert into core.team_person_details (club_id, team_id, club_person_id, functions, main_title, updated_by)
  values (target_club_id, target_team_id, person_id, array[team_role], team_role, actor_id)
  on conflict (team_id, club_person_id) do update
  set functions = excluded.functions, main_title = excluded.main_title, updated_by = excluded.updated_by,
    revision = core.team_person_details.revision + 1, updated_at = now();
  return leader_id;
end
$$;

-- The founder is club admin at club level.
do $$ declare definition text; patched text;
begin
  definition := pg_get_functiondef('internal.create_club_with_first_team_unchecked_for_actor(text,text,uuid)'::regprocedure);
  patched := replace(definition,
    'values(club_id,team_id,club_person_id,''club_functionary'',''active'',now(),actor_id)',
    'values(club_id,null,club_person_id,''club_functionary'',''active'',now(),actor_id)');
  if patched = definition then raise exception 'club creation contract changed'; end if;
  execute patched;
  -- Support's approval of a protected club name: also at club level.
  definition := pg_get_functiondef('internal.approve_protected_name_support_case_for_admin(uuid,text,bigint,uuid)'::regprocedure);
  patched := replace(definition,
    'target_club_id,target_team_id,target_club_person_id,''club_functionary'',',
    'target_club_id,null,target_club_person_id,''club_functionary'',');
  if patched = definition then raise exception 'protected name contract changed'; end if;
  execute patched;
end
$$;

create or replace function internal.create_club_with_first_team_v2_for_actor(club_name text, team_name text,
  team_role text, idempotency_key uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare result jsonb; leader_id uuid;
begin
  if auth.uid() is null then raise insufficient_privilege using message = 'unauthenticated'; end if;
  if not internal.club_creation_allowed() then
    raise insufficient_privilege using message = 'club_creation_closed';
  end if;
  if team_role is not null and team_role not in ('head_coach', 'assistant_coach', 'team_manager') then
    raise invalid_parameter_value using message = 'invalid_team_role';
  end if;
  result := internal.create_club_with_first_team_unchecked_for_actor(club_name, team_name, idempotency_key);
  leader_id := internal.give_creator_team_role((result->>'club_id')::uuid, (result->>'team_id')::uuid, team_role);
  -- The context to open: the team when you have a role there, else the club.
  return result || jsonb_build_object('context_id', coalesce(leader_id::text, result->>'context_id'),
    'team_role', team_role);
end
$$;

-- Old clients: the founder becomes head coach, as close to before as allowed.
create or replace function internal.create_club_with_first_team_for_actor(club_name text, team_name text, idempotency_key uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  return internal.create_club_with_first_team_v2_for_actor(club_name, team_name, 'head_coach', idempotency_key);
end
$$;

-- A new team: no functionary role in it any more.
create or replace function internal.create_team_in_club_for_actor(target_club_id uuid, team_name text, idempotency_key uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare actor_id uuid := auth.uid(); normalized_team text := btrim(team_name);
  existing_result jsonb; team_id uuid;
begin
  if actor_id is null then raise insufficient_privilege using message = 'unauthenticated'; end if;
  if length(normalized_team) not between 1 and 120 then
    raise invalid_parameter_value using message = 'invalid_name';
  end if;
  if not internal.actor_has_capability(target_club_id, null, 'club.memberships.manage') then
    raise insufficient_privilege using message = 'not_found';
  end if;
  select result into existing_result from internal.command_deduplication
  where actor_profile_id = actor_id and command_type = 'organization.team.create.v1'
    and internal.command_deduplication.idempotency_key = create_team_in_club_for_actor.idempotency_key;
  if existing_result is not null then return (existing_result->>'team_id')::uuid; end if;
  insert into core.teams (club_id, name, created_by)
  values (target_club_id, normalized_team, actor_id) returning id into team_id;
  insert into internal.command_deduplication (actor_profile_id, idempotency_key, command_type, result)
  values (actor_id, idempotency_key, 'organization.team.create.v1', jsonb_build_object('team_id', team_id));
  insert into audit.command_events (club_id, actor_profile_id, command_type, aggregate_type, aggregate_id, aggregate_revision, metadata)
  values (target_club_id, actor_id, 'organization.team.create.v1', 'team', team_id, 1, '{}'::jsonb);
  return team_id;
end
$$;

create or replace function internal.create_team_in_club_v2_for_actor(target_club_id uuid, team_name text,
  team_role text, idempotency_key uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare team_id uuid;
begin
  if team_role is not null and team_role not in ('head_coach', 'assistant_coach', 'team_manager') then
    raise invalid_parameter_value using message = 'invalid_team_role';
  end if;
  team_id := internal.create_team_in_club_for_actor(target_club_id, team_name, idempotency_key);
  perform internal.give_creator_team_role(target_club_id, team_id, team_role);
  return team_id;
end
$$;

create or replace function api.create_club_with_first_team_v2(club_name text, team_name text, team_role text,
  idempotency_key uuid)
returns jsonb language sql security invoker set search_path = ''
as $$select internal.create_club_with_first_team_v2_for_actor(club_name, team_name, team_role, idempotency_key)$$;
create or replace function api.create_team_in_club_v2(target_club_id uuid, team_name text, team_role text,
  idempotency_key uuid)
returns uuid language sql security invoker set search_path = ''
as $$select internal.create_team_in_club_v2_for_actor(target_club_id, team_name, team_role, idempotency_key)$$;

revoke all on function internal.enforce_functionary_club_level(),
  internal.give_creator_team_role(uuid, uuid, text),
  internal.create_club_with_first_team_v2_for_actor(text, text, text, uuid),
  internal.create_team_in_club_v2_for_actor(uuid, text, text, uuid)
from public, anon, authenticated;
grant execute on function internal.create_club_with_first_team_v2_for_actor(text, text, text, uuid),
  internal.create_team_in_club_v2_for_actor(uuid, text, text, uuid) to authenticated;
revoke all on function api.create_club_with_first_team_v2(text, text, text, uuid),
  api.create_team_in_club_v2(uuid, text, text, uuid) from public, anon;
grant execute on function api.create_club_with_first_team_v2(text, text, text, uuid),
  api.create_team_in_club_v2(uuid, text, text, uuid) to authenticated;

-- 4. Every context carries what the server counts across your roles.
create or replace function internal.get_my_contexts_for_actor()
returns table(context_id uuid, club_id uuid, club_name text, team_id uuid, team_name text,
  role_package text, capabilities text[])
language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise insufficient_privilege using message = 'unauthenticated';
  end if;

  return query
  select
    assignment.id,
    club.id,
    club.name,
    team.id,
    team.name,
    assignment.role_package,
    internal.merge_capabilities(coalesce(array(
      select distinct capability.capability
      from core.person_account_links own_link
      join core.assignments other
        on other.club_person_id = own_link.club_person_id
       and other.club_id = own_link.club_id
      join core.capability_grants capability
        on capability.assignment_id = other.id
       and capability.club_id = other.club_id
      where own_link.profile_id = auth.uid()
        and own_link.club_id = assignment.club_id
        and own_link.state = 'active'
        and other.state = 'active'
        and other.starts_at <= now()
        and (other.ends_at is null or other.ends_at > now())
        and capability.starts_at <= now()
        and (capability.ends_at is null or capability.ends_at > now())
        and (
          (capability.scope_type = 'club' and capability.scope_id = assignment.club_id)
          or
          (capability.scope_type = 'team' and capability.scope_id = assignment.team_id
            and (assignment.role_package <> 'guardian' or other.id = assignment.id))
        )
      order by 1), array[]::text[]),
      internal.assignment_mandate_capabilities(assignment.id))
  from core.person_account_links link
  join core.assignments assignment
    on assignment.club_person_id = link.club_person_id
   and assignment.club_id = link.club_id
  join core.clubs club on club.id = assignment.club_id and club.status = 'active'
  left join core.teams team
    on team.id = assignment.team_id
   and team.club_id = assignment.club_id
   and team.status = 'active'
  where link.profile_id = auth.uid()
    and link.state = 'active'
    and assignment.state = 'active'
    and assignment.starts_at <= now()
    and (assignment.ends_at is null or assignment.ends_at > now())
    and (assignment.team_id is null or team.id is not null)
  order by club.name, team.name nulls first, assignment.id;
end;
$$;

notify pgrst, 'reload schema';
