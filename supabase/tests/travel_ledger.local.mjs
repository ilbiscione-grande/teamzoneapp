// Reseersättning → Ekonomi (2026-12-02): a paid claim is booked on the club's
// account as a pending entry.
// node supabase/tests/travel_ledger.local.mjs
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
  select auth.uid() = '${treasurer}'::uuid and cap in ('economy.approve','economy.manage','economy.read','economy.post') $$;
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

await db.exec(`create table core.profiles(id uuid primary key, display_name text);
insert into core.profiles values ('${treasurer}','Kassör'),('${coach}','Coach');
create table core.economy_accounts(id uuid primary key default gen_random_uuid(), club_id uuid not null, team_id uuid,
 name text not null, currency text not null default 'SEK', state text not null default 'active',
 created_at timestamptz not null default now(), revision bigint not null default 1, unique(id,club_id));
create table core.economy_ledger_entries(id uuid primary key default gen_random_uuid(), club_id uuid not null,
 account_id uuid not null, amount_minor bigint not null check(amount_minor>0), currency text not null check(currency='SEK'),
 direction text not null check(direction in('inflow','outflow')), category text not null check(category ~ '^[a-z][a-z0-9_]{1,47}$'),
 state text not null default 'pending', risk_level text not null, reversal_of uuid,
 reason text not null check(length(btrim(reason)) between 3 and 500),
 source_kind text not null check(source_kind in('manual','fee','pledge','adjustment','opening_balance')),
 created_by uuid not null references core.profiles(id), created_at timestamptz not null default now(), posted_at timestamptz,
 revision bigint not null default 1, foreign key(account_id,club_id) references core.economy_accounts(id,club_id));
create table core.economy_entry_approvals(id uuid primary key default gen_random_uuid(), club_id uuid, entry_id uuid,
 approver_profile_id uuid, decision text, reason text, decided_at timestamptz default now());
alter table audit.command_events add column reason text;
create function internal.entitlement_allows_write(c uuid, k text) returns boolean language sql stable as $$ select true $$;
create function internal.require_economy_actor(target_club_id uuid,target_capability text)
returns uuid language plpgsql stable security definer set search_path='' as $f$
begin
 if not internal.actor_has_capability(target_club_id,null,target_capability) then
  raise insufficient_privilege using message='not_found'; end if;
 return auth.uid();
end$f$;
insert into core.clubs values ('${id(11)}');
insert into core.economy_accounts(id,club_id,name,state) values ('${id(80)}','${club}','Kassa','active'),
 ('${id(81)}','${club}','Gammalt','closed'),('${id(82)}','${id(11)}','Annan klubb','active');`);
await db.exec(read('supabase/migrations/20270511090000_travel_ledger.sql'));
await db.exec('begin');

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const owner = async (sql, args = []) => { await db.exec('reset role'); try { return (await db.query(sql, args)).rows; } finally { await db.exec('set role authenticated'); } };
const rejects = async (fn, message) => {
  await db.exec('savepoint r');
  try { await assert.rejects(fn, e => e.message === message, message); } finally { await db.exec('rollback to r'); }
};
const settings = account => one('select api.save_travel_settings($1,true,25,60,$2,$3) v', [club, 'Läs mer', account]);
const claim = (n, amount, expenses, person = coachPerson) => owner(`insert into core.travel_claims(id,club_id,club_person_id,
 payee_name,first_day,last_day,trip_count,per_mil,per_hour,amount,expense_count,expense_amount,state)
 values ('${id(n)}','${club}',${person ? `'${person}'` : 'null'},'Coach Förr','2026-11-27','${n === 301 ? '2026-11-27' : '2026-11-28'}',1,25,60,
 ${amount},${expenses ? 1 : 0},${expenses},'approved')`);
const paid = ids => one('select api.mark_travel_claims_paid($1,$2::uuid[]) v', [club, ids]);
const entries = async () => (await owner(`select travel_claim_id, amount_minor, direction, category, state, risk_level, reason,
 source_kind, account_id, created_by from core.economy_ledger_entries order by amount_minor`));

