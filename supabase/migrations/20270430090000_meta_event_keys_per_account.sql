-- Meta events: a sign-up and a trial are once per ACCOUNT, not once in all
-- (docs/implementation/meta-conversions.md, found in the end-to-end test
-- 2026-11-29). The outbox is unique on (event_name, dedupe_key), and the
-- browser's CompleteRegistration and StartTrial used the plain keys
-- 'registration' and 'trial'. So only the first account ever got its own
-- event, and every later account was handed back that first account's
-- event_id (its pixel then reused it, and Meta merged the two).
--
-- - The keys become 'registration:<profile>' and 'trial:<profile>'.
-- - A repeat returns an event_id only from the same account's own row, so
--   no key can ever hand out another account's event_id again.
-- - Rows already queued with the old keys get the new ones. Only the key
--   changes: no row is added, and state, event_id and sent_at stay as they
--   are, so nothing is sent again.
--
-- And _fbc/_fbp in Meta's documented format: fb.<subdomain index>.<creation
-- time in ms>.<fbclid or random number>, optionally .<appendix> (Meta's
-- Parameter Builder). The index follows the cookie's domain depth, so a deep
-- host (the test address) gets 3 or more; 0-2 only threw valid values away.
-- Anything else is still refused.

create function internal.marketing_fbc(value text) returns text
language sql immutable set search_path = '' as $$
  select case when length(value) <= 520
    and value ~ '^fb\.[0-9]\.[0-9]{10,14}\.[A-Za-z0-9_-]{10,}(\.[A-Za-z0-9_-]{1,32})?$' then value end
$$;
create function internal.marketing_fbp(value text) returns text
language sql immutable set search_path = '' as $$
  select case when length(value) <= 100
    and value ~ '^fb\.[0-9]\.[0-9]{10,14}\.[0-9]{5,25}(\.[A-Za-z0-9_-]{1,32})?$' then value end
$$;
revoke all on function internal.marketing_fbc(text), internal.marketing_fbp(text) from public, anon, authenticated;

alter table internal.marketing_attribution drop constraint marketing_attribution_fbc_check;
alter table internal.marketing_attribution drop constraint marketing_attribution_fbp_check;
alter table internal.marketing_attribution add constraint marketing_attribution_fbc_check
  check (fbc is null or internal.marketing_fbc(fbc) = fbc);
alter table internal.marketing_attribution add constraint marketing_attribution_fbp_check
  check (fbp is null or internal.marketing_fbp(fbp) = fbp);

update internal.meta_events
   set dedupe_key = dedupe_key || ':' || profile_id::text
 where dedupe_key in ('registration', 'trial');

