-- Leaders can be invited like players. A person added as a leader only
-- (for example Assisterande tränare) has an active leader role in the team
-- but no active roster place, so the targeted invitation could neither
-- pick nor issue for them. Claiming already works: the account is linked to
-- the person and the leader role follows.

-- The teams a person is active in: a roster place or a leader/club
-- functionary role.
create function internal.person_active_team_ids(target_club_person_id uuid)
returns setof uuid
language sql stable security definer set search_path=''
as $$
  select assignment.team_id from core.team_assignments assignment
  where assignment.club_person_id=target_club_person_id and assignment.state='active'
    and assignment.starts_at<=now() and (assignment.ends_at is null or assignment.ends_at>now())
  union
  select role.team_id from core.assignments role
  where role.club_person_id=target_club_person_id and role.team_id is not null
    and role.role_package in ('leader','club_functionary') and role.state='active'
    and role.starts_at<=now() and (role.ends_at is null or role.ends_at>now())
$$;

create or replace function internal.actor_may_invite_person(target_club_person_id uuid)
returns boolean
language sql stable security definer set search_path=''
as $$
  select exists (
    select 1 from core.club_people person
    where person.id = target_club_person_id and person.status = 'active'
      and (
        internal.actor_has_capability(person.club_id, null, 'club.memberships.manage')
        or exists (
          select 1 from internal.person_active_team_ids(person.id) as team(id)
          where internal.actor_has_capability(person.club_id, team.id, 'team.roster.manage')
             or internal.actor_has_capability(person.club_id, team.id, 'club.memberships.manage')
        )
      )
  )
$$;

create or replace function internal.issue_roster_invite_for_actor(
  target_club_person_id uuid, raw_token text, expires_at timestamptz, idempotency_key uuid)
returns uuid
language plpgsql security definer set search_path to '', 'extensions'
as $function$
declare
  actor_id uuid := auth.uid(); target_club_id uuid; invite_id uuid;
  existing_result jsonb; actor_may_invite boolean := false;
begin
  if actor_id is null then raise insufficient_privilege using message = 'unauthenticated'; end if;
  select club_id into target_club_id from core.club_people
  where id = target_club_person_id and status = 'active';
  if target_club_id is not null then
    actor_may_invite :=
      internal.actor_has_capability(target_club_id, null, 'club.admin')
      or exists (
        select 1 from internal.person_active_team_ids(target_club_person_id) as team(id)
        where internal.actor_has_capability(target_club_id, team.id, 'team.roster.manage')
           or internal.actor_has_capability(target_club_id, team.id, 'club.admin')
      );
  end if;
  if target_club_id is null or not actor_may_invite then
    raise insufficient_privilege using message = 'not_found';
  end if;
  if length(raw_token) < 32 or expires_at <= now() or expires_at > now() + interval '14 days' then
    raise invalid_parameter_value using message = 'invalid_input';
  end if;
  select result into existing_result from internal.command_deduplication
  where actor_profile_id = actor_id and command_type = 'roster.invite.issue.v1'
    and internal.command_deduplication.idempotency_key = issue_roster_invite_for_actor.idempotency_key;
  if existing_result is not null then return (existing_result ->> 'invite_id')::uuid; end if;
  insert into core.roster_invites(club_id, club_person_id, token_hash, expires_at, created_by)
  values (target_club_id, target_club_person_id, extensions.digest(raw_token, 'sha256'), expires_at, actor_id)
  returning id into invite_id;
  insert into internal.command_deduplication(actor_profile_id, idempotency_key, command_type, result)
  values (actor_id, idempotency_key, 'roster.invite.issue.v1', jsonb_build_object('invite_id', invite_id));
  insert into audit.command_events(club_id, actor_profile_id, command_type, aggregate_type, aggregate_id, aggregate_revision)
  values (target_club_id, actor_id, 'roster.invite.issue.v1', 'roster_invite', invite_id, 1);
  return invite_id;
end; $function$;

-- The team's leaders who have no account yet: the invitation sheet adds
-- them to the people it can invite.
create function internal.list_invitable_team_leaders_for_actor(target_club_id uuid, target_team_id uuid)
returns table(club_person_id uuid, display_name text)
language plpgsql stable security definer set search_path=''
as $$ begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 if not internal.actor_has_capability(target_club_id,target_team_id,'team.roster.manage')
    and not internal.actor_has_capability(target_club_id,target_team_id,'club.admin')
    and not internal.actor_has_capability(target_club_id,target_team_id,'club.memberships.manage')
 then raise insufficient_privilege using message='not_found'; end if;
 return query
 select distinct person.id, person.display_name
 from core.assignments role
 join core.club_people person on person.id=role.club_person_id and person.club_id=role.club_id
 where role.club_id=target_club_id and role.team_id=target_team_id
   and role.role_package='leader' and role.state='active'
   and role.starts_at<=now() and (role.ends_at is null or role.ends_at>now())
   and person.status='active'
   and not exists(select 1 from core.person_account_links link
     where link.club_person_id=person.id and link.club_id=person.club_id and link.state='active')
 order by person.display_name;
