// Decision package 14, step 5a (2026-12-04): club.memberships.manage is
// renamed club.admin in every function and grant; club.admin includes the
// new club.register.manage; Klubbens roller lists every club right and the
// board posts; an admin may give the club rights, not the economy ones;
// older apps get the old name as an alias.
// node supabase/tests/club_admin_roles.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = (k, n) => `${k}0000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const club = id(1, 1);
const A = id('a', 1), K = id('a', 2), T = id('a', 3);   // admin, kansli, treasurer
const pA = id(4, 1), pK = id(4, 2), pT = id(4, 3);
const OLD = 'club.memberships.manage';

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.club_people(id uuid primary key,club_id uuid,display_name text,status text default 'active');
create table core.person_account_links(club_id uuid,club_person_id uuid,profile_id uuid,state text default 'active');
create table core.assignments(id uuid primary key default gen_random_uuid(),club_id uuid,team_id uuid,club_person_id uuid,
 role_package text,state text default 'active',starts_at timestamptz default now()-interval '1 day',ends_at timestamptz);
create table core.capability_grants(id uuid primary key default gen_random_uuid(),club_id uuid,assignment_id uuid,capability text,
 scope_type text,scope_id uuid,starts_at timestamptz default now()-interval '1 day',ends_at timestamptz,created_by uuid,revision bigint default 1,
 unique(assignment_id,capability,scope_type,scope_id));
create table core.board_mandates(club_id uuid,assignment_id uuid,office text,state text,starts_at timestamptz,ends_at timestamptz);
create table internal.assistant_specialist_area_registry(area text,capabilities text[]);
create function internal.actor_owns_club_person(c uuid,p uuid) returns boolean language sql stable as
 $$select exists(select 1 from core.person_account_links l where l.profile_id=auth.uid() and l.club_person_id=p)$$;
create function internal.board_office_capabilities(office text) returns text[] language sql immutable as
 $$select case office when 'treasurer' then array['board.read','economy.read','economy.post','economy.approve'] else array[]::text[] end$$;
-- The old forms, with the texts the migration patches.
create function internal.actor_has_capability(target_club_id uuid,target_team_id uuid,required_capability text)
returns boolean language sql stable security definer set search_path='' as $f$
 select exists(select 1 from core.person_account_links link
  join core.assignments assignment on assignment.club_person_id=link.club_person_id and assignment.state='active'
  join core.capability_grants grant_row on grant_row.assignment_id=assignment.id
  where link.profile_id=auth.uid() and assignment.club_id=target_club_id
      and (
        grant_row.capability = required_capability
        or (
          required_capability = 'club.memberships.manage'
          and target_team_id is not null
          and grant_row.capability = 'team.roster.manage'
        )
      ))
 or exists(select 1 from core.person_account_links link
  join core.assignments holder on holder.club_person_id=link.club_person_id
  join core.board_mandates mandate on mandate.assignment_id=holder.id and mandate.state='active'
  where link.profile_id=auth.uid() and required_capability=any(internal.board_office_capabilities(mandate.office)))
$f$;
create function internal.get_club_member_register_for_actor(target_club_id uuid) returns jsonb language plpgsql as $f$
begin
  if auth.uid() is null or not internal.actor_has_capability(target_club_id, null, 'club.memberships.manage') then
    raise insufficient_privilege using message = 'not_found';
  end if;
  return '{}'::jsonb;
end$f$;
create function internal.set_club_membership_for_actor(target_club_id uuid,p uuid,m boolean,c text,r bigint,k uuid) returns jsonb language plpgsql as $f$
begin
  if not internal.actor_has_capability(target_club_id, null, 'club.memberships.manage') then raise exception 'not_found'; end if;
  return '{}'::jsonb;
end$f$;
create function internal.set_club_person_email_for_actor(target_club_id uuid,p uuid,e text) returns jsonb language plpgsql as $f$
begin
  if not internal.actor_has_capability(target_club_id, null, 'club.memberships.manage') then raise exception 'not_found'; end if;
  return '{}'::jsonb;
end$f$;
create function internal.actor_can_manage_club_fees(target_club_id uuid) returns boolean language sql stable as $f$
  select auth.uid() is not null and (internal.actor_has_capability(target_club_id, null, 'club.memberships.manage')
    or internal.actor_has_capability(target_club_id, null, 'economy.manage'))
$f$;
create function internal.club_permission_catalog() returns text[] language sql immutable as $f$select array['club.memberships.manage']$f$;
create function internal.club_panel_capabilities(target_club_id uuid,target_person_id uuid) returns text[] language sql stable as $f$
 select coalesce(array(select distinct g.capability from core.capability_grants g join core.assignments a on a.id=g.assignment_id
  where a.club_person_id=target_person_id and g.scope_type='club' and g.capability=any(internal.club_permission_catalog()) order by 1),'{}')
$f$;
create function internal.set_club_permissions_for_actor(target_club_id uuid,target_person_id uuid,new_capabilities text[],expected_capabilities text[],idempotency_key uuid)
returns jsonb language plpgsql as $f$
declare change text;
begin
  foreach change in array new_capabilities loop
    if not internal.actor_has_capability(target_club_id, null, change) then
      raise check_violation using message = 'not_grantable';
    end if;
  end loop;
  return '{}'::jsonb;
