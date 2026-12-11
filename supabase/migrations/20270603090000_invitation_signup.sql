-- Konto direkt från inbjudan (2026-12-11). When a leader creates a targeted
-- or guardian invitation with an address, TeamZone now makes the code itself
-- (invitation-email, mode issue) and only mails it: the leader never sees it.
-- Having that code then proves the person reads mail to the address, so an
-- account made from it is created already verified (invitation-signup).
-- Codes the leader can see (shown to share by hand, team codes, the club
-- register) still need the verification e-mail.

alter table core.roster_invites
  add column verifies_email boolean not null default false;
alter table core.guardian_invites
  add column verifies_email boolean not null default false,
  add column intended_email text
    check (intended_email is null or length(intended_email) <= 320);

-- Service role only (invitation-email): issues the invitation as the leader,
-- whose session the function has checked, and prepares the e-mail. The
-- leader's own rights and the send limits apply as for any invitation.
create function api.issue_mailed_invitation(
  actor_profile_id uuid, invite_kind text, target_person_id uuid,
  child_person_id uuid, recipient_email text, raw_token text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  recipient text := lower(btrim(coalesce(recipient_email, '')));
  new_invite_id uuid;
  prepared jsonb;
begin
  if actor_profile_id is null or invite_kind not in ('targeted', 'guardian')
     or target_person_id is null or length(coalesce(raw_token, '')) < 32
     or (invite_kind = 'guardian' and child_person_id is null) then
    raise exception 'invalid_input' using errcode = '22023';
  end if;
  -- The rest runs as the leader: every check below reads auth.uid().
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', actor_profile_id, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', actor_profile_id::text, true);

  -- Five mailed invitations per person and day.
  if (select count(*) from internal.invitation_emails email
      left join core.roster_invites roster on roster.id = email.invite_id
      left join core.guardian_invites guardian on guardian.id = email.invite_id
      where email.created_at > now() - interval '1 day' and email.status <> 'failed'
        and coalesce(roster.club_person_id, guardian.guardian_person_id) = target_person_id) >= 5 then
    raise exception 'too_many_emails' using errcode = 'PT429';
  end if;

  if invite_kind = 'targeted' then
    new_invite_id := internal.issue_roster_invitation_v2(
      target_person_id, recipient, raw_token, now() + interval '7 days', gen_random_uuid());
    update core.roster_invites set verifies_email = true where id = new_invite_id;
  else
    new_invite_id := internal.issue_guardian_invite_for_actor(
      target_person_id, child_person_id, raw_token, now() + interval '7 days', gen_random_uuid());
    update core.guardian_invites set verifies_email = true, intended_email = recipient
    where id = new_invite_id;
  end if;
  -- Checks the address belongs to the invitation and the limits.
  prepared := api.prepare_invitation_email(raw_token, recipient);
  return prepared || jsonb_build_object('invite_id', new_invite_id);
end $$;

-- A mailed invitation that could not be sent is withdrawn: nobody has its code.
create or replace function api.finish_invitation_email(
  target_email_id uuid, sent boolean, provider_id text, error_code text
) returns void language plpgsql volatile security definer set search_path='' as $$
declare target_invite uuid;
begin
  update internal.invitation_emails
  set status = case when sent then 'sent' else 'failed' end,
      provider_id = left(finish_invitation_email.provider_id, 120),
      error_code = left(finish_invitation_email.error_code, 80),
      finished_at = now()
  where id = target_email_id and status = 'sending'
  returning invite_id into target_invite;
  if not sent and target_invite is not null then
    update core.roster_invites set state = 'revoked', revision = revision + 1
    where id = target_invite and verifies_email and state = 'issued';
    update core.guardian_invites set state = 'revoked', revision = revision + 1
    where id = target_invite and verifies_email and state = 'issued';
  end if;
end $$;

