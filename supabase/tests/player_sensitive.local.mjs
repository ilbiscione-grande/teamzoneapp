// Decision package 14, step 4 (2026-12-04): player.sensitive guards talks,
// a player's survey answers and attributes under Spelarutveckling; a
// guardian never sees their own child's; a club admin may give the right
// without holding it; club-scoped event.manage does not bring it.
// node supabase/tests/player_sensitive.local.mjs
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
const club = id(1, 1), team = id(2, 1);
const H = id('a', 1), A = id('a', 2), G = id('a', 3), C = id('a', 4);          // head coach, assistant, guardian-leader, club admin
const pH = id(4, 1), pA = id(4, 2), pG = id(4, 3), pC = id(4, 4), kid = id(4, 5), other = id(4, 6);

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.teams(id uuid primary key,club_id uuid);
create table core.club_people(id uuid primary key,club_id uuid,display_name text);
create table core.person_account_links(club_id uuid,club_person_id uuid,profile_id uuid,state text default 'active');
create table core.assignments(id uuid primary key default gen_random_uuid(),club_id uuid,team_id uuid,club_person_id uuid,role_package text,state text default 'active');
create table core.capability_grants(id uuid primary key default gen_random_uuid(),club_id uuid,assignment_id uuid,capability text,
 scope_type text,scope_id uuid,starts_at timestamptz default now(),ends_at timestamptz,created_by uuid,revision bigint default 1,
 unique(assignment_id,capability,scope_type,scope_id));
create table core.guardian_relations(club_id uuid,guardian_person_id uuid,child_person_id uuid,state text,starts_at timestamptz,ends_at timestamptz);
create table core.player_talks(id uuid primary key default gen_random_uuid(),team_id uuid,club_person_id uuid,talked_on date);
create table core.player_attributes(team_id uuid,club_person_id uuid,attribute_key text,assessment text);
create table core.module_access(key text,access text);
create function internal.club_module_access(c uuid,k text) returns text language sql stable as $$select coalesce((select access from core.module_access where key=k),'none')$$;
create function internal.module_allows_read(c uuid,k text) returns boolean language sql stable as $$select internal.club_module_access(c,k) in ('write','read_only')$$;
create function internal.module_allows_write(c uuid,k text) returns boolean language sql stable as $$select internal.club_module_access(c,k)='write'$$;
create function internal.actor_owns_club_person(c uuid,p uuid) returns boolean language sql stable as
 $$select exists(select 1 from core.person_account_links l where l.profile_id=auth.uid() and l.club_person_id=p)$$;
create function internal.actor_has_capability(c uuid,t uuid,cap text) returns boolean language sql stable as
 $$select exists(select 1 from core.person_account_links l join core.assignments a on a.club_person_id=l.club_person_id and a.state='active'
  join core.capability_grants g on g.assignment_id=a.id and g.capability=cap and (g.ends_at is null or g.ends_at>now())
  where l.profile_id=auth.uid() and ((g.scope_type='team' and g.scope_id=t) or (g.scope_type='club' and g.scope_id=c)))$$;
create function internal.team_survey_players(t uuid) returns table(person_id uuid,name text,has_account boolean) language sql stable as
 $$select a.club_person_id,p.display_name,false from core.assignments a join core.club_people p on p.id=a.club_person_id
  where a.team_id=t and a.role_package='player' and a.state='active'$$;
