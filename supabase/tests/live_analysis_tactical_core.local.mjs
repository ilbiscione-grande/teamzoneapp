// Live Analysis, tactical core 1.0 (2026-12-14): migration 20270611090000.
// The deep evaluation's Oklart, the experience's variant, and one content
// version per match for every leader.
// node supabase/tests/live_analysis_tactical_core.local.mjs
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
await db.exec(read('supabase/migrations/20270610090000_live_analysis_match_mode.sql'));
await db.exec(read('supabase/migrations/20270611090000_live_analysis_tactical_core.sql'));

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

const save = (who, decisionId, evaluationId, extra = {}) =>
  call(who, 'select api.save_tactical_experience($1,$2,$3) v', [decisionId, evaluationId, extra]);
const list = (who, teamId = team, keys = null) =>
  call(who, 'select api.list_tactical_experiences($1,$2) v', [teamId, keys]);

const now = () => new Date().toISOString();
let n = 100;
const item = (kind, fields = {}) => ({ id: id(6, ++n), kind, period: 1, elapsed_seconds: 900 + n,
  display_minute: "16'", clock_source: 'match_clock', recorded_at: now(), definition_snapshot: {}, ...fields });
const decision = await record(H, item('decision', { definition_key: 'resp.close_inside', status: 'active',
  detail: { response: 'resp.close_inside', version: 2, area: 'build_up', instruction: 'Stäng insidan.',
    context: { score: { us: 1, them: 0 }, answers: { 'q.bu.route': ['wide'] } } } }));

// 1. Oklart execution, the new situation counts, the variant.
const classify = async (result, execution, situations) =>
  (await db.query('select internal.tactical_classification($1,$2,$3) v', [result, execution, situations])).rows[0].v;
assert.equal(await classify('working', 'unclear', '3'), 'insufficiently_tested');
assert.equal(await classify('working', 'good', '5+'), 'positive');
assert.equal(await classify('working', null, '2'), 'insufficiently_tested');
assert.equal(await classify('too_early', 'good', 'unclear'), 'insufficient_data');

const core = 'eksjo.a.core@1.0.0';
const behind = await record(H, item('decision', { definition_key: 's_a10', status: 'active',
  detail: { response: 's_a10', variant: 'behind_wb', area: 'press', instruction: 'Bakom wingback.', content: core,
    context: { track: 'us', variant: 'behind_wb', answers: { q_a_base_type: ['man'], q_a19: ['yes'] }, score: { us: 0, them: 0 } } } }));
const deepOf = (decisionItem, fields = {}, status = 'working') => item('evaluation', { status, related_ids: [decisionItem.id],
  definition_key: 's_a10', detail: { type: 'deep', execution: 'unclear', situations: '4', content: core, ...fields } });
const first = await record(H, deepOf(behind));
const saved = await save(H, behind.id, first.id);
assert.equal(saved.variant_key, 'behind_wb');
assert.equal(saved.execution, 'unclear');
assert.equal(saved.situations, '4');
assert.equal(saved.classification, 'insufficiently_tested');
assert.deepEqual(saved.observations, { q_a_base_type: ['man'], q_a19: ['yes'] });
// Old values still valid; anything else is not.
const older = await record(H, deepOf(behind, { execution: 'good', situations: '3-5' }));
assert.equal((await save(H, behind.id, older.id)).situations, '3-5');
for (const bad of [{ situations: '7' }, { execution: 'maybe' }]) {
  const wrong = await record(H, deepOf(behind, bad));
  await assert.rejects(save(H, behind.id, wrong.id), /invalid_experience/, JSON.stringify(bad));
}
// One row per decision still: repeated evaluations are not new tests.
assert.equal((await db.query('select count(*)::int n from core.tactical_experiences where decision_item_id=$1', [behind.id])).rows[0].n, 1);

// 3. One content version per match.
const pkg = async (version, status = 'active') => (await db.query(`insert into core.analysis_content_packages
  (scope,club_id,team_id,package_key,version,schema_version,content,checksum,status) values('team',$1,$2,'eksjo.a.core',$3,1,$4,$5,$6)
  returning id`, [club, team, version, { schema_version: 1, package: { key: 'eksjo.a.core', version, scope: 'team' } },
  'a'.repeat(64), status])).rows[0].id;
const content = (who, ev) => call(who, 'select api.get_analysis_content($1) v', [ev]);
const lockMatch = id(3, 9);
await db.query(`insert into core.events(id,club_id,owning_team_id,event_type) values($1,$2,$3,'match')`, [lockMatch, club, team]);
await db.query(`insert into core.event_teams values($1,$2,$3,'primary')`, [lockMatch, club, team]);
const v1 = await pkg('1.0.0');
// Before anything is recorded: the active packages, nothing locked.
let got = await content(H, lockMatch);
assert.equal(got.locked, null);
assert.deepEqual(got.packages.map(p => p.id), [v1]);
// The first item naming its content locks the match.
const answer = (who, key, fields = {}) => record(who, item('answer', { definition_key: key, status: 'current',
  detail: { values: ['man'], content: core, ...fields } }), lockMatch);
await answer(H, 'q_a_base_type');
got = await content(X, lockMatch);
assert.equal(got.locked, core);
// A newer package imported mid-match: this match keeps 1.0.0.
await db.query(`update core.analysis_content_packages set status='retired' where id=$1`, [v1]);
const v2 = await pkg('1.1.0');
assert.deepEqual((await content(X, lockMatch)).packages.map(p => p.id), [v1]);
// Another leader on another version cannot write into it.
await assert.rejects(answer(X, 'q_a_base_height', { content: 'eksjo.a.core@1.1.0' }), /content_version_conflict/);
await answer(X, 'q_a_base_height');
// Items that name no content are not checked.
assert.ok((await record(H, item('answer', { definition_key: 'q_a01', status: 'current', detail: { values: ['yes'] } }), lockMatch)).id);
// A match not yet started gets the new package.
const fresh = id(3, 10);
await db.query(`insert into core.events(id,club_id,owning_team_id,event_type) values($1,$2,$3,'match')`, [fresh, club, team]);
await db.query(`insert into core.event_teams values($1,$2,$3,'primary')`, [fresh, club, team]);
assert.deepEqual((await content(H, fresh)).packages.map(p => p.id), [v2]);
// The lock table is not readable directly.
await as(H);
await db.exec('set role authenticated');
await assert.rejects(db.query('select * from core.match_analysis_content_locks'), /permission denied/);
await db.exec('reset role');

console.log('live_analysis_tactical_core.local.mjs: ok');
