-- Decision package 14, step 4 (2026-12-04): PRD-02 and ROL-04.
--
-- PRD-02: IDP becomes Spelarutveckling (module.player_development) and takes
-- the player talks and the player attributes. Individual goals and self-
-- rating are not built yet; they will belong here too.
--
-- ROL-04: a new leader capability player.sensitive (Känsliga
-- spelaruppgifter) guards the talks, a player's survey answers and the
-- attributes. It is in the head coach template and can be given to others.
-- Whoever is the guardian of a player never sees talks or survey answers
-- about that child through their leader role.
--
-- Choices made 2026-12-04:
-- * Leaders who see talks today (development.manage on the team) get
--   player.sensitive now (product owner). Club-scoped holders do not: the
--   club roles see no sensitive player data (D3).
-- * A club admin may give player.sensitive without holding it, so a team is
--   never stuck without anyone who can grant it.
-- * The creator of a club or team who picks Huvudtränare gets the whole
--   template, sensitive included.
-- * A leader without player.sensitive still sees a survey's statistics, but
--   not who answered what.
-- * Formations (Tacticsboard, line-up) keep team.roster.manage.

-- Catalogue.
update core.module_catalog set title = 'Spelarutveckling',
  description = 'Spelarsamtal och spelaregenskaper; senare individuella mål och självskattning'
where key = 'module.player_development';

-- The panel catalogue gets the new capability.
create or replace function internal.leader_permission_catalog()
returns text[] language sql immutable set search_path='' as $$
 select array['team.roster.manage','team.leaders.manage','event.manage','event.squad.manage',
  'event.attendance.manage','event.attendance.correct_late','event.logistics','training.plan',
  'match.plan','match.live','development.manage','publication.manage','player.sensitive']::text[]
$$;

-- Club-scoped event.manage brings the panel set, but no sensitive data.
create or replace function internal.expand_club_scope_event_manage()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.capability='event.manage' and new.scope_type='club' then
  insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at,ends_at,created_by)
  select new.club_id,new.assignment_id,capability.value,'club',new.scope_id,new.starts_at,new.ends_at,new.created_by
  from unnest(internal.leader_permission_catalog()) capability(value)
  where capability.value<>'player.sensitive'
  on conflict(assignment_id,capability,scope_type,scope_id) do nothing;
 end if;
 return new;
end$$;

-- Who may give a capability: its holder; player.sensitive also a club admin.
create or replace function internal.actor_can_grant(target_club_id uuid,target_team_id uuid,capability text)
returns boolean language sql stable security definer set search_path='' as $$
 select internal.actor_has_capability(target_club_id,target_team_id,capability)
  or (capability='player.sensitive' and internal.actor_has_capability(target_club_id,null,'club.memberships.manage'))
$$;

do $$ declare definition text; patched text;
begin
 definition:=pg_get_functiondef('internal.set_leader_permissions_for_actor(uuid,uuid,uuid,text[],text[],text,uuid)'::regprocedure);
 patched:=replace(definition,'if not internal.actor_has_capability(target_club_id,target_team_id,change) then',
  'if not internal.actor_can_grant(target_club_id,target_team_id,change) then');
 if patched=definition then raise exception 'leader permissions contract changed'; end if;
 execute patched;
 definition:=pg_get_functiondef('internal.apply_leader_title_template(uuid,uuid,uuid,boolean)'::regprocedure);
 patched:=replace(definition,'if not internal.actor_has_capability(target_club_id,target_team_id,change) then return null; end if;',
  'if not internal.actor_can_grant(target_club_id,target_team_id,change) then return null; end if;');
 if patched=definition then raise exception 'title template contract changed'; end if;
 execute patched;
 definition:=pg_get_functiondef('internal.list_team_roles_for_actor(uuid,uuid)'::regprocedure);
 patched:=replace(definition,'where internal.actor_has_capability(target_club_id,target_team_id,v)),''{}''))',
  'where internal.actor_can_grant(target_club_id,target_team_id,v)),''{}''))');
 if patched=definition then raise exception 'team roles contract changed'; end if;
 execute patched;
 -- The creator's chosen role is theirs to take: the whole template.
 definition:=pg_get_functiondef('internal.give_creator_team_role(uuid,uuid,text)'::regprocedure);
 patched:=replace(definition,E'  return leader_id;\nend',
  E'  perform internal.apply_leader_title_template(target_club_id, target_team_id, person_id, false);\n  return leader_id;\nend');
 if patched=definition then raise exception 'creator role contract changed'; end if;
 execute patched;
