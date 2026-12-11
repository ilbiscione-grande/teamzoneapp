-- Inbjudan via e-post (2026-12-11): TeamZone mails a personal invitation
-- (player/leader or guardian) itself instead of the leader copying the code.
--
-- The raw code is never stored. The app sends it to the invitation-email
-- edge function right after creating the invitation; the function calls
-- api.prepare_invitation_email as the leader (checks the right to invite,
-- that the address is the one the invitation is for, and the send limits),
-- mails the link and reports back with api.finish_invitation_email.
--
-- Addresses:
--   targeted: the address typed when the invitation was made (its hash is on
--             the invitation), prefilled from the person's registered e-mail.
--   guardian: only the guardian's registered e-mail.

create table internal.invitation_emails (
  id uuid primary key default gen_random_uuid(),
  invite_kind text not null check (invite_kind in ('targeted', 'guardian')),
  invite_id uuid not null,
  club_id uuid not null references core.clubs(id),
  sent_by uuid not null references core.profiles(id),
  status text not null default 'sending' check (status in ('sending', 'sent', 'failed')),
  provider_id text,
  error_code text check (error_code is null or length(error_code) <= 80),
  created_at timestamptz not null default now(),
  finished_at timestamptz
);
create index invitation_emails_invite_idx on internal.invitation_emails(invite_id, created_at desc);
create index invitation_emails_sender_idx on internal.invitation_emails(sent_by, created_at desc);
alter table internal.invitation_emails enable row level security;
revoke all on table internal.invitation_emails from public, anon, authenticated;

