-- The invitation page knows who it is for. A targeted invitation keeps the
-- address it was sent to; a guardian invitation goes to the guardian's
-- registered e-mail. The preview, which only the holder of the link can
-- ask for, returns that address and whether an account already uses it, so
-- the app opens sign-in or create account with the address filled in.
-- The preview also recognises guardian invitations: mailed guardian links
-- open /invite like targeted ones.

alter table core.roster_invites add column intended_email text
  check (intended_email is null or length(intended_email) <= 320);

-- Invitations issued before this keep only the hash: fill the address in
-- where it is the person's registered e-mail.
update core.roster_invites invite
set intended_email = internal.person_registered_email(invite.club_person_id)
where invite.intended_email is null and invite.intended_email_hash is not null
  and invite.state = 'issued'
  and internal.person_registered_email(invite.club_person_id) is not null
  and extensions.digest(internal.person_registered_email(invite.club_person_id), 'sha256')
    = invite.intended_email_hash;

create or replace function internal.issue_roster_invitation_v2(
  target_club_person_id uuid, intended_email text, raw_token text,
  expires_at timestamptz, idempotency_key uuid)
returns uuid
language plpgsql security definer set search_path to ''
as $function$
declare invite_id uuid; normalized_email text:=lower(btrim(intended_email));
begin
  if normalized_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
     or length(normalized_email)>320 then
    raise invalid_parameter_value using message='invalid_recipient';
  end if;
  invite_id:=internal.issue_roster_invite_for_actor(
    target_club_person_id,raw_token,expires_at,idempotency_key
  );
  update core.roster_invites
  set intended_email_hash=extensions.digest(normalized_email,'sha256'),
    intended_email=normalized_email
  where id=invite_id and intended_email_hash is null;
  return invite_id;
end;
$function$;

create or replace function internal.preview_roster_invitation(raw_token text)
returns jsonb
language plpgsql stable security definer set search_path to ''
as $function$
declare invite_row core.roster_invites%rowtype; guardian_row core.guardian_invites%rowtype;
  hashed_token bytea; recipient text; result jsonb;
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
    recipient:=internal.person_registered_email(guardian_row.guardian_person_id);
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
      'account_exists',exists(select 1 from auth.users account where lower(account.email)=recipient)
    );
  end if;
  return result;
end;
$function$;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270602090000_invitation_recipient','greenfield','Invitation page knows its recipient');

notify pgrst,'reload schema';
