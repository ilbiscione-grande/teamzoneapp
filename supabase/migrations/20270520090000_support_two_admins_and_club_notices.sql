-- Decision package 14, step 6 (2026-12-04): ROL-10, support's checks.
--
-- * Two support administrators: appointing a new support administrator and
--   applying a board change without the board's approvals are requests that
--   another active support administrator approves (or declines); the one who
--   asked may withdraw. While there is no other active support administrator,
--   the only one may appoint the second alone (there is nobody to approve).
--   Applying a board change always waits for a second.
-- * Club admins hear of support's actions in their club: making or removing a
--   club admin, applying or cancelling a board change. A notification (list
--   and push) to everyone holding club.admin over the club, and Klubb lists
--   what support has done in the club, with the reason (not who in support).
-- No two-step sign-in now (the product owner, 2026-12-04).

create table internal.support_approvals(
 id uuid primary key default gen_random_uuid(),
 kind text not null check(kind in('grant_support_admin','apply_board_change')),
 target_id uuid not null, -- the account, or the board change
 club_id uuid references core.clubs(id),
 reason text not null,
 requested_by uuid not null references core.profiles(id),
 requested_at timestamptz not null default now(),
 state text not null default 'pending' check(state in('pending','approved','declined','withdrawn')),
 decided_by uuid references core.profiles(id),
 decided_at timestamptz,
 decision_reason text
);
create unique index support_approvals_pending_idx on internal.support_approvals(kind,target_id)
 where state='pending';
alter table internal.support_approvals enable row level security;
revoke all on internal.support_approvals from public,anon,authenticated;

-- The actions themselves keep their old bodies under new names, reached only
-- from the functions below.
alter function internal.grant_support_admin_for_actor(text,text) rename to grant_support_admin_now;
alter function internal.support_resolve_board_change_for_actor(uuid,text,text)
 rename to support_resolve_board_change_now;
revoke all on function internal.grant_support_admin_now(text,text),
 internal.support_resolve_board_change_now(uuid,text,text) from public,anon,authenticated;

create or replace function internal.support_request(request_kind text,target uuid,club uuid,request_reason text)
returns uuid language plpgsql security definer set search_path='' as $$
declare request_id uuid;
begin
 insert into internal.support_approvals(kind,target_id,club_id,reason,requested_by)
 values(request_kind,target,club,btrim(request_reason),auth.uid())
 on conflict (kind,target_id) where state='pending' do nothing
 returning id into request_id;
 if request_id is null then raise sqlstate 'PT409' using message='already_requested'; end if;
 insert into audit.command_events(actor_profile_id,command_type,aggregate_type,aggregate_id,reason,metadata)
 values(auth.uid(),'support.approval_requested','support_approval',request_id,btrim(request_reason),
  jsonb_build_object('kind',request_kind,'target_id',target,'club_id',club));
 return request_id;
end$$;

