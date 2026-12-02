// Kontrakt (2026-11-30): the club's contracts with players and leaders, in
// the package Styrelse & ekonomi.
// node supabase/tests/contracts.local.mjs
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
await db.exec(read('supabase/migrations/20270502090000_contracts.sql'));
await db.exec(read('supabase/migrations/20270505090000_contract_files_storage_delete.sql'));
await db.exec('begin');

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const asOwner = async sql => { await db.exec('reset role'); try { return (await db.query(sql)).rows; } finally { await db.exec('set role authenticated'); } };
const rejects = async (fn, message, code) => {
  await db.exec('savepoint r');
  try { await assert.rejects(fn, e => e.message === message && (!code || e.code === code), message); } finally { await db.exec('rollback to r'); }
};
const day = n => new Date(Date.now() + n * 86400000).toISOString().slice(0, 10);
const c1 = id(100), c2 = id(101), tpl = id(200);
const save = (over = {}) => {
  const v = { club, contract: c1, revision: null, person: player, kind: 'player', title: 'Spelaravtal 2027', team,
    role: 'Spelare', starts: day(-30), ends: day(30), kr: 2000, period: 'month', terms: 'Träna 4 ggr/vecka',
    body: 'Avtal mellan IF Test och Ada', template: null, notes: 'Intern: vill ha mer', ...over };
  return one('select api.save_contract($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16) v',
    [v.club, v.contract, v.revision, v.person, v.kind, v.title, v.team, v.role, v.starts, v.ends, v.kr, v.period,
     v.terms, v.body, v.template, v.notes]);
};
const list = () => one('select api.list_contracts($1) v', [club]);
const state = (c, rev, s, on = day(0)) => one('select api.set_contract_state($1,$2,$3,$4) v', [c, rev, s, on]);

await db.exec('set role authenticated');
await as(chair);
let data = await list();
assert.equal(data.can_edit, true);
assert.equal(data.club_name, 'IF Test');
assert.deepEqual(data.people.map(p => p.name), ['Ada', 'Bo']);
assert.deepEqual(data.teams.map(t => t.name), ['Herr A']);

// Templates.
assert.equal((await one("select api.save_contract_template($1,$2,null,'player','Spelaravtal','Mellan {klubb} och {namn}',false) v",
  [club, tpl])).revision, 1);
await rejects(() => one("select api.save_contract_template($1,$2,null,'coach','X','',false) v", [club, id(201)]), 'invalid_input');

// A contract: a create sent again updates its own.
assert.equal((await save({ template: tpl })).revision, 1);
assert.equal((await save({ template: tpl })).revision, 2);
await rejects(() => save({ title: 'igen' }), 'stale_revision', 'PT409');
await rejects(() => save({ contract: c2, ends: day(-60) }), 'invalid_dates');
await rejects(() => save({ contract: c2, kr: 100, period: null }), 'invalid_compensation');
await rejects(() => save({ contract: c2, person: outsider }), 'invalid_person');
data = await list();
assert.equal(data.contracts[0].status, 'draft');
assert.equal(data.contracts[0].body, undefined, 'the overview leaves out the text');
let full = await one('select api.get_contract($1) v', [c1]);
assert.equal(full.notes, 'Intern: vill ha mer');
assert.equal(full.team_name, 'Herr A');

// Signing, expiring, terminating.
await state(c1, 2, 'signed');
assert.equal((await list()).contracts[0].status, 'expiring', 'ends within 60 days');
await rejects(() => state(c1, 3, 'signed'), 'invalid_state');
await rejects(() => one('select api.delete_contract($1,3) v', [c1]), 'not_draft');
await rejects(() => save({ revision: 3, person: id(51) }), 'person_locked');
await save({ contract: c2, person: leader, kind: 'leader', title: 'Ledaravtal', role: 'Huvudtränare', starts: day(10),
  ends: null, kr: null, period: null });
await state(c2, 1, 'signed');
data = await list();
assert.deepEqual(Object.fromEntries(data.contracts.map(c => [c.name, c.status])), { Ada: 'expiring', Bo: 'upcoming' });

// Files: staged, uploaded under RLS, finalized; the person reads signed ones.
const f1 = id(300), f2 = id(301);
let staged = await one("select api.stage_contract_file($1,$2,'signed','avtal.pdf','application/pdf',100) v", [c1, f1]);
assert.equal(staged.object_key, `${club}/${c1}/${f1}`);
await rejects(() => one("select api.finalize_contract_file($1) v", [f1]), 'upload_missing');
await db.query("insert into storage.objects(bucket_id,name,owner_id,metadata) values ('contract-files',$1,$2,'{\"size\":100}')",
  [staged.object_key, chair]);
