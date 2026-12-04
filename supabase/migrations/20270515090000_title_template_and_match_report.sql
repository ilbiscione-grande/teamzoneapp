-- Decision package 14, step 2 (2026-12-04).
--
-- ROL-02: a leader's title gives its permission template directly. When the
-- titles change, the leader gets the template the titles point to (no
-- template title = the standard set), as long as the leader is not
-- "Anpassad": their permissions must still equal their current template.
-- The one who changes the titles must hold every permission the change
-- gives or takes away (as in the panel); otherwise nothing happens and the
-- panel still suggests the template. Never fails the title save.
--
-- D2: the specialist coach template (goalkeeper/fitness coach) also gets
-- development.manage.
--
-- ROL-05: the team's own match report is published with match.live;
-- publication.manage is for news and the public team page.

-- Panel capabilities per template; the app keeps the same list in
-- lib/src/features/roster/leader_permissions.dart.
create or replace function internal.leader_template_capabilities(template text)
returns text[] language sql immutable set search_path='' as $$
 select array(select v from unnest(case template
  when 'head_coach' then internal.leader_permission_catalog()
  when 'assistant_coach' then array['event.attendance.manage','event.logistics','training.plan',
   'match.plan','match.live','development.manage']
  when 'team_manager' then array['team.roster.manage','event.manage','event.squad.manage',
   'event.attendance.manage','event.attendance.correct_late','event.logistics','match.live','publication.manage']
  when 'specialist_coach' then array['event.attendance.manage','training.plan','development.manage']
  when 'standard' then array['team.roster.manage','event.manage','event.squad.manage',
   'event.attendance.manage','event.attendance.correct_late','event.logistics','training.plan',
   'match.plan','match.live']
  end::text[]) v order by 1)
$$;

-- The template the titles point to, in the app's order of precedence.
create or replace function internal.leader_title_template(titles text[])
returns text language sql immutable set search_path='' as $$
 select case
  when 'head_coach'=any(titles) then 'head_coach'
  when 'assistant_coach'=any(titles) then 'assistant_coach'
  when 'team_manager'=any(titles) then 'team_manager'
  when titles && array['goalkeeper_coach','fitness_coach']::text[] then 'specialist_coach'
  else 'standard' end
$$;

-- Gives the leader the template their titles point to. by_actor: the change
-- is limited to what the signed-in person may give and take away (false only
-- for this migration's own backfill). Returns the template applied, or null.
create or replace function internal.apply_leader_title_template(target_club_id uuid,target_team_id uuid,
 target_person_id uuid,by_actor boolean)
returns text language plpgsql security definer set search_path='' as $$
declare actor_id uuid:=auth.uid(); details core.team_person_details%rowtype; leader_assignment uuid;
 current_caps text[]; current_template text; wanted_template text; wanted text[]; change text;
begin
 if by_actor and actor_id is null then return null; end if;
 select * into details from core.team_person_details where team_id=target_team_id and club_person_id=target_person_id;
 select a.id into leader_assignment from core.assignments a
 join core.club_people p on p.id=a.club_person_id and p.club_id=a.club_id and p.status='active'
 where a.club_id=target_club_id and a.team_id=target_team_id and a.club_person_id=target_person_id
  and a.role_package='leader' and a.state='active' and a.starts_at<=now() and (a.ends_at is null or a.ends_at>now())
 order by a.starts_at limit 1;
 if leader_assignment is null or details.permission_template='custom' then return null; end if;
 current_template:=coalesce(details.permission_template,'standard');
 wanted_template:=internal.leader_title_template(coalesce(details.functions,'{}'));
 if wanted_template=current_template then return null; end if;
 current_caps:=internal.leader_panel_capabilities(target_club_id,target_team_id,target_person_id);
 -- Changed by hand since the template was set: "Anpassad", the title no
 -- longer decides.
 if current_caps<>internal.leader_template_capabilities(current_template) then return null; end if;
 wanted:=internal.leader_template_capabilities(wanted_template);
 if by_actor then
  foreach change in array coalesce(array(
   select v from unnest(wanted) v where not v=any(current_caps)
   union select v from unnest(current_caps) v where not v=any(wanted)),'{}') loop
   if not internal.actor_has_capability(target_club_id,target_team_id,change) then return null; end if;
  end loop;
  if internal.actor_owns_club_person(target_club_id,target_person_id)
   and 'team.leaders.manage'=any(current_caps) and not 'team.leaders.manage'=any(wanted) then return null; end if;
 end if;
 begin
  delete from core.capability_grants
  where assignment_id=leader_assignment and scope_type='team' and scope_id=target_team_id
   and capability=any(current_caps) and not capability=any(wanted) and starts_at>=now();
  update core.capability_grants set ends_at=now()
  where assignment_id=leader_assignment and scope_type='team' and scope_id=target_team_id
   and capability=any(current_caps) and not capability=any(wanted) and starts_at<now()
   and (ends_at is null or ends_at>now());
  insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at,created_by)
  select target_club_id,leader_assignment,v,'team',target_team_id,now(),actor_id
  from unnest(wanted) v where not v=any(current_caps)
  on conflict(assignment_id,capability,scope_type,scope_id) do update
  set starts_at=now(),ends_at=null,revision=core.capability_grants.revision+1,created_by=excluded.created_by;
  -- The team keeps someone who manages its leaders.
  if not internal.team_has_leaders_manager(target_club_id,target_team_id) then
   raise check_violation using message='last_leaders_manager'; end if;
 exception when check_violation then return null;
 end;
 update core.team_person_details set permission_template=wanted_template
 where team_id=target_team_id and club_person_id=target_person_id;
 insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,aggregate_revision,metadata)
 values(target_club_id,actor_id,'team.leader_permissions.title_template.v1','team_person',target_person_id,1,
  jsonb_build_object('team_id',target_team_id,'from',to_jsonb(current_caps),'to',to_jsonb(wanted),
   'template',wanted_template,'previous_template',details.permission_template));
 return wanted_template;
