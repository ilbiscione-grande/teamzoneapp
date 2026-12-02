-- A board mandate belongs to the person, not to a team (product owner,
-- 2026-12-02). A mandate is registered on one of the person's roles, and a
-- person with only team roles got it on one of those ("Klubbfunktionär ·
-- Herr J"). Two things followed from that:
--   - the app's menu showed the mandate's rights only while that role was
--     chosen: a board member did not see Ekonomi in Herr A;
--   - the rights would have ended with that role, though the mandate runs.
-- Now a running mandate gives its rights while the person has any role in
-- the club, in every one of those roles, whichever role it was registered
-- on. Functions are their live versions with this change.

-- The rights a role has from its person's running mandates in the club.
create or replace function internal.assignment_mandate_capabilities(target_assignment_id uuid)
returns text[] language sql stable security definer set search_path = '' as $$
  select coalesce(array(
    select distinct capability
    from core.assignments target
    join core.assignments holder
      on holder.club_person_id = target.club_person_id
     and holder.club_id = target.club_id
    join core.board_mandates mandate
      on mandate.assignment_id = holder.id
     and mandate.club_id = holder.club_id
    cross join unnest(internal.board_office_capabilities(mandate.office)) capability
    where target.id = target_assignment_id
      and target.state = 'active'
      and target.starts_at <= now()
      and (target.ends_at is null or target.ends_at > now())
      and mandate.state = 'active'
      and mandate.starts_at <= now() and mandate.ends_at > now()
    order by 1), '{}')
$$;

CREATE OR REPLACE FUNCTION internal.actor_has_capability(target_club_id uuid, target_team_id uuid, required_capability text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select auth.uid() is not null and (exists (
    select 1
    from core.person_account_links link
    join core.assignments assignment
      on assignment.club_person_id = link.club_person_id
     and assignment.club_id = link.club_id
    join core.capability_grants grant_row
      on grant_row.assignment_id = assignment.id
     and grant_row.club_id = assignment.club_id
    where link.profile_id = auth.uid()
      and link.state = 'active'
      and assignment.state = 'active'
      and assignment.starts_at <= now()
      and (assignment.ends_at is null or assignment.ends_at > now())
      and assignment.club_id = target_club_id
      and (
        grant_row.capability = required_capability
        or (
          required_capability = 'club.memberships.manage'
          and target_team_id is not null
          and grant_row.capability = 'team.roster.manage'
          and grant_row.scope_type = 'team'
        )
      )
      and grant_row.starts_at <= now()
      and (grant_row.ends_at is null or grant_row.ends_at > now())
      and (
        (grant_row.scope_type = 'club' and grant_row.scope_id = target_club_id)
        or (grant_row.scope_type = 'team' and grant_row.scope_id = target_team_id)
      )
  ) or exists (
    -- A board mandate is the person's, whichever role it was registered on:
    -- its rights hold while it runs and the person has a role in the club.
    select 1
    from core.person_account_links link
    join core.assignments holder
      on holder.club_person_id = link.club_person_id
     and holder.club_id = link.club_id
    join core.board_mandates mandate
      on mandate.assignment_id = holder.id
     and mandate.club_id = holder.club_id
    where link.profile_id = auth.uid()
      and link.state = 'active'
      and holder.club_id = target_club_id
      and mandate.state = 'active'
      and mandate.starts_at <= now()
      and mandate.ends_at > now()
      and required_capability = any(internal.board_office_capabilities(mandate.office))
      and exists (
        select 1 from core.assignments role
        where role.club_person_id = link.club_person_id
          and role.club_id = link.club_id
          and role.state = 'active'
          and role.starts_at <= now()
          and (role.ends_at is null or role.ends_at > now()))
  ));
$function$;

revoke all on function internal.assignment_mandate_capabilities(uuid) from public, anon, authenticated;
