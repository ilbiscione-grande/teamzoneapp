-- Live Analysis, tactical core D1 follow-up (2026-12-16): the server's
-- import check for the core's team packages.
--
-- Two changes to internal.analysis_content_issues, nothing else:
-- 1. It knows the parts the app's validator knows: `insights`,
--    `situations` and `adaptations`. A team package's adaptations must name
--    solutions that exist in what it lies on, each once.
-- 2. It lists its findings instead of failing: appending a bare literal to
--    a text[] made Postgres read the literal as an array ("malformed array
--    literal", 22P02), so a package with e.g. an unknown part crashed the
--    check instead of being refused with analysis_content_invalid.
-- A package that names what it extends is checked against those global
-- packages only (old and core packages share the server since D1).
-- Function only: no table changes, no data touched.

create or replace function internal.analysis_content_issues(
  target_scope text, target_club_id uuid, target_team_id uuid, content jsonb)
returns text[] language plpgsql stable security definer set search_path='' as $$
declare
  issues text[] := '{}';
  list_name text;
  item jsonb;
  ids text[];
  base jsonb;
  known_blocks text[]; known_areas text[]; known_questions text[]; known_solutions text[];
  extends_keys text[];
  target text;
begin
  if content is null or jsonb_typeof(content)<>'object' then return array['not_object']; end if;
  if octet_length(content::text)>2097152 then issues := issues||'too_large'::text; end if;
  if content->'schema_version' is distinct from '1'::jsonb then issues := issues||'schema_version'::text; end if;
  if exists(select 1 from jsonb_object_keys(content) k where k not in ('$schema','schema_version','package','settings',
      'blocks','areas','factors','questions','rules','responses','principles','insights','situations','adaptations')) then
    issues := issues||'unknown_part'::text;
  end if;
  if jsonb_typeof(content->'package')<>'object'
      or coalesce(content#>>'{package,key}','') !~ '^[a-z0-9][a-z0-9_.-]{0,79}$' then
    issues := issues||'package_key'::text;
  end if;
  if coalesce(content#>>'{package,version}','') !~ '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$' then
    issues := issues||'package_version'::text;
  end if;
  if content#>>'{package,scope}' is distinct from target_scope then issues := issues||'package_scope'::text; end if;

  foreach list_name in array array['blocks','areas','factors','questions','rules','responses','principles','adaptations'] loop
    if content ? list_name and jsonb_typeof(content->list_name)<>'array' then
      issues := issues||('not_list:'||list_name); continue;
    end if;
    ids := '{}';
    for item in select value from jsonb_array_elements(coalesce(content->list_name,'[]')) loop
      if jsonb_typeof(item)<>'object' or coalesce(item->>'id','') !~ '^[a-z0-9][a-z0-9_.-]{0,79}$' then
        issues := issues||('id:'||list_name);
      elsif item->>'id'=any(ids) then
        issues := issues||('duplicate:'||list_name||':'||(item->>'id'));
      else
        ids := ids||(item->>'id');
      end if;
    end loop;
  end loop;
  if exists(select 1 from jsonb_array_elements(coalesce(content->'rules','[]')) r
      where jsonb_typeof(r)='object' and coalesce(r->>'type','') not in ('activate','deprioritize','focus')) then
    issues := issues||'rule_type'::text;
  end if;

  -- What the package may refer to: itself and the active layers under it;
  -- of the global ones, only those it extends when it names them.
  if jsonb_typeof(content#>'{package,extends}')='array' then
    select array_agg(e) into extends_keys from jsonb_array_elements_text(content#>'{package,extends}') e;
  end if;
  select coalesce(jsonb_agg(p.content),'[]') into base
  from core.analysis_content_packages p
  where p.status='active' and (
    (target_scope in ('club','team') and p.scope='global'
      and (extends_keys is null or p.package_key=any(extends_keys)))
    or (target_scope='team' and p.scope='club' and p.club_id=target_club_id));
  base := base||jsonb_build_array(content);
  select array_agg(b->>'id') into known_blocks
  from jsonb_array_elements(base) c, jsonb_array_elements(coalesce(c->'blocks','[]')) b
  where jsonb_typeof(c->'blocks')='array';
  select array_agg(a->>'id') into known_areas
  from jsonb_array_elements(base) c, jsonb_array_elements(coalesce(c->'areas','[]')) a
  where jsonb_typeof(c->'areas')='array';
  select array_agg(q->>'id') into known_questions
  from jsonb_array_elements(base) c, jsonb_array_elements(coalesce(c->'questions','[]')) q
  where jsonb_typeof(c->'questions')='array';
  select array_agg(r->>'id') into known_solutions
  from jsonb_array_elements(base) c, jsonb_array_elements(coalesce(c->'responses','[]')) r
  where jsonb_typeof(c->'responses')='array' and jsonb_typeof(r)='object';
  if jsonb_typeof(content->'adaptations')='array' then
    for item in select value from jsonb_array_elements(content->'adaptations') loop
      if jsonb_typeof(item)='object' and not coalesce(item->>'id'=any(known_solutions),false) then
        issues := issues||('unknown_solution:'||coalesce(item->>'id',''));
      end if;
    end loop;
  end if;
  if jsonb_typeof(content->'questions')='array' then
    for item in select value from jsonb_array_elements(content->'questions') loop
      if jsonb_typeof(item)<>'object' then continue; end if;
      if not coalesce(item->>'block'=any(known_blocks),false) then
        issues := issues||('unknown_block:'||coalesce(item->>'id',''));
      end if;
      if not coalesce(item->>'area'=any(known_areas),false) then
        issues := issues||('unknown_area:'||coalesce(item->>'id',''));
      end if;
    end loop;
  end if;
  if jsonb_typeof(content->'rules')='array' then
    for item in select value from jsonb_array_elements(content->'rules') loop
      if jsonb_typeof(item)<>'object' or jsonb_typeof(item->'then')<>'array' then continue; end if;
      for target in select value from jsonb_array_elements_text(item->'then') loop
        if not coalesce(target=any(known_questions),false) then
          issues := issues||('unknown_question:'||target);
        end if;
      end loop;
    end loop;
  end if;
  return issues[1:20];
end$$;