-- Service role only (invitation-signup): the address an account may be
-- created for from this code without a verification e-mail.
create function api.invitation_signup_target(raw_token text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare hashed_token bytea; recipient text;
begin
  if length(coalesce(raw_token, '')) < 32 or length(raw_token) > 512 then
    return jsonb_build_object('status', 'invalid');
  end if;
  hashed_token := extensions.digest(raw_token, 'sha256');
  select invite.intended_email into recipient from core.roster_invites invite
  where invite.token_hash = hashed_token and invite.state = 'issued'
    and invite.expires_at > now() and invite.verifies_email;
  if recipient is null then
    select invite.intended_email into recipient from core.guardian_invites invite
    where invite.token_hash = hashed_token and invite.state = 'issued'
      and invite.expires_at > now() and invite.verifies_email;
  end if;
  if recipient is null then return jsonb_build_object('status', 'invalid'); end if;
  return jsonb_build_object('status', 'valid', 'email', recipient);
end $$;

create or replace function internal.preview_roster_invitation(raw_token text)
returns jsonb
language plpgsql stable security definer set search_path to ''
as $function$
declare invite_row core.roster_invites%rowtype; guardian_row core.guardian_invites%rowtype;
  hashed_token bytea; recipient text; result jsonb; verifies boolean:=false;
begin
  if length(coalesce(raw_token,'')) < 32 then
    return jsonb_build_object('status','invalid');
  end if;
  hashed_token:=extensions.digest(raw_token,'sha256');
  select invite.* into invite_row from core.roster_invites invite
  where invite.token_hash=hashed_token;
  if invite_row.id is not null then
    if invite_row.state<>'issued' or invite_row.expires_at<=now() then
      return jsonb_build_object('status','invalid');
    end if;
    recipient:=invite_row.intended_email;
    verifies:=invite_row.verifies_email and invite_row.intended_email is not null;
    select jsonb_build_object(
      'status','valid',
      'kind','targeted',
      'club_name',club.name,
      'team_name',team.name,
      'person_name',person.display_name,
      'role_package',assignment.role_package,
      'expires_at',invite_row.expires_at
    ) into result
    from core.club_people person
    join core.clubs club on club.id=person.club_id
    left join lateral (
      select current_assignment.team_id,current_assignment.role_package
      from core.assignments current_assignment
      where current_assignment.club_id=person.club_id
        and current_assignment.club_person_id=person.id
        and current_assignment.state in ('pending','active')
        and current_assignment.starts_at<=now()
        and (current_assignment.ends_at is null or current_assignment.ends_at>now())
      order by (current_assignment.state='active') desc,current_assignment.created_at,current_assignment.id
      limit 1
    ) assignment on true
    left join core.teams team on team.id=assignment.team_id and team.club_id=person.club_id
    where person.id=invite_row.club_person_id and person.club_id=invite_row.club_id
      and person.status='active' and club.status='active'
      and (team.id is null or team.status='active');
  else
    select invite.* into guardian_row from core.guardian_invites invite
    where invite.token_hash=hashed_token;
    if guardian_row.id is null or guardian_row.state<>'issued' or guardian_row.expires_at<=now() then
      return jsonb_build_object('status','invalid');
    end if;
    recipient:=coalesce(guardian_row.intended_email,
      internal.person_registered_email(guardian_row.guardian_person_id));
    verifies:=guardian_row.verifies_email and guardian_row.intended_email is not null;
    select jsonb_build_object(
      'status','valid',
      'kind','guardian',
      'club_name',club.name,
      'team_name',team.name,
      'person_name',guardian.display_name,
      'child_name',child.display_name,
      'role_package','guardian',
      'expires_at',guardian_row.expires_at
    ) into result
    from core.club_people guardian
    join core.club_people child on child.id=guardian_row.child_person_id and child.club_id=guardian_row.club_id
    join core.clubs club on club.id=guardian_row.club_id
    left join lateral (
      select assignment.team_id from core.team_assignments assignment
      where assignment.club_id=child.club_id and assignment.club_person_id=child.id
        and assignment.state='active'
      order by assignment.starts_at desc limit 1
    ) placement on true
    left join core.teams team on team.id=placement.team_id
    where guardian.id=guardian_row.guardian_person_id and guardian.club_id=guardian_row.club_id
      and guardian.status='active' and child.status='active' and club.status='active';
  end if;
  if result is null then return jsonb_build_object('status','invalid'); end if;
  -- Only the holder of the link gets here, and only about the address the
  -- invitation was sent to.
  if recipient is not null then
    result:=result||jsonb_build_object(
      'recipient_email',recipient,
      'account_exists',exists(select 1 from auth.users account where lower(account.email)=recipient),
      -- Only TeamZone knew the code and mailed it to this address: an account
      -- made from it needs no verification e-mail (invitation-signup).
      'verifies_email',verifies
    );
  end if;
  return result;
end;
$function$;

revoke all on function
  api.issue_mailed_invitation(uuid, text, uuid, uuid, text, text),
  api.invitation_signup_target(text),
  api.finish_invitation_email(uuid, boolean, text, text)
from public, anon, authenticated;
grant execute on function
  api.issue_mailed_invitation(uuid, text, uuid, uuid, text, text),
  api.invitation_signup_target(text),
  api.finish_invitation_email(uuid, boolean, text, text)
to service_role;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270603090000_invitation_signup','greenfield','Account straight from a mailed invitation');

notify pgrst,'reload schema';
