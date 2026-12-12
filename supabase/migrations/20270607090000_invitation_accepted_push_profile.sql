-- Push när en inbjudan används öppnar profilen (2026-12-12): the user asked
-- that tapping the push opens the new person's profile in the team instead of
-- the inbox. The link is /team/member/<person>; for a guardian it is the
-- child's profile, where the guardians show. An older row without a person
-- keeps /team.

do $patch$
declare def text; patched text;
begin
 if to_regprocedure('internal.notification_deep_link(internal.notification_outbox)') is null then return; end if;
 def:=pg_get_functiondef('internal.notification_deep_link(internal.notification_outbox)'::regprocedure);
 patched:=replace(def,'when outbox.event_type = ''roster.invitation.accepted.v1'' then ''/team''',
  'when outbox.event_type = ''roster.invitation.accepted.v1'' then
      case when outbox.payload_ref->>''person_id'' ~ ''^[0-9a-fA-F-]{36}$''
        then ''/team/member/''||lower(outbox.payload_ref->>''person_id'') else ''/team'' end');
 if patched=def then raise exception 'notification_deep_link not patched'; end if;
 execute patched;
end
$patch$;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270607090000_invitation_accepted_push_profile','greenfield','Invitation push opens the profile');

notify pgrst, 'reload schema';
