// Live Analysis 2.0, step 4b (2026-12-07): importing, listing, exporting
// and retiring content packages. Team packages by the head coach
// (match.plan), club packages by club.admin, global by support admins;
// the server's checks; a new version retires the old, never changes it.
// node supabase/tests/analysis_content_import.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const segment = (text, from, to) => {
  const a = text.indexOf(from), b = text.indexOf(to, a);
  if (a < 0 || b < 0) throw new Error('segment ' + from);
  return text.slice(a, b);
};
const db = new PGlite();
const id = (k, n) => `${k}0000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const club = id(1, 1), team = id(2, 1), otherClub = id(1, 2), otherTeam = id(2, 2);
const match = id(3, 1), otherMatch = id(3, 2), training = id(3, 3);
// Head coach (plan + analysis by backfill), analyst (analysis only), team
// manager (live only), player, a leader in another club.
const H = id('a', 1), X = id('a', 2), M = id('a', 3), P = id('a', 4), O = id('a', 5);

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema auth; create schema audit; create schema realtime;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table realtime.messages(extension text,topic text);
create function realtime.topic() returns text language sql stable as $$select current_setting('realtime.topic',true)$$;
create table realtime.sent(payload jsonb,event text,topic text,private boolean);
create function realtime.send(payload jsonb,event text,topic text,private boolean) returns void language sql as
 $$insert into realtime.sent values(payload,event,topic,private)$$;
create table core.clubs(id uuid primary key);
create table core.teams(id uuid primary key,club_id uuid);
create table core.profiles(id uuid primary key,display_name text not null default '');
create table core.events(id uuid primary key,club_id uuid,owning_team_id uuid,event_type text,state text default 'scheduled',
 archived_at timestamptz,starts_at timestamptz default '2026-12-06T17:00:00Z',opponent_name text default 'IK Rival',unique(id,club_id,owning_team_id));
create table core.event_teams(event_id uuid,club_id uuid,team_id uuid,relation text,capabilities text[] default '{}');
create table core.person_account_links(club_id uuid,club_person_id uuid,profile_id uuid,state text default 'active');
create table core.assignments(id uuid primary key default gen_random_uuid(),club_id uuid,team_id uuid,club_person_id uuid,
 role_package text,state text default 'active',ends_at timestamptz);
create table core.capability_grants(id uuid primary key default gen_random_uuid(),club_id uuid,assignment_id uuid,capability text,
 scope_type text,scope_id uuid,starts_at timestamptz default now(),ends_at timestamptz,created_by uuid,revision bigint default 1,
 unique(assignment_id,capability,scope_type,scope_id));
create table core.module_access(key text,access text);
create function internal.module_allows_read(c uuid,k text) returns boolean language sql stable as
 $$select coalesce((select access from core.module_access where key=k),'none') in ('write','read_only')$$;
create function internal.module_allows_write(c uuid,k text) returns boolean language sql stable as
 $$select coalesce((select access from core.module_access where key=k),'none')='write'$$;
create function internal.actor_has_capability(c uuid,t uuid,cap text) returns boolean language sql stable as
 $$select exists(select 1 from core.person_account_links l join core.assignments a on a.club_person_id=l.club_person_id and a.state='active'
  join core.capability_grants g on g.assignment_id=a.id and g.capability=cap and g.starts_at<=now() and (g.ends_at is null or g.ends_at>now())
  where l.profile_id=auth.uid() and ((g.scope_type='team' and g.scope_id=t) or (g.scope_type='club' and g.scope_id=c)))$$;
`);
await db.exec(segment(read('supabase/migrations/20260929160000_team_leader_permissions.sql'),
  'create function internal.actor_has_event_capability(', '-- Callups and attendance'));

// People and their rights before the migration.
const leader = async (profile, n, clubId, teamId, caps, ended = []) => {
  const person = id(4, n);
  await db.query('insert into core.profiles values($1,$2)', [profile, 'Ledare ' + n]);
  await db.query('insert into core.person_account_links(club_id,club_person_id,profile_id) values($1,$2,$3)', [clubId, person, profile]);
  const a = (await db.query(`insert into core.assignments(club_id,team_id,club_person_id,role_package) values($1,$2,$3,'leader') returning id`,
    [clubId, teamId, person])).rows[0].id;
  for (const cap of caps) await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id) values($1,$2,$3,'team',$4)`,
    [clubId, a, cap, teamId]);
  for (const cap of ended) await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at,ends_at)
    values($1,$2,$3,'team',$4,now()-interval '2 days',now()-interval '1 day')`, [clubId, a, cap, teamId]);
  return a;
};
await db.query('insert into core.clubs values($1),($2)', [club, otherClub]);
await db.query('insert into core.teams values($1,$2),($3,$4)', [team, club, otherTeam, otherClub]);
await leader(H, 1, club, team, ['match.plan', 'match.live']);
await leader(X, 2, club, team, []);
await leader(M, 3, club, team, ['match.live']);
const pa = await leader(P, 4, club, team, [], ['match.plan']); // an ended right brings nothing
await leader(O, 5, otherClub, otherTeam, ['match.plan']);
await db.query(`insert into core.events(id,club_id,owning_team_id,event_type) values($1,$2,$3,'match'),($4,$5,$6,'match'),($7,$2,$3,'training')`,
  [match, club, team, otherMatch, otherClub, otherTeam, training]);
