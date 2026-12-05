// Live Analysis, step 1a (2026-12-04): match.analysis guards the analysis,
// which players, the team manager and other clubs never see; the client's
// id makes a resend harmless; a stale edit is PT409; deciding needs
// match.plan; nothing is deleted; the private topic follows the right.
// node supabase/tests/match_live_analysis.local.mjs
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
 archived_at timestamptz,unique(id,club_id,owning_team_id));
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
const obs = n => ({ id: id(5, n), kind: 'observation', phase: 'opp_press', definition_key: 'press.first_line_two',
  definition_snapshot: { sv: 'Två i första presslinjen', en: 'Two in the first press line', version: 1 },
  period: 1, elapsed_seconds: 1380, display_minute: "24'", clock_source: 'match_clock', recorded_at: new Date().toISOString(),
  detail: { side: 'left' } });

// One tap: recorded with its observer; the same id again is the same one.
const first = await record(H, obs(1));
assert.equal(first.created_by, H);
assert.equal(first.revision, 1);
assert.equal((await record(H, obs(1))).id, first.id);
await record(X, obs(2));
assert.equal((await db.query('select count(*)::int n from core.match_analysis_items')).rows[0].n, 2);
// Someone else may not take an id that is already used.
await assert.rejects(record(X, obs(1)), /item_id_taken/);

// Who may read and register: not the team manager, a player or another club.
for (const who of [M, P, O]) {
  await assert.rejects(get(who), /not_found/);
  await assert.rejects(record(who, obs(10)), /not_found/);
}
await assert.rejects(get(H, null, otherMatch), /not_found/);
await assert.rejects(get(H, null, training), /not_found/);
const all = await get(H);
assert.equal(all.items.length, 2);
assert.equal(all.can_decide, true);
assert.equal((await get(X)).can_decide, false);
// Since a later point: nothing new.
assert.equal((await get(H, new Date(Date.now() + 3600e3).toISOString())).items.length, 0);

// Bounds: related ids in this match only, no names of opponent players.
await assert.rejects(record(H, { ...obs(11), related_ids: [id(9, 9)] }), /invalid_item/);
await assert.rejects(record(H, { ...obs(12), detail: { player_name: 'Anna' } }), /invalid_item/);
await assert.rejects(record(H, { ...obs(13), detail: { shirt_number: 120 } }), /invalid_item/);
await assert.rejects(record(H, { ...obs(14), phase: null }), /invalid_item/);
await assert.rejects(record(H, { ...obs(15), kind: 'goal' }), /invalid_item/);
await assert.rejects(record(H, { ...obs(16), period: 9 }), /invalid_item/);
assert.equal((await record(H, { ...obs(17), detail: { shirt_number: 9, note: 'Söker djupled' } })).detail.shirt_number, 9);

// A stale edit is a conflict (PT409, never 40001); a time change is manual.
const edited = await update(X, first.id, 1, { elapsed_seconds: 1500, display_minute: "26'" });
assert.equal(edited.revision, 2);
assert.equal(edited.clock_source, 'manual');
await assert.rejects(update(H, first.id, 1, { detail: {} }), e => e.code === 'PT409');
await assert.rejects(update(H, first.id, 2, { kind: 'structure' }), /invalid_item/);

// Undo voids; voiding again is the same; a voided one is not edited.
assert.equal((await voidItem(H, first.id)).state, 'voided');
assert.equal((await voidItem(H, first.id)).state, 'voided');
await assert.rejects(update(H, first.id, 3, { detail: {} }), /item_voided/);
assert.equal((await get(H)).items.find(i => i.id === first.id).state, 'voided');

// A structure replaced keeps its history.
const s1 = await record(H, { id: id(6, 1), kind: 'structure', phase: 'opp_build_up', status: 'current',
  detail: { formation: '4-4-2' }, recorded_at: new Date().toISOString() });
await record(X, { id: id(6, 2), kind: 'structure', phase: 'opp_build_up', status: 'current',
  detail: { formation: '3-2-5' }, related_ids: [s1.id], recorded_at: new Date().toISOString() });
const structures = (await get(H)).items.filter(i => i.kind === 'structure');
assert.deepEqual(structures.map(s => [s.detail.formation, s.status]), [['4-4-2', 'replaced'], ['3-2-5', 'current']]);
assert.equal((await db.query('select count(*)::int n from audit.match_analysis_item_versions where item_id=$1', [s1.id])).rows[0].n, 2);

