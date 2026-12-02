// Kontrakt (2026-12-02): contracts with minors, signed and read by guardians.
// node supabase/tests/contract_minors.local.mjs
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
const guardianLogin = id(5), guardian = id(53), adult = id(54), unknown = id(55);
const ago = years => { const d = new Date(); d.setUTCFullYear(d.getUTCFullYear() - years); return d.toISOString().slice(0, 10); };
await db.exec(`alter table core.assignments add column id uuid;
alter table core.club_people add column birth_date date, add column birth_year smallint;
create table core.profiles(id uuid primary key, display_name text);
create table core.capability_grants(assignment_id uuid, club_id uuid, capability text, scope_type text, scope_id uuid,
 starts_at timestamptz, ends_at timestamptz);
insert into core.club_people(id,club_id,display_name) values ('${guardian}','${club}','Gun'),('${adult}','${club}','Vuxen'),
 ('${unknown}','${club}','Okänd');
update core.club_people set birth_date='${ago(16)}' where id='${player}';
update core.club_people set birth_year=extract(year from now())::int-18 where id='${leader}';
update core.club_people set birth_date='${ago(30)}' where id='${adult}';
insert into core.person_account_links values ('${club}','${guardian}','${guardianLogin}','active');
create table core.guardian_relations(id uuid primary key default gen_random_uuid(), club_id uuid, guardian_person_id uuid,
 child_person_id uuid, kind text, state text, starts_at timestamptz default now() - interval '1 year', ends_at timestamptz);
insert into core.guardian_relations(club_id,guardian_person_id,child_person_id,kind,state)
 values ('${club}','${guardian}','${player}','guardian','active');
create function internal.club_person_guardian_names(c uuid, p uuid) returns jsonb language sql stable security definer as $$
 select coalesce(jsonb_agg(g.display_name order by g.display_name),'[]'::jsonb) from core.guardian_relations r
 join core.club_people g on g.id=r.guardian_person_id where r.club_id=c and r.child_person_id=p and r.state='active' $$;`);
for (const m of ['20270502090000_contracts', '20270505090000_contract_files_storage_delete', '20270507090000_contract_reminders',
  '20270509090000_contract_versions_benefits', '20270510090000_contract_minors']) await db.exec(read(`supabase/migrations/${m}.sql`));
await db.exec('begin');

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const rejects = async (fn, message, code) => {
  await db.exec('savepoint r');
  try { await assert.rejects(fn, e => e.message === message && (!code || e.code === code), message); } finally { await db.exec('rollback to r'); }
};
const day = n => new Date(Date.now() + n * 86400000).toISOString().slice(0, 10);
const save = (contract, person, kind = 'player') => one(
  'select api.save_contract($1,$2,null,$3,$4,$5,null,$6,$7,$8,null,null,$9,$10,null,$11,$12::jsonb,null) v',
  [club, contract, person, kind, 'Avtal', '', day(-30), day(300), 'Villkor', 'Text', 'Hemligt', '["Gymkort"]']);
const get = c => one('select api.get_contract($1) v', [c]);
const sign = (c, rev, guardianSigned) => one('select api.set_contract_state($1,$2,$3,$4,$5) v', [c, rev, 'signed', day(-20), guardianSigned]);
const signOld = (c, rev) => one('select api.set_contract_state($1,$2,$3,$4) v', [c, rev, 'signed', day(-20)]);
const toDraft = (c, rev) => one("select api.set_contract_state($1,$2,'draft',null,false) v", [c, rev]);
const mine = () => one('select api.list_my_contracts($1) v', [club]);
const canRead = key => one("select internal.actor_can_read_contract_object('contract-files',$1) v", [key]);
const [c1, c2, c3, c4, c5] = [id(100), id(101), id(102), id(103), id(104)];

await db.exec('set role authenticated');
await as(chair);
await save(c1, player);
await save(c2, leader, 'leader');
await save(c3, adult);
await save(c4, unknown);

// Who is a minor the day the contract starts; the board sees the guardians.
const list = await one('select api.list_contracts($1) v', [club]);
assert.deepEqual(Object.fromEntries(list.contracts.map(c => [c.name, c.minor])),
  { Ada: true, Bo: true, Vuxen: false, Okänd: null });
