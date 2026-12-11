-- Sexsiffrig kod (2026-12-11): every invitation and team code also gets a
-- six-character code (A–Z and 2–9 without I, O, 0 and 1) that people type.
-- The long code stays in the e-mail link, since only it may create an
-- account without a verification e-mail (invitation-signup); a short code
-- is only ever redeemed by a signed-in account, and a personal one still
-- needs the invitation's address. Short codes are checked first through
-- api.resolve_invitation_code, at most ten wrong per account and hour; the
-- claim functions accept a short code only after that check.

create table internal.invitation_codes (
  code text primary key check (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  invite_kind text not null check (invite_kind in ('targeted', 'guardian', 'team')),
  invite_id uuid not null unique,
  created_at timestamptz not null default now()
);
create table internal.invitation_code_attempts (
  id bigint generated always as identity primary key,
  actor_profile_id uuid not null,
  code text not null,
  ok boolean not null,
  created_at timestamptz not null default now()
);
create index invitation_code_attempts_actor
  on internal.invitation_code_attempts(actor_profile_id, created_at);
alter table internal.invitation_codes enable row level security;
alter table internal.invitation_code_attempts enable row level security;

create function internal.assign_invitation_code(kind text, target_invite_id uuid)
returns text language plpgsql volatile security definer set search_path='' as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  bytes bytea; candidate text; i int;
begin
  loop
    bytes := extensions.gen_random_bytes(6);
    candidate := '';
    for i in 0..5 loop
      -- 256 is a multiple of 32, so every character is equally likely.
      candidate := candidate || substr(alphabet, get_byte(bytes, i) % 32 + 1, 1);
    end loop;
    insert into internal.invitation_codes(code, invite_kind, invite_id)
    values (candidate, kind, target_invite_id)
    on conflict do nothing;
    if found then return candidate; end if;
    -- The invitation already has a code: keep it.
    candidate := (select code from internal.invitation_codes where invite_id = target_invite_id);
    if candidate is not null then return candidate; end if;
  end loop;
end $$;

create function internal.invitation_code_on_insert()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform internal.assign_invitation_code(tg_argv[0], new.id);
  return new;
end $$;
create trigger invitation_code after insert on core.roster_invites
  for each row execute function internal.invitation_code_on_insert('targeted');
create trigger invitation_code after insert on core.guardian_invites
  for each row execute function internal.invitation_code_on_insert('guardian');
create trigger invitation_code after insert on core.team_join_codes
  for each row execute function internal.invitation_code_on_insert('team');

select internal.assign_invitation_code('targeted', id) from core.roster_invites
where state = 'issued' and expires_at > now();
select internal.assign_invitation_code('guardian', id) from core.guardian_invites
where state = 'issued' and expires_at > now();
select internal.assign_invitation_code('team', id) from core.team_join_codes
where state = 'issued' and expires_at > now();

create function internal.normalized_invitation_code(raw text)
returns text language sql immutable set search_path='' as $$
  select upper(regexp_replace(coalesce(raw, ''), '[[:space:]-]', '', 'g'))
$$;

-- The token hash a claim function looks up. A short code counts only when
-- this account checked it within the hour (api.resolve_invitation_code).
create function internal.invitation_token_hash(raw_token text)
returns bytea language plpgsql stable security definer set search_path='' as $$
declare
  short text := internal.normalized_invitation_code(raw_token);
  entry internal.invitation_codes%rowtype;
begin
  if short !~ '^[A-HJ-NP-Z2-9]{6}$' then
    return extensions.digest(raw_token, 'sha256');
  end if;
  select * into entry from internal.invitation_codes where code = short;
  if entry.code is null or not exists (
    select 1 from internal.invitation_code_attempts attempt
    where attempt.actor_profile_id = auth.uid() and attempt.code = short
      and attempt.ok and attempt.created_at > now() - interval '1 hour'
  ) then
    return null;
  end if;
  return case entry.invite_kind
    when 'targeted' then (select token_hash from core.roster_invites where id = entry.invite_id)
    when 'guardian' then (select token_hash from core.guardian_invites where id = entry.invite_id)
    else (select token_hash from core.team_join_codes where id = entry.invite_id)
  end;
end $$;

-- What "Använd kod" asks first. Answers the kind of a valid code, so the app
-- redeems it the right way; wrong codes are counted.
create function api.resolve_invitation_code(raw_code text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor_id uuid := auth.uid();
  short text := internal.normalized_invitation_code(raw_code);
  entry internal.invitation_codes%rowtype;
  active boolean := false;
begin
  if actor_id is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;
  if (select count(*) from internal.invitation_code_attempts
      where actor_profile_id = actor_id and not ok
        and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'too_many_attempts' using errcode = 'PT429';
  end if;
  select * into entry from internal.invitation_codes where code = short;
  if entry.code is not null then
    active := case entry.invite_kind
      when 'targeted' then exists (select 1 from core.roster_invites
        where id = entry.invite_id and state = 'issued' and expires_at > now())
      when 'guardian' then exists (select 1 from core.guardian_invites
        where id = entry.invite_id and state = 'issued' and expires_at > now())
      else exists (select 1 from core.team_join_codes
        where id = entry.invite_id and state = 'issued' and expires_at > now()
          and use_count < max_uses)
    end;
  end if;
  insert into internal.invitation_code_attempts(actor_profile_id, code, ok)
  values (actor_id, left(short, 16), active);
  if not active then return jsonb_build_object('status', 'invalid'); end if;
  return jsonb_build_object('status', 'valid', 'kind', entry.invite_kind, 'code', short);
end $$;

-- The leader's view of an invitation's short code.
create function api.invitation_short_code(target_invite_id uuid)
returns text language plpgsql stable security definer set search_path='' as $$
declare entry internal.invitation_codes%rowtype; allowed boolean := false;
begin
  if auth.uid() is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;
  select * into entry from internal.invitation_codes where invite_id = target_invite_id;
  if entry.code is not null then
    allowed := case entry.invite_kind
      when 'targeted' then exists (select 1 from core.roster_invites invite
        where invite.id = entry.invite_id and invite.state = 'issued'
          and invite.expires_at > now()
          and internal.actor_may_invite_person(invite.club_person_id))
      when 'guardian' then exists (select 1 from core.guardian_invites invite
        where invite.id = entry.invite_id and invite.state = 'issued'
          and invite.expires_at > now()
          and internal.actor_may_invite_guardian(invite.child_person_id))
      else exists (select 1 from core.team_join_codes invite
        where invite.id = entry.invite_id and invite.state = 'issued'
          and invite.expires_at > now()
          and internal.actor_has_capability(invite.club_id, invite.team_id, 'club.admin'))
    end;
  end if;
  if not allowed then
    raise exception 'not_found' using errcode = '42501';
  end if;
  return entry.code;
end $$;

CREATE OR REPLACE FUNCTION internal.claim_club_person_for_actor(raw_token text, idempotency_key uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO '', 'extensions'
AS $function$
declare actor_id uuid:=auth.uid(); invite_row core.roster_invites%rowtype; existing_result jsonb;
begin
  if actor_id is null then raise insufficient_privilege using message='unauthenticated'; end if;
  select result into existing_result from internal.command_deduplication where actor_profile_id=actor_id and command_type='roster.person.claim.v1' and internal.command_deduplication.idempotency_key=claim_club_person_for_actor.idempotency_key;
  if existing_result is not null then return (existing_result->>'club_person_id')::uuid; end if;
  select * into invite_row from core.roster_invites where token_hash=internal.invitation_token_hash(raw_token) for update;
  if invite_row.id is null or invite_row.state<>'issued' or invite_row.expires_at<=now() then raise invalid_parameter_value using message='invalid_or_expired_token'; end if;
  if exists(select 1 from core.person_account_links where club_person_id=invite_row.club_person_id and state='active') then raise unique_violation using message='claim_conflict'; end if;
  insert into core.person_account_links(club_id,club_person_id,profile_id,state,verified_at,created_by) values(invite_row.club_id,invite_row.club_person_id,actor_id,'active',now(),actor_id);
  update core.roster_invites set state='consumed',consumed_at=now(),consumed_by=actor_id,revision=revision+1 where id=invite_row.id;
  insert into internal.command_deduplication(actor_profile_id,idempotency_key,command_type,result) values(actor_id,idempotency_key,'roster.person.claim.v1',jsonb_build_object('club_person_id',invite_row.club_person_id));
  insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,aggregate_revision) values(invite_row.club_id,actor_id,'roster.person.claim.v1','club_person',invite_row.club_person_id,1);
  return invite_row.club_person_id;
end;
$function$;

CREATE OR REPLACE FUNCTION internal.accept_guardian_invite_and_link_for_actor(raw_token text, idempotency_key uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor_id uuid := auth.uid();
  invite_row core.guardian_invites%rowtype;
  relation_id uuid;
  linked_profile_id uuid;
  existing_result jsonb;
begin
  if actor_id is null then
    raise insufficient_privilege using message = 'unauthenticated';
  end if;

  select result into existing_result
  from internal.command_deduplication
  where actor_profile_id = actor_id
    and command_type = 'roster.guardian_invite.accept.v1'
    and internal.command_deduplication.idempotency_key =
      accept_guardian_invite_and_link_for_actor.idempotency_key;
  if existing_result is not null then
    return (existing_result ->> 'guardian_relation_id')::uuid;
  end if;

  select * into invite_row
  from core.guardian_invites
  where token_hash=internal.invitation_token_hash(raw_token)
  for update;

  if invite_row.id is null or invite_row.expires_at <= now() then
    raise invalid_parameter_value using message = 'invalid_or_expired_token';
  end if;

  if invite_row.state = 'consumed' and invite_row.consumed_by = actor_id then
    select relation.id into relation_id
    from core.guardian_relations relation
    where relation.club_id = invite_row.club_id
      and relation.guardian_person_id = invite_row.guardian_person_id
      and relation.child_person_id = invite_row.child_person_id
      and relation.created_by = actor_id
      and relation.state = 'active'
    order by relation.starts_at desc, relation.id desc
    limit 1;
    if relation_id is not null then
      return relation_id;
    end if;
  end if;

  if invite_row.state <> 'issued' then
    raise invalid_parameter_value using message = 'invalid_or_expired_token';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended(invite_row.club_id::text || ':' ||
      invite_row.guardian_person_id::text, 0)
  );

  select link.profile_id into linked_profile_id
  from core.person_account_links link
  where link.club_id = invite_row.club_id
    and link.club_person_id = invite_row.guardian_person_id
    and link.state = 'active'
  limit 1;

  if linked_profile_id is not null and linked_profile_id <> actor_id then
    raise insufficient_privilege using message = 'guardian_person_already_linked';
  end if;

  if linked_profile_id is null then
    if exists (
      select 1
      from core.person_account_links link
      where link.club_id = invite_row.club_id
        and link.profile_id = actor_id
        and link.club_person_id <> invite_row.guardian_person_id
        and link.state = 'active'
    ) then
      raise insufficient_privilege using message = 'guardian_account_conflict';
    end if;

    insert into core.person_account_links(
      club_id, club_person_id, profile_id, state, verified_at, created_by
    ) values (
      invite_row.club_id, invite_row.guardian_person_id, actor_id,
      'active', now(), actor_id
    );
  end if;

  insert into core.guardian_relations(
    club_id, guardian_person_id, child_person_id, kind, state, starts_at,
    created_by
  ) values (
    invite_row.club_id, invite_row.guardian_person_id,
    invite_row.child_person_id, 'guardian', 'active', now(), actor_id
  ) returning id into relation_id;

  update core.guardian_invites
  set state = 'consumed', consumed_at = now(), consumed_by = actor_id,
      revision = revision + 1
  where id = invite_row.id;

  insert into internal.command_deduplication(
    actor_profile_id, idempotency_key, command_type, result
  ) values (
    actor_id, idempotency_key, 'roster.guardian_invite.accept.v1',
    jsonb_build_object('guardian_relation_id', relation_id)
  );

  insert into audit.command_events(
    club_id, actor_profile_id, command_type, aggregate_type, aggregate_id,
    aggregate_revision, metadata
  ) values (
    invite_row.club_id, actor_id, 'roster.guardian_invite.accept.v1',
    'guardian_relation', relation_id, 1,
    jsonb_build_object(
      'acting_as_guardian_person_id', invite_row.guardian_person_id,
      'child_person_id', invite_row.child_person_id,
      'account_link_created', linked_profile_id is null
    )
  );

  return relation_id;
end;
$function$;

CREATE OR REPLACE FUNCTION internal.claim_roster_invitation_link_only_v2(raw_token text, idempotency_key uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor_id uuid:=auth.uid(); actor_email text; invite_row core.roster_invites%rowtype;
 existing_result jsonb; linked_profile uuid; review_id uuid; claimed_person uuid;
begin
  if actor_id is null then raise insufficient_privilege using message='unauthenticated'; end if;
  select result into existing_result from internal.command_deduplication
  where actor_profile_id=actor_id and command_type='roster.person.claim.v2'
    and internal.command_deduplication.idempotency_key=claim_roster_invitation_link_only_v2.idempotency_key;
  if existing_result is not null then return existing_result; end if;

  select * into invite_row from core.roster_invites
  where token_hash=internal.invitation_token_hash(raw_token) for update;
  if invite_row.id is null or invite_row.state<>'issued' or invite_row.expires_at<=now() then
    raise invalid_parameter_value using message='invalid_or_expired_token';
  end if;

  if invite_row.intended_email_hash is not null then
    select lower(email) into actor_email from auth.users where id=actor_id;
    if actor_email is null or extensions.digest(actor_email,'sha256')<>invite_row.intended_email_hash then
      insert into core.invitation_claim_reviews(club_id,invite_id,requesting_profile_id,reason_code)
      values(invite_row.club_id,invite_row.id,actor_id,'recipient_mismatch')
      on conflict(invite_id,requesting_profile_id,reason_code) do update set revision=core.invitation_claim_reviews.revision+1
      returning id into review_id;
      existing_result:=jsonb_build_object('status','review_required','review_id',review_id,'reason','recipient_mismatch');
    end if;
  end if;

  if existing_result is null then
    select profile_id into linked_profile from core.person_account_links
    where club_id=invite_row.club_id and club_person_id=invite_row.club_person_id and state='active';
    if linked_profile is not null and linked_profile<>actor_id then
      insert into core.invitation_claim_reviews(club_id,invite_id,requesting_profile_id,reason_code)
      values(invite_row.club_id,invite_row.id,actor_id,'person_already_linked')
      on conflict(invite_id,requesting_profile_id,reason_code) do update set revision=core.invitation_claim_reviews.revision+1
      returning id into review_id;
      existing_result:=jsonb_build_object('status','review_required','review_id',review_id,'reason','person_already_linked');
    elsif linked_profile=actor_id then
      existing_result:=jsonb_build_object('status','claimed','club_person_id',invite_row.club_person_id);
    else
      insert into core.person_account_links(club_id,club_person_id,profile_id,state,verified_at,created_by)
      values(invite_row.club_id,invite_row.club_person_id,actor_id,'active',now(),actor_id)
      returning club_person_id into claimed_person;
      update core.roster_invites set state='consumed',consumed_at=now(),consumed_by=actor_id,revision=revision+1
      where id=invite_row.id;
      insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,aggregate_revision)
      values(invite_row.club_id,actor_id,'roster.person.claim.v2','club_person',claimed_person,1);
      existing_result:=jsonb_build_object('status','claimed','club_person_id',claimed_person);
    end if;
  end if;

  insert into internal.command_deduplication(actor_profile_id,idempotency_key,command_type,result)
  values(actor_id,idempotency_key,'roster.person.claim.v2',existing_result);
  return existing_result;
end;
$function$;

CREATE OR REPLACE FUNCTION internal.claim_team_join_code_for_actor(raw_token text, idempotency_key uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor_id uuid:=auth.uid(); code core.team_join_codes%rowtype; existing jsonb; application_id uuid;
begin
 if actor_id is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select result into existing from internal.command_deduplication where actor_profile_id=actor_id
  and command_type='roster.team_code.claim.v1'
  and internal.command_deduplication.idempotency_key=claim_team_join_code_for_actor.idempotency_key;
 if existing is not null then return (existing->>'application_id')::uuid; end if;
 select * into code from core.team_join_codes where token_hash=internal.invitation_token_hash(raw_token) for update;
 if code.id is null or code.state<>'issued' or code.expires_at<=now() or code.use_count>=code.max_uses
 then raise invalid_parameter_value using message='invalid_or_expired_token'; end if;
 if exists(select 1 from core.person_account_links where profile_id=actor_id and club_id=code.club_id and state='active')
 then raise invalid_parameter_value using message='relation_exists'; end if;
 if code.team_id is null then
  insert into core.membership_applications(applicant_profile_id,club_id,team_id,requested_role)
  values(actor_id,code.club_id,null,code.requested_role)
  on conflict(applicant_profile_id,club_id,requested_role) where status='pending' and team_id is null
  do update set revision=core.membership_applications.revision+1 returning id into application_id;
 else
  insert into core.membership_applications(applicant_profile_id,club_id,team_id,requested_role)
  values(actor_id,code.club_id,code.team_id,code.requested_role)
  on conflict(applicant_profile_id,team_id,requested_role) where status='pending'
  do update set revision=core.membership_applications.revision+1 returning id into application_id;
 end if;
 update core.team_join_codes set use_count=use_count+1,revision=revision+1 where id=code.id;
 insert into internal.command_deduplication(actor_profile_id,idempotency_key,command_type,result)
 values(actor_id,idempotency_key,'roster.team_code.claim.v1',jsonb_build_object('application_id',application_id));
 insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,aggregate_revision)
 values(code.club_id,actor_id,'roster.team_code.claim.v1','membership_application',application_id,1);
 return application_id;
end $function$;

CREATE OR REPLACE FUNCTION internal.reveal_team_join_code_for_actor(target_code_id uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor_id uuid:=auth.uid(); code core.team_join_codes%rowtype; raw_token text;
begin
 if actor_id is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select * into code from core.team_join_codes where id=target_code_id;
 if code.id is null or not internal.actor_has_capability(code.club_id,code.team_id,'club.admin')
 then raise insufficient_privilege using message='not_found'; end if;
 if code.state<>'issued' or code.expires_at<=now() or code.use_count>=code.max_uses
 then raise check_violation using message='code_not_active'; end if;
 if code.vault_secret_id is null then raise check_violation using message='code_not_recoverable'; end if;
 select decrypted_secret into raw_token from vault.decrypted_secrets where id=code.vault_secret_id;
 if raw_token is null then raise check_violation using message='code_not_recoverable'; end if;
 insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,aggregate_revision,metadata)
 values(code.club_id,actor_id,'roster.team_code.reveal.v1','team_join_code',code.id,code.revision,jsonb_build_object('team_id',code.team_id));
 -- Sexteckenskod (20270604090000): the short code is what people share.
 return coalesce((select short.code from internal.invitation_codes short
   where short.invite_kind='team' and short.invite_id=code.id), raw_token);
end $function$;

CREATE OR REPLACE FUNCTION api.prepare_invitation_email(raw_token text, recipient_email text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    'expires_at', invite_expires,
    'short_code', (select short.code from internal.invitation_codes short
                   where short.invite_id = target_invite_id)
  );
end $function$;

-- (api.issue_mailed_invitation returns what prepare_invitation_email does,
-- so its e-mail gets the short code too.)

revoke all on function internal.assign_invitation_code(text, uuid),
  internal.invitation_code_on_insert(), internal.invitation_token_hash(text),
  internal.normalized_invitation_code(text)
from public, anon, authenticated;
revoke all on function api.resolve_invitation_code(text), api.invitation_short_code(uuid)
from public, anon;
grant execute on function api.resolve_invitation_code(text), api.invitation_short_code(uuid)
to authenticated;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270604090000_invitation_short_codes','greenfield','Six-character invitation codes');

notify pgrst,'reload schema';