-- The same right as issuing a targeted invitation for the person.
create function internal.actor_may_invite_person(target_club_person_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
  select exists (
    select 1 from core.club_people person
    where person.id = target_club_person_id and person.status = 'active'
      and (
        internal.actor_has_capability(person.club_id, null, 'club.memberships.manage')
        or exists (
          select 1 from core.team_assignments assignment
          where assignment.club_id = person.club_id
            and assignment.club_person_id = person.id
            and assignment.state = 'active'
            and assignment.starts_at <= now()
            and (assignment.ends_at is null or assignment.ends_at > now())
            and (
              internal.actor_has_capability(person.club_id, assignment.team_id, 'team.roster.manage')
              or internal.actor_has_capability(person.club_id, assignment.team_id, 'club.memberships.manage')
            )
        )
      )
  )
$$;

-- The same right as issuing a guardian invitation for the child.
create function internal.actor_may_invite_guardian(target_child_person_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
  select exists (
    select 1 from core.club_people child
    where child.id = target_child_person_id and child.status = 'active'
      and child.safeguarding_required
      and (
        internal.actor_has_capability(child.club_id, null, 'club.safeguarding.manage')
        or exists (
          select 1 from core.team_assignments assignment
          where assignment.club_id = child.club_id
            and assignment.club_person_id = child.id
            and assignment.state = 'active'
            and assignment.starts_at <= now()
            and (assignment.ends_at is null or assignment.ends_at > now())
            and (
              internal.actor_has_capability(child.club_id, assignment.team_id, 'club.safeguarding.manage')
              or internal.actor_has_capability(child.club_id, assignment.team_id, 'club.memberships.manage')
            )
        )
      )
  )
$$;

-- A person's registered e-mail: on the club record, else on the linked
-- account's profile.
create function internal.person_registered_email(target_club_person_id uuid)
returns text language sql stable security definer set search_path='' as $$
  select lower(btrim(coalesce(
    nullif(btrim(person.contact_email), ''),
    (select nullif(btrim(profile.contact_email), '')
     from core.person_account_links link
     join core.profiles profile on profile.id = link.profile_id
     where link.club_person_id = person.id and link.state = 'active'
     order by link.created_at desc limit 1)
  )))
  from core.club_people person where person.id = target_club_person_id
$$;

-- Prefills the invitation form. For a guardian, child_club_person_id is the
-- child the invitation is for. Null when nothing is registered.
create function api.invitation_contact_email(
  target_club_person_id uuid, child_club_person_id uuid default null
) returns text language plpgsql stable security definer set search_path='' as $$
begin
  if auth.uid() is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;
  if child_club_person_id is null then
    if not internal.actor_may_invite_person(target_club_person_id) then
      raise exception 'not_found' using errcode = '42501';
    end if;
  elsif not internal.actor_may_invite_guardian(child_club_person_id)
     or not exists (
       select 1 from core.club_people guardian
       join core.club_people child on child.id = child_club_person_id
       where guardian.id = target_club_person_id and guardian.club_id = child.club_id
         and guardian.status = 'active'
     ) then
    raise exception 'not_found' using errcode = '42501';
  end if;
  return internal.person_registered_email(target_club_person_id);
end $$;

-- Called by the invitation-email edge function with the leader's session.
-- Returns what the e-mail says; the address is never stored.
create function api.prepare_invitation_email(raw_token text, recipient_email text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor_id uuid := auth.uid();
  hashed_token bytea;
  recipient text := lower(btrim(coalesce(recipient_email, '')));
  kind text;
  target_invite_id uuid;
  target_club_id uuid;
  target_person_id uuid;
  target_child_id uuid;
  invite_expires timestamptz;
  email_id uuid;
  team_name text;
begin
  if actor_id is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;
  if length(coalesce(raw_token, '')) < 32 or length(raw_token) > 512
     or recipient !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
     or length(recipient) > 320 then
    raise exception 'invalid_input' using errcode = '22023';
  end if;
  hashed_token := extensions.digest(raw_token, 'sha256');

  select 'targeted', invite.id, invite.club_id, invite.club_person_id, invite.expires_at
  into kind, target_invite_id, target_club_id, target_person_id, invite_expires
  from core.roster_invites invite
  where invite.token_hash = hashed_token
    and invite.state = 'issued' and invite.expires_at > now()
    and invite.intended_email_hash = extensions.digest(recipient, 'sha256');
  if target_invite_id is not null then
    if not internal.actor_may_invite_person(target_person_id) then
      raise exception 'not_found' using errcode = '42501';
    end if;
  else
    select 'guardian', invite.id, invite.club_id, invite.guardian_person_id,
      invite.child_person_id, invite.expires_at
    into kind, target_invite_id, target_club_id, target_person_id, target_child_id, invite_expires
    from core.guardian_invites invite
    where invite.token_hash = hashed_token
      and invite.state = 'issued' and invite.expires_at > now();
    if target_invite_id is null
       or not internal.actor_may_invite_guardian(target_child_id)
       or internal.person_registered_email(target_person_id) is distinct from recipient then
      raise exception 'not_found' using errcode = '42501';
    end if;
  end if;

  -- Limits: three e-mails per invitation, 40 per leader and hour.
  if (select count(*) from internal.invitation_emails
      where invite_id = target_invite_id and status <> 'failed') >= 3
     or (select count(*) from internal.invitation_emails
         where sent_by = actor_id and created_at > now() - interval '1 hour') >= 40 then
    raise exception 'too_many_emails' using errcode = 'PT429';
  end if;

  select team.name into team_name
  from core.team_assignments assignment
  join core.teams team on team.id = assignment.team_id
  where assignment.club_person_id = coalesce(target_child_id, target_person_id)
    and assignment.state = 'active'
  order by assignment.starts_at desc limit 1;

  insert into internal.invitation_emails(invite_kind, invite_id, club_id, sent_by)
  values (kind, target_invite_id, target_club_id, actor_id)
  returning id into email_id;

  return jsonb_build_object(
    'email_id', email_id,
    'kind', kind,
    'club_name', (select name from core.clubs where id = target_club_id),
    'team_name', team_name,
    'person_name', (select display_name from core.club_people where id = target_person_id),
    'child_name', (select display_name from core.club_people where id = target_child_id),
    'inviter_name', nullif(btrim((select display_name from core.profiles where id = actor_id)), ''),
    'expires_at', invite_expires
  );
end $$;

-- Service role only: the edge function's report.
create function api.finish_invitation_email(
  target_email_id uuid, sent boolean, provider_id text, error_code text
) returns void language sql volatile security definer set search_path='' as $$
  update internal.invitation_emails
  set status = case when sent then 'sent' else 'failed' end,
      provider_id = left(finish_invitation_email.provider_id, 120),
      error_code = left(finish_invitation_email.error_code, 80),
      finished_at = now()
  where id = target_email_id and status = 'sending'
$$;

-- The invitation list shows when an e-mail last went out.
drop function api.list_invitation_admin(uuid, uuid);
drop function internal.list_invitation_admin_for_actor(uuid, uuid);

create function internal.list_invitation_admin_for_actor(target_club_id uuid,target_team_id uuid)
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
   where invite.club_id=target_club_id and exists(select 1 from core.team_assignments assignment
     where assignment.club_id=target_club_id and assignment.team_id=target_team_id
       and assignment.club_person_id=person.id)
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

create function api.list_invitation_admin(target_club_id uuid,target_team_id uuid)
returns table(invite_id uuid,invite_kind text,subject_name text,state text,expires_at timestamptz,revision bigint,emailed_at timestamptz)
language sql stable security invoker set search_path=''
as $$select * from internal.list_invitation_admin_for_actor(target_club_id,target_team_id)$$;

revoke all on function
  internal.actor_may_invite_person(uuid), internal.actor_may_invite_guardian(uuid),
  internal.person_registered_email(uuid),
  api.invitation_contact_email(uuid, uuid), api.prepare_invitation_email(text, text),
  api.finish_invitation_email(uuid, boolean, text, text),
  internal.list_invitation_admin_for_actor(uuid,uuid), api.list_invitation_admin(uuid,uuid)
from public, anon, authenticated;
grant execute on function
  api.invitation_contact_email(uuid, uuid), api.prepare_invitation_email(text, text),
  internal.list_invitation_admin_for_actor(uuid,uuid), api.list_invitation_admin(uuid,uuid)
to authenticated;
grant execute on function api.finish_invitation_email(uuid, boolean, text, text) to service_role;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270529090000_invitation_emails','greenfield','Invitations mailed by TeamZone');

notify pgrst,'reload schema';
