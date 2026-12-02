-- Reseersättning → Ekonomi (product owner, 2026-12-02): a paid claim is
-- booked in Ekonomi.
--
--   account   the club picks, in Reseersättning's settings, the Ekonomi
--             account the payouts are booked on. Without one nothing is
--             booked (as before).
--   booking   marking claims paid makes one entry per claim on that account:
--             money out, category travel_reimbursement, the claim's total
--             (trips and expenses) and "Reseersättning: name, period" as
--             the reason. The entry is pending, as one made by hand: the
--             treasurer books it in Ekonomi, and 10 000 kr or more needs
--             two approvals first, as every entry does. A claim is booked
--             once (travel_claim_id is unique).
--   Ekonomi   the entries now show their reason, so a booked claim says
--             whose it is.

alter table core.travel_settings add column ledger_account_id uuid;
alter table core.travel_settings add constraint travel_settings_ledger_account_fk
 foreign key(ledger_account_id,club_id) references core.economy_accounts(id,club_id);

alter table core.economy_ledger_entries drop constraint economy_ledger_entries_source_kind_check;
alter table core.economy_ledger_entries add constraint economy_ledger_entries_source_kind_check
 check(source_kind in('manual','fee','pledge','adjustment','opening_balance','travel'));
alter table core.economy_ledger_entries add column travel_claim_id uuid unique references core.travel_claims(id);

-- The settings; for those who change them also the accounts to book on.
create or replace function internal.travel_settings_json(target_club_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('enabled',coalesce(s.enabled,false),'per_mil',coalesce(s.per_mil,0),
  'per_hour',coalesce(s.per_hour,0),'instructions',coalesce(s.instructions,''),
  'ledger_account_id',s.ledger_account_id,
  'ledger_account_name',(select a.name from core.economy_accounts a where a.id=s.ledger_account_id))
 || case when internal.travel_settings_manager(target_club_id) then jsonb_build_object('ledger_accounts',
   coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'name',a.name) order by a.name)
    from core.economy_accounts a where a.club_id=target_club_id and a.state='active'),'[]'::jsonb))
  else '{}'::jsonb end
 from (select 1) one left join core.travel_settings s on s.club_id=target_club_id
$$;

create function internal.save_travel_settings_for_actor(target_club_id uuid,new_enabled boolean,new_per_mil integer,
 new_per_hour integer,new_instructions text,new_ledger_account_id uuid)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not internal.travel_settings_manager(target_club_id) then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_board_economy(target_club_id,true);
 if new_enabled is null or new_per_mil is null or new_per_hour is null or new_per_mil not between 0 and 1000
   or new_per_hour not between 0 and 2000 or length(coalesce(new_instructions,''))>1000 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 if new_ledger_account_id is not null and not exists(select 1 from core.economy_accounts a
   where a.id=new_ledger_account_id and a.club_id=target_club_id and a.state='active') then
  raise check_violation using message='invalid_account'; end if;
 insert into core.travel_settings(club_id,enabled,per_mil,per_hour,instructions,ledger_account_id,updated_by)
 values(target_club_id,new_enabled,new_per_mil,new_per_hour,btrim(coalesce(new_instructions,'')),new_ledger_account_id,
  auth.uid())
 on conflict(club_id) do update set enabled=excluded.enabled,per_mil=excluded.per_mil,per_hour=excluded.per_hour,
  instructions=excluded.instructions,ledger_account_id=excluded.ledger_account_id,updated_by=excluded.updated_by,
  updated_at=now();
end$$;

-- From app versions before this: the account stays as it is.
create or replace function internal.save_travel_settings_for_actor(target_club_id uuid,new_enabled boolean,
 new_per_mil integer,new_per_hour integer,new_instructions text)
returns void language sql security definer set search_path='' as $$
 select internal.save_travel_settings_for_actor(target_club_id,new_enabled,new_per_mil,new_per_hour,new_instructions,
  (select s.ledger_account_id from core.travel_settings s where s.club_id=target_club_id))
$$;

-- One pending entry for a paid claim on the club's account; null when the
-- club books nothing, the claim is booked already or comes to 0 kr.
create function internal.book_travel_claim(claim core.travel_claims)
returns uuid language plpgsql security definer set search_path='' as $$
declare account uuid; minor bigint:=round((claim.amount+claim.expense_amount)*100); entry_id uuid; reason text;
begin
 select s.ledger_account_id into account from core.travel_settings s
 join core.economy_accounts a on a.id=s.ledger_account_id and a.state='active'
 where s.club_id=claim.club_id;
 if account is null or minor<=0 or auth.uid() is null
   or exists(select 1 from core.economy_ledger_entries e where e.travel_claim_id=claim.id) then return null; end if;
 reason:=left('Reseersättning: '||coalesce((select p.display_name from core.club_people p where p.id=claim.club_person_id
   and p.provenance is distinct from 'anonymized'),claim.payee_name)||', '
  ||case when claim.first_day=claim.last_day then claim.first_day::text
   else claim.first_day::text||' – '||claim.last_day::text end,500);
 insert into core.economy_ledger_entries(club_id,account_id,amount_minor,currency,direction,category,state,risk_level,
  reason,source_kind,created_by,travel_claim_id)
 values(claim.club_id,account,minor,'SEK','outflow','travel_reimbursement','pending',
  case when minor>=1000000 then 'high' else 'regular' end,reason,'travel',auth.uid(),claim.id)
 returning id into entry_id;
 insert into audit.command_events(club_id,actor_profile_id,command_type,aggregate_type,aggregate_id,reason,metadata)
 values(claim.club_id,auth.uid(),'economy.entry.created.v1','economy_entry',entry_id,reason,
  jsonb_build_object('source','travel','travel_claim_id',claim.id));
 return entry_id;