await one("select api.finalize_contract_file($1) v", [f1]);
staged = await one("select api.stage_contract_file($1,$2,'attachment','bilaga.png','image/png',50) v", [c1, f2]);
await db.query("insert into storage.objects(bucket_id,name,owner_id,metadata) values ('contract-files',$1,$2,'{\"size\":50}')",
  [staged.object_key, chair]);
await one("select api.finalize_contract_file($1) v", [f2]);
await rejects(() => db.query("insert into storage.objects(bucket_id,name,owner_id,metadata) values ('contract-files',$1,$2,'{}')",
  [`${club}/${c1}/${id(399)}`, chair]), 'new row violates row-level security policy for table "objects"');
assert.equal((await list()).contracts.find(c => c.id === c1).has_signed_file, true);

// The person: own, not drafts, no notes, generated and signed files only.
await as(playerLogin);
await rejects(() => list(), 'not_found');
await rejects(() => one('select api.get_contract($1) v', [c1]), 'not_found');
let mine = await one('select api.list_my_contracts($1) v', [club]);
assert.equal(mine.length, 1);
assert.equal(mine[0].notes, null);
assert.equal(mine[0].terms, 'Träna 4 ggr/vecka');
assert.deepEqual(mine[0].files.map(f => f.kind), ['signed']);
assert.equal((await db.query("select name from storage.objects")).rows.length, 1, 'only the signed file is readable');
await rejects(() => one("select api.stage_contract_file($1,$2,'signed','x.pdf','application/pdf',1) v", [c1, id(302)]), 'not_found');

// A board member reads but does not write.
await as(boardMember);
data = await list();
assert.equal(data.can_edit, false);
assert.equal(data.contracts.length, 2);
await rejects(() => save({ contract: id(102) }), 'not_found');
assert.equal((await db.query("select name from storage.objects")).rows.length, 2);
await as(stranger);
await rejects(() => list(), 'not_found');
assert.equal((await db.query("select name from storage.objects")).rows.length, 0);
await rejects(() => db.query('select * from core.contracts'), 'permission denied for table contracts');

// The package: read only after it ended, nothing without it.
await as(chair);
await asOwner(`update internal.test_packages set access='read_only'`);
assert.equal((await list()).can_edit, false);
await rejects(() => save({ contract: id(103) }), 'package_read_only');
await asOwner(`update internal.test_packages set access=null`);
await rejects(() => list(), 'package_missing');
await as(playerLogin);
await rejects(() => one('select api.list_my_contracts($1) v', [club]), 'package_missing');
assert.equal((await db.query("select name from storage.objects")).rows.length, 0);
await asOwner(`update internal.test_packages set access='write'`);
await as(chair);

// Terminating, deleting a draft, deleting a file.
await state(c1, 3, 'terminated', day(0));
assert.equal((await list()).contracts.find(c => c.id === c1).status, 'terminated');
await rejects(() => save({ revision: 4 }), 'contract_terminated');
assert.equal(await one('select api.delete_contract_file($1) v', [f2]), `${club}/${c1}/${f2}`);
await as(boardMember);
assert.equal((await db.query('delete from storage.objects where name=$1 returning name', [`${club}/${c1}/${f2}`])).rows.length, 0, 'a reader does not remove it');
await as(chair);
// The row is gone; the editor still removes the object (a delete needs the select policy too).
assert.equal((await db.query('delete from storage.objects where name=$1 returning name', [`${club}/${c1}/${f2}`])).rows.length, 1, 'the deleted file object is removed');
const draft = id(104);
await save({ contract: draft, title: 'Utkast' });
assert.deepEqual(await one('select api.delete_contract($1,1) v', [draft]), { object_keys: [] });

// Erasure removes drafts and keeps signed contracts.
await save({ contract: id(105), person: leader, title: 'Utkast Bo' });
await asOwner(`update core.club_people set provenance='anonymized' where id='${leader}'`);
const left = await asOwner(`select state from core.contracts where club_person_id='${leader}'`);
assert.deepEqual(left.map(r => r.state), ['signed']);
await db.exec('rollback');
console.log('contracts: ok');
