-- Meta Conversions API: minors and the support block (2026-11-28,
-- docs/implementation/meta-conversions.md, "Minderåriga"). Builds on
-- 20270427090000 and 20270428090000. No age question is asked; this only
-- uses what TeamZone already knows.
-- 1. An account linked to a club person who has an active guardian is a
--    known minor too, also without a birth date.
-- 2. Support can block marketing tracking for an account (by its e-mail).
--    The block stops CAPI at once, cancels what waits, deletes the
--    attribution, and tells the browser to stop the pixel on its devices.
-- 3. Paid invoices older than Stripe's retry day can be read again from
--    Stripe (meta-conversions, action recover_invoices) once a day. Every
--    invoice is decided once (internal.tacticsboard_processed_invoices), so
--    the recovery only touches invoices that were lost, and never revives
--    one decided while consent was missing or the account was blocked.

create or replace function internal.marketing_known_minor(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from core.person_account_links link
      join core.club_people person on person.id = link.club_person_id and person.club_id = link.club_id
     where link.profile_id = target_profile_id and link.state = 'active'
       and ((person.birth_date is not null and person.birth_date > current_date - interval '18 years')
         or (person.birth_date is null and person.birth_year is not null
           and person.birth_year >= extract(year from current_date)::integer - 18)
         or exists (select 1 from core.guardian_relations guardian
                     where guardian.child_person_id = person.id and guardian.club_id = person.club_id
                       and guardian.state = 'active' and (guardian.ends_at is null or guardian.ends_at > now()))))
$$;

create table internal.marketing_blocks (
  profile_id uuid primary key references core.profiles(id) on delete cascade,
  blocked_at timestamptz not null default now(),
  blocked_by uuid references core.profiles(id) on delete set null
);
alter table internal.marketing_blocks enable row level security;
revoke all on internal.marketing_blocks from public, anon, authenticated;

create or replace function internal.marketing_blocked(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from internal.marketing_blocks where profile_id = target_profile_id)
$$;

create or replace function internal.marketing_allowed(target_profile_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from internal.marketing_consents
                  where profile_id = target_profile_id and marketing
                    and policy_version = internal.marketing_policy_version()
                    and decided_at > now() - interval '182 days')
     and not internal.marketing_known_minor(target_profile_id)
     and not internal.marketing_blocked(target_profile_id)
$$;

-- The browser's answer also says whether the account is blocked, so the
-- pixel stops on the devices the person signs in on.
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
    'policy_version', current.policy_version, 'allowed', internal.marketing_allowed(target_profile_id),
    'blocked', stopped);
end;
$$;

