-- Reseersättning, step 2 (product owner, 2026-12-01):
--   * Notifications: the treasurer hears when trips are sent in, the person
--     when they are approved, rejected or paid (notification list and push).
--   * A reminder near the end of each month to whoever has trips not yet sent.
--   * Suggestions follow the attendance: an activity the person was marked
--     absent from (or declined the callup for) is not suggested, one they
--     attended is marked so the app can add them all at once.

-- Those who decide the club's claims: economy.approve, economy.manage and the
-- club's administrators, as internal.travel_approver for the signed-in actor.
create function internal.travel_approver_profiles(target_club_id uuid)
returns table(profile_id uuid, club_person_id uuid) language sql stable security definer set search_path='' as $$
 select distinct on (link.profile_id) link.profile_id, link.club_person_id
 from core.person_account_links link
 join core.assignments assignment on assignment.club_person_id=link.club_person_id
  and assignment.club_id=link.club_id and assignment.state='active'
  and assignment.starts_at<=now() and (assignment.ends_at is null or assignment.ends_at>now())
 join core.capability_grants grant_row on grant_row.assignment_id=assignment.id
  and grant_row.club_id=assignment.club_id and grant_row.scope_type='club' and grant_row.scope_id=target_club_id
  and grant_row.capability in('economy.approve','economy.manage','club.memberships.manage')
  and grant_row.starts_at<=now() and (grant_row.ends_at is null or grant_row.ends_at>now())
 where link.club_id=target_club_id and link.state='active'
 order by link.profile_id, link.club_person_id
$$;

-- Queued when a claim is sent in and when its state changes. Nobody hears of
-- their own claim as an approver, and nothing is queued without an outbox.
create function internal.travel_claim_notify() returns trigger
language plpgsql security definer set search_path='' as $$
declare kind text; event_id uuid:=gen_random_uuid();
begin
 if to_regclass('internal.notification_outbox') is null then return new; end if;
 if tg_op='INSERT' then kind:='submitted';
 elsif new.state is distinct from old.state and new.state in('approved','rejected','paid') then kind:=new.state;
 else return new; end if;
 if kind='submitted' then
  insert into internal.notification_outbox(club_id,domain_event_id,event_type,aggregate_type,aggregate_id,
   recipient_profile_id,recipient_person_id,payload_ref)
  select new.club_id,event_id,'travel.claim.submitted.v1','travel_claim',new.id,
   approver.profile_id,approver.club_person_id,jsonb_build_object('claim_id',new.id)
  from internal.travel_approver_profiles(new.club_id) approver
  where approver.club_person_id is distinct from new.club_person_id
   and approver.profile_id is distinct from new.submitted_by
   and not exists(select 1 from core.person_account_links own where own.club_person_id=new.club_person_id
    and own.state='active' and own.profile_id=approver.profile_id)
  on conflict do nothing;
 elsif new.club_person_id is not null then
  insert into internal.notification_outbox(club_id,domain_event_id,event_type,aggregate_type,aggregate_id,
   recipient_profile_id,recipient_person_id,payload_ref)
  select distinct on (link.profile_id) new.club_id,event_id,'travel.claim.'||kind||'.v1','travel_claim',new.id,
   link.profile_id,new.club_person_id,jsonb_build_object('claim_id',new.id)
  from core.person_account_links link
  where link.club_person_id=new.club_person_id and link.club_id=new.club_id and link.state='active'
  order by link.profile_id
  on conflict do nothing;
 end if;
 return new;
end$$;

create trigger travel_claim_notify after insert or update of state on core.travel_claims
 for each row execute function internal.travel_claim_notify();

