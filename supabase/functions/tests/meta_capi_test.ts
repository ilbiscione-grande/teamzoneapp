import { assert, assertEquals } from "jsr:@std/assert@1.0.14";
import {
  checkoutValue,
  classifyResponse,
  cleanContext,
  cleanCustomData,
  cleanSourceUrl,
  eventsEndpoint,
  invoiceSubscription,
  metaConfig,
  normalizeEmail,
  requestBody,
  retryDelayMs,
  sendEvents,
  serverEvent,
  tooOld,
} from "../_shared/meta_capi.ts";
import { MinuteLimiter, parseBrowserMetaRequest } from "../_shared/meta_browser.ts";
import { recordTacticsboardInvoice, tacticsboardInvoice } from "../_shared/meta_stripe.ts";

const env = (values: Record<string, string>) => (name: string) => values[name];
const live = {
  META_TRACKING_ENABLED: "true",
  META_PIXEL_ID: "1200000000000001",
  META_ACCESS_TOKEN: "EAAtesttoken0000000000000000",
  META_TEST_EVENT_CODE: "TEST27963",
};

Deno.test("tracking is off unless enabled and complete", () => {
  assertEquals(metaConfig(env({})).enabled, false);
  assertEquals(metaConfig(env({ ...live, META_TRACKING_ENABLED: "false" })).enabled, false);
  assertEquals(metaConfig(env({ ...live, META_ACCESS_TOKEN: "" })).enabled, false);
  assertEquals(metaConfig(env(live)).enabled, true);
  assertEquals(metaConfig(env(live)).graphApiVersion, "v25.0");
  assertEquals(metaConfig(env({ ...live, META_GRAPH_API_VERSION: "v26.0" })).graphApiVersion, "v26.0");
  assertEquals(metaConfig(env({ ...live, META_GRAPH_API_VERSION: "latest" })).graphApiVersion, "v25.0");
});

Deno.test("a simulated outage reaches no host, and never in production", async () => {
  assertEquals(metaConfig(env(live)).simulateOutage, false);
  const outage = metaConfig(env({ ...live, META_SIMULATE_OUTAGE: "true" }));
  assertEquals(outage.simulateOutage, true);
  assertEquals(eventsEndpoint(outage), "https://graph.facebook.invalid/v25.0/1200000000000001/events");
  assertEquals(metaConfig(env({ ...live, META_SIMULATE_OUTAGE: "true", TEAMZONE_ENV: "production" })).simulateOutage, false);
  assertEquals(eventsEndpoint(metaConfig(env(live))), "https://graph.facebook.com/v25.0/1200000000000001/events");
  // The network error is retried, so nothing is lost while Meta is away.
  const failing = (() => Promise.reject(new TypeError("dns error"))) as unknown as typeof fetch;
  assertEquals((await sendEvents(outage, [{ event_name: "Purchase" }], failing)).result, "retry");
  // A wrong API version is not an outage: Meta fails it for good.
  assertEquals(classifyResponse(400, { error: { code: 2500 } }).result, "failed");
});

Deno.test("the test event code is never used in production", () => {
  assertEquals(metaConfig(env(live)).testEventCode, "TEST27963");
  assertEquals(metaConfig(env({ ...live, TEAMZONE_ENV: "production" })).testEventCode, null);
  const body = JSON.parse(requestBody(metaConfig(env(live)), [{ event_name: "Purchase" }]));
  assertEquals(body.test_event_code, "TEST27963");
  assertEquals(Object.keys(body).sort(), ["access_token", "data", "test_event_code"]);
  const production = JSON.parse(requestBody(metaConfig(env({ ...live, TEAMZONE_ENV: "production" })), []));
  assertEquals("test_event_code" in production, false);
});

