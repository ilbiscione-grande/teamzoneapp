// Meta Conversions API (20270427090000) on top of Tacticsboard's billing, in
// PGlite: consent and its withdrawal, known minors, the browser's claims,
// InitiateCheckout, invoice.paid in any order and repeated, renewals, 0 kr
// and test invoices, the worker's claim and finish, and retention.
// node supabase/tests/meta_conversions.local.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { PGlite } from '../../.tmp-search-test/node_modules/@electric-sql/pglite/dist/index.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const db = new PGlite();
const id = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const coach = id(1), late = id(2), minor = id(3), app = id(4), denier = id(5), ward = id(6), support = id(7);
const as = (who, role) => db.query(
  "select set_config('request.jwt.claim.sub',$1,false), set_config('request.jwt.claims',$2,false), set_config('role',$3,false)",
  [who ?? '', JSON.stringify({ sub: who }), role]);
const call = async (who, sql, params = [], role = 'service_role') => {
  await as(who, role);
  const value = Object.values((await db.query(sql, params)).rows[0] ?? {})[0];
  await db.exec('reset role');
  return value;
};
const server = (sql, params) => call(null, sql, params, 'service_role');
const rows = async (sql, params = []) => (await db.query(sql, params)).rows;
const context = { client_ip_address: '203.0.113.7', client_user_agent: 'Mozilla/5.0 (test)', fbp: 'fb.1.1764324000000.1116446470',
  fbc: 'fb.1.1764324000000.IwAR2F4abcdefghij', utm_source: 'facebook', utm_campaign: 'launch' };
// The browser says when its choice was made; the answer is the account's
// current choice, and 'allowed' is what the server will act on.
let clock = Date.now() - 3600_000;
const consent = async (who, granted, extra = context, decidedAt = new Date(clock += 1000).toISOString(), version = '2026-11-28') =>
  (await server('select api.record_marketing_context($1,$2,$3,$4,$5)', [who, granted, version, decidedAt, JSON.stringify(extra)])).allowed;
const claim = (who, event) => server('select api.claim_browser_meta_event($1,$2,$3,$4)',
  [who, event, 'https://webtools.teamzoneapp.se/tacticsboard', JSON.stringify({ client_user_agent: 'Mozilla/5.0 (now)' })]);
const paid = (invoice, subscription, request, amount, reason, { live = true, renewals = false, test = false, price = 'price_LiveMonth', at } = {}) =>
  server('select api.record_tacticsboard_invoice_paid($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)',
    [invoice, subscription, request, price, amount, 'sek', reason, at ?? Math.floor(Date.now() / 1000), live, renewals, test,
      'https://webtools.teamzoneapp.se/konto']);
const events = who => rows('select event_name, dedupe_key, state, custom_data, context, livemode, action_source from internal.meta_events where profile_id = $1 order by created_at, event_name', [who]);