// Deciding: the analyst may propose, not decide; match.plan decides.
const adj = { id: id(7, 1), kind: 'adjustment', status: 'proposed', detail: { instruction: 'Sex låg' }, recorded_at: new Date().toISOString() };
const proposed = await record(X, adj);
await assert.rejects(update(X, proposed.id, 1, { status: 'decided' }), /not_allowed/);
const decided = await update(H, proposed.id, 1, { status: 'decided' });
await assert.rejects(update(X, decided.id, 2, { detail: { instruction: 'Sex hög' } }), /not_allowed/);
await assert.rejects(voidItem(X, decided.id), /not_allowed/);
await assert.rejects(record(X, { id: id(7, 2), kind: 'summary', recorded_at: new Date().toISOString() }), /not_allowed/);
await record(H, { id: id(7, 3), kind: 'summary', detail: { keep: 'Press', fix: 'Avstånd', exploit: 'Bakom' }, recorded_at: new Date().toISOString() });
await assert.rejects(record(H, { id: id(7, 4), kind: 'adjustment', status: 'maybe', recorded_at: new Date().toISOString() }), /invalid_item/);

// Step 2c, as the app makes them: an adjustment from a suggestion with
// the observations behind it, given to the players at once by the head
// coach; any analyst evaluates it; a changed instruction replaces it.
const at = () => ({ period: 1, elapsed_seconds: 1800, display_minute: '31', clock_source: 'match_clock', recorded_at: new Date().toISOString() });
const given = { id: id(7, 10), kind: 'adjustment', phase: 'opp_press', definition_key: 'resp.press_man',
  definition_snapshot: { sv: 'Rotera mer', en: 'Rotera mer', source: 'suggestion', response: 'Rotera', response_source: 'general' },
  ...at(), detail: { instruction: 'Rotera mer', positions: '8 och 10', responsible: 'Anna', priority: 'high',
    insight: 'opportunity', started_seconds: 1800, started_minute: '31' },
  related_ids: [first.id, id(5, 2)], status: 'communicated' };
await assert.rejects(record(X, { ...given, id: id(7, 11) }), /not_allowed/);
assert.equal((await record(H, given)).status, 'communicated');
const evaluation = await record(X, { id: id(7, 12), kind: 'evaluation', phase: 'opp_press', definition_key: 'resp.press_man',
  ...at(), detail: { note: 'Bättre efter 35', decision: 'change', unwanted: true }, related_ids: [given.id], status: 'partly' });
assert.deepEqual(evaluation.related_ids, [given.id]);
await assert.rejects(record(X, { id: id(7, 13), kind: 'evaluation', ...at(), related_ids: [given.id], status: 'great' }), /invalid_item/);
await record(H, { ...given, id: id(7, 14), related_ids: [first.id, given.id], detail: { instruction: 'Rotera och vänd' } });
assert.equal((await update(H, given.id, 1, { status: 'replaced' })).status, 'replaced');

// Step 3a, as the app makes it: the head coach's half-time messages for
// period 1, saved once and changed in place; an analyst may not.
const half = { id: id(7, 20), kind: 'summary', definition_key: 'summary:period_1',
  definition_snapshot: { sv: 'Halvtid', en: 'Half-time' }, ...at(),
  detail: { keep: 'Tålamod', exploit: 'Bakom ytterbacken', period: 1, observations: 7 } };
await assert.rejects(record(X, { ...half, id: id(7, 21) }), /not_allowed/);
const saved = await record(H, half);
assert.equal(saved.definition_key, 'summary:period_1');
assert.equal((await update(H, half.id, 1, { detail: { ...half.detail, fix: 'Avstånd' } })).detail.fix, 'Avstånd');
await assert.rejects(update(X, half.id, 2, { detail: {} }), /not_allowed/);

// A pattern verdict (step 2a): any analyst may judge, with the
// observations behind it; a key and status the app makes are accepted.
const verdict = await record(X, { id: id(8, 1), kind: 'pattern_review', phase: 'opp_press',
  definition_key: 'repeat:opp_press.first_line_two', definition_snapshot: { sv: 'Två', en: 'Two', source: 'repeat' },
  period: 1, elapsed_seconds: 1500, display_minute: '26', clock_source: 'match_clock', recorded_at: new Date().toISOString(),
  detail: { count: 2 }, related_ids: [first.id, id(5, 2)], status: 'dismissed' });
assert.equal(verdict.status, 'dismissed');
assert.deepEqual(verdict.related_ids, [first.id, id(5, 2)]);
await record(X, { id: id(8, 2), kind: 'pattern_review', definition_key: 'combo:press_two_man',
  recorded_at: new Date().toISOString(), detail: { count: 3 }, status: 'confirmed' });
await assert.rejects(record(X, { id: id(8, 3), kind: 'pattern_review', definition_key: 'repeat:x',
  recorded_at: new Date().toISOString(), status: 'maybe' }), /invalid_item/);
// A verdict on observations not (yet) on the server is refused.
await assert.rejects(record(X, { id: id(8, 4), kind: 'pattern_review', definition_key: 'repeat:x',
  recorded_at: new Date().toISOString(), related_ids: [id(9, 9)], status: 'confirmed' }), /invalid_item/);

