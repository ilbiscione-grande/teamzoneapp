// Kontrakt (2026-12-02): version history, benefits and Förläng.
// node supabase/tests/contract_versions.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const chair = id(1), boardMember = id(2), playerLogin = id(3), stranger = id(4);
const club = id(10), otherClub = id(11), team = id(20);
const [player, leader, outsider] = [id(50), id(51), id(52)];
await db.exec(`create role anon; create role authenticated; create role service_role;
create schema internal; create schema api; create schema core; create schema auth; create schema audit; create schema storage;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table storage.buckets(id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects(bucket_id text, name text, owner_id text, metadata jsonb);
alter table storage.objects enable row level security;
grant select, insert, delete on storage.objects to authenticated;
create table core.clubs(id uuid primary key, name text);
insert into core.clubs values ('${club}','IF Test'),('${otherClub}','Annan');
create table core.teams(id uuid primary key, club_id uuid, name text, status text default 'active');
insert into core.teams values ('${team}','${club}','Herr A');
create table core.club_people(id uuid primary key, club_id uuid, display_name text, status text default 'active', provenance text default 'manual');
insert into core.club_people(id,club_id,display_name) values ('${player}','${club}','Ada'),('${leader}','${club}','Bo'),
 ('${outsider}','${otherClub}','Cia');
create table core.person_account_links(club_id uuid, club_person_id uuid, profile_id uuid, state text);
insert into core.person_account_links values ('${club}','${player}','${playerLogin}','active');
create table core.assignments(club_id uuid, team_id uuid, club_person_id uuid, role_package text, state text,
 starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.assignments(club_id,team_id,club_person_id,role_package,state) values
 ('${club}','${team}','${player}','player','active'),('${club}','${team}','${leader}','leader','active');
create table audit.command_events(club_id uuid, actor_profile_id uuid, command_type text, aggregate_type text,
  aggregate_id uuid, aggregate_revision bigint, metadata jsonb);
create function internal.actor_owns_club_person(c uuid, p uuid) returns boolean language sql stable security definer as $$
  select exists(select 1 from core.person_account_links l where l.club_id = c and l.club_person_id = p
   and l.profile_id = auth.uid() and l.state = 'active') $$;
create function internal.actor_has_capability(c uuid, t uuid, cap text) returns boolean language sql stable as $$
  select c = '${club}'::uuid and ((auth.uid() = '${chair}'::uuid and cap in ('board.read','board.manage'))
   or (auth.uid() = '${boardMember}'::uuid and cap = 'board.read')) $$;
create function internal.actor_manages_club(c uuid) returns boolean language sql stable as $$ select false $$;
create function internal.actor_has_club_access(c uuid) returns boolean language sql stable as $$ select auth.uid() is not null $$;
create table internal.test_packages(club_id uuid primary key, access text);
insert into internal.test_packages values ('${club}','write');
create function internal.club_module_access(c uuid, k text) returns text language sql stable security definer as $$
  select coalesce((select access from internal.test_packages where club_id = c and k = 'module.economy'), 'none') $$;
-- Only what the travel migration adds for the package.
create function internal.board_economy_access(target_club_id uuid) returns text language sql stable security definer
 set search_path='' as $$ select internal.club_module_access(target_club_id,'module.economy') $$;
create function internal.require_board_economy(target_club_id uuid,edit boolean) returns void language plpgsql stable
 security definer set search_path='' as $$
declare access text:=internal.board_economy_access(target_club_id);
begin
 if access='none' or (edit and access<>'write') then
  raise insufficient_privilege using message=case when access='none' then 'package_missing' else 'package_read_only' end;
 end if;
end$$;
grant usage on schema api, internal, core, auth, audit, storage to authenticated, service_role;`);
await db.exec(`alter table core.assignments add column id uuid; create table core.profiles(id uuid primary key, display_name text);
insert into core.profiles values ('${chair}','Ordföranden'),('${boardMember}','');
create table core.capability_grants(assignment_id uuid, club_id uuid, capability text, scope_type text, scope_id uuid,
 starts_at timestamptz, ends_at timestamptz);`);
for (const m of ['20270502090000_contracts', '20270505090000_contract_files_storage_delete', '20270507090000_contract_reminders',
  '20270509090000_contract_versions_benefits']) await db.exec(read(`supabase/migrations/${m}.sql`));