Deno.test("e-mail is normalised and hashed, the browser's ids are not", async () => {
  assertEquals(normalizeEmail("  Coach@Example.COM "), "coach@example.com");
  assertEquals(normalizeEmail("not an address"), null);
  const event = await serverEvent({
    id: "1", event_name: "CompleteRegistration", event_id: "tz_1", event_time: "2026-11-28T10:00:00Z",
    event_source_url: "https://webtools.teamzoneapp.se/logga-in", action_source: "website",
    custom_data: { content_name: "Tacticsboard", status: "completed", phone: "070" },
    context: { client_ip_address: "203.0.113.7", client_user_agent: "Mozilla/5.0 test", fbp: "fb.1.1596403881668.1116446470" },
    email: " Coach@Example.com", external_id: "00000000-0000-4000-8000-000000000001",
  });
  const user = event.user_data as Record<string, unknown>;
  assertEquals((user.em as string[])[0].length, 64);
  assertEquals((user.external_id as string[])[0].length, 64);
  assertEquals(user.client_ip_address, "203.0.113.7");
  assertEquals(user.fbp, "fb.1.1596403881668.1116446470");
  assertEquals(event.event_time, Date.parse("2026-11-28T10:00:00Z") / 1000);
  assertEquals(event.custom_data, { content_name: "Tacticsboard", status: "completed" });
  assertEquals(event.action_source, "website");
});

Deno.test("em is the documented SHA-256 of the normalised address", async () => {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("coach@example.com"));
  const hex = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
  const event = await serverEvent({
    id: "1", event_name: "StartTrial", event_id: "tz_2", event_time: new Date().toISOString(),
    event_source_url: null, action_source: "website", custom_data: {}, context: {},
    email: "COACH@example.com", external_id: null,
  });
  assertEquals((event.user_data as { em: string[] }).em, [hex]);
  // No user agent: not a website event.
  assertEquals(event.action_source, "system_generated");
});

Deno.test("ViewContent carries no e-mail or external id", async () => {
  const event = await serverEvent({
    id: "1", event_name: "ViewContent", event_id: "tz_3", event_time: new Date().toISOString(),
    event_source_url: "https://webtools.teamzoneapp.se/tacticsboard", action_source: "website",
    custom_data: {}, context: { client_user_agent: "Mozilla/5.0 test" }, email: "a@b.se", external_id: "x",
  });
  assertEquals(Object.keys(event.user_data as object), ["client_user_agent"]);
});

Deno.test("nothing invalid or invented reaches user_data", () => {
  assertEquals(cleanContext({ client_ip_address: "unknown", client_user_agent: "x", fbc: "abc", fbp: "fb.1.x.y" }), {});
  assertEquals(cleanContext({ client_ip_address: "2001:db8::1" }), { client_ip_address: "2001:db8::1" });
  assertEquals(cleanContext({ client_ip_address: "999.1.1.1" }), {});
});

Deno.test("the source address loses its query and must be ours", () => {
  assertEquals(cleanSourceUrl("https://webtools.teamzoneapp.se/logga-in?email=a@b.se&token=x#y"), "https://webtools.teamzoneapp.se/logga-in");
  assertEquals(cleanSourceUrl("https://evil.example/tacticsboard"), null);
  assertEquals(cleanSourceUrl("http://webtools.teamzoneapp.se/"), null);
  assertEquals(cleanSourceUrl("https://teamzone-webtools.hosted.app/x", ["teamzone-webtools.hosted.app"]), "https://teamzone-webtools.hosted.app/x");
});

Deno.test("custom data keeps only the event's own, valid keys", () => {
  assertEquals(cleanCustomData("Purchase", { value: 39, currency: "SEK", order_id: "in_1", email: "x", content_ids: ["tacticsboard_monthly"] }),
    { value: 39, currency: "SEK", order_id: "in_1", content_ids: ["tacticsboard_monthly"] });
  assertEquals(cleanCustomData("Purchase", { value: 0, currency: "sek" }), {});
});

Deno.test("retries: 5xx, 429, timeouts and transient errors; not 4xx", () => {
  assertEquals(classifyResponse(200, {}), { result: "sent" });
  assertEquals(classifyResponse(503, null), { result: "retry", code: "http_503" });
  assertEquals(classifyResponse(429, null), { result: "retry", code: "http_429" });
  assertEquals(classifyResponse(400, { error: { code: 2, is_transient: true } }), { result: "retry", code: "meta_2" });
  assertEquals(classifyResponse(400, { error: { code: 100, message: "Invalid parameter a@b.se" } }), { result: "failed", code: "meta_100" });
  assertEquals([1, 2, 3, 4, 5].map(retryDelayMs), [60_000, 300_000, 1_800_000, 7_200_000, null]);
  assertEquals(tooOld(new Date(Date.now() - 8 * 86400_000).toISOString()), true);
  assertEquals(tooOld(new Date().toISOString()), false);
});