await db.query(`insert into core.event_teams values($1,$2,$3,'primary'),($4,$5,$6,'primary'),($7,$2,$3,'primary')`,
  [match, club, team, otherMatch, otherClub, otherTeam, training]);
await db.exec(`insert into core.module_access values('module.match_workspace','write')`);

await db.exec(read('supabase/migrations/20270521090000_match_live_analysis.sql'));
await db.exec(read('supabase/migrations/20270524090000_club_analysis_responses.sql'));
await db.exec(read('supabase/migrations/20270526090000_live_analysis_2_items.sql'));
await db.exec(read('supabase/migrations/20270527090000_tactical_experiences.sql'));

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const call = async (who, sql, params) => { await as(who); return (await db.query(sql, params)).rows[0]?.v; };
const caps = async profile => (await db.query(`select array_agg(g.capability order by g.capability) v from core.capability_grants g
  join core.assignments a on a.id=g.assignment_id join core.person_account_links l on l.club_person_id=a.club_person_id
  where l.profile_id=$1 and (g.ends_at is null or g.ends_at>now())`, [profile])).rows[0].v ?? [];

// Backfill: match.plan brings match.analysis; an ended one does not.
assert.ok((await caps(H)).includes('match.analysis'));
assert.ok((await caps(O)).includes('match.analysis'));
assert.ok(!(await caps(M)).includes('match.analysis'));
assert.equal((await db.query(`select count(*)::int n from core.capability_grants where assignment_id=$1 and capability='match.analysis'`, [pa])).rows[0].n, 0);
// Templates: head coach, assistant and standard have it; team manager not.
const tmpl = async t => (await db.query('select internal.leader_template_capabilities($1) v', [t])).rows[0].v;
for (const t of ['head_coach', 'assistant_coach', 'standard']) assert.ok((await tmpl(t)).includes('match.analysis'), t);
for (const t of ['team_manager', 'specialist_coach']) assert.ok(!(await tmpl(t)).includes('match.analysis'), t);
assert.ok((await db.query('select internal.leader_standard_capabilities() v')).rows[0].v.includes('match.analysis'));

// The analyst gets analysis without match.plan.
const xa = (await db.query(`select a.id from core.assignments a join core.person_account_links l on l.club_person_id=a.club_person_id where l.profile_id=$1`, [X])).rows[0].id;
await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id) values($1,$2,'match.analysis','team',$3)`, [club, xa, team]);

const record = (who, item, ev = match) => call(who, 'select api.record_match_analysis_item($1,$2) v', [ev, item]);
const update = (who, itemId, rev, changes) => call(who, 'select api.update_match_analysis_item($1,$2,$3) v', [itemId, rev, changes]);
const voidItem = (who, itemId) => call(who, 'select api.void_match_analysis_item($1) v', [itemId]);
const get = (who, since = null, ev = match) => call(who, 'select api.get_match_analysis($1,$2) v', [ev, since]);

// Sportansvarig: club.teams.read in the club, nothing in the team.
const S = id('a', 6);
{
  const person = id(4, 6);
  await db.query('insert into core.profiles values($1,$2)', [S, 'Sportansvarig']);
  await db.query('insert into core.person_account_links(club_id,club_person_id,profile_id) values($1,$2,$3)', [club, person, S]);
  const a = (await db.query(`insert into core.assignments(club_id,club_person_id,role_package) values($1,$2,'club') returning id`,
    [club, person])).rows[0].id;
  await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id) values($1,$2,'club.teams.read','club',$1)`,
    [club, a]);
}

// Support admins and a club admin.
await db.exec(`create table internal.support_admins(profile_id uuid,active boolean default true);
create function internal.actor_is_support_admin() returns boolean language sql stable as
 $$select exists(select 1 from internal.support_admins where profile_id=auth.uid() and active)$$;`);