await db.exec('begin');

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const rejects = async (fn, message, code) => {
  await db.exec('savepoint r');
  try { await assert.rejects(fn, e => e.message === message && (!code || e.code === code), message); } finally { await db.exec('rollback to r'); }
};
const day = n => new Date(Date.now() + n * 86400000).toISOString().slice(0, 10);
const c1 = id(100), c2 = id(101), c3 = id(102), ext = id(110), tpl = id(200);
const base = { club, contract: c1, revision: null, person: player, kind: 'player', title: 'Spelaravtal', team, role: 'Spelare',
  starts: day(-300), ends: day(30), kr: 2000, period: 'month', terms: 'Träna 4 ggr/vecka', body: 'Avtal', template: null,
  notes: 'Intern' };
const args = v => [v.club, v.contract, v.revision, v.person, v.kind, v.title, v.team, v.role, v.starts, v.ends, v.kr, v.period,
  v.terms, v.body, v.template, v.notes];
const save = (over = {}) => {
  const v = { ...base, benefits: [], reason: null, ...over };
  return one('select api.save_contract($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17::jsonb,$18) v',
    [...args(v), JSON.stringify(v.benefits), v.reason]);
};
// The save of app versions before benefits.
const saveOld = (over = {}) => one('select api.save_contract($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16) v',
  args({ ...base, ...over }));
const get = c => one('select api.get_contract($1) v', [c]);
const state = (c, rev, s, on = day(0)) => one('select api.set_contract_state($1,$2,$3,$4) v', [c, rev, s, on]);
const extend = (c, made) => one('select api.extend_contract($1,$2) v', [c, made]);

await db.exec('set role authenticated');
await as(chair);

// Benefits: trimmed, without blanks or duplicates.
let rev = (await save({ benefits: ['Fri utrustning', '  Gymkort ', 'gymkort', '', 'Resor  till   matcher'] })).revision;
let c = await get(c1);
assert.deepEqual(c.benefits, ['Fri utrustning', 'Gymkort', 'Resor till matcher']);
await rejects(() => save({ contract: c2, benefits: 'Gymkort' }), 'invalid_benefits');
await rejects(() => save({ contract: c2, benefits: [1] }), 'invalid_benefits');
await rejects(() => save({ contract: c2, benefits: ['x'.repeat(201)] }), 'invalid_benefits');
await rejects(() => save({ contract: c2, benefits: Array.from({ length: 41 }, (_, i) => `F${i}`) }), 'invalid_benefits');
await rejects(() => save({ contract: c2, reason: 'x'.repeat(501) }), 'invalid_input');

// The history starts with the creation, by the profile's name.
assert.deepEqual(c.versions.map(v => [v.action, v.by, v.changes]), [['created', 'Ordföranden', []]]);

// Draft saves are kept too; a save that changes nothing is not.
rev = (await save({ revision: rev, benefits: c.benefits, title: 'Spelaravtal 2027' })).revision;
rev = (await save({ revision: rev, benefits: c.benefits, title: 'Spelaravtal 2027' })).revision;
c = await get(c1);
assert.deepEqual(c.versions.map(v => v.action), ['changed', 'created']);
assert.deepEqual(c.versions[0].changes, [{ field: 'title', from: 'Spelaravtal', to: 'Spelaravtal 2027' }]);

// Signing, then a change with a reason: who, when, what and why.
rev = (await state(c1, rev, 'signed', day(-290))).revision;
rev = (await save({ revision: rev, title: 'Spelaravtal 2027', ends: day(40), kr: 2500,
  benefits: ['Fri utrustning', 'Gymkort', 'Resor till matcher', 'Mobiltelefon'], reason: ' Ny överenskommelse ' })).revision;
c = await get(c1);
assert.deepEqual(c.versions.map(v => v.action), ['changed', 'signed', 'changed', 'created']);
assert.deepEqual(c.versions[1].changes, [{ field: 'signed_on', from: null, to: day(-290) }]);
assert.equal(c.versions[0].reason, 'Ny överenskommelse');
assert.deepEqual(c.versions[0].changes, [
  { field: 'ends_on', from: day(30), to: day(40) },
  { field: 'compensation', from: { kr: 2000, period: 'month' }, to: { kr: 2500, period: 'month' } },
  { field: 'benefits', from: ['Fri utrustning', 'Gymkort', 'Resor till matcher'],
    to: ['Fri utrustning', 'Gymkort', 'Resor till matcher', 'Mobiltelefon'] }]);

