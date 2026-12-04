-- Decision package 14, step 5a (2026-12-04): ROL-06 and ROL-09.
--
-- ROL-06: club.memberships.manage ("Medlemmar och lag", in practice the
-- club admin) is renamed club.admin everywhere (product owner 2026-12-04:
-- the whole rename, not just a new label). A new club.register.manage
-- (Kansli/registeransvarig) gives the member register and the fees, not
-- teams, roles or permissions. club.admin includes club.register.manage.
--
-- ROL-09: the page Klubbens roller handles every club right, also those
-- that had no page: referee payments, safeguarding, moderation, billing,
-- and the economy rights of someone without a board post. Board posts are
-- shown there, locked: their rights follow the post.
--
-- Choices made 2026-12-04:
-- * A club admin may give the club rights without holding them (else the
--   rights that had no page could never be given; on live no one held
--   billing). The economy rights only their holders may give, so an admin
--   cannot attest the books around the board.
-- * Apps and the public site that still ask for club.memberships.manage get
--   it as an alias in api.get_my_contexts until they are deployed again.
-- * Sportansvarig (ROL-07, club.teams.read) is step 5b.

-- 1. Every function that names the old right names the new one. Done
-- first, so the guard that keeps a club admin knows the new name when the
-- grants are renamed below.
do $$ declare fn record; definition text; changed int := 0;
begin
 for fn in
  select p.oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname not in ('pg_catalog','information_schema') and p.prokind in ('f','p')
   and not exists(select 1 from pg_depend d where d.objid=p.oid and d.deptype='e')
   and case when p.prokind in ('f','p') then pg_get_functiondef(p.oid) end like '%club.memberships.manage%'
 loop
  definition:=pg_get_functiondef(fn.oid);
  execute replace(definition,'club.memberships.manage','club.admin');
  changed:=changed+1;
 end loop;
 if changed<50 then raise exception 'club admin rename found only % functions',changed; end if;
end$$;

-- 2. The grants and the assistant's areas.
update core.capability_grants set capability='club.admin',revision=revision+1
where capability='club.memberships.manage';
update internal.assistant_specialist_area_registry
set capabilities=array_replace(capabilities,'club.memberships.manage','club.admin')
where 'club.memberships.manage'=any(capabilities);

-- 3. club.admin includes club.register.manage; the register and the fees
-- ask for the new right.
do $$ declare definition text; patched text; target text;
begin
 definition:=pg_get_functiondef('internal.actor_has_capability(uuid,uuid,text)'::regprocedure);
 patched:=replace(definition,'grant_row.capability = required_capability
        or (',
  'grant_row.capability = required_capability
        or (required_capability = ''club.register.manage'' and grant_row.capability = ''club.admin'')
        or (');
 if patched=definition then raise exception 'capability check contract changed'; end if;
 execute patched;
 foreach target in array array['internal.get_club_member_register_for_actor(uuid)',
  'internal.set_club_membership_for_actor(uuid,uuid,boolean,text,bigint,uuid)',
  'internal.set_club_person_email_for_actor(uuid,uuid,text)'] loop
  definition:=pg_get_functiondef(target::regprocedure);
  patched:=replace(definition,'internal.actor_has_capability(target_club_id, null, ''club.admin'')',
   'internal.actor_has_capability(target_club_id, null, ''club.register.manage'')');
  if patched=definition then raise exception 'register contract changed: %',target; end if;
  execute patched;
 end loop;
 definition:=pg_get_functiondef('internal.actor_can_manage_club_fees(uuid)'::regprocedure);
 patched:=replace(definition,'internal.actor_has_capability(target_club_id, null, ''club.admin'')',
  'internal.actor_has_capability(target_club_id, null, ''club.register.manage'')');
 if patched=definition then raise exception 'fees contract changed'; end if;
 execute patched;
end$$;

-- 4. Klubbens roller: every club right.
create or replace function internal.club_permission_catalog()
returns text[] language sql immutable set search_path='' as $$
 select array['club.admin','club.register.manage','publication.manage','club.messaging.manage',
  'club.referees.manage','club.referees.pay','club.safeguarding.manage','message.moderate',
  'club.billing.manage','economy.read','economy.post','economy.approve']::text[]
$$;

-- Who may give a club right: the club admin, except the economy rights,
-- which only their holders may give.
create or replace function internal.actor_can_grant_club(target_club_id uuid,capability text)
returns boolean language sql stable security definer set search_path='' as $$
 select internal.actor_has_capability(target_club_id,null,capability)
  or (capability not like 'economy.%' and internal.actor_has_capability(target_club_id,null,'club.admin'))
$$;

do $$ declare definition text; patched text;
begin
 definition:=pg_get_functiondef('internal.set_club_permissions_for_actor(uuid,uuid,text[],text[],uuid)'::regprocedure);
 patched:=replace(definition,'if not internal.actor_has_capability(target_club_id, null, change) then',
  'if not internal.actor_can_grant_club(target_club_id, change) then');
 if patched=definition then raise exception 'club permissions contract changed'; end if;
 execute patched;
end$$;

create or replace function internal.get_club_permissions_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or not internal.actor_has_capability(target_club_id,null,'club.admin') then
  raise insufficient_privilege using message='not_found';
 end if;
 return jsonb_build_object(
  'grantable',to_jsonb(array(select capability from unnest(internal.club_permission_catalog()) capability
   where internal.actor_can_grant_club(target_club_id,capability))),
  'people',coalesce((select jsonb_agg(jsonb_build_object(
    'person_id',person.id,'name',person.display_name,
    'capabilities',to_jsonb(internal.club_panel_capabilities(target_club_id,person.id)),
    'is_self',internal.actor_owns_club_person(target_club_id,person.id),
    -- The running board posts: their rights follow the post, locked here.
    'board',coalesce((select jsonb_agg(jsonb_build_object('office',mandate.office,
       'capabilities',to_jsonb(internal.board_office_capabilities(mandate.office))) order by mandate.office)
      from core.board_mandates mandate join core.assignments holder on holder.id=mandate.assignment_id
      where mandate.club_id=target_club_id and holder.club_person_id=person.id and mandate.state='active'
       and mandate.starts_at<=now() and mandate.ends_at>now()),'[]'::jsonb))
    order by person.display_name)
   from core.club_people person
   where person.club_id=target_club_id and person.status='active'
    and exists(select 1 from core.assignments assignment
     where assignment.club_id=target_club_id and assignment.club_person_id=person.id
      and assignment.team_id is null and assignment.role_package='club_functionary'
      and assignment.state='active' and assignment.starts_at<=now()
      and (assignment.ends_at is null or assignment.ends_at>now()))),'[]'::jsonb));
end$$;

-- 5. Apps from before the rename still ask for club.memberships.manage.
create or replace function api.get_my_contexts()
returns table(context_id uuid,club_id uuid,club_name text,team_id uuid,team_name text,role_package text,capabilities text[])
language sql stable set search_path='' as $$
 select c.context_id,c.club_id,c.club_name,c.team_id,c.team_name,c.role_package,
  case when 'club.admin'=any(c.capabilities)
   then array(select distinct v from unnest(c.capabilities||'club.memberships.manage'::text) v order by 1)
   else c.capabilities end
 from internal.get_my_contexts_for_actor() c
$$;

revoke all on function internal.actor_can_grant_club(uuid,text) from public,anon,authenticated;

notify pgrst, 'reload schema';
