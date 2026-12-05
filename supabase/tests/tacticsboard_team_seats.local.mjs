// Decision package 14, PRD-06 (2026-12-05): Tacticsboard team seats. The
// club has seats (support's plus paid ones), the club admin gives teams a
// seat, and every active leader in a seated team has Tacticsboard. Players,
// guardians and club roles do not; the first seated teams keep their seats
// when the club has fewer.
// node supabase/tests/tacticsboard_team_seats.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = (k, n) => `${k}0000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const club = id(1, 1), other = id(1, 2);
const teamA = id(2, 1), teamB = id(2, 2), teamC = id(2, 3), otherTeam = id(2, 4);
const A = id('a', 1);                     // club admin, no team role
const L = id('a', 2), L2 = id('a', 3);    // leaders in team A and team B
const P = id('a', 4), G = id('a', 5);     // player and guardian in team A
const X = id('a', 6);                     // leader in another club's team
const SUP = id('a', 7);                   // support admin
const SUB = id('a', 8);                   // leader in team A with a subscription of their own

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema auth; create schema audit;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.profiles(id uuid primary key);
create table core.clubs(id uuid primary key,name text,status text default 'active');
create table core.teams(id uuid primary key,club_id uuid,name text,status text default 'active');
create table core.assignments(club_id uuid,club_person_id uuid,team_id uuid,role_package text,
  state text default 'active',starts_at timestamptz default now()-interval '1 day',ends_at timestamptz);
create table core.person_account_links(club_id uuid,club_person_id uuid,profile_id uuid,state text default 'active');
create table core.club_entitlements(club_id uuid,entitlement_key text,access_mode text,quantity integer,expires_at timestamptz);
create table core.module_catalog(key text primary key,title text,description text,beta_open boolean,sort integer,scope text);
create table core.personal_billing_accounts(profile_id uuid primary key);
create table core.grants(profile uuid,club_id uuid,capability text);
create table core.support_admins(profile uuid);
create table core.paying(profile uuid);
create table audit.command_events(id bigserial,actor_profile_id uuid,club_id uuid,command_type text,
  aggregate_type text,aggregate_id uuid,reason text,metadata jsonb);
create function internal.actor_has_capability(c uuid,t uuid,cap text) returns boolean language sql stable as
 $$select exists(select 1 from core.grants g where g.profile=auth.uid() and g.club_id=c and g.capability=cap)$$;
create function internal.actor_is_support_admin() returns boolean language sql stable as
 $$select exists(select 1 from core.support_admins where profile=auth.uid())$$;
create function internal.actor_has_club_access(c uuid) returns boolean language sql stable as $$select true$$;
create function internal.billing_actor_is_person() returns boolean language sql stable as $$select auth.uid() is not null$$;
create function internal.club_module_access(c uuid,k text) returns text language sql stable as $$select 'write'::text$$;
create function internal.module_allows_read(c uuid,k text) returns boolean language sql stable as $$select false$$;
create function internal.module_areas() returns table(area text,module_key text,tacticsboard boolean) language sql stable as
 $$values ('lineup','module.match_workspace',true),('match_followup','module.match_workspace',false)$$;
-- A subscription of one's own, as the real status says it.
create function internal.personal_entitlement_status(p uuid,k text) returns jsonb language sql stable as
 $$select jsonb_build_object('entitlement',k,'trial_available',true,
   'access_mode',case when exists(select 1 from core.paying where profile=p) then 'write' else 'denied' end,
   'source',case when exists(select 1 from core.paying where profile=p) then 'subscription' else 'none' end)$$;