end$$;

-- Backfill: leaders who see talks today keep seeing them.
insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at,ends_at,created_by)
select g.club_id,g.assignment_id,'player.sensitive','team',g.scope_id,now(),g.ends_at,g.created_by
from core.capability_grants g join core.assignments a on a.id=g.assignment_id
where g.capability='development.manage' and g.scope_type='team' and a.role_package='leader' and a.state='active'
 and (a.ends_at is null or a.ends_at>now()) and g.starts_at<=now() and (g.ends_at is null or g.ends_at>now())
on conflict(assignment_id,capability,scope_type,scope_id) do update
set starts_at=now(),ends_at=excluded.ends_at,revision=core.capability_grants.revision+1;
-- A leader whose rights no longer equal their template is "Anpassad".
update core.team_person_details d set permission_template='custom'
where d.permission_template is not null and d.permission_template<>'custom'
 and exists(select 1 from core.assignments a where a.club_id=d.club_id and a.team_id=d.team_id
  and a.club_person_id=d.club_person_id and a.role_package='leader' and a.state='active')
 and internal.leader_panel_capabilities(d.club_id,d.team_id,d.club_person_id)
  <>internal.leader_template_capabilities(d.permission_template);

-- Is the signed-in person a guardian of this player?
create or replace function internal.actor_is_guardian_of(target_club_id uuid,target_person_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from core.guardian_relations relation
  join core.person_account_links link on link.club_person_id=relation.guardian_person_id
   and link.club_id=relation.club_id and link.state='active'
  where link.profile_id=auth.uid() and relation.club_id=target_club_id
   and relation.child_person_id=target_person_id and relation.state='active'
   and relation.starts_at<=now() and (relation.ends_at is null or relation.ends_at>now()))
$$;

-- Sensitive data about one player (or the whole team when the person is
-- null): one of the modules readable (writable to edit), player.sensitive,
-- not about yourself, and never about your own child.
create or replace function internal.require_player_sensitive(target_team_id uuid,target_person_id uuid,
 edit boolean,modules text[])
returns uuid language plpgsql stable security definer set search_path='' as $$
declare club uuid;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select team.club_id into club from core.teams team where team.id=target_team_id;
 if club is null
  or not exists(select 1 from unnest(modules) m where internal.module_allows_read(club,m))
  or not internal.actor_has_capability(club,target_team_id,'player.sensitive') then
  raise insufficient_privilege using message='not_found'; end if;
 if target_person_id is not null and (
   not exists(select 1 from core.club_people person where person.id=target_person_id and person.club_id=club)
   or internal.actor_owns_club_person(club,target_person_id)
   or internal.actor_is_guardian_of(club,target_person_id)) then
  raise insufficient_privilege using message='not_found'; end if;
 if edit and not exists(select 1 from unnest(modules) m where internal.module_allows_write(club,m)) then
  raise insufficient_privilege using message='read_only'; end if;
 return club;
end$$;

-- Talks: Spelarutveckling and player.sensitive.
create or replace function internal.player_talk_club(target_team_id uuid,target_person_id uuid,edit boolean)
returns uuid language plpgsql stable security definer set search_path='' as $$
begin
 return internal.require_player_sensitive(target_team_id,target_person_id,edit,array['module.player_development']);
end$$;