-- A new support administrator: at once while nobody else could approve,
-- otherwise a request.
create or replace function internal.request_support_admin_for_actor(target_email text,reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare target uuid;
begin
 if not internal.actor_is_support_admin() then raise insufficient_privilege using message='not_found'; end if;
 if length(btrim(coalesce(reason,''))) not between 5 and 500 then
  raise invalid_parameter_value using message='reason_required';
 end if;
 select user_row.id into target from auth.users user_row
 where lower(user_row.email)=lower(btrim(coalesce(target_email,'')))
  and exists(select 1 from core.profiles profile where profile.id=user_row.id);
 if target is null then raise invalid_parameter_value using message='account_not_found'; end if;
 perform 1 from internal.support_admins admin where admin.active for update;
 if exists(select 1 from internal.support_admins admin where admin.profile_id=target and admin.active) then
  raise sqlstate 'PT409' using message='already_support_admin';
 end if;
 if not exists(select 1 from internal.support_admins admin where admin.active and admin.profile_id<>auth.uid()) then
  perform internal.grant_support_admin_now(target_email,reason);
  return jsonb_build_object('profile_id',target,'state','granted');
 end if;
 return jsonb_build_object('profile_id',target,'state','requested',
  'request_id',internal.support_request('grant_support_admin',target,null,reason));
end$$;

-- The old command, for support pages from before: the same rule.
create or replace function internal.grant_support_admin_for_actor(target_email text,reason text)
returns uuid language sql security definer set search_path='' as $$
 select (internal.request_support_admin_for_actor(target_email,reason)->>'profile_id')::uuid
$$;

-- A stuck board change: cancelled at once, applied only by a second.
create or replace function internal.support_resolve_board_change_for_actor(
 target_change_id uuid,decision text,reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare change_row core.board_mandate_changes%rowtype;
begin
 if not internal.actor_is_support_admin() then raise insufficient_privilege using message='not_found'; end if;
 if decision is distinct from 'apply' then
  return internal.support_resolve_board_change_now(target_change_id,decision,reason);
 end if;
 perform internal.support_reason(reason);
 select * into change_row from core.board_mandate_changes change where change.id=target_change_id;
 if change_row.id is null then raise invalid_parameter_value using message='not_found'; end if;
 if change_row.state<>'pending' then raise sqlstate 'PT409' using message='board_change_not_pending'; end if;
 return jsonb_build_object('change_id',change_row.id,'decision','apply','state','requested',
  'request_id',internal.support_request('apply_board_change',change_row.id,change_row.club_id,reason));
end$$;

-- Another support administrator approves or declines; the one who asked
-- may withdraw.
create or replace function internal.decide_support_approval_for_actor(
 target_request_id uuid,decision text,reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
#variable_conflict use_variable
declare request internal.support_approvals%rowtype; new_state text; email text;
begin
 if not internal.actor_is_support_admin() then raise insufficient_privilege using message='not_found'; end if;
 new_state:=case decision when 'approve' then 'approved' when 'decline' then 'declined'
  when 'withdraw' then 'withdrawn' end;
 if new_state is null then raise invalid_parameter_value using message='invalid_decision'; end if;
 select * into request from internal.support_approvals where id=target_request_id for update;
 if request.id is null then raise invalid_parameter_value using message='not_found'; end if;
 if request.state<>'pending' then raise sqlstate 'PT409' using message='approval_not_pending'; end if;
 if new_state='withdrawn' and request.requested_by<>auth.uid() then
  raise insufficient_privilege using message='not_requester';
 end if;
 if new_state<>'withdrawn' and request.requested_by=auth.uid() then
  raise check_violation using message='second_admin_required';
 end if;
 if new_state='approved' then
  if request.kind='grant_support_admin' then
   select user_row.email::text into email from auth.users user_row where user_row.id=request.target_id;
   perform internal.grant_support_admin_now(email,request.reason);
  else
   perform internal.support_resolve_board_change_now(request.target_id,'apply',request.reason);
  end if;
 end if;
 update internal.support_approvals set state=new_state,decided_by=auth.uid(),decided_at=now(),
  decision_reason=nullif(btrim(coalesce(reason,'')),'')
 where id=request.id;
 insert into audit.command_events(actor_profile_id,command_type,aggregate_type,aggregate_id,reason,metadata)
 values(auth.uid(),'support.approval_'||new_state,'support_approval',request.id,
  nullif(btrim(coalesce(reason,'')),''),
  jsonb_build_object('kind',request.kind,'target_id',request.target_id,'club_id',request.club_id,
   'requested_by',request.requested_by));
 return jsonb_build_object('request_id',request.id,'state',new_state);
end$$;

-- What waits for a second support administrator.
create or replace function internal.list_support_approvals_for_actor()
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not internal.actor_is_support_admin() then raise insufficient_privilege using message='not_found'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object(
   'id',request.id,'kind',request.kind,'reason',request.reason,'requested_at',request.requested_at,
   'requested_by',coalesce(nullif(btrim(requester.display_name),''),
    (select requester_user.email::text from auth.users requester_user where requester_user.id=request.requested_by)),
   'mine',request.requested_by=auth.uid(),
   'club_name',club.name,
   'target_name',coalesce(target_profile.display_name,person.display_name),
   'target_email',user_row.email::text,
   'office',change.office,'action',change.action)
   order by request.requested_at)
  from internal.support_approvals request
  join core.profiles requester on requester.id=request.requested_by
  left join core.clubs club on club.id=request.club_id
  left join core.profiles target_profile on request.kind='grant_support_admin'
   and target_profile.id=request.target_id
  left join auth.users user_row on request.kind='grant_support_admin' and user_row.id=request.target_id
  left join core.board_mandate_changes change on request.kind='apply_board_change'
   and change.id=request.target_id
  left join core.assignments assignment on assignment.id=change.target_assignment_id
  left join core.club_people person on person.id=assignment.club_person_id
  where request.state='pending'),'[]'::jsonb);
end$$;

create or replace function api.request_support_admin(target_email text,reason text)
returns jsonb language sql security invoker set search_path=''
as $$select internal.request_support_admin_for_actor(target_email,reason)$$;
create or replace function api.decide_support_approval(target_request_id uuid,decision text,reason text default null)
returns jsonb language sql security invoker set search_path=''
as $$select internal.decide_support_approval_for_actor(target_request_id,decision,reason)$$;
create or replace function api.list_support_approvals()
returns jsonb language sql stable security invoker set search_path=''
as $$select internal.list_support_approvals_for_actor()$$;

-- Club admins hear of support's actions in the club.
create or replace function internal.notify_club_of_support_action()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into internal.notification_outbox(club_id,domain_event_id,event_type,aggregate_type,aggregate_id,
  recipient_profile_id,recipient_person_id,payload_ref)
 select new.club_id,new.id,'support.club_action.v1','club',new.club_id,
  recipient.profile_id,recipient.club_person_id,
  jsonb_build_object('action',substr(new.command_type,9))
 from internal.club_capability_profiles(new.club_id,'club.admin') recipient
 on conflict do nothing;
 return new;
end$$;
drop trigger if exists support_action_notifies_club on audit.command_events;
create trigger support_action_notifies_club after insert on audit.command_events
 for each row when (new.club_id is not null and new.command_type in('support.club_admin_granted',
  'support.club_admin_removed','support.board_change_applied','support.board_change_cancelled'))
 execute function internal.notify_club_of_support_action();

