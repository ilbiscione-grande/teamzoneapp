-- Kontrakt (product owner, 2026-12-02): contracts with minors. A person
-- under 18 may have a contract, but a guardian signs it and may read it.
--
--   minor      a contract is for a minor when the person is under 18 the
--              day it starts. With only a birth year known, a person who
--              turns 18 that year counts as one (better asked once too
--              often). Unknown without a birth date or year.
--   signing    a minor's contract is marked signed only when the board says
--              a guardian has signed it too; that is kept on the contract
--              and in its history. Back to draft clears it.
--   reading    the child's active guardians (core.guardian_relations) read
--              the signed and ended contracts in Mina kontrakt as the child
--              does: never drafts, internal notes or attachments, and only
--              while the child is surely under 18.

alter table core.contracts add column guardian_signed boolean not null default false;

-- Whether the person is under 18 on [day]: null when unknown. [surely]
-- counts a birth year alone only when the person cannot have turned 18.
create function internal.person_minor_on(target_person_id uuid,day date,surely boolean)
returns boolean language sql stable security definer set search_path='' as $$
 select case
  when p.birth_date is not null then day<(p.birth_date+interval '18 years')::date
  when p.birth_year is not null then
   case when surely then extract(year from day)::integer-p.birth_year<18
    else extract(year from day)::integer-p.birth_year<=18 end
  end
 from core.club_people p where p.id=target_person_id
$$;

-- The signed-in person reads a contract for [target_person_id] as its
-- person: their own, or as an active guardian of a child surely under 18.
create function internal.actor_reads_contract_as_person(target_club_id uuid,target_person_id uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select internal.actor_owns_club_person(target_club_id,target_person_id)
  or (coalesce(internal.person_minor_on(target_person_id,current_date,true),false) and exists(
   select 1 from core.guardian_relations r
   where r.club_id=target_club_id and r.child_person_id=target_person_id and r.state='active'
    and r.starts_at<=now() and (r.ends_at is null or r.ends_at>now())
    and internal.actor_owns_club_person(target_club_id,r.guardian_person_id)))
$$;

create or replace function internal.contract_json(c core.contracts,details boolean,own boolean)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',c.id,'person_id',c.club_person_id,
  'name',(select p.display_name from core.club_people p where p.id=c.club_person_id),
  'kind',c.kind,'title',c.title,'team_id',c.team_id,
  'team_name',(select t.name from core.teams t where t.id=c.team_id),
  'role_title',c.role_title,'starts_on',c.starts_on,'ends_on',c.ends_on,
  'compensation_kr',c.compensation_kr,'compensation_period',c.compensation_period,
  'state',c.state,'status',internal.contract_status(c),'signed_on',c.signed_on,'terminated_on',c.terminated_on,
  'template_id',c.template_id,'updated_at',c.updated_at,'revision',c.revision,'benefits',c.benefits,
  'minor',internal.person_minor_on(c.club_person_id,c.starts_on,false),'guardian_signed',c.guardian_signed,
  'has_signed_file',exists(select 1 from core.contract_files f where f.contract_id=c.id and f.kind='signed' and f.state='active'))
 || case when details then jsonb_build_object('terms',c.terms,'body',c.body,
  'notes',case when own then null else c.notes end,
  'guardians',case when own then null else internal.club_person_guardian_names(c.club_id,c.club_person_id) end,
  'files',coalesce((select jsonb_agg(internal.contract_file_json(f) order by f.created_at)
   from core.contract_files f where f.contract_id=c.id and f.state='active'
    and (not own or f.kind in('generated','signed'))),'[]'::jsonb)) else '{}'::jsonb end
$$;

