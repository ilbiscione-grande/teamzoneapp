// Reseersättning step 2 (2026-12-01): notifications to the treasurer and the
// person, the monthly reminder and suggestions that follow the attendance.
// node supabase/tests/travel_notifications.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const coach = id(1), treasurer = id(2), admin = id(3), chair = id(4);
const club = id(10), team = id(20), otherTeam = id(21);
const [coachPerson, treasurerPerson, adminPerson, chairPerson] = [id(50), id(51), id(52), id(53)];
const [training, match, absent, declined, guest, meeting, evening] = [id(60), id(61), id(62), id(63), id(64), id(65), id(66)];
await db.exec(`create role anon; create role authenticated; create role service_role;
create schema internal; create schema api; create schema core; create schema auth; create schema audit;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.clubs(id uuid primary key);
insert into core.clubs values ('${club}');
create table core.teams(id uuid primary key, club_id uuid, name text);
insert into core.teams values ('${team}','${club}','Herr A'),('${otherTeam}','${club}','P14');
create table core.club_people(id uuid primary key, club_id uuid, display_name text, provenance text default 'manual');
insert into core.club_people(id,club_id,display_name) values ('${coachPerson}','${club}','Coach'),
 ('${treasurerPerson}','${club}','Kassör'),('${adminPerson}','${club}','Admin'),('${chairPerson}','${club}','Ordf');
create table core.person_account_links(club_id uuid, club_person_id uuid, profile_id uuid, state text, created_at timestamptz default now());
insert into core.person_account_links values ('${club}','${coachPerson}','${coach}','active'),
 ('${club}','${treasurerPerson}','${treasurer}','active'),('${club}','${adminPerson}','${admin}','active'),
 ('${club}','${chairPerson}','${chair}','active');
create table core.assignments(id uuid primary key default gen_random_uuid(), club_id uuid, team_id uuid,
 club_person_id uuid, state text, starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.assignments(id,club_id,team_id,club_person_id,state) values
 ('${id(70)}','${club}','${team}','${coachPerson}','active'),('${id(71)}','${club}',null,'${treasurerPerson}','active'),
 ('${id(72)}','${club}',null,'${adminPerson}','active'),('${id(73)}','${club}',null,'${chairPerson}','ended');
create table core.capability_grants(assignment_id uuid, club_id uuid, capability text, scope_type text, scope_id uuid,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.capability_grants(assignment_id,club_id,capability,scope_type,scope_id) values
 ('${id(71)}','${club}','economy.approve','club','${club}'),('${id(72)}','${club}','club.memberships.manage','club','${club}'),
 ('${id(73)}','${club}','economy.manage','club','${club}'),('${id(70)}','${club}','team.manage','team','${team}');
create table core.events(id uuid primary key, club_id uuid, owning_team_id uuid, event_type text, title text,
 state text, starts_at timestamptz);
insert into core.events values
 ('${training}','${club}','${team}','training','Träning','scheduled',now() - interval '2 days'),
 ('${evening}','${club}','${team}','meeting','Kvällsmöte','scheduled',now() - interval '2 days' + interval '1 second'),
 ('${match}','${club}','${team}','match','Match','completed',now() - interval '5 days'),
 ('${absent}','${club}','${team}','training','Frånvarande','scheduled',now() - interval '6 days'),
 ('${declined}','${club}','${team}','match','Nej tack','completed',now() - interval '7 days'),
 ('${guest}','${club}','${otherTeam}','match','Gästledare','completed',now() - interval '8 days'),
 ('${meeting}','${club}','${otherTeam}','meeting','Annat lag','scheduled',now() - interval '9 days');
create table core.event_teams(event_id uuid, team_id uuid);
create table core.attendance_facts(event_id uuid, club_person_id uuid, status text);
insert into core.attendance_facts values ('${training}','${coachPerson}','present'),
 ('${absent}','${coachPerson}','absent'),('${guest}','${coachPerson}','late');
create table core.callups(event_id uuid, club_person_id uuid, state text);
insert into core.callups values ('${declined}','${coachPerson}','declined'),('${match}','${coachPerson}','accepted');
create table audit.command_events(club_id uuid, actor_profile_id uuid, command_type text, aggregate_type text,
  aggregate_id uuid, aggregate_revision bigint, metadata jsonb);
create table internal.notification_outbox(id uuid primary key default gen_random_uuid(), club_id uuid not null,
 domain_event_id uuid not null, event_type text not null, aggregate_type text not null, aggregate_id uuid not null,
 recipient_profile_id uuid, recipient_person_id uuid not null, payload_ref jsonb not null default '{}',
 created_at timestamptz default now(), unique(domain_event_id, recipient_person_id));
create function internal.actor_owns_club_person(c uuid, p uuid) returns boolean language sql stable security definer as $$
  select exists(select 1 from core.person_account_links l where l.club_id = c and l.club_person_id = p
   and l.profile_id = auth.uid() and l.state = 'active') $$;
create function internal.actor_can_read_event(e uuid) returns boolean language sql stable as $$ select true $$;
create function internal.actor_has_capability(c uuid, t uuid, cap text) returns boolean language sql stable as $$
  select auth.uid() = '${treasurer}'::uuid and cap = 'economy.approve' $$;
create function internal.actor_manages_club(c uuid) returns boolean language sql stable as $$ select auth.uid() = '${admin}'::uuid $$;
create function internal.actor_has_club_access(c uuid) returns boolean language sql stable as $$ select auth.uid() is not null $$;
create table internal.test_packages(club_id uuid primary key, access text);
insert into internal.test_packages values ('${club}','write');
create function internal.club_module_access(c uuid, k text) returns text language sql stable security definer as $$
  select coalesce((select access from internal.test_packages where club_id = c and k = 'module.economy'), 'none') $$;
grant usage on schema api, internal, core, auth, audit to authenticated, service_role;`);
await db.exec(read('supabase/migrations/20270501090000_travel_reimbursement.sql'));
await db.exec(read('supabase/migrations/20270503090000_travel_notifications.sql'));

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const owner = async (sql, args = []) => { await db.exec('reset role'); try { return (await db.query(sql, args)).rows; } finally { await db.exec('set role authenticated'); } };
const outbox = () => owner(`select event_type, recipient_profile_id who, recipient_person_id person, payload_ref
  from internal.notification_outbox order by created_at, event_type, recipient_profile_id`);
