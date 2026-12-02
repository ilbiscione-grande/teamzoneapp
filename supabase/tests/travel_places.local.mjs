// Reseersättning step 4 (2026-12-02): each person's saved trip per place,
// used instead of the standard trip for activities there.
// node supabase/tests/travel_places.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const coach = id(1), treasurer = id(2), member = id(3);
const club = id(10), team = id(20);
const [coachPerson, treasurerPerson, memberPerson] = [id(50), id(51), id(52)];
await db.exec(`create role anon; create role authenticated; create role service_role;
create schema internal; create schema api; create schema core; create schema auth; create schema audit; create schema storage;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table storage.buckets(id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects(bucket_id text, name text, owner_id text, metadata jsonb, primary key(bucket_id, name));
alter table storage.objects enable row level security;
grant usage on schema storage to authenticated;
grant select, insert, delete on storage.objects to authenticated;
create table core.clubs(id uuid primary key);
insert into core.clubs values ('${club}');
create table core.teams(id uuid primary key, club_id uuid, name text);
insert into core.teams values ('${team}','${club}','Herr A');
create table core.club_people(id uuid primary key, club_id uuid, display_name text, provenance text default 'manual');
insert into core.club_people(id,club_id,display_name) values ('${coachPerson}','${club}','Coach'),
 ('${treasurerPerson}','${club}','Kassör'),('${memberPerson}','${club}','Medlem');
create table core.person_account_links(club_id uuid, club_person_id uuid, profile_id uuid, state text, created_at timestamptz default now());
insert into core.person_account_links values ('${club}','${coachPerson}','${coach}','active'),
 ('${club}','${treasurerPerson}','${treasurer}','active'),('${club}','${memberPerson}','${member}','active');
create table core.assignments(id uuid primary key default gen_random_uuid(), club_id uuid, team_id uuid,
 club_person_id uuid, state text, starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
create table core.capability_grants(assignment_id uuid, club_id uuid, capability text, scope_type text, scope_id uuid,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.assignments(id,club_id,club_person_id,state) values ('${id(70)}','${club}','${treasurerPerson}','active');
insert into core.capability_grants(assignment_id,club_id,capability,scope_type,scope_id) values
 ('${id(70)}','${club}','economy.approve','club','${club}');
create table core.event_locations(id uuid primary key, club_id uuid, name text);
insert into core.event_locations values ('${id(80)}','${club}','Vetlanda IP'),('${id(81)}','${club}','  vetlanda   ip '),
 ('${id(82)}','${club}','Hemmaplan');
create table core.events(id uuid primary key, club_id uuid, owning_team_id uuid, event_type text, title text,
 state text, starts_at timestamptz, location_id uuid);
insert into core.events values
 ('${id(60)}','${club}','${team}','match','Bortamatch','completed',now() - interval '3 days','${id(80)}'),
 ('${id(61)}','${club}','${team}','training','Träning','completed',now() - interval '5 days','${id(81)}'),
 ('${id(62)}','${club}','${team}','meeting','Möte','completed',now() - interval '7 days',null),
 ('${id(63)}','${club}','${team}','training','Hemmaträning','completed',now() - interval '9 days','${id(82)}');
create table core.event_teams(event_id uuid, team_id uuid);
create table core.attendance_facts(event_id uuid, club_person_id uuid, status text);
insert into core.attendance_facts values ('${id(60)}','${coachPerson}','present'),('${id(61)}','${coachPerson}','present'),
 ('${id(62)}','${coachPerson}','present'),('${id(63)}','${coachPerson}','present');
create table core.callups(event_id uuid, club_person_id uuid, state text);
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
create function internal.actor_manages_club(c uuid) returns boolean language sql stable as $$ select false $$;
create function internal.actor_has_club_access(c uuid) returns boolean language sql stable as $$ select auth.uid() is not null $$;
create function internal.club_module_access(c uuid, k text) returns text language sql stable security definer as $$
  select 'write' $$;
grant usage on schema api, internal, core, auth, audit to authenticated, service_role;`);
await db.exec(read('supabase/migrations/20270501090000_travel_reimbursement.sql'));
await db.exec(read('supabase/migrations/20270503090000_travel_notifications.sql'));

