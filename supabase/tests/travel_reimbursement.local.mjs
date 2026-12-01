// Reseersättning (2026-11-30): each user keeps their own trip journal and
// sends it to the club, which approves and pays.
// node supabase/tests/travel_reimbursement.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const coach = id(1), treasurer = id(2), stranger = id(3), parent = id(4);
const club = id(10), otherClub = id(11), team = id(20), otherTeam = id(21);
const [coachPerson, treasurerPerson, kid, otherPerson] = [id(50), id(51), id(52), id(53)];
const [training, match, hidden, oldEvent, foreign] = [id(60), id(61), id(62), id(63), id(64)];
await db.exec(`create role anon; create role authenticated; create role service_role;
create schema internal; create schema api; create schema core; create schema auth; create schema audit;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.clubs(id uuid primary key);
insert into core.clubs values ('${club}'),('${otherClub}');
create table core.teams(id uuid primary key, club_id uuid, name text);
insert into core.teams values ('${team}','${club}','Herr A'),('${otherTeam}','${otherClub}','Annat');
create table core.club_people(id uuid primary key, club_id uuid, display_name text, provenance text default 'manual');
insert into core.club_people(id,club_id,display_name) values ('${coachPerson}','${club}','Coach'),
 ('${treasurerPerson}','${club}','Kassör'),('${kid}','${club}','Kid'),('${otherPerson}','${otherClub}','Annan');
create table core.person_account_links(club_id uuid, club_person_id uuid, profile_id uuid, state text, created_at timestamptz default now());
insert into core.person_account_links values ('${club}','${coachPerson}','${coach}','active'),
 ('${club}','${treasurerPerson}','${treasurer}','active'),('${otherClub}','${otherPerson}','${stranger}','active');
create table core.assignments(club_id uuid, team_id uuid, club_person_id uuid, state text,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.assignments(club_id,team_id,club_person_id,state) values ('${club}','${team}','${coachPerson}','active'),
 ('${club}','${team}','${kid}','active');
create table core.events(id uuid primary key, club_id uuid, owning_team_id uuid, event_type text, title text,
 state text, starts_at timestamptz);
insert into core.events values
 ('${training}','${club}','${team}','training','Träning','scheduled',now() - interval '2 days'),
 ('${match}','${club}','${team}','match','Match mot IFK','completed',now() - interval '5 days'),
 ('${hidden}','${club}','${team}','meeting','Ledarmöte','scheduled',now() - interval '1 day'),
 ('${oldEvent}','${club}','${team}','training','Gammal','scheduled',now() - interval '90 days'),
 ('${foreign}','${otherClub}','${otherTeam}','training','Annan klubb','scheduled',now() - interval '1 day');
create table core.event_teams(event_id uuid, team_id uuid);
create table audit.command_events(club_id uuid, actor_profile_id uuid, command_type text, aggregate_type text,
  aggregate_id uuid, aggregate_revision bigint, metadata jsonb);
create function internal.actor_owns_club_person(c uuid, p uuid) returns boolean language sql stable security definer as $$
  select exists(select 1 from core.person_account_links l where l.club_id = c and l.club_person_id = p
   and l.profile_id = auth.uid() and l.state = 'active') $$;
create function internal.actor_can_read_event(e uuid) returns boolean language sql stable as $$ select e <> '${hidden}'::uuid $$;
create function internal.actor_has_capability(c uuid, t uuid, cap text) returns boolean language sql stable as $$
  select auth.uid() = '${treasurer}'::uuid and c = '${club}'::uuid and cap in ('economy.approve','economy.manage') $$;
create function internal.actor_manages_club(c uuid) returns boolean language sql stable as $$ select false $$;
create function internal.actor_has_club_access(c uuid) returns boolean language sql stable as $$ select auth.uid() is not null $$;
-- The package Styrelse & ekonomi, set per club by the test.
create table internal.test_packages(club_id uuid primary key, access text);
insert into internal.test_packages values ('${club}','write');
create function internal.club_module_access(c uuid, k text) returns text language sql stable security definer as $$
  select coalesce((select access from internal.test_packages where club_id = c and k = 'module.economy'), 'none') $$;
grant usage on schema api, internal, core, auth, audit to authenticated, service_role;`);
await db.exec(read('supabase/migrations/20270501090000_travel_reimbursement.sql'));
await db.exec('begin');

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const asOwner = async sql => { await db.exec('reset role'); try { return (await db.query(sql)).rows; } finally { await db.exec('set role authenticated'); } };
const rejects = async (fn, message, code) => {
  await db.exec('savepoint r');
  try { await assert.rejects(fn, e => e.message === message && (!code || e.code === code), message); } finally { await db.exec('rollback to r'); }
};
const today = new Date().toISOString().slice(0, 10);
const mine = (c = club) => one('select api.get_my_travel($1) v', [c]);
const save = (over = {}) => {
  const v = { club, trip: id(100), revision: null, event: null, on: today, purpose: 'Träning', minutes: 30, km: null, round: true, note: '', ...over };
  return one('select api.save_my_trip($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) v',
    [v.club, v.trip, v.revision, v.event, v.on, v.purpose, v.minutes, v.km, v.round, v.note]);
};
const submit = (trips, claim = id(300), note = '') =>
  one('select api.submit_my_travel_claim($1,$2,$3::uuid[],$4) v', [club, claim, trips, note]);