Deno.test("a mocked Meta: the request, and an outage", async () => {
  const config = metaConfig(env(live));
  let seen: { url: string; body: Record<string, unknown> } | null = null;
  const ok = (async (url: string, init: RequestInit) => {
    seen = { url, body: JSON.parse(String(init.body)) };
    return new Response(JSON.stringify({ events_received: 1 }), { status: 200 });
  }) as unknown as typeof fetch;
  assertEquals(await sendEvents(config, [{ event_name: "Purchase" }], ok), {
    result: "sent", receipt: { eventsReceived: 1, messages: [], fbtraceId: null },
  });
  assertEquals(seen!.url, "https://graph.facebook.com/v25.0/1200000000000001/events");
  assert(!seen!.url.includes("access_token"));
  const down = (() => Promise.reject(new TypeError("connection refused"))) as unknown as typeof fetch;
  assertEquals(await sendEvents(config, [], down), { result: "retry", code: "network" });
});

Deno.test("a 2xx is sent only with Meta's receipt for every event; the receipt is kept", async () => {
  assertEquals(classifyResponse(200, { events_received: 1 }, 1), { result: "sent" });
  assertEquals(classifyResponse(200, {}, 1), { result: "failed", code: "meta_no_receipt" });
  assertEquals(classifyResponse(200, { events_received: 0 }, 1), { result: "failed", code: "meta_not_all_received" });
  const config = metaConfig(env(live));
  const reply = (async () => new Response(JSON.stringify({ events_received: 1, messages: ["warning: x"], fbtrace_id: "AbC_12-x" }), { status: 200 })) as unknown as typeof fetch;
  assertEquals((await sendEvents(config, [{}], reply)).receipt, { eventsReceived: 1, messages: ["warning: x"], fbtraceId: "AbC_12-x" });
  const header = (async () => new Response("{}", { status: 200, headers: { "x-fb-trace-id": "Hdr1" } })) as unknown as typeof fetch;
  const outcome = await sendEvents(config, [{}], header);
  assertEquals(outcome.result, "failed");
  assertEquals(outcome.receipt?.fbtraceId, "Hdr1");
});

Deno.test("the checkout's value comes from Stripe's price and coupon", () => {
  assertEquals(checkoutValue({ unit_amount: 3900, currency: "sek" }, null), { value: 39, currency: "SEK" });
  assertEquals(checkoutValue({ unit_amount: 39000, currency: "sek" }, { percent_off: 25 }), { value: 292.5, currency: "SEK" });
  assertEquals(checkoutValue({ unit_amount: 39000, currency: "sek" }, { percent_off: 25, valid: false }), { value: 390, currency: "SEK" });
  assertEquals(checkoutValue(null, null), null);
});

Deno.test("an invoice's subscription in either API shape", () => {
  const metadata = { teamzone_product: "webtool.tacticsboard", checkout_request_id: "c1" };
  assertEquals(invoiceSubscription({ parent: { subscription_details: { subscription: "sub_1", metadata } } }),
    { subscription: "sub_1", metadata });
  assertEquals(invoiceSubscription({ subscription: "sub_2", subscription_details: { metadata } }), { subscription: "sub_2", metadata });
  assertEquals(invoiceSubscription({}).subscription, null);
});

Deno.test("only Tacticsboard's invoice.paid is taken for Meta", () => {
  const invoice = {
    id: "in_1", amount_paid: 3900, currency: "sek", billing_reason: "subscription_cycle",
    status_transitions: { paid_at: 1764324000 },
    parent: { subscription_details: { subscription: "sub_1", metadata: { teamzone_product: "webtool.tacticsboard", checkout_request_id: "c1" } } },
    lines: { data: [{ pricing: { price_details: { price: "price_Month" } } }] },
  };
  assertEquals(tacticsboardInvoice({ type: "invoice.paid", data: { object: invoice } }), {
    invoice_ref: "in_1", subscription_ref: "sub_1", checkout_request_id: "c1", price_ref: "price_Month",
    amount_paid: 3900, currency: "sek", billing_reason: "subscription_cycle", paid_at: 1764324000,
  });
  assertEquals(tacticsboardInvoice({ type: "invoice.payment_failed", data: { object: invoice } }), null);
  const club = { ...invoice, parent: { subscription_details: { subscription: "sub_9", metadata: {} } } };
  assertEquals(tacticsboardInvoice({ type: "invoice.paid", data: { object: club } }), null);
});

