// Decision package 14, PRD-06 (2026-12-05): linking a board from
// Tacticsboard to the team's training or match plan needs Tacticsboard, of
// one's own or through a team seat. Boards already linked stay, move and go.
// node supabase/tests/tacticsboard_link_gate.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = (k, n) => `${k}0000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const event = id(3, 1), project = id(4, 1), other = id(4, 2);
const L = id('a', 1);

await db.exec(`
create role anon; create role authenticated;
create schema core; create schema internal; create schema api; create schema auth;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table core.events(id uuid primary key);
create table core.tactics_projects(id uuid primary key);
create table core.training_blocks(event_id uuid,position integer,board_source text,board_ref uuid,board_id text,board_name text);
create table core.match_boards(event_id uuid,project_id uuid);
create table core.with_tacticsboard(profile uuid);
create function internal.actor_has_tacticsboard() returns boolean language sql stable as
 $$select exists(select 1 from core.with_tacticsboard where profile=auth.uid())$$;
create function internal.training_session_event(e uuid) returns core.events language sql stable as
 $$select * from core.events where id=e$$;
-- Saves the blocks without their boards, as the real one does.
create function internal.save_training_session_blocks_for_actor(target_event_id uuid,session_blocks jsonb) returns void language sql as $$
  delete from core.training_blocks where event_id=target_event_id;
  insert into core.training_blocks(event_id,position) select target_event_id,(entry.position-1)::int
   from jsonb_array_elements(session_blocks) with ordinality entry(value,position);
$$;
-- The old forms, with the texts the migration patches.
create function internal.save_training_session_roster_for_actor(target_event_id uuid, expected_revision bigint, session_theme text, session_goal text, is_published boolean, session_blocks jsonb, session_roster jsonb)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare event_row core.events;
begin
  perform internal.save_training_session_blocks_for_actor(target_event_id, session_blocks);
  event_row := internal.training_session_event(target_event_id);
  update core.training_blocks block set
    board_source = entry.value->'board'->>'source',
    board_ref = (entry.value->'board'->>'ref')::uuid,
    board_id = entry.value->'board'->>'board_id'
  from jsonb_array_elements(session_blocks) with ordinality entry(value, position)
  where block.event_id = event_row.id and block.position = entry.position - 1
    and jsonb_typeof(entry.value->'board') = 'object';
  return '{}'::jsonb;
end;
$function$;
create function internal.add_match_plan_board_for_actor(target_event_id uuid, target_project_id uuid, target_board_id text, show_players boolean)
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare project core.tactics_projects;
begin
  select * into project from core.tactics_projects where id = target_project_id;
  insert into core.match_boards values (target_event_id, project.id);
  return '{}'::jsonb;
end;
$function$;
`);
await db.query('insert into core.events values($1)', [event]);
await db.query('insert into core.tactics_projects values($1),($2)', [project, other]);

await db.exec(read('supabase/migrations/20270525090000_link_boards_needs_tacticsboard.sql').replace("notify pgrst, 'reload schema';", ''));

await db.query("select set_config('request.jwt.claim.sub',$1,false)", [L]);
const block = (title, ref, boardId = 'b1') => ({ part: 'main', title, minutes: 10,
  ...(ref ? { board: { source: 'mine', ref, board_id: boardId, name: 'Tavla' } } : {}) });
const save = blocks => db.query(
  "select internal.save_training_session_roster_for_actor($1,0,'','',false,$2::jsonb,null) v", [event, JSON.stringify(blocks)]);
const boards = async () => (await db.query(
  'select board_ref, board_id from core.training_blocks where event_id=$1 and board_ref is not null order by position', [event])).rows;
const tacticsboard = on => db.query(on ? 'insert into core.with_tacticsboard values($1)' : 'delete from core.with_tacticsboard', [L].slice(0, on ? 1 : 0));

// Without Tacticsboard: blocks save, a new board does not.
await save([block('Rondo')]);
await assert.rejects(save([block('Rondo', project)]), /tacticsboard_locked/);
await assert.rejects(db.query('select internal.add_match_plan_board_for_actor($1,$2,null,false)', [event, project]), /tacticsboard_locked/);

// With Tacticsboard both go in.
await tacticsboard(true);
await save([block('Rondo', project), block('Spel', other, 'b2')]);
await db.query('select internal.add_match_plan_board_for_actor($1,$2,null,false)', [event, project]);
assert.equal((await boards()).length, 2);

// Without it again: the linked boards save again, move to another block
// and can be taken away; another board of the same project is new.
await tacticsboard(false);
await save([block('Spel', other, 'b2'), block('Rondo', project), block('Avslut')]);
assert.deepEqual((await boards()).map(b => b.board_ref), [other, project]);
await assert.rejects(save([block('Rondo', project, 'b9')]), /tacticsboard_locked/);
await save([block('Rondo')]);
assert.equal((await boards()).length, 0);
// Once taken away, it is new again.
await assert.rejects(save([block('Rondo', project)]), /tacticsboard_locked/);
console.log('tacticsboard link gate: ok');