create function internal.actor_has_tacticsboard() returns boolean language sql stable as $$select false$$;
create function internal.get_my_tacticsboard_access_for_actor() returns jsonb language sql as $$select null::jsonb$$;
create function api.get_my_tacticsboard_access() returns jsonb language sql as $$select internal.get_my_tacticsboard_access_for_actor()$$;
-- The old forms, with the texts the migration patches.
create function internal.start_tacticsboard_trial_for_actor()
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  return internal.personal_entitlement_status(auth.uid(), 'webtool.tacticsboard');
end;
$$;
create function internal.get_team_modules_for_actor(target_team_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  club uuid;
  linked boolean;
begin
  select team.club_id into club from core.teams team where team.id = target_team_id;
  linked := internal.club_module_access(club, 'webtool.tacticsboard_link') = 'write';
  return jsonb_build_object(
    'modules', coalesce((
      select jsonb_agg(jsonb_build_object(
        'key', catalog.key, 'access', internal.club_module_access(club, catalog.key)
      ) order by catalog.sort)
      from core.module_catalog catalog where catalog.scope = 'team'), '[]'::jsonb),
    'levels', (
      select jsonb_object_agg(areas.area, case
        when areas.tacticsboard and linked then 'tacticsboard'
        when internal.module_allows_read(club, areas.module_key) then 'module'
        else 'base' end)
      from internal.module_areas() areas)
  );
end;
$$;
`);
const q = (sql, params = []) => db.query(sql, params);
for (const who of [A, L, L2, P, G, X, SUP, SUB]) await q('insert into core.profiles values($1)', [who]);
await q("insert into core.clubs values($1,'IF Klubben'),($2,'Andra klubben')", [club, other]);
await q("insert into core.teams values($1,$4,'Lag A'),($2,$4,'Lag B'),($3,$4,'Lag C'),($5,$6,'Annat lag')",
  [teamA, teamB, teamC, club, otherTeam, other]);
await q("insert into core.module_catalog values('webtool.tacticsboard_link','Tacticsboard i TeamZone','',false,90,'team')");
// A person in a role: their club person, the link to their account and the assignment.
let person = 0;
const role = async (who, clubId, team, rolePackage) => {
  const cp = id('c', ++person);
  await q('insert into core.person_account_links values($1,$2,$3)', [clubId, cp, who]);
  await q('insert into core.assignments(club_id,club_person_id,team_id,role_package) values($1,$2,$3,$4)', [clubId, cp, team, rolePackage]);
  return cp;
};
await role(L, club, teamA, 'leader');
await role(L2, club, teamB, 'leader');
await role(P, club, teamA, 'player');
await role(G, club, teamA, 'guardian');
await role(A, club, null, 'club_functionary');
await role(X, other, otherTeam, 'leader');
await role(SUB, club, teamA, 'leader');
await q("insert into core.grants values($1,$2,'club.admin')", [A, club]);
await q("insert into core.grants values($1,$2,'club.admin')", [X, other]);
await q('insert into core.support_admins values($1)', [SUP]);
await q('insert into core.paying values($1)', [SUB]);

await db.exec(read('supabase/migrations/20270523090000_tacticsboard_team_seats.sql').replace("notify pgrst, 'reload schema';", ''));

const as = who => q("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const v = async (who, sql, params = []) => { await as(who); return (await q(sql, params)).rows[0]?.v; };
const has = who => v(who, 'select internal.actor_has_tacticsboard() v');
const access = who => v(who, 'select api.get_my_tacticsboard_access() v');
const seat = (who, team, on) => v(who, 'select api.set_team_tacticsboard_seat($1,$2) v', [team, on]);
const setSeats = (who, clubId, n, reason = 'Betaklubb') =>
  v(who, 'select api.support_set_tacticsboard_seats($1,$2,$3) v', [clubId, n, reason]);

// No seats: nobody has Tacticsboard through the club, and no seat can be given.
assert.equal(await has(L), false);
assert.equal((await access(L)).source, 'none');
await assert.rejects(seat(A, teamA, true), /no_free_seat/);

// Only support sets the number, with a reason.
await assert.rejects(setSeats(A, club, 2), /not_found/);
await assert.rejects(setSeats(SUP, club, 2, 'x'), /reason_required/);
await assert.rejects(setSeats(SUP, club, 501), /invalid_seat_count/);
assert.equal((await setSeats(SUP, club, 2)).seats, 2);
assert.equal(await v(SUP, "select count(*)::int v from audit.command_events where command_type='support.tacticsboard_seats_set'"), 1);

// Only the club's admin gives a seat; a leader or another club's admin cannot.
await assert.rejects(seat(L, teamA, true), /not_found/);
await assert.rejects(seat(X, teamA, true), /not_found/);
const view = await seat(A, teamA, true);
assert.equal(view.teams.find(t => t.team_id === teamA).active, true);
await seat(A, teamB, true);
await assert.rejects(seat(A, teamC, true), /no_free_seat/);
// Giving a seat twice changes nothing.
assert.equal((await seat(A, teamA, true)).teams.filter(t => t.assigned).length, 2);

// Every active leader of a seated team has it; players, guardians and the
// club admin without a team role do not; another club's leader neither.
assert.equal(await has(L), true);
assert.equal(await has(L2), true);
for (const who of [P, G, A, X]) assert.equal(await has(who), false);
const mine = await access(L);
assert.equal(mine.source, 'team');
assert.equal(mine.access_mode, 'write');
assert.deepEqual(mine.team_seats.map(t => t.team_name), ['Lag A']);
// A subscriber keeps 'subscription' and is told which team also gives it.
const paying = await access(SUB);
assert.equal(paying.source, 'subscription');
assert.deepEqual(paying.team_seats.map(t => t.team_name), ['Lag A']);
// The trial's answer says the same.
assert.equal((await v(L, 'select internal.start_tacticsboard_trial_for_actor() v')).source, 'team');

// The team's areas show Tacticsboard, and its module says write.
const modules = await v(L, 'select internal.get_team_modules_for_actor($1) v', [teamA]);
assert.equal(modules.levels.lineup, 'tacticsboard');
assert.equal(modules.modules[0].access, 'write');
assert.equal((await v(L, 'select internal.get_team_modules_for_actor($1) v', [teamC])).levels.lineup, 'base');

// A leader who left the team loses it.
await q("update core.assignments set ends_at=now() where team_id=$1 and role_package='leader' and club_person_id=(select club_person_id from core.person_account_links where profile_id=$2)", [teamB, L2]);
assert.equal(await has(L2), false);

// Fewer seats: the team seated first keeps its seat, the other waits.
await setSeats(SUP, club, 1);
let seats = await v(A, 'select api.get_club_tacticsboard_seats($1) v', [club]);
assert.equal(seats.teams.find(t => t.team_id === teamA).active, true);
assert.equal(seats.teams.find(t => t.team_id === teamB).active, false);
assert.equal(seats.teams.find(t => t.team_id === teamB).assigned, true);
// Paid seats add to support's.
await q("insert into core.club_entitlements values($1,'webtool.tacticsboard_link','write',1,null)", [club]);
seats = await v(A, 'select api.get_club_tacticsboard_seats($1) v', [club]);
assert.equal(seats.seats, 2);
assert.equal(seats.teams.find(t => t.team_id === teamB).active, true);
await q('delete from core.club_entitlements');

// Removing a seat takes it away at once, and it is logged.
await seat(A, teamA, false);
assert.equal(await has(L), false);
assert.equal(await v(A, "select count(*)::int v from audit.command_events where command_type='tacticsboard.team_seat.removed.v1'"), 1);

// The soft limit: more than 6 leaders marks the team, nobody loses access.
// Team B still holds the one seat: none is free until the club has two.
await assert.rejects(seat(A, teamA, true), /no_free_seat/);
await setSeats(SUP, club, 2);
await seat(A, teamA, true);
for (let n = 0; n < 6; n++) await role(id('b', n + 1), club, teamA, 'leader');
seats = await v(A, 'select api.get_club_tacticsboard_seats($1) v', [club]);
const a = seats.teams.find(t => t.team_id === teamA);
assert.equal(a.leaders, 8);
assert.equal(a.over_limit, true);
assert.equal(await has(L), true);
const list = await v(SUP, 'select api.support_list_tacticsboard_seats() v');
assert.deepEqual(list[0].over_limit.map(t => t.name), ['Lag A']);
await assert.rejects(v(A, 'select api.support_list_tacticsboard_seats() v'), /not_found/);

// Another club's admin cannot read the seats.
await assert.rejects(v(X, 'select api.get_club_tacticsboard_seats($1) v', [club]), /not_found/);
console.log('tacticsboard team seats: ok');