await db.exec(`create role anon; create role authenticated; create role service_role;
create schema internal; create schema api; create schema core; create schema auth; create schema audit; create schema extensions;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create function auth.jwt() returns jsonb language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb$$;
create function extensions.digest(value text, algorithm text) returns bytea language sql immutable as $$select sha256(convert_to(value,'utf8'))$$;
create table core.profiles(id uuid primary key);
insert into core.profiles values ('${coach}'),('${late}'),('${minor}'),('${app}'),('${denier}'),('${ward}'),('${support}');
create table auth.users(id uuid primary key, email text, email_confirmed_at timestamptz, created_at timestamptz default now(),
  is_anonymous boolean default false, raw_user_meta_data jsonb default '{}');
insert into auth.users(id, email, email_confirmed_at, raw_user_meta_data) values
  ('${coach}', 'Coach@Example.com', now(), '{"signup_app":"webtools"}'),
  ('${late}', 'late@example.com', null, '{"signup_app":"webtools"}'),
  ('${minor}', 'young@example.com', now(), '{"signup_app":"webtools"}'),
  ('${app}', 'player@example.com', now(), '{}'),
  ('${denier}', 'no@example.com', now(), '{"signup_app":"webtools"}'),
  ('${ward}', 'ward@example.com', now(), '{"signup_app":"webtools"}'),
  ('${support}', 'support@example.com', now(), '{}');
create table core.clubs(id uuid primary key);
create table core.club_people(id uuid, club_id uuid, birth_date date, birth_year smallint, primary key (id, club_id));
create table core.person_account_links(id uuid primary key default gen_random_uuid(), club_id uuid, club_person_id uuid,
  profile_id uuid, state text);
insert into core.club_people values ('${id(90)}', '${id(91)}', current_date - interval '15 years', null);
insert into core.person_account_links(club_id, club_person_id, profile_id, state) values ('${id(91)}', '${id(90)}', '${minor}', 'active');
create table audit.command_events(id bigserial, club_id uuid, actor_profile_id uuid, command_type text, aggregate_type text,
  aggregate_id uuid, metadata jsonb, reason text);
create table core.guardian_relations(id uuid primary key default gen_random_uuid(), club_id uuid, guardian_person_id uuid,
  child_person_id uuid, kind text, state text, starts_at timestamptz default now(), ends_at timestamptz);
create table internal.support_admins(profile_id uuid primary key, active boolean);
insert into internal.support_admins values ('${support}', true);
create function internal.actor_is_support_admin() returns boolean language sql stable security definer set search_path = '' as
  $$ select exists (select 1 from internal.support_admins where profile_id = auth.uid() and active) $$;
create function internal.support_reason(reason text) returns text language plpgsql immutable set search_path = '' as $$
begin if reason is null or length(btrim(reason)) not between 5 and 500 then raise invalid_parameter_value using message = 'invalid_reason'; end if;
return btrim(reason); end $$;
grant execute on function internal.actor_is_support_admin(), internal.support_reason(text) to authenticated;
create table internal.billing_provider_events(id uuid primary key default gen_random_uuid(), provider text, environment text,
  provider_event_id_hash bytea, provider_revision bigint, event_type text, payload_sha256 bytea, signature_verified_at timestamptz,
  received_at timestamptz default now(), processed_at timestamptz, processing_state text default 'pending', failure_code text,
  unique (provider, environment, provider_event_id_hash));
grant usage on schema api, internal, core, auth, extensions to authenticated, service_role;`);
for (const name of ['20270204090000_tacticsboard_personal_billing', '20270205090000_tacticsboard_personal_checkout',
  '20270427090000_meta_conversions', '20270428090000_meta_conversions_review', '20270429090000_marketing_minors_and_blocks'])
  await db.exec(read(`supabase/migrations/${name}.sql`));

// 20270430090000 moves rows made with the old shared keys: only the key
// changes, so nothing is sent again and no conversion is added.
await db.query(`insert into internal.meta_events (profile_id, event_name, dedupe_key, event_id, event_time, state, sent_at, attempts)
  values ($1, 'CompleteRegistration', 'registration', 'tz_' || repeat('a', 32), now(), 'sent', now(), 1),
         ($2, 'StartTrial', 'trial', 'tz_' || repeat('b', 32), now(), 'pending', null, 0)`, [support, ward]);
const beforeMove = await rows('select event_id, state, sent_at, attempts from internal.meta_events order by event_id');
await db.exec(read('supabase/migrations/20270430090000_meta_event_keys_per_account.sql'));
const moved = await rows('select event_id, dedupe_key, state, sent_at, attempts from internal.meta_events order by event_id');
assert.deepEqual(moved.map(({ dedupe_key, ...rest }) => rest), beforeMove, 'same rows, ids and states: nothing new, nothing resent');
assert.deepEqual(moved.map(r => r.dedupe_key), [`registration:${support}`, `trial:${ward}`]);
await db.query('delete from internal.meta_events');

