-- Meta Pixel and Conversions API for Tacticsboard (2026-11-28,
-- docs/implementation/meta-conversions.md). Three tables, none readable by
-- clients: the person's marketing consent as the server knows it, the ad
-- attribution kept for a limited time, and an outbox of Meta events that the
-- meta-conversions Edge function sends. Billing, access and the clubs' S10A
-- are untouched: nothing here is read by them, and a failure here never
-- stops a sign-up, a payment or access.

-- The latest choice the person made in a browser (the cookie banner).
-- Withdrawn consent stops every later event, also from Stripe's webhook.
create table internal.marketing_consents (
  profile_id uuid primary key references core.profiles(id) on delete cascade,
  marketing boolean not null,
  policy_version text not null check (policy_version ~ '^[0-9a-z.-]{1,20}$'),
  decided_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Where the person came from, so a payment after the 7-day trial can still be
-- tied to the ad. Only with consent, at most 90 days (Meta's fbc lifetime),
-- and deleted at once when consent is withdrawn. The browser's address and
-- user agent are the person's own, never Stripe's.
create table internal.marketing_attribution (
  profile_id uuid primary key references core.profiles(id) on delete cascade,
  fbc text check (length(fbc) <= 520 and fbc ~ '^fb\.[0-2]\.[0-9]{10,14}\.[A-Za-z0-9_-]{10,}$'),
  fbp text check (fbp ~ '^fb\.[0-2]\.[0-9]{10,14}\.[0-9]{5,25}$'),
  utm_source text check (length(utm_source) <= 100),
  utm_medium text check (length(utm_medium) <= 100),
  utm_campaign text check (length(utm_campaign) <= 100),
  utm_content text check (length(utm_content) <= 100),
  utm_term text check (length(utm_term) <= 100),
  client_ip_address text check (length(client_ip_address) <= 45),
  client_user_agent text check (length(client_user_agent) <= 512),
  captured_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '90 days'
);

-- The outbox. One row per business event, made once (event_name, dedupe_key),
-- so Stripe's repeated or reordered webhooks never count twice. The event_id
-- is what the browser's pixel gets for the same event; a retry keeps both it
-- and event_time. Hashing happens in the Edge function when it is sent, so
-- no e-mail is stored here; the client context is emptied once it is done.
create table internal.meta_events (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references core.profiles(id) on delete cascade,
  event_name text not null check (event_name in
    ('CompleteRegistration', 'InitiateCheckout', 'StartTrial', 'Subscribe', 'Purchase')),
  dedupe_key text not null check (dedupe_key ~ '^[a-z_]+(:[A-Za-z0-9_-]{1,80})?$'),
  event_id text not null unique default 'tz_' || replace(gen_random_uuid()::text, '-', ''),
  event_time timestamptz not null default now(),
  event_source_url text check (length(event_source_url) <= 2048),
  action_source text not null default 'website' check (action_source in ('website', 'system_generated')),
  custom_data jsonb not null default '{}' check (jsonb_typeof(custom_data) = 'object'),
  context jsonb not null default '{}' check (jsonb_typeof(context) = 'object'),
  livemode boolean not null default true,
  state text not null default 'pending' check (state in ('pending', 'sending', 'sent', 'failed', 'cancelled')),
  attempts integer not null default 0 check (attempts >= 0),
  next_attempt_at timestamptz not null default now(),
  lease_until timestamptz,
  sent_at timestamptz,
  finished_code text check (finished_code ~ '^[a-z0-9_]{1,40}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (event_name, dedupe_key)
);
create index meta_events_due_idx on internal.meta_events (next_attempt_at) where state in ('pending', 'sending');
create index meta_events_profile_idx on internal.meta_events (profile_id);

-- The first paid invoice of each Tacticsboard subscription, kept whatever the
-- consent, so a renewal is never taken for a new subscriber. Hashes only.
create table internal.tacticsboard_first_payments (
  provider_subscription_ref_hash bytea primary key check (octet_length(provider_subscription_ref_hash) = 32),
  provider_invoice_ref_hash bytea not null check (octet_length(provider_invoice_ref_hash) = 32),
  livemode boolean not null,
  paid_at timestamptz not null,
  created_at timestamptz not null default now()
);

alter table internal.marketing_consents enable row level security;
alter table internal.marketing_attribution enable row level security;
alter table internal.meta_events enable row level security;
alter table internal.tacticsboard_first_payments enable row level security;
revoke all on internal.marketing_consents, internal.marketing_attribution, internal.meta_events,
  internal.tacticsboard_first_payments from public, anon, authenticated;

-- A known minor: linked to a club person under 18. Such a person is never
-- tracked, whatever the consent says. Only the birth date or year is read.
create function internal.marketing_known_minor(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from core.person_account_links link
      join core.club_people person on person.id = link.club_person_id and person.club_id = link.club_id
     where link.profile_id = target_profile_id and link.state = 'active'
       and ((person.birth_date is not null and person.birth_date > current_date - interval '18 years')
         or (person.birth_date is null and person.birth_year is not null
           and person.birth_year >= extract(year from current_date)::integer - 18)))
$$;

create function internal.marketing_allowed(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from internal.marketing_consents
                  where profile_id = target_profile_id and marketing)
     and not internal.marketing_known_minor(target_profile_id)
$$;

-- A value that fits, or null: nothing invalid is stored.
create function internal.marketing_value(value text, pattern text, max_length integer)
returns text language sql immutable set search_path = '' as $$
  select case when value is not null and length(value) <= max_length and value ~ pattern then value end
$$;

-- The browser's consent and, with consent, its attribution. Called by the
-- meta-conversions Edge function, which adds the address and user agent of
-- the request itself. Withdrawal deletes the attribution and cancels what
-- is still waiting.
create function internal.record_marketing_context_for_server(target_profile_id uuid, granted boolean,
  target_policy_version text, target_context jsonb)
returns boolean language plpgsql security definer set search_path = '' as $$
declare
  context jsonb := coalesce(target_context, '{}'::jsonb);
  utm_given boolean;
begin
  if target_profile_id is null or granted is null then raise invalid_parameter_value using message = 'invalid_context'; end if;
  insert into internal.marketing_consents as c (profile_id, marketing, policy_version)
  values (target_profile_id, granted, target_policy_version)
  on conflict (profile_id) do update set marketing = excluded.marketing, policy_version = excluded.policy_version,
    decided_at = case when c.marketing is distinct from excluded.marketing then now() else c.decided_at end,
    updated_at = now();
  if not granted then
    delete from internal.marketing_attribution where profile_id = target_profile_id;
    update internal.meta_events set state = 'cancelled', finished_code = 'consent_withdrawn', context = '{}',
      updated_at = now()
     where profile_id = target_profile_id and state = 'pending';
    return false;
  end if;
  if internal.marketing_known_minor(target_profile_id) then return false; end if;
  utm_given := context ?| array['utm_source', 'utm_medium', 'utm_campaign', 'utm_content', 'utm_term'];
  insert into internal.marketing_attribution as a (profile_id, fbc, fbp, utm_source, utm_medium, utm_campaign,
    utm_content, utm_term, client_ip_address, client_user_agent)
  values (target_profile_id,
    internal.marketing_value(context ->> 'fbc', '^fb\.[0-2]\.[0-9]{10,14}\.[A-Za-z0-9_-]{10,}$', 520),
    internal.marketing_value(context ->> 'fbp', '^fb\.[0-2]\.[0-9]{10,14}\.[0-9]{5,25}$', 60),
    internal.marketing_value(context ->> 'utm_source', '^[^\r\n]+$', 100),
    internal.marketing_value(context ->> 'utm_medium', '^[^\r\n]+$', 100),
    internal.marketing_value(context ->> 'utm_campaign', '^[^\r\n]+$', 100),
    internal.marketing_value(context ->> 'utm_content', '^[^\r\n]+$', 100),
    internal.marketing_value(context ->> 'utm_term', '^[^\r\n]+$', 100),
    internal.marketing_value(context ->> 'client_ip_address', '^[0-9A-Fa-f:.]{2,45}$', 45),
    internal.marketing_value(context ->> 'client_user_agent', '^[^\r\n]{10,}$', 512))
  on conflict (profile_id) do update set
    -- A new ad click replaces the old one; a visit without one keeps it.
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
  return true;
end;
$$;

-- Queues one event when the person allows it, and returns its event_id (the
-- same one again for a repeat), or null. The request's own context wins over
-- the stored attribution, which fills in what is missing.
create function internal.enqueue_meta_event_for_server(target_profile_id uuid, target_event_name text,
  target_dedupe_key text, target_source_url text, target_custom_data jsonb, target_context jsonb,
  target_livemode boolean, target_event_time timestamptz, target_action_source text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  stored internal.marketing_attribution;
  given jsonb := coalesce(target_context, '{}'::jsonb);
  context jsonb;
  new_id text;
begin
  if target_profile_id is null or not internal.marketing_allowed(target_profile_id) then return null; end if;
  if coalesce(target_event_time, now()) < now() - interval '7 days' then return null; end if;
  select * into stored from internal.marketing_attribution
   where profile_id = target_profile_id and expires_at > now();
  context := jsonb_strip_nulls(jsonb_build_object(
    'client_ip_address', coalesce(given ->> 'client_ip_address', stored.client_ip_address),
    'client_user_agent', coalesce(given ->> 'client_user_agent', stored.client_user_agent),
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

-- What only the browser sees happen, checked against the database before it
-- is queued: a Webtools sign-up whose address was confirmed in the last
-- three days, or a trial started in the last day. Each at most once.
create function internal.claim_browser_meta_event_for_server(target_profile_id uuid, target_event_name text,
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
    return internal.enqueue_meta_event_for_server(target_profile_id, target_event_name, 'registration',
      target_source_url, jsonb_build_object('content_name', 'Tacticsboard', 'status', 'completed'),
      target_context, true, greatest(happened_at, now() - interval '6 days'), 'website');
  elsif target_event_name = 'StartTrial' then
    select trial_started_at into happened_at from core.personal_billing_accounts
     where profile_id = target_profile_id and trial_started_at > now() - interval '1 day';
    if happened_at is null then return null; end if;
    return internal.enqueue_meta_event_for_server(target_profile_id, target_event_name, 'trial',
      target_source_url, jsonb_build_object('content_name', 'Tacticsboard', 'content_ids', jsonb_build_array('tacticsboard')),
      target_context, true, happened_at, 'website');
  end if;
  raise invalid_parameter_value using message = 'invalid_event';
end;
$$;

-- InitiateCheckout once Stripe has made the Checkout session, with the value
-- the Edge function read from Stripe's price, never from the browser.
create function internal.record_tacticsboard_checkout_event_for_server(target_checkout_request_id uuid,
  target_value numeric, target_currency text, target_source_url text, target_context jsonb, target_livemode boolean)
returns text language plpgsql security definer set search_path = '' as $$
declare request internal.personal_billing_checkout_requests;
begin
  select * into request from internal.personal_billing_checkout_requests where id = target_checkout_request_id;
  if request.id is null or target_value is null or target_value <= 0 or target_currency !~ '^[A-Z]{3}$' then return null; end if;
  return internal.enqueue_meta_event_for_server(request.profile_id, 'InitiateCheckout',
    'checkout:' || replace(request.id::text, '-', ''), target_source_url,
    jsonb_build_object('content_type', 'product', 'content_name', 'Tacticsboard',
      'content_ids', jsonb_build_array(case request.billing_interval when 'year' then 'tacticsboard_yearly' else 'tacticsboard_monthly' end),
      'num_items', 1, 'currency', target_currency, 'value', target_value),
    target_context, target_livemode, now(), 'website');
end;
$$;

-- invoice.paid for Tacticsboard. The first paid invoice of a subscription
-- (straight away, or after the trial) is Subscribe and Purchase; a renewal
-- is a Purchase only when META_TRACK_RENEWALS is on. A 0 kr invoice (the
-- trial) is nothing, and a test-mode invoice only where test events are on.
create function internal.record_tacticsboard_invoice_paid_for_server(target_invoice_ref text,
  target_subscription_ref text, target_checkout_request_id text, target_price_ref text, amount_paid bigint,
  target_currency text, billing_reason text, paid_at bigint, is_live boolean, track_renewals boolean,
  allow_test boolean, target_source_url text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  subscription_hash bytea := extensions.digest(coalesce(target_subscription_ref, ''), 'sha256');
  invoice_hash bytea := extensions.digest(coalesce(target_invoice_ref, ''), 'sha256');
  target_profile uuid;
  first_invoice bytea;
  interval_name text;
  content_id text;
  paid timestamptz;
  value numeric;
  custom jsonb;
  action text;
  queued int := 0;
begin
  if target_invoice_ref !~ '^in_[A-Za-z0-9]+$' or target_subscription_ref !~ '^sub_[A-Za-z0-9]+$'
     or target_currency !~ '^[a-z]{3}$' or paid_at is null or paid_at <= 0 then
    return jsonb_build_object('state', 'rejected');
  end if;
  if amount_paid is null or amount_paid <= 0 then return jsonb_build_object('state', 'free_invoice'); end if;
  if not is_live and not allow_test then return jsonb_build_object('state', 'test_payment'); end if;
  paid := to_timestamp(paid_at);

  insert into internal.tacticsboard_first_payments (provider_subscription_ref_hash, provider_invoice_ref_hash, livemode, paid_at)
  values (subscription_hash, invoice_hash, is_live, paid)
  on conflict (provider_subscription_ref_hash) do nothing;
  select provider_invoice_ref_hash into first_invoice from internal.tacticsboard_first_payments
   where provider_subscription_ref_hash = subscription_hash;

  select profile_id into target_profile from core.personal_billing_subscriptions
   where provider_subscription_ref_hash = subscription_hash;
  if target_profile is null then
    begin
      select profile_id into target_profile from internal.personal_billing_checkout_requests
       where id = target_checkout_request_id::uuid;
    exception when others then target_profile := null; end;
  end if;
  if target_profile is null then return jsonb_build_object('state', 'not_bound'); end if;

  select billing_interval into interval_name from internal.personal_billing_prices
   where provider_price_ref = target_price_ref and livemode = is_live;
  content_id := case interval_name when 'year' then 'tacticsboard_yearly' when 'month' then 'tacticsboard_monthly' else 'tacticsboard' end;
  value := amount_paid / 100.0;
  action := case when billing_reason = 'subscription_create' then 'website' else 'system_generated' end;

  if first_invoice = invoice_hash then
    custom := jsonb_build_object('content_name', 'Tacticsboard', 'content_ids', jsonb_build_array(content_id),
      'currency', upper(target_currency), 'value', value);
    if internal.enqueue_meta_event_for_server(target_profile, 'Subscribe', 'subscribe:' || target_subscription_ref,
        target_source_url, custom, null, is_live, paid, action) is not null then queued := queued + 1; end if;
  elsif not track_renewals then
    return jsonb_build_object('state', 'renewal');
  end if;
  custom := jsonb_build_object('content_type', 'product', 'content_name', 'Tacticsboard',
    'content_ids', jsonb_build_array(content_id), 'order_id', target_invoice_ref,
    'currency', upper(target_currency), 'value', value);
  if internal.enqueue_meta_event_for_server(target_profile, 'Purchase', 'purchase:' || target_invoice_ref,
      target_source_url, custom, null, is_live, paid, action) is not null then queued := queued + 1; end if;
  return jsonb_build_object('state', case when queued > 0 then 'queued' else 'not_allowed' end, 'queued', queued);
end;
$$;

-- The worker's batch. Consent is checked again here, so a withdrawal after
-- an event was queued still stops it.
create function internal.claim_meta_events_for_server(batch_size integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare claimed jsonb;
begin
  update internal.meta_events set state = 'cancelled', finished_code = 'consent_withdrawn', context = '{}', updated_at = now()
   where state in ('pending', 'sending') and (lease_until is null or lease_until < now())
     and not internal.marketing_allowed(profile_id);
  update internal.meta_events set state = 'failed', finished_code = 'too_old', context = '{}', updated_at = now()
   where state in ('pending', 'sending') and (lease_until is null or lease_until < now())
     and event_time < now() - interval '7 days' + interval '1 hour';
  with due as (
    select id from internal.meta_events
     where (state = 'pending' and next_attempt_at <= now()) or (state = 'sending' and lease_until < now())
     order by next_attempt_at limit least(greatest(coalesce(batch_size, 50), 1), 200)
     for update skip locked
  ), taken as (
    update internal.meta_events e set state = 'sending', attempts = e.attempts + 1,
      lease_until = now() + interval '2 minutes', updated_at = now()
      from due where e.id = due.id
    returning e.*
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', taken.id, 'event_name', taken.event_name, 'event_id', taken.event_id,
    'event_time', taken.event_time, 'event_source_url', taken.event_source_url,
    'action_source', taken.action_source, 'custom_data', taken.custom_data, 'context', taken.context,
    'livemode', taken.livemode, 'attempts', taken.attempts,
    'email', (select u.email from auth.users u where u.id = taken.profile_id),
    'external_id', taken.profile_id::text)), '[]'::jsonb)
    into claimed from taken;
  return claimed;
end;
$$;

create function internal.finish_meta_event_for_server(target_event_id uuid, outcome text, code text, retry_at timestamptz)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if outcome not in ('sent', 'retry', 'failed', 'cancelled') then
    raise invalid_parameter_value using message = 'invalid_outcome';
  end if;
  update internal.meta_events set
    state = case outcome when 'retry' then 'pending' else outcome end,
    next_attempt_at = case when outcome = 'retry' then coalesce(retry_at, now() + interval '5 minutes') else next_attempt_at end,
    sent_at = case when outcome = 'sent' then now() else sent_at end,
    finished_code = case when outcome = 'sent' then null else internal.marketing_value(code, '^[a-z0-9_]+$', 40) end,
    context = case when outcome = 'retry' then context else '{}'::jsonb end,
    lease_until = null, updated_at = now()
   where id = target_event_id and state = 'sending';
end;
$$;

-- Retention: attribution after 90 days, the outbox after 30 days, and the
-- client context of anything done at once.
create function internal.apply_marketing_retention()
returns integer language plpgsql security definer set search_path = '' as $$
declare removed integer; more integer;
begin
  delete from internal.marketing_attribution where expires_at <= now();
  get diagnostics removed = row_count;
  delete from internal.meta_events where created_at < now() - interval '30 days' and state in ('sent', 'failed', 'cancelled');
  get diagnostics more = row_count;
  update internal.meta_events set context = '{}' where state in ('sent', 'failed', 'cancelled') and context <> '{}';
  return removed + more;
end;
$$;

-- Started every minute by pg_cron, only when an event is waiting. Uses the
-- support worker's token, like the fee e-mail worker.
create function internal.invoke_meta_conversions_worker()
returns bigint language plpgsql security definer set search_path = '' as $$
declare project_url text; worker_token text; request_id bigint;
begin
  if not exists (select 1 from internal.meta_events
      where (state = 'pending' and next_attempt_at <= now()) or (state = 'sending' and lease_until < now())) then
    return null;
  end if;
  select decrypted_secret into project_url from vault.decrypted_secrets where name = 'project_url' limit 1;
  select decrypted_secret into worker_token from vault.decrypted_secrets where name = 'support_email_worker_token' limit 1;
  if nullif(project_url, '') is null or nullif(worker_token, '') is null then return null; end if;
  select net.http_post(
    url := rtrim(project_url, '/') || '/functions/v1/meta-conversions',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-teamzone-worker-token', worker_token),
    body := '{"action":"drain"}'::jsonb, timeout_milliseconds := 15000) into request_id;
  return request_id;
end;
$$;

create function api.record_marketing_context(target_profile_id uuid, granted boolean, policy_version text, context jsonb)
returns boolean language sql security invoker set search_path = '' as
$$ select internal.record_marketing_context_for_server(target_profile_id, granted, policy_version, context) $$;
create function api.claim_browser_meta_event(target_profile_id uuid, event_name text, source_url text, context jsonb)
returns text language sql security invoker set search_path = '' as
$$ select internal.claim_browser_meta_event_for_server(target_profile_id, event_name, source_url, context) $$;
create function api.record_tacticsboard_checkout_event(target_checkout_request_id uuid, value numeric, currency text,
  source_url text, context jsonb, livemode boolean)
returns text language sql security invoker set search_path = '' as
$$ select internal.record_tacticsboard_checkout_event_for_server(target_checkout_request_id, value, currency, source_url, context, livemode) $$;
create function api.record_tacticsboard_invoice_paid(invoice_ref text, subscription_ref text, checkout_request_id text,
  price_ref text, amount_paid bigint, currency text, billing_reason text, paid_at bigint, livemode boolean,
  track_renewals boolean, allow_test boolean, source_url text)
returns jsonb language sql security invoker set search_path = '' as
$$ select internal.record_tacticsboard_invoice_paid_for_server(invoice_ref, subscription_ref, checkout_request_id, price_ref,
  amount_paid, currency, billing_reason, paid_at, livemode, track_renewals, allow_test, source_url) $$;
create function api.claim_meta_events(batch_size integer) returns jsonb
language sql security invoker set search_path = '' as $$ select internal.claim_meta_events_for_server(batch_size) $$;
create function api.finish_meta_event(target_event_id uuid, outcome text, code text, retry_at timestamptz) returns void
language sql security invoker set search_path = '' as $$ select internal.finish_meta_event_for_server(target_event_id, outcome, code, retry_at) $$;

revoke all on function
  internal.marketing_known_minor(uuid), internal.marketing_allowed(uuid), internal.marketing_value(text, text, integer),
  internal.record_marketing_context_for_server(uuid, boolean, text, jsonb),
  internal.enqueue_meta_event_for_server(uuid, text, text, text, jsonb, jsonb, boolean, timestamptz, text),
  internal.claim_browser_meta_event_for_server(uuid, text, text, jsonb),
  internal.record_tacticsboard_checkout_event_for_server(uuid, numeric, text, text, jsonb, boolean),
  internal.record_tacticsboard_invoice_paid_for_server(text, text, text, text, bigint, text, text, bigint, boolean, boolean, boolean, text),
  internal.claim_meta_events_for_server(integer), internal.finish_meta_event_for_server(uuid, text, text, timestamptz),
  internal.apply_marketing_retention(), internal.invoke_meta_conversions_worker(),
  api.record_marketing_context(uuid, boolean, text, jsonb), api.claim_browser_meta_event(uuid, text, text, jsonb),
  api.record_tacticsboard_checkout_event(uuid, numeric, text, text, jsonb, boolean),
  api.record_tacticsboard_invoice_paid(text, text, text, text, bigint, text, text, bigint, boolean, boolean, boolean, text),
  api.claim_meta_events(integer), api.finish_meta_event(uuid, text, text, timestamptz)
from public, anon, authenticated;
grant execute on function
  internal.record_marketing_context_for_server(uuid, boolean, text, jsonb),
  internal.claim_browser_meta_event_for_server(uuid, text, text, jsonb),
  internal.record_tacticsboard_checkout_event_for_server(uuid, numeric, text, text, jsonb, boolean),
  internal.record_tacticsboard_invoice_paid_for_server(text, text, text, text, bigint, text, text, bigint, boolean, boolean, boolean, text),
  internal.claim_meta_events_for_server(integer), internal.finish_meta_event_for_server(uuid, text, text, timestamptz),
  api.record_marketing_context(uuid, boolean, text, jsonb), api.claim_browser_meta_event(uuid, text, text, jsonb),
  api.record_tacticsboard_checkout_event(uuid, numeric, text, text, jsonb, boolean),
  api.record_tacticsboard_invoice_paid(text, text, text, text, bigint, text, text, bigint, boolean, boolean, boolean, text),
  api.claim_meta_events(integer), api.finish_meta_event(uuid, text, text, timestamptz)
to service_role;

do $$
declare existing_job_id bigint;
begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    for existing_job_id in select jobid from cron.job where jobname in ('meta-conversions-worker', 'marketing-retention') loop
      perform cron.unschedule(existing_job_id);
    end loop;
    perform cron.schedule('meta-conversions-worker', '* * * * *', 'select internal.invoke_meta_conversions_worker();');
    perform cron.schedule('marketing-retention', '23 4 * * *', 'select internal.apply_marketing_retention();');
  end if;
end $$;
notify pgrst, 'reload schema';