// An old app version keeps the benefits; the text and notes show only as changed.
rev = (await saveOld({ revision: rev, title: 'Spelaravtal 2027', ends: day(40), kr: 2500, body: 'Nytt', notes: 'Hemligt' })).revision;
c = await get(c1);
assert.equal(c.benefits.length, 4);
assert.deepEqual(c.versions[0].changes, [{ field: 'body', from: null, to: null }, { field: 'notes', from: null, to: null }]);
assert.equal(c.versions[0].reason, null, 'the reason is not carried over');
assert.equal(JSON.stringify(c.versions).includes('Hemligt'), false);

// A name in the club wins over the profile's.
await db.exec(`reset role; insert into core.person_account_links values ('${club}','${leader}','${chair}','active');
 set role authenticated`);
assert.equal((await get(c1)).versions[0].by, 'Bo');

// Förläng: only a signed contract with an end date.
await save({ contract: c2, ends: null });
await rejects(() => extend(c2, ext), 'not_extendable');
await rejects(() => extend(c1, null), 'invalid_input');
await db.exec(`reset role; insert into core.contract_templates(id,club_id,kind,title,body) values ('${tpl}','${club}','player','Mall','{namn}');
 set role authenticated`);
let rev3 = (await save({ contract: c3, starts: '2025-01-01', ends: '2025-12-31', template: tpl, body: 'Ifylld 2025',
  benefits: ['Gymkort'] })).revision;
await rejects(() => extend(c3, ext), 'not_extendable');
rev3 = (await state(c3, rev3, 'signed', '2024-12-20')).revision;
assert.deepEqual(await extend(c3, ext), { id: ext, revision: 1 });
assert.deepEqual(await extend(c3, ext), { id: ext, revision: 1 }, 'sent again: the same draft');
await rejects(() => extend(c1, ext), 'stale_revision', 'PT409');
let made = await get(ext);
assert.deepEqual([made.state, made.starts_on, made.ends_on, made.extended_from, made.benefits, made.body, made.template_id,
  made.notes, made.compensation_kr], ['draft', '2026-01-01', '2026-12-31', c3, ['Gymkort'], '', tpl, '', 2000]);
assert.deepEqual(made.versions.map(v => v.action), ['extended']);
assert.deepEqual((await get(c3)).extensions, [{ id: ext, state: 'draft', starts_on: '2026-01-01', ends_on: '2026-12-31' }]);
// A text written by hand is kept; a part of a month runs as long.
await save({ contract: id(103), starts: '2026-03-15', ends: '2026-10-31', body: 'Egen text' });
await state(id(103), 1, 'signed', '2026-03-01');
made = await get((await extend(id(103), id(111))).id);
assert.deepEqual([made.starts_on, made.ends_on, made.body], ['2026-11-01', '2027-06-17', 'Egen text']);

// The board's reader sees the history but cannot extend.
await as(boardMember);
assert.equal((await get(c1)).versions.length, 5);
await rejects(() => extend(c3, id(112)), 'not_found');

// The person sees the benefits, not the history.
await as(playerLogin);
const mine = await one('select api.list_my_contracts($1) v', [club]);
assert.deepEqual(mine.find(x => x.id === c1).benefits, ['Fri utrustning', 'Gymkort', 'Resor till matcher', 'Mobiltelefon']);
assert.equal(mine.find(x => x.id === c1).versions, undefined);
await rejects(() => db.query('select * from core.contract_versions'), 'permission denied for table contract_versions');

// A signed extension: the old contract's end is no longer reminded of.
await db.exec('reset role'); await as('');
assert.equal(await one(`select internal.contract_reminder_body('${club}', true) v`), 'Ett kontrakt löper ut om 40 dagar.');
await db.exec(`insert into core.contracts(id,club_id,club_person_id,kind,title,starts_on,ends_on,state,extended_from,created_by,updated_by)
 values ('${id(120)}','${club}','${player}','player','Nästa','${day(41)}','${day(400)}','draft','${c1}','${chair}','${chair}')`);
assert.equal(await one(`select internal.contract_reminder_body('${club}', true) v`), 'Ett kontrakt löper ut om 40 dagar.',
  'a draft extension does not count');
await db.exec(`update core.contracts set state='signed' where id='${id(120)}'`);
assert.equal(await one(`select internal.contract_reminder_body('${club}', true) v`), null);
assert.equal(await one(`select count(*)::int v from core.contract_versions where contract_id='${id(120)}' and changed_by='${chair}'`), 2,
  'without a signed-in actor the editor is the one named');
await db.exec('rollback');
console.log('contract versions: ok');
