-- Kontrakt (product owner, 2026-11-30), part of the paid package Styrelse &
-- ekonomi (entitlement module.economy, see internal.board_economy_access):
-- the club's contracts with players and leaders.
--
--   templates    the club keeps contract templates (player, leader, other)
--                with placeholders; the app fills one in for a person and
--                keeps the text on the contract;
--   contract     the person, kind, team, role, period, compensation, terms,
--                the contract text and internal notes. Draft -> signed ->
--                terminated; the overview shows active, upcoming, expiring
--                (60 days) and ended from the dates;
--   files        the PDF made from the text and the signed scan, in a
--                private bucket; RLS on storage.objects checks every file;
--   who          club administrators and the board (board.read reads,
--                board.manage or economy.manage also writes). The person
--                reads their own signed and ended contracts with the
--                generated and signed files, never drafts or the notes;
--   package      without it nothing is read or written; after it ended,
--                everything is read and nothing changes;
--   erasure      an erased person's drafts go; signed contracts are records
--                and stay.

create table core.contract_templates(
 id uuid primary key,
 club_id uuid not null references core.clubs(id),
 kind text not null check(kind in('player','leader','other')),
 title text not null check(length(btrim(title)) between 1 and 120),
 body text not null default '' check(length(body)<=30000),
 archived boolean not null default false,
 updated_by uuid,
 updated_at timestamptz not null default now(),
 revision bigint not null default 1 check(revision>0)
);
create index contract_templates_club on core.contract_templates(club_id,kind);
alter table core.contract_templates enable row level security;
revoke all on core.contract_templates from public,anon,authenticated;

create table core.contracts(
 id uuid primary key,
 club_id uuid not null references core.clubs(id),
 club_person_id uuid not null references core.club_people(id) on delete cascade,
 kind text not null check(kind in('player','leader','other')),
 title text not null check(length(btrim(title)) between 1 and 160),
 team_id uuid references core.teams(id) on delete set null,
 role_title text not null default '' check(length(role_title)<=120),
 starts_on date not null,
 ends_on date check(ends_on>=starts_on),
 compensation_kr integer check(compensation_kr between 0 and 10000000),
 compensation_period text check(compensation_period in('once','match','month','season','year')),
 terms text not null default '' check(length(terms)<=4000),
 body text not null default '' check(length(body)<=30000),
 template_id uuid references core.contract_templates(id) on delete set null,
 notes text not null default '' check(length(notes)<=4000),
 state text not null default 'draft' check(state in('draft','signed','terminated')),
 signed_on date,
 terminated_on date,
 created_by uuid not null,
 created_at timestamptz not null default now(),
 updated_by uuid not null,
 updated_at timestamptz not null default now(),
 revision bigint not null default 1 check(revision>0),
 check((compensation_kr is null)=(compensation_period is null))
);
create index contracts_club on core.contracts(club_id,state,ends_on);
create index contracts_person on core.contracts(club_person_id);
alter table core.contracts enable row level security;
revoke all on core.contracts from public,anon,authenticated;

