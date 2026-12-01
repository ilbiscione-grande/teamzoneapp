-- Meta Conversions API, after review (2026-11-28, docs/implementation/meta-conversions.md,
-- "Granskning"). Builds on 20270427090000, which already ran in the test project.
-- 1. The newest choice wins: a browser's older consent never overwrites a
--    withdrawal made later on another device. The browser sends when its
--    choice was made, and gets the account's current choice back.
-- 2. Consent is checked on the server too: the current policy version and at
--    most 182 days old, as the browser's cookie.
-- 3. The client's address and user agent are kept 30 days from the last
--    visit with consent; the ad click and campaign tags stay 90 days.
-- 4. The worker has its own token (Vault meta_worker_token), not support's.

create function internal.marketing_policy_version()
returns text language sql immutable set search_path = '' as $$ select '2026-11-28'::text $$;

create or replace function internal.marketing_allowed(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from internal.marketing_consents
                  where profile_id = target_profile_id and marketing
                    and policy_version = internal.marketing_policy_version()
                    and decided_at > now() - interval '182 days')
     and not internal.marketing_known_minor(target_profile_id)
$$;

drop function api.record_marketing_context(uuid, boolean, text, jsonb);
drop function internal.record_marketing_context_for_server(uuid, boolean, text, jsonb);

-- The browser's choice, made at target_decided_at. Stored only if it is at
-- least as new as what the account already has. Returns the account's
-- current choice, which the browser adopts when it is newer than its own.
create function internal.record_marketing_context_for_server(target_profile_id uuid, granted boolean,
  target_policy_version text, target_decided_at timestamptz, target_context jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  context jsonb := coalesce(target_context, '{}'::jsonb);
  decided timestamptz := least(coalesce(target_decided_at, now()), now());
  current internal.marketing_consents;
  utm_given boolean;
begin
  if target_profile_id is null or granted is null then raise invalid_parameter_value using message = 'invalid_context'; end if;
  insert into internal.marketing_consents as c (profile_id, marketing, policy_version, decided_at)
  values (target_profile_id, granted, target_policy_version, decided)
  on conflict (profile_id) do update set marketing = excluded.marketing, policy_version = excluded.policy_version,
    decided_at = excluded.decided_at, updated_at = now()
  where c.decided_at <= excluded.decided_at;
  select * into current from internal.marketing_consents where profile_id = target_profile_id;

  if not current.marketing then
    delete from internal.marketing_attribution where profile_id = target_profile_id;
    update internal.meta_events set state = 'cancelled', finished_code = 'consent_withdrawn', context = '{}',
      updated_at = now()
     where profile_id = target_profile_id and state = 'pending';
  elsif granted and internal.marketing_allowed(target_profile_id) then
    utm_given := context ?| array['utm_source', 'utm_medium', 'utm_campaign', 'utm_content', 'utm_term'];
    insert into internal.marketing_attribution as a (profile_id, fbc, fbp, utm_source, utm_medium, utm_campaign,
      utm_content, utm_term, client_ip_address, client_user_agent)
    values (target_profile_id,
      internal.marketing_value(context ->> 'fbc', '^fb\.[0-2]\.[0-9]{10,14}\.[A-Za-z0-9_-]{10,}$', 520),
      internal.marketing_value(context ->> 'fbp', '^fb\.[0-2]\.[0-9]{10,14}\.[0-9]{5,25}$', 60),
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
    'policy_version', current.policy_version, 'allowed', internal.marketing_allowed(target_profile_id));
end;
$$;

create function api.record_marketing_context(target_profile_id uuid, granted boolean, policy_version text,
  decided_at timestamptz, context jsonb)
returns jsonb language sql security invoker set search_path = '' as
$$ select internal.record_marketing_context_for_server(target_profile_id, granted, policy_version, decided_at, context) $$;

-- The address and user agent only help Meta match an event to the visit:
-- 30 days from the last visit with consent covers the trial and the first
-- payment. The click (fbc) and tags keep 90 days, Meta's click window.
create or replace function internal.apply_marketing_retention()
returns integer language plpgsql security definer set search_path = '' as $$
declare removed integer; more integer;
begin
  delete from internal.marketing_attribution where expires_at <= now();
  get diagnostics removed = row_count;
  update internal.marketing_attribution set client_ip_address = null, client_user_agent = null
   where captured_at < now() - interval '30 days' and (client_ip_address is not null or client_user_agent is not null);
  delete from internal.meta_events where created_at < now() - interval '30 days' and state in ('sent', 'failed', 'cancelled');
  get diagnostics more = row_count;
  update internal.meta_events set context = '{}' where state in ('sent', 'failed', 'cancelled') and context <> '{}';
  return removed + more;
end;
$$;

-- The stored context is only used while it is fresh.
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
    'fbc', coalesce(internal.marketing_value(given ->> 'fbc', '^fb\.[0-2]\.[0-9]{10,14}\.[A-Za-z0-9_-]{10,}$', 520), stored.fbc),
    'fbp', coalesce(internal.marketing_value(given ->> 'fbp', '^fb\.[0-2]\.[0-9]{10,14}\.[0-9]{5,25}$', 60), stored.fbp)));
  insert into internal.meta_events (profile_id, event_name, dedupe_key, event_time, event_source_url,
    action_source, custom_data, context, livemode)
  values (target_profile_id, target_event_name, target_dedupe_key, coalesce(target_event_time, now()),
    target_source_url, coalesce(target_action_source, 'website'), coalesce(target_custom_data, '{}'::jsonb),
    context, coalesce(target_livemode, true))
  on conflict (event_name, dedupe_key) do nothing returning event_id into new_id;
  if new_id is null then
    select event_id into new_id from internal.meta_events
     where event_name = target_event_name and dedupe_key = target_dedupe_key and state <> 'cancelled';
  end if;
  return new_id;
end;
$$;

-- Its own token: a leak of the support worker's token no longer reaches Meta.
create or replace function internal.invoke_meta_conversions_worker()
returns bigint language plpgsql security definer set search_path = '' as $$
declare project_url text; worker_token text; request_id bigint;
begin
  if not exists (select 1 from internal.meta_events
      where (state = 'pending' and next_attempt_at <= now()) or (state = 'sending' and lease_until < now())) then
    return null;
  end if;
  select decrypted_secret into project_url from vault.decrypted_secrets where name = 'project_url' limit 1;
  select decrypted_secret into worker_token from vault.decrypted_secrets where name = 'meta_worker_token' limit 1;
  if nullif(project_url, '') is null or nullif(worker_token, '') is null then return null; end if;
  select net.http_post(
    url := rtrim(project_url, '/') || '/functions/v1/meta-conversions',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-teamzone-worker-token', worker_token),
    body := '{"action":"drain"}'::jsonb, timeout_milliseconds := 15000) into request_id;
  return request_id;
end;
$$;

revoke all on function internal.marketing_policy_version(),
  internal.record_marketing_context_for_server(uuid, boolean, text, timestamptz, jsonb),
  api.record_marketing_context(uuid, boolean, text, timestamptz, jsonb)
from public, anon, authenticated;
grant execute on function
  internal.record_marketing_context_for_server(uuid, boolean, text, timestamptz, jsonb),
  api.record_marketing_context(uuid, boolean, text, timestamptz, jsonb)
to service_role;
notify pgrst, 'reload schema';