end $$;

create function api.list_invitable_team_leaders(target_club_id uuid, target_team_id uuid)
returns table(club_person_id uuid, display_name text)
language sql stable security invoker set search_path=''
as $$select * from internal.list_invitable_team_leaders_for_actor(target_club_id,target_team_id)$$;

-- The team's invitation list also shows invitations for its leaders.
create or replace function internal.list_invitation_admin_for_actor(target_club_id uuid,target_team_id uuid)
returns table(invite_id uuid,invite_kind text,subject_name text,state text,expires_at timestamptz,revision bigint,emailed_at timestamptz)
language plpgsql stable security definer set search_path=''
as $$ begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 if not internal.actor_has_capability(target_club_id,target_team_id,'club.memberships.manage')
    and not internal.actor_has_capability(target_club_id,target_team_id,'club.safeguarding.manage')
 then raise insufficient_privilege using message='not_found'; end if;
 return query
 select item.invite_id,item.invite_kind,item.subject_name,item.state,item.expires_at,item.revision,
   (select max(email.finished_at) from internal.invitation_emails email
    where email.invite_id=item.invite_id and email.status='sent')
 from (
   select invite.id as invite_id,'targeted'::text as invite_kind,person.display_name as subject_name,
     case when invite.state='issued' and invite.expires_at<=now() then 'expired' else invite.state end as state,
     invite.expires_at,invite.revision
   from core.roster_invites invite
   join core.club_people person on person.id=invite.club_person_id and person.club_id=invite.club_id
   where invite.club_id=target_club_id and (
     exists(select 1 from core.team_assignments assignment
       where assignment.club_id=target_club_id and assignment.team_id=target_team_id
         and assignment.club_person_id=person.id)
     or exists(select 1 from core.assignments role
       where role.club_id=target_club_id and role.team_id=target_team_id
         and role.club_person_id=person.id and role.role_package in ('leader','club_functionary')))
   union all
   select invite.id,'guardian',guardian.display_name||' → '||child.display_name,
     case when invite.state='issued' and invite.expires_at<=now() then 'expired' else invite.state end,
     invite.expires_at,invite.revision
   from core.guardian_invites invite
   join core.club_people guardian on guardian.id=invite.guardian_person_id
   join core.club_people child on child.id=invite.child_person_id
   where invite.club_id=target_club_id and exists(select 1 from core.team_assignments assignment
     where assignment.club_id=target_club_id and assignment.team_id=target_team_id
       and assignment.club_person_id=child.id)
   union all
   select code.id,'team_code',team.name||' · '||code.requested_role,
     case when code.state='issued' and (code.expires_at<=now() or code.use_count>=code.max_uses)
       then 'expired' else code.state end,
     code.expires_at,code.revision
   from core.team_join_codes code
   join core.teams team on team.id=code.team_id
   where code.club_id=target_club_id and code.team_id=target_team_id
   union all
   select relation.id,'guardian_relation',guardian.display_name||' → '||child.display_name,
     relation.state,relation.ends_at,relation.revision
   from core.guardian_relations relation
   join core.club_people guardian on guardian.id=relation.guardian_person_id and guardian.club_id=relation.club_id
   join core.club_people child on child.id=relation.child_person_id and child.club_id=relation.club_id
   where relation.club_id=target_club_id and relation.state='active'
     and exists(select 1 from core.team_assignments assignment where assignment.club_id=target_club_id
       and assignment.team_id=target_team_id and assignment.club_person_id=child.id and assignment.state='active')
 ) item
 order by item.expires_at desc,item.invite_id desc;
end $$;

revoke all on function
  internal.person_active_team_ids(uuid),
  internal.list_invitable_team_leaders_for_actor(uuid,uuid),
  api.list_invitable_team_leaders(uuid,uuid)
from public, anon, authenticated;
grant execute on function
  internal.list_invitable_team_leaders_for_actor(uuid,uuid),
  api.list_invitable_team_leaders(uuid,uuid)
to authenticated;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270531090000_invite_team_leaders','greenfield','Team leaders can be invited');

notify pgrst,'reload schema';