// _fbc/_fbp: Meta's format with any subdomain index and an optional appendix; nothing else.
for (const [value, ok] of [['fb.3.1795948845107.E2Etest_meta1regist', true], ['fb.1.1554763741205.AbCdEfGhIjKlMn.ABcDEFGh', true],
  ['fb.10.1795948845107.E2Etest_meta1regist', false], ['fb.1.17959.E2Etest_meta1regist', false], ['fb.1.1795948845107.bad value', false]])
  assert.equal((await rows('select internal.marketing_fbc($1) v', [value]))[0].v, ok ? value : null, value);
for (const [value, ok] of [['fb.3.1795948845107.1116446470', true], ['fb.1.1596403881668.1116446470.AQ', true], ['fb.1.1596403881668.abc', false]])
  assert.equal((await rows('select internal.marketing_fbp($1) v', [value]))[0].v, ok ? value : null, value);
await db.exec(`insert into internal.personal_billing_prices(billing_interval, livemode, provider_price_ref)
  values ('month', true, 'price_LiveMonth'), ('year', true, 'price_LiveYear'), ('month', false, 'price_Month')`);

await db.exec('begin');

// Clients reach none of it.
for (const role of ['anon', 'authenticated']) {
  await db.exec('savepoint s');
  await assert.rejects(call(coach, "select api.record_marketing_context($1,true,'2026-11-28',now(),'{}')", [coach], role), /permission denied/);
  await db.exec('rollback to s');
  await db.exec('savepoint s');
  await assert.rejects(call(coach, 'select count(*) from internal.meta_events', [], role), /permission denied/);
  await db.exec('rollback to s');
}

// 1. Denied: nothing is kept or queued.
assert.equal(await consent(denier, false), false);
assert.equal(await claim(denier, 'CompleteRegistration'), null);
assert.equal((await rows('select * from internal.marketing_attribution where profile_id = $1', [denier])).length, 0);

// 2. Accepted: attribution kept; a confirmed Webtools sign-up counts once.
assert.equal(await consent(coach, true), true);
const [stored] = await rows('select * from internal.marketing_attribution where profile_id = $1', [coach]);
assert.equal(stored.fbc, context.fbc);
assert.equal(stored.utm_campaign, 'launch');
const registration = await claim(coach, 'CompleteRegistration');
assert.match(registration, /^tz_[0-9a-f]{32}$/);
assert.equal(await claim(coach, 'CompleteRegistration'), registration, 'a reload gets the same event_id');
// The request's own user agent wins; the stored click fills in.
let [queued] = await events(coach);
assert.equal(queued.context.client_user_agent, 'Mozilla/5.0 (now)');
assert.equal(queued.context.fbc, context.fbc);
assert.deepEqual(queued.custom_data, { content_name: 'Tacticsboard', status: 'completed' });

// Not confirmed yet, a TeamZone-app sign-up, or a known minor: no event.
await consent(late, true); await consent(app, true);
assert.equal(await claim(late, 'CompleteRegistration'), null);
assert.equal(await claim(app, 'CompleteRegistration'), null);
assert.equal(await consent(minor, true), false);
assert.equal(await claim(minor, 'CompleteRegistration'), null);
assert.equal((await rows('select * from internal.marketing_attribution where profile_id = $1', [minor])).length, 0);

// 8. StartTrial only once the trial has really started.
assert.equal(await claim(coach, 'StartTrial'), null);
await db.query("insert into core.personal_billing_accounts(profile_id) values ($1)", [coach]);
const trial = await claim(coach, 'StartTrial');
assert.match(trial, /^tz_/);
assert.notEqual(trial, registration);