-- Support: block or unblock an account by its e-mail, with a reason. Only
-- support admins; logged without the address. Blocking cancels what waits
-- and deletes the attribution; unblocking only lets the person's own
-- consent count again.
create function internal.support_set_marketing_block_for_actor(target_email text, blocked boolean, reason text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  actor_id uuid := auth.uid();
  clean_reason text;
  target_profile uuid;
  cancelled integer := 0;
begin
  if not internal.actor_is_support_admin() then
    raise insufficient_privilege using message = 'not_found';
  end if;
  clean_reason := internal.support_reason(reason);
  if blocked is null then raise invalid_parameter_value using message = 'invalid_block'; end if;
  select u.id into target_profile from auth.users u
   where lower(u.email) = lower(btrim(coalesce(target_email, ''))) and coalesce(u.is_anonymous, false) = false;
  if target_profile is null or not exists (select 1 from core.profiles where id = target_profile) then
    raise invalid_parameter_value using message = 'not_found';
  end if;
  if blocked then
    insert into internal.marketing_blocks (profile_id, blocked_by) values (target_profile, actor_id)
    on conflict (profile_id) do nothing;
    delete from internal.marketing_attribution where profile_id = target_profile;
    update internal.meta_events set state = 'cancelled', finished_code = 'blocked', context = '{}', updated_at = now()
     where profile_id = target_profile and state in ('pending', 'sending');
    get diagnostics cancelled = row_count;
  else
    delete from internal.marketing_blocks where profile_id = target_profile;
  end if;
  insert into audit.command_events (actor_profile_id, command_type, aggregate_type, aggregate_id, reason, metadata)
  values (actor_id, case when blocked then 'support.marketing_blocked' else 'support.marketing_unblocked' end,
    'profile', target_profile, clean_reason,
    jsonb_build_object('source', 'support_admin', 'events_cancelled', cancelled));
  return jsonb_build_object('profile_id', target_profile, 'blocked', blocked, 'events_cancelled', cancelled);
end
$$;

create function internal.support_marketing_block_status_for_actor(target_email text)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare target_profile uuid;
begin
  if not internal.actor_is_support_admin() then
    raise insufficient_privilege using message = 'not_found';
  end if;
  select u.id into target_profile from auth.users u where lower(u.email) = lower(btrim(coalesce(target_email, '')));
  if target_profile is null then raise invalid_parameter_value using message = 'not_found'; end if;
  return jsonb_build_object('profile_id', target_profile,
    'blocked', internal.marketing_blocked(target_profile),
    'known_minor', internal.marketing_known_minor(target_profile),
    'allowed', internal.marketing_allowed(target_profile));
end
$$;

create function api.support_set_marketing_block(target_email text, blocked boolean, reason text) returns jsonb
language sql volatile security invoker set search_path = '' as
$$ select internal.support_set_marketing_block_for_actor(target_email, blocked, reason) $$;
create function api.support_marketing_block_status(target_email text) returns jsonb
language sql stable security invoker set search_path = '' as
$$ select internal.support_marketing_block_status_for_actor(target_email) $$;

revoke all on function internal.marketing_blocked(uuid),
  internal.support_set_marketing_block_for_actor(text, boolean, text),
  internal.support_marketing_block_status_for_actor(text),
  api.support_set_marketing_block(text, boolean, text),
  api.support_marketing_block_status(text)
from public, anon, authenticated;
-- Signed-in callers reach them; the functions themselves let only support admins through.
grant execute on function
  internal.support_set_marketing_block_for_actor(text, boolean, text),
  internal.support_marketing_block_status_for_actor(text),
  api.support_set_marketing_block(text, boolean, text),
  api.support_marketing_block_status(text)
to authenticated;

-- Every Tacticsboard invoice the webhook or the recovery has decided on,
-- so the recovery only touches invoices that were lost (a database error
-- past Stripe's retry day). A hash of Stripe's id only; never deleted.
create table internal.tacticsboard_processed_invoices (
  provider_invoice_ref_hash bytea primary key check (octet_length(provider_invoice_ref_hash) = 32),
  processed_at timestamptz not null default now()
);
alter table internal.tacticsboard_processed_invoices enable row level security;
revoke all on internal.tacticsboard_processed_invoices from public, anon, authenticated;

create or replace function internal.record_tacticsboard_invoice_paid_for_server(target_invoice_ref text,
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
  -- Each invoice is decided once, by the webhook or by the recovery; a repeat
  -- or a later recovery never makes events for it with what is allowed now.
  insert into internal.tacticsboard_processed_invoices (provider_invoice_ref_hash) values (invoice_hash)
  on conflict do nothing;
  if not found then return jsonb_build_object('state', 'already_processed'); end if;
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

-- Recovery once a day: paid invoices from the last six days are read again
-- from Stripe. Nothing new is made for what is already known (the same
-- unique keys), consent is checked as always, and Meta's 7-day limit holds.
create or replace function internal.invoke_meta_invoice_recovery()
returns bigint language plpgsql security definer set search_path = '' as $$
declare project_url text; worker_token text; request_id bigint;
begin
  select decrypted_secret into project_url from vault.decrypted_secrets where name = 'project_url' limit 1;
  select decrypted_secret into worker_token from vault.decrypted_secrets where name = 'meta_worker_token' limit 1;
  if nullif(project_url, '') is null or nullif(worker_token, '') is null then return null; end if;
  select net.http_post(
    url := rtrim(project_url, '/') || '/functions/v1/meta-conversions',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-teamzone-worker-token', worker_token),
    body := '{"action":"recover_invoices"}'::jsonb, timeout_milliseconds := 30000) into request_id;
  return request_id;
end;
$$;
revoke all on function internal.invoke_meta_invoice_recovery() from public, anon, authenticated;

do $$
declare existing_job_id bigint;
begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    for existing_job_id in select jobid from cron.job where jobname = 'meta-invoice-recovery' loop
      perform cron.unschedule(existing_job_id);
    end loop;
    perform cron.schedule('meta-invoice-recovery', '17 5 * * *', 'select internal.invoke_meta_invoice_recovery();');
  end if;
end $$;
notify pgrst, 'reload schema';

-- A read-only check that the installed token reaches the configured dataset,
-- run by hand (select internal.invoke_meta_dataset_check();) and read from
-- net._http_response. No event is sent, and the token is never shown.
create or replace function internal.invoke_meta_dataset_check()
returns bigint language plpgsql security definer set search_path = '' as $$
declare project_url text; worker_token text; request_id bigint;
begin
  select decrypted_secret into project_url from vault.decrypted_secrets where name = 'project_url' limit 1;
  select decrypted_secret into worker_token from vault.decrypted_secrets where name = 'meta_worker_token' limit 1;
  if nullif(project_url, '') is null or nullif(worker_token, '') is null then return null; end if;
  select net.http_post(
    url := rtrim(project_url, '/') || '/functions/v1/meta-conversions',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-teamzone-worker-token', worker_token),
    body := '{"action":"check_dataset"}'::jsonb, timeout_milliseconds := 15000) into request_id;
  return request_id;
end;
$$;
revoke all on function internal.invoke_meta_dataset_check() from public, anon, authenticated;
notify pgrst, 'reload schema';

-- One synthetic test event to the test dataset (meta-conversions-e2e.md, A4b),
-- run by hand: select internal.invoke_meta_test_event(); the answer is in
-- net._http_response. The Edge function refuses it in production, without a
-- test code, or for production's dataset; it carries nobody's data.
create or replace function internal.invoke_meta_test_event()
returns bigint language plpgsql security definer set search_path = '' as $$
declare project_url text; worker_token text; request_id bigint;
begin
  select decrypted_secret into project_url from vault.decrypted_secrets where name = 'project_url' limit 1;
  select decrypted_secret into worker_token from vault.decrypted_secrets where name = 'meta_worker_token' limit 1;
  if nullif(project_url, '') is null or nullif(worker_token, '') is null then return null; end if;
  select net.http_post(
    url := rtrim(project_url, '/') || '/functions/v1/meta-conversions',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-teamzone-worker-token', worker_token),
    body := '{"action":"send_test_event"}'::jsonb, timeout_milliseconds := 15000) into request_id;
  return request_id;
end;
$$;
revoke all on function internal.invoke_meta_test_event() from public, anon, authenticated;
notify pgrst, 'reload schema';
