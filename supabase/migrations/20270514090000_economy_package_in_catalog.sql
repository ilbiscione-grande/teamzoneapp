-- Styrelse & ekonomi in the module catalogue (decision package 14, PRD-04,
-- 2026-12-04). The package (entitlement module.economy: Ekonomi,
-- Reseersättning, Kontrakt) is read like every other module through
-- internal.club_module_access, so after it has ended everything in it can
-- still be read but nothing changed (BED-05). Before this the bookkeeping
-- and the home card read the older internal.entitlement_allows_write, so an
-- ended package hid the bookkeeping altogether.
--  * The catalogue gets a scope: 'team' for the coaching modules shown in a
--    team's Arbetsytor, 'club' for packages bought for the club's office.
--    api.get_team_modules lists the team modules only, as before.
--  * Ekonomi: reading needs the package written or ended; every change needs
--    it written ('package_read_only' after it has ended). Without the
--    package nothing is read ('not_found', as before). The overview says
--    which, so the page hides its buttons.
--  * Home shows the economy card while the package can be read.

alter table core.module_catalog
  add column scope text not null default 'team' check (scope in ('team', 'club'));

insert into core.module_catalog (key, title, description, beta_open, sort, scope) values
  ('module.economy', 'Styrelse & ekonomi', 'Bokföring, reseersättning och kontrakt för klubbens styrelse och kassör', false, 50, 'club')
on conflict (key) do update set title = excluded.title, description = excluded.description, scope = excluded.scope;

-- As in 20261202090000, with the team modules only.
create or replace function internal.get_team_modules_for_actor(target_team_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  club uuid;
  linked boolean;
begin
  if auth.uid() is null then raise insufficient_privilege using message = 'unauthenticated'; end if;
  select team.club_id into club from core.teams team where team.id = target_team_id;
  if club is null or not internal.actor_has_club_access(club) then raise insufficient_privilege using message = 'not_found'; end if;
  linked := internal.club_module_access(club, 'webtool.tacticsboard_link') = 'write';
  return jsonb_build_object(
    'team_id', target_team_id,
    'club_id', club,
    'modules', coalesce((
      select jsonb_agg(jsonb_build_object(
        'key', catalog.key, 'title', catalog.title, 'description', catalog.description,
        'beta', catalog.beta_open, 'access', internal.club_module_access(club, catalog.key)
      ) order by catalog.sort)
      from core.module_catalog catalog where catalog.scope = 'team'), '[]'::jsonb),
    'levels', (
      select jsonb_object_agg(areas.area, case
        when areas.tacticsboard and linked then 'tacticsboard'
        when internal.module_allows_read(club, areas.module_key) then 'module'
        else 'base' end)
      from internal.module_areas() areas)
  );
end;
$$;

-- Ekonomi's gate: reading with the package written or ended, changing only
-- while it is written.
create or replace function internal.require_economy_actor(target_club_id uuid, target_capability text)
returns uuid language plpgsql stable security definer set search_path = '' as $$
declare
  actor_id uuid := auth.uid();
  access text;
begin
  if actor_id is null then raise insufficient_privilege using message = 'unauthenticated'; end if;
  access := internal.club_module_access(target_club_id, 'module.economy');
  if not internal.actor_has_capability(target_club_id, null, target_capability) or access = 'none' then
    raise insufficient_privilege using message = 'not_found';
  end if;
  if target_capability <> 'economy.read' and access <> 'write' then
    raise insufficient_privilege using message = 'package_read_only';
  end if;
  return actor_id;
end;
$$;

-- As in 20270511090000, with the package's access.
create or replace function internal.get_economy_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform internal.require_economy_actor(target_club_id,'economy.read');
 return jsonb_build_object(
  'access',internal.club_module_access(target_club_id,'module.economy'),
  'accounts',(select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'team_id',a.team_id,'name',a.name,'currency',a.currency,'state',a.state) order by a.name),'[]'::jsonb) from core.economy_accounts a where a.club_id=target_club_id),
  'entries',(select coalesce(jsonb_agg(jsonb_build_object(
    'id',e.id,'account_id',e.account_id,'amount_minor',e.amount_minor,'currency',e.currency,
    'direction',e.direction,'category',e.category,'state',e.state,'risk_level',e.risk_level,
    'reason',e.reason,'source_kind',e.source_kind,
    'reversal_of',e.reversal_of,
    'reversal_state',(select child.state from core.economy_ledger_entries child where child.reversal_of=e.id),
    'created_at',e.created_at,'posted_at',e.posted_at,
    'required_approvals',case when e.risk_level='high' then 2 else 0 end,
    'approval_count',(select count(*) from core.economy_entry_approvals ea where ea.entry_id=e.id and ea.decision='approved'),
    'current_actor_approved',exists(select 1 from core.economy_entry_approvals ea where ea.entry_id=e.id and ea.approver_profile_id=auth.uid()),
    'approvers',(select coalesce(jsonb_agg(jsonb_build_object('profile_id',ea.approver_profile_id,'display_name',p.display_name,'decision',ea.decision) order by ea.decided_at),'[]'::jsonb) from core.economy_entry_approvals ea join core.profiles p on p.id=ea.approver_profile_id where ea.entry_id=e.id)
  ) order by e.created_at desc),'[]'::jsonb) from core.economy_ledger_entries e where e.club_id=target_club_id)
 );
