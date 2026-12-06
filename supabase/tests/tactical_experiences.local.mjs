// Live Analysis 2.0, step 3b (2026-12-06): the tactical experience bank.
// Saved from a decision and its deep evaluation, classified on the
// server (§16), one row per decision, read by the team's analysts and the
// club's Sportansvarig, never across clubs; an undone evaluation is not
// listed.
// node supabase/tests/tactical_experiences.local.mjs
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
const deep = (fields = {}, status = 'partly') => item('evaluation', { status, related_ids: [decision.id],
  definition_key: 'resp.close_inside', detail: { type: 'deep', execution: 'good', situations: '3-5',
    effects: ['fewer_inside', 'beaten_wide'], note: 'Nian kom sent.', decision: 'change', content: 'teamzone.example@0.3.0', ...fields } });

// Saved by an analyst: what the server knows it takes itself.
const first = await record(X, deep());
const saved = await save(X, decision.id, first.id, { factors: ['route.wide', 'build_up.short'],
  side_effects: ['beaten_wide'], expected_effect: 'Färre centrala uppspel.' });
assert.equal(saved.classification, 'adjust');
assert.equal(saved.opponent, 'IK Rival');
assert.equal(saved.match_date, '2026-12-06');
assert.equal(saved.response_key, 'resp.close_inside');
assert.equal(saved.response_version, 2);
assert.deepEqual(saved.score, { us: 1, them: 0 });
assert.deepEqual(saved.observations, { 'q.bu.route': ['wide'] });
assert.deepEqual(saved.factors.sort(), ['build_up.short', 'route.wide']);
assert.deepEqual(saved.side_effects, ['beaten_wide']);
assert.equal(saved.next_step, 'change');
assert.equal(saved.comment, 'Nian kom sent.');
assert.equal(saved.content_version, 'teamzone.example@0.3.0');

// Saving again for the same decision updates the one row.
const second = await record(H, deep({ execution: 'good', decision: 'keep' }, 'working'));
const again = await save(H, decision.id, second.id, { factors: ['route.wide'] });
assert.equal(again.id, saved.id);
assert.equal(again.revision, 2);
assert.equal(again.classification, 'positive');
assert.equal((await db.query('select count(*)::int n from core.tactical_experiences')).rows[0].n, 1);

// §16 in full.
const classify = async (result, execution, situations) =>
  (await db.query('select internal.tactical_classification($1,$2,$3) v', [result, execution, situations])).rows[0].v;
for (const [r, e, s, want] of [
  ['working', 'good', '3-5', 'positive'],
  ['working', 'partly', '1-2', 'positive'],
  ['partly', 'good', '3-5', 'adjust'],
  ['not_working', 'good', '6+', 'reconsider'],
  ['not_working', 'partly', '3-5', 'insufficiently_tested'],
  ['partly', 'partly', '3-5', 'insufficiently_tested'],
  ['working', null, '3-5', 'insufficiently_tested'],
  ['working', 'poor', '3-5', 'not_fair_test'],
  ['not_working', 'poor', null, 'not_fair_test'],
  ['working', 'good', '0', 'insufficient_data'],
  ['too_early', 'good', '3-5', 'insufficient_data'],
]) assert.equal(await classify(r, e, s), want, `${r}/${e}/${s}`);

// Only from a deep evaluation of that decision; only known-looking ids;
// side effects among the effects seen.
const quick = await record(H, item('evaluation', { status: 'working', related_ids: [decision.id], detail: { type: 'quick' } }));
await assert.rejects(save(H, decision.id, quick.id), /invalid_experience/);
const elsewhere = await record(H, item('decision', { definition_key: 'resp.trap_middle', status: 'chosen',
  detail: { response: 'resp.trap_middle', area: 'build_up' } }));
await assert.rejects(save(H, elsewhere.id, second.id), /invalid_experience/);
for (const bad of [{ factors: ['Route Wide'] }, { factors: 'route.wide' }, { side_effects: ['more_wins'] },
  { expected_effect: 'x'.repeat(501) }]) await assert.rejects(save(H, decision.id, second.id, bad), /invalid_experience/, JSON.stringify(bad));

// Who may save: the match's analysis right; nobody else.
for (const who of [M, P, O, S]) await assert.rejects(save(who, decision.id, second.id), /not_found/, who);

// Who may read: the team's analysts and the club's Sportansvarig.
for (const who of [H, X, S]) assert.equal((await list(who)).length, 1, who);
for (const who of [M, P, O]) await assert.rejects(list(who), /not_found/, who);
await assert.rejects(list(S, otherTeam), /not_found/);
assert.equal((await list(H, team, ['resp.close_inside'])).length, 1);
assert.equal((await list(H, team, ['resp.trap_middle'])).length, 0);
// Not directly readable.
await as(H);
await db.exec('set role authenticated');
await assert.rejects(db.query('select * from core.tactical_experiences'), /permission denied/);
await db.exec('reset role');

// An undone evaluation takes its experience out of the list (the row
// stays until saved again).
await voidItem(H, second.id);
assert.equal((await list(H)).length, 0);
const third = await record(H, deep({}, 'not_working'));
assert.equal((await save(H, decision.id, third.id)).classification, 'reconsider');
assert.equal((await list(H)).length, 1);

console.log('tactical_experiences.local.mjs: ok');