let c = await get(c1);
assert.deepEqual([c.minor, c.guardian_signed, c.guardians], [true, false, ['Gun']]);
assert.deepEqual((await get(c3)).guardians, []);

// A minor's contract is signed only with the guardian's signature.
await rejects(() => sign(c1, 1, false), 'guardian_signature_missing');
await rejects(() => signOld(c1, 1), 'guardian_signature_missing');
await rejects(() => sign(c2, 1, null), 'guardian_signature_missing', undefined);
let rev = (await sign(c1, 1, true)).revision;
c = await get(c1);
assert.deepEqual([c.state, c.guardian_signed], ['signed', true]);
assert.deepEqual(c.versions[0].changes.map(x => x.field), ['signed_on', 'guardian_signed']);
// Back to draft clears it; reactivating a terminated one keeps it.
rev = (await toDraft(c1, rev)).revision;
assert.equal((await get(c1)).guardian_signed, false);
rev = (await sign(c1, rev, true)).revision;
rev = (await one("select api.set_contract_state($1,$2,'terminated',$3,false) v", [c1, rev, day(-1)])).revision;
rev = (await one("select api.set_contract_state($1,$2,'signed',$3,false) v", [c1, rev, day(0)])).revision;
assert.equal((await get(c1)).guardian_signed, true);
// Adults and unknown ages sign as before, also from old app versions.
await signOld(c3, 1);
await sign(c4, 1, false);
assert.equal((await get(c3)).guardian_signed, false);

// Files: a generated PDF and an attachment on the child's contract.
await db.exec('reset role');
await db.exec(`insert into core.contract_files(id,club_id,contract_id,object_key,kind,original_name,mime_type,size_bytes,state,created_by)
 values ('${id(300)}','${club}','${c1}','${club}/${c1}/pdf','generated','a.pdf','application/pdf',10,'active','${chair}'),
 ('${id(301)}','${club}','${c1}','${club}/${c1}/bilaga','attachment','b.pdf','application/pdf',10,'active','${chair}')`);
await save(c5, player); // a draft for the child
await db.exec('set role authenticated');

// The guardian reads the child's contract as the child does.
await as(guardianLogin);
let seen = await mine();
assert.deepEqual(seen.map(x => [x.id, x.for_child]), [[c1, true]]);
assert.deepEqual([seen[0].notes, seen[0].guardians, seen[0].versions, seen[0].benefits, seen[0].files.map(f => f.kind)],
  [null, null, undefined, ['Gymkort'], ['generated']]);
assert.equal(await canRead(`${club}/${c1}/pdf`), true);
assert.equal(await canRead(`${club}/${c1}/bilaga`), false);
await rejects(() => get(c1), 'not_found');

// The child sees it as their own.
await as(playerLogin);
assert.deepEqual((await mine()).map(x => [x.id, x.for_child]), [[c1, false]]);

// Not once the child is 18, nor after the relation ended.
await db.exec('reset role');
await db.exec(`update core.club_people set birth_date='${ago(18)}' where id='${player}'`);
await db.exec('set role authenticated');
await as(guardianLogin);
assert.deepEqual(await mine(), []);
assert.equal(await canRead(`${club}/${c1}/pdf`), false);
await db.exec('reset role');
await db.exec(`update core.club_people set birth_date='${ago(16)}' where id='${player}';
 update core.guardian_relations set ends_at=now() - interval '1 day'`);
await db.exec('set role authenticated');
assert.deepEqual(await mine(), []);
// A birth year alone shows the guardian nothing in the year the child turns 18.
await db.exec(`reset role; update core.guardian_relations set ends_at=null;
 update core.club_people set birth_date=null, birth_year=extract(year from now())::int-18 where id='${player}'; set role authenticated`);
assert.deepEqual(await mine(), []);
await db.exec(`reset role; update core.club_people set birth_year=extract(year from now())::int-17 where id='${player}'; set role authenticated`);
assert.equal((await mine()).length, 1);

// Others see nothing.
await as(stranger);
assert.deepEqual(await mine(), []);
await db.exec('rollback');
console.log('contract minors: ok');