// Read-only module: read, not change. No module: not found.
await db.exec(`update core.module_access set access='read_only'`);
assert.ok((await get(H)).items.length > 0);
await assert.rejects(record(H, obs(20)), /read_only/);
await db.exec(`update core.module_access set access='none'`);
await assert.rejects(get(H), /not_found/);
await db.exec(`update core.module_access set access='write'`);
// An archived match is read-only too.
await db.query('update core.events set archived_at=now() where id=$1', [match]);
await assert.rejects(record(H, obs(21)), /read_only/);
await db.query('update core.events set archived_at=null where id=$1', [match]);

// Realtime: invalidations on the private analysis topic, for the right only.
const sent = (await db.query(`select distinct topic,private,event from realtime.sent`)).rows;
assert.deepEqual(sent, [{ topic: 'match:analysis:' + match, private: true, event: 'invalidate' }]);
assert.equal(await call(H, 'select internal.actor_can_subscribe_match_analysis_topic($1) v', [match]), true);
assert.equal(await call(X, 'select internal.actor_can_subscribe_match_analysis_topic($1) v', [match]), true);
for (const who of [M, P, O]) assert.equal(await call(who, 'select internal.actor_can_subscribe_match_analysis_topic($1) v', [match]), false);

// The team's profile: match.analysis and match.plan; stale is PT409.
const save = (who, rev) => call(who, 'select api.save_team_analysis_profile($1,$2,$3) v', [team, { favourites: ['press.first_line_two'] }, rev]);
await assert.rejects(save(X, 0), /not_allowed/);
await assert.rejects(save(M, 0), /not_found/);
await assert.rejects(save(O, 0), /not_found/);
assert.equal(Number(await save(H, 0)), 1);
await assert.rejects(save(H, 0), e => e.code === 'PT409');
assert.deepEqual((await get(X)).profile.favourites, ['press.first_line_two']);

// Step 2b: the club's responses. A club admin keeps them; every leader
// with match.analysis in the club reads them with the match.
const A = id('a', 6);
const aa = await leader(A, 6, club, otherTeam, []);
await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id) values($1,$2,'club.admin','club',$1)`, [club, aa]);
const resp = { name: 'Locka och vänd', command: 'Vänd', action: 'Locka fram ytterbacken, attackera ytan bakom.',
  triggers: ['opp_defence.full_back_steps_out'], combination: 'all', min_count: 2, insight: 'opportunity',
  phase: 'opp_defence', source_key: 'resp.full_back_steps_out' };
const saveResp = (who, rid, body, rev, c = club) =>
  call(who, 'select api.save_club_analysis_response($1,$2,$3,$4) v', [c, rid, body, rev]);
const r1 = await saveResp(A, id(9, 1), resp, 0);
assert.equal(r1.revision, 1);
assert.equal(r1.name, 'Locka och vänd');
await assert.rejects(saveResp(A, id(9, 1), resp, 0), e => e.code === 'PT409');
assert.equal((await saveResp(A, id(9, 1), { ...resp, command: 'Bakom', id: 'x', state: 'archived' }, 1)).command, 'Bakom');
await assert.rejects(saveResp(H, id(9, 2), resp, 0), /not_allowed/);
await assert.rejects(saveResp(O, id(9, 2), resp, 0), /not_allowed/);
await assert.rejects(saveResp(A, id(9, 1), resp, 2, otherClub), /not_allowed/);
for (const bad of [{ ...resp, name: ' ' }, { ...resp, triggers: [] }, { ...resp, triggers: ['Bad Key'] },
  { ...resp, combination: 'some' }, { ...resp, min_count: 0 }, { ...resp, insight: 'fact' }]) {
  await assert.rejects(saveResp(A, id(9, 3), bad, 0), /invalid_response/);
}
const withClub = await get(X);
assert.equal(withClub.club_id, club);
assert.equal(withClub.can_manage_club_responses, false);
assert.deepEqual(withClub.club_responses.map(r => [r.id, r.command, r.revision]), [[id(9, 1), 'Bakom', 2]]);
// Another club never sees them.
await assert.rejects(get(O), /not_found/);
assert.equal((await call(O, 'select api.get_match_analysis($1,null) v', [otherMatch])).club_responses.length, 0);
// Archived: out of the bank, kept in the table.
await assert.rejects(call(H, 'select api.archive_club_analysis_response($1) v', [id(9, 1)]), /not_allowed/);
assert.equal((await call(A, 'select api.archive_club_analysis_response($1) v', [id(9, 1)])).state, 'archived');
assert.equal((await get(X)).club_responses.length, 0);
assert.equal((await db.query('select count(*)::int n from core.club_analysis_responses')).rows[0].n, 1);
await db.exec(`update core.module_access set access='read_only'`);
await assert.rejects(saveResp(A, id(9, 4), resp, 0), /read_only/);
await db.exec(`update core.module_access set access='write'`);

// Nothing here raises 40001.
assert.ok(!/serialization_failure/.test(read('supabase/migrations/20270521090000_match_live_analysis.sql')));
assert.ok(!/serialization_failure/.test(read('supabase/migrations/20270524090000_club_analysis_responses.sql')));
console.log('match live analysis: ok');
