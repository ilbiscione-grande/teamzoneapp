-- Live Analysis 2.0, step 1c (2026-12-06): the registrations of the new,
-- guided analysis and the content packages it runs on
-- (docs/implementation/live-analysis-2.md §5, §7).
--
-- Additive only: nothing is dropped, rewritten or deleted. The old kinds
-- stay readable; the app stops making them when the new workspace takes
-- over.
--
-- * New kinds in core.match_analysis_items:
--   - answer: the answer to a content question (definition_key = question
--     id, detail.values = answer ids, detail.content = "key@version").
--     current / replaced: a changed answer is a new one that names the
--     old in related_ids; the old is marked replaced, never removed.
--   - flag: Problem or Möjlighet (detail.type, detail.area); open/resolved.
--   - decision: a tactical solution decided on, with its context snapshot;
--     suggested (saved for later) / chosen / communicated / active /
--     evaluated / adjusted / closed / replaced. Past suggested it needs
--     match.plan, as adjustments do.
--   - set_piece: a set piece seen (no status).
--   Evaluations keep their kind and statuses (working, partly, …).
-- * core.analysis_content_packages: versioned packages (global, club,
--   team). An active package never changes; a new version is a new row.
--   Read with the match's analysis (match.analysis), through
--   api.get_analysis_content. Importing comes with step 4b.

-- Kinds and their shapes -----------------------------------------------------

alter table core.match_analysis_items drop constraint match_analysis_items_kind_check;
alter table core.match_analysis_items add constraint match_analysis_items_kind_check
  check(kind in ('observation','structure','insight','adjustment','evaluation','pattern_review','window','summary',
    'answer','flag','decision','set_piece'));

