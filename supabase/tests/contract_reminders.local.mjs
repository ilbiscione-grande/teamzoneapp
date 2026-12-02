// Kontrakt (2026-12-02): a reminder to those who manage contracts when a
// signed contract comes within 60 and 14 days of its end.
// node supabase/tests/contract_reminders.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const chair = id(1), treasurer = id(2), coach = id(3);
const club = id(10), otherClub = id(11), noPackage = id(12);
const [chairPerson, treasurerPerson, coachPerson, player] = [id(50), id(51), id(52), id(53)];
await db.exec(`create role anon; create role authenticated; create role service_role;
create schema internal; create schema core; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.contracts(id uuid primary key, club_id uuid, club_person_id uuid, state text, ends_on date);
create table core.person_account_links(club_id uuid, club_person_id uuid, profile_id uuid, state text);
insert into core.person_account_links values ('${club}','${chairPerson}','${chair}','active'),
 ('${club}','${treasurerPerson}','${treasurer}','active'),('${club}','${coachPerson}','${coach}','active');
create table core.assignments(id uuid primary key, club_id uuid, club_person_id uuid, state text,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.assignments(id,club_id,club_person_id,state) values ('${id(70)}','${club}','${chairPerson}','active'),
 ('${id(71)}','${club}','${treasurerPerson}','active'),('${id(72)}','${club}','${coachPerson}','active');
create table core.capability_grants(assignment_id uuid, club_id uuid, capability text, scope_type text, scope_id uuid,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.capability_grants(assignment_id,club_id,capability,scope_type,scope_id) values
 ('${id(70)}','${club}','board.manage','club','${club}'),('${id(71)}','${club}','economy.manage','club','${club}'),
 ('${id(72)}','${club}','event.manage','club','${club}');
create function internal.board_economy_access(c uuid) returns text language sql stable as $$
 select case when c = '${noPackage}'::uuid then 'none' else 'write' end $$;
create table internal.notification_outbox(id uuid primary key default gen_random_uuid(), club_id uuid not null,
 domain_event_id uuid not null, event_type text not null, aggregate_type text not null, aggregate_id uuid not null,
 recipient_profile_id uuid, recipient_person_id uuid not null, payload_ref jsonb not null default '{}',
 created_at timestamptz default now(), unique(domain_event_id, recipient_person_id));
-- The notification functions with the lines the patch looks for.
create function internal.notification_title(event_type text) returns text language sql as $$
 select case when event_type = 'team.survey.reminded.v1' then 'Påminnelse om enkät' else 'Annat' end $$;
create function internal.notification_preview(event_type text) returns text language sql as $$
 select case when event_type = 'team.survey.reminded.v1' then 'Enkät' else '' end $$;
create function internal.notification_deep_link(outbox internal.notification_outbox) returns text language sql as $$
 select case when outbox.event_type in ('team.survey.invited.v1', 'team.survey.reminded.v1') then '/enkat' else '/' end $$;
create function internal.push_message_for_outbox(outbox_id uuid) returns jsonb language plpgsql security definer as $f$
declare outbox internal.notification_outbox; swedish boolean := true; title text; body text;
begin
  select * into outbox from internal.notification_outbox o where o.id = outbox_id;
  if false then null;
  elsif outbox.event_type in ('team.survey.invited.v1', 'team.survey.reminded.v1') then
    title := 'Enkät';
  else
    return null;
  end if;
  return jsonb_build_object('title', title, 'body', body);
end $f$;`);
await db.exec(read('supabase/migrations/20270507090000_contract_reminders.sql'));

const today = (await db.query("select (now() at time zone 'Europe/Stockholm')::date::text v")).rows[0].v;
const day = n => new Date(Date.parse(today) + n * 86400000).toISOString().slice(0, 10);
const contract = (n, ends, state = 'signed', at = club) =>
  db.query('insert into core.contracts values ($1,$2,$3,$4,$5)', [id(n), at, player, state, ends]);
