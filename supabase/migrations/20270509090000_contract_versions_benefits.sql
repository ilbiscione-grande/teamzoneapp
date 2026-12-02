-- Kontrakt (product owner, 2026-12-02): version history, benefits and
-- extending a contract.
--
--   history   every change to a contract is kept: who, when, what changed
--             (from and to) and, for a signed contract, why. A trigger
--             writes it, so every path is caught: saves, status changes and
--             old app versions alike. The contract text and the internal
--             notes are marked as changed without their contents.
--   benefits  a list of what the contract includes ("Fri utrustning",
--             "Gymkort"), picked from suggestions in the app or written by
--             hand, at most 40 of 1–200 characters. Shown as a bulleted list
--             and filled into {villkor} before the other terms. The person
--             sees them in Mina kontrakt.
--   extend    Förläng makes a draft from a signed contract with an end date:
--             the same person, terms and benefits, starting the day after it
--             ends and running as long. The draft links back to the contract
--             it extends, and a signed extension stops the end reminders for
--             the old one.

alter table core.contracts
 add column benefits jsonb not null default '[]'::jsonb
  check(jsonb_typeof(benefits)='array' and jsonb_array_length(benefits)<=40),
 add column extended_from uuid references core.contracts(id) on delete set null;
create index contracts_extended_from on core.contracts(extended_from) where extended_from is not null;

create table core.contract_versions(
 id bigint generated always as identity primary key,
 contract_id uuid not null references core.contracts(id) on delete cascade,
 club_id uuid not null,
 revision bigint not null,
 action text not null check(action in('created','extended','changed','signed','terminated','draft')),
 changes jsonb not null default '[]'::jsonb,
 reason text check(length(reason)<=500),
 changed_by uuid,
 changed_at timestamptz not null default now()
);
create index contract_versions_contract on core.contract_versions(contract_id,changed_at desc);
alter table core.contract_versions enable row level security;
revoke all on core.contract_versions from public,anon,authenticated;

-- The name the club knows the person by, else the profile's.
create function internal.contract_actor_name(target_club_id uuid,target_profile_id uuid)
returns text language sql stable security definer set search_path='' as $$
 select coalesce(
  (select p.display_name from core.person_account_links l join core.club_people p on p.id=l.club_person_id
   where l.club_id=target_club_id and l.profile_id=target_profile_id and l.state='active'
   order by l.club_person_id limit 1),
  (select nullif(btrim(pr.display_name),'') from core.profiles pr where pr.id=target_profile_id))
$$;

create function internal.log_contract_version()
returns trigger language plpgsql security definer set search_path='' as $$
declare changes jsonb:='[]'::jsonb; action text;
 reason text:=nullif(btrim(current_setting('teamzone.contract_reason',true)),'');
