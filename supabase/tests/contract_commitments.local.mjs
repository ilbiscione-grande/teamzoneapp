// Kontrakt → Ekonomi (2026-12-02): what the signed contracts commit the club
// to, month by month for a year.
// node supabase/tests/contract_commitments.local.mjs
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

await db.exec(read('supabase/migrations/20270508090000_contract_commitments.sql'));
await db.exec('begin');
const insert = (n, over) => {
  const v = { club, person: player, kind: 'player', starts: '2027-01-01', ends: null, kr: 1000, period: 'month',
    state: 'signed', terminated: null, ...over };
  return db.query(`insert into core.contracts(id,club_id,club_person_id,kind,title,starts_on,ends_on,compensation_kr,
    compensation_period,state,terminated_on,created_by,updated_by) values ($1,$2,$3,$4,'Avtal',$5,$6,$7,$8,$9,$10,$11,$11)`,
    [id(n), v.club, v.person, v.kind, v.starts, v.ends, v.kr, v.period, v.state, v.terminated, chair]);
};
await insert(100, { starts: '2027-03-15', ends: '2027-06-10' });
await insert(101, { kind: 'leader', person: leader, kr: 12000, period: 'year', starts: '2026-01-01' });
await insert(102, { kr: 9000, period: 'season', starts: '2027-04-01', ends: '2027-09-30' });
await insert(103, { kind: 'other', kr: 5000, period: 'once', starts: '2027-02-10', ends: '2027-12-31' });
await insert(104, { kr: 500, period: 'match', ends: '2027-12-31' });
await insert(105, { kr: 9999, state: 'draft' });
await insert(106, { kr: 2000, ends: '2027-12-31', state: 'terminated', terminated: '2027-02-15' });
await insert(107, { club: otherClub, person: outsider, kr: 7777 });
await insert(108, { kr: null, period: null });
await db.exec('set role authenticated');
const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const sums = year => db.query('select api.contract_commitments($1,$2) v', [club, year]).then(r => r.rows[0].v);
const rejects = async (fn, message) => {
  await db.exec('savepoint r');
  try { await assert.rejects(fn, e => e.message === message, message); } finally { await db.exec('rollback to r'); }
};

// The board's sums for 2027, month by month and per kind.
await as(chair);
let data = await sums(2027);
assert.deepEqual(data.months.map(m => m.total), [3000, 8000, 2000, 3500, 3500, 3500, 2500, 2500, 2500, 1000, 1000, 1000]);
assert.deepEqual(data.months[1], { month: 2, total: 8000, player: 2000, leader: 1000, other: 5000 });
assert.equal(data.total, 34000);
assert.deepEqual(data.by_kind, { player: 17000, leader: 12000, other: 5000 });
assert.equal(data.contracts, 6);
assert.deepEqual(data.per_match, [{ kr: 500, count: 1 }]);

// The next year: only the leader without an end date runs on.
data = await sums(2028);
assert.equal(data.total, 12000);
assert.deepEqual(data.per_match, []);

// A board member reads; the person, a stranger and a club without the
// package do not.
await as(boardMember);
assert.equal((await sums(2027)).total, 34000);
await as(playerLogin);
await rejects(() => sums(2027), 'not_found');
await as(stranger);
await rejects(() => sums(2027), 'not_found');
await as(chair);
await rejects(() => sums(1999), 'invalid_year');
await db.exec('reset role');
await db.exec(`update internal.test_packages set access='read_only'`);
await db.exec('set role authenticated');
assert.equal((await sums(2027)).total, 34000, 'read after the package ended');
await db.exec('reset role');
await db.exec(`update internal.test_packages set access=null`);
await db.exec('set role authenticated');
await rejects(() => sums(2027), 'package_missing');
await rejects(() => db.query('select internal.require_contracts($1,false)', [club]), 'permission denied for function require_contracts');
await db.exec('rollback');
console.log('contract commitments: ok');