Deno.test("the browser cannot send a purchase, a price or unknown fields", () => {
  const ids = { fbp: "fb.1.1596403881668.1116446470" };
  assertEquals(parseBrowserMetaRequest({ action: "purchase", consent: true, sourceUrl: "https://x" }), null);
  assertEquals(parseBrowserMetaRequest({ action: "trial", consent: true, sourceUrl: "https://x", policyVersion: "2026-11-28", decidedAt: 1795000000, value: 39 }), null);
  assertEquals(parseBrowserMetaRequest({ action: "trial", consent: false, sourceUrl: "https://x", policyVersion: "2026-11-28" }), null);
  assertEquals(parseBrowserMetaRequest({ action: "view_content", consent: true, sourceUrl: "https://x", eventId: "random" }), null);
  assertEquals(parseBrowserMetaRequest({ action: "view_content", consent: true, sourceUrl: "https://x", eventId: `tz_${"a".repeat(32)}`, ...ids })?.action, "view_content");
  const context = parseBrowserMetaRequest({ action: "context", consent: false, policyVersion: "2026-11-28", decidedAt: 1795000000, utm: { utm_source: "facebook", utm_term: "a@b.se" } });
  assertEquals(context, { action: "context", consent: false, policyVersion: "2026-11-28", decidedAt: 1795000000, ids: { fbc: null, fbp: null }, utm: { utm_source: "facebook" } });
  assertEquals(parseBrowserMetaRequest({ action: "context", consent: true, policyVersion: "2026-11-28", utm: { gclid: "x" } }), null);
});

Deno.test("production's dataset is never used outside production, not even with a test code", () => {
  const production = { ...live, META_PIXEL_ID: "1165728329270371" };
  assertEquals(metaConfig(env(production)).enabled, false);
  assertEquals(metaConfig(env({ ...production, TEAMZONE_ENV: "test" })).enabled, false);
  const config = metaConfig(env({ ...production, TEAMZONE_ENV: "production" }));
  assertEquals(config.enabled, true);
  assertEquals(config.testEventCode, null);
});

Deno.test("the browser must say when its choice was made, within reason", () => {
  const base = { action: "context", consent: true, policyVersion: "2026-11-28" };
  assertEquals(parseBrowserMetaRequest(base), null);
  assertEquals(parseBrowserMetaRequest({ ...base, decidedAt: "1795000000" }), null);
  assertEquals(parseBrowserMetaRequest({ ...base, decidedAt: Math.floor(Date.now() / 1000) + 3600 }), null, "not in the future");
  assertEquals(parseBrowserMetaRequest({ ...base, decidedAt: 1_000_000_000 }), null, "not before 2026");
  assertEquals(parseBrowserMetaRequest({ action: "trial", consent: true, sourceUrl: "https://x", policyVersion: "2026-11-28" }), null);
});

Deno.test("requests are limited per key and minute", () => {
  const limiter = new MinuteLimiter(3);
  const t = 1_795_000_000_000;
  assertEquals([1, 2, 3, 4].map(() => limiter.allow("203.0.113.7", t)), [true, true, true, false]);
  assertEquals(limiter.allow("198.51.100.1", t), true, "another address has its own count");
  assertEquals(limiter.allow("203.0.113.7", t + 60_000), true, "a new minute");
});

Deno.test("a database error is retried by Stripe for a day, then given up", async () => {
  const invoice = tacticsboardInvoice({ type: "invoice.paid", data: { object: {
    id: "in_1", amount_paid: 3900, currency: "sek", status_transitions: { paid_at: 1795000000 },
    parent: { subscription_details: { subscription: "sub_1", metadata: { teamzone_product: "webtool.tacticsboard" } } },
  } } })!;
  const failing = { schema: () => ({ rpc: () => Promise.resolve({ error: { code: "57P01" } }) }) } as never;
  const working = { schema: () => ({ rpc: () => Promise.resolve({ error: null }) }) } as never;
  const now = 1_795_000_000_000;
  assertEquals(await recordTacticsboardInvoice(failing, invoice, true, "r1", now / 1000 - 60, now), true);
  assertEquals(await recordTacticsboardInvoice(failing, invoice, true, "r1", now / 1000 - 2 * 86400, now), false);
  assertEquals(await recordTacticsboardInvoice(working, invoice, true, "r1", now / 1000 - 60, now), false);
});