await db.exec('set role authenticated');
await as(coach);
let data = await mine();
assert.equal(data.person_id, coachPerson);
assert.equal(data.name, 'Coach');
assert.equal(data.settings.enabled, false);
assert.equal(data.can_decide, false);
assert.equal(data.defaults, null);
assert.deepEqual(data.trips, []);
assert.deepEqual(data.suggestions.map(s => s.title), ['Träning', 'Match mot IFK'],
  'own teams, last 60 days, only what the person can see');

// Standard trip.
await one('select api.save_my_travel_defaults($1,30,12.34,true) v', [club]);
assert.deepEqual((await mine()).defaults, { minutes: 30, km: 12.3, round_trip: true });
await rejects(() => one('select api.save_my_travel_defaults($1,0,null,true) v', [club]), 'invalid_distance');

// Trips: from an activity and by hand; a save sent again updates.
let saved = await save({ event: training, purpose: 'Träning', km: 12.3 });
assert.equal(saved.revision, 1);
saved = await save({ event: training, purpose: 'Träning', km: 12.3 });
assert.equal(saved.revision, 2, 'a create sent again updates its own trip');
await rejects(() => save({ note: 'igen' }), 'stale_revision', 'PT409');
await save({ trip: id(101), event: match, purpose: 'Match mot IFK', minutes: 45, km: 30, round: false });
await save({ trip: id(102), purpose: 'Styrelsemöte', minutes: null, km: 8 });
data = await mine();
assert.equal(data.trips.length, 3);
assert.deepEqual(data.suggestions, [], 'logged activities are no longer suggested');
assert.equal(data.trips.find(t => t.id === id(101)).event_type, 'match');

// What is refused.
await rejects(() => save({ trip: id(103), event: training }), 'event_already_logged');
await rejects(() => save({ trip: id(103), event: hidden }), 'invalid_event');
await rejects(() => save({ trip: id(103), event: foreign }), 'invalid_event');
await rejects(() => save({ trip: id(103), minutes: null, km: null }), 'invalid_distance');
await rejects(() => save({ trip: id(103), minutes: 0 }), 'invalid_distance');
await rejects(() => save({ trip: id(103), purpose: '  ' }), 'invalid_text');
await rejects(() => save({ trip: id(103), on: '2020-01-01' }), 'invalid_date');
await rejects(() => mine(otherClub), 'package_missing', '42501');

// Only one's own: nobody else reads, writes or deletes the journal.
await as(treasurer);
assert.deepEqual((await mine()).trips, []);
await rejects(() => save({ revision: 2 }), 'not_found');
await rejects(() => one('select api.delete_my_trip($1,2) v', [id(100)]), 'not_found');
await as(parent);
await rejects(() => mine(), 'no_person');
await as('');
await rejects(() => mine(), 'unauthenticated');
await rejects(() => db.query('select * from core.travel_trips'), 'permission denied for table travel_trips');
await as(coach);

// The package Styrelse & ekonomi: without it nothing; after it ended, read only.
assert.deepEqual(await one('select api.get_club_packages($1) v', [club]), { board_economy: 'write' });
assert.equal((await mine()).can_edit, true);
await asOwner(`update internal.test_packages set access='read_only'`);
assert.equal((await mine()).trips.length, 3, 'read after the package ended');
assert.equal((await mine()).can_edit, false);
await rejects(() => save({ trip: id(103) }), 'package_read_only');
await rejects(() => one('select api.delete_my_trip($1,1) v', [id(102)]), 'package_read_only');
await asOwner(`update internal.test_packages set access=null`);
await rejects(() => mine(), 'package_missing');
assert.deepEqual(await one('select api.get_club_packages($1) v', [club]), { board_economy: 'none' });
await asOwner(`update internal.test_packages set access='write'`);