// Once per account, not once in all (found end to end 2026-11-29): three
// accounts each sign up and start a trial; six events, six event_ids, none
// shared, and a repeat is the same event. The deep test address's _fbc/_fbp
// (index 3) are kept.
const three = [id(11), id(12), id(13)];
const deep = { ...context, fbc: 'fb.3.1795948845107.E2Etest_meta1regist', fbp: 'fb.3.1795948845107.1116446470' };
const seen = new Set([registration, trial]);
for (const [index, who] of three.entries()) {
  await db.query('insert into core.profiles values ($1)', [who]);
  await db.query("insert into auth.users(id, email, email_confirmed_at, raw_user_meta_data) values ($1, $2, now(), '{\"signup_app\":\"webtools\"}')",
    [who, `three${index}@example.com`]);
  assert.equal(await consent(who, true, deep), true);
  const [kept] = await rows('select fbc, fbp from internal.marketing_attribution where profile_id = $1', [who]);
  assert.deepEqual(kept, { fbc: deep.fbc, fbp: deep.fbp }, 'index 3 is kept');
  const signUp = await claim(who, 'CompleteRegistration');
  await db.query('insert into core.personal_billing_accounts(profile_id) values ($1)', [who]);
  const started = await claim(who, 'StartTrial');
  for (const value of [signUp, started]) { assert.match(value, /^tz_[0-9a-f]{32}$/); assert.ok(!seen.has(value), "never another account's event_id"); seen.add(value); }
  assert.equal(await claim(who, 'CompleteRegistration'), signUp, 'a repeat is the same event');
  assert.equal(await claim(who, 'StartTrial'), started);
  assert.deepEqual((await rows('select dedupe_key from internal.meta_events where profile_id = $1 order by dedupe_key', [who])).map(r => r.dedupe_key),
    [`registration:${who}`, `trial:${who}`]);
}
assert.equal(seen.size, 8);
for (const who of three) await db.query('delete from internal.meta_events where profile_id = $1', [who]);
await db.exec('savepoint s'); await assert.rejects(claim(coach, 'Purchase'), /invalid_event/); await db.exec('rollback to s');

// 7. InitiateCheckout with the server's value, once per checkout.
await db.query("insert into internal.personal_billing_checkout_requests(id, profile_id, idempotency_key, billing_interval) values ($1,$2,$3,'month')",
  [id(50), coach, id(51)]);
const checkout = await server("select api.record_tacticsboard_checkout_event($1, 39, 'SEK', 'https://webtools.teamzoneapp.se/konto', '{}', true)", [id(50)]);
assert.match(checkout, /^tz_/);
assert.equal(await server("select api.record_tacticsboard_checkout_event($1, 39, 'SEK', null, '{}', true)", [id(50)]), checkout);
assert.equal(await server("select api.record_tacticsboard_checkout_event($1, 0, 'SEK', null, '{}', true)", [id(52)]), null);

// 9/14. The trial's 0 kr invoice is nothing; the first paid one (here before
// the subscription is known: only the checkout's metadata binds it) is
// Subscribe and Purchase, and a repeat changes nothing.
assert.equal((await paid('in_trial', 'sub_A', id(50), 0, 'subscription_create')).state, 'free_invoice');
assert.equal((await paid('in_first', 'sub_A', id(50), 3900, 'subscription_cycle')).queued, 2);
const before = (await events(coach)).length;
await paid('in_first', 'sub_A', id(50), 3900, 'subscription_cycle');
let mine = await events(coach);
assert.equal(mine.length, before, 'a repeated webhook adds nothing');
assert.deepEqual(mine.map(e => e.event_name).sort(),
  ['CompleteRegistration', 'InitiateCheckout', 'Purchase', 'StartTrial', 'Subscribe']);
const purchase = mine.find(e => e.event_name === 'Purchase');
assert.deepEqual(purchase.custom_data, { content_type: 'product', content_name: 'Tacticsboard',
  content_ids: ['tacticsboard_monthly'], order_id: 'in_first', currency: 'SEK', value: 39 });
assert.equal(purchase.action_source, 'system_generated');
// The webhook has no browser: the stored click and agent are used, never Stripe's.
assert.equal(purchase.context.client_user_agent, 'Mozilla/5.0 (test)');

