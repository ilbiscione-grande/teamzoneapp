-- Reseersättning, step 3 (product owner, 2026-12-01): expenses with a
-- receipt. Parking, tickets, tolls, material and the like are written in the
-- same journal as the trips and sent in the same claim.
--
--   own        written, changed, deleted and sent only by the person's own
--              account, like the trips;
--   receipt    a photo or PDF of the receipt, in the private bucket
--              travel-receipts. One per expense; a new one replaces it. An
--              expense is sent only with a receipt (the club's bookkeeping
--              needs it);
--   read       the person reads their own receipts; the club's approvers read
--              those of sent expenses. Nobody else;
--   amount     in kronor with öre. The claim keeps the trips' amount as
--              before (whole kronor) and the expenses' sum beside it;
--   kept       like the trips: an expense in an approved or paid claim stays
--              when the person is erased; open ones go. Their receipt
--              objects are removed by the app when the expense is deleted.

create table core.travel_expenses(
 id uuid primary key,
 club_id uuid not null references core.clubs(id),
 club_person_id uuid not null references core.club_people(id) on delete cascade,
 spent_on date not null,
 kind text not null check(kind in('parking','transit','toll','material','food','other')),
 description text not null check(length(btrim(description)) between 1 and 160),
 amount numeric(9,2) not null check(amount between 0.01 and 50000),
 note text not null default '' check(length(note)<=500),
 claim_id uuid references core.travel_claims(id) on delete set null,
 created_by uuid not null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 revision bigint not null default 1 check(revision>0)
);
create index travel_expenses_person on core.travel_expenses(club_person_id,spent_on desc);
create index travel_expenses_claim on core.travel_expenses(claim_id) where claim_id is not null;
alter table core.travel_expenses enable row level security;
revoke all on core.travel_expenses from public,anon,authenticated;

create table core.travel_receipts(
 id uuid primary key,
 club_id uuid not null references core.clubs(id),
 expense_id uuid not null references core.travel_expenses(id) on delete cascade,
 bucket_id text not null default 'travel-receipts' check(bucket_id='travel-receipts'),
 object_key text not null unique,
 mime_type text not null check(mime_type in('image/jpeg','image/png','image/webp','application/pdf')),
 size_bytes bigint not null check(size_bytes between 1 and 10485760),
 state text not null default 'staged' check(state in('staged','active')),
 created_by uuid not null,
 created_at timestamptz not null default now()
);
create index travel_receipts_expense on core.travel_receipts(expense_id,state);
create unique index travel_receipts_one_active on core.travel_receipts(expense_id) where state='active';
alter table core.travel_receipts enable row level security;
revoke all on core.travel_receipts from public,anon,authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('travel-receipts','travel-receipts',false,10485760,array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict(id) do nothing;

-- A claim may now hold only expenses.
alter table core.travel_claims drop constraint travel_claims_trip_count_check;
alter table core.travel_claims add column expense_count integer not null default 0 check(expense_count>=0),
 add column expense_amount numeric(10,2) not null default 0 check(expense_amount>=0),
 add constraint travel_claims_trip_count_check check(trip_count>=0),
 add constraint travel_claims_not_empty check(trip_count+expense_count>0);

create function internal.travel_receipt_json(receipt core.travel_receipts)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',receipt.id,'object_key',receipt.object_key,'mime_type',receipt.mime_type,
  'size_bytes',receipt.size_bytes)
$$;

create function internal.travel_expense_json(expense core.travel_expenses)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('id',expense.id,'spent_on',expense.spent_on,'kind',expense.kind,
  'description',expense.description,'amount',expense.amount,'note',expense.note,'claim_id',expense.claim_id,
  'revision',expense.revision,
  'receipt',(select internal.travel_receipt_json(r) from core.travel_receipts r
   where r.expense_id=expense.id and r.state='active'))
$$;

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
  'trips',coalesce((select jsonb_agg(internal.travel_trip_json(t) order by t.trip_on,t.created_at)
   from core.travel_trips t where t.claim_id=claim.id),'[]'::jsonb),
  'expenses',coalesce((select jsonb_agg(internal.travel_expense_json(e) order by e.spent_on,e.created_at)
   from core.travel_expenses e where e.claim_id=claim.id),'[]'::jsonb))