do $$ declare definition text; patched text;
begin
 definition:=pg_get_functiondef('internal.list_player_talks_for_actor(uuid,uuid)'::regprocedure);
 patched:=replace(definition,'''can_edit'',internal.tdp_can_edit(club),',
  '''can_edit'',internal.module_allows_write(club,''module.player_development''),');
 if patched=definition then raise exception 'player talks contract changed'; end if;
 execute patched;
 -- A player's survey answers: player.sensitive, with either module.
 definition:=pg_get_functiondef('internal.get_player_survey_answers_for_actor(uuid,uuid)'::regprocedure);
 patched:=replace(definition,'perform internal.team_survey_club(target_team_id,false);',
  'perform internal.require_player_sensitive(target_team_id,target_person_id,false,
  array[''module.player_development'',''module.team_development'']);');
 if patched=definition then raise exception 'player answers contract changed'; end if;
 execute patched;
end$$;

-- Attributes: Spelarutveckling and player.sensitive; changes need the
-- module writable.
create or replace function internal.require_player_attributes_access(target_club_id uuid,target_team_id uuid)
returns void language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select 1 from core.teams team where team.id=target_team_id and team.club_id=target_club_id) then
  raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_player_sensitive(target_team_id,null,false,array['module.player_development']);
end$$;

-- Formations stay with the squad right.
create or replace function internal.require_team_formations_access(target_club_id uuid,target_team_id uuid)
returns void language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 if not exists(select 1 from core.teams team where team.id=target_team_id and team.club_id=target_club_id)
  or not internal.actor_has_capability(target_club_id,target_team_id,'team.roster.manage') then
  raise insufficient_privilege using message='not_found';
 end if;
end$$;

do $$ declare fn text; definition text; patched text;
begin
 foreach fn in array array[
  'internal.set_player_attributes_for_actor(uuid,uuid,uuid,text[],text[])',
  'internal.set_player_foot_for_actor(uuid,uuid,uuid,text)',
  'internal.save_team_attribute_for_actor(uuid,uuid,uuid,text)',
  'internal.delete_team_attribute_for_actor(uuid,uuid,uuid)'] loop
  definition:=pg_get_functiondef(fn::regprocedure);
  patched:=replace(definition,'perform internal.require_player_attributes_access(target_club_id,target_team_id);',
   'perform internal.require_player_attributes_access(target_club_id,target_team_id);
 if not internal.module_allows_write(target_club_id,''module.player_development'') then
  raise insufficient_privilege using message=''read_only''; end if;');
  if patched=definition then raise exception '% contract changed',fn; end if;
  execute patched;
 end loop;
end$$;

-- A survey's answers: named only for player.sensitive, and never a guardian's
-- own child.
create or replace function internal.get_team_survey_for_actor(target_survey_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare survey core.team_surveys; leads boolean; named boolean;
begin
 survey:=internal.team_survey_for_actor(target_survey_id,false);
 leads:=internal.actor_leads_team(survey.club_id,survey.team_id);
 named:=internal.actor_has_capability(survey.club_id,survey.team_id,'player.sensitive');
 return jsonb_build_object('id',survey.id,'team_id',survey.team_id,'title',survey.title,'intro',survey.intro,
  'questions',survey.questions,'state',survey.state,'open_token',survey.open_token,
  'created_at',survey.created_at,'updated_at',survey.updated_at,
  'can_edit',internal.tdp_can_edit(survey.club_id),
  'answers_named',named,
  'invites',coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id',invite.id,
    'person_id',invite.club_person_id,'name',person.display_name,'token',invite.token,
    'notified_at',invite.notified_at,'reminded_at',invite.reminded_at,
    'has_account',account.id is not null,
    'phone',case when leads then coalesce(account.phone,person.phone) end,
    'email',case when leads then coalesce(account.contact_email,person.contact_email) end,
    'answered_at',(select response.updated_at from core.team_survey_responses response where response.invite_id=invite.id)))
    order by person.display_name,invite.id)
   from core.team_survey_invites invite join core.club_people person on person.id=invite.club_person_id
   left join lateral (select profile.id,profile.phone,profile.contact_email from core.person_account_links link
     join core.profiles profile on profile.id=link.profile_id
     where link.club_person_id=invite.club_person_id and link.state='active'
     order by link.created_at desc limit 1) account on true
   where invite.survey_id=survey.id),'[]'::jsonb),
  'responses',coalesce((select jsonb_agg(jsonb_build_object('id',response.id,
    'invite_id',case when named then response.invite_id end,
    'person_id',case when named then response.club_person_id end,
    'person_name',case when named then person.display_name end,
    'respondent_name',case when named then response.respondent_name end,
    'answers',response.answers,
    'submitted_at',response.submitted_at,'updated_at',response.updated_at)
    order by response.submitted_at,response.id)
   from core.team_survey_responses response left join core.club_people person on person.id=response.club_person_id
   where response.survey_id=survey.id
    and (response.club_person_id is null or not internal.actor_is_guardian_of(survey.club_id,response.club_person_id))),'[]'::jsonb),
  'players',coalesce((select jsonb_agg(jsonb_build_object('person_id',player.person_id,'name',player.name,
    'has_account',player.has_account) order by player.name,player.person_id)
   from internal.team_survey_players(survey.team_id) player),'[]'::jsonb));
