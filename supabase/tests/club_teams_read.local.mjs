// Decision package 14, step 5b (2026-12-04): club.teams.read
// (Sportansvarig) reads every team's events and Säsongsplanering read-only,
// and changes nothing.
// node supabase/tests/club_teams_read.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = (k, n) => `${k}0000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const club = id(1, 1), other = id(1, 2), team = id(2, 1), event = id(3, 1), plan = id(5, 1), block = id(6, 1);
const S = id('a', 1), L = id('a', 2);   // sportansvarig, team leader

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.teams(id uuid primary key,club_id uuid);
create table core.events(id uuid primary key,club_id uuid);
create table core.grants(profile uuid,club_id uuid,team_id uuid,capability text);
create table core.development_plans(id uuid primary key,team_id uuid,plan_type text,season_starts_on date);
create table core.team_development_blocks(id uuid primary key,plan_id uuid);
create function internal.actor_has_capability(c uuid,t uuid,cap text) returns boolean language sql stable as
 $$select exists(select 1 from core.grants g where g.profile=auth.uid() and g.club_id=c and g.capability=cap and (g.team_id is null or g.team_id=t))$$;
create function internal.module_allows_read(c uuid,k text) returns boolean language sql stable as $$select true$$;
create function internal.module_allows_write(c uuid,k text) returns boolean language sql stable as $$select true$$;
create function internal.tdp_can_edit(c uuid) returns boolean language sql stable as $$select internal.module_allows_write(c,'module.team_development')$$;
create function internal.tdp_team_club(t uuid) returns uuid language sql stable as $$select club_id from core.teams where id=t$$;
create function internal.tdp_block_exercises(b uuid) returns jsonb language sql stable as $$select jsonb_build_object('block',b)$$;
create function internal.actor_can_read_leader_group_meeting(e uuid) returns boolean language sql stable as $$select false$$;
create function internal.visible_as_team_event(e uuid) returns boolean language sql stable as $$select true$$;
-- The old forms, with the texts the migration patches.
create function internal.actor_can_read_event(target_event_id uuid)
returns boolean language sql stable security definer set search_path to '' as $function$
  select internal.actor_can_read_leader_group_meeting(target_event_id) or internal.visible_as_team_event(target_event_id) and exists (
    select 1 from core.events event_row
    join core.grants g on g.profile = auth.uid() and g.club_id = event_row.club_id and g.capability = 'team.member'
    where event_row.id = target_event_id
  );
$function$;
create function internal.get_shared_team_development_for_actor(target_team_id uuid) returns jsonb language plpgsql as $f$
declare club uuid;
begin
  select team.club_id into club from core.teams team where team.id = target_team_id;
  if club is null or not (internal.actor_has_capability(club, target_team_id, 'team.roster.view')
      or internal.actor_has_capability(club, target_team_id, 'development.manage')) then
    raise insufficient_privilege using message = 'not_found';
  end if;
  return '{"shared":true}'::jsonb;
end$f$;
create function internal.get_team_development_for_actor(target_team_id uuid, target_plan_id uuid) returns jsonb language plpgsql as $f$
declare club uuid;
begin
  club := internal.tdp_team_club(target_team_id);
  return jsonb_build_object(
    'can_edit', internal.tdp_can_edit(club),
    'team_id', target_team_id);
end$f$;
create function internal.get_team_development_block_exercises_for_actor(target_plan_id uuid, target_block_id uuid) returns jsonb language sql as $f$select null::jsonb$f$;
`);
await db.query('insert into core.teams values($1,$2)', [team, club]);
await db.query('insert into core.events values($1,$2)', [event, club]);
await db.query(`insert into core.development_plans values($1,$2,'team','2026-01-01')`, [plan, team]);
await db.query('insert into core.team_development_blocks values($1,$2)', [block, plan]);
await db.query(`insert into core.grants values($1,$2,null,'club.teams.read')`, [S, club]);
await db.query(`insert into core.grants values($1,$2,$3,'development.manage')`, [L, club, team]);
await db.query(`insert into core.grants values($1,$2,null,'club.teams.read')`, [id('a', 3), other]);

await db.exec(read('supabase/migrations/20270519090000_club_teams_read.sql').replace("notify pgrst, 'reload schema';", ''));

const as = who => db.query("select set_config('request.jwt.claim.sub',$1,false)", [who]);
const v = async (who, sql, params = []) => { await as(who); return (await db.query(sql, params)).rows[0]?.v; };

// Every team's event in the club opens; another club's sportansvarig, not.
assert.equal(await v(S, 'select internal.actor_can_read_event($1) v', [event]), true);
assert.equal(await v(id('a', 3), 'select internal.actor_can_read_event($1) v', [event]), false);
// The shared plan and the season plan read, never to change.
assert.deepEqual(await v(S, 'select internal.get_shared_team_development_for_actor($1) v', [team]), { shared: true });
assert.equal((await v(S, 'select internal.get_team_development_for_actor($1,null) v', [team])).can_edit, false);
assert.equal((await v(L, 'select internal.get_team_development_for_actor($1,null) v', [team])).can_edit, true);
await assert.rejects(v(id('a', 3), 'select internal.get_team_development_for_actor($1,null) v', [team]), /not_found/);
assert.deepEqual(await v(S, 'select internal.get_team_development_block_exercises_for_actor($1,$2) v', [plan, block]), { block });
// The right is on Klubbens roller.
assert.ok((await v(S, 'select internal.club_permission_catalog() v')).includes('club.teams.read'));
console.log('club teams read: ok');