end$$;

create or replace function internal.apply_leader_title_template_trigger()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 -- A row the panel creates (no titles) leaves the panel's choice alone.
 if (tg_op='INSERT' and cardinality(new.functions)>0)
  or (tg_op='UPDATE' and old.functions is distinct from new.functions) then
  perform internal.apply_leader_title_template(new.club_id,new.team_id,new.club_person_id,true);
 end if;
 return null;
end$$;
drop trigger if exists team_person_details_title_template on core.team_person_details;
create trigger team_person_details_title_template after insert or update of functions on core.team_person_details
for each row execute function internal.apply_leader_title_template_trigger();

revoke all on function internal.leader_template_capabilities(text),internal.leader_title_template(text[]),
 internal.apply_leader_title_template(uuid,uuid,uuid,boolean),internal.apply_leader_title_template_trigger()
 from public,anon,authenticated;

-- Specialist coaches who still have the old template set get the new one.
insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at)
select a.club_id,a.id,'development.manage','team',a.team_id,now()
from core.team_person_details d
join core.assignments a on a.club_id=d.club_id and a.team_id=d.team_id and a.club_person_id=d.club_person_id
 and a.role_package='leader' and a.state='active' and a.starts_at<=now() and (a.ends_at is null or a.ends_at>now())
where d.permission_template='specialist_coach'
 and internal.leader_panel_capabilities(d.club_id,d.team_id,d.club_person_id)=array['event.attendance.manage','training.plan']
on conflict(assignment_id,capability,scope_type,scope_id) do update
set starts_at=now(),ends_at=null,revision=core.capability_grants.revision+1;

-- Leaders whose titles already point to a template that only adds to what
-- they have get it now (in practice: head coaches still on the standard
-- set). Changes that would take rights away wait for the next title change.
do $$ declare row_value record;
begin
 for row_value in select d.club_id,d.team_id,d.club_person_id from core.team_person_details d
  where coalesce(d.permission_template,'standard')<>'custom'
   and internal.leader_title_template(coalesce(d.functions,'{}'))<>coalesce(d.permission_template,'standard')
   and internal.leader_template_capabilities(internal.leader_title_template(coalesce(d.functions,'{}')))
    @>internal.leader_template_capabilities(coalesce(d.permission_template,'standard'))
 loop
  perform internal.apply_leader_title_template(row_value.club_id,row_value.team_id,row_value.club_person_id,false);
 end loop;
end$$;

-- ROL-05: match.live publishes the team's report.
do $$ declare definition text; patched text;
begin
 definition:=pg_get_functiondef('internal.get_match_report_for_actor(uuid)'::regprocedure);
 patched:=replace(definition,
  'can_publish:=coalesce(internal.actor_has_capability(e.club_id,e.owning_team_id,''publication.manage''),false);',
  'can_publish:=coalesce(internal.actor_has_event_capability(p_event_id,''match.live''),false);');
 if patched=definition then raise exception 'match report contract changed'; end if;
 execute patched;
end$$;

notify pgrst, 'reload schema';
