// Live Analysis 2.0, step 1c (2026-12-06): the new kinds (answer, flag,
// decision, set_piece) with their shapes and rights, a changed answer
// replacing the old without removing it, and content packages that are
// frozen once used and read only with the match's analysis.
// node supabase/tests/live_analysis_2.local.mjs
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
await db.exec(read('supabase/migrations/20270526090000_live_analysis_2_items.sql'));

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

const now = () => new Date().toISOString();
let n = 100;
const item = (kind, fields = {}) => ({ id: id(6, ++n), kind, period: 1, elapsed_seconds: 300 + n,
  display_minute: "6'", clock_source: 'match_clock', recorded_at: now(), definition_snapshot: {}, ...fields });
const answer = (question, values, fields = {}) => item('answer', { definition_key: question, status: 'current',
  definition_snapshot: { sv: 'Fråga', en: 'Question', answers: values },
  detail: { values, content: 'teamzone.example@0.1.0', area: 'press' }, ...fields });

// An answer: names its question and 1–20 known-looking answer ids; an
// analyst may give it.
const height = await record(X, answer('q.press.height', ['high']));
assert.equal(height.status, 'current');
assert.deepEqual(height.detail.values, ['high']);
const multi = await record(X, answer('q.six.who', ['cf', 'cm']));
assert.equal(multi.detail.values.length, 2);
for (const bad of [
  answer('q.press.height', []),
  answer('q.press.height', ['High Press']),
  answer('q.press.height', [1]),
  answer('q.press.height', Array.from({ length: 21 }, (_, i) => 'a' + i)),
  { ...answer('q.press.height', ['high']), definition_key: null },
  { ...answer('q.press.height', ['high']), detail: { content: 'x' } },
  answer('q.press.height', ['high'], { status: 'stale' }),
]) await assert.rejects(record(X, bad), /invalid_item/, JSON.stringify(bad));

// A changed answer: a new one naming the old; the old is replaced, kept,
// with a version in the audit.
const changed = await record(X, answer('q.press.height', ['mid'], { related_ids: [height.id] }));
const items = (await get(H)).items;
const old = items.find(i => i.id === height.id);
assert.equal(old.status, 'replaced');
assert.equal(old.state, 'active');
assert.equal(old.revision, 2);
assert.equal(items.find(i => i.id === changed.id).status, 'current');
assert.equal((await db.query(`select count(*)::int n from audit.match_analysis_item_versions where item_id=$1`, [height.id])).rows[0].n, 2);
// Only the same question's answers are replaced.
const other = await record(X, answer('q.build_up.type', ['short'], { related_ids: [multi.id] }));
assert.equal((await get(H)).items.find(i => i.id === multi.id).status, 'current');
assert.equal(other.status, 'current');

// Flags: Problem or Möjlighet in an area; open, then resolved.
const flag = await record(X, item('flag', { status: 'open', detail: { type: 'problem', area: 'our_build_up' } }));
await assert.rejects(record(X, item('flag', { status: 'open', detail: { type: 'worry', area: 'x' } })), /invalid_item/);
await assert.rejects(record(X, item('flag', { status: 'open', detail: { type: 'problem' } })), /invalid_item/);
assert.equal((await update(X, flag.id, 1, { status: 'resolved' })).status, 'resolved');

// Decisions: an analyst may save one for later; choosing, communicating
// and activating need match.plan.
const decision = fields => item('decision', { definition_key: 'resp.close_inside', ...fields,
  detail: { response: 'resp.close_inside', version: 1, instruction: 'Stäng insidan',
    context: { score: '0-0', answers: { 'q.bu.route': ['wide'] } } } });
const saved = await record(X, decision({ status: 'suggested' }));
await assert.rejects(update(X, saved.id, 1, { status: 'chosen' }), /not_allowed/);
await assert.rejects(record(X, decision({ status: 'active' })), /not_allowed/);
let chosen = await update(H, saved.id, 1, { status: 'chosen' });
for (const status of ['communicated', 'active', 'evaluated', 'adjusted', 'closed']) {
  chosen = await update(H, saved.id, chosen.revision, { status });
  assert.equal(chosen.status, status);
}
await assert.rejects(record(H, decision({ status: 'done' })), /invalid_item/);
await assert.rejects(record(H, { ...decision({ status: 'chosen' }), detail: { instruction: 'x' } }), /invalid_item/);
// Its context is what was saved, whatever happens to the answers later.
assert.deepEqual(chosen.detail.context.answers, { 'q.bu.route': ['wide'] });