`);
const m = read('supabase/migrations/20270517090000_player_development_sensitive.sql');
await db.exec(segment(m, 'create or replace function internal.leader_permission_catalog()', 'do $$ declare definition text;'));
await db.exec(`create trigger expand after insert on core.capability_grants for each row execute function internal.expand_club_scope_event_manage();`);
await db.exec(segment(m, 'create or replace function internal.actor_is_guardian_of(', '-- Talks: Spelarutveckling'));
await db.exec(segment(m, 'create or replace function internal.player_talk_club(', 'do $$ declare definition text;'));
await db.exec(segment(m, 'create or replace function internal.require_player_attributes_access(', '-- Formations stay'));
await db.exec(segment(m, 'create or replace function internal.get_player_development_overview_for_actor(', 'create or replace function api.'));

// People: leaders H (sensitive), A (no sensitive), G (sensitive, guardian of
// kid), club admin C; players kid and other.
const person = async (pid, name) => db.query('insert into core.club_people values($1,$2,$3)', [pid, club, name]);
const roleWith = async (pid, profile, pkg, caps, scope = 'team') => {
  await person(pid, 'P');
  if (profile) await db.query('insert into core.person_account_links(club_id,club_person_id,profile_id) values($1,$2,$3)', [club, pid, profile]);
  const a = (await db.query('insert into core.assignments(club_id,team_id,club_person_id,role_package) values($1,$2,$3,$4) returning id',
    [club, scope === 'team' ? team : null, pid, pkg])).rows[0].id;
  for (const cap of caps) await db.query('insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id) values($1,$2,$3,$4,$5)',
    [club, a, cap, scope, scope === 'team' ? team : club]);
  return a;
};
await db.query('insert into core.teams values($1,$2)', [team, club]);
await roleWith(pH, H, 'leader', ['player.sensitive', 'team.roster.manage']);
await roleWith(pA, A, 'leader', ['team.roster.manage', 'development.manage']);
await roleWith(pG, G, 'leader', ['player.sensitive']);
await roleWith(pC, C, 'club_functionary', ['club.memberships.manage', 'event.manage'], 'club');
await roleWith(kid, null, 'player', []);
await roleWith(other, null, 'player', []);
await db.query(`insert into core.guardian_relations values($1,$2,$3,'active',now()-interval '1 day',null)`, [club, pG, kid]);
await db.query(`insert into core.module_access values('module.player_development','write')`);

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const call = async (who, sql, params) => { await as(who); return (await db.query(sql, params)).rows[0]?.v; };
const talks = (who, p, edit = false) => call(who, 'select internal.player_talk_club($1,$2,$3) v', [team, p, edit]);

// Talks: the right holder reads them; without player.sensitive, not found,
// even with development.manage and the squad right.
assert.equal(await talks(H, kid), club);
await assert.rejects(talks(A, kid), /not_found/);
// A guardian never sees their own child, but does see the others.
await assert.rejects(talks(G, kid), /not_found/);
assert.equal(await talks(G, other), club);
// Attributes follow the same right.
await call(H, 'select internal.require_player_attributes_access($1,$2) v', [club, team]);
await assert.rejects(call(A, 'select internal.require_player_attributes_access($1,$2) v', [club, team]), /not_found/);
// The overview leaves out the guardian's own child.
const overview = await call(G, 'select internal.get_player_development_overview_for_actor($1) v', [team]);
assert.deepEqual(overview.players.map(p => p.person_id), [other]);
assert.equal((await call(H, 'select internal.get_player_development_overview_for_actor($1) v', [team])).players.length, 2);

// Ended package: read, not change.
await db.exec(`update core.module_access set access='read_only'`);
assert.equal(await talks(H, kid), club);
await assert.rejects(talks(H, kid, true), /read_only/);
await db.exec(`update core.module_access set access='none'`);
await assert.rejects(talks(H, kid), /not_found/);

// Granting: the holder, and a club admin without holding it; not others.
assert.equal(await call(H, 'select internal.actor_can_grant($1,$2,$3) v', [club, team, 'player.sensitive']), true);
assert.equal(await call(C, 'select internal.actor_can_grant($1,$2,$3) v', [club, team, 'player.sensitive']), true);
assert.equal(await call(A, 'select internal.actor_can_grant($1,$2,$3) v', [club, team, 'player.sensitive']), false);
// Club-scoped event.manage brought the panel set, without player.sensitive.
await as(C);
assert.equal(await call(C, "select internal.actor_has_capability($1,null,'match.live') v", [club]), true);
assert.equal(await call(C, "select internal.actor_has_capability($1,$2,'player.sensitive') v", [club, team]), false);
console.log('player sensitive: ok');