-- The monthly reminder: everyone with trips not yet sent in a club that has
-- the package and the reporting turned on. Once per person and month, so a
-- second run the same month queues nothing.
create function internal.remind_unsent_travel() returns integer
language plpgsql security definer set search_path='' as $$
declare queued integer:=0; month text:=to_char(now() at time zone 'Europe/Stockholm','YYYY-MM');
begin
 if to_regclass('internal.notification_outbox') is null then return 0; end if;
 insert into internal.notification_outbox(club_id,domain_event_id,event_type,aggregate_type,aggregate_id,
  recipient_profile_id,recipient_person_id,payload_ref)
 select distinct on (waiting.club_person_id, link.profile_id) waiting.club_id,
  md5('travel.reminder:'||waiting.club_person_id||':'||month)::uuid,
  'travel.reminder.v1','travel_reminder',waiting.club_person_id,link.profile_id,waiting.club_person_id,
  jsonb_build_object('month',month,'count',waiting.trips)
 from (select t.club_id,t.club_person_id,count(*)::integer trips from core.travel_trips t
   where t.claim_id is null group by t.club_id,t.club_person_id) waiting
 join core.travel_settings settings on settings.club_id=waiting.club_id and settings.enabled
 join core.person_account_links link on link.club_person_id=waiting.club_person_id
  and link.club_id=waiting.club_id and link.state='active'
 where internal.board_economy_access(waiting.club_id)='write'
 order by waiting.club_person_id, link.profile_id
 on conflict do nothing;
 get diagnostics queued=row_count;
 return queued;
end$$;

revoke all on function internal.travel_approver_profiles(uuid),internal.travel_claim_notify(),
 internal.remind_unsent_travel() from public,anon,authenticated;

-- Suggestions follow the attendance. Besides the person's own teams, an
-- activity they were marked present at or accepted a callup for is offered.
-- Several activities on one day are one trip unless the person says otherwise:
-- once the day has a trip, its other activities are no longer offered.
create or replace function internal.travel_suggestions(target_club_id uuid,person uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('event_id',picked.id,'title',picked.title,
   'event_type',picked.event_type,'starts_at',picked.starts_at,'team_name',picked.team_name,
   'attended',picked.attended)
   order by picked.starts_at desc),'[]'::jsonb)
 from (select e.id,e.title,e.event_type,e.starts_at,team.name team_name,
   coalesce(fact.status in('present','late','partial'),false) attended
  from core.events e join core.teams team on team.id=e.owning_team_id
  left join core.attendance_facts fact on fact.event_id=e.id and fact.club_person_id=person
  left join core.callups callup on callup.event_id=e.id and callup.club_person_id=person
   and callup.state<>'cancelled'
  where e.club_id=target_club_id and e.state in('scheduled','completed')
   and e.starts_at>=now()-interval '60 days' and e.starts_at<=now()+interval '12 hours'
   and (exists(select 1 from core.assignments a where a.club_id=target_club_id and a.club_person_id=person
     and a.state='active' and a.starts_at<=now() and (a.ends_at is null or a.ends_at>now())
     and (a.team_id=e.owning_team_id or exists(select 1 from core.event_teams et
      where et.event_id=e.id and et.team_id=a.team_id)))
    or fact.status in('present','late','partial') or callup.state='accepted')
   and fact.status is distinct from 'absent'
   and (fact.status is not null or callup.state is distinct from 'declined')
   and not exists(select 1 from core.travel_trips t where t.club_person_id=person
    and (t.event_id=e.id or t.trip_on=(e.starts_at at time zone 'Europe/Stockholm')::date))
   and internal.actor_can_read_event(e.id)
  order by e.starts_at desc limit 60) picked
$$;