// Sending needs the club to have turned it on.
await rejects(() => submit([id(100)]), 'travel_off');
await as(coach);
await rejects(() => one("select api.save_travel_settings($1,true,25,100,'') v", [club]), 'not_found');
await as(treasurer);
await one("select api.save_travel_settings($1,true,25,120,'Senast den 5:e') v", [club]);
await as(coach);
assert.deepEqual((await mine()).settings, { enabled: true, per_mil: 25, per_hour: 120, instructions: 'Senast den 5:e' });
await rejects(() => submit([id(100), id(999)]), 'invalid_trips');

// 100: 30 min, 12.3 km, return -> 60 min, 24.6 km. 101: 45 min, 30 km one way.
// 25 kr/mil * 5.46 mil = 136.5; 120 kr/h * 1.75 h = 210 -> 347 (rounded).
let claim = await submit([id(100), id(101)], id(300), 'Oktober');
assert.equal(claim.trip_count, 2);
assert.equal(claim.total_minutes, 105);
assert.equal(Number(claim.total_km), 54.6);
assert.equal(claim.amount, 347);
assert.equal(claim.state, 'submitted');
assert.equal((await submit([id(100), id(101)], id(300))).id, id(300), 'a send sent again returns the same claim');
data = await mine();
assert.deepEqual(data.trips.map(t => t.id), [id(102)], 'sent trips leave the open list');
assert.equal(data.claims[0].trips.length, 2);
await rejects(() => save({ revision: 2 }), 'trip_locked');
await rejects(() => one('select api.delete_my_trip($1,2) v', [id(100)]), 'trip_locked');
await rejects(() => submit([id(100)], id(301)), 'invalid_trips');

// Withdrawing frees the trips.
await one('select api.withdraw_my_travel_claim($1) v', [id(300)]);
assert.equal((await mine()).trips.length, 3);
claim = await submit([id(100), id(101)], id(302));

// The club: the treasurer sees and decides, but never their own claim.
await as(coach);
await rejects(() => one('select api.list_travel_claims($1,null) v', [club]), 'not_found');
await as(treasurer);
let list = await one('select api.list_travel_claims($1,null) v', [club]);
assert.equal(list.claims.length, 1);
assert.equal(list.claims[0].name, 'Coach');
assert.equal(list.can_manage_settings, true);
await save({ trip: id(200), purpose: 'Kassamöte', minutes: 20 });
await submit([id(200)], id(303));
await rejects(() => one('select api.decide_travel_claims($1,$2::uuid[],true,null) v', [club, [id(303)]]), 'own_claim');
assert.equal(await one('select api.mark_travel_claims_paid($1,$2::uuid[]) v', [club, [id(302)]]), 0, 'only approved claims are paid');
assert.equal(await one('select api.decide_travel_claims($1,$2::uuid[],true,null) v', [club, [id(302)]]), 1);
assert.equal(await one('select api.decide_travel_claims($1,$2::uuid[],true,null) v', [club, [id(302)]]), 0, 'already approved');
assert.equal(await one('select api.mark_travel_claims_paid($1,$2::uuid[]) v', [club, [id(302)]]), 1);
assert.equal((await one("select api.list_travel_claims($1,'paid') v", [club])).claims[0].state, 'paid');
await as(coach);
await rejects(() => one('select api.withdraw_my_travel_claim($1) v', [id(302)]), 'claim_decided');
assert.equal((await mine()).claims.find(c => c.id === id(302)).state, 'paid');

// Rejecting frees the trips with the reason.
await save({ trip: id(104), purpose: 'Cup', minutes: 60 });
await submit([id(104)], id(304));
await as(treasurer);
assert.equal(await one("select api.decide_travel_claims($1,$2::uuid[],false,'Fel datum') v", [club, [id(304)]]), 1);
await as(coach);
data = await mine();
assert.equal(data.claims.find(c => c.id === id(304)).reject_reason, 'Fel datum');
assert.ok(data.trips.some(t => t.id === id(104)), 'a rejected claim frees its trips');

// Erasure keeps the paid claim and its trips, removes the rest.
await asOwner(`update core.club_people set provenance='anonymized', display_name='Borttagen' where id='${coachPerson}'`);
const left = await asOwner(`select (select count(*) from core.travel_trips where club_person_id='${coachPerson}')::int trips,
 (select count(*) from core.travel_claims where club_person_id='${coachPerson}')::int claims,
 (select count(*) from core.travel_defaults where club_person_id='${coachPerson}')::int defaults,
 (select payee_name from core.travel_claims where id='${id(302)}') payee`);
assert.deepEqual(left[0], { trips: 2, claims: 1, defaults: 0, payee: 'Coach' });
const audits = await asOwner(`select command_type from audit.command_events order by command_type`);
assert.ok(audits.some(a => a.command_type === 'travel.claim.paid.v1'));
await db.exec('rollback');
console.log('travel_reimbursement: ok');