// A renewal is not a new subscriber, and not a Purchase unless asked for.
assert.equal((await paid('in_second', 'sub_A', id(50), 3900, 'subscription_cycle')).state, 'renewal');
assert.equal((await paid('in_third', 'sub_A', id(50), 3900, 'subscription_cycle', { renewals: true })).queued, 1);
assert.equal((await events(coach)).filter(e => e.event_name === 'Subscribe').length, 1);

// 11/19. A yearly purchase straight away; a test payment only where test events are on.
await db.query("insert into internal.personal_billing_checkout_requests(id, profile_id, idempotency_key, billing_interval) values ($1,$2,$3,'year')",
  [id(60), late, id(61)]);
assert.equal((await paid('in_test', 'sub_T', id(60), 29250, 'subscription_create', { live: false, price: 'price_Month' })).state, 'test_payment');
const year = await paid('in_year', 'sub_Y', id(60), 29250, 'subscription_create', { price: 'price_LiveYear' });
assert.equal(year.queued, 2);
const yearly = (await events(late)).find(e => e.event_name === 'Subscribe');
assert.deepEqual(yearly.custom_data, { content_name: 'Tacticsboard', content_ids: ['tacticsboard_yearly'], currency: 'SEK', value: 292.5 });
assert.equal(yearly.action_source, 'website');
const testOn = await paid('in_test2', 'sub_T2', id(60), 3900, 'subscription_create', { live: false, test: true, price: 'price_Month' });
assert.equal(testOn.queued, 2);
assert.equal((await rows("select livemode from internal.meta_events where dedupe_key = 'purchase:in_test2'"))[0].livemode, false);
assert.equal((await paid('in_x', 'sub_X', id(99), 3900, 'subscription_create')).state, 'not_bound');
assert.equal((await paid('bad', 'sub_X', id(99), 3900, 'subscription_create')).state, 'rejected');

// Old events are not queued (Meta takes at most 7 days).
assert.equal((await paid('in_old', 'sub_O', id(60), 3900, 'subscription_create', { at: Math.floor(Date.now() / 1000) - 8 * 86400 })).state, 'not_allowed');

// The worker: a batch with the e-mail for hashing, then its outcome.
let batch = await server('select api.claim_meta_events(3)');
assert.equal(batch.length, 3);
assert.equal(batch[0].email, 'Coach@Example.com');
assert.equal(batch[0].external_id, coach);
assert.equal((await server('select api.claim_meta_events(3)')).length, 3, 'claimed rows are leased, the next ones come');
await server("select api.finish_meta_event($1, 'sent', null, null)", [batch[0].id]);
await server("select api.finish_meta_event($1, 'retry', 'http_503', now() - interval '1 second')", [batch[1].id]);
await server("select api.finish_meta_event($1, 'failed', 'meta_100', null)", [batch[2].id]);
const [done] = await rows('select state, context, sent_at from internal.meta_events where id = $1', [batch[0].id]);
assert.equal(done.state, 'sent'); assert.deepEqual(done.context, {}); assert.ok(done.sent_at);
const [again] = await rows('select state, attempts, event_id, event_time from internal.meta_events where id = $1', [batch[1].id]);
assert.equal(again.state, 'pending'); assert.equal(again.attempts, 1);
const retried = (await server('select api.claim_meta_events(50)')).find(e => e.id === batch[1].id);
assert.equal(retried.event_id, batch[1].event_id, 'a retry keeps the event_id');
assert.equal(Date.parse(retried.event_time), Date.parse(batch[1].event_time), 'and the event_time');
await db.exec('savepoint s'); await assert.rejects(server("select api.finish_meta_event($1, 'odd', null, null)", [batch[0].id]), /invalid_outcome/); await db.exec('rollback to s');

