// Decision package 14, step 3 (2026-12-04): Klubb only at club level. Team-
// bound functionary roles move to the club, the creator of a club or team
// chooses their role in the team, and every context carries the rights the
// server counts across all the person's roles in the club.
// node supabase/tests/club_role_club_level.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const segment = (text, from, to) => {
  const a = text.indexOf(from), b = text.indexOf(to, a);
  if (a < 0 || b < 0) throw new Error('segment ' + from);
  return text.slice(a, b);
};
const db = new PGlite();
const id = (k, n) => `${k}0000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const club = id(1, 1), teamA = id(2, 1), teamB = id(2, 2);
const X = id('a', 1), Y = id('a', 2), Z = id('a', 3), W = id('a', 4);
const pX = id(4, 1), pY = id(4, 2), pW = id(4, 4);

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema audit; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
create table internal.command_deduplication(actor_profile_id uuid,idempotency_key uuid,command_type text,result jsonb,unique(actor_profile_id,idempotency_key,command_type));
create table audit.command_events(club_id uuid,actor_profile_id uuid,command_type text,aggregate_type text,aggregate_id uuid,aggregate_revision bigint,metadata jsonb);
create table core.profiles(id uuid primary key,display_name text);
create table core.clubs(id uuid primary key,name text,slug text,verification_status text,created_by uuid,status text default 'active');
create table core.teams(id uuid primary key default gen_random_uuid(),club_id uuid,name text,created_by uuid,status text default 'active');
create table core.persons(id uuid primary key default gen_random_uuid(),created_by uuid);
create table core.club_people(id uuid primary key default gen_random_uuid(),club_id uuid,person_id uuid,display_name text,created_by uuid,status text default 'active');
create table core.person_account_links(club_id uuid,club_person_id uuid,profile_id uuid,state text default 'active',verified_at timestamptz,created_by uuid,created_at timestamptz default now());
create table core.assignments(id uuid primary key default gen_random_uuid(),club_id uuid,team_id uuid,club_person_id uuid,
 role_package text,state text default 'active',starts_at timestamptz default now()-interval '1 day',ends_at timestamptz,created_by uuid,
 revision bigint not null default 1,check(ends_at is null or ends_at>starts_at));
create table core.capability_grants(id uuid primary key default gen_random_uuid(),club_id uuid,assignment_id uuid references core.assignments(id),
 capability text,scope_type text,scope_id uuid,starts_at timestamptz,ends_at timestamptz,created_by uuid,revision bigint not null default 1,
 unique(assignment_id,capability,scope_type,scope_id),check(ends_at is null or ends_at>starts_at));
create table core.team_person_details(club_id uuid,team_id uuid,club_person_id uuid,functions text[] not null default '{}',
 main_title text,permission_template text,updated_by uuid not null,revision bigint not null default 1,updated_at timestamptz default now(),
 unique(team_id,club_person_id));
create table core.board_mandates(id uuid primary key default gen_random_uuid(),club_id uuid,assignment_id uuid references core.assignments(id),office text);
create function internal.club_creation_allowed() returns boolean language sql stable as $$select true$$;
create function internal.actor_owns_club_person(target_club_id uuid,target_person uuid) returns boolean language sql stable as
 $$select exists(select 1 from core.person_account_links l where l.profile_id=auth.uid() and l.club_person_id=target_person)$$;
create function internal.actor_has_capability(target_club_id uuid,target_team_id uuid,cap text) returns boolean language sql stable security definer set search_path='' as
 $$select exists(select 1 from core.person_account_links l join core.assignments a on a.club_person_id=l.club_person_id and a.state='active'
  join core.capability_grants g on g.assignment_id=a.id and g.capability=cap and g.starts_at<=now() and (g.ends_at is null or g.ends_at>now())
  where l.profile_id=auth.uid() and a.club_id=target_club_id
   and ((g.scope_type='team' and g.scope_id=target_team_id) or (g.scope_type='club' and g.scope_id=target_club_id)))$$;
create function internal.merge_capabilities(a text[],b text[]) returns text[] language sql immutable as
 $$select coalesce(array(select distinct v from unnest(coalesce(a,'{}')||coalesce(b,'{}')) v order by 1),'{}')$$;
create function internal.assignment_mandate_capabilities(uuid) returns text[] language sql stable as $$select '{}'::text[]$$;
-- Stand-ins carrying the fragments the migrations patch.
create function internal.get_match_report_for_actor(p_event_id uuid) returns jsonb language plpgsql as $$
declare can_publish boolean; e record;
begin can_publish:=coalesce(internal.actor_has_capability(e.club_id,e.owning_team_id,'publication.manage'),false); return null; end$$;
create function internal.approve_protected_name_support_case_for_admin(case_id uuid,note text,expected bigint,key uuid)
returns void language plpgsql as $$
declare target_club_id uuid; target_team_id uuid; target_club_person_id uuid; actor_id uuid;
begin
 insert into core.assignments(club_id,team_id,club_person_id,role_package,state,starts_at,created_by) values(
  target_club_id,target_team_id,target_club_person_id,'club_functionary',
  'active',now(),actor_id);
end$$;
`);
// A team right sits on a role in that team (as live).
await db.exec(`create function internal.enforce_capability_scope() returns trigger language plpgsql as $$
declare t uuid; begin select a.team_id into t from core.assignments a where a.id=new.assignment_id;
 if new.scope_type='team' and (t is null or new.scope_id<>t) then raise check_violation using message='capability_team_scope_mismatch'; end if;
 return new; end$$;
create trigger capability_grants_scope before insert or update on core.capability_grants for each row execute function internal.enforce_capability_scope();`);
const permissions = read('supabase/migrations/20260929160000_team_leader_permissions.sql');
await db.exec(segment(permissions, 'create function internal.leader_permission_catalog()', 'create function internal.actor_has_event_capability('));
await db.exec(segment(permissions, 'create or replace function internal.materialize_leader_capabilities_from_assignment()', '-- Backfill'));
await db.exec(`create trigger assignments_materialize_leader_capabilities after insert or update of role_package,state,team_id
 on core.assignments for each row execute function internal.materialize_leader_capabilities_from_assignment();`);
