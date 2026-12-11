-- Push när en inbjudan används (2026-12-12): the team's leaders, and the
-- leader who made the invitation, hear when someone has accepted their
-- invitation and joined the team. Like the application push it says the team
-- and the role, never who: the name shows in the squad the link opens.
-- Nobody hears of their own joining.

create function internal.invitation_accepted_notify() returns trigger
language plpgsql security definer set search_path='' as $$
declare
  joined_person uuid;
  team uuid;
  role text;
  event_id uuid := md5('invitation.accepted:'||new.id)::uuid;
begin
  if to_regclass('internal.notification_outbox') is null then return new; end if;
  if new.state <> 'consumed' or old.state = 'consumed' then return new; end if;
  if tg_table_name = 'guardian_invites' then
    joined_person := new.child_person_id;
    role := 'guardian';
  else
    joined_person := new.club_person_id;
  end if;
  for team in select internal.person_active_team_ids(joined_person) loop
    if role is distinct from 'guardian' then
      role := case
        when exists (select 1 from core.team_assignments home
          where home.club_person_id = joined_person and home.team_id = team and home.state = 'active')
         and exists (select 1 from core.assignments lead
          where lead.club_person_id = joined_person and lead.team_id = team
            and lead.role_package = 'leader' and lead.state = 'active')
          then 'player_leader'
        when exists (select 1 from core.assignments lead
          where lead.club_person_id = joined_person and lead.team_id = team
            and lead.role_package in ('leader', 'club_functionary') and lead.state = 'active')
          then 'leader'
        else 'player' end;
    end if;
    insert into internal.notification_outbox(club_id, domain_event_id, event_type, aggregate_type,
      aggregate_id, recipient_profile_id, recipient_person_id, payload_ref)
    select distinct on (link.profile_id) new.club_id, event_id, 'roster.invitation.accepted.v1',
      'team', team, link.profile_id, link.club_person_id,
      jsonb_build_object('team_id', team, 'role', role)
    from core.person_account_links link
    where link.club_id = new.club_id and link.state = 'active'
      and link.profile_id is distinct from new.consumed_by
      and link.club_person_id is distinct from joined_person
      and (link.profile_id = new.created_by or exists (
        select 1 from core.assignments lead
        where lead.club_person_id = link.club_person_id and lead.club_id = link.club_id
          and lead.team_id = team and lead.role_package = 'leader' and lead.state = 'active'
          and lead.starts_at <= now() and (lead.ends_at is null or lead.ends_at > now())))
    order by link.profile_id, link.club_person_id
    on conflict do nothing;
  end loop;
  return new;
end $$;

create trigger invitation_accepted_notify after update of state on core.roster_invites
  for each row execute function internal.invitation_accepted_notify();
create trigger invitation_accepted_notify after update of state on core.guardian_invites
  for each row execute function internal.invitation_accepted_notify();
revoke all on function internal.invitation_accepted_notify() from public, anon, authenticated;

-- The notification texts, link and push.
do $patch$
declare def text; patched text;
begin
 if to_regprocedure('internal.notification_title(text)') is null then return; end if;

 def:=pg_get_functiondef('internal.notification_title(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''club.application.received.v1'' then',
  'when event_type = ''roster.invitation.accepted.v1'' then ''Ny i laget''
  when event_type = ''club.application.received.v1'' then');
 if patched=def then raise exception 'notification_title not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_preview(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''club.application.received.v1'' then',
  'when event_type = ''roster.invitation.accepted.v1'' then ''Någon har tagit emot sin inbjudan och gått med i laget. Öppna truppen för att se vem.''
  when event_type = ''club.application.received.v1'' then');
 if patched=def then raise exception 'notification_preview not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_deep_link(internal.notification_outbox)'::regprocedure);
 patched:=replace(def,'when outbox.event_type = ''club.application.received.v1'' then',
  'when outbox.event_type = ''roster.invitation.accepted.v1'' then ''/team''
    when outbox.event_type = ''club.application.received.v1'' then');
 if patched=def then raise exception 'notification_deep_link not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.push_message_for_outbox(uuid)'::regprocedure);
 patched:=replace(def,'  elsif outbox.event_type = ''club.application.received.v1'' then',
  '  elsif outbox.event_type = ''roster.invitation.accepted.v1'' then
    select team.name into team_name from core.teams team
    where outbox.payload_ref->>''team_id'' ~ ''^[0-9a-fA-F-]{36}$''
      and team.id = (outbox.payload_ref->>''team_id'')::uuid;
    if team_name is null then return null; end if;
    title := case when swedish then ''Ny i laget'' else ''New in the team'' end;
    body := case outbox.payload_ref->>''role''
      when ''guardian'' then case when swedish then ''En vårdnadshavare har kopplat sig i ''||team_name||''.''
        else ''A guardian has joined ''||team_name||''.'' end
      when ''leader'' then case when swedish then ''En ledare har gått med i ''||team_name||''.''
        else ''A leader has joined ''||team_name||''.'' end
      when ''player_leader'' then case when swedish then ''En spelare och ledare har gått med i ''||team_name||''.''
        else ''A player and leader has joined ''||team_name||''.'' end
      else case when swedish then ''En spelare har gått med i ''||team_name||''.''
        else ''A player has joined ''||team_name||''.'' end end;
  elsif outbox.event_type = ''club.application.received.v1'' then');
 if patched=def then raise exception 'push_message_for_outbox not patched'; end if;
 execute patched;
end
$patch$;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270605090000_invitation_accepted_push','greenfield','Push when an invitation is accepted');

notify pgrst, 'reload schema';