// The push function as step 2 left it, so step 3's patch and texts are tried.
const step2 = read('supabase/migrations/20270503090000_travel_notifications.sql');
const branches = step2.match(/patched:=replace\(def,'  elsif outbox\.event_type in \(''team\.survey\.invited\.v1'', ''team\.survey\.reminded\.v1''\) then',\r?\n  '([\s\S]*?)'\);\r?\n if patched=def then raise exception 'push_message_for_outbox/)[1]
  .replaceAll("''", "'");
await db.exec(`create function internal.push_message_for_outbox(outbox_id uuid) returns jsonb language plpgsql as $f$
declare outbox internal.notification_outbox; swedish boolean := true; title text; body text; team_name text;
begin
  select * into outbox from internal.notification_outbox o where o.id = outbox_id;
  if false then null;
${branches}
    return null;
  end if;
  return jsonb_build_object('title', title, 'body', body);
end $f$;`);
await db.exec(read('supabase/migrations/20270504090000_travel_expenses.sql'));
assert.match(await (async () => (await db.query(
  "select pg_get_functiondef('internal.push_message_for_outbox(uuid)'::regprocedure) v")).rows[0].v)(),
  /travel_claim_summary[\s\S]*travel_reminder_body/);

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const owner = async (sql, args = []) => { await db.exec('reset role'); try { return (await db.query(sql, args)).rows; } finally { await db.exec('set role authenticated'); } };

await db.exec(read('supabase/migrations/20270506090000_travel_places.sql'));
await db.exec('set role authenticated');
await as(coach);
const mine = () => one('select api.get_my_travel($1) v', [club]);
const place = (name, minutes, km, round = true) => one('select api.save_my_travel_place($1,$2,$3,$4,$5) v',
  [club, name, minutes, km, round]);
const trips = async () => Object.fromEntries((await mine()).suggestions.map(s => [s.title, [s.place, s.place_trip]]));

// The activity's place comes with the suggestion; nothing saved yet.
assert.deepEqual(await trips(), {
  Bortamatch: ['Vetlanda IP', null], Träning: ['vetlanda   ip', null], Möte: [null, null], Hemmaträning: ['Hemmaplan', null] });

// Saved once, it fits every activity there, whatever the spelling.
await place(' Vetlanda  IP ', 45, 38.04);
const saved = { minutes: 45, km: 38, round_trip: true };
assert.deepEqual(await trips(), {
  Bortamatch: ['Vetlanda IP', saved], Träning: ['vetlanda   ip', saved], Möte: [null, null], Hemmaträning: ['Hemmaplan', null] });
assert.deepEqual((await mine()).places, [{ name: 'Vetlanda IP', ...saved }]);
await place('VETLANDA IP', null, 40, false);
assert.deepEqual((await mine()).places, [{ name: 'VETLANDA IP', minutes: null, km: 40, round_trip: false }]);

// Checked like the standard trip.
await assert.rejects(() => place('  ', 10, null), /invalid_place/);
await assert.rejects(() => place('x'.repeat(161), 10, null), /invalid_place/);
await assert.rejects(() => place('Hemmaplan', 0, null), /invalid_distance/);
await assert.rejects(() => place('Hemmaplan', null, 6000), /invalid_distance/);

// Personal: another person sees none of them.
await as(member);
assert.deepEqual((await mine()).places, []);
await as(coach);

// Forgotten with null for both.
await place('Hemmaplan', 10, 5);
await place('hemmaplan', null, null);
assert.deepEqual((await mine()).places.map(p => p.name), ['VETLANDA IP']);

// At most 200 places; one already saved can still change.
await owner(`insert into core.travel_places(club_person_id,club_id,place_key,place_name,km)
  select '${coachPerson}','${club}','plats '||n,'Plats '||n,1 from generate_series(1,199) n`);
await assert.rejects(() => place('Ny plan', 10, null), /too_many_places/);
await place('Plats 7', 12, null);

// Not reachable without the api, and gone when the person is erased.
await assert.rejects(() => one('select internal.travel_place_trip($1,$2) v', [coachPerson, 'Vetlanda IP']), /permission denied/);
await assert.rejects(() => db.query('select * from core.travel_places'), /permission denied/);
await owner(`update core.club_people set provenance='anonymized' where id='${coachPerson}'`);
assert.equal((await owner(`select count(*)::int n from core.travel_places`))[0].n, 0);
console.log('travel places: ok');
