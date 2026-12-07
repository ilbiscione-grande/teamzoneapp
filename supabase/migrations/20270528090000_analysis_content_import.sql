-- Live Analysis 2.0, step 4b (docs/implementation/live-analysis-2.md):
-- importing and exporting content packages.
--
-- * api.import_analysis_content(scope, team, content): a package becomes
--   active for the team (head coach: match.plan), the club (club.admin) or
--   everyone (TeamZone's support admins). The previous active version of
--   the same package at that level is retired, never changed: matches that
--   ran on it keep what they ran on.
-- * The server checks what it can without the app's validator: size,
--   schema version, the package's own key, version and scope, no unknown
--   top-level parts, unique ids, known rule types, and that questions and
--   rules refer to blocks, areas and questions that exist in the package
--   or in the active packages it layers on (global ← club ← team). The
--   app validates the whole layered content before it sends anything.
-- * api.list_analysis_content(team): the packages a team's matches use
--   (and earlier versions), with who may import at each level.
-- * api.export_analysis_content(package, team): one package's JSON.
-- * api.retire_analysis_content(package): back to the level below.
--
-- Additive: no table changes, nothing is deleted.

create or replace function internal.analysis_content_issues(
  target_scope text, target_club_id uuid, target_team_id uuid, content jsonb)
returns text[] language plpgsql stable security definer set search_path='' as $$
declare
  issues text[] := '{}';
  list_name text;
  item jsonb;
  ids text[];
  base jsonb;
  known_blocks text[]; known_areas text[]; known_questions text[];
  target text;
begin
  if content is null or jsonb_typeof(content)<>'object' then return array['not_object']; end if;
  if octet_length(content::text)>2097152 then issues := issues||'too_large'; end if;
  if content->'schema_version' is distinct from '1'::jsonb then issues := issues||'schema_version'; end if;
  if exists(select 1 from jsonb_object_keys(content) k where k not in ('$schema','schema_version','package','settings',
      'blocks','areas','factors','questions','rules','responses','principles')) then
    issues := issues||'unknown_part';
  end if;
  if jsonb_typeof(content->'package')<>'object'
      or coalesce(content#>>'{package,key}','') !~ '^[a-z0-9][a-z0-9_.-]{0,79}$' then
    issues := issues||'package_key';
  end if;
  if coalesce(content#>>'{package,version}','') !~ '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$' then
    issues := issues||'package_version';
  end if;
  if content#>>'{package,scope}' is distinct from target_scope then issues := issues||'package_scope'; end if;

  foreach list_name in array array['blocks','areas','factors','questions','rules','responses','principles'] loop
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
    issues := issues||'rule_type';
  end if;

  -- What the package may refer to: itself and the active layers under it.
  select coalesce(jsonb_agg(p.content),'[]') into base
  from core.analysis_content_packages p
  where p.status='active' and (
    (target_scope in ('club','team') and p.scope='global')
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

-- Who may change the packages at a level.
create or replace function internal.analysis_content_may_import(
  target_scope text, target_club_id uuid, target_team_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
  select case target_scope
    when 'global' then internal.actor_is_support_admin()
    when 'club' then internal.actor_has_capability(target_club_id,null,'club.admin')
    when 'team' then internal.actor_has_capability(target_club_id,target_team_id,'match.plan')
    else false end
$$;

-- Who may see a team's packages: those who analyse its matches, and the
-- club's Sportansvarig.
create or replace function internal.analysis_content_team(target_team_id uuid)
returns core.teams language plpgsql stable security definer set search_path='' as $$
declare team_row core.teams;
begin
  select * into team_row from core.teams where id=target_team_id;
  if not found or auth.uid() is null or not (
      internal.actor_has_capability(team_row.club_id,team_row.id,'match.analysis')
      or internal.actor_has_capability(team_row.club_id,team_row.id,'match.plan')
      or internal.actor_has_capability(team_row.club_id,null,'club.teams.read')
      or internal.actor_has_capability(team_row.club_id,null,'club.admin')) then
    raise exception 'analysis_content_forbidden' using errcode='42501';
  end if;
  return team_row;
end$$;

create or replace function api.import_analysis_content(p_scope text, p_team_id uuid, p_content jsonb)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  team_row core.teams;
  club uuid; team uuid;
  issues text[];
  saved core.analysis_content_packages;
begin
  if p_scope not in ('global','club','team') then raise exception 'analysis_content_scope' using errcode='22023'; end if;
  if p_scope<>'global' then
    team_row := internal.analysis_content_team(p_team_id);
    club := team_row.club_id;
    team := case when p_scope='team' then team_row.id end;
  end if;
  if not internal.analysis_content_may_import(p_scope,club,team_row.id) then
    raise exception 'analysis_content_forbidden' using errcode='42501';
  end if;
  issues := internal.analysis_content_issues(p_scope,club,team_row.id,p_content);
  if cardinality(issues)>0 then
    raise exception 'analysis_content_invalid' using errcode='22023', detail=array_to_string(issues,', ');
  end if;
  if exists(select 1 from core.analysis_content_packages p
      where p.scope=p_scope and p.club_id is not distinct from club and p.team_id is not distinct from team
        and p.package_key=p_content#>>'{package,key}' and p.version=p_content#>>'{package,version}') then
    raise exception 'analysis_content_version_exists' using errcode='23505';
  end if;
  update core.analysis_content_packages p set status='retired'
  where p.status='active' and p.scope=p_scope and p.club_id is not distinct from club
    and p.team_id is not distinct from team and p.package_key=p_content#>>'{package,key}';
  insert into core.analysis_content_packages(scope,club_id,team_id,package_key,version,schema_version,content,
      checksum,status,imported_by)
  values(p_scope,club,team,p_content#>>'{package,key}',p_content#>>'{package,version}',1,p_content,
    encode(sha256(convert_to(p_content::text,'UTF8')),'hex'),'active',auth.uid())
  returning * into saved;
  return jsonb_build_object('id',saved.id,'scope',saved.scope,'key',saved.package_key,'version',saved.version,
    'checksum',saved.checksum,'status',saved.status);
end$$;

create or replace function api.list_analysis_content(p_team_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare team_row core.teams;
begin
  team_row := internal.analysis_content_team(p_team_id);
  return jsonb_build_object(
    'may_import',jsonb_build_object(
      'global',internal.analysis_content_may_import('global',null,null),
      'club',internal.analysis_content_may_import('club',team_row.club_id,null),
      'team',internal.analysis_content_may_import('team',team_row.club_id,team_row.id)),
    'packages',coalesce((
      select jsonb_agg(jsonb_build_object('id',p.id,'scope',p.scope,'key',p.package_key,'version',p.version,
          'status',p.status,'checksum',p.checksum,'title',p.content#>'{package,title}',
          'imported_at',p.imported_at,'imported_by',pr.display_name)
        order by array_position(array['global','club','team'],p.scope),p.package_key,p.imported_at desc)
      from core.analysis_content_packages p left join core.profiles pr on pr.id=p.imported_by
      where p.status<>'draft' and (p.scope='global'
        or (p.scope='club' and p.club_id=team_row.club_id)
        or (p.scope='team' and p.team_id=team_row.id))),'[]'::jsonb));
end$$;

create or replace function api.export_analysis_content(p_package_id uuid, p_team_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare team_row core.teams; found jsonb;
begin
  team_row := internal.analysis_content_team(p_team_id);
  select p.content into found from core.analysis_content_packages p
  where p.id=p_package_id and p.status<>'draft' and (p.scope='global'
    or (p.scope='club' and p.club_id=team_row.club_id)
    or (p.scope='team' and p.team_id=team_row.id));
  if found is null then raise exception 'analysis_content_not_found' using errcode='P0002'; end if;
  return found;
end$$;

create or replace function api.retire_analysis_content(p_package_id uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare package_row core.analysis_content_packages;
begin
  select * into package_row from core.analysis_content_packages where id=p_package_id;
  if not found or not internal.analysis_content_may_import(package_row.scope,package_row.club_id,package_row.team_id) then
    raise exception 'analysis_content_forbidden' using errcode='42501';
  end if;
  update core.analysis_content_packages set status='retired' where id=p_package_id and status='active';
  return jsonb_build_object('id',p_package_id,'status','retired');
end$$;

revoke all on function
  internal.analysis_content_issues(text,uuid,uuid,jsonb), internal.analysis_content_may_import(text,uuid,uuid),
  internal.analysis_content_team(uuid), api.import_analysis_content(text,uuid,jsonb),
  api.list_analysis_content(uuid), api.export_analysis_content(uuid,uuid), api.retire_analysis_content(uuid)
from public, anon, authenticated;
grant execute on function
  api.import_analysis_content(text,uuid,jsonb), api.list_analysis_content(uuid),
  api.export_analysis_content(uuid,uuid), api.retire_analysis_content(uuid)
to authenticated;