Deno.test("the test project as configured now: off even if a token is added", () => {
  const testProject = { META_TRACKING_ENABLED: "false", META_TEST_EVENT_CODE: "TEST27963", META_GRAPH_API_VERSION: "v25.0" };
  const token = "EAAtesttoken0000000000000000";
  assertEquals(metaConfig(env({ ...testProject, META_ACCESS_TOKEN: token })).enabled, false);
  assertEquals(metaConfig(env({ ...testProject, META_ACCESS_TOKEN: token, META_TRACKING_ENABLED: "true" })).enabled, false,
    "no dataset id: still off");
  assertEquals(metaConfig(env({ ...testProject, META_ACCESS_TOKEN: token, META_PIXEL_ID: "1165728329270371" })).enabled, false,
    "production's id with the flag off: off");
});

Deno.test("recovery reads Stripe again and saves only Tacticsboard's paid invoices, through the same function", async () => {
  const { recoverInvoicesWith } = await import("../meta-conversions/recovery.ts");
  const tacticsboard = (id: string) => ({ id: `evt_${id}`, type: "invoice.paid", created: 1795000000, livemode: true, data: { object: {
    id: `in_${id}`, amount_paid: 3900, currency: "sek", status_transitions: { paid_at: 1795000000 },
    parent: { subscription_details: { subscription: `sub_${id}`, metadata: { teamzone_product: "webtool.tacticsboard" } } },
  } } });
  const club = { id: "evt_club", type: "invoice.paid", created: 1795000000, livemode: true, data: { object: { id: "in_club", amount_paid: 100, currency: "sek" } } };
  const pages = [{ data: [tacticsboard("a"), club], has_more: true }, { data: [tacticsboard("b")], has_more: false }];
  const asked: Record<string, unknown>[] = [];
  const calls: Record<string, unknown>[] = [];
  const admin = { schema: () => ({ rpc: (_name: string, params: Record<string, unknown>) => { calls.push(params); return Promise.resolve({ error: null }); } }) } as never;
  const result = await recoverInvoicesWith((params) => { asked.push(params); return Promise.resolve(pages[asked.length - 1]); }, admin, "r1", 1_795_100_000_000);
  assertEquals(result, { seen: 2, saved: 2 });
  assertEquals(calls.map((c) => c.invoice_ref), ["in_a", "in_b"]);
  assertEquals(asked[0].created, { gte: 1_795_100_000 - 6 * 86400 });
  assertEquals(asked[1].starting_after, "evt_club");
});

Deno.test("the hard block both ways on the server", () => {
  const base = { META_TRACKING_ENABLED: "true", META_ACCESS_TOKEN: "EAAtesttoken0000000000000000" };
  assertEquals(metaConfig(env({ ...base, META_PIXEL_ID: "2734767356957604", META_TEST_EVENT_CODE: "TEST44597" })).enabled, true);
  assertEquals(metaConfig(env({ ...base, META_PIXEL_ID: "2734767356957604", META_TEST_EVENT_CODE: "TEST44597" })).testEventCode, "TEST44597");
  assertEquals(metaConfig(env({ ...base, META_PIXEL_ID: "1165728329270371" })).enabled, false, "production's dataset outside production");
  assertEquals(metaConfig(env({ ...base, META_PIXEL_ID: "2734767356957604", TEAMZONE_ENV: "production" })).enabled, false, "the test dataset in production");
  assertEquals(metaConfig(env({ ...base, META_PIXEL_ID: "1165728329270371", TEAMZONE_ENV: "production" })).enabled, true);
});

