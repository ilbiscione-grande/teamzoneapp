-- A claim that needs review now says why, so the app can tell the person
-- what to do: an invitation sent to another address than the signed-in
-- account (sign out and use that address), or a person already linked to
-- another account. Nobody reviews these in the app, so the old generic
-- "Manuell granskning krävs" left people stuck.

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
  where token_hash=extensions.digest(raw_token,'sha256') for update;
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

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270601090000_invitation_claim_review_reason','greenfield','Claim review says why');

notify pgrst,'reload schema';
