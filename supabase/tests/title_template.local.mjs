// Decision package 14, step 2 (2026-12-04): a leader's title gives its
// permission template directly (ROL-02), unless the leader is "Anpassad" or
// the one changing the titles lacks a right the change touches; the team's
// own match report is published with match.live (ROL-05).
// node supabase/tests/title_template.local.mjs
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
const club = id(1, 1), team = id(2, 1), match = id(3, 1);
// Profiles and people: F functionary (club), H head coach (team.leaders.manage
// on the team), L limited leader (roster only), O and P leaders, S specialist.
const [F, H, L, O, P, S] = [1, 2, 3, 4, 5, 6].map(n => id('a', n));
const [pF, pH, pL, pO, pP, pS] = [1, 2, 3, 4, 5, 6].map(n => id(4, n));
const catalog = ['development.manage', 'event.attendance.correct_late', 'event.attendance.manage', 'event.logistics',
  'event.manage', 'event.squad.manage', 'match.live', 'match.plan', 'publication.manage', 'team.leaders.manage',
  'team.roster.manage', 'training.plan'];
const standard = ['event.attendance.correct_late', 'event.attendance.manage', 'event.logistics', 'event.manage',
  'event.squad.manage', 'match.live', 'match.plan', 'team.roster.manage', 'training.plan'];
const assistant = ['development.manage', 'event.attendance.manage', 'event.logistics', 'match.live', 'match.plan', 'training.plan'];

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema audit; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table audit.command_events(club_id uuid,actor_profile_id uuid,command_type text,aggregate_type text,aggregate_id uuid,aggregate_revision bigint,metadata jsonb);
create table core.profiles(id uuid primary key);
create table core.club_people(id uuid primary key,club_id uuid,status text default 'active');
create table core.person_account_links(club_id uuid,club_person_id uuid,profile_id uuid,state text default 'active');
create table core.assignments(id uuid primary key default gen_random_uuid(),club_id uuid,team_id uuid,club_person_id uuid,
 role_package text,state text default 'active',starts_at timestamptz default now()-interval '1 day',ends_at timestamptz);
create table core.capability_grants(id uuid primary key default gen_random_uuid(),club_id uuid,assignment_id uuid references core.assignments(id),
 capability text,scope_type text,scope_id uuid,starts_at timestamptz,ends_at timestamptz,created_by uuid,revision bigint not null default 1,
 unique(assignment_id,capability,scope_type,scope_id),check(ends_at is null or ends_at>starts_at));
create table core.team_person_details(club_id uuid,team_id uuid,club_person_id uuid,functions text[] not null default '{}',
 permission_template text,updated_by uuid,unique(team_id,club_person_id));
create table core.events(id uuid primary key,club_id uuid,owning_team_id uuid,event_type text,state text,archived_at timestamptz);
create table core.event_teams(event_id uuid,club_id uuid,team_id uuid,relation text,capabilities text[] default '{}');
create table core.match_reports(event_id uuid primary key,body text,published boolean,revision bigint);
create function internal.actor_can_read_event(uuid) returns boolean language sql stable as $$select auth.uid() is not null$$;
create function internal.actor_owns_club_person(target_club_id uuid,target_person uuid) returns boolean language sql stable as
 $$select exists(select 1 from core.person_account_links l where l.profile_id=auth.uid() and l.club_person_id=target_person)$$;
-- Rights on the actor's own active roles, team or club scope.
create function internal.actor_has_capability(target_club_id uuid,target_team_id uuid,cap text) returns boolean language sql stable security definer set search_path='' as
 $$select exists(select 1 from core.person_account_links l join core.assignments a on a.club_person_id=l.club_person_id and a.state='active'
  join core.capability_grants g on g.assignment_id=a.id and g.capability=cap and g.starts_at<=now() and (g.ends_at is null or g.ends_at>now())
  where l.profile_id=auth.uid() and ((g.scope_type='team' and g.scope_id=target_team_id) or (g.scope_type='club' and g.scope_id=target_club_id)))$$;