-- An answer names its question and gives 1–20 answer ids. Never null
-- (a check that is null passes).
create or replace function internal.analysis_answer_ok(definition_key text, detail jsonb)
returns boolean language sql immutable set search_path='' as $$
  select coalesce(definition_key is not null
    and case when jsonb_typeof(detail->'values')='array'
      then jsonb_array_length(detail->'values') between 1 and 20
        and not exists(select 1 from jsonb_array_elements(detail->'values') v
          where jsonb_typeof(v)<>'string' or v#>>'{}' !~ '^[a-z0-9][a-z0-9_.-]{0,79}$')
      else false end, false)
$$;

alter table core.match_analysis_items add constraint match_analysis_items_answer_shape
  check(kind<>'answer' or internal.analysis_answer_ok(definition_key, detail));
alter table core.match_analysis_items add constraint match_analysis_items_flag_shape
  check(kind<>'flag' or (detail->>'type' in ('problem','opportunity')
    and coalesce(detail->>'area','') ~ '^[a-z0-9][a-z0-9_.-]{0,79}$'));
alter table core.match_analysis_items add constraint match_analysis_items_decision_shape
  check(kind<>'decision' or coalesce(detail->>'response','') ~ '^[a-z0-9][a-z0-9_.-]{0,79}$');

create or replace function internal.match_analysis_status_ok(kind text, status text)
returns boolean language sql immutable set search_path='' as $$
  select case kind
    when 'structure' then status in ('current','replaced')
    when 'insight' then status in ('open','confirmed','dismissed','resolved')
    when 'adjustment' then status in ('proposed','decided','communicated','active','evaluated','closed','replaced')
    when 'evaluation' then status in ('not_evaluated','working','partly','not_working','too_early')
    when 'pattern_review' then status in ('confirmed','dismissed','outdated')
    when 'window' then status in ('open','closed')
    when 'answer' then status in ('current','replaced')
    when 'flag' then status in ('open','resolved')
    when 'decision' then status in ('suggested','chosen','communicated','active','evaluated','adjusted','closed','replaced')
    else status is null
  end
$$;

-- Deciding: a summary, an adjustment past proposed, a decision past
-- suggested.
create or replace function internal.match_analysis_needs_decide(kind text, status text)
returns boolean language sql immutable set search_path='' as $$
  select kind='summary'
    or (kind='adjustment' and coalesce(status,'proposed')<>'proposed')
    or (kind='decision' and coalesce(status,'suggested')<>'suggested')
$$;

-- A new answer replaces the answers it names (the question's earlier ones):
-- they are marked replaced, with a version in the audit, and stay.
create or replace function internal.match_analysis_replace_answers()
returns trigger language plpgsql security definer set search_path='' as $$
declare old core.match_analysis_items;
begin
  for old in update core.match_analysis_items set status='replaced',revision=revision+1,updated_at=now(),
      updated_by=coalesce(auth.uid(),new.created_by)
    where event_id=new.event_id and id=any(new.related_ids) and kind='answer'
      and definition_key=new.definition_key and state='active' and status is distinct from 'replaced'
    returning * loop
    insert into audit.match_analysis_item_versions(item_id,event_id,revision,action,snapshot,actor_profile_id)
    values(old.id,old.event_id,old.revision,'updated',to_jsonb(old),coalesce(auth.uid(),new.created_by));
  end loop;
  return null;
end$$;

create trigger match_analysis_items_replace_answers
after insert on core.match_analysis_items
for each row when (new.kind='answer' and cardinality(new.related_ids)>0)
execute function internal.match_analysis_replace_answers();

-- Content packages -----------------------------------------------------------

create table core.analysis_content_packages(
  id uuid primary key default gen_random_uuid(),
  scope text not null check(scope in ('global','club','team')),
  club_id uuid references core.clubs(id) on delete cascade,
  team_id uuid references core.teams(id) on delete cascade,
  package_key text not null check(package_key ~ '^[a-z0-9][a-z0-9_.-]{0,79}$'),
  version text not null check(version ~ '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'),
  schema_version integer not null check(schema_version=1),
  content jsonb not null check(jsonb_typeof(content)='object' and octet_length(content::text)<=2097152),
  checksum text not null check(checksum ~ '^[0-9a-f]{64}$'),
  status text not null default 'draft' check(status in ('draft','active','retired')),
  imported_by uuid references core.profiles(id) on delete set null,
  imported_at timestamptz not null default now(),
  check((scope='global' and club_id is null and team_id is null)
    or (scope='club' and club_id is not null and team_id is null)
    or (scope='team' and club_id is not null and team_id is not null)),
  -- The row says what the content says.
  check(content->>'schema_version'=schema_version::text
    and content#>>'{package,key}'=package_key and content#>>'{package,version}'=version
    and content#>>'{package,scope}'=scope),
  unique nulls not distinct (scope, club_id, team_id, package_key, version)
);
create index analysis_content_packages_active on core.analysis_content_packages(scope, club_id, team_id)
  where status='active';
alter table core.analysis_content_packages enable row level security;
revoke all on core.analysis_content_packages from public, anon, authenticated;

-- What a match ran on must not change under it: once a package is no
-- longer a draft, only its status moves on (active → retired).
create or replace function internal.analysis_content_package_frozen()
returns trigger language plpgsql set search_path='' as $$
begin
  if tg_op='DELETE' then
    if old.status<>'draft' then raise exception 'content_package_frozen'; end if;
    return old;
  end if;
  if old.status<>'draft' and (new.content is distinct from old.content or new.package_key<>old.package_key
      or new.version<>old.version or new.scope<>old.scope or new.club_id is distinct from old.club_id
      or new.team_id is distinct from old.team_id or new.checksum<>old.checksum) then
    raise exception 'content_package_frozen';
  end if;
  if old.status='retired' and new.status<>'retired' then raise exception 'content_package_frozen'; end if;
  return new;
end$$;

create trigger analysis_content_packages_frozen
before update or delete on core.analysis_content_packages
for each row execute function internal.analysis_content_package_frozen();

-- The active packages for a match, general first: global, the club's, the
-- team's. Whoever may read the match's analysis may read them.
create or replace function internal.get_analysis_content_for_actor(target_event_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare event_row core.events;
begin
  event_row := internal.match_analysis_event(target_event_id, false);
  return jsonb_build_object('event_id',event_row.id,'packages',coalesce((
    select jsonb_agg(jsonb_build_object('id',p.id,'scope',p.scope,'key',p.package_key,'version',p.version,
        'checksum',p.checksum,'content',p.content)
      order by array_position(array['global','club','team'],p.scope),p.package_key,p.imported_at)
    from core.analysis_content_packages p
    where p.status='active' and (p.scope='global'
      or (p.scope='club' and p.club_id=event_row.club_id)
      or (p.scope='team' and p.team_id=event_row.owning_team_id))),'[]'::jsonb));
end$$;

create or replace function api.get_analysis_content(p_event_id uuid)
returns jsonb language sql stable security invoker set search_path='' as
$$ select internal.get_analysis_content_for_actor(p_event_id) $$;

revoke all on function
  internal.analysis_answer_ok(text,jsonb), internal.match_analysis_replace_answers(),
  internal.analysis_content_package_frozen(), internal.get_analysis_content_for_actor(uuid),
  api.get_analysis_content(uuid)
from public, anon, authenticated;
grant execute on function
  internal.analysis_answer_ok(text,jsonb), internal.get_analysis_content_for_actor(uuid),
  api.get_analysis_content(uuid)
to authenticated;