end$$;

-- Spelarutveckling's page: the team's players with their talks and ticks.
create or replace function internal.get_player_development_overview_for_actor(target_team_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare club uuid;
begin
 club:=internal.require_player_sensitive(target_team_id,null,false,array['module.player_development']);
 return jsonb_build_object('team_id',target_team_id,
  'can_edit',internal.module_allows_write(club,'module.player_development'),
  'players',coalesce((select jsonb_agg(jsonb_build_object('person_id',player.person_id,'name',player.name,
    'talks',(select count(*) from core.player_talks talk where talk.team_id=target_team_id
      and talk.club_person_id=player.person_id),
    'last_talk',(select max(talk.talked_on) from core.player_talks talk where talk.team_id=target_team_id
      and talk.club_person_id=player.person_id),
    'strengths',(select count(*) from core.player_attributes mark where mark.team_id=target_team_id
      and mark.club_person_id=player.person_id and mark.assessment='strength'),
    'development',(select count(*) from core.player_attributes mark where mark.team_id=target_team_id
      and mark.club_person_id=player.person_id and mark.assessment='development'))
    order by player.name,player.person_id)
   from internal.team_survey_players(target_team_id) player
   where not internal.actor_owns_club_person(club,player.person_id)
    and not internal.actor_is_guardian_of(club,player.person_id)),'[]'::jsonb));
end$$;
create or replace function api.get_player_development_overview(target_team_id uuid)
returns jsonb language sql stable security invoker set search_path=''
as $$select internal.get_player_development_overview_for_actor(target_team_id)$$;

-- The person's page tells the app when the player is the viewer's own
-- child, so it leaves out the tabs the viewer may not open there.
do $$ declare definition text; patched text;
begin
 definition:=pg_get_functiondef('internal.get_roster_person_details_for_actor(uuid,uuid,uuid)'::regprocedure);
 patched:=replace(definition,'''is_self'',internal.actor_owns_club_person(target_club_id,person.id),',
  '''is_self'',internal.actor_owns_club_person(target_club_id,person.id),'
  '''own_child'',internal.actor_is_guardian_of(target_club_id,person.id),');
 if patched=definition then raise exception 'person details contract changed'; end if;
 execute patched;
end$$;

revoke all on function internal.actor_can_grant(uuid,uuid,text),internal.actor_is_guardian_of(uuid,uuid),
 internal.require_player_sensitive(uuid,uuid,boolean,text[]),
 internal.get_player_development_overview_for_actor(uuid) from public,anon,authenticated;
grant execute on function internal.get_player_development_overview_for_actor(uuid) to authenticated;
revoke all on function api.get_player_development_overview(uuid) from public,anon;
grant execute on function api.get_player_development_overview(uuid) to authenticated;

notify pgrst, 'reload schema';
