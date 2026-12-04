// Meta Conversions API for Tacticsboard (docs/implementation/meta-conversions.md).
//
// From the browser (Webtools, allowed origins only):
// - context: the cookie banner's choice and, with consent, the ad click (fbc,
//   fbp, UTM) and this request's own address and user agent.
// - view_content: the product page was shown; sent straight to Meta with the
//   pixel's event_id. Anonymous, so only the browser's own identifiers.
// - registration / trial: checked against the database (a confirmed Webtools
//   sign-up, a trial just started) before it is queued; returns the event_id
//   for the pixel.
// From pg_cron (META_WORKER_TOKEN, its own): drain the outbox internal.meta_events.
//
// JWT is not checked at the gateway (config.toml): ViewContent is anonymous
// and pg_cron has no JWT. Everything else checks the user's token here, the
// origin is checked for the browser, and requests are limited per address
// and per account. Nothing from the browser can name a purchase or a price.
//
// The access token stays here. Payloads, addresses and e-mails are never
// logged, and a failure never reaches billing or sign-in.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2.57.4";
import { json } from "../_shared/billing_http.ts";
import { allowedWebOrigins, clientAddress } from "../_shared/sign_in_limits.ts";
import { tacticsboardProductionOrigins } from "../_shared/tacticsboard_billing.ts";
import { MinuteLimiter, parseBrowserMetaRequest } from "../_shared/meta_browser.ts";
import {
  checkDataset,
  cleanContext,
  cleanSourceUrl,
  datasetAllowed,
  type MetaConfig,
  metaConfig,
  type QueuedEvent,
  retryDelayMs,
  sendEvents,
  serverEvent,
  tacticsboardContent,
  testEventConfig,
  syntheticTestEvent,
  tooOld,
} from "../_shared/meta_capi.ts";
import { accountAllowed, issueTestSession, testAccounts, verifyTestSession } from "../_shared/meta_test_accounts.ts";
import { correlationId, sanitizedLog, withCorrelation } from "../_shared/observability.ts";
import { recoverInvoices } from "./recovery.ts";

const origins = allowedWebOrigins(Deno.env.get("TEAMZONE_EXTRA_WEB_ORIGINS"), tacticsboardProductionOrigins);
const extraHosts = [...origins].map((origin) => new URL(origin).hostname);
const perAddress = new MinuteLimiter(30);
const perAccount = new MinuteLimiter(10);
// The synthetic test event (A4b): a handful per minute even with the worker token.
const testEvents = new MinuteLimiter(3);

type ConsentState = { marketing: boolean; decided_at: string; allowed: boolean; blocked?: boolean };
/// The account's current choice for the browser, which adopts it when newer.
/// blocked: support's block or a known minor; the pixel stops on the device.
const consentAnswer = (state: ConsentState | null) =>
  state
    ? { marketing: state.marketing, decidedAt: Math.floor(Date.parse(state.decided_at) / 1000), blocked: state.blocked === true }
    : null;

function cors(origin: string): Record<string, string> {
  return {
    "access-control-allow-origin": origin,
    "access-control-allow-methods": "POST, OPTIONS",
    "access-control-allow-headers": "authorization, apikey, content-type, x-client-info",
    "vary": "Origin",
  };
}

async function matchesWorkerToken(request: Request, expected: string): Promise<boolean> {
  const presented = request.headers.get("x-teamzone-worker-token") ?? "";
  if (!presented || !expected) return false;
  const encoder = new TextEncoder();
  const [left, right] = (await Promise.all([
    crypto.subtle.digest("SHA-256", encoder.encode(presented)),
    crypto.subtle.digest("SHA-256", encoder.encode(expected)),
  ])).map((digest) => new Uint8Array(digest));
  let mismatch = left.length ^ right.length;
  for (let index = 0; index < Math.min(left.length, right.length); index++) mismatch |= left[index] ^ right[index];
  return mismatch === 0;
}

function adminClient(): SupabaseClient | null {
  const url = Deno.env.get("SUPABASE_URL");
  const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
  const secret = secretKeys.default ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  return url && secret ? createClient(url, secret, { auth: { persistSession: false } }) : null;
}