create table core.contract_files(
 id uuid primary key,
 club_id uuid not null references core.clubs(id),
 contract_id uuid not null references core.contracts(id) on delete cascade,
 bucket_id text not null default 'contract-files' check(bucket_id='contract-files'),
 object_key text not null unique,
 kind text not null check(kind in('generated','signed','attachment')),
 original_name text not null check(length(original_name) between 1 and 160),
 mime_type text not null,
 size_bytes bigint not null check(size_bytes between 1 and 20971520),
 state text not null default 'staged' check(state in('staged','active')),
 created_by uuid not null,
 created_at timestamptz not null default now()
);
create index contract_files_contract on core.contract_files(contract_id,state);
alter table core.contract_files enable row level security;
revoke all on core.contract_files from public,anon,authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('contract-files','contract-files',false,20971520,array['application/pdf','image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;

-- Reads every contract in the club; with [edit] also writes. The package
-- is checked by the callers.
create function internal.contract_reader(target_club_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and (internal.actor_manages_club(target_club_id)
  or internal.actor_has_capability(target_club_id,null,'board.read')
  or internal.actor_has_capability(target_club_id,null,'board.manage')
  or internal.actor_has_capability(target_club_id,null,'economy.manage'))
$$;
create function internal.contract_editor(target_club_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and (internal.actor_manages_club(target_club_id)
  or internal.actor_has_capability(target_club_id,null,'board.manage')
  or internal.actor_has_capability(target_club_id,null,'economy.manage'))
$$;

create function internal.require_contracts(target_club_id uuid,edit boolean)
returns void language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 if not (case when edit then internal.contract_editor(target_club_id) else internal.contract_reader(target_club_id) end) then
  raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_board_economy(target_club_id,edit);
end$$;

-- Active, upcoming, expiring (within 60 days), ended, draft or terminated.
create function internal.contract_status(c core.contracts)
returns text language sql stable set search_path='' as $$
 select case
  when c.state='draft' then 'draft'
  when c.state='terminated' then 'terminated'
  when c.starts_on>current_date then 'upcoming'
  when c.ends_on is not null and c.ends_on<current_date then 'ended'
  when c.ends_on is not null and c.ends_on<=current_date+60 then 'expiring'
  else 'active' end
$$;

create function internal.contract_file_json(f core.contract_files)
returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object('id',f.id,'kind',f.kind,'name',f.original_name,'mime_type',f.mime_type,
  'size_bytes',f.size_bytes,'object_key',f.object_key,'created_at',f.created_at)
$$;

-- [details] adds the text, terms, notes and files (the overview leaves them out).
create function internal.contract_json(c core.contracts,details boolean,own boolean)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',c.id,'person_id',c.club_person_id,
  'name',(select p.display_name from core.club_people p where p.id=c.club_person_id),
  'kind',c.kind,'title',c.title,'team_id',c.team_id,
  'team_name',(select t.name from core.teams t where t.id=c.team_id),
  'role_title',c.role_title,'starts_on',c.starts_on,'ends_on',c.ends_on,
  'compensation_kr',c.compensation_kr,'compensation_period',c.compensation_period,
  'state',c.state,'status',internal.contract_status(c),'signed_on',c.signed_on,'terminated_on',c.terminated_on,
  'template_id',c.template_id,'updated_at',c.updated_at,'revision',c.revision,
  'has_signed_file',exists(select 1 from core.contract_files f where f.contract_id=c.id and f.kind='signed' and f.state='active'))
 || case when details then jsonb_build_object('terms',c.terms,'body',c.body,
  'notes',case when own then null else c.notes end,
  'files',coalesce((select jsonb_agg(internal.contract_file_json(f) order by f.created_at)
   from core.contract_files f where f.contract_id=c.id and f.state='active'
    and (not own or f.kind in('generated','signed'))),'[]'::jsonb)) else '{}'::jsonb end
$$;

create function internal.contract_audit(c core.contracts,command text)
returns void language sql security definer set search_path='' as $$
 insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,aggregate_revision,metadata)
 values(c.club_id,auth.uid(),command,'contract',c.id,c.revision,
  jsonb_build_object('club_person_id',c.club_person_id,'kind',c.kind,'state',c.state))
$$;

-- The overview: every contract, the templates, and the people and teams to
-- pick from (active players and leaders, with their teams).
create function internal.list_contracts_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform internal.require_contracts(target_club_id,false);
 return jsonb_build_object(
  'can_edit',internal.contract_editor(target_club_id) and internal.board_economy_access(target_club_id)='write',
  'club_name',(select c.name from core.clubs c where c.id=target_club_id),
  'contracts',coalesce((select jsonb_agg(internal.contract_json(c,false,false)
    order by c.ends_on nulls last,c.starts_on desc,c.id)
   from core.contracts c where c.club_id=target_club_id),'[]'::jsonb),
  'templates',coalesce((select jsonb_agg(jsonb_build_object('id',t.id,'kind',t.kind,'title',t.title,'body',t.body,
    'archived',t.archived,'revision',t.revision) order by t.archived,t.kind,t.title)
   from core.contract_templates t where t.club_id=target_club_id),'[]'::jsonb),
  'teams',coalesce((select jsonb_agg(jsonb_build_object('id',t.id,'name',t.name) order by t.name)
   from core.teams t where t.club_id=target_club_id and t.status='active'),'[]'::jsonb),
  'people',coalesce((select jsonb_agg(jsonb_build_object('person_id',picked.id,'name',picked.display_name,
    'roles',picked.roles) order by picked.display_name,picked.id)
   from (select p.id,p.display_name,jsonb_agg(distinct jsonb_build_object('role',a.role_package,'team_id',a.team_id)) roles
    from core.club_people p join core.assignments a on a.club_person_id=p.id and a.club_id=p.club_id
    where p.club_id=target_club_id and p.status='active' and a.state='active' and a.role_package in('player','leader')
     and a.starts_at<=now() and (a.ends_at is null or a.ends_at>now())
    group by p.id,p.display_name) picked),'[]'::jsonb));
end$$;

create function internal.get_contract_for_actor(target_contract_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare c core.contracts;
begin
 select * into c from core.contracts x where x.id=target_contract_id;
 if c.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(c.club_id,false);
 return internal.contract_json(c,true,false);
end$$;

-- A new contract when [expected_revision] is null; the caller chooses the id.
create function internal.save_contract_for_actor(target_club_id uuid,target_contract_id uuid,expected_revision bigint,
 new_person_id uuid,new_kind text,new_title text,new_team_id uuid,new_role_title text,new_starts_on date,new_ends_on date,
 new_compensation_kr integer,new_compensation_period text,new_terms text,new_body text,new_template_id uuid,new_notes text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare c core.contracts;
begin
 perform internal.require_contracts(target_club_id,true);
 if target_contract_id is null or new_kind is null or new_kind not in('player','leader','other')
   or length(btrim(coalesce(new_title,''))) not between 1 and 160 or length(coalesce(new_role_title,''))>120
   or length(coalesce(new_terms,''))>4000 or length(coalesce(new_body,''))>30000 or length(coalesce(new_notes,''))>4000 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 if new_starts_on is null or new_starts_on not between date '2000-01-01' and current_date+3660
   or (new_ends_on is not null and new_ends_on<new_starts_on) then
  raise invalid_parameter_value using message='invalid_dates'; end if;
 if (new_compensation_kr is null)<>(new_compensation_period is null) or new_compensation_kr not between 0 and 10000000
   or new_compensation_period not in('once','match','month','season','year') then
  raise invalid_parameter_value using message='invalid_compensation'; end if;
 if not exists(select 1 from core.club_people p where p.id=new_person_id and p.club_id=target_club_id) then
  raise check_violation using message='invalid_person'; end if;
 if new_team_id is not null and not exists(select 1 from core.teams t where t.id=new_team_id and t.club_id=target_club_id) then
  raise check_violation using message='invalid_team'; end if;
 if new_template_id is not null and not exists(select 1 from core.contract_templates t
   where t.id=new_template_id and t.club_id=target_club_id) then
  raise check_violation using message='invalid_template'; end if;
 perform pg_advisory_xact_lock(hashtextextended('contract:'||target_contract_id::text,0));
 select * into c from core.contracts x where x.id=target_contract_id for update;
 if c.id is not null and c.club_id<>target_club_id then raise insufficient_privilege using message='not_found'; end if;
 if (c.id is null and expected_revision is not null) or (c.id is not null and not (c.revision is not distinct from expected_revision
   or (expected_revision is null and c.revision=1 and c.created_by=auth.uid()))) then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if c.state='terminated' then raise check_violation using message='contract_terminated'; end if;
 if c.id is not null and c.state<>'draft' and c.club_person_id<>new_person_id then
  raise check_violation using message='person_locked'; end if;
 if c.id is null then
  insert into core.contracts(id,club_id,club_person_id,kind,title,team_id,role_title,starts_on,ends_on,compensation_kr,
   compensation_period,terms,body,template_id,notes,created_by,updated_by)
  values(target_contract_id,target_club_id,new_person_id,new_kind,btrim(new_title),new_team_id,btrim(coalesce(new_role_title,'')),
   new_starts_on,new_ends_on,new_compensation_kr,new_compensation_period,coalesce(new_terms,''),coalesce(new_body,''),
   new_template_id,coalesce(new_notes,''),auth.uid(),auth.uid()) returning * into c;
  perform internal.contract_audit(c,'contract.created.v1');
 else
  update core.contracts x set club_person_id=new_person_id,kind=new_kind,title=btrim(new_title),team_id=new_team_id,
   role_title=btrim(coalesce(new_role_title,'')),starts_on=new_starts_on,ends_on=new_ends_on,
   compensation_kr=new_compensation_kr,compensation_period=new_compensation_period,terms=coalesce(new_terms,''),
   body=coalesce(new_body,''),template_id=new_template_id,notes=coalesce(new_notes,''),updated_by=auth.uid(),
   updated_at=now(),revision=x.revision+1 where x.id=c.id returning * into c;
  if c.state<>'draft' then perform internal.contract_audit(c,'contract.changed.v1'); end if;
 end if;
 return jsonb_build_object('id',c.id,'revision',c.revision);
end$$;

-- signed (on [on_date]), terminated (on [on_date]) or back to draft.
create function internal.set_contract_state_for_actor(target_contract_id uuid,expected_revision bigint,new_state text,
 on_date date)
returns jsonb language plpgsql security definer set search_path='' as $$
declare c core.contracts;
begin
 select * into c from core.contracts x where x.id=target_contract_id for update;
 if c.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(c.club_id,true);
 if c.revision is distinct from expected_revision then raise sqlstate 'PT409' using message='stale_revision'; end if;
 if new_state not in('draft','signed','terminated') or (new_state<>'draft' and (on_date is null
   or on_date not between date '2000-01-01' and current_date+366)) then
  raise invalid_parameter_value using message='invalid_input'; end if;
 if not ((c.state='draft' and new_state='signed') or (c.state='signed' and new_state in('draft','terminated'))
   or (c.state='terminated' and new_state='signed')) then
  raise check_violation using message='invalid_state'; end if;
 update core.contracts x set state=new_state,
  signed_on=case when new_state='signed' and c.state='draft' then on_date when new_state='draft' then null else x.signed_on end,
  terminated_on=case when new_state='terminated' then on_date else null end,
  updated_by=auth.uid(),updated_at=now(),revision=x.revision+1 where x.id=c.id returning * into c;
 perform internal.contract_audit(c,'contract.'||new_state||'.v1');
 return jsonb_build_object('id',c.id,'revision',c.revision);
end$$;

-- Only drafts are deleted; a signed contract is terminated instead.
create function internal.delete_contract_for_actor(target_contract_id uuid,expected_revision bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
declare c core.contracts; keys jsonb;
begin
 select * into c from core.contracts x where x.id=target_contract_id for update;
 if c.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(c.club_id,true);
 if c.revision is distinct from expected_revision then raise sqlstate 'PT409' using message='stale_revision'; end if;
 if c.state<>'draft' then raise check_violation using message='not_draft'; end if;
 perform internal.contract_audit(c,'contract.deleted.v1');
 -- The files' objects, for the app to remove from storage.
 select coalesce(jsonb_agg(f.object_key),'[]'::jsonb) into keys from core.contract_files f where f.contract_id=c.id;
 delete from core.contracts x where x.id=c.id;
 return jsonb_build_object('object_keys',keys);
end$$;

create function internal.save_contract_template_for_actor(target_club_id uuid,target_template_id uuid,expected_revision bigint,
 new_kind text,new_title text,new_body text,new_archived boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare t core.contract_templates;
begin
 perform internal.require_contracts(target_club_id,true);
 if target_template_id is null or new_kind not in('player','leader','other')
   or length(btrim(coalesce(new_title,''))) not between 1 and 120 or length(coalesce(new_body,''))>30000 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 select * into t from core.contract_templates x where x.id=target_template_id for update;
 if t.id is not null and t.club_id<>target_club_id then raise insufficient_privilege using message='not_found'; end if;
 if (t.id is null and expected_revision is not null) or (t.id is not null and not (t.revision is not distinct from expected_revision
   or (expected_revision is null and t.revision=1))) then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if t.id is null then
  insert into core.contract_templates(id,club_id,kind,title,body,archived,updated_by)
  values(target_template_id,target_club_id,new_kind,btrim(new_title),coalesce(new_body,''),coalesce(new_archived,false),auth.uid())
  returning * into t;
 else
  update core.contract_templates x set kind=new_kind,title=btrim(new_title),body=coalesce(new_body,''),
   archived=coalesce(new_archived,false),updated_by=auth.uid(),updated_at=now(),revision=x.revision+1
  where x.id=t.id returning * into t;
 end if;
 return jsonb_build_object('id',t.id,'revision',t.revision);
end$$;

-- Files: staged here, uploaded by the app under RLS, then finalized.
create function internal.stage_contract_file_for_actor(target_contract_id uuid,target_file_id uuid,new_kind text,
 new_name text,new_mime_type text,new_size bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
declare c core.contracts; f core.contract_files; clean text:=btrim(coalesce(new_name,''));
begin
 select * into c from core.contracts x where x.id=target_contract_id;
 if c.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(c.club_id,true);
 select * into f from core.contract_files x where x.id=target_file_id;
 if f.id is not null then
  if f.contract_id<>c.id or f.created_by<>auth.uid() or f.size_bytes<>new_size then
   raise unique_violation using message='file_id_reused'; end if;
  return jsonb_build_object('file_id',f.id,'bucket_id',f.bucket_id,'object_key',f.object_key,'state',f.state);
 end if;
 if target_file_id is null or new_kind not in('generated','signed','attachment') or length(clean) not between 1 and 160
   or new_size not between 1 and 20971520 or new_mime_type not in('application/pdf','image/jpeg','image/png','image/webp') then
  raise invalid_parameter_value using message='invalid_file'; end if;
 if (select count(*) from core.contract_files x where x.contract_id=c.id)>=20 then
  raise check_violation using message='too_many_files'; end if;
 insert into core.contract_files(id,club_id,contract_id,object_key,kind,original_name,mime_type,size_bytes,created_by)
 values(target_file_id,c.club_id,c.id,c.club_id::text||'/'||c.id::text||'/'||target_file_id::text,new_kind,clean,
  new_mime_type,new_size,auth.uid()) returning * into f;
 return jsonb_build_object('file_id',f.id,'bucket_id',f.bucket_id,'object_key',f.object_key,'state',f.state);
end$$;

create function internal.finalize_contract_file_for_actor(target_file_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare f core.contract_files;
begin
 select * into f from core.contract_files x where x.id=target_file_id for update;
 if f.id is null or f.created_by<>auth.uid() then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(f.club_id,true);
 if f.state='staged' then
  if not exists(select 1 from storage.objects o where o.bucket_id=f.bucket_id and o.name=f.object_key
    and (o.metadata->>'size')::bigint=f.size_bytes) then
   raise invalid_parameter_value using message='upload_missing'; end if;
  update core.contract_files x set state='active' where x.id=f.id returning * into f;
 end if;
 return internal.contract_file_json(f);
end$$;

-- Returns the object key, for the app to remove the object.
create function internal.delete_contract_file_for_actor(target_file_id uuid)
returns text language plpgsql security definer set search_path='' as $$
declare f core.contract_files;
begin
 select * into f from core.contract_files x where x.id=target_file_id for update;
 if f.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(f.club_id,true);
 delete from core.contract_files x where x.id=f.id;
 return f.object_key;
end$$;

-- The person's own signed and ended contracts.
create function internal.list_my_contracts_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 perform internal.require_board_economy(target_club_id,false);
 return coalesce((select jsonb_agg(internal.contract_json(c,true,true) order by c.starts_on desc,c.id)
  from core.contracts c where c.club_id=target_club_id and c.state<>'draft'
   and internal.actor_owns_club_person(c.club_id,c.club_person_id)),'[]'::jsonb);
end$$;

-- Storage: readers and the person (own, not draft, generated or signed);
-- editors upload staged files and delete.
create function internal.actor_can_read_contract_object(target_bucket text,target_key text)
returns boolean language sql stable security definer set search_path='' as $$
 select target_bucket='contract-files' and exists(select 1 from core.contract_files f
  join core.contracts c on c.id=f.contract_id
  where f.bucket_id=target_bucket and f.object_key=target_key
   and internal.board_economy_access(c.club_id)<>'none'
   and (internal.contract_reader(c.club_id) or (c.state<>'draft' and f.kind in('generated','signed') and f.state='active'
    and internal.actor_owns_club_person(c.club_id,c.club_person_id))))
$$;
create function internal.actor_can_write_contract_object(target_bucket text,target_key text,staged_only boolean)
returns boolean language sql stable security definer set search_path='' as $$
 select target_bucket='contract-files' and exists(select 1 from core.contract_files f
  where f.bucket_id=target_bucket and f.object_key=target_key and (not staged_only or (f.state='staged' and f.created_by=auth.uid()))
   and internal.contract_editor(f.club_id) and internal.board_economy_access(f.club_id)='write')
  -- A deleted file's row is gone; its object goes with an editor's delete.
  or (not staged_only and target_bucket='contract-files'
   and split_part(target_key,'/',1) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
   and not exists(select 1 from core.contract_files f where f.object_key=target_key)
   and internal.contract_editor(split_part(target_key,'/',1)::uuid)
   and internal.board_economy_access(split_part(target_key,'/',1)::uuid)='write')
$$;
create policy contract_files_insert on storage.objects for insert to authenticated with check(
 bucket_id='contract-files' and owner_id=(select auth.uid()::text)
 and internal.actor_can_write_contract_object(bucket_id,name,true));
create policy contract_files_select on storage.objects for select to authenticated using(
 bucket_id='contract-files' and internal.actor_can_read_contract_object(bucket_id,name));
create policy contract_files_delete on storage.objects for delete to authenticated using(
 bucket_id='contract-files' and internal.actor_can_write_contract_object(bucket_id,name,false));

create function internal.erase_contract_drafts()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 delete from core.contracts where club_person_id=new.id and state='draft';
 return null;
end$$;
create trigger erase_contract_drafts after update of provenance on core.club_people
 for each row when (new.provenance='anonymized' and old.provenance is distinct from new.provenance)
 execute function internal.erase_contract_drafts();

create function api.list_contracts(target_club_id uuid) returns jsonb language sql stable security invoker
 set search_path='' as $$select internal.list_contracts_for_actor(target_club_id)$$;
create function api.get_contract(target_contract_id uuid) returns jsonb language sql stable security invoker
 set search_path='' as $$select internal.get_contract_for_actor(target_contract_id)$$;
create function api.save_contract(target_club_id uuid,target_contract_id uuid,expected_revision bigint,
 new_person_id uuid,new_kind text,new_title text,new_team_id uuid,new_role_title text,new_starts_on date,new_ends_on date,
 new_compensation_kr integer,new_compensation_period text,new_terms text,new_body text,new_template_id uuid,new_notes text)
 returns jsonb language sql security invoker set search_path='' as $$select internal.save_contract_for_actor(target_club_id,
 target_contract_id,expected_revision,new_person_id,new_kind,new_title,new_team_id,new_role_title,new_starts_on,new_ends_on,
 new_compensation_kr,new_compensation_period,new_terms,new_body,new_template_id,new_notes)$$;
create function api.set_contract_state(target_contract_id uuid,expected_revision bigint,new_state text,on_date date)
 returns jsonb language sql security invoker set search_path='' as
 $$select internal.set_contract_state_for_actor(target_contract_id,expected_revision,new_state,on_date)$$;
create function api.delete_contract(target_contract_id uuid,expected_revision bigint) returns jsonb language sql
 security invoker set search_path='' as $$select internal.delete_contract_for_actor(target_contract_id,expected_revision)$$;
create function api.save_contract_template(target_club_id uuid,target_template_id uuid,expected_revision bigint,
 new_kind text,new_title text,new_body text,new_archived boolean) returns jsonb language sql security invoker
 set search_path='' as $$select internal.save_contract_template_for_actor(target_club_id,target_template_id,
 expected_revision,new_kind,new_title,new_body,new_archived)$$;
create function api.stage_contract_file(target_contract_id uuid,target_file_id uuid,new_kind text,new_name text,
 new_mime_type text,new_size bigint) returns jsonb language sql security invoker set search_path='' as
 $$select internal.stage_contract_file_for_actor(target_contract_id,target_file_id,new_kind,new_name,new_mime_type,new_size)$$;
create function api.finalize_contract_file(target_file_id uuid) returns jsonb language sql security invoker
 set search_path='' as $$select internal.finalize_contract_file_for_actor(target_file_id)$$;
create function api.delete_contract_file(target_file_id uuid) returns text language sql security invoker
 set search_path='' as $$select internal.delete_contract_file_for_actor(target_file_id)$$;
create function api.list_my_contracts(target_club_id uuid) returns jsonb language sql stable security invoker
 set search_path='' as $$select internal.list_my_contracts_for_actor(target_club_id)$$;

revoke all on function internal.contract_reader(uuid),internal.contract_editor(uuid),internal.require_contracts(uuid,boolean),
 internal.contract_status(core.contracts),internal.contract_file_json(core.contract_files),
 internal.contract_json(core.contracts,boolean,boolean),internal.contract_audit(core.contracts,text),
 internal.list_contracts_for_actor(uuid),internal.get_contract_for_actor(uuid),
 internal.save_contract_for_actor(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text),
 internal.set_contract_state_for_actor(uuid,bigint,text,date),internal.delete_contract_for_actor(uuid,bigint),
 internal.save_contract_template_for_actor(uuid,uuid,bigint,text,text,text,boolean),
 internal.stage_contract_file_for_actor(uuid,uuid,text,text,text,bigint),internal.finalize_contract_file_for_actor(uuid),
 internal.delete_contract_file_for_actor(uuid),internal.list_my_contracts_for_actor(uuid),
 internal.actor_can_read_contract_object(text,text),internal.actor_can_write_contract_object(text,text,boolean),
 internal.erase_contract_drafts(),
 api.list_contracts(uuid),api.get_contract(uuid),
 api.save_contract(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text),
 api.set_contract_state(uuid,bigint,text,date),api.delete_contract(uuid,bigint),
 api.save_contract_template(uuid,uuid,bigint,text,text,text,boolean),
 api.stage_contract_file(uuid,uuid,text,text,text,bigint),api.finalize_contract_file(uuid),
 api.delete_contract_file(uuid),api.list_my_contracts(uuid)
 from public,anon,authenticated;
grant execute on function internal.list_contracts_for_actor(uuid),internal.get_contract_for_actor(uuid),
 internal.save_contract_for_actor(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text),
 internal.set_contract_state_for_actor(uuid,bigint,text,date),internal.delete_contract_for_actor(uuid,bigint),
 internal.save_contract_template_for_actor(uuid,uuid,bigint,text,text,text,boolean),
 internal.stage_contract_file_for_actor(uuid,uuid,text,text,text,bigint),internal.finalize_contract_file_for_actor(uuid),
 internal.delete_contract_file_for_actor(uuid),internal.list_my_contracts_for_actor(uuid),
 internal.actor_can_read_contract_object(text,text),internal.actor_can_write_contract_object(text,text,boolean),
 api.list_contracts(uuid),api.get_contract(uuid),
 api.save_contract(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text),
 api.set_contract_state(uuid,bigint,text,date),api.delete_contract(uuid,bigint),
 api.save_contract_template(uuid,uuid,bigint,text,text,text,boolean),
 api.stage_contract_file(uuid,uuid,text,text,text,bigint),api.finalize_contract_file(uuid),
 api.delete_contract_file(uuid),api.list_my_contracts(uuid)
 to authenticated;