end$$;

create or replace function internal.mark_travel_claims_paid_for_actor(target_club_id uuid,claim_ids uuid[])
returns integer language plpgsql security definer set search_path='' as $$
declare changed uuid[]; item uuid; claim core.travel_claims;
begin
 if not internal.travel_approver(target_club_id) then raise insufficient_privilege using message='not_found'; end if;
 perform internal.require_board_economy(target_club_id,true);
 if claim_ids is null or cardinality(claim_ids) not between 1 and 300 then
  raise invalid_parameter_value using message='invalid_input'; end if;
 if exists(select 1 from core.travel_claims c where c.id=any(claim_ids) and c.club_id=target_club_id
   and c.club_person_id is not null and internal.actor_owns_club_person(c.club_id,c.club_person_id)) then
  raise check_violation using message='own_claim'; end if;
 with updated as(
  update core.travel_claims c set state='paid',paid_by=auth.uid(),paid_at=now()
  where c.id=any(claim_ids) and c.club_id=target_club_id and c.state='approved' returning c.id)
 select coalesce(array_agg(id),'{}') into changed from updated;
 foreach item in array changed loop
  perform internal.travel_audit(target_club_id,'travel.claim.paid.v1',item,'{}'::jsonb);
  select * into claim from core.travel_claims c where c.id=item;
  perform internal.book_travel_claim(claim);
 end loop;
 return cardinality(changed);
end$$;

-- The claim, with how far its entry in Ekonomi has come.
create or replace function internal.travel_claim_json(claim core.travel_claims)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',claim.id,'person_id',claim.club_person_id,
  'name',coalesce((select p.display_name from core.club_people p where p.id=claim.club_person_id
   and p.provenance is distinct from 'anonymized'),claim.payee_name),
  'first_day',claim.first_day,'last_day',claim.last_day,'trip_count',claim.trip_count,
  'total_minutes',claim.total_minutes,'total_km',claim.total_km,'per_mil',claim.per_mil,'per_hour',claim.per_hour,
  'amount',claim.amount,'expense_count',claim.expense_count,'expense_amount',claim.expense_amount,
  'total',claim.amount+claim.expense_amount,
  'note',claim.note,'state',claim.state,'submitted_at',claim.submitted_at,
  'decided_at',claim.decided_at,'reject_reason',claim.reject_reason,'paid_at',claim.paid_at,
  'ledger_state',(select e.state from core.economy_ledger_entries e where e.travel_claim_id=claim.id),
  'trips',coalesce((select jsonb_agg(internal.travel_trip_json(t) order by t.trip_on,t.created_at)
   from core.travel_trips t where t.claim_id=claim.id),'[]'::jsonb),
  'expenses',coalesce((select jsonb_agg(internal.travel_expense_json(e) order by e.spent_on,e.created_at)
   from core.travel_expenses e where e.claim_id=claim.id),'[]'::jsonb))
$$;

-- Ekonomi: the entries with their reason and where they came from.
create or replace function internal.get_economy_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform internal.require_economy_actor(target_club_id,'economy.read');
 return jsonb_build_object(
  'accounts',(select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'team_id',a.team_id,'name',a.name,'currency',a.currency,'state',a.state) order by a.name),'[]'::jsonb) from core.economy_accounts a where a.club_id=target_club_id),
  'entries',(select coalesce(jsonb_agg(jsonb_build_object(
    'id',e.id,'account_id',e.account_id,'amount_minor',e.amount_minor,'currency',e.currency,
    'direction',e.direction,'category',e.category,'state',e.state,'risk_level',e.risk_level,
    'reason',e.reason,'source_kind',e.source_kind,
    'reversal_of',e.reversal_of,
    'reversal_state',(select child.state from core.economy_ledger_entries child where child.reversal_of=e.id),
    'created_at',e.created_at,'posted_at',e.posted_at,
    'required_approvals',case when e.risk_level='high' then 2 else 0 end,
    'approval_count',(select count(*) from core.economy_entry_approvals ea where ea.entry_id=e.id and ea.decision='approved'),
    'current_actor_approved',exists(select 1 from core.economy_entry_approvals ea where ea.entry_id=e.id and ea.approver_profile_id=auth.uid()),
    'approvers',(select coalesce(jsonb_agg(jsonb_build_object('profile_id',ea.approver_profile_id,'display_name',p.display_name,'decision',ea.decision) order by ea.decided_at),'[]'::jsonb) from core.economy_entry_approvals ea join core.profiles p on p.id=ea.approver_profile_id where ea.entry_id=e.id)
  ) order by e.created_at desc),'[]'::jsonb) from core.economy_ledger_entries e where e.club_id=target_club_id)
 );
end$$;

create function api.save_travel_settings(target_club_id uuid,new_enabled boolean,new_per_mil integer,
 new_per_hour integer,new_instructions text,new_ledger_account_id uuid) returns void language sql security invoker
 set search_path='' as $$select internal.save_travel_settings_for_actor(target_club_id,new_enabled,new_per_mil,
 new_per_hour,new_instructions,new_ledger_account_id)$$;

revoke all on function internal.save_travel_settings_for_actor(uuid,boolean,integer,integer,text,uuid),
 internal.book_travel_claim(core.travel_claims),api.save_travel_settings(uuid,boolean,integer,integer,text,uuid)
 from public,anon,authenticated;
grant execute on function internal.save_travel_settings_for_actor(uuid,boolean,integer,integer,text,uuid),
 api.save_travel_settings(uuid,boolean,integer,integer,text,uuid) to authenticated;
notify pgrst, 'reload schema';