const A = id('a', 7), C = id('a', 8);
await db.query('insert into core.profiles values($1,$2),($3,$4)', [A, 'Support', C, 'Klubbadmin']);
await db.query('insert into internal.support_admins(profile_id) values($1)', [A]);
{
  const person = id(4, 8);
  await db.query('insert into core.person_account_links(club_id,club_person_id,profile_id) values($1,$2,$3)', [club, person, C]);
  const a = (await db.query(`insert into core.assignments(club_id,club_person_id,role_package) values($1,$2,'club') returning id`,
    [club, person])).rows[0].id;
  await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id) values($1,$2,'club.admin','club',$1)`,
    [club, a]);
}
await db.exec(read('supabase/migrations/20270528090000_analysis_content_import.sql'));
await db.exec(read('supabase/migrations/20270612090000_analysis_content_import_core.sql'));

const label = t => ({ sv: t, en: t });
const pkg = (scope, key, version, parts = {}) => ({ schema_version: 1,
  package: { key, version, scope, title: label(key) }, ...parts });
const global = pkg('global', 'teamzone.example', '1.0.0', {
  blocks: [{ id: 'b1', label: label('B1'), from_minute: 0, to_minute: 5 }],
  areas: [{ id: 'build_up', label: label('Uppspel') }],
  questions: [{ id: 'q.bu.route', block: 'b1', area: 'build_up', type: 'single', label: label('Väg'),
    answers: [{ id: 'wide', label: label('Brett') }] }],
});
const eksjo = (version, parts = {}) => pkg('team', 'eksjo.a', version, {
  principles: [{ id: 'eksjo.tempo', label: label('Kontrollera tempot.') }],
  questions: [{ id: 'q.bu.keeper', block: 'b1', area: 'build_up', type: 'single', label: label('Målvakt'),
    answers: [{ id: 'short', label: label('Kort') }] }],
  rules: [{ id: 'r.keeper', type: 'activate', when: { answer: { q: 'q.bu.route', in: ['wide'] } }, then: ['q.bu.keeper'] }],
  ...parts,
});
const imp = (who, scope, content, teamId = team) =>
  call(who, 'select api.import_analysis_content($1,$2,$3) v', [scope, teamId, content]);
const list = (who, teamId = team) => call(who, 'select api.list_analysis_content($1) v', [teamId]);
const exp = (who, packageId, teamId = team) => call(who, 'select api.export_analysis_content($1,$2) v', [packageId, teamId]);
const retire = (who, packageId) => call(who, 'select api.retire_analysis_content($1) v', [packageId]);
const content = async (who = H) => (await call(who, 'select api.get_analysis_content($1) v', [match])).packages;

// A team package that layers on a global one fails until the global exists.
await assert.rejects(imp(H, 'team', eksjo('1.0.0')), /analysis_content_invalid/);
// Global: support admins only.
for (const who of [H, C, S]) await assert.rejects(imp(who, 'global', global), /forbidden/, who);
const g = await imp(A, 'global', global, null);
assert.equal(g.status, 'active');
assert.match(g.checksum, /^[0-9a-f]{64}$/);

// Team: the head coach; not the analyst, team manager, player, Sportansvarig or another club.
for (const who of [X, M, P, S, O]) await assert.rejects(imp(who, 'team', eksjo('1.0.0')), /forbidden/, who);
const t1 = await imp(H, 'team', eksjo('1.0.0'));
assert.deepEqual((await content()).map(p => `${p.scope}:${p.key}@${p.version}`),
  ['global:teamzone.example@1.0.0', 'team:eksjo.a@1.0.0']);

// The server's checks.
const bad = [
  [eksjo('1.0.1', { blocks: 'b1' }), /not_list:blocks/],
  [{ ...eksjo('1.0.1'), code: 'x' }, /unknown_part/],
  [{ ...eksjo('1.0.1'), schema_version: 2 }, /schema_version/],
  [pkg('club', 'eksjo.a', '1.0.1'), /package_scope/],
  [pkg('team', 'Eksjö A', '1.0.1'), /package_key/],
  [pkg('team', 'eksjo.a', '1.0'), /package_version/],
  [eksjo('1.0.1', { principles: [{ id: 'p', label: label('a') }, { id: 'p', label: label('b') }] }), /duplicate:principles:p/],
  [eksjo('1.0.1', { rules: [{ id: 'r', type: 'run', when: {}, then: [] }] }), /rule_type/],
  [eksjo('1.0.1', { rules: [{ id: 'r', type: 'activate', when: {}, then: ['q.nope'] }] }), /unknown_question:q.nope/],
  [eksjo('1.0.1', { questions: [{ id: 'q.x', block: 'b9', area: 'press', type: 'single', label: label('x') }] }), /unknown_block:q.x.*unknown_area:q.x/],
  [eksjo('1.0.1', { padding: 'x'.repeat(2_100_000) }), /too_large.*unknown_part/],
];
for (const [c, want] of bad) {
  await as(H);
  await assert.rejects(db.query('select api.import_analysis_content($1,$2,$3)', ['team', team, c]),
    e => /analysis_content_invalid/.test(e.message) && want.test(e.detail ?? ''), String(want));
}
// The same version twice is refused.
await assert.rejects(imp(H, 'team', eksjo('1.0.0')), /version_exists/);

// A new version retires the old; the old row is unchanged.
const t2 = await imp(H, 'team', eksjo('1.1.0'));
const rows = (await db.query('select id,status,version from core.analysis_content_packages where scope=$1 order by version', ['team'])).rows;
assert.deepEqual(rows.map(r => `${r.version}:${r.status}`), ['1.0.0:retired', '1.1.0:active']);
assert.deepEqual((await content()).map(p => p.version), ['1.0.0', '1.1.0']);

// Club: club.admin only.
await assert.rejects(imp(H, 'club', pkg('club', 'club.ifk', '1.0.0')), /forbidden/);
const c1 = await imp(C, 'club', pkg('club', 'club.ifk', '1.0.0', { principles: [{ id: 'club.p', label: label('Klubbens') }] }));
assert.deepEqual((await content()).map(p => p.scope), ['global', 'club', 'team']);

// Listing: those who analyse the team's matches, Sportansvarig, club admin.
const seen = await list(H);
assert.deepEqual(seen.may_import, { global: false, club: false, team: true });
assert.equal(seen.packages.length, 4);
assert.deepEqual((await list(C)).may_import, { global: false, club: true, team: false });
for (const who of [X, S, C]) assert.equal((await list(who)).packages.length, 4, who);
for (const who of [M, P, O]) await assert.rejects(list(who), /forbidden/, who);
await assert.rejects(list(H, otherTeam), /forbidden/);

// Export: the JSON as imported; another club's team cannot reach it.
assert.deepEqual(await exp(X, t1.id), eksjo('1.0.0'));
assert.equal((await exp(S, g.id)).package.key, 'teamzone.example');
await assert.rejects(exp(O, t2.id, otherTeam), /not_found/);

// Retire: back to the level below; only who may import there.
await assert.rejects(retire(X, t2.id), /forbidden/);
await assert.rejects(retire(H, c1.id), /forbidden/);
assert.equal((await retire(H, t2.id)).status, 'retired');
assert.deepEqual((await content()).map(p => p.scope), ['global', 'club']);

// The tactical core (D1): the global package and Eksjö's team package as
// the app ships them; adaptations name solutions that exist, once each.
const core = JSON.parse(read('assets/live_analysis/teamzone_core.json'));
const eksjoCore = JSON.parse(read('docs/content/eksjo-a-core.json'));
assert.equal((await imp(A, 'global', core, null)).status, 'active');
assert.equal((await imp(H, 'team', eksjoCore)).status, 'active');
const coreTeam = (adaptations) => ({ ...eksjoCore, package: { ...eksjoCore.package, version: '1.2.1' }, adaptations });
const first = eksjoCore.adaptations[0];
for (const [c, want] of [
  [coreTeam([{ ...first, id: 's_nothing' }]), /unknown_solution:s_nothing/],
  [coreTeam([first, first]), /duplicate:adaptations/],
  // An old team package does not see the core's questions.
  [{ ...eksjo('1.2.0'), package: { ...eksjo('1.2.0').package, extends: ['teamzone.example'] },
    rules: [{ id: 'r', type: 'activate', when: {}, then: [core.questions[0].id] }] }, /unknown_question/],
]) {
  await as(H);
  await assert.rejects(db.query('select api.import_analysis_content($1,$2,$3)', ['team', team, c]),
    e => /analysis_content_invalid/.test(e.message) && want.test(e.detail ?? ''), String(want));
}
assert.deepEqual((await content()).map(p => `${p.scope}:${p.key}`).sort(),
  ['club:club.ifk', 'global:teamzone.core', 'global:teamzone.example', 'team:eksjo.a.core']);

// Not directly reachable.
await as(H);
await db.exec('set role authenticated');
await assert.rejects(db.query('select * from core.analysis_content_packages'), /permission denied/);
await assert.rejects(db.query(`select internal.analysis_content_issues('team',null,null,'{}')`), /permission denied/);
await db.exec('reset role');

console.log('analysis_content_import.local.mjs: ok');