Deno.test("the token check: only GETs, token in a header, layered like the install script", async () => {
  const { checkDataset } = await import("../_shared/meta_capi.ts");
  const config = metaConfig(env({ ...live, META_PIXEL_ID: "2734767356957604" }));
  const reply = (status: number, body: unknown) => Promise.resolve(new Response(JSON.stringify(body), { status }));
  const permission = { error: { code: 100, error_subcode: 33, type: "GraphMethodException", message: "Unsupported get request." } };
  const calls: { url: string; init: RequestInit }[] = [];
  const meta = (answers: Record<string, () => Promise<Response>>) => ((url: string, init: RequestInit) => {
    calls.push({ url, init });
    const key = Object.keys(answers).find((k) => url.includes(k))!;
    return answers[key]();
  }) as unknown as typeof fetch;

  // A Conversions API-only token: valid, but it may not read the dataset.
  const capiOnly = await checkDataset(config, "2734767356957604", meta({
    "/me?": () => reply(200, { id: "1234567890" }),
    "dataset_quality": () => reply(400, permission),
    "2734767356957604?fields": () => reply(400, permission),
  }));
  assertEquals(capiOnly, { tokenValid: true, datasetConfirmed: false, codes: { dataset_quality: "meta_100_33", dataset: "meta_100_33" } });
  assert(calls.every((c) => c.init.method === undefined && !c.url.includes("token") && !c.url.includes("1165728329270371")));
  assert(calls.every((c) => (c.init.headers as Record<string, string>).authorization.startsWith("Bearer ")));

  // With the Dataset Quality API: confirmed without an event.
  assertEquals((await checkDataset(config, "2734767356957604", meta({
    "/me?": () => reply(200, { id: "1" }),
    "dataset_quality": () => reply(200, { web: [] }),
  }))).datasetConfirmed, true);

  // An invalid token stops at once.
  assertEquals(await checkDataset(config, "2734767356957604", meta({
    "/me?": () => reply(401, { error: { code: 190, type: "OAuthException", message: "Malformed access token" } }),
  })), { tokenValid: false, datasetConfirmed: false, codes: { me: "meta_190" } });
});

Deno.test("the synthetic test event: only outside production, with a test code, never production's dataset", async () => {
  const { testEventConfig, syntheticTestEvent } = await import("../_shared/meta_capi.ts");
  const test = { META_PIXEL_ID: "2734767356957604", META_ACCESS_TOKEN: "EAAtesttoken0000000000000000", META_TEST_EVENT_CODE: "TEST44597", META_TRACKING_ENABLED: "false" };
  assertEquals(testEventConfig(env(test))?.testEventCode, "TEST44597", "allowed in test, also with tracking off");
  assertEquals(testEventConfig(env({ ...test, TEAMZONE_ENV: "production" })), null);
  assertEquals(testEventConfig(env({ ...test, META_TEST_EVENT_CODE: "" })), null);
  assertEquals(testEventConfig(env({ ...test, META_PIXEL_ID: "1165728329270371" })), null);
  assertEquals(testEventConfig(env({ ...test, META_ACCESS_TOKEN: "" })), null);
  const event = await syntheticTestEvent("https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/konto");
  const user = event.user_data as Record<string, unknown>;
  assertEquals(user.em, undefined, "no e-mail");
  assertEquals(user.client_ip_address, "192.0.2.10");
  assertEquals(event.event_name, "InitiateCheckout");
  const body = JSON.parse(requestBody(testEventConfig(env(test))!, [event]));
  assertEquals(body.test_event_code, "TEST44597");
});

Deno.test("fbc and fbp in Meta's documented format: any subdomain index, an optional appendix; nothing else", async () => {
  const { validFbc, validFbp } = await import("../_shared/meta_capi.ts");
  // The test address is deep, so the pixel sets index 3 (seen 2026-11-29).
  assert(validFbc("fb.3.1795948845107.E2Etest_meta1regist"));
  assert(validFbc("fb.1.1554763741205.IwAR2F4-dbP0l7Mn1IawQQGCINEz7PYXQvwjNwB_qa2ofrHyiLjcbCRxTDMgE"));
  assert(validFbc("fb.1.1554763741205.AbCdEfGhIjKlMnOpQrStUvWxYz1234567890.ABcDEFGh"), "Parameter Builder appendix");
  assert(validFbp("fb.3.1795948845107.1116446470"));
  assert(validFbp("fb.1.1596403881668.1116446470.AQ"), "appendix");
  for (const bad of ["fb.10.1795948845107.E2Etest_meta1regist", "fb.1.17959.E2Etest_meta1regist", "fb.1.1795948845107.short",
    "fb.1.1795948845107.E2Etest meta1regist", "xx.1.1795948845107.E2Etest_meta1regist", "fb.1.1795948845107.E2Etest_meta1regist.",
    `fb.1.1795948845107.${"a".repeat(451)}`]) assert(!validFbc(bad), bad);
  for (const bad of ["fb.1.1596403881668.abc", "fb.1.1596403881668.1116446470.", "fb.1.x.1116446470", "fb.12.1596403881668.1116446470"]) {
    assert(!validFbp(bad), bad);
  }
});
