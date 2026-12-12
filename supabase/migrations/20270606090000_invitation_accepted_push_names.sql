-- Push när en inbjudan används, med namn (2026-12-12): the user decided the
-- push names who joined, the club and team, and the role, for example
-- "Thomas Emilson har gått med i IF Eksjö Fotboll - Herr A som spelare."
-- Only the team's leaders and the inviter get it, and they see the name in
-- the squad anyway. The trigger now also stores who joined; the push looks
-- the names up when it is sent, so a renamed person shows their new name.

create or replace function internal.invitation_accepted_notify() returns trigger
language plpgsql security definer set search_path='' as $$
declare
  joined_person uuid;
  guardian_person uuid;
  team uuid;
  role text;
  event_id uuid := md5('invitation.accepted:'||new.id)::uuid;
begin
  if to_regclass('internal.notification_outbox') is null then return new; end if;
  if new.state <> 'consumed' or old.state = 'consumed' then return new; end if;
  if tg_table_name = 'guardian_invites' then
    joined_person := new.child_person_id;
    guardian_person := new.guardian_person_id;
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
      jsonb_strip_nulls(jsonb_build_object('team_id', team, 'role', role,
        'person_id', joined_person, 'guardian_person_id', guardian_person))
    from core.person_account_links link
    where link.club_id = new.club_id and link.state = 'active'
      and link.profile_id is distinct from new.consumed_by
      and link.club_person_id is distinct from joined_person
      and link.club_person_id is distinct from guardian_person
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
revoke all on function internal.invitation_accepted_notify() from public, anon, authenticated;

-- The push text: "<namn> har gått med i <klubb> - <lag> som <roll>."
-- Without a name (an older outbox row) it falls back to the role alone.
create function internal.invitation_accepted_push_body(payload jsonb, swedish boolean)
returns text language sql stable security definer set search_path='' as $$
  with ids as (
    select case when payload->>'team_id' ~ '^[0-9a-fA-F-]{36}$' then (payload->>'team_id')::uuid end team_id,
      case when payload->>'person_id' ~ '^[0-9a-fA-F-]{36}$' then (payload->>'person_id')::uuid end person_id,
      case when payload->>'guardian_person_id' ~ '^[0-9a-fA-F-]{36}$'
        then (payload->>'guardian_person_id')::uuid end guardian_id,
      coalesce(payload->>'role', 'player') role
  ), names as (
    select ids.role, club.name||' - '||team.name team_label,
      nullif(btrim(person.display_name), '') person_name,
      nullif(btrim(guardian.display_name), '') guardian_name
    from ids
    join core.teams team on team.id = ids.team_id
    join core.clubs club on club.id = team.club_id
    left join core.club_people person on person.id = ids.person_id
    left join core.club_people guardian on guardian.id = ids.guardian_id
  )
  select case
    when role = 'guardian' then
      case when guardian_name is not null and person_name is not null then
        case when swedish then guardian_name||' har gått med i '||team_label||' som vårdnadshavare till '||person_name||'.'
          else guardian_name||' has joined '||team_label||' as guardian of '||person_name||'.' end
      else case when swedish then 'En vårdnadshavare har gått med i '||team_label||'.'
          else 'A guardian has joined '||team_label||'.' end end
    else
      coalesce(person_name, case when swedish then case role
          when 'leader' then 'En ledare' when 'player_leader' then 'En spelare och ledare' else 'En spelare' end
        else case role
          when 'leader' then 'A leader' when 'player_leader' then 'A player and leader' else 'A player' end end)
      ||case when swedish then ' har gått med i ' else ' has joined ' end||team_label
      ||case when person_name is null then ''
        when swedish then case role when 'leader' then ' som ledare' when 'player_leader' then ' som spelare och ledare'
          else ' som spelare' end
        else case role when 'leader' then ' as a leader' when 'player_leader' then ' as a player and leader'
          else ' as a player' end end||'.'
    end
  from names
$$;
revoke all on function internal.invitation_accepted_push_body(jsonb, boolean) from public, anon, authenticated;

do $patch$
declare def text; patched text; old_body text;
begin
 if to_regprocedure('internal.push_message_for_outbox(uuid)') is null then return; end if;
 def:=pg_get_functiondef('internal.push_message_for_outbox(uuid)'::regprocedure);
 old_body:=substring(def from position('    body := case outbox.payload_ref->>''role''' in def)
   for position('''A player has joined ''||team_name||''.'' end end;' in def)
     + length('''A player has joined ''||team_name||''.'' end end;')
     - position('    body := case outbox.payload_ref->>''role''' in def));
 if position('    body := case outbox.payload_ref->>''role''' in def) = 0
   or position('''A player has joined ''||team_name||''.'' end end;' in def) = 0 then
   raise exception 'push_message_for_outbox: invitation body not found';
 end if;
 patched:=replace(def, old_body,
   '    body := internal.invitation_accepted_push_body(outbox.payload_ref, swedish);
    if body is null then return null; end if;');
 if patched=def then raise exception 'push_message_for_outbox not patched'; end if;
 execute patched;
end
$patch$;

insert into internal.migration_provenance(migration_name,source_kind,source_reference)
values('20270606090000_invitation_accepted_push_names','greenfield','Invitation push names who joined');

notify pgrst, 'reload schema';