// 3/18. Withdrawn during the trial: attribution gone, waiting events
// cancelled, and a later payment from Stripe is not queued.
await db.exec("update internal.meta_events set state = 'pending', lease_until = null where profile_id = '" + late + "' and state = 'sending'");
assert.equal(await consent(late, false, {}), false);
assert.equal((await rows('select * from internal.marketing_attribution where profile_id = $1', [late])).length, 0);
assert.ok((await events(late)).every(e => e.state === 'cancelled' || e.state === 'sent' || e.state === 'failed'));
assert.equal((await paid('in_year2', 'sub_Y', id(60), 39000, 'subscription_cycle', { renewals: true, price: 'price_LiveYear' })).state, 'not_allowed');
// A lease that ran out is re-checked: withdrawn consent cancels it.
await db.exec("update internal.meta_events set state = 'sending', lease_until = now() - interval '1 minute' where dedupe_key = 'subscribe:sub_Y'");
await server('select api.claim_meta_events(50)');
assert.equal((await rows("select state, finished_code from internal.meta_events where dedupe_key = 'subscribe:sub_Y'"))[0].finished_code, 'consent_withdrawn');

// Retention: expired attribution and old outbox rows go.
await db.exec("update internal.marketing_attribution set expires_at = now() - interval '1 day'");
await db.exec("update internal.meta_events set created_at = now() - interval '31 days' where state in ('sent','failed','cancelled')");
assert.ok((await rows('select internal.apply_marketing_retention() n'))[0].n > 0, 'run by pg_cron as the owner');
assert.equal((await rows('select * from internal.marketing_attribution')).length, 0);
assert.equal((await rows("select * from internal.meta_events where state in ('sent','failed','cancelled')")).length, 0);

// ---- After review (20270428090000) ----
await db.exec("delete from internal.meta_events; delete from internal.marketing_consents; delete from internal.marketing_attribution");
const ago = days => new Date(Date.now() - days * 86400_000).toISOString();

// 2. Accepted on the computer (day 3), withdrawn on the phone (day 2); the
// computer's old cookie comes back and does not win. Its answer says "no".
assert.equal(await consent(coach, true, context, ago(3)), true);
const withdrawnAt = ago(2);
assert.equal(await consent(coach, false, {}, withdrawnAt), false);
const back = await server('select api.record_marketing_context($1,true,$2,$3,$4)', [coach, '2026-11-28', ago(3), JSON.stringify(context)]);
assert.equal(back.marketing, false, 'an older yes does not overwrite a newer no');
assert.equal(back.allowed, false);
assert.equal(Date.parse(back.decided_at), Date.parse(withdrawnAt));
assert.equal((await rows('select * from internal.marketing_attribution where profile_id = $1', [coach])).length, 0);
assert.equal(await claim(coach, 'CompleteRegistration'), null);
// A newer yes (asked again on the computer) does count.
assert.equal(await consent(coach, true, context, ago(1)), true);
assert.match(await claim(coach, 'CompleteRegistration'), /^tz_/);
// A choice dated in the future is taken as now, so it cannot lock out later choices.
await consent(late, true, context, new Date(Date.now() + 86400_000).toISOString());
assert.ok(Date.parse((await rows('select decided_at from internal.marketing_consents where profile_id = $1', [late]))[0].decided_at) <= Date.now() + 1000);

// 7. Consent expires on the server too (182 days), and an old policy version does not count.
await db.query("update internal.marketing_consents set decided_at = now() - interval '183 days' where profile_id = $1", [coach]);
assert.equal((await rows('select internal.marketing_allowed($1) a', [coach]))[0].a, false);
assert.equal(await consent(coach, true, context, ago(0), '2026-01-01'), false, 'an old policy version is not consent');