/// Sends what is due. One event per request, so one bad event never holds
/// up the others; a retry keeps the event's id and time.
export async function drain(
  admin: SupabaseClient, config: MetaConfig, requestId: string, batch = 50,
  accounts: Set<string> | null = testAccounts((name) => Deno.env.get(name)),
) {
  const { data, error } = await admin.schema("api").rpc("claim_meta_events", { batch_size: batch });
  if (error || !Array.isArray(data)) {
    sanitizedLog("meta.drain_failed", "error", requestId, { component: "meta", error_type: error?.code ?? "claim" });
    return { sent: 0, failed: 0 };
  }
  let sent = 0, failed = 0;
  for (const row of data as (QueuedEvent & { livemode: boolean; attempts: number })[]) {
    const finish = (outcome: string, code: string | null, retryAt: string | null = null) =>
      admin.schema("api").rpc("finish_meta_event", { target_event_id: row.id, outcome, code, retry_at: retryAt });
    if (!config.enabled) { await finish("cancelled", "tracking_disabled"); continue; }
    // Outside production only the listed test accounts (meta_test_accounts.ts).
    if (!accountAllowed(accounts, row.email)) { await finish("cancelled", "not_test_account"); continue; }
    // Stripe's test payments are never real conversions.
    if (!row.livemode && !config.testEventCode) { await finish("cancelled", "test_payment"); continue; }
    if (tooOld(row.event_time)) { await finish("failed", "too_old"); failed++; continue; }
    const outcome = await sendEvents(config, [await serverEvent(row)]);
    if (outcome.result === "sent") { await finish("sent", null); sent++; continue; }
    const delay = outcome.result === "retry" ? retryDelayMs(row.attempts) : null;
    if (delay !== null) {
      await finish("retry", outcome.code, new Date(Date.now() + delay).toISOString());
    } else {
      await finish("failed", outcome.code);
      failed++;
    }
    sanitizedLog("meta.send_failed", "warning", requestId, {
      component: "meta", operation: row.event_name, error_type: outcome.code, attempts: row.attempts,
    });
  }
  if (data.length > 0) {
    sanitizedLog("meta.drained", "info", requestId, { component: "meta", result: `sent_${sent}_failed_${failed}` });
  }
  return { sent, failed };
}