$$;

create or replace function internal.get_my_travel_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare person uuid;
begin
 person:=internal.travel_person(target_club_id,false);
 return jsonb_build_object(
  'person_id',person,
  'name',(select p.display_name from core.club_people p where p.id=person),
  'settings',internal.travel_settings_json(target_club_id),
  'can_decide',internal.travel_approver(target_club_id),
  'can_edit',internal.board_economy_access(target_club_id)='write',
  'defaults',(select jsonb_build_object('minutes',d.minutes,'km',d.km,'round_trip',d.round_trip)
   from core.travel_defaults d where d.club_person_id=person),
  'trips',coalesce((select jsonb_agg(internal.travel_trip_json(t) order by t.trip_on desc,t.created_at desc)
   from core.travel_trips t where t.club_person_id=person and t.claim_id is null),'[]'::jsonb),
  'expenses',coalesce((select jsonb_agg(internal.travel_expense_json(e) order by e.spent_on desc,e.created_at desc)
   from core.travel_expenses e where e.club_person_id=person and e.club_id=target_club_id
    and e.claim_id is null),'[]'::jsonb),
  'claims',coalesce((select jsonb_agg(internal.travel_claim_json(c) order by c.submitted_at desc)
   from core.travel_claims c where c.club_person_id=person and c.club_id=target_club_id
    and c.submitted_at>now()-interval '2 years'),'[]'::jsonb),
  'suggestions',internal.travel_suggestions(target_club_id,person));
end$$;