const remind = async () => (await db.query('select internal.remind_expiring_contracts() v')).rows[0].v;
const outbox = async () => (await db.query(`select event_type, recipient_profile_id who, aggregate_id, payload_ref,
  internal.notification_title(event_type) title, internal.notification_preview(event_type) preview,
  internal.notification_deep_link(o) link, internal.push_message_for_outbox(id) push
  from internal.notification_outbox o order by created_at, recipient_profile_id`)).rows;
const marked = async () => (await db.query('select contract_id, days from core.contract_reminders order by contract_id, days')).rows
  .map(r => [r.contract_id, r.days]);

// Nothing within 60 days: nothing queued.
await contract(100, day(90));
await contract(101, null);
await contract(102, day(30), 'draft');
await contract(103, day(10), 'terminated');
await contract(104, day(-1));
await contract(105, day(20), 'signed', noPackage);
assert.equal(await remind(), 0);
assert.deepEqual(await marked(), []);

// One within 60 days: the chair and the treasurer hear it, not the coach.
await contract(110, day(45));
assert.equal(await remind(), 2);
let queued = await outbox();
assert.deepEqual(queued.map(r => r.who), [chair, treasurer]);
assert.deepEqual(queued[0], {
  event_type: 'contract.expiring.v1', who: chair, aggregate_id: club, payload_ref: { on: today },
  title: 'Kontrakt löper ut', preview: 'Öppna Kontrakt för att se vilka avtal som löper ut.',
  link: '/contracts?filter=expiring',
  push: { title: 'Kontrakt löper ut', body: 'Ett kontrakt löper ut om 45 dagar.' } });

// The same day again: nothing new, even with another contract due.
assert.equal(await remind(), 0);
await contract(111, day(1));
assert.equal(await remind(), 0, 'one notification per club and day');
assert.deepEqual(await marked(), [[id(110), 60], [id(111), 14], [id(111), 60]]);
assert.equal((await outbox())[0].push.body, '2 kontrakt löper ut inom 60 dagar, det första i morgon.');

// A later day (the outbox emptied stands in for a new day's key): a contract
// reminded at 60 days is reminded again at 14.
await db.exec('delete from internal.notification_outbox');
await contract(112, day(14));
await db.exec(`insert into core.contract_reminders values ('${id(112)}', 60, '${day(14)}', '${day(-46)}')`);
assert.equal(await remind(), 2, 'the 14-day mark');
assert.deepEqual((await marked()).filter(([c]) => c === id(112)), [[id(112), 14], [id(112), 60]]);

// An extended contract (new end date) is reminded of again.
await db.exec('delete from internal.notification_outbox');
await db.exec(`update core.contracts set ends_on = '${day(50)}' where id = '${id(111)}'`);
assert.equal(await remind(), 2);
assert.equal((await outbox())[0].push.body, '3 kontrakt löper ut inom 60 dagar, det första om 14 dagar.');

// Nothing is pushed once none is left.
await db.exec(`update core.contracts set state = 'terminated' where id in ('${id(110)}', '${id(111)}', '${id(112)}')`);
assert.equal((await outbox())[0].push, null);

// English and the helpers' grants.
assert.equal((await db.query(`select internal.contract_reminder_body('${club}', false) v`)).rows[0].v, null);
await contract(120, day(0));
assert.equal((await db.query(`select internal.contract_reminder_body('${club}', false) v`)).rows[0].v, 'A contract ends today.');
await db.exec('set role authenticated');
for (const fn of ['internal.remind_expiring_contracts()', `internal.contract_reminder_body('${club}', true)`,
  `internal.contract_manager_profiles('${club}')`]) {
  await assert.rejects(() => db.query(`select ${fn}`), /permission denied/);
}
await assert.rejects(() => db.query('select * from core.contract_reminders'), /permission denied/);
console.log('contract reminders: ok');
