-- Meta end-to-end, server side (docs/implementation/meta-conversions-e2e.md, B):
-- the deployed functions in the TEST project, with synthetic accounts and
-- made-up Stripe ids, inside one transaction that is ALWAYS rolled back.
-- Nothing is kept, the worker never sees the rows, and nothing reaches Meta.
-- A failed check stops with "E2E FAILED: ...".
--
-- The test accounts are plus addresses of one mailbox, given at run time so
-- no address is in Git: the setting e2e.mailbox, e.g. name@example.com, makes
-- name+tb1@example.com. Run (bash, MAILBOX set in the shell only):
--   { echo "select set_config('e2e.mailbox', '$MAILBOX', false);"; cat ops/meta/e2e-server-checks.sql; } > "$TMP/e2e.sql"
--   npx supabase db query --remote=hgcshgunvooyudvrcpig --yes -f "$TMP/e2e.sql"
-- Only in hgcshgunvooyudvrcpig (the block below refuses production's data).

begin;

do $e2e$
declare
 mailbox text := lower(nullif(current_setting('e2e.mailbox', true), ''));
 coach_address text := split_part(mailbox, '@', 1) || '+tb1@' || split_part(mailbox, '@', 2);
 coach uuid := (select id from auth.users where lower(email) = coach_address);
 other uuid := (select id from auth.users where lower(email) = split_part(mailbox, '@', 1) || '+spelare@' || split_part(mailbox, '@', 2));
 support uuid := (select id from auth.users where lower(email) = split_part(mailbox, '@', 1) || '+support@' || split_part(mailbox, '@', 2));
 club uuid := (select id from core.clubs where slug = 'demoklubben-if');
 youth uuid;
 minor_account uuid;
 price_month text := (select provider_price_ref from internal.personal_billing_prices
                       where billing_interval = 'month' and not livemode and active limit 1);
 req uuid := gen_random_uuid();
 ctx jsonb := '{"client_ip_address":"192.0.2.20","client_user_agent":"TeamZone-E2E/1.0 (synthetic)","fbp":"fb.1.1764324000000.1116446470","fbc":"fb.1.1764324000000.E2Etest_abcdefghij","utm_source":"e2e","utm_campaign":"launch"}';
 answer jsonb;
 first_id text; again_id text;
 n integer;
 now_s bigint := extract(epoch from now())::bigint;
begin
 -- 0. Preconditions: test project data only.
 if mailbox is null or mailbox not like '%_@_%' then raise exception 'E2E FAILED: set e2e.mailbox first (see the top of this file)'; end if;
 if coach is null or other is null or support is null or club is null then raise exception 'E2E FAILED: synthetic accounts or the demo club missing'; end if;
 if price_month is null then raise exception 'E2E FAILED: no test-mode monthly price'; end if;
 if exists (select 1 from internal.meta_events) then raise notice 'Note: the outbox already has rows; checks count only this run''s keys'; end if;
 select id into youth from core.club_people where club_id = club and display_name = 'Albin Johansson' and provenance = 'demo_seed';
 -- A clean start for the two accounts (rolled back with the rest): a real
 -- choice from a browser test would otherwise, rightly, win over these.
 delete from internal.marketing_consents where profile_id in (coach, other);
 delete from internal.marketing_attribution where profile_id in (coach, other);
 delete from internal.marketing_blocks where profile_id in (coach, other);

 -- 1. Denied: nothing stored, nothing queued.
 answer := api.record_marketing_context(other, false, '2026-11-28', now() - interval '1 hour', '{}');
 assert not (answer ->> 'allowed')::boolean, 'E2E FAILED 1: denied counted as allowed';
 assert not exists (select 1 from internal.marketing_attribution where profile_id = other), 'E2E FAILED 1: attribution kept';

 -- 2. Accepted: attribution with the click and tags.
 answer := api.record_marketing_context(coach, true, '2026-11-28', now() - interval '50 minutes', ctx);
 assert (answer ->> 'allowed')::boolean, 'E2E FAILED 2: accepted not allowed';
 assert exists (select 1 from internal.marketing_attribution where profile_id = coach and fbc like 'fb.1.%' and utm_campaign = 'launch'), 'E2E FAILED 2: attribution missing';

 -- 4. Registration: a recent, confirmed Webtools sign-up counts once (made recent inside this rollback).
 update auth.users set created_at = now() - interval '1 hour', email_confirmed_at = now() - interval '30 minutes',
   raw_user_meta_data = coalesce(raw_user_meta_data, '{}') || '{"signup_app":"webtools"}' where id = coach;
 first_id := api.claim_browser_meta_event(coach, 'CompleteRegistration', 'https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/logga-in', '{}');
 again_id := api.claim_browser_meta_event(coach, 'CompleteRegistration', 'https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/logga-in', '{}');
 assert first_id like 'tz_%' and first_id = again_id, 'E2E FAILED 4/17: registration not once with one event_id';
 -- 4. Another account gets its own registration, never this one's event_id (20270430090000).
 update auth.users set created_at = now() - interval '1 hour', email_confirmed_at = now() - interval '30 minutes',
   raw_user_meta_data = coalesce(raw_user_meta_data, '{}') || '{"signup_app":"webtools"}' where id = other;
 answer := api.record_marketing_context(other, true, '2026-11-28', now() - interval '45 minutes', ctx);
 again_id := api.claim_browser_meta_event(other, 'CompleteRegistration', 'https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/logga-in', '{}');
 assert again_id like 'tz_%' and again_id <> first_id, 'E2E FAILED 4: a second account shared the first account''s event_id';
 assert (select dedupe_key from internal.meta_events where event_id = again_id) = 'registration:' || other::text, 'E2E FAILED 4: key not per account';
 answer := api.record_marketing_context(other, false, '2026-11-28', now() - interval '44 minutes', '{}');

 -- 5. Trial: only once it has started, once.
 delete from core.personal_billing_accounts where profile_id = coach;
 assert api.claim_browser_meta_event(coach, 'StartTrial', null, '{}') is null, 'E2E FAILED 5: trial before it started';
 insert into core.personal_billing_accounts (profile_id) values (coach);
 first_id := api.claim_browser_meta_event(coach, 'StartTrial', null, '{}');
 assert first_id like 'tz_%' and first_id = api.claim_browser_meta_event(coach, 'StartTrial', null, '{}'), 'E2E FAILED 5: trial not once';

 -- 6. InitiateCheckout with the server's value, once per checkout.
 insert into internal.personal_billing_checkout_requests (id, profile_id, idempotency_key, billing_interval) values (req, coach, gen_random_uuid(), 'month');
 first_id := api.record_tacticsboard_checkout_event(req, 39, 'SEK', null, '{}', false);
 assert first_id like 'tz_%' and first_id = api.record_tacticsboard_checkout_event(req, 39, 'SEK', null, '{}', false), 'E2E FAILED 6: checkout not once';
 assert (select custom_data ->> 'value' from internal.meta_events where event_id = first_id) = '39', 'E2E FAILED 6: value';

 -- 7. The trial's 0 kr invoice is nothing.
 answer := api.record_tacticsboard_invoice_paid('in_e2eTrial', 'sub_e2eA', req::text, price_month, 0, 'sek', 'subscription_create', now_s, false, false, true, null);
 assert answer ->> 'state' = 'free_invoice', 'E2E FAILED 7: ' || answer::text;

 -- 8/10. The first paid invoice: Subscribe and Purchase, test mode allowed here.
 answer := api.record_tacticsboard_invoice_paid('in_e2eFirst', 'sub_e2eA', req::text, price_month, 3900, 'sek', 'subscription_cycle', now_s, false, false, true, null);
 assert (answer ->> 'queued')::int = 2, 'E2E FAILED 8: ' || answer::text;
 assert (select custom_data ->> 'order_id' from internal.meta_events where dedupe_key = 'purchase:in_e2eFirst') = 'in_e2eFirst', 'E2E FAILED 8: order_id';

 -- 11. The same webhook again: nothing new.
 answer := api.record_tacticsboard_invoice_paid('in_e2eFirst', 'sub_e2eA', req::text, price_month, 3900, 'sek', 'subscription_cycle', now_s, false, false, true, null);
 assert answer ->> 'state' = 'already_processed', 'E2E FAILED 11: ' || answer::text;
 -- A renewal is not a new subscriber.
 answer := api.record_tacticsboard_invoice_paid('in_e2eSecond', 'sub_e2eA', req::text, price_month, 3900, 'sek', 'subscription_cycle', now_s, false, false, true, null);
 assert answer ->> 'state' = 'renewal', 'E2E FAILED 11: renewal ' || answer::text;
 -- Production mode would never queue a test payment.
 answer := api.record_tacticsboard_invoice_paid('in_e2eLiveCheck', 'sub_e2eL', req::text, price_month, 3900, 'sek', 'subscription_create', now_s, false, false, false, null);
 assert answer ->> 'state' = 'test_payment', 'E2E FAILED 19: test payment in production mode';

 -- 14. An older yes never overwrites a newer no; 13. withdrawn cancels what waits.
 answer := api.record_marketing_context(coach, false, '2026-11-28', now() - interval '10 minutes', '{}');
 answer := api.record_marketing_context(coach, true, '2026-11-28', now() - interval '40 minutes', ctx);
 assert not (answer ->> 'marketing')::boolean and not (answer ->> 'allowed')::boolean, 'E2E FAILED 14: old yes won';
 assert not exists (select 1 from internal.meta_events where profile_id = coach and state = 'pending'), 'E2E FAILED 13: pending events left';
 assert not exists (select 1 from internal.marketing_attribution where profile_id = coach), 'E2E FAILED 13: attribution left';
 answer := api.record_tacticsboard_invoice_paid('in_e2eAfterNo', 'sub_e2eB', req::text, price_month, 3900, 'sek', 'subscription_create', now_s, false, false, true, null);
 assert answer ->> 'state' = 'not_allowed', 'E2E FAILED 13: payment after withdrawal ' || answer::text;

 -- 16. Support block: only a support admin, with a reason; cancels and stops.
 answer := api.record_marketing_context(coach, true, '2026-11-28', now() - interval '1 minute', ctx);
 perform set_config('request.jwt.claim.sub', coach::text, true);
 perform set_config('request.jwt.claims', jsonb_build_object('sub', coach, 'role', 'authenticated')::text, true);
 begin
  perform api.support_set_marketing_block(coach_address, true, 'E2E: should be refused');
  raise exception 'E2E FAILED 16: a non-admin could block';
 exception when insufficient_privilege then null;
 end;
 perform set_config('request.jwt.claim.sub', support::text, true);
 perform set_config('request.jwt.claims', jsonb_build_object('sub', support, 'role', 'authenticated')::text, true);
 answer := api.support_set_marketing_block(coach_address, true, 'E2E-test av spärren (syntetiskt konto)');
 assert (answer ->> 'blocked')::boolean, 'E2E FAILED 16: block';
 answer := api.record_marketing_context(coach, true, '2026-11-28', now(), ctx);
 assert (answer ->> 'blocked')::boolean and not (answer ->> 'allowed')::boolean, 'E2E FAILED 16: blocked account allowed';
 assert exists (select 1 from audit.command_events where command_type = 'support.marketing_blocked' and aggregate_id = coach and metadata::text not like '%@%'), 'E2E FAILED 16: log';
 perform set_config('request.jwt.claim.sub', '', true);

 -- 17. A known minor (synthetic youth in the demo club) is never tracked.
 if youth is not null then
  -- The youth's linked account (+minderarig, supabase/seeds/meta_e2e_minor.sql), or link one here.
  select profile_id into minor_account from core.person_account_links where club_person_id = youth and state = 'active' limit 1;
  if minor_account is null then
   insert into core.person_account_links (club_id, club_person_id, profile_id, state, verified_at, created_by)
   values (club, youth, other, 'active', now(), other);
   minor_account := other;
  end if;
  answer := api.record_marketing_context(minor_account, true, '2026-11-28', now(), ctx);
  assert (answer ->> 'blocked')::boolean and not (answer ->> 'allowed')::boolean, 'E2E FAILED 17: minor allowed';
  assert not exists (select 1 from internal.marketing_attribution where profile_id = minor_account), 'E2E FAILED 17: minor attribution';
 else
  raise notice 'Skipped 17: the synthetic youth was not found';
 end if;

 -- 20. Recovery of an already decided invoice makes nothing new.
 select count(*) into n from internal.meta_events;
 answer := api.record_tacticsboard_invoice_paid('in_e2eFirst', 'sub_e2eA', req::text, price_month, 3900, 'sek', 'subscription_cycle', now_s, false, false, true, null);
 assert answer ->> 'state' = 'already_processed' and n = (select count(*) from internal.meta_events), 'E2E FAILED 20';

 -- Never production's dataset: nothing here names it, and the Edge function refuses it outside production.
 raise notice 'E2E server checks: all passed (rolled back, nothing kept)';
end;
$e2e$;

rollback;