begin
 if tg_op='INSERT' then
  action:=case when new.extended_from is null then 'created' else 'extended' end;
 else
  action:=case when new.state<>old.state then new.state else 'changed' end;
  -- Short values from and to; the text and the notes only as changed.
  select coalesce(jsonb_agg(jsonb_build_object('field',f.field,'from',f.old_value,'to',f.new_value) order by f.n),'[]'::jsonb)
  into changes from (values
   (1,'person',to_jsonb((select p.display_name from core.club_people p where p.id=old.club_person_id)),
     to_jsonb((select p.display_name from core.club_people p where p.id=new.club_person_id)),
     old.club_person_id is distinct from new.club_person_id),
   (2,'kind',to_jsonb(old.kind),to_jsonb(new.kind),old.kind is distinct from new.kind),
   (3,'title',to_jsonb(old.title),to_jsonb(new.title),old.title is distinct from new.title),
   (4,'team',to_jsonb((select t.name from core.teams t where t.id=old.team_id)),
     to_jsonb((select t.name from core.teams t where t.id=new.team_id)),old.team_id is distinct from new.team_id),
   (5,'role_title',to_jsonb(old.role_title),to_jsonb(new.role_title),old.role_title is distinct from new.role_title),
   (6,'starts_on',to_jsonb(old.starts_on),to_jsonb(new.starts_on),old.starts_on is distinct from new.starts_on),
   (7,'ends_on',to_jsonb(old.ends_on),to_jsonb(new.ends_on),old.ends_on is distinct from new.ends_on),
   (8,'compensation',
     case when old.compensation_kr is null then 'null'::jsonb
      else jsonb_build_object('kr',old.compensation_kr,'period',old.compensation_period) end,
     case when new.compensation_kr is null then 'null'::jsonb
      else jsonb_build_object('kr',new.compensation_kr,'period',new.compensation_period) end,
     (old.compensation_kr,old.compensation_period) is distinct from (new.compensation_kr,new.compensation_period)),
   (9,'benefits',old.benefits,new.benefits,old.benefits is distinct from new.benefits),
   (10,'terms',to_jsonb(old.terms),to_jsonb(new.terms),old.terms is distinct from new.terms),
   (11,'body','null'::jsonb,'null'::jsonb,old.body is distinct from new.body),
   (12,'notes','null'::jsonb,'null'::jsonb,old.notes is distinct from new.notes),
   (13,'signed_on',to_jsonb(old.signed_on),to_jsonb(new.signed_on),old.signed_on is distinct from new.signed_on),
   (14,'terminated_on',to_jsonb(old.terminated_on),to_jsonb(new.terminated_on),
     old.terminated_on is distinct from new.terminated_on)
  ) f(n,field,old_value,new_value,differs) where f.differs;
  if action='changed' and changes='[]'::jsonb then return null; end if;
 end if;
 insert into core.contract_versions(contract_id,club_id,revision,action,changes,reason,changed_by)
 values(new.id,new.club_id,new.revision,action,changes,left(reason,500),coalesce(auth.uid(),new.updated_by));
 return null;
end$$;
create trigger log_contract_version after insert or update on core.contracts
 for each row execute function internal.log_contract_version();

-- What is known of the contracts made before the history: their creation.
insert into core.contract_versions(contract_id,club_id,revision,action,changed_by,changed_at)
select c.id,c.club_id,1,'created',c.created_by,c.created_at from core.contracts c;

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
  'has_signed_file',exists(select 1 from core.contract_files f where f.contract_id=c.id and f.kind='signed' and f.state='active'))
 || case when details then jsonb_build_object('terms',c.terms,'body',c.body,
  'notes',case when own then null else c.notes end,
  'files',coalesce((select jsonb_agg(internal.contract_file_json(f) order by f.created_at)
   from core.contract_files f where f.contract_id=c.id and f.state='active'
    and (not own or f.kind in('generated','signed'))),'[]'::jsonb)) else '{}'::jsonb end
$$;

-- A contract on its own, for the board: also the history and the contracts
-- it extends or is extended by.
create or replace function internal.get_contract_for_actor(target_contract_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare c core.contracts;
begin
 select * into c from core.contracts x where x.id=target_contract_id;
 if c.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(c.club_id,false);
 return internal.contract_json(c,true,false) || jsonb_build_object(
  'extended_from',c.extended_from,
  'extensions',coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'state',n.state,'starts_on',n.starts_on,
    'ends_on',n.ends_on) order by n.starts_on,n.id) from core.contracts n where n.extended_from=c.id),'[]'::jsonb),
  'versions',coalesce((select jsonb_agg(jsonb_build_object('at',v.changed_at,'action',v.action,'changes',v.changes,
    'reason',v.reason,'by',internal.contract_actor_name(c.club_id,v.changed_by)) order by v.changed_at desc,v.id desc)
   from (select * from core.contract_versions v where v.contract_id=c.id order by v.changed_at desc,v.id desc limit 200) v),
   '[]'::jsonb));
end$$;