// 7. Address and user agent: 30 days from the last visit; the click stays 90.
assert.equal(await consent(coach, true, context, ago(0)), true);
await db.query("update internal.marketing_attribution set captured_at = now() - interval '31 days' where profile_id = $1", [coach]);
await db.query("insert into internal.personal_billing_checkout_requests(id, profile_id, idempotency_key, billing_interval) values ($1,$2,$3,'month')", [id(70), coach, id(71)]);
await server("select api.record_tacticsboard_checkout_event($1, 39, 'SEK', null, '{}', true)", [id(70)]);
const [stale] = await rows("select context from internal.meta_events where dedupe_key like 'checkout:%' and profile_id = $1", [coach]);
assert.equal(stale.context.client_ip_address, undefined, 'a stale address is not sent');
assert.equal(stale.context.fbc, context.fbc, 'the click still is');
await rows('select internal.apply_marketing_retention()');
const [kept] = await rows('select * from internal.marketing_attribution where profile_id = $1', [coach]);
assert.equal(kept.client_ip_address, null); assert.equal(kept.client_user_agent, null); assert.equal(kept.fbc, context.fbc);

// 6. A webhook repeated after the outbox rows are gone cannot count again:
// the payment is older than 7 days by then.
assert.equal((await paid('in_first', 'sub_A', id(50), 3900, 'subscription_cycle', { at: Math.floor(Date.now() / 1000) - 31 * 86400 })).state, 'already_processed');
assert.equal((await rows("select * from internal.meta_events where dedupe_key = 'purchase:in_first'")).length, 0);

// 5. The worker uses its own Vault secret.
assert.match((await rows("select pg_get_functiondef('internal.invoke_meta_conversions_worker'::regproc) d"))[0].d, /meta_worker_token/);
assert.doesNotMatch((await rows("select pg_get_functiondef('internal.invoke_meta_conversions_worker'::regproc) d"))[0].d, /support_email_worker_token/);

// ---- Minors and the support block (20270429090000) ----
// A club person with an active guardian is a minor, also without a birth date.
await db.query("insert into core.club_people values ($1, $2, null, null)", [id(92), id(91)]);
await db.query("insert into core.person_account_links(club_id, club_person_id, profile_id, state) values ($1, $2, $3, 'active')", [id(91), id(92), ward]);
assert.equal(await consent(ward, true, context, ago(0)), true, 'no guardian yet');
await db.query("insert into core.guardian_relations(club_id, guardian_person_id, child_person_id, kind, state) values ($1, $2, $3, 'guardian', 'active')", [id(91), id(93), id(92)]);
const wardAnswer = await server('select api.record_marketing_context($1,true,$2,$3,$4)', [ward, '2026-11-28', ago(0), JSON.stringify(context)]);
assert.equal(wardAnswer.allowed, false);
assert.equal(wardAnswer.blocked, true, 'the browser is told to stop the pixel');
assert.equal((await rows('select * from internal.marketing_attribution where profile_id = $1', [ward])).length, 0);
await db.query("update core.guardian_relations set state = 'ended'");
assert.equal((await server('select api.record_marketing_context($1,true,$2,$3,$4)', [ward, '2026-11-28', ago(0), JSON.stringify(context)])).allowed, true, 'an ended guardianship no longer counts');

// The block: only support admins, with a reason, by e-mail; it cancels what waits.
assert.equal(await consent(late, true, context, ago(0)), true);
await db.query("insert into internal.personal_billing_checkout_requests(id, profile_id, idempotency_key, billing_interval) values ($1,$2,$3,'year')", [id(80), late, id(81)]);
const waiting = await server("select api.record_tacticsboard_checkout_event($1, 390, 'SEK', null, '{}', true)", [id(80)]);
assert.match(waiting, /^tz_/);
const block = (who, email, blocked, reason = 'Förälder hörde av sig 2026-11-28') =>
  call(who, 'select api.support_set_marketing_block($1,$2,$3)', [email, blocked, reason], 'authenticated');
