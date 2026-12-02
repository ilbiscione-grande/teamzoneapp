// Reseersättning step 3 (2026-12-01): expenses with a receipt, sent in the
// same claim as the trips; the receipts are private.
// node supabase/tests/travel_expenses.local.mjs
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
create table core.events(id uuid primary key, club_id uuid, owning_team_id uuid, event_type text, title text,
 state text, starts_at timestamptz);
create table core.event_teams(event_id uuid, team_id uuid);
create table core.attendance_facts(event_id uuid, club_person_id uuid, status text);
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
const pushes = async type => (await owner(`select internal.push_message_for_outbox(id) v from internal.notification_outbox
  where event_type = $1 order by created_at`, [type])).map(r => r.v?.body ?? null);
const today = new Date().toISOString().slice(0, 10);
const [parking, material, trip, receipt1, receipt2] = [id(100), id(101), id(102), id(200), id(201)];
const expense = (eid, kind, amount, rev = null) => one(
  'select api.save_my_expense($1,$2,$3,$4,$5,$6,$7,$8) v', [club, eid, rev, today, kind, 'Utlägg', amount, '']);
const upload = (key, size, who) => db.query(
  "insert into storage.objects(bucket_id,name,owner_id,metadata) values ('travel-receipts',$1,$2,jsonb_build_object('size',$3::bigint))",
  [key, who, size]);
const visible = async key => (await db.query("select count(*)::int n from storage.objects where bucket_id='travel-receipts' and name=$1", [key])).rows[0].n;

await owner(`insert into core.travel_settings(club_id,enabled,per_mil,per_hour) values ('${club}',true,25,60)`);
await db.exec('set role authenticated');
await as(coach);

// Written in the journal.
await expense(parking, 'parking', 45.5);
await expense(material, 'material', 199);
await assert.rejects(() => expense(id(103), 'parking', 1.234), /invalid_amount/);
await assert.rejects(() => expense(id(103), 'fuel', 10), /invalid_text/);
let mine = await one('select api.get_my_travel($1) v', [club]);
assert.deepEqual(mine.expenses.map(e => [e.kind, e.amount, e.receipt]).sort(),
  [['material', 199, null], ['parking', 45.5, null]]);

// Never sent without a receipt.
await one('select api.save_my_trip($1,$2,null,null,$3,$4,30,null,true,$5) v', [club, trip, today, 'Möte', '']);
await assert.rejects(() => one('select api.submit_my_travel_claim($1,$2,$3::uuid[],$4::uuid[],$5) v',
  [club, id(300), [trip], [parking], '']), /receipt_missing/);

// The receipt: staged, uploaded by the owner, finalized.
const staged = await one('select api.stage_my_receipt($1,$2,$3,$4) v', [parking, receipt1, 'image/jpeg', 1000]);
assert.equal(staged.object_key, `${club}/${coachPerson}/${parking}/${receipt1}`);
await assert.rejects(() => one('select api.finalize_my_receipt($1) v', [receipt1]), /upload_missing/);
await as(member);
await assert.rejects(() => upload(staged.object_key, 1000, member), /row-level security/);
await as(coach);
await upload(staged.object_key, 1000, coach);
assert.deepEqual((await one('select api.finalize_my_receipt($1) v', [receipt1])).object_keys, []);
// A new photo replaces it; the old object is handed back for removal.
const staged2 = await one('select api.stage_my_receipt($1,$2,$3,$4) v', [parking, receipt2, 'application/pdf', 2000]);
await upload(staged2.object_key, 2000, coach);
assert.deepEqual((await one('select api.finalize_my_receipt($1) v', [receipt2])).object_keys, [staged.object_key]);
assert.equal((await db.query("delete from storage.objects where name=$1 returning name", [staged.object_key])).rows.length, 1);
const key = staged2.object_key;

// Before it is sent, only the owner reads it.
for (const [who, n] of [[coach, 1], [treasurer, 0], [member, 0]]) { await as(who); assert.equal(await visible(key), n); }

// Sent with a trip: the claim keeps both sums.
await as(coach);
let claim = await one('select api.submit_my_travel_claim($1,$2,$3::uuid[],$4::uuid[],$5) v',
  [club, id(300), [trip], [parking], '']);
assert.deepEqual([claim.trip_count, claim.amount, claim.expense_count, claim.expense_amount, claim.total],
  [1, 60, 1, 45.5, 105.5]);
assert.equal(claim.expenses[0].receipt.object_key, key);
assert.deepEqual(await pushes('travel.claim.submitted.v1'), ['1 resa · 1 utlägg · 105,50 kr']);
await assert.rejects(() => expense(parking, 'parking', 50, 1), /trip_locked/);
await assert.rejects(() => one('select api.stage_my_receipt($1,$2,$3,$4) v', [parking, id(202), 'image/jpeg', 10]), /trip_locked/);
// Now the treasurer reads it too; other members still do not.
for (const [who, n] of [[coach, 1], [treasurer, 1], [member, 0]]) { await as(who); assert.equal(await visible(key), n); }
// Nobody deletes a sent receipt.
await as(coach);
assert.equal((await db.query("delete from storage.objects where name=$1 returning name", [key])).rows.length, 0);

// Rejected: the expense is open again.
await as(treasurer);
await one('select api.decide_travel_claims($1,$2::uuid[],false,$3) v', [club, [id(300)], 'Fel']);
await as(coach);
mine = await one('select api.get_my_travel($1) v', [club]);
assert.deepEqual(mine.expenses.map(e => e.id).sort(), [parking, material].sort());

// The monthly reminder counts trips and expenses.
assert.equal((await owner('select internal.remind_unsent_travel() v'))[0].v, 1);
assert.deepEqual(await pushes('travel.reminder.v1'), ['1 resa och 2 utlägg väntar på att skickas till klubben.']);

// A claim may hold only expenses; the older app still sends trips alone.
claim = await one('select api.submit_my_travel_claim($1,$2,$3::uuid[],$4::uuid[],$5) v',
  [club, id(301), [], [parking], '']);
assert.deepEqual([claim.trip_count, claim.expense_count, claim.total], [0, 1, 45.5]);
claim = await one('select api.submit_my_travel_claim($1,$2,$3::uuid[],$4) v', [club, id(302), [trip], '']);
assert.deepEqual([claim.trip_count, claim.expense_count, claim.total], [1, 0, 60]);
await as(treasurer);
await one('select api.decide_travel_claims($1,$2::uuid[],true,null) v', [club, [id(301)]]);

// Deleting an open expense hands back its receipts' objects.
await as(coach);
const staged3 = await one('select api.stage_my_receipt($1,$2,$3,$4) v', [material, id(203), 'image/png', 30]);
assert.deepEqual((await one('select api.delete_my_expense($1,1) v', [material])).object_keys, [staged3.object_key]);

// Erased: the approved expense stays as bookkeeping, open ones go.
await expense(id(104), 'food', 80);
await owner(`update core.club_people set provenance='anonymized' where id='${coachPerson}'`);
assert.deepEqual((await owner('select id, claim_id from core.travel_expenses order by id')).map(r => [r.id, r.claim_id]),
  [[parking, id(301)]]);

// Nobody but the owner runs the helpers.
await assert.rejects(() => db.query("select internal.travel_reminder_body($1,$2,true)", [coachPerson, club]), /permission denied/);
console.log('ok');