-- Trimmed, without blanks or duplicates; null for a list that is not one.
create function internal.contract_benefits(raw jsonb)
returns jsonb language plpgsql immutable set search_path='' as $$
declare result jsonb:='[]'::jsonb; item jsonb; label text;
begin
 if raw is null then return '[]'::jsonb; end if;
 if jsonb_typeof(raw)<>'array' then return null; end if;
 for item in select value from jsonb_array_elements(raw) loop
  if jsonb_typeof(item)<>'string' then return null; end if;
  label:=regexp_replace(btrim(item #>> '{}'),'\s+',' ','g');
  if label='' then continue; end if;
  if length(label)>200 then return null; end if;
  if exists(select 1 from jsonb_array_elements_text(result) e where lower(e)=lower(label)) then continue; end if;
  result:=result||to_jsonb(label);
 end loop;
 if jsonb_array_length(result)>40 then return null; end if;
 return result;
end$$;

-- The save with benefits and, for a signed contract, why it changed. A new
-- contract when [expected_revision] is null; the caller chooses the id.
create function internal.save_contract_for_actor(target_club_id uuid,target_contract_id uuid,expected_revision bigint,
 new_person_id uuid,new_kind text,new_title text,new_team_id uuid,new_role_title text,new_starts_on date,new_ends_on date,
 new_compensation_kr integer,new_compensation_period text,new_terms text,new_body text,new_template_id uuid,new_notes text,
 new_benefits jsonb,change_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare c core.contracts; clean_benefits jsonb:=internal.contract_benefits(new_benefits);
begin
 perform internal.require_contracts(target_club_id,true);
 if target_contract_id is null or new_kind is null or new_kind not in('player','leader','other')
   or length(btrim(coalesce(new_title,''))) not between 1 and 160 or length(coalesce(new_role_title,''))>120
   or length(coalesce(new_terms,''))>4000 or length(coalesce(new_body,''))>30000 or length(coalesce(new_notes,''))>4000
   or length(coalesce(change_reason,''))>500 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 if clean_benefits is null then raise invalid_parameter_value using message='invalid_benefits'; end if;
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
 perform set_config('teamzone.contract_reason',coalesce(btrim(change_reason),''),true);
 if c.id is null then
  insert into core.contracts(id,club_id,club_person_id,kind,title,team_id,role_title,starts_on,ends_on,compensation_kr,
   compensation_period,terms,body,template_id,notes,benefits,created_by,updated_by)
  values(target_contract_id,target_club_id,new_person_id,new_kind,btrim(new_title),new_team_id,btrim(coalesce(new_role_title,'')),
   new_starts_on,new_ends_on,new_compensation_kr,new_compensation_period,coalesce(new_terms,''),coalesce(new_body,''),
   new_template_id,coalesce(new_notes,''),clean_benefits,auth.uid(),auth.uid()) returning * into c;
  perform internal.contract_audit(c,'contract.created.v1');
 else
  update core.contracts x set club_person_id=new_person_id,kind=new_kind,title=btrim(new_title),team_id=new_team_id,
   role_title=btrim(coalesce(new_role_title,'')),starts_on=new_starts_on,ends_on=new_ends_on,
   compensation_kr=new_compensation_kr,compensation_period=new_compensation_period,terms=coalesce(new_terms,''),
   body=coalesce(new_body,''),template_id=new_template_id,notes=coalesce(new_notes,''),benefits=clean_benefits,
   updated_by=auth.uid(),updated_at=now(),revision=x.revision+1 where x.id=c.id returning * into c;
  if c.state<>'draft' then perform internal.contract_audit(c,'contract.changed.v1'); end if;
 end if;
 perform set_config('teamzone.contract_reason','',true);
 return jsonb_build_object('id',c.id,'revision',c.revision);
end$$;

-- The save from app versions before benefits: the benefits stay as they are.
create or replace function internal.save_contract_for_actor(target_club_id uuid,target_contract_id uuid,expected_revision bigint,
 new_person_id uuid,new_kind text,new_title text,new_team_id uuid,new_role_title text,new_starts_on date,new_ends_on date,
 new_compensation_kr integer,new_compensation_period text,new_terms text,new_body text,new_template_id uuid,new_notes text)
returns jsonb language sql security definer set search_path='' as $$
 select internal.save_contract_for_actor(target_club_id,target_contract_id,expected_revision,new_person_id,new_kind,
  new_title,new_team_id,new_role_title,new_starts_on,new_ends_on,new_compensation_kr,new_compensation_period,new_terms,
  new_body,new_template_id,new_notes,
  coalesce((select c.benefits from core.contracts c where c.id=target_contract_id and c.club_id=target_club_id),'[]'::jsonb),
  null)
$$;

-- Förläng: a draft from a signed contract with an end date, from the day
-- after it ends and as long as it ran. [new_contract_id] is chosen by the
-- app; sent again it returns the same draft.
create function internal.extend_contract_for_actor(target_contract_id uuid,new_contract_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare c core.contracts; made core.contracts; first_day date; last_day date;
begin
 select * into c from core.contracts x where x.id=target_contract_id;
 if c.id is null then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_contracts(c.club_id,true);
 if new_contract_id is null then raise invalid_parameter_value using message='invalid_input'; end if;
 select * into made from core.contracts x where x.id=new_contract_id;
 if made.id is not null then
  if made.extended_from is distinct from c.id or made.created_by is distinct from auth.uid() then
   raise sqlstate 'PT409' using message='stale_revision'; end if;
  return jsonb_build_object('id',made.id,'revision',made.revision);
 end if;
 if c.state<>'signed' or c.ends_on is null then raise check_violation using message='not_extendable'; end if;
 first_day:=c.ends_on+1;
 last_day:=(first_day+age(c.ends_on+1,c.starts_on))::date-1;
 if last_day>current_date+3660 then raise invalid_parameter_value using message='invalid_dates'; end if;
 perform set_config('teamzone.contract_reason','',true);
 -- A text filled in from a template holds the old dates: it is filled in
 -- again from the template. A text written by hand is kept.
 insert into core.contracts(id,club_id,club_person_id,kind,title,team_id,role_title,starts_on,ends_on,compensation_kr,
  compensation_period,terms,body,template_id,notes,benefits,extended_from,created_by,updated_by)
 values(new_contract_id,c.club_id,c.club_person_id,c.kind,c.title,c.team_id,c.role_title,first_day,last_day,
  c.compensation_kr,c.compensation_period,c.terms,case when c.template_id is null then c.body else '' end,c.template_id,
  '',c.benefits,c.id,auth.uid(),auth.uid()) returning * into made;
 perform internal.contract_audit(made,'contract.created.v1');
 return jsonb_build_object('id',made.id,'revision',made.revision);
end$$;

create function api.save_contract(target_club_id uuid,target_contract_id uuid,expected_revision bigint,
 new_person_id uuid,new_kind text,new_title text,new_team_id uuid,new_role_title text,new_starts_on date,new_ends_on date,
 new_compensation_kr integer,new_compensation_period text,new_terms text,new_body text,new_template_id uuid,new_notes text,
 new_benefits jsonb,change_reason text)
 returns jsonb language sql security invoker set search_path='' as $$select internal.save_contract_for_actor(target_club_id,
 target_contract_id,expected_revision,new_person_id,new_kind,new_title,new_team_id,new_role_title,new_starts_on,new_ends_on,
 new_compensation_kr,new_compensation_period,new_terms,new_body,new_template_id,new_notes,new_benefits,change_reason)$$;
create function api.extend_contract(target_contract_id uuid,new_contract_id uuid) returns jsonb language sql
 security invoker set search_path='' as $$select internal.extend_contract_for_actor(target_contract_id,new_contract_id)$$;

-- A signed extension: the old contract's end is no news.
do $reminders$
begin
 if to_regprocedure('internal.remind_expiring_contracts()') is null then return; end if;
 execute $f$
create or replace function internal.remind_expiring_contracts() returns integer
language plpgsql security definer set search_path='' as $$
declare today date:=(now() at time zone 'Europe/Stockholm')::date; queued integer:=0;
begin
 if to_regclass('internal.notification_outbox') is null then return 0; end if;
 with due as (
  select c.id,c.club_id,c.ends_on,threshold.days from core.contracts c
  cross join (values(60),(14)) threshold(days)
  where c.state='signed' and c.ends_on is not null and c.ends_on between today and today+threshold.days
   and not exists(select 1 from core.contracts n where n.extended_from=c.id and n.state='signed')
   and internal.board_economy_access(c.club_id)='write'
   and not exists(select 1 from core.contract_reminders r where r.contract_id=c.id and r.days=threshold.days
    and r.ends_on=c.ends_on)),
 marked as (
  insert into core.contract_reminders(contract_id,days,ends_on,queued_on)
  select due.id,due.days,due.ends_on,today from due on conflict do nothing returning contract_id),
 clubs as (select distinct due.club_id from due where due.id in(select contract_id from marked))
 insert into internal.notification_outbox(club_id,domain_event_id,event_type,aggregate_type,aggregate_id,
  recipient_profile_id,recipient_person_id,payload_ref)
 select clubs.club_id,md5('contract.expiring:'||clubs.club_id||':'||today)::uuid,'contract.expiring.v1',
  'contract_reminder',clubs.club_id,manager.profile_id,manager.club_person_id,jsonb_build_object('on',today)
 from clubs cross join lateral internal.contract_manager_profiles(clubs.club_id) manager
 on conflict do nothing;
 get diagnostics queued=row_count;
 return queued;
end$$;
create or replace function internal.contract_reminder_body(target_club_id uuid,swedish boolean)
returns text language plpgsql stable security definer set search_path='' as $$
declare today date:=(now() at time zone 'Europe/Stockholm')::date; total integer; first_day integer; at_text text;
begin
 select count(*)::integer,min(c.ends_on)-today into total,first_day from core.contracts c
 where c.club_id=target_club_id and c.state='signed' and c.ends_on between today and today+60
  and not exists(select 1 from core.contracts n where n.extended_from=c.id and n.state='signed');
 if total=0 then return null; end if;
 at_text:=case when first_day=0 then case when swedish then 'i dag' else 'today' end
  when first_day=1 then case when swedish then 'i morgon' else 'tomorrow' end
  else case when swedish then 'om '||first_day||' dagar' else 'in '||first_day||' days' end end;
 return case when swedish then
   case when total=1 then 'Ett kontrakt löper ut '||at_text||'.'
    else total||' kontrakt löper ut inom 60 dagar, det första '||at_text||'.' end
  else case when total=1 then 'A contract ends '||at_text||'.'
    else total||' contracts end within 60 days, the first '||at_text||'.' end end;
end$$;
revoke all on function internal.remind_expiring_contracts(),internal.contract_reminder_body(uuid,boolean)
 from public,anon,authenticated;
$f$;
end
$reminders$;

revoke all on function internal.contract_actor_name(uuid,uuid),internal.log_contract_version(),
 internal.contract_benefits(jsonb),
 internal.save_contract_for_actor(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text,jsonb,text),
 internal.extend_contract_for_actor(uuid,uuid),
 api.save_contract(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text,jsonb,text),
 api.extend_contract(uuid,uuid)
 from public,anon,authenticated;
grant execute on function
 internal.save_contract_for_actor(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text,jsonb,text),
 internal.extend_contract_for_actor(uuid,uuid),
 api.save_contract(uuid,uuid,bigint,uuid,text,text,uuid,text,date,date,integer,text,text,text,uuid,text,jsonb,text),
 api.extend_contract(uuid,uuid)
 to authenticated;
notify pgrst, 'reload schema';