await db.exec('savepoint s'); await assert.rejects(block(coach, 'late@example.com', true), /not_found/, 'not a support admin'); await db.exec('rollback to s');
await db.exec('savepoint s'); await assert.rejects(block(support, 'late@example.com', true, 'x'), /invalid_reason/); await db.exec('rollback to s');
await db.exec('savepoint s'); await assert.rejects(block(support, 'nobody@example.com', true), /not_found/); await db.exec('rollback to s');
await db.exec('savepoint s'); await assert.rejects(call(null, 'select api.support_set_marketing_block($1,true,$2)', ['late@example.com', 'Förälder hörde av sig'], 'anon'), /permission denied/); await db.exec('rollback to s');
const blocked = await block(support, ' LATE@example.com ', true);
assert.equal(blocked.blocked, true); assert.equal(blocked.events_cancelled, 1);
assert.equal((await rows("select state, finished_code from internal.meta_events where event_id = $1", [waiting]))[0].finished_code, 'blocked');
assert.equal((await rows('select * from internal.marketing_attribution where profile_id = $1', [late])).length, 0);
const [logged] = await rows("select reason, metadata from audit.command_events where command_type = 'support.marketing_blocked'");
assert.equal(logged.reason, 'Förälder hörde av sig 2026-11-28');
assert.ok(!JSON.stringify(logged.metadata).includes('@'), 'no address in the log');
// Blocked: a "yes" does not count, the answer says blocked, no event is queued, and Stripe's payment neither.
const lateAnswer = await server('select api.record_marketing_context($1,true,$2,$3,$4)', [late, '2026-11-28', ago(0), JSON.stringify(context)]);
assert.equal(lateAnswer.allowed, false); assert.equal(lateAnswer.blocked, true);
assert.equal((await paid('in_blocked', 'sub_B', id(80), 39000, 'subscription_create', { price: 'price_LiveYear' })).state, 'not_allowed');
const status = await call(support, 'select api.support_marketing_block_status($1)', ['late@example.com'], 'authenticated');
assert.deepEqual([status.blocked, status.allowed], [true, false]);
// Unblocked: the person's own consent counts again; the cancelled event is not revived.
await block(support, 'late@example.com', false, 'Kontot tillhör en vuxen tränare');
assert.equal((await server('select api.record_marketing_context($1,true,$2,$3,$4)', [late, '2026-11-28', ago(0), JSON.stringify(context)])).allowed, true);
assert.equal(await server("select api.record_tacticsboard_checkout_event($1, 390, 'SEK', null, '{}', true)", [id(80)]), null,
  'a cancelled event is never made again');

// Recovery after Stripe's day: the same invoices again make nothing new.
const known = (await rows("select count(*)::int n from internal.meta_events")).at(0).n;
assert.equal((await paid('in_year', 'sub_Y', id(60), 29250, 'subscription_create', { price: 'price_LiveYear' })).state, 'already_processed');
assert.equal((await paid('in_blocked', 'sub_B', id(80), 39000, 'subscription_create', { price: 'price_LiveYear' })).state, 'already_processed', 'decided while blocked: not revived after unblocking');
assert.equal((await rows("select count(*)::int n from internal.meta_events")).at(0).n, known);

// A payment the webhook lost (never decided) is recovered once, with
// today's consent check; one older than 7 days is not.
await db.query("insert into internal.personal_billing_checkout_requests(id, profile_id, idempotency_key, billing_interval) values ($1,$2,$3,'month')", [id(85), late, id(86)]);
const lost = await paid('in_lost', 'sub_L', id(85), 3900, 'subscription_create', { at: Math.floor(Date.now() / 1000) - 2 * 86400 });
assert.equal(lost.queued, 2);
assert.equal((await paid('in_lost', 'sub_L', id(85), 3900, 'subscription_create')).state, 'already_processed');
assert.equal((await paid('in_lostold', 'sub_O2', id(85), 3900, 'subscription_create', { at: Math.floor(Date.now() / 1000) - 8 * 86400 })).state, 'not_allowed');

console.log('meta_conversions: all cases passed');