`);
const permissions = read('supabase/migrations/20260929160000_team_leader_permissions.sql');
await db.exec(segment(permissions, 'create function internal.leader_permission_catalog()', 'create function internal.leader_standard_capabilities()'));
await db.exec(segment(permissions, 'create function internal.actor_has_event_capability(', '-- Callups and attendance'));
await db.exec(segment(permissions, 'create function internal.leader_panel_capabilities(', 'create function internal.set_leader_permissions_for_actor('));
// The match report as it is live: match.live edits, publication.manage publishes.
await db.exec(segment(read('supabase/migrations/20260926150243_match_written_reports.sql'),
  'create function internal.get_match_report_for_actor(', 'create function internal.save_match_report_for_actor(')
  .replace('internal.actor_can_manage_event(p_event_id)', "internal.actor_has_event_capability(p_event_id,'match.live')"));

// People, roles and rights before the migration.
const leader = async (person, caps, titles = [], template = null) => {
  const a = (await db.query(`insert into core.assignments(club_id,team_id,club_person_id,role_package)
    values($1,$2,$3,'leader') returning id`, [club, team, person])).rows[0].id;
  for (const cap of caps) await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at)
    values($1,$2,$3,'team',$4,now()-interval '1 day')`, [club, a, cap, team]);
  if (titles.length || template) await db.query(`insert into core.team_person_details(club_id,team_id,club_person_id,functions,permission_template)
    values($1,$2,$3,$4,$5)`, [club, team, person, titles, template]);
};
for (const [p, pp] of [[F, pF], [H, pH], [L, pL], [O, pO], [P, pP], [S, pS]]) {
  await db.query('insert into core.profiles values($1)', [p]);
  await db.query('insert into core.club_people(id,club_id) values($1,$2)', [pp, club]);
  await db.query('insert into core.person_account_links(club_id,club_person_id,profile_id) values($1,$2,$3)', [club, pp, p]);
}
const functionary = (await db.query(`insert into core.assignments(club_id,team_id,club_person_id,role_package)
  values($1,null,$2,'club_functionary') returning id`, [club, pF])).rows[0].id;
for (const cap of catalog) await db.query(`insert into core.capability_grants(club_id,assignment_id,capability,scope_type,scope_id,starts_at)
  values($1,$2,$3,'club',$1,now()-interval '1 day')`, [club, functionary, cap]);
await leader(pH, standard, ['head_coach']);                       // backfilled: head coach on the standard set
await leader(pL, ['team.roster.manage']);                         // custom, roster only
await leader(pO, standard);                                       // standard, no title
await leader(pP, [...standard, 'publication.manage'], [], 'custom'); // Anpassad
await leader(pS, ['event.attendance.manage', 'training.plan'], ['goalkeeper_coach'], 'specialist_coach');
await db.query(`insert into core.events values($1,$2,$3,'match','completed',null)`, [match, club, team]);
await db.query(`insert into core.event_teams values($1,$2,$3,'primary','{}')`, [match, club, team]);

await db.exec(read('supabase/migrations/20270515090000_title_template_and_match_report.sql'));

const caps = async person => (await db.query('select internal.leader_panel_capabilities($1,$2,$3) v', [club, team, person])).rows[0].v;
const template = async person => (await db.query(
  'select permission_template v from core.team_person_details where team_id=$1 and club_person_id=$2', [team, person])).rows[0]?.v ?? null;
const setTitles = async (actor, person, titles) => {
  await db.query("select set_config('request.jwt.claim.sub',$1,false)", [actor]);
  await db.query(`insert into core.team_person_details(club_id,team_id,club_person_id,functions) values($1,$2,$3,$4)
    on conflict(team_id,club_person_id) do update set functions=excluded.functions`, [club, team, person, titles]);
};

// Backfill: the head coach on the standard set gets the head coach template,
// the specialist on the old set gets development.manage.
assert.deepEqual(await caps(pH), catalog);
assert.equal(await template(pH), 'head_coach');
assert.deepEqual(await caps(pS), ['development.manage', 'event.attendance.manage', 'training.plan']);
assert.equal(await template(pS), 'specialist_coach');

// A title set by someone who holds the rights: the template applies, rights
// taken away included.
await setTitles(H, pO, ['assistant_coach']);
assert.deepEqual(await caps(pO), assistant);
assert.equal(await template(pO), 'assistant_coach');
// No template title left: back to the standard set.
await setTitles(H, pO, ['equipment']);
assert.deepEqual(await caps(pO), standard);
assert.equal(await template(pO), 'standard');

// Anpassad: the title does not decide.
await setTitles(F, pP, ['head_coach']);
assert.deepEqual(await caps(pP), [...standard, 'publication.manage'].sort());
assert.equal(await template(pP), 'custom');

// The one changing the titles must hold what the change touches: a leader
// with roster rights only cannot make someone head coach by title.
await setTitles(L, pO, ['head_coach']);
assert.deepEqual(await caps(pO), standard, 'nothing given without the rights');
await setTitles(F, pO, ['team_manager']);
assert.equal(await template(pO), 'team_manager');

// The team keeps someone who manages its leaders (the functionary counts, so
// end that role for this case), and nobody takes away their own.
await db.query("update core.assignments set state='ended' where id=$1", [functionary]);
await setTitles(H, pH, ['assistant_coach']);
assert.deepEqual(await caps(pH), catalog, 'own team.leaders.manage is kept');
assert.equal(await template(pH), 'head_coach');

// ROL-05: match.live publishes the report; without it neither edit nor publish.
const report = async actor => {
  await db.query("select set_config('request.jwt.claim.sub',$1,false)", [actor]);
  return (await db.query('select internal.get_match_report_for_actor($1) v', [match])).rows[0].v;
};
assert.deepEqual([(await report(O)).can_edit, (await report(O)).can_publish], [true, true],
  'a team manager publishes the report without publication.manage');
assert.deepEqual([(await report(L)).can_edit, (await report(L)).can_publish], [false, false]);
console.log('title template and match report: ok');