Deno.serve(async (request) => {
  const requestId = correlationId(request);
  const respond = (response: Response) => withCorrelation(response, requestId);
  const config = metaConfig((name) => Deno.env.get(name));

  if (request.headers.has("x-teamzone-worker-token")) {
    if (request.method !== "POST" || !await matchesWorkerToken(request, Deno.env.get("META_WORKER_TOKEN") ?? "")) {
      return respond(json(401, { error: "unauthorized" }));
    }
    const admin = adminClient();
    if (!admin) return respond(json(503, { error: "worker_not_configured" }));
    const action = await request.json().then((body) => body?.action, () => null);
    if (action === "recover_invoices") {
      return respond(json(200, await recoverInvoices(admin, config, requestId)));
    }
    // Does the installed token reach the configured dataset? Read only, no
    // event; works with tracking off, and never for a dataset this
    // environment may not use.
    // One synthetic test event to the test dataset (A4b), only where allowed.
    if (action === "send_test_event") {
      const testConfig = testEventConfig((name) => Deno.env.get(name));
      if (!testConfig) return respond(json(200, { ok: false, code: "test_event_not_allowed_here" }));
      if (!testEvents.allow("test")) return respond(json(429, { ok: false, code: "too_many_requests" }));
      const event = await syntheticTestEvent("https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/konto");
      const outcome = await sendEvents(testConfig, [event]);
      sanitizedLog("meta.test_event", outcome.result === "sent" ? "info" : "warning", requestId, {
        component: "meta", result: outcome.result, error_type: outcome.result === "sent" ? null : outcome.code,
      });
      // Meta's whole receipt, so "ok" is never just an HTTP status: events
      // received, its messages and fbtrace_id. The event is synthetic, so
      // nothing personal can be in it; the token never is.
      return respond(json(200, {
        ok: outcome.result === "sent", eventId: event.event_id, eventTime: event.event_time, datasetId: testConfig.datasetId,
        graphApiVersion: testConfig.graphApiVersion, testEventCode: testConfig.testEventCode,
        eventsReceived: outcome.receipt?.eventsReceived ?? null, messages: outcome.receipt?.messages ?? [],
        fbtraceId: outcome.receipt?.fbtraceId ?? null, ...(outcome.result === "sent" ? {} : { code: outcome.code }),
      }));
    }
    if (action === "check_dataset") {
      const datasetId = (Deno.env.get("META_PIXEL_ID") ?? "").trim();
      const production = Deno.env.get("TEAMZONE_ENV") === "production";
      if (!datasetAllowed(datasetId, production)) return respond(json(200, { ok: false, code: "dataset_not_allowed_here" }));
      return respond(json(200, { ...await checkDataset(config, datasetId), trackingEnabled: config.enabled }));
    }
    return respond(json(200, await drain(admin, config, requestId)));
  }

  const origin = request.headers.get("origin");
  if (!origin || !origins.has(origin)) return respond(json(403, { error: "not_allowed" }));
  const headers = cors(origin);
  if (request.method === "OPTIONS") return respond(new Response(null, { status: 204, headers }));
  if (request.method !== "POST") return respond(json(405, { error: "method_not_allowed" }, headers));

  let body;
  try {
    body = parseBrowserMetaRequest(await request.json());
  } catch {
    body = null;
  }
  if (!body) return respond(json(400, { error: "invalid_request" }, headers));
  const address = clientAddress(request.headers);
  if (!perAddress.allow(address)) return respond(json(429, { error: "too_many_requests" }, headers));
  const admin = adminClient();
  if (!admin) return respond(json(200, { enabled: false }, headers));

  // The browser's own context: this request's address and user agent.
  const context = cleanContext({
    client_ip_address: address,
    client_user_agent: request.headers.get("user-agent"),
    fbc: body.ids.fbc,
    fbp: body.ids.fbp,
  });

  // Outside production: only listed test accounts and their test sessions.
  const accounts = testAccounts((name) => Deno.env.get(name));
  const workerToken = Deno.env.get("META_WORKER_TOKEN") ?? "";

  try {
    if (body.action === "view_content") {
      if (!config.enabled) return respond(json(200, { enabled: false }, headers));
      if (accounts !== null && !await verifyTestSession(workerToken, body.testSession)) {
        return respond(json(200, { enabled: false }, headers));
      }
      const sourceUrl = cleanSourceUrl(body.sourceUrl, extraHosts);
      if (!sourceUrl) return respond(json(400, { error: "invalid_request" }, headers));
      const event = await serverEvent({
        id: body.eventId, event_name: "ViewContent", event_id: body.eventId, event_time: new Date().toISOString(),
        event_source_url: sourceUrl, action_source: "website", context, email: null, external_id: null,
        custom_data: {
          content_type: "product", content_category: tacticsboardContent.content_category,
          content_name: tacticsboardContent.content_name, content_ids: [tacticsboardContent.product],
        },
      });
      // Not queued: a view lost to Meta's outage is not worth keeping data for.
      const outcome = await sendEvents(config, [event], fetch, 4000);
      if (outcome.result !== "sent") {
        sanitizedLog("meta.send_failed", "warning", requestId, { component: "meta", operation: "ViewContent", error_type: outcome.code });
      }
      return respond(json(200, { enabled: true }, headers));
    }

    // The rest belongs to a signed-in person, never a live-lesson guest.
    const token = (request.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
    const { data: user } = token ? await admin.auth.getUser(token) : { data: null };
    if (!user?.user || user.user.is_anonymous) return respond(json(401, { error: "not_signed_in" }, headers));
    const profileId = user.user.id;
    if (!perAccount.allow(profileId)) return respond(json(429, { error: "too_many_requests" }, headers));
    if (body.action === "test_session") {
      // Production has no test sessions; elsewhere only a listed account gets one.
      const session = accounts !== null && accountAllowed(accounts, user.user.email) ? await issueTestSession(workerToken, profileId) : null;
      return respond(json(200, { testSession: session }, headers));
    }
    // Not a test account outside production: nothing is kept or sent, not even
    // the choice, and the browser keeps the pixel off.
    if (!accountAllowed(accounts, user.user.email)) return respond(json(200, { enabled: false }, headers));
    const record = async (granted: boolean) => {
      const { data, error } = await admin.schema("api").rpc("record_marketing_context", {
        target_profile_id: profileId, granted, policy_version: body.policyVersion,
        decided_at: new Date(body.decidedAt * 1000).toISOString(), context: { ...context, ...body.utm },
      });
      if (error) throw new Error(error.code ?? "database");
      return data as ConsentState;
    };

    if (body.action === "context") {
      // Tracking off: nothing to keep, but a withdrawal is always recorded.
      const state = config.enabled || !body.consent ? await record(body.consent) : null;
      return respond(json(200, { enabled: config.enabled, consent: consentAnswer(state) }, headers));
    }

    if (!config.enabled) return respond(json(200, { enabled: false }, headers));
    const sourceUrl = cleanSourceUrl(body.sourceUrl, extraHosts);
    if (!sourceUrl) return respond(json(400, { error: "invalid_request" }, headers));
    // A newer withdrawal on another device wins: then nothing is queued.
    const state = await record(true);
    if (!state.allowed) return respond(json(200, { enabled: true, eventId: null, consent: consentAnswer(state) }, headers));
    const { data: eventId } = await admin.schema("api").rpc("claim_browser_meta_event", {
      target_profile_id: profileId,
      event_name: body.action === "registration" ? "CompleteRegistration" : "StartTrial",
      source_url: sourceUrl, context,
    });
    // Sent at once rather than at the next minute's run.
    if (typeof eventId === "string") {
      const running = drain(admin, config, requestId, 10);
      const runtime = (globalThis as { EdgeRuntime?: { waitUntil(promise: Promise<unknown>): void } }).EdgeRuntime;
      if (runtime) runtime.waitUntil(running); else await running;
    }
    return respond(json(200, { enabled: true, eventId: typeof eventId === "string" ? eventId : null, consent: consentAnswer(state) }, headers));
  } catch {
    sanitizedLog("meta.request_failed", "error", requestId, { component: "meta", operation: body.action });
    return respond(json(200, { enabled: config.enabled, eventId: null }, headers));
  }
});