-- Klubb: what support has done in the club, newest first.
create or replace function internal.list_club_support_actions_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not internal.actor_has_capability(target_club_id,null,'club.admin') then
  raise insufficient_privilege using message='not_found';
 end if;
 return coalesce((select jsonb_agg(jsonb_build_object(
   'id',event.id,'occurred_at',event.occurred_at,'action',substr(event.command_type,9),
   'reason',event.reason,'office',event.metadata->>'office','change_action',event.metadata->>'action',
   'person',coalesce(person.display_name,change_person.display_name))
   order by event.occurred_at desc,event.id desc)
  from (select * from audit.command_events event
   where event.club_id=target_club_id and event.command_type in('support.club_admin_granted',
    'support.club_admin_removed','support.board_change_applied','support.board_change_cancelled')
   order by event.occurred_at desc limit 50) event
  left join core.club_people person on event.aggregate_type='club_person' and person.id=event.aggregate_id
  left join core.board_mandate_changes change on event.aggregate_type='board_mandate_change'
   and change.id=event.aggregate_id
  left join core.assignments assignment on assignment.id=change.target_assignment_id
  left join core.club_people change_person on change_person.id=assignment.club_person_id),'[]'::jsonb);
end$$;
create or replace function api.list_club_support_actions(target_club_id uuid)
returns jsonb language sql stable security invoker set search_path=''
as $$select internal.list_club_support_actions_for_actor(target_club_id)$$;

revoke all on function internal.support_request(text,uuid,uuid,text),
 internal.grant_support_admin_for_actor(text,text),
 internal.support_resolve_board_change_for_actor(uuid,text,text),
 internal.request_support_admin_for_actor(text,text),
 internal.decide_support_approval_for_actor(uuid,text,text),
 internal.list_support_approvals_for_actor(),
 internal.notify_club_of_support_action(),
 internal.list_club_support_actions_for_actor(uuid),
 api.request_support_admin(text,text),
 api.decide_support_approval(uuid,text,text),
 api.list_support_approvals(),
 api.list_club_support_actions(uuid)
from public,anon,authenticated;
grant execute on function internal.request_support_admin_for_actor(text,text),
 internal.decide_support_approval_for_actor(uuid,text,text),
 internal.list_support_approvals_for_actor(),
 internal.list_club_support_actions_for_actor(uuid),
 api.request_support_admin(text,text),
 api.decide_support_approval(uuid,text,text),
 api.list_support_approvals(),
 api.list_club_support_actions(uuid)
to authenticated;
-- The wrappers that kept their names keep their grants (authenticated).
grant execute on function internal.grant_support_admin_for_actor(text,text),
 internal.support_resolve_board_change_for_actor(uuid,text,text) to authenticated;

-- The notification texts, link and push.
do $patch$
declare def text; patched text;
begin
 def:=pg_get_functiondef('internal.notification_title(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''contract.expiring.v1'' then',
  'when event_type = ''support.club_action.v1'' then ''TeamZones support har ändrat i klubben''
  when event_type = ''contract.expiring.v1'' then');
 if patched=def then raise exception 'notification_title not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_preview(text)'::regprocedure);
 patched:=replace(def,'when event_type = ''contract.expiring.v1'' then',
  'when event_type = ''support.club_action.v1'' then ''Öppna Klubb och Supportens åtgärder för att se vad som gjordes och varför.''
  when event_type = ''contract.expiring.v1'' then');
 if patched=def then raise exception 'notification_preview not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.notification_deep_link(internal.notification_outbox)'::regprocedure);
 patched:=replace(def,'when outbox.event_type = ''contract.expiring.v1'' then',
  'when outbox.event_type = ''support.club_action.v1'' then ''/club?action=support-actions''
    when outbox.event_type = ''contract.expiring.v1'' then');
 if patched=def then raise exception 'notification_deep_link not patched'; end if;
 execute patched;

 def:=pg_get_functiondef('internal.push_message_for_outbox(uuid)'::regprocedure);
 patched:=replace(def,'  elsif outbox.event_type = ''contract.expiring.v1'' then',
  '  elsif outbox.event_type = ''support.club_action.v1'' then
    title := case when swedish then ''TeamZones support har ändrat i klubben'' else ''TeamZone support changed your club'' end;
    body := case outbox.payload_ref->>''action''
      when ''club_admin_granted'' then case when swedish then ''En klubbadmin har lagts till.'' else ''A club admin was added.'' end
      when ''club_admin_removed'' then case when swedish then ''En klubbadmin har tagits bort.'' else ''A club admin was removed.'' end
      when ''board_change_applied'' then case when swedish then ''En styrelseändring har genomförts.'' else ''A board change was applied.'' end
      else case when swedish then ''En styrelseändring har avbrutits.'' else ''A board change was cancelled.'' end end;
  elsif outbox.event_type = ''contract.expiring.v1'' then');
 if patched=def then raise exception 'push_message_for_outbox not patched'; end if;
 execute patched;
end
$patch$;

notify pgrst, 'reload schema';