-- As in 20270428090000, but a repeat looks only at this account's row, and
-- _fbc/_fbp in Meta's full format.
create or replace function internal.enqueue_meta_event_for_server(target_profile_id uuid, target_event_name text,
  target_dedupe_key text, target_source_url text, target_custom_data jsonb, target_context jsonb,
  target_livemode boolean, target_event_time timestamptz, target_action_source text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  stored internal.marketing_attribution;
  given jsonb := coalesce(target_context, '{}'::jsonb);
  context jsonb;
  new_id text;
  fresh boolean;
begin
  if target_profile_id is null or not internal.marketing_allowed(target_profile_id) then return null; end if;
  if coalesce(target_event_time, now()) < now() - interval '7 days' then return null; end if;
  select * into stored from internal.marketing_attribution
   where profile_id = target_profile_id and expires_at > now();
  fresh := stored.captured_at > now() - interval '30 days';
  context := jsonb_strip_nulls(jsonb_build_object(
    'client_ip_address', coalesce(given ->> 'client_ip_address', case when fresh then stored.client_ip_address end),
    'client_user_agent', coalesce(given ->> 'client_user_agent', case when fresh then stored.client_user_agent end),
    'fbc', coalesce(internal.marketing_fbc(given ->> 'fbc'), stored.fbc),
    'fbp', coalesce(internal.marketing_fbp(given ->> 'fbp'), stored.fbp)));
  insert into internal.meta_events (profile_id, event_name, dedupe_key, event_time, event_source_url,
    action_source, custom_data, context, livemode)
  values (target_profile_id, target_event_name, target_dedupe_key, coalesce(target_event_time, now()),
    target_source_url, coalesce(target_action_source, 'website'), coalesce(target_custom_data, '{}'::jsonb),
    context, coalesce(target_livemode, true))
  on conflict (event_name, dedupe_key) do nothing returning event_id into new_id;
  if new_id is null then
    select event_id into new_id from internal.meta_events
     where event_name = target_event_name and dedupe_key = target_dedupe_key
       and profile_id = target_profile_id and state <> 'cancelled';
  end if;
  return new_id;
end;
$$;

-- As in 20270427090000, with the account in the key.
create or replace function internal.claim_browser_meta_event_for_server(target_profile_id uuid, target_event_name text,
  target_source_url text, target_context jsonb)
returns text language plpgsql security definer set search_path = '' as $$
declare happened_at timestamptz;
begin
  if target_event_name = 'CompleteRegistration' then
    select u.email_confirmed_at into happened_at from auth.users u
     where u.id = target_profile_id and u.email_confirmed_at is not null
       and u.created_at > now() - interval '3 days'
       and coalesce(u.is_anonymous, false) = false
       and u.raw_user_meta_data ->> 'signup_app' = 'webtools';
    if happened_at is null then return null; end if;
    return internal.enqueue_meta_event_for_server(target_profile_id, target_event_name,
      'registration:' || target_profile_id::text,
      target_source_url, jsonb_build_object('content_name', 'Tacticsboard', 'status', 'completed'),
      target_context, true, greatest(happened_at, now() - interval '6 days'), 'website');
  elsif target_event_name = 'StartTrial' then
    select trial_started_at into happened_at from core.personal_billing_accounts
     where profile_id = target_profile_id and trial_started_at > now() - interval '1 day';
    if happened_at is null then return null; end if;
    return internal.enqueue_meta_event_for_server(target_profile_id, target_event_name,
      'trial:' || target_profile_id::text,
      target_source_url, jsonb_build_object('content_name', 'Tacticsboard', 'content_ids', jsonb_build_array('tacticsboard')),
      target_context, true, happened_at, 'website');
  end if;
  raise invalid_parameter_value using message = 'invalid_event';
end;
$$;

-- As in 20270429090000, with _fbc/_fbp in Meta's full format.
create or replace function internal.record_marketing_context_for_server(target_profile_id uuid, granted boolean,
  target_policy_version text, target_decided_at timestamptz, target_context jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  context jsonb := coalesce(target_context, '{}'::jsonb);
  decided timestamptz := least(coalesce(target_decided_at, now()), now());
  current internal.marketing_consents;
  utm_given boolean;
  stopped boolean := internal.marketing_blocked(target_profile_id) or internal.marketing_known_minor(target_profile_id);
begin
  if target_profile_id is null or granted is null then raise invalid_parameter_value using message = 'invalid_context'; end if;
  insert into internal.marketing_consents as c (profile_id, marketing, policy_version, decided_at)
  values (target_profile_id, granted, target_policy_version, decided)
  on conflict (profile_id) do update set marketing = excluded.marketing, policy_version = excluded.policy_version,
    decided_at = excluded.decided_at, updated_at = now()
  where c.decided_at <= excluded.decided_at;
  select * into current from internal.marketing_consents where profile_id = target_profile_id;

  if not current.marketing or stopped then
    delete from internal.marketing_attribution where profile_id = target_profile_id;
    update internal.meta_events set state = 'cancelled',
      finished_code = case when not current.marketing then 'consent_withdrawn' else 'blocked' end,
      context = '{}', updated_at = now()
     where profile_id = target_profile_id and state = 'pending';
  elsif granted and internal.marketing_allowed(target_profile_id) then
    utm_given := context ?| array['utm_source', 'utm_medium', 'utm_campaign', 'utm_content', 'utm_term'];
    insert into internal.marketing_attribution as a (profile_id, fbc, fbp, utm_source, utm_medium, utm_campaign,
      utm_content, utm_term, client_ip_address, client_user_agent)
    values (target_profile_id,
      internal.marketing_fbc(context ->> 'fbc'),
      internal.marketing_fbp(context ->> 'fbp'),
      internal.marketing_value(context ->> 'utm_source', '^[^\r\n@]+$', 100),
      internal.marketing_value(context ->> 'utm_medium', '^[^\r\n@]+$', 100),
      internal.marketing_value(context ->> 'utm_campaign', '^[^\r\n@]+$', 100),
      internal.marketing_value(context ->> 'utm_content', '^[^\r\n@]+$', 100),
      internal.marketing_value(context ->> 'utm_term', '^[^\r\n@]+$', 100),
      internal.marketing_value(context ->> 'client_ip_address', '^[0-9A-Fa-f:.]{2,45}$', 45),
      internal.marketing_value(context ->> 'client_user_agent', '^[^\r\n]{10,}$', 512))
    on conflict (profile_id) do update set
      fbc = coalesce(excluded.fbc, a.fbc),
      fbp = coalesce(excluded.fbp, a.fbp),
      utm_source = case when utm_given then excluded.utm_source else a.utm_source end,
      utm_medium = case when utm_given then excluded.utm_medium else a.utm_medium end,
      utm_campaign = case when utm_given then excluded.utm_campaign else a.utm_campaign end,
      utm_content = case when utm_given then excluded.utm_content else a.utm_content end,
      utm_term = case when utm_given then excluded.utm_term else a.utm_term end,
      client_ip_address = coalesce(excluded.client_ip_address, a.client_ip_address),
      client_user_agent = coalesce(excluded.client_user_agent, a.client_user_agent),
      captured_at = now(),
      expires_at = case when excluded.fbc is not null or utm_given or a.expires_at <= now()
        then now() + interval '90 days' else a.expires_at end;
  end if;
  return jsonb_build_object('marketing', current.marketing, 'decided_at', current.decided_at,
    'policy_version', current.policy_version, 'allowed', internal.marketing_allowed(target_profile_id),
    'blocked', stopped);
end;
$$;

notify pgrst, 'reload schema';
