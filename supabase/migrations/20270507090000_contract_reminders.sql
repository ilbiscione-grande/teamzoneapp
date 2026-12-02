-- Kontrakt (product owner, 2026-12-02): a reminder when contracts end.
-- Those who manage the club's contracts hear when a signed contract comes
-- within 60 days of its end, and again within 14 days. One notification per
-- club and day however many contracts it is about, and never a name: the
-- push says how many and when the first one ends. An extended contract (a
-- new end date) is reminded of again.

create table core.contract_reminders(
 contract_id uuid not null references core.contracts(id) on delete cascade,
 days integer not null check(days in(14,60)),
 ends_on date not null,
 queued_on date not null,
 primary key(contract_id,days,ends_on)
);
alter table core.contract_reminders enable row level security;
revoke all on core.contract_reminders from public,anon,authenticated;

-- Those who edit the club's contracts (internal.contract_editor for the
-- signed-in actor): club administrators, board.manage and economy.manage.
create function internal.contract_manager_profiles(target_club_id uuid)
returns table(profile_id uuid, club_person_id uuid) language sql stable security definer set search_path='' as $$
 select distinct on (link.profile_id) link.profile_id, link.club_person_id
 from core.person_account_links link
 join core.assignments assignment on assignment.club_person_id=link.club_person_id
  and assignment.club_id=link.club_id and assignment.state='active'
  and assignment.starts_at<=now() and (assignment.ends_at is null or assignment.ends_at>now())
 join core.capability_grants grant_row on grant_row.assignment_id=assignment.id
  and grant_row.club_id=assignment.club_id and grant_row.scope_type='club' and grant_row.scope_id=target_club_id
  and grant_row.capability in('board.manage','economy.manage','club.memberships.manage')
  and grant_row.starts_at<=now() and (grant_row.ends_at is null or grant_row.ends_at>now())
 where link.club_id=target_club_id and link.state='active'
 order by link.profile_id, link.club_person_id
$$;

-- Run daily. A contract is marked once per threshold and end date, so a day
-- the job did not run is caught up the next, and a second run queues nothing.
create function internal.remind_expiring_contracts() returns integer
language plpgsql security definer set search_path='' as $$
declare today date:=(now() at time zone 'Europe/Stockholm')::date; queued integer:=0;
begin
 if to_regclass('internal.notification_outbox') is null then return 0; end if;
 with due as (
  select c.id,c.club_id,c.ends_on,threshold.days from core.contracts c
  cross join (values(60),(14)) threshold(days)
  where c.state='signed' and c.ends_on is not null and c.ends_on between today and today+threshold.days
   and internal.board_economy_access(c.club_id)='write'
   and not exists(select 1 from core.contract_reminders r where r.contract_id=c.id and r.days=threshold.days
    and r.ends_on=c.ends_on)),
 marked as (
  insert into core.contract_reminders(contract_id,days,ends_on,queued_on)
  select due.id,due.days,due.ends_on,today from due on conflict do nothing returning contract_id),
 clubs as (select distinct due.club_id from due where due.id in(select contract_id from marked))
 insert into internal.notification_outbox(club_id,domain_event_id,event_type,aggregate_type,aggregate_id,
  recipient_profile_id,recipient_person_id,payload_ref)
 select clubs.club_id,md5('contract.expiring:'||clubs.club_id||':'||today)::uuid,'contract.expiring.v1',
  'contract_reminder',clubs.club_id,manager.profile_id,manager.club_person_id,jsonb_build_object('on',today)
 from clubs cross join lateral internal.contract_manager_profiles(clubs.club_id) manager
 on conflict do nothing;
 get diagnostics queued=row_count;
 return queued;
end$$;

-- "2 kontrakt löper ut inom 60 dagar, det första om 14 dagar." Counted when
-- the push goes, so a contract extended or ended since is left out; null
-- when none is left.
create function internal.contract_reminder_body(target_club_id uuid,swedish boolean)
returns text language plpgsql stable security definer set search_path='' as $$
declare today date:=(now() at time zone 'Europe/Stockholm')::date; total integer; first_day integer; at_text text;
begin
 select count(*)::integer,min(c.ends_on)-today into total,first_day from core.contracts c
 where c.club_id=target_club_id and c.state='signed' and c.ends_on between today and today+60;
 if total=0 then return null; end if;
 at_text:=case when first_day=0 then case when swedish then 'i dag' else 'today' end
  when first_day=1 then case when swedish then 'i morgon' else 'tomorrow' end
  else case when swedish then 'om '||first_day||' dagar' else 'in '||first_day||' days' end end;
 return case when swedish then
   case when total=1 then 'Ett kontrakt löper ut '||at_text||'.'
    else total||' kontrakt löper ut inom 60 dagar, det första '||at_text||'.' end
  else case when total=1 then 'A contract ends '||at_text||'.'
    else total||' contracts end within 60 days, the first '||at_text||'.' end end;
end$$;

revoke all on function internal.contract_manager_profiles(uuid),internal.remind_expiring_contracts(),
 internal.contract_reminder_body(uuid,boolean) from public,anon,authenticated;

-- The texts, link and push. Patched in where the notification functions
-- exist (not in the local SQL tests).
do $patch$
declare def text; patched text;
begin
 if to_regprocedure('internal.notification_title(text)') is null then return; end if;

 def:=pg_get_functiondef('internal.notification_title(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''team.survey.reminded.v1'' then ''Påminnelse om enkät''',
  'when event_type = ''contract.expiring.v1'' then ''Kontrakt löper ut''
  when event_type = ''team.survey.reminded.v1'' then ''Påminnelse om enkät''');
 if patched=def then raise exception 'notification_title not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_preview(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''team.survey.reminded.v1'' then',
  'when event_type = ''contract.expiring.v1'' then ''Öppna Kontrakt för att se vilka avtal som löper ut.''
  when event_type = ''team.survey.reminded.v1'' then');
 if patched=def then raise exception 'notification_preview not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_deep_link(internal.notification_outbox)'::regprocedure);
 patched:=replace(def,'when outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'')',
  'when outbox.event_type = ''contract.expiring.v1'' then ''/contracts?filter=expiring''
    when outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'')');
 if patched=def then raise exception 'notification_deep_link not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.push_message_for_outbox(uuid)'::regprocedure);
 patched:=replace(def,'  elsif outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'') then',
  '  elsif outbox.event_type = ''contract.expiring.v1'' then
    body := internal.contract_reminder_body(outbox.club_id, swedish);
    if body is null then return null; end if;
    title := case when swedish then ''Kontrakt löper ut'' else ''Contracts ending'' end;
  elsif outbox.event_type in (''team.survey.invited.v1'', ''team.survey.reminded.v1'') then');
 if patched=def then raise exception 'push_message_for_outbox not patched'; end if;
 execute patched;
end
$patch$;

-- Every morning at 06:00 UTC.
do $$
declare existing_job_id bigint;
begin
 if exists(select 1 from pg_namespace where nspname='cron') then
  for existing_job_id in select jobid from cron.job where jobname='contract-expiry-reminder' loop
   perform cron.unschedule(existing_job_id);
  end loop;
  perform cron.schedule('contract-expiry-reminder','0 6 * * *','select internal.remind_expiring_contracts();');
 end if;
end $$;
notify pgrst, 'reload schema';