end$$;

-- Home: the live version (20270312090000) with the economy card while the
-- package can be read.
CREATE OR REPLACE FUNCTION internal.get_club_home_for_actor(target_context_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor_context record;
  own_person_ids uuid[];
  own_name text;
  can_board boolean;
  can_economy boolean;
  can_members boolean;
  can_publication boolean;
begin
  if auth.uid() is null then
    raise insufficient_privilege using message = 'unauthenticated';
  end if;
  select * into actor_context from internal.get_my_contexts_for_actor()
  where context_id = target_context_id;
  if actor_context.context_id is null or actor_context.team_id is not null then
    raise insufficient_privilege using message = 'not_found';
  end if;

  select array_agg(link.club_person_id), min(person.display_name)
  into own_person_ids, own_name
  from core.person_account_links link
  join core.club_people person on person.id = link.club_person_id and person.club_id = link.club_id
  where link.profile_id = auth.uid() and link.club_id = actor_context.club_id and link.state = 'active';

  can_board := internal.actor_has_capability(actor_context.club_id, null, 'board.read');
  -- The economy while the package can be read (written or ended), as on the page.
  can_economy := internal.actor_has_capability(actor_context.club_id, null, 'economy.read')
    and internal.module_allows_read(actor_context.club_id, 'module.economy');
  can_members := internal.actor_has_capability(actor_context.club_id, null, 'club.memberships.manage');
  can_publication := internal.actor_has_capability(actor_context.club_id, null, 'publication.manage');

  return jsonb_build_object(
    'club_id', actor_context.club_id,
    'own_name', own_name,
    'own_offices', coalesce((
      select jsonb_agg(distinct mandate.office)
      from core.board_mandates mandate
      join core.assignments assignment on assignment.id = mandate.assignment_id and assignment.club_id = mandate.club_id
      where mandate.club_id = actor_context.club_id and mandate.state = 'active'
        and mandate.starts_at <= now() and mandate.ends_at > now()
        and assignment.club_person_id = any(own_person_ids)
    ), '[]'::jsonb),
    'board', case when can_board then jsonb_build_object(
      'active_mandates', (select count(*) from core.board_mandates mandate
        where mandate.club_id = actor_context.club_id and mandate.state = 'active'
          and mandate.starts_at <= now() and mandate.ends_at > now()),
      'pending_changes', (select count(*) from core.board_mandate_changes change
        where change.club_id = actor_context.club_id and change.state = 'pending')
    ) end,
    'economy', case when can_economy then jsonb_build_object(
      'accounts', (select count(*) from core.economy_accounts account
        where account.club_id = actor_context.club_id and account.state = 'active'),
      'pending_entries', (select count(*) from core.economy_ledger_entries entry
        where entry.club_id = actor_context.club_id and entry.state = 'pending')
    ) end,
    'members', case when can_members then jsonb_build_object(
      'pending_applications', (select count(*) from core.membership_applications application
        where application.club_id = actor_context.club_id and application.status = 'pending'),
      'pending_team_requests', (select count(*) from core.team_creation_requests request
        where request.club_id = actor_context.club_id and request.state = 'pending')
    ) end,
    'publication', case when can_publication then jsonb_build_object(
      'pending_team_pages', (select count(*) from core.team_publication_requests request
        where request.club_id = actor_context.club_id and request.status = 'pending')
    ) end,
    'can_announce', internal.actor_has_capability(actor_context.club_id, null, 'club.messaging.manage'),
    'my_meetings', internal.my_leader_group_meetings(actor_context.club_id),
    'teams', coalesce((
      select jsonb_agg(jsonb_build_object(
        'team_id', team.id,
        'name', team.name,
        'member_count', (select count(*) from core.assignments assignment
          where assignment.club_id = team.club_id and assignment.team_id = team.id
            and assignment.state = 'active' and assignment.starts_at <= now()
            and (assignment.ends_at is null or assignment.ends_at > now())),
        'upcoming', coalesce((
          select jsonb_agg(jsonb_build_object(
            'title', upcoming.title, 'event_type', upcoming.event_type,
            'starts_at', upcoming.starts_at, 'ends_at', upcoming.ends_at,
            'all_day', upcoming.all_day, 'location_name', upcoming.location_name
          ) order by upcoming.starts_at)
          from (
            select event_row.title, event_row.event_type, event_row.starts_at,
              event_row.ends_at, event_row.all_day, location.name location_name
            from core.events event_row
            join core.event_teams relation on relation.event_id = event_row.id
              and relation.club_id = event_row.club_id and relation.team_id = team.id
            left join core.event_locations location on location.id = event_row.location_id
            where event_row.club_id = team.club_id and event_row.state = 'scheduled'
              and event_row.archived_at is null and event_row.ends_at > now()
            order by event_row.starts_at
            limit 5
          ) upcoming
        ), '[]'::jsonb)
      ) order by team.name)
      from core.teams team
      where team.club_id = actor_context.club_id and team.status = 'active'
    ), '[]'::jsonb)
  );
end;
$function$
;

notify pgrst, 'reload schema';
