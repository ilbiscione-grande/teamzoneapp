-- Inbjudan och konto i truppen (2026-12-12): the user asked for small icons
-- in the squad list. One shows that a person has an invitation waiting (with
-- when it was sent), the other that the person has an account of their own.
-- From the invitation icon a leader may send a reminder, at the earliest 24
-- hours after the invitation or the last reminder.
--
-- A reminder is a new mailed invitation to the address of the previous one:
-- the codes are never stored, so the old mail cannot be sent again. The old
-- invitation stays valid until it runs out, so either mail works.

-- Who in the team has an account, and each person's latest invitation that
-- is still waiting. Only for those who may invite in the team.
create function internal.list_team_member_access_for_actor(target_club_id uuid, target_team_id uuid)
returns table(club_person_id uuid, account_linked boolean, invite_id uuid, invited_at timestamptz,
  emailed_at timestamptz, expires_at timestamptz, can_remind boolean, remind_after timestamptz)
language plpgsql stable security definer set search_path='' as $$
begin
  if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
  if not (internal.actor_has_capability(target_club_id, target_team_id, 'team.roster.manage')
      or internal.actor_has_capability(target_club_id, null, 'club.admin')
      or internal.actor_has_capability(target_club_id, target_team_id, 'club.admin')) then
    raise insufficient_privilege using message='not_found';
  end if;
  return query
  with members as (
    select assignment.club_person_id person_id from core.team_assignments assignment
    where assignment.club_id = target_club_id and assignment.team_id = target_team_id
      and assignment.state = 'active'
    union
    select role.club_person_id from core.assignments role
    where role.club_id = target_club_id and role.team_id = target_team_id
      and role.role_package in ('leader', 'club_functionary') and role.state = 'active'
  ), linked as (
    select members.person_id, exists(select 1 from core.person_account_links link
      where link.club_id = target_club_id and link.club_person_id = members.person_id
        and link.state = 'active') account_linked
    from members
  ), latest as (
    select distinct on (invite.club_person_id) invite.club_person_id person_id, invite.id,
      invite.created_at, invite.expires_at, invite.intended_email
    from core.roster_invites invite
    join linked on linked.person_id = invite.club_person_id and not linked.account_linked
    where invite.club_id = target_club_id and invite.state = 'issued'
    order by invite.club_person_id, invite.created_at desc, invite.id desc
  ), mailed as (
    select latest.person_id, (select max(email.finished_at) from internal.invitation_emails email
      join core.roster_invites sent on sent.id = email.invite_id
      where sent.club_person_id = latest.person_id and sent.club_id = target_club_id
        and email.status = 'sent') emailed_at
    from latest
  )
  select linked.person_id, linked.account_linked, latest.id, latest.created_at, mailed.emailed_at,
    latest.expires_at,
    latest.intended_email is not null
      and greatest(latest.created_at, coalesce(mailed.emailed_at, latest.created_at)) <= now() - interval '24 hours',
    case when latest.id is not null and latest.intended_email is not null
      then greatest(latest.created_at, coalesce(mailed.emailed_at, latest.created_at)) + interval '24 hours' end
  from linked
  left join latest on latest.person_id = linked.person_id
  left join mailed on mailed.person_id = linked.person_id;
end $$;

create function api.list_team_member_access(target_club_id uuid, target_team_id uuid)
returns table(club_person_id uuid, account_linked boolean, invite_id uuid, invited_at timestamptz,
  emailed_at timestamptz, expires_at timestamptz, can_remind boolean, remind_after timestamptz)
language sql stable security invoker set search_path=''
as $$select * from internal.list_team_member_access_for_actor(target_club_id, target_team_id)$$;

revoke all on function internal.list_team_member_access_for_actor(uuid, uuid),
  api.list_team_member_access(uuid, uuid) from public, anon;
grant execute on function internal.list_team_member_access_for_actor(uuid, uuid),
  api.list_team_member_access(uuid, uuid) to authenticated;

-- A reminder: a new mailed invitation to the previous one's address, as the
-- leader (the invitation-email function, mode remind, calls it with the
-- signed-in user). Refused within 24 hours of the invitation or the last
-- mail, and for a person who already has an account.
create function api.issue_reminder_invitation(
  actor_profile_id uuid, previous_invite_id uuid, raw_token text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  previous core.roster_invites%rowtype;
  last_mail timestamptz;
  prepared jsonb;
begin
  if actor_profile_id is null or previous_invite_id is null or length(coalesce(raw_token, '')) < 32 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;
  select * into previous from core.roster_invites where id = previous_invite_id;
  if previous.id is null or previous.state <> 'issued' or previous.intended_email is null then
    raise insufficient_privilege using message = 'not_found';
  end if;
  if exists (select 1 from core.person_account_links link
      where link.club_id = previous.club_id and link.club_person_id = previous.club_person_id
        and link.state = 'active') then
    raise insufficient_privilege using message = 'not_found';
  end if;
  -- Only from the newest invitation, and not twice within a day.
  if exists (select 1 from core.roster_invites newer
      where newer.club_person_id = previous.club_person_id and newer.club_id = previous.club_id
        and newer.state = 'issued' and newer.created_at > previous.created_at) then
    raise exception 'too_soon' using errcode = '22023';
  end if;
  select max(email.finished_at) into last_mail from internal.invitation_emails email
  join core.roster_invites sent on sent.id = email.invite_id
  where sent.club_person_id = previous.club_person_id and sent.club_id = previous.club_id
    and email.status = 'sent';
  if greatest(previous.created_at, coalesce(last_mail, previous.created_at)) > now() - interval '24 hours' then
    raise exception 'too_soon' using errcode = '22023';
  end if;
  -- The right to invite and the daily limit are checked there, as the leader.
  prepared := api.issue_mailed_invitation(actor_profile_id, 'targeted', previous.club_person_id,
    null, previous.intended_email, raw_token);
  return prepared || jsonb_build_object('recipient_email', previous.intended_email, 'reminder', true);
end $$;

revoke all on function api.issue_reminder_invitation(uuid, uuid, text) from public, anon, authenticated;
grant execute on function api.issue_reminder_invitation(uuid, uuid, text) to service_role;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270608090000_roster_member_access','greenfield','Invitation and account icons in the squad, reminders');

notify pgrst, 'reload schema';