-- The texts, links and pushes. Patched in where the notification functions
-- exist (not in the local SQL tests).
do $patch$
declare def text; patched text;
begin
 if to_regprocedure('internal.notification_title(text)') is null then return; end if;

 def:=pg_get_functiondef('internal.notification_title(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''team.survey.reminded.v1'' then ''Påminnelse om enkät''',
  'when event_type = ''travel.claim.submitted.v1'' then ''Reseersättning att godkänna''
  when event_type = ''travel.claim.approved.v1'' then ''Reseersättningen är godkänd''
  when event_type = ''travel.claim.rejected.v1'' then ''Reseersättningen avslogs''
  when event_type = ''travel.claim.paid.v1'' then ''Reseersättningen är utbetald''
  when event_type = ''travel.reminder.v1'' then ''Resor att skicka in''
  when event_type = ''team.survey.reminded.v1'' then ''Påminnelse om enkät''');
 if patched=def then raise exception 'notification_title not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_preview(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''team.survey.reminded.v1'' then',
  'when event_type = ''travel.claim.submitted.v1'' then ''Resor väntar på beslut under Reseersättningar.''
  when event_type = ''travel.claim.rejected.v1'' then ''Öppna Mina resor för att se varför.''
  when event_type in (''travel.claim.approved.v1'', ''travel.claim.paid.v1'') then ''Öppna Mina resor för att se inskicket.''
  when event_type = ''travel.reminder.v1'' then ''Du har resor som inte är inskickade till klubben.''
  when event_type = ''team.survey.reminded.v1'' then');
 if patched=def then raise exception 'notification_preview not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_deep_link(internal.notification_outbox)'::regprocedure);
 patched:=replace(def,'when outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'')',
  'when outbox.event_type = ''travel.claim.submitted.v1'' then ''/travel-claims''
    when outbox.event_type like ''travel.%'' then ''/trips''
    when outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'')');
 if patched=def then raise exception 'notification_deep_link not patched'; end if;
 execute patched;

 -- The push names the trips and the amount, never who sent them. Not sent
 -- once the claim has moved on, or when nothing is left to send in.
 def:=pg_get_functiondef('internal.push_message_for_outbox(uuid)'::regprocedure);
 patched:=replace(def,'  elsif outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'') then',
  '  elsif outbox.event_type like ''travel.claim.%'' then
    select claim.trip_count||case when swedish then case when claim.trip_count=1 then '' resa'' else '' resor'' end
       else case when claim.trip_count=1 then '' trip'' else '' trips'' end end
      ||'' · ''||claim.amount||'' kr'' into team_name
    from core.travel_claims claim
    where outbox.payload_ref->>''claim_id'' ~ ''^[0-9a-fA-F-]{36}$''
      and claim.id = (outbox.payload_ref->>''claim_id'')::uuid
      and claim.state = split_part(outbox.event_type, ''.'', 3);
    if team_name is null then return null; end if;
    title := case split_part(outbox.event_type, ''.'', 3)
      when ''submitted'' then case when swedish then ''Reseersättning att godkänna'' else ''A travel claim to decide'' end
      when ''approved'' then case when swedish then ''Reseersättningen är godkänd'' else ''Your travel claim is approved'' end
      when ''rejected'' then case when swedish then ''Reseersättningen avslogs'' else ''Your travel claim was rejected'' end
      else case when swedish then ''Reseersättningen är utbetald'' else ''Your travel claim is paid'' end end;
    body := team_name;
  elsif outbox.event_type = ''travel.reminder.v1'' then
    select count(*)::integer::text into team_name from core.travel_trips trip
    where trip.club_person_id = outbox.recipient_person_id and trip.club_id = outbox.club_id
      and trip.claim_id is null;
    if coalesce(team_name, ''0'') = ''0'' then return null; end if;
    title := case when swedish then ''Resor att skicka in'' else ''Trips to send in'' end;
    body := case when swedish then team_name||case when team_name = ''1'' then '' resa väntar'' else '' resor väntar'' end
        ||'' på att skickas till klubben.''
      else team_name||case when team_name = ''1'' then '' trip is'' else '' trips are'' end||'' waiting to be sent to the club.'' end;
  elsif outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'') then');
 if patched=def then raise exception 'push_message_for_outbox not patched'; end if;
 execute patched;
end
$patch$;

-- On the 26th at 16:00 UTC, so there are a few days left of the month.
do $$
declare existing_job_id bigint;
begin
 if exists(select 1 from pg_namespace where nspname='cron') then
  for existing_job_id in select jobid from cron.job where jobname='travel-monthly-reminder' loop
   perform cron.unschedule(existing_job_id);
  end loop;
  perform cron.schedule('travel-monthly-reminder','0 16 26 * *','select internal.remind_unsent_travel();');
 end if;
end $$;
notify pgrst, 'reload schema';