-- A new expense when [expected_revision] is null; the caller chooses the id.
create function internal.save_my_expense_for_actor(target_club_id uuid,target_expense_id uuid,expected_revision bigint,
 new_spent_on date,new_kind text,new_description text,new_amount numeric,new_note text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare person uuid; expense core.travel_expenses; clean text:=btrim(coalesce(new_description,''));
begin
 person:=internal.travel_person(target_club_id,true);
 if target_expense_id is null then raise invalid_parameter_value using message='invalid_expense'; end if;
 if new_spent_on is null or new_spent_on not between current_date-400 and current_date+1 then
  raise invalid_parameter_value using message='invalid_date'; end if;
 if new_amount is null or new_amount not between 0.01 and 50000 or new_amount<>round(new_amount,2) then
  raise invalid_parameter_value using message='invalid_amount'; end if;
 if new_kind is null or new_kind not in('parking','transit','toll','material','food','other')
   or length(clean) not between 1 and 160 or length(coalesce(new_note,''))>500 then
  raise invalid_parameter_value using message='invalid_text'; end if;
 perform pg_advisory_xact_lock(hashtextextended('travel_expense:'||target_expense_id::text,0));
 select * into expense from core.travel_expenses e where e.id=target_expense_id for update;
 if expense.id is not null and expense.club_person_id<>person then
  raise insufficient_privilege using message='not_found'; end if;
 if expense.id is null and expected_revision is not null then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if expense.id is not null and not (expense.revision is not distinct from expected_revision
   or (expected_revision is null and expense.revision=1)) then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if expense.claim_id is not null then raise check_violation using message='trip_locked'; end if;
 if expense.id is null then
  insert into core.travel_expenses(id,club_id,club_person_id,spent_on,kind,description,amount,note,created_by)
  values(target_expense_id,target_club_id,person,new_spent_on,new_kind,clean,new_amount,coalesce(new_note,''),auth.uid())
  returning * into expense;
 else
  update core.travel_expenses e set spent_on=new_spent_on,kind=new_kind,description=clean,amount=new_amount,
   note=coalesce(new_note,''),updated_at=now(),revision=e.revision+1 where e.id=expense.id returning * into expense;
 end if;
 return jsonb_build_object('id',expense.id,'revision',expense.revision);
end$$;

-- Returns the receipt objects, for the app to remove from storage.
create function internal.delete_my_expense_for_actor(target_expense_id uuid,expected_revision bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
declare expense core.travel_expenses; keys jsonb;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select * into expense from core.travel_expenses e where e.id=target_expense_id for update;
 if expense.id is null or expense.club_person_id<>internal.travel_person(expense.club_id,true) then
  raise insufficient_privilege using message='not_found'; end if;
 if expense.revision is distinct from expected_revision then
  raise sqlstate 'PT409' using message='stale_revision'; end if;
 if expense.claim_id is not null then raise check_violation using message='trip_locked'; end if;
 select coalesce(jsonb_agg(r.object_key),'[]'::jsonb) into keys from core.travel_receipts r where r.expense_id=expense.id;
 delete from core.travel_expenses e where e.id=expense.id;
 return jsonb_build_object('object_keys',keys);
end$$;

-- The receipt: staged here, uploaded by the app under RLS, then finalized.
create function internal.stage_my_receipt_for_actor(target_expense_id uuid,target_receipt_id uuid,new_mime_type text,
 new_size bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
declare expense core.travel_expenses; receipt core.travel_receipts;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select * into expense from core.travel_expenses e where e.id=target_expense_id;
 if expense.id is null or expense.club_person_id<>internal.travel_person(expense.club_id,true) then
  raise insufficient_privilege using message='not_found'; end if;
 if expense.claim_id is not null then raise check_violation using message='trip_locked'; end if;
 select * into receipt from core.travel_receipts r where r.id=target_receipt_id;
 if receipt.id is not null then
  if receipt.expense_id<>expense.id or receipt.created_by<>auth.uid() or receipt.size_bytes<>new_size then
   raise unique_violation using message='file_id_reused'; end if;
  return jsonb_build_object('receipt_id',receipt.id,'object_key',receipt.object_key,'state',receipt.state);
 end if;
 if target_receipt_id is null or new_size not between 1 and 10485760
   or new_mime_type not in('image/jpeg','image/png','image/webp','application/pdf') then
  raise invalid_parameter_value using message='invalid_file'; end if;
 if (select count(*) from core.travel_receipts r where r.expense_id=expense.id)>=10 then
  raise check_violation using message='invalid_file'; end if;
 insert into core.travel_receipts(id,club_id,expense_id,object_key,mime_type,size_bytes,created_by)
 values(target_receipt_id,expense.club_id,expense.id,
  expense.club_id::text||'/'||expense.club_person_id::text||'/'||expense.id::text||'/'||target_receipt_id::text,
  new_mime_type,new_size,auth.uid()) returning * into receipt;
 return jsonb_build_object('receipt_id',receipt.id,'object_key',receipt.object_key,'state',receipt.state);
end$$;

-- Makes the uploaded receipt the expense's one; the earlier receipts' objects
-- are returned for the app to remove.
create function internal.finalize_my_receipt_for_actor(target_receipt_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare receipt core.travel_receipts; expense core.travel_expenses; keys jsonb;
begin
 if auth.uid() is null then raise insufficient_privilege using message='unauthenticated'; end if;
 select * into receipt from core.travel_receipts r where r.id=target_receipt_id;
 if receipt.id is null or receipt.created_by<>auth.uid() then raise insufficient_privilege using message='not_found'; end if;
 select * into expense from core.travel_expenses e where e.id=receipt.expense_id for update;
 if expense.club_person_id<>internal.travel_person(expense.club_id,true) then
  raise insufficient_privilege using message='not_found'; end if;
 if receipt.state='active' then
  return jsonb_build_object('receipt',internal.travel_receipt_json(receipt),'object_keys','[]'::jsonb); end if;
 if expense.claim_id is not null then raise check_violation using message='trip_locked'; end if;
 if not exists(select 1 from storage.objects o where o.bucket_id=receipt.bucket_id and o.name=receipt.object_key
   and (o.metadata->>'size')::bigint=receipt.size_bytes) then
  raise invalid_parameter_value using message='upload_missing'; end if;
 select coalesce(jsonb_agg(r.object_key),'[]'::jsonb) into keys from core.travel_receipts r
  where r.expense_id=expense.id and r.id<>receipt.id;
 delete from core.travel_receipts r where r.expense_id=expense.id and r.id<>receipt.id;
 update core.travel_receipts r set state='active' where r.id=receipt.id returning * into receipt;
 return jsonb_build_object('receipt',internal.travel_receipt_json(receipt),'object_keys',keys);
end$$;

-- Sends open trips and expenses as one claim. Every expense needs its receipt.
create function internal.submit_my_travel_claim_for_actor(target_club_id uuid,target_claim_id uuid,trip_ids uuid[],
 expense_ids uuid[],new_note text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare person uuid; settings core.travel_settings; claim core.travel_claims; picked integer; spent integer;
 sum_minutes integer; sum_km numeric; sum_spent numeric; first_trip date; last_trip date; first_spent date; last_spent date;
begin
 person:=internal.travel_person(target_club_id,true);
 trip_ids:=coalesce(trip_ids,'{}'); expense_ids:=coalesce(expense_ids,'{}');
 select * into settings from core.travel_settings s where s.club_id=target_club_id;
 if not coalesce(settings.enabled,false) then raise check_violation using message='travel_off'; end if;
 if target_claim_id is null or cardinality(trip_ids)+cardinality(expense_ids)=0
   or cardinality(trip_ids)>200 or cardinality(expense_ids)>200 then
  raise invalid_parameter_value using message='invalid_trips'; end if;
 if length(coalesce(new_note,''))>500 then raise invalid_parameter_value using message='invalid_text'; end if;
 perform pg_advisory_xact_lock(hashtextextended('travel_claim:'||person::text,0));
 select * into claim from core.travel_claims c where c.id=target_claim_id;
 if claim.id is not null then
  if claim.club_person_id is distinct from person then raise insufficient_privilege using message='not_found'; end if;
  return internal.travel_claim_json(claim);
 end if;
 perform 1 from core.travel_trips t where t.id=any(trip_ids) for update;
 perform 1 from core.travel_expenses e where e.id=any(expense_ids) for update;
 select count(*),sum(t.minutes*case when t.round_trip then 2 else 1 end),
  sum(t.km*case when t.round_trip then 2 else 1 end),min(t.trip_on),max(t.trip_on)
 into picked,sum_minutes,sum_km,first_trip,last_trip
 from core.travel_trips t where t.id=any(trip_ids) and t.club_person_id=person and t.club_id=target_club_id
  and t.claim_id is null;
 if picked<>(select count(distinct x) from unnest(trip_ids) x) then
  raise check_violation using message='invalid_trips'; end if;
 select count(*),sum(e.amount),min(e.spent_on),max(e.spent_on) into spent,sum_spent,first_spent,last_spent
 from core.travel_expenses e where e.id=any(expense_ids) and e.club_person_id=person and e.club_id=target_club_id
  and e.claim_id is null;
 if spent<>(select count(distinct x) from unnest(expense_ids) x) then
  raise check_violation using message='invalid_trips'; end if;
 if exists(select 1 from core.travel_expenses e where e.id=any(expense_ids)
   and not exists(select 1 from core.travel_receipts r where r.expense_id=e.id and r.state='active')) then
  raise check_violation using message='receipt_missing'; end if;
 insert into core.travel_claims(id,club_id,club_person_id,payee_name,first_day,last_day,trip_count,total_minutes,
  total_km,per_mil,per_hour,amount,expense_count,expense_amount,note,submitted_by)
 values(target_claim_id,target_club_id,person,(select p.display_name from core.club_people p where p.id=person),
  least(first_trip,first_spent),greatest(last_trip,last_spent),picked,coalesce(sum_minutes,0),coalesce(sum_km,0),
  settings.per_mil,settings.per_hour,
  internal.travel_amount(coalesce(sum_minutes,0),coalesce(sum_km,0),settings.per_mil,settings.per_hour),
  spent,coalesce(sum_spent,0),btrim(coalesce(new_note,'')),auth.uid())
 returning * into claim;
 update core.travel_trips t set claim_id=claim.id where t.id=any(trip_ids);
 update core.travel_expenses e set claim_id=claim.id where e.id=any(expense_ids);
 perform internal.travel_audit(target_club_id,'travel.claim.submitted.v1',claim.id,
  jsonb_build_object('club_person_id',person,'trip_count',picked,'expense_count',spent,
   'amount',claim.amount,'expense_amount',claim.expense_amount));
 return internal.travel_claim_json(claim);
end$$;

-- The app before step 3 sends trips only.
create or replace function internal.submit_my_travel_claim_for_actor(target_club_id uuid,target_claim_id uuid,
 trip_ids uuid[],new_note text)
returns jsonb language sql security definer set search_path='' as $$
 select internal.submit_my_travel_claim_for_actor(target_club_id,target_claim_id,trip_ids,'{}'::uuid[],new_note)
$$;

-- A rejected claim's expenses are open again, like its trips. A withdrawn
-- claim is deleted, which frees them through the foreign key.
create function internal.travel_claim_free_expenses() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 update core.travel_expenses e set claim_id=null where e.claim_id=new.id;
 return null;
end$$;
create trigger travel_claim_free_expenses after update of state on core.travel_claims
 for each row when (new.state='rejected' and old.state is distinct from new.state)
 execute function internal.travel_claim_free_expenses();

-- An erased person's open expenses go (after erase_travel has removed their
-- unsettled claims); those in approved and paid claims stay.
create function internal.erase_travel_expenses()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 delete from core.travel_expenses where club_person_id=new.id and claim_id is null;
 return null;
end$$;
create trigger erase_travel_expenses after update of provenance on core.club_people
 for each row when (new.provenance='anonymized' and old.provenance is distinct from new.provenance)
 execute function internal.erase_travel_expenses();

-- Storage: the person reads and uploads their own receipts; the club's
-- approvers read those of sent expenses.
create function internal.actor_can_write_travel_receipt(target_bucket text,target_key text,staged_only boolean)
returns boolean language sql stable security definer set search_path='' as $$
 select target_bucket='travel-receipts' and (exists(select 1 from core.travel_receipts r
   join core.travel_expenses e on e.id=r.expense_id
   where r.bucket_id=target_bucket and r.object_key=target_key and e.claim_id is null
    and (not staged_only or (r.state='staged' and r.created_by=auth.uid()))
    and internal.actor_owns_club_person(e.club_id,e.club_person_id)
    and internal.board_economy_access(e.club_id)='write')
  -- A replaced or deleted receipt's row is gone; its object goes with the
  -- owner's delete.
  or (not staged_only
   and split_part(target_key,'/',1) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
   and split_part(target_key,'/',2) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
   and not exists(select 1 from core.travel_receipts r where r.object_key=target_key)
   and internal.actor_owns_club_person(split_part(target_key,'/',1)::uuid,split_part(target_key,'/',2)::uuid)))
$$;
-- A delete also needs the row readable, so whoever may delete an object
-- reads it (a replaced receipt's object included).
create function internal.actor_can_read_travel_receipt(target_bucket text,target_key text)
returns boolean language sql stable security definer set search_path='' as $$
 select target_bucket='travel-receipts' and (exists(select 1 from core.travel_receipts r
  join core.travel_expenses e on e.id=r.expense_id
  where r.bucket_id=target_bucket and r.object_key=target_key
   and internal.board_economy_access(e.club_id)<>'none'
   and (internal.actor_owns_club_person(e.club_id,e.club_person_id)
    or (e.claim_id is not null and internal.travel_approver(e.club_id))))
  or internal.actor_can_write_travel_receipt(target_bucket,target_key,false))
$$;
create policy travel_receipts_insert on storage.objects for insert to authenticated with check(
 bucket_id='travel-receipts' and owner_id=(select auth.uid()::text)
 and internal.actor_can_write_travel_receipt(bucket_id,name,true));
create policy travel_receipts_select on storage.objects for select to authenticated using(
 bucket_id='travel-receipts' and internal.actor_can_read_travel_receipt(bucket_id,name));
create policy travel_receipts_delete on storage.objects for delete to authenticated using(
 bucket_id='travel-receipts' and internal.actor_can_write_travel_receipt(bucket_id,name,false));

-- The monthly reminder counts expenses too.
create or replace function internal.remind_unsent_travel() returns integer
language plpgsql security definer set search_path='' as $$
declare queued integer:=0; month text:=to_char(now() at time zone 'Europe/Stockholm','YYYY-MM');
begin
 if to_regclass('internal.notification_outbox') is null then return 0; end if;
 insert into internal.notification_outbox(club_id,domain_event_id,event_type,aggregate_type,aggregate_id,
  recipient_profile_id,recipient_person_id,payload_ref)
 select distinct on (waiting.club_person_id, link.profile_id) waiting.club_id,
  md5('travel.reminder:'||waiting.club_person_id||':'||month)::uuid,
  'travel.reminder.v1','travel_reminder',waiting.club_person_id,link.profile_id,waiting.club_person_id,
  jsonb_build_object('month',month,'count',waiting.items)
 from (select open.club_id,open.club_person_id,count(*)::integer items from (
    select t.club_id,t.club_person_id from core.travel_trips t where t.claim_id is null
    union all select e.club_id,e.club_person_id from core.travel_expenses e where e.claim_id is null) open
   group by open.club_id,open.club_person_id) waiting
 join core.travel_settings settings on settings.club_id=waiting.club_id and settings.enabled
 join core.person_account_links link on link.club_person_id=waiting.club_person_id
  and link.club_id=waiting.club_id and link.state='active'
 where internal.board_economy_access(waiting.club_id)='write'
 order by waiting.club_person_id, link.profile_id
 on conflict do nothing;
 get diagnostics queued=row_count;
 return queued;
end$$;

-- "1 234,50 kr", "180 kr".
create function internal.travel_kronor(amount numeric)
returns text language sql immutable set search_path='' as $$
 select case when amount=trunc(amount) then trunc(amount)::text
  else replace(to_char(amount,'FM9999999990.00'),'.',',') end||' kr'
$$;

-- What a claim holds, for the push: "2 resor · 1 utlägg · 340,50 kr".
create function internal.travel_claim_summary(claim core.travel_claims,swedish boolean)
returns text language sql stable set search_path='' as $$
 select concat_ws(' · ',
  case when claim.trip_count>0 then claim.trip_count||case when swedish
   then case when claim.trip_count=1 then ' resa' else ' resor' end
   else case when claim.trip_count=1 then ' trip' else ' trips' end end end,
  case when claim.expense_count>0 then claim.expense_count||case when swedish then ' utlägg'
   else case when claim.expense_count=1 then ' expense' else ' expenses' end end end,
  internal.travel_kronor(claim.amount+claim.expense_amount))
$$;

-- The reminder push; null when nothing is left to send in.
create function internal.travel_reminder_body(person uuid,target_club_id uuid,swedish boolean)
returns text language plpgsql stable security definer set search_path='' as $$
declare trips integer; spent integer;
begin
 select count(*) into trips from core.travel_trips t
  where t.club_person_id=person and t.club_id=target_club_id and t.claim_id is null;
 select count(*) into spent from core.travel_expenses e
  where e.club_person_id=person and e.club_id=target_club_id and e.claim_id is null;
 if trips+spent=0 then return null; end if;
 if swedish then
  return concat_ws(' och ',case when trips>0 then trips||case when trips=1 then ' resa' else ' resor' end end,
   case when spent>0 then spent||' utlägg' end)||' väntar på att skickas till klubben.';
 end if;
 return concat_ws(' and ',case when trips>0 then trips||case when trips=1 then ' trip' else ' trips' end end,
  case when spent>0 then spent||case when spent=1 then ' expense' else ' expenses' end end)
  ||case when trips+spent=1 then ' is' else ' are' end||' waiting to be sent to the club.';
end$$;

-- The pushes name the expenses too. Patched where the notification functions
-- exist (not in the local SQL tests).
do $patch$
declare def text; patched text;
begin
 if to_regprocedure('internal.push_message_for_outbox(uuid)') is null then return; end if;
 def:=pg_get_functiondef('internal.push_message_for_outbox(uuid)'::regprocedure);
 patched:=regexp_replace(def,'select claim\.trip_count\|\|case when swedish.*?into team_name',
  'select internal.travel_claim_summary(claim, swedish) into team_name');
 if patched=def then raise exception 'push_message_for_outbox claim not patched'; end if;
 def:=patched;
 patched:=regexp_replace(def,'select count\(\*\)::integer::text into team_name from core\.travel_trips trip.*?(\n\s*elsif outbox\.event_type in \(''team\.survey\.invited\.v1'')',
  'body := internal.travel_reminder_body(outbox.recipient_person_id, outbox.club_id, swedish);
    if body is null then return null; end if;
    title := case when swedish then ''Resor att skicka in'' else ''Trips to send in'' end;\1');
 if patched=def then raise exception 'push_message_for_outbox reminder not patched'; end if;
 execute patched;
end
$patch$;

create function api.save_my_expense(target_club_id uuid,target_expense_id uuid,expected_revision bigint,
 new_spent_on date,new_kind text,new_description text,new_amount numeric,new_note text)
 returns jsonb language sql security invoker set search_path='' as $$select internal.save_my_expense_for_actor(
  target_club_id,target_expense_id,expected_revision,new_spent_on,new_kind,new_description,new_amount,new_note)$$;
create function api.delete_my_expense(target_expense_id uuid,expected_revision bigint) returns jsonb language sql
 security invoker set search_path='' as $$select internal.delete_my_expense_for_actor(target_expense_id,expected_revision)$$;
create function api.stage_my_receipt(target_expense_id uuid,target_receipt_id uuid,new_mime_type text,new_size bigint)
 returns jsonb language sql security invoker set search_path='' as $$select internal.stage_my_receipt_for_actor(
  target_expense_id,target_receipt_id,new_mime_type,new_size)$$;
create function api.finalize_my_receipt(target_receipt_id uuid) returns jsonb language sql security invoker
 set search_path='' as $$select internal.finalize_my_receipt_for_actor(target_receipt_id)$$;
create function api.submit_my_travel_claim(target_club_id uuid,target_claim_id uuid,trip_ids uuid[],expense_ids uuid[],
 new_note text) returns jsonb language sql security invoker set search_path='' as
 $$select internal.submit_my_travel_claim_for_actor(target_club_id,target_claim_id,trip_ids,expense_ids,new_note)$$;

revoke all on function internal.travel_receipt_json(core.travel_receipts),
 internal.travel_expense_json(core.travel_expenses),
 internal.save_my_expense_for_actor(uuid,uuid,bigint,date,text,text,numeric,text),
 internal.delete_my_expense_for_actor(uuid,bigint),internal.stage_my_receipt_for_actor(uuid,uuid,text,bigint),
 internal.finalize_my_receipt_for_actor(uuid),
 internal.submit_my_travel_claim_for_actor(uuid,uuid,uuid[],uuid[],text),
 internal.travel_claim_free_expenses(),internal.erase_travel_expenses(),
 internal.actor_can_read_travel_receipt(text,text),internal.actor_can_write_travel_receipt(text,text,boolean),
 internal.travel_kronor(numeric),internal.travel_claim_summary(core.travel_claims,boolean),
 internal.travel_reminder_body(uuid,uuid,boolean),
 api.save_my_expense(uuid,uuid,bigint,date,text,text,numeric,text),api.delete_my_expense(uuid,bigint),
 api.stage_my_receipt(uuid,uuid,text,bigint),api.finalize_my_receipt(uuid),
 api.submit_my_travel_claim(uuid,uuid,uuid[],uuid[],text)
 from public,anon,authenticated;
grant execute on function internal.save_my_expense_for_actor(uuid,uuid,bigint,date,text,text,numeric,text),
 internal.delete_my_expense_for_actor(uuid,bigint),internal.stage_my_receipt_for_actor(uuid,uuid,text,bigint),
 internal.finalize_my_receipt_for_actor(uuid),
 internal.submit_my_travel_claim_for_actor(uuid,uuid,uuid[],uuid[],text),
 internal.actor_can_read_travel_receipt(text,text),internal.actor_can_write_travel_receipt(text,text,boolean),
 api.save_my_expense(uuid,uuid,bigint,date,text,text,numeric,text),api.delete_my_expense(uuid,bigint),
 api.stage_my_receipt(uuid,uuid,text,bigint),api.finalize_my_receipt(uuid),
 api.submit_my_travel_claim(uuid,uuid,uuid[],uuid[],text)
 to authenticated;
notify pgrst, 'reload schema';