await db.exec(segment(permissions, 'create function internal.enforce_leader_creation()', '-- Role commands'));
await db.exec(segment(permissions, 'create function internal.leader_panel_capabilities(', 'create function internal.set_leader_permissions_for_actor('));
await db.exec(`create function internal.actor_has_event_capability(uuid,text) returns boolean language sql as $$select false$$;`);
await db.exec(read('supabase/migrations/20270326090000_club_creation_unchecked_name.sql'));
await db.exec(read('supabase/migrations/20270515090000_title_template_and_match_report.sql'));

// Before: X is club admin through two team-bound functionary roles (leader in
// team A, with an extra team right on the functionary role and a board post
// on it); Y through one, without a team role.
const grant = (a, cap, scope, scopeId) => db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at)
 values($1,$2,$3,$4,$5,now()-interval '1 day') on conflict do nothing`, [club, a, cap, scope, scopeId]);
const role = async (person, team, pkg) => (await db.query(`insert into core.assignments(club_id,team_id,club_person_id,role_package)
 values($1,$2,$3,$4) returning id`, [club, team, person, pkg])).rows[0].id;
await db.query(`insert into core.clubs(id,name,slug) values($1,'IF Test','if-test')`, [club]);
await db.query(`insert into core.teams(id,club_id,name) values($1,$3,'A'),($2,$3,'B')`, [teamA, teamB, club]);
for (const [p, pp] of [[X, pX], [Y, pY], [W, pW]]) {
  await db.query('insert into core.profiles(id,display_name) values($1,$2)', [p, 'P']);
  await db.query('insert into core.club_people(id,club_id,display_name) values($1,$2,$3)', [pp, club, 'P']);
  await db.query('insert into core.person_account_links(club_id,club_person_id,profile_id) values($1,$2,$3)', [club, pp, p]);
}
const xLeader = await role(pX, teamA, 'leader');
const xA = await role(pX, teamA, 'club_functionary'), xB = await role(pX, teamB, 'club_functionary');
await grant(xA, 'club.memberships.manage', 'club', club);
await grant(xA, 'event.attendance.correct_late', 'team', teamA);
await grant(xB, 'economy.read', 'club', club);
await db.query(`insert into core.board_mandates(club_id,assignment_id,office) values($1,$2,'chair')`, [club, xB]);
const yA = await role(pY, teamA, 'club_functionary');
await grant(yA, 'club.memberships.manage', 'club', club);
await grant(yA, 'event.manage', 'team', teamA); // Y is no leader in A: this right ends

await db.exec(read('supabase/migrations/20270516090000_club_role_club_level.sql'));

const rows = async (sql, params = []) => (await db.query(sql, params)).rows;
const active = person => rows(`select id,team_id,role_package from core.assignments where club_person_id=$1 and state='active' order by role_package,team_id nulls first`, [person]);
const grants = a => rows(`select capability,scope_type from core.capability_grants where assignment_id=$1 order by 1,2`, [a]).then(r => r.map(g => `${g.capability}@${g.scope_type}`));

// 1. Moved: one club-level role each, same club rights, board post with it,
// the team right on the leader role in that team; the old roles ended.
const xRoles = await active(pX);
assert.deepEqual(xRoles.map(r => [r.role_package, r.team_id]), [['club_functionary', null], ['leader', teamA]]);
const xClub = xRoles[0].id;
assert.deepEqual(await grants(xClub), ['club.memberships.manage@club', 'economy.read@club']);
assert.ok((await grants(xLeader)).includes('event.attendance.correct_late@team'));
assert.equal((await rows('select assignment_id from core.board_mandates'))[0].assignment_id, xClub);
assert.deepEqual((await active(pY)).map(r => [r.role_package, r.team_id]), [['club_functionary', null]]);
const moved = await rows(`select metadata from audit.command_events where command_type='club.functionary.moved_to_club.v1' and aggregate_id=$1`, [yA]);
assert.deepEqual(moved[0].metadata.team_rights_ended, ['event.manage']);
assert.equal((await rows(`select count(*)::int n from core.assignments where role_package='club_functionary' and team_id is not null and state='active'`))[0].n, 0);

// 2. No new team-bound functionary roles, whichever flow tries.
await db.exec('begin');
await assert.rejects(role(pY, teamB, 'club_functionary'), /functionary_club_level/);
await db.exec('rollback');

// 3. The context carries rights from all your roles in the club: X's leader
// context has the club admin right from the club role.
const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
await as(X);
const contexts = await rows('select context_id,team_id,role_package,capabilities from internal.get_my_contexts_for_actor()');
const leaderContext = contexts.find(c => c.role_package === 'leader');
assert.ok(leaderContext.capabilities.includes('club.memberships.manage'));
assert.ok(leaderContext.capabilities.includes('event.manage'), 'own team rights still there');
assert.ok(!contexts.find(c => c.role_package === 'club_functionary').capabilities.includes('event.attendance.correct_late'),
  'team rights stay in their team');

// 4. Creating a club: club admin at club level, plus the chosen team role
// with its template; the context to open is the team when there is a role.
await db.query('insert into core.profiles(id,display_name) values($1,$2)', [Z, 'Zelda']);
await db.query('insert into auth.users values($1,now())', [Z]);
await as(Z);
const created = (await rows(`select internal.create_club_with_first_team_v2_for_actor('Nya IF','P2015','assistant_coach',$1) v`, [id(9, 1)]))[0].v;
const zPerson = (await rows('select club_person_id from core.person_account_links where profile_id=$1', [Z]))[0].club_person_id;
const zRoles = await active(zPerson);
assert.deepEqual(zRoles.map(r => [r.role_package, r.team_id]), [['club_functionary', null], ['leader', created.team_id]]);
assert.equal(created.context_id, zRoles[1].id);
assert.equal((await rows('select permission_template t from core.team_person_details where club_person_id=$1', [zPerson]))[0].t, 'assistant_coach');
assert.deepEqual(await rows(`select internal.leader_panel_capabilities($1,$2,$3) v`, [created.club_id, created.team_id, zPerson]).then(r => r[0].v),
  ['development.manage', 'event.attendance.manage', 'event.logistics', 'match.live', 'match.plan', 'training.plan']);
// A retry gives the same result and no second role.
const again = (await rows(`select internal.create_club_with_first_team_v2_for_actor('Nya IF','P2015','assistant_coach',$1) v`, [id(9, 1)]))[0].v;
assert.equal(again.context_id, created.context_id);
assert.equal((await active(zPerson)).length, 2);

// No role in the team: only the club role, and the club is opened.
const clubOnly = (await rows(`select internal.create_club_with_first_team_v2_for_actor('Tredje IF','F2016',null,$1) v`, [id(9, 2)]))[0].v;
const clubOnlyRoles = await rows('select role_package,team_id from core.assignments where club_id=$1', [clubOnly.club_id]);
assert.deepEqual(clubOnlyRoles, [{ role_package: 'club_functionary', team_id: null }]);
// Old clients: head coach.
const old = (await rows(`select internal.create_club_with_first_team_for_actor('Fjärde IF','P2014',$1) v`, [id(9, 3)]))[0].v;
assert.equal((await rows('select permission_template t from core.team_person_details where team_id=$1', [old.team_id]))[0].t, 'head_coach');

// 5. Creating a team: no role in it unless chosen.
const plain = (await rows(`select internal.create_team_in_club_v2_for_actor($1,'F2017',null,$2) v`, [created.club_id, id(9, 4)]))[0].v;
assert.equal((await rows('select count(*)::int n from core.assignments where team_id=$1', [plain]))[0].n, 0);
const managed = (await rows(`select internal.create_team_in_club_v2_for_actor($1,'F2018','team_manager',$2) v`, [created.club_id, id(9, 5)]))[0].v;
assert.deepEqual((await rows('select role_package from core.assignments where team_id=$1', [managed]))[0], { role_package: 'leader' });
assert.equal((await rows('select permission_template t from core.team_person_details where team_id=$1', [managed]))[0].t, 'team_manager');

// An admin without the right to make leaders gets the team, not the role.
const wClub = await role(pW, null, 'club_functionary');
await grant(wClub, 'club.memberships.manage', 'club', club);
await as(W);
await db.exec('begin');
await assert.rejects(db.query(`select internal.create_team_in_club_v2_for_actor($1,'F2019','head_coach',$2)`, [club, id(9, 6)]),
  /leaders_manage_required/);
await db.exec('rollback');
console.log('club role at club level: ok');