-- signed (on [on_date]), terminated (on [on_date]) or back to draft. A
-- minor's contract is signed only with [guardian_signed].
create function internal.set_contract_state_for_actor(target_contract_id uuid,expected_revision bigint,new_state text,
 on_date date,guardian_signed boolean)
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
 if new_state='signed' and not c.guardian_signed and not coalesce(guardian_signed,false)
   and coalesce(internal.person_minor_on(c.club_person_id,c.starts_on,false),false) then
  raise check_violation using message='guardian_signature_missing'; end if;
 perform set_config('teamzone.contract_reason','',true);
 update core.contracts x set state=new_state,
  signed_on=case when new_state='signed' and c.state='draft' then on_date when new_state='draft' then null else x.signed_on end,
  terminated_on=case when new_state='terminated' then on_date else null end,
  guardian_signed=case when new_state='draft' then false
   when new_state='signed' and coalesce(set_contract_state_for_actor.guardian_signed,false) then true
   else x.guardian_signed end,
  updated_by=auth.uid(),updated_at=now(),revision=x.revision+1 where x.id=c.id returning * into c;
 perform internal.contract_audit(c,'contract.'||new_state||'.v1');
 return jsonb_build_object('id',c.id,'revision',c.revision);
end$$;

-- From app versions before this: no guardian's signature said.
create or replace function internal.set_contract_state_for_actor(target_contract_id uuid,expected_revision bigint,
 new_state text,on_date date)
returns jsonb language sql security definer set search_path='' as $$
 select internal.set_contract_state_for_actor(target_contract_id,expected_revision,new_state,on_date,false)
$$;

-- The person's own signed and ended contracts, and those of children the
-- person is a guardian of (for_child).
create or replace function internal.list_my_contracts_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 perform internal.require_board_economy(target_club_id,false);
 return coalesce((select jsonb_agg(internal.contract_json(c,true,true)
   || jsonb_build_object('for_child',not internal.actor_owns_club_person(c.club_id,c.club_person_id))
   order by c.starts_on desc,c.id)
  from core.contracts c where c.club_id=target_club_id and c.state<>'draft'
   and internal.actor_reads_contract_as_person(c.club_id,c.club_person_id)),'[]'::jsonb);
end$$;

create or replace function internal.actor_can_read_contract_object(target_bucket text,target_key text)
returns boolean language sql stable security definer set search_path='' as $$
 select target_bucket='contract-files' and (exists(select 1 from core.contract_files f
  join core.contracts c on c.id=f.contract_id
  where f.bucket_id=target_bucket and f.object_key=target_key
   and internal.board_economy_access(c.club_id)<>'none'
   and (internal.contract_reader(c.club_id) or (c.state<>'draft' and f.kind in('generated','signed') and f.state='active'
    and internal.actor_reads_contract_as_person(c.club_id,c.club_person_id))))
  or internal.actor_can_write_contract_object(target_bucket,target_key,false))
$$;

-- The guardian's signature in the history.
do $history$
declare def text; patched text;
begin
 def:=pg_get_functiondef('internal.log_contract_version()'::regprocedure);
 patched:=replace(def,'old.terminated_on is distinct from new.terminated_on)',
  'old.terminated_on is distinct from new.terminated_on),
   (15,''guardian_signed'',to_jsonb(old.guardian_signed),to_jsonb(new.guardian_signed),
     old.guardian_signed is distinct from new.guardian_signed)');
 if patched=def then raise exception 'log_contract_version not patched'; end if;
 execute patched;
end
$history$;

create function api.set_contract_state(target_contract_id uuid,expected_revision bigint,new_state text,on_date date,
 guardian_signed boolean) returns jsonb language sql security invoker set search_path='' as
 $$select internal.set_contract_state_for_actor(target_contract_id,expected_revision,new_state,on_date,guardian_signed)$$;

revoke all on function internal.person_minor_on(uuid,date,boolean),internal.actor_reads_contract_as_person(uuid,uuid),
 internal.set_contract_state_for_actor(uuid,bigint,text,date,boolean),
 api.set_contract_state(uuid,bigint,text,date,boolean)
 from public,anon,authenticated;
grant execute on function internal.set_contract_state_for_actor(uuid,bigint,text,date,boolean),
 api.set_contract_state(uuid,bigint,text,date,boolean)
 to authenticated;
notify pgrst, 'reload schema';
