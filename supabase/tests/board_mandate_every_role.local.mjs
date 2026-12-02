// A board mandate belongs to the person, not to a team (2026-12-02): its
// rights hold in every role the person has in the club.
// node supabase/tests/board_mandate_every_role.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const club = id(10), other = id(11), me = id(50), someone = id(51), myLogin = id(1), theirLogin = id(2);
const [herrA, herrJ, leaderA, elsewhere, theirs] = [id(60), id(61), id(62), id(64), id(65)];
await db.exec(`create role anon; create role authenticated;
create schema internal; create schema core; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.person_account_links(club_id uuid, club_person_id uuid, profile_id uuid, state text);
insert into core.person_account_links values ('${club}','${me}','${myLogin}','active'),('${other}','${me}','${myLogin}','active'),
 ('${club}','${someone}','${theirLogin}','active');
create table core.assignments(id uuid primary key, club_id uuid, club_person_id uuid, state text,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
create table core.capability_grants(assignment_id uuid, club_id uuid, capability text, scope_type text, scope_id uuid,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
create table core.board_mandates(id uuid primary key default gen_random_uuid(), club_id uuid, assignment_id uuid,
 office text, state text, starts_at timestamptz, ends_at timestamptz);
create function internal.board_office_capabilities(office text) returns text[] language sql immutable as $$
 select case office when 'member' then array['board.read','board.approve','economy.read']
  when 'treasurer' then array['economy.manage','economy.read'] else array[]::text[] end $$;
insert into core.assignments(id,club_id,club_person_id,state) values
 ('${herrA}','${club}','${me}','active'),('${herrJ}','${club}','${me}','active'),('${leaderA}','${club}','${me}','active'),
 ('${elsewhere}','${other}','${me}','active'),('${theirs}','${club}','${someone}','active');
insert into core.board_mandates(club_id,assignment_id,office,state,starts_at,ends_at) values
 ('${club}','${herrJ}','member','active',now() - interval '1 day',now() + interval '1 year'),
 ('${club}','${theirs}','treasurer','active',now() - interval '1 day',now() + interval '1 year');
grant usage on schema internal, core, auth to authenticated;`);
await db.exec(read('supabase/migrations/20270512090000_board_mandate_rights_every_role.sql'));
const rights = async a => (await db.query('select internal.assignment_mandate_capabilities($1) v', [a])).rows[0].v;
const can = async (who, cap, at = club) => {
  await db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
  return (await db.query('select internal.actor_has_capability($1,null,$2) v', [at, cap])).rows[0].v;
};
const member = ['board.approve', 'board.read', 'economy.read'];

// The mandate on Herr J: its rights in every one of the person's roles.
for (const role of [herrA, herrJ, leaderA]) assert.deepEqual(await rights(role), member, role);
assert.equal(await can(myLogin, 'economy.read'), true);
assert.equal(await can(myLogin, 'economy.manage'), false, 'a member, not the treasurer');
// Not in another club, and not someone else's mandate.
assert.deepEqual(await rights(elsewhere), []);
assert.equal(await can(myLogin, 'economy.read', other), false);
assert.equal(await can(theirLogin, 'board.read'), false);

// The role it was registered on ends: the mandate still holds in the others.
await db.exec(`update core.assignments set ends_at=now() - interval '1 hour' where id='${herrJ}'`);
assert.deepEqual(await rights(herrA), member);
assert.deepEqual(await rights(herrJ), [], 'an ended role lists nothing');
assert.equal(await can(myLogin, 'economy.read'), true);
// With no role left in the club, nothing.
await db.exec(`update core.assignments set state='ended' where club_person_id='${me}' and club_id='${club}'`);
assert.equal(await can(myLogin, 'economy.read'), false);
await db.exec(`update core.assignments set state='active' where club_person_id='${me}' and club_id='${club}'`);

// A mandate not begun, ended or revoked gives nothing.
for (const change of [`starts_at=now() + interval '1 day'`, `starts_at=now() - interval '2 days', ends_at=now() - interval '1 day'`,
  `starts_at=now() - interval '1 day', ends_at=now() + interval '1 year', state='revoked'`]) {
  await db.exec(`update core.board_mandates set ${change} where assignment_id='${herrJ}'`);
  assert.deepEqual(await rights(herrA), [], change);
  assert.equal(await can(myLogin, 'economy.read'), false, change);
}
// Grants still count as before.
await db.exec(`insert into core.capability_grants(assignment_id,club_id,capability,scope_type,scope_id)
 values ('${herrA}','${club}','economy.read','club','${club}')`);
assert.equal(await can(myLogin, 'economy.read'), true);

await db.exec('set role authenticated');
await assert.rejects(() => db.query('select internal.assignment_mandate_capabilities($1)', [herrA]), /permission denied/);
console.log('board mandate every role: ok');
