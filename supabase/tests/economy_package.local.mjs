// Styrelse & ekonomi in the module catalogue (decision package 14, PRD-04,
// 2026-12-04): the bookkeeping is read while the package is written or
// ended, changed only while it is written, and the team's Arbetsytor still
// list the coaching modules only.
// node supabase/tests/economy_package.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const treasurer = id(1), reader = id(2), club = id(10), team = id(20);
await db.exec(`create role anon; create role authenticated;
create schema internal; create schema api; create schema core; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.teams(id uuid primary key, club_id uuid); insert into core.teams values ('${team}','${club}');
create table core.club_entitlements(club_id uuid, entitlement_key text, access_mode text, expires_at timestamptz);
create function internal.actor_has_club_access(target uuid) returns boolean language sql stable as $$
  select auth.uid() in ('${treasurer}'::uuid, '${reader}'::uuid) and target = '${club}'::uuid $$;
create function internal.actor_has_capability(target_club uuid, target_team uuid, cap text) returns boolean language sql stable as $$
  select target_club = '${club}'::uuid and (auth.uid() = '${treasurer}'::uuid or (auth.uid() = '${reader}'::uuid and cap = 'economy.read')) $$;
create table core.profiles(id uuid primary key, display_name text);
create table core.economy_accounts(id uuid primary key, club_id uuid, team_id uuid, name text, currency text, state text);
create table core.economy_ledger_entries(id uuid primary key, club_id uuid, account_id uuid, amount_minor bigint, currency text,
  direction text, category text, state text, risk_level text, reason text, source_kind text, reversal_of uuid,
  created_at timestamptz default now(), posted_at timestamptz);
create table core.economy_entry_approvals(entry_id uuid, approver_profile_id uuid, decision text, decided_at timestamptz);
insert into core.economy_accounts values ('${id(30)}','${club}',null,'Klubbkassa','SEK','active');
grant usage on schema api, internal, core, auth to authenticated;`);
await db.exec(read('supabase/migrations/20261202090000_module_foundation.sql'));
// Only the parts before the home function: that one needs the whole club model.
const migration = read('supabase/migrations/20270514090000_economy_package_in_catalog.sql');
await db.exec(migration.slice(0, migration.indexOf('-- Home: the live version')));
const as = async (who, sql, params = []) => {
  await db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
  await db.exec('set role authenticated');
  try { return Object.values((await db.query(sql, params)).rows[0] ?? {})[0]; } finally { await db.exec('reset role'); }
};
const overview = who => as(who, 'select internal.get_economy_for_actor($1)', [club]);
const change = who => as(who, "select internal.require_economy_actor($1,'economy.post')", [club]);

// In the catalogue, closed, and for the club's office: not in a team's Arbetsytor.
const row = (await db.query("select title, beta_open, scope from core.module_catalog where key = 'module.economy'")).rows[0];
assert.deepEqual(row, { title: 'Styrelse & ekonomi', beta_open: false, scope: 'club' });
const modules = await as(treasurer, 'select api.get_team_modules($1)', [team]);
assert.deepEqual(modules.modules.map(m => m.key),
  ['module.match_workspace', 'module.team_development', 'module.training', 'module.player_development', 'webtool.tacticsboard_link']);

// Without the package nothing is read or changed.
await assert.rejects(overview(treasurer), /not_found/);
await assert.rejects(change(treasurer), /not_found/);

// Bought: read and changed, by those with the rights.
await db.query("insert into core.club_entitlements values ($1,'module.economy','write',null)", [club]);
assert.equal((await overview(treasurer)).access, 'write');
assert.equal((await overview(treasurer)).accounts.length, 1);
assert.equal(await change(treasurer), treasurer);
await assert.rejects(change(reader), /not_found/, 'rights still decide who changes');

// Ended: everything is still read (BED-05), nothing changed.
await db.exec("update core.club_entitlements set expires_at = now() - interval '1 day'");
const ended = await overview(reader);
assert.equal(ended.access, 'read_only');
assert.equal(ended.accounts[0].name, 'Klubbkassa', 'the bookkeeping is kept readable');
await assert.rejects(change(treasurer), /package_read_only/);

// Denied: as without the package.
await db.exec("update core.club_entitlements set access_mode = 'denied'");
await assert.rejects(overview(treasurer), /not_found/);
console.log('economy package: ok');