await db.exec('set role authenticated');
await as(treasurer);

// The accounts to book on: the club's active ones.
let mine = await one('select api.list_travel_claims($1,$2) v', [club, 'approved']);
assert.deepEqual(mine.settings.ledger_accounts, [{ id: id(80), name: 'Kassa' }]);
assert.equal(mine.settings.ledger_account_id, null);
await rejects(() => settings(id(81)), 'invalid_account');
await rejects(() => settings(id(82)), 'invalid_account');
await settings(id(80));
// An older app keeps the account.
await one("select api.save_travel_settings($1,true,30,60,'') v", [club]);
mine = await one('select api.list_travel_claims($1,$2) v', [club, 'approved']);
assert.deepEqual([mine.settings.ledger_account_id, mine.settings.ledger_account_name, mine.settings.per_mil],
  [id(80), 'Kassa', 30]);
// A member sees the settings without the accounts.
await as(coach);
assert.equal((await one('select api.get_my_travel($1) v', [club])).settings.ledger_accounts, undefined);

// Paid: one pending entry per claim, money out, trips and expenses.
await claim(300, 180, 45.5);
await claim(301, 12000, 0);
await claim(302, 0, 0);
await as(treasurer);
assert.equal(await paid([id(300), id(301), id(302)]), 3);
assert.deepEqual(await entries(), [
  { travel_claim_id: id(300), amount_minor: 22550, direction: 'outflow', category: 'travel_reimbursement', state: 'pending',
    risk_level: 'regular', reason: 'Reseersättning: Coach, 2026-11-27 – 2026-11-28', source_kind: 'travel',
    account_id: id(80), created_by: treasurer },
  { travel_claim_id: id(301), amount_minor: 1200000, direction: 'outflow', category: 'travel_reimbursement', state: 'pending',
    risk_level: 'high', reason: 'Reseersättning: Coach, 2026-11-27', source_kind: 'travel',
    account_id: id(80), created_by: treasurer }]);
// Paid again: nothing new.
assert.equal(await paid([id(300)]), 0);
assert.equal((await entries()).length, 2);
// The claims say how far the entry has come.
const shown = await one('select api.list_travel_claims($1,$2) v', [club, 'paid']);
assert.deepEqual(Object.fromEntries(shown.claims.map(c => [c.id, c.ledger_state])),
  { [id(300)]: 'pending', [id(301)]: 'pending', [id(302)]: null });
await owner(`update core.economy_ledger_entries set state='posted', posted_at=now() where travel_claim_id='${id(300)}'`);
assert.equal((await one('select api.list_travel_claims($1,$2) v', [club, 'paid'])).claims.find(c => c.id === id(300)).ledger_state,
  'posted');

// Ekonomi shows the reason and the source.
const economy = await owner(`select internal.get_economy_for_actor('${club}') v`);
const booked = economy[0].v.entries.find(e => e.amount_minor === 22550);
assert.deepEqual([booked.reason, booked.source_kind], ['Reseersättning: Coach, 2026-11-27 – 2026-11-28', 'travel']);

// An erased person: the name on the claim.
await owner(`update core.club_people set provenance='anonymized' where id='${coachPerson}'`);
await claim(303, 100, 0);
await as(treasurer);
await paid([id(303)]);
assert.equal((await entries()).find(e => e.travel_claim_id === id(303)).reason, 'Reseersättning: Coach Förr, 2026-11-27 – 2026-11-28');

// Without an account, nothing is booked.
await settings(null);
await claim(304, 100, 0);
await paid([id(304)]);
assert.equal((await entries()).some(e => e.travel_claim_id === id(304)), false);

// Only the owner books.
await rejects(() => db.query("select internal.book_travel_claim(null::core.travel_claims)"),
  'permission denied for function book_travel_claim');
await db.exec('rollback');
console.log('travel ledger: ok');