// Evaluations keep their statuses; a set piece has none.
const evaluation = await record(H, item('evaluation', { status: 'partly', related_ids: [saved.id],
  detail: { level: 'quick', next: 'keep' } }));
assert.equal(evaluation.status, 'partly');
assert.equal((await record(X, item('set_piece', { detail: { type: 'corner', side: 'left' } }))).kind, 'set_piece');
await assert.rejects(record(X, item('set_piece', { status: 'open', detail: {} })), /invalid_item/);

// Others still see nothing.
for (const who of [M, P, O]) await assert.rejects(record(who, answer('q.press.height', ['low'])), /not_found/);

// Content packages ---------------------------------------------------------
const pkg = (scope, key, version, clubId = null, teamId = null, status = 'active') => db.query(
  `insert into core.analysis_content_packages(scope,club_id,team_id,package_key,version,schema_version,content,checksum,status)
   values($1,$2,$3,$4,$5,1,$6,$7,$8) returning id`,
  [scope, clubId, teamId, key, version,
   { schema_version: 1, package: { key, version, scope, title: { sv: key, en: key } } }, 'a'.repeat(64), status]);
const global = (await pkg('global', 'teamzone.example', '0.1.0')).rows[0].id;
await pkg('global', 'teamzone.example', '0.2.0', null, null, 'draft');
await pkg('club', 'club.method', '1.0.0', club);
await pkg('team', 'eksjo.a', '1.0.0', club, team);
await pkg('club', 'other.method', '1.0.0', otherClub);
await pkg('team', 'other.team', '1.0.0', otherClub, otherTeam);

// The match's packages: active ones, general first, its own club and team.
const content = await call(H, 'select api.get_analysis_content($1) v', [match]);
assert.deepEqual(content.packages.map(p => `${p.scope}:${p.key}@${p.version}`),
  ['global:teamzone.example@0.1.0', 'club:club.method@1.0.0', 'team:eksjo.a@1.0.0']);
assert.equal(content.packages[0].content.package.key, 'teamzone.example');
assert.equal((await call(X, 'select api.get_analysis_content($1) v', [match])).packages.length, 3);
for (const who of [M, P, O]) await assert.rejects(call(who, 'select api.get_analysis_content($1) v', [match]), /not_found/);
assert.deepEqual((await call(O, 'select api.get_analysis_content($1) v', [otherMatch])).packages.map(p => p.key),
  ['teamzone.example', 'other.method', 'other.team']);
// Not directly readable.
await as(H);
await db.exec('set role authenticated');
await assert.rejects(db.query('select * from core.analysis_content_packages'), /permission denied/);
await db.exec('reset role');

// Shape: the row matches its content; scopes carry their owners; one row
// per version.
await assert.rejects(db.query(`insert into core.analysis_content_packages(scope,package_key,version,schema_version,content,checksum)
  values('global','a.b','1.0.0',1,'{"schema_version":1,"package":{"key":"other","version":"1.0.0","scope":"global"}}','${'b'.repeat(64)}')`), /check/);
await assert.rejects(pkg('club', 'no.club', '1.0.0'), /check/);
await assert.rejects(pkg('global', 'teamzone.example', '0.1.0'), /unique|duplicate/);
await assert.rejects(pkg('global', 'bad', '1.0'), /check/);

// Frozen once used: content never changes, status only moves forward;
// a draft may still change or go.
await assert.rejects(db.query(`update core.analysis_content_packages set content=content||'{"x":1}' where id=$1`, [global]), /content_package_frozen/);
await assert.rejects(db.query('delete from core.analysis_content_packages where id=$1', [global]), /content_package_frozen/);
await db.query(`update core.analysis_content_packages set status='retired' where id=$1`, [global]);
await assert.rejects(db.query(`update core.analysis_content_packages set status='active' where id=$1`, [global]), /content_package_frozen/);
assert.equal((await call(H, 'select api.get_analysis_content($1) v', [match])).packages.length, 2);
await db.query(`delete from core.analysis_content_packages where package_key='teamzone.example' and version='0.2.0'`);

console.log('live_analysis_2.local.mjs: ok');