end$f$;
create function internal.get_my_contexts_for_actor() returns table(context_id uuid,club_id uuid,club_name text,team_id uuid,team_name text,role_package text,capabilities text[])
language sql stable as $f$
 select a.id,a.club_id,'Klubben',a.team_id,null::text,a.role_package,coalesce(array(select g.capability from core.capability_grants g where g.assignment_id=a.id order by 1),'{}')
 from core.assignments a join core.person_account_links l on l.club_person_id=a.club_person_id where l.profile_id=auth.uid()
$f$;
create function api.get_my_contexts() returns table(context_id uuid,club_id uuid,club_name text,team_id uuid,team_name text,role_package text,capabilities text[])
language sql stable as $f$select * from internal.get_my_contexts_for_actor()$f$;
`);
// Many functions to rename, as in the real database (the loop wants >= 50).
for (let n = 0; n < 50; n++) {
  await db.exec(`create function internal.uses_admin_${n}(c uuid) returns boolean language sql stable as $f$select internal.actor_has_capability(c,null,'club.memberships.manage')$f$;`);
}

const person = async (pid, name, profile, caps) => {
  await db.query('insert into core.club_people(id,club_id,display_name) values($1,$2,$3)', [pid, club, name]);
  await db.query('insert into core.person_account_links(club_id,club_person_id,profile_id) values($1,$2,$3)', [club, pid, profile]);
  const a = (await db.query(`insert into core.assignments(club_id,club_person_id,role_package) values($1,$2,'club_functionary') returning id`, [club, pid])).rows[0].id;
  for (const cap of caps) await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id) values($1,$2,$3,'club',$1)`, [club, a, cap]);
  return a;
};
await person(pA, 'Admin', A, [OLD, 'publication.manage']);
await person(pK, 'Kansli', K, []);
const tAssignment = await person(pT, 'Kassör', T, []);
await db.query(`insert into core.board_mandates values($1,$2,'treasurer','active',now()-interval '1 day',now()+interval '1 year')`, [club, tAssignment]);
await db.query(`insert into internal.assistant_specialist_area_registry values('club',array['${OLD}','publication.manage'])`);

const m = read('supabase/migrations/20270518090000_club_admin_and_club_roles.sql');
await db.exec(m.replace("notify pgrst, 'reload schema';", ''));

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const v = async (who, sql, params = []) => { await as(who); return (await db.query(sql, params)).rows[0]?.v; };

// Renamed everywhere: no grant, function or area names the old right.
assert.equal((await db.query(`select count(*)::int n from core.capability_grants where capability='${OLD}'`)).rows[0].n, 0);
assert.equal((await db.query(`select count(*)::int n from pg_proc where prosrc like '%${OLD}%' and proname<>'get_my_contexts'`)).rows[0].n, 0);
assert.deepEqual((await db.query('select capabilities from internal.assistant_specialist_area_registry')).rows[0].capabilities, ['club.admin', 'publication.manage']);
assert.equal(await v(A, "select internal.uses_admin_7($1) v", [club]), true);

// The admin has the register through club.admin; the kansli only with its own right.
assert.equal(await v(A, "select internal.actor_has_capability($1,null,'club.register.manage') v", [club]), true);
await assert.rejects(v(K, 'select internal.get_club_member_register_for_actor($1) v', [club]), /not_found/);
await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id)
 select $1,a.id,'club.register.manage','club',$1 from core.assignments a where a.club_person_id=$2`, [club, pK]);
assert.deepEqual(await v(K, 'select internal.get_club_member_register_for_actor($1) v', [club]), {});
assert.equal(await v(K, 'select internal.actor_can_manage_club_fees($1) v', [club]), true);
// ...but not the club admin's work.
assert.equal(await v(K, "select internal.uses_admin_1($1) v", [club]), false);

// Giving rights: the admin gives club rights it does not hold, not the economy ones.
assert.equal(await v(A, "select internal.actor_can_grant_club($1,'club.billing.manage') v", [club]), true);
assert.equal(await v(A, "select internal.actor_can_grant_club($1,'economy.post') v", [club]), false);
assert.equal(await v(T, "select internal.actor_can_grant_club($1,'economy.post') v", [club]), true);
assert.equal(await v(K, "select internal.actor_can_grant_club($1,'club.billing.manage') v", [club]), false);
await v(A, "select internal.set_club_permissions_for_actor($1,$2,array['club.safeguarding.manage'],'{}',gen_random_uuid()) v", [club, pK]);
await assert.rejects(v(A, "select internal.set_club_permissions_for_actor($1,$2,array['economy.approve'],'{}',gen_random_uuid()) v", [club, pK]), /not_grantable/);

// Klubbens roller: every club right, and the treasurer's post, locked.
const page = await v(A, 'select internal.get_club_permissions_for_actor($1) v', [club]);
assert.ok(page.grantable.includes('club.billing.manage') && !page.grantable.includes('economy.read'));
const treasurer = page.people.find(p => p.person_id === pT);
assert.deepEqual(treasurer.board.map(b => b.office), ['treasurer']);
assert.ok(treasurer.board[0].capabilities.includes('economy.post'));
assert.deepEqual(page.people.find(p => p.person_id === pA).capabilities, ['club.admin', 'publication.manage']);
await assert.rejects(v(K, 'select internal.get_club_permissions_for_actor($1) v', [club]), /not_found/);

// Older apps still see the old name next to the new one.
await as(A);
const caps = (await db.query('select capabilities from api.get_my_contexts()')).rows[0].capabilities;
assert.ok(caps.includes('club.admin') && caps.includes(OLD));
await as(K);
assert.ok(!(await db.query('select capabilities from api.get_my_contexts()')).rows[0].capabilities.includes(OLD));
console.log('club admin roles: ok');