const today = new Date().toISOString().slice(0, 10);
const save = (trip, over = {}) => one('select api.save_my_trip($1,$2,null,$3,$4,$5,30,null,true,$6) v',
  [club, trip, over.event ?? null, over.on ?? today, over.purpose ?? 'Resa', '']);

await owner(`insert into core.travel_settings(club_id,enabled,per_mil,per_hour) values ('${club}',true,25,60)`);
await db.exec('set role authenticated');
await as(coach);

// Suggestions follow the attendance.
const suggestions = (await one('select api.get_my_travel($1) v', [club])).suggestions;
assert.deepEqual(suggestions.map(s => [s.title, s.attended]),
  [['Kvällsmöte', false], ['Träning', true], ['Match', false], ['Gästledare', true]],
  'absent and declined left out; attended marked; another team only when attended');

// Sent in: the treasurer and the club admin hear of it, never the sender;
// the chair's mandate has ended.
// One day is one trip: once the training's day has a trip, the evening
// meeting the same day is no longer offered.
const trainingDay = await one("select ((now() - interval '2 days') at time zone 'Europe/Stockholm')::date::text v");
await save(id(100), { event: training, purpose: 'Träning, Kvällsmöte', on: trainingDay });
assert.deepEqual((await one('select api.get_my_travel($1) v', [club])).suggestions.map(s => s.title),
  ['Match', 'Gästledare']);
await save(id(101));
await one('select api.submit_my_travel_claim($1,$2,$3::uuid[],$4) v', [club, id(300), [id(100), id(101)], '']);
let rows = await outbox();
assert.deepEqual(rows.map(r => [r.event_type, r.who]).sort(),
  [['travel.claim.submitted.v1', admin], ['travel.claim.submitted.v1', treasurer]].sort());
assert.deepEqual(rows[0].payload_ref, { claim_id: id(300) });

// Decided and paid: the person hears of each.
await as(treasurer);
await one('select api.decide_travel_claims($1,$2::uuid[],true,null) v', [club, [id(300)]]);
await one('select api.mark_travel_claims_paid($1,$2::uuid[]) v', [club, [id(300)]]);
rows = (await outbox()).filter(r => r.who === coach);
assert.deepEqual(rows.map(r => r.event_type), ['travel.claim.approved.v1', 'travel.claim.paid.v1']);
assert.equal(rows[0].person, coachPerson);

// Rejected too.
await as(coach);
await save(id(102));
await one('select api.submit_my_travel_claim($1,$2,$3::uuid[],$4) v', [club, id(301), [id(102)], '']);
await as(treasurer);
await one('select api.decide_travel_claims($1,$2::uuid[],false,$3) v', [club, [id(301)], 'Saknar km']);
assert.equal((await outbox()).filter(r => r.event_type === 'travel.claim.rejected.v1' && r.who === coach).length, 1);

// The monthly reminder: the rejected trip is open again, so the coach has one.
// Once a month: a second run queues nothing.
await owner('delete from internal.notification_outbox');
assert.equal((await owner('select internal.remind_unsent_travel() v'))[0].v, 1);
assert.equal((await owner('select internal.remind_unsent_travel() v'))[0].v, 0);
rows = await outbox();
assert.deepEqual(rows.map(r => [r.event_type, r.who, r.payload_ref.count]), [['travel.reminder.v1', coach, 1]]);
// Not when the reporting is off or the package is gone.
await owner('delete from internal.notification_outbox');
await owner(`update core.travel_settings set enabled=false`);
assert.equal((await owner('select internal.remind_unsent_travel() v'))[0].v, 0);
await owner('update core.travel_settings set enabled=true');
await owner("update internal.test_packages set access='read_only'");
assert.equal((await owner('select internal.remind_unsent_travel() v'))[0].v, 0);

// Nobody but the owner runs the reminder or reads the approvers.
await as(coach);
await assert.rejects(() => db.query('select internal.remind_unsent_travel()'), /permission denied/);
await assert.rejects(() => db.query(`select * from internal.travel_approver_profiles('${club}')`), /permission denied/);
console.log('ok');
