// Meta Conversions API for Tacticsboard (docs/implementation/meta-conversions.md):
// the allowed events, the configuration, the hashing of customer data and the
// request body, kept free of I/O so they can be tested. Nothing here logs.

export const metaEventNames = [
  "ViewContent",
  "CompleteRegistration",
  "InitiateCheckout",
  "StartTrial",
  "Subscribe",
  "Purchase",
] as const;
export type MetaEventName = typeof metaEventNames[number];

/// The product's identifiers, the same in the browser (webtools/lib/marketing/events.ts).
export const tacticsboardContent = {
  content_name: "Tacticsboard",
  content_category: "Football coaching software",
  product: "tacticsboard",
  monthly: "tacticsboard_monthly",
  yearly: "tacticsboard_yearly",
} as const;

export const contentIdFor = (interval: string | null | undefined) =>
  interval === "year"
    ? tacticsboardContent.yearly
    : interval === "month"
    ? tacticsboardContent.monthly
    : tacticsboardContent.product;

/// Marketing API v25.0 is the version Meta supports today (checked
/// 2026-11-28); META_GRAPH_API_VERSION overrides it without a code change.
export const defaultGraphApiVersion = "v25.0";

export type MetaConfig = {
  enabled: boolean;
  datasetId: string;
  accessToken: string;
  graphApiVersion: string;
  /// Only outside production; never sent when TEAMZONE_ENV is production.
  testEventCode: string | null;
  trackRenewals: boolean;
  /** Scenario 19 (test only): Meta unreachable, see outageHost. */
  simulateOutage: boolean;
};

/// Production's dataset ("Teamzone Web"). Meta counts events sent with a
/// test_event_code for measurement and targeting too, so no other
/// environment may send to it at all: the test project needs its own dataset.
export const productionDatasetId = "1165728329270371";
/// The test environment's own dataset ("Teamzone Web - Test", 2026-11-28).
export const testDatasetId = "2734767356957604";

/// A hard block both ways: production sends only to production's dataset,
/// and nothing else ever does; the test dataset is never used in production.
export function datasetAllowed(datasetId: string, production: boolean): boolean {
  return production ? datasetId === productionDatasetId : datasetId !== productionDatasetId;
}

/// Off unless everything needed is set and META_TRACKING_ENABLED is "true",
/// and never production's dataset outside production.
export function metaConfig(env: (name: string) => string | undefined): MetaConfig {
  const datasetId = (env("META_PIXEL_ID") ?? "").trim();
  const accessToken = (env("META_ACCESS_TOKEN") ?? "").trim();
  const version = (env("META_GRAPH_API_VERSION") ?? "").trim();
  const testCode = (env("META_TEST_EVENT_CODE") ?? "").trim();
  const production = env("TEAMZONE_ENV") === "production";
  return {
    enabled: env("META_TRACKING_ENABLED") === "true" && /^\d{5,20}$/.test(datasetId) && accessToken.length > 20 &&
      datasetAllowed(datasetId, production),
    datasetId,
    accessToken,
    graphApiVersion: /^v\d{2,3}\.0$/.test(version) ? version : defaultGraphApiVersion,
    testEventCode: !production && /^TEST[A-Z0-9]{1,20}$/.test(testCode) ? testCode : null,
    trackRenewals: env("META_TRACK_RENEWALS") === "true",
    simulateOutage: !production && env("META_SIMULATE_OUTAGE") === "true",
  };
}

/// META_SIMULATE_OUTAGE="true" outside production sends the outbox to a host
/// that can never resolve (.invalid, RFC 6761): the token never leaves, and
/// the worker meets a real network error, as when Meta is down. A wrong API
/// version is not an outage: Meta answers it with code 2500, which fails the
/// event for good (found before scenario 19, 2026-11-29). Ignored in production.
export const outageHost = "graph.facebook.invalid";

export const eventsEndpoint = (config: MetaConfig) =>
  `https://${config.simulateOutage ? outageHost : "graph.facebook.com"}/${config.graphApiVersion}/${config.datasetId}/events`;

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

/// Meta's rule for em: trimmed and lower case before SHA-256.
export function normalizeEmail(value: string | null | undefined): string | null {
  const email = (value ?? "").trim().toLowerCase();
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) ? email : null;
}

// fbc and fbp as Meta documents them: fb.<subdomain index>.<ms>.<value>.
// Meta's format: fb.<subdomain index>.<creation time in ms>.<fbclid or random
// number>, optionally .<appendix> (Parameter Builder). The index follows the
// cookie's domain depth, so a deep host gets 3 or more. Lengths as in the
// database (20270430090000): fbc at most 520, fbp at most 100.
const fbcPattern = /^fb\.\d\.\d{10,14}\.[A-Za-z0-9_-]{10,450}(\.[A-Za-z0-9_-]{1,32})?$/;
const fbpPattern = /^fb\.\d\.\d{10,14}\.\d{5,25}(\.[A-Za-z0-9_-]{1,32})?$/;
export const validFbc = (value: unknown): value is string => typeof value === "string" && fbcPattern.test(value);
export const validFbp = (value: unknown): value is string => typeof value === "string" && fbpPattern.test(value);

/// IPv4 or IPv6 only; anything else (such as "unknown") is left out.
export function validIp(value: unknown): value is string {
  if (typeof value !== "string" || value.length > 45) return false;
  if (/^(\d{1,3}\.){3}\d{1,3}$/.test(value)) return value.split(".").every((part) => Number(part) <= 255);
  return /^[0-9a-f:]{2,45}$/i.test(value) && value.includes(":");
}

export const validUserAgent = (value: unknown): value is string =>
  typeof value === "string" && value.length >= 10 && value.length <= 512 && !/[\r\n]/.test(value);

export type ClientContext = {
  client_ip_address?: string | null;
  client_user_agent?: string | null;
  fbc?: string | null;
  fbp?: string | null;
};

/// Only valid values survive; nothing is invented for what is missing.
export function cleanContext(value: ClientContext | null | undefined): ClientContext {
  const context: ClientContext = {};
  if (validIp(value?.client_ip_address)) context.client_ip_address = value.client_ip_address;
  if (validUserAgent(value?.client_user_agent)) context.client_user_agent = value.client_user_agent;
  if (validFbc(value?.fbc)) context.fbc = value.fbc;
  if (validFbp(value?.fbp)) context.fbp = value.fbp;
  return context;
}

// The page's address without query or fragment: a link may carry a token or
// an address that must not reach Meta.
const allowedSourceHosts = new Set(["webtools.teamzoneapp.se", "localhost", "127.0.0.1"]);
export function cleanSourceUrl(value: unknown, extraHosts: Iterable<string> = []): string | null {
  if (typeof value !== "string" || value.length > 2048) return null;
  try {
    const url = new URL(value);
    const hosts = new Set([...allowedSourceHosts, ...extraHosts]);
    if (!hosts.has(url.hostname) || !/^https?:$/.test(url.protocol)) return null;
    if (url.protocol === "http:" && url.hostname !== "localhost" && url.hostname !== "127.0.0.1") return null;
    return `${url.origin}${url.pathname}`;
  } catch {
    return null;
  }
}

/// The custom data each event may carry; any other key is dropped.
const customKeys: Record<MetaEventName, readonly string[]> = {
  ViewContent: ["content_type", "content_category", "content_name", "content_ids"],
  CompleteRegistration: ["content_name", "status"],
  InitiateCheckout: ["content_type", "content_name", "content_ids", "num_items", "currency", "value"],
  StartTrial: ["content_name", "content_ids"],
  Subscribe: ["content_name", "content_ids", "currency", "value"],
  Purchase: ["content_type", "content_name", "content_ids", "order_id", "currency", "value"],
};

export const isMetaEventName = (value: unknown): value is MetaEventName =>
  typeof value === "string" && (metaEventNames as readonly string[]).includes(value);

export function cleanCustomData(name: MetaEventName, data: Record<string, unknown>): Record<string, unknown> {
  const clean: Record<string, unknown> = {};
  for (const key of customKeys[name]) {
    const value = data[key];
    if (value === undefined || value === null) continue;
    if (key === "value") {
      if (typeof value === "number" && Number.isFinite(value) && value > 0 && value < 100_000) clean.value = value;
    } else if (key === "currency") {
      if (typeof value === "string" && /^[A-Z]{3}$/.test(value)) clean.currency = value;
    } else if (key === "num_items") {
      if (Number.isInteger(value) && (value as number) > 0 && (value as number) < 100) clean.num_items = value;
    } else if (key === "content_ids") {
      if (Array.isArray(value) && value.every((id) => typeof id === "string" && /^[a-z_]{1,40}$/.test(id))) {
        clean.content_ids = value;
      }
    } else if (typeof value === "string" && value.length <= 120) {
      clean[key] = value;
    }
  }
  return clean;
}

/// One event as it waits in internal.meta_events, plus what the worker adds.
export type QueuedEvent = {
  id: string;
  event_name: MetaEventName;
  event_id: string;
  event_time: string;
  event_source_url: string | null;
  action_source: "website" | "system_generated";
  custom_data: Record<string, unknown>;
  context: ClientContext;
  email: string | null;
  external_id: string | null;
};

/// The server event: hashed em and external_id, the rest as Meta wants it.
export async function serverEvent(event: QueuedEvent): Promise<Record<string, unknown>> {
  const context = cleanContext(event.context);
  const userData: Record<string, unknown> = { ...context };
  // ViewContent is anonymous: only the browser's own identifiers.
  if (event.event_name !== "ViewContent") {
    const email = normalizeEmail(event.email);
    if (email) userData.em = [await sha256Hex(email)];
    const external = (event.external_id ?? "").trim().toLowerCase();
    if (external) userData.external_id = [await sha256Hex(external)];
  }
  // A website event needs the user agent; without it the event is the system's.
  const actionSource = event.action_source === "website" && context.client_user_agent ? "website" : "system_generated";
  return {
    event_name: event.event_name,
    event_time: Math.floor(Date.parse(event.event_time) / 1000),
    event_id: event.event_id,
    action_source: actionSource,
    ...(event.event_source_url ? { event_source_url: event.event_source_url } : {}),
    user_data: userData,
    custom_data: cleanCustomData(event.event_name, event.custom_data),
  };
}

/// The body for /events. The token goes in the body, not the address, so it
/// never ends up in a proxy's log; test_event_code sits beside data.
export function requestBody(config: MetaConfig, events: Record<string, unknown>[]): string {
  return JSON.stringify({
    data: events,
    access_token: config.accessToken,
    ...(config.testEventCode ? { test_event_code: config.testEventCode } : {}),
  });
}

/// Meta rejects the whole request if any event is older than 7 days.
export const sevenDaysMs = 7 * 24 * 3600 * 1000;
export const tooOld = (eventTime: string, now = Date.now()) => now - Date.parse(eventTime) > sevenDaysMs - 3600 * 1000;

/// Meta's receipt for a request: how many events it took, its diagnostic
/// messages (shortened) and the trace id support asks for. Kept apart from
/// the result so the outbox only stores codes; the messages are returned only
/// by the synthetic test event, never logged.
export type MetaReceipt = { eventsReceived: number | null; messages: string[]; fbtraceId: string | null };
export type SendOutcome = ({ result: "sent" } | { result: "retry" | "failed"; code: string }) & { receipt?: MetaReceipt };

export function metaReceipt(body: unknown, traceHeader: string | null = null): MetaReceipt {
  const value = (body ?? {}) as { events_received?: unknown; messages?: unknown; fbtrace_id?: unknown; error?: { fbtrace_id?: unknown } };
  const trace = typeof value.fbtrace_id === "string" ? value.fbtrace_id : typeof value.error?.fbtrace_id === "string" ? value.error.fbtrace_id : traceHeader;
  return {
    eventsReceived: Number.isInteger(value.events_received) ? value.events_received as number : null,
    messages: Array.isArray(value.messages) ? value.messages.slice(0, 10).map((m) => (typeof m === "string" ? m : JSON.stringify(m)).slice(0, 300)) : [],
    fbtraceId: typeof trace === "string" && /^[A-Za-z0-9_-]{1,64}$/.test(trace) ? trace : null,
  };
}

/// What a response means: 5xx, 429 and Meta's transient flags are retried,
/// other errors are not. Only the error code is kept, never the message.
/// A 2xx counts as sent only when Meta says it received every event
/// (events_received); expected is the number sent.
export function classifyResponse(status: number, body: unknown, expected?: number): SendOutcome {
  if (status >= 200 && status < 300) {
    const received = metaReceipt(body).eventsReceived;
    if (expected !== undefined && received !== expected) return { result: "failed", code: received === null ? "meta_no_receipt" : "meta_not_all_received" };
    return { result: "sent" };
  }
  const error = (body as { error?: { code?: unknown; is_transient?: unknown } } | null)?.error;
  const code = typeof error?.code === "number" ? `meta_${error.code}` : `http_${status}`;
  const transient = error?.is_transient === true || [1, 2, 4, 17, 341].includes(Number(error?.code));
  return { result: status >= 500 || status === 429 || transient ? "retry" : "failed", code };
}

/// 1, 5, 30 minutes, then 2 and 6 hours; after five attempts the event fails.
export function retryDelayMs(attempts: number): number | null {
  const delays = [60_000, 300_000, 1_800_000, 7_200_000, 21_600_000];
  return attempts >= 1 && attempts <= 4 ? delays[attempts - 1] : null;
}

/// Sends a batch with a timeout; a network error or timeout is retried.
export async function sendEvents(
  config: MetaConfig,
  events: Record<string, unknown>[],
  fetcher: typeof fetch = fetch,
  timeoutMs = 8000,
): Promise<SendOutcome> {
  try {
    const response = await fetcher(eventsEndpoint(config), {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: requestBody(config, events),
      signal: AbortSignal.timeout(timeoutMs),
    });
    const body = await response.json().catch(() => null);
    return { ...classifyResponse(response.status, body, events.length), receipt: metaReceipt(body, response.headers.get("x-fb-trace-id")) };
  } catch (error) {
    return { result: "retry", code: error instanceof DOMException && error.name === "TimeoutError" ? "timeout" : "network" };
  }
}

/// What can be checked with the server's token without sending an event
/// (docs/implementation/meta-conversions.md, "Kontroll av token"):
/// 1. GET /me: is the token valid at all (code 190 = invalid or expired)?
/// 2. GET /dataset_quality, then GET /{dataset}: can it read the dataset?
/// A token made only for the Conversions API may send events but has no
/// documented right to read the dataset, so (2) failing is normal for it;
/// the dataset is then confirmed by the first test event. The token goes in
/// a header, never in the address, and only Meta's codes are returned.
export type DatasetCheck = {
  tokenValid: boolean | null;
  datasetConfirmed: boolean;
  via?: "dataset_quality" | "dataset";
  name?: string;
  codes: Record<string, string>;
};

export async function checkDataset(
  config: MetaConfig,
  datasetId: string,
  fetcher: typeof fetch = fetch,
): Promise<DatasetCheck> {
  const codes: Record<string, string> = {};
  if (!config.accessToken || !/^\d{5,20}$/.test(datasetId)) {
    return { tokenValid: null, datasetConfirmed: false, codes: { config: "not_configured" } };
  }
  const read = async (step: string, path: string) => {
    try {
      const response = await fetcher(`https://graph.facebook.com/${config.graphApiVersion}/${path}`, {
        headers: { authorization: `Bearer ${config.accessToken}` },
        signal: AbortSignal.timeout(8000),
      });
      const body = await response.json().catch(() => null) as Record<string, unknown> | null;
      if (response.ok) return body;
      const error = (body as { error?: { code?: unknown; error_subcode?: unknown } } | null)?.error;
      codes[step] = typeof error?.code === "number"
        ? `meta_${error.code}${typeof error.error_subcode === "number" ? `_${error.error_subcode}` : ""}`
        : `http_${response.status}`;
      return null;
    } catch {
      codes[step] = "network";
      return null;
    }
  };
  const me = await read("me", "me?fields=id");
  const tokenValid = me ? true : codes.me?.startsWith("meta_190") ? false : null;
  if (tokenValid === false) return { tokenValid, datasetConfirmed: false, codes };
  const quality = await read("dataset_quality", `dataset_quality?dataset_id=${datasetId}&fields=web%7Bevent_name%7D`);
  if (quality) return { tokenValid: true, datasetConfirmed: true, via: "dataset_quality", codes };
  const dataset = await read("dataset", `${datasetId}?fields=id,name`);
  if (dataset?.id === datasetId) {
    return {
      tokenValid: true,
      datasetConfirmed: true,
      via: "dataset",
      name: typeof dataset.name === "string" ? dataset.name.slice(0, 80) : undefined,
      codes,
    };
  }
  return { tokenValid, datasetConfirmed: false, codes };
}

/// The one synthetic event for checking the test dataset end to end
/// (meta-conversions-e2e.md, A4b). Allowed only outside production, with a
/// test event code and a dataset other than production's, also while
/// tracking is off; it is never queued and carries no person's data.
export function testEventConfig(env: (name: string) => string | undefined): MetaConfig | null {
  const config = metaConfig(env);
  const production = env("TEAMZONE_ENV") === "production";
  if (production || !config.testEventCode || !config.accessToken || !/^\d{5,20}$/.test(config.datasetId)) return null;
  if (!datasetAllowed(config.datasetId, false) || config.datasetId === productionDatasetId) return null;
  return config;
}

export async function syntheticTestEvent(sourceUrl: string, now = Date.now()): Promise<Record<string, unknown>> {
  return await serverEvent({
    id: "synthetic",
    event_name: "InitiateCheckout",
    event_id: `tz_${crypto.randomUUID().replace(/-/g, "")}`,
    event_time: new Date(now).toISOString(),
    event_source_url: sourceUrl,
    action_source: "website",
    custom_data: {
      content_type: "product", content_name: tacticsboardContent.content_name,
      content_ids: [tacticsboardContent.monthly], num_items: 1, currency: "SEK", value: 39,
    },
    // Documentation address (RFC 5737) and a made-up agent and id: nobody's data.
    context: { client_ip_address: "192.0.2.10", client_user_agent: "TeamZone-E2E-check/1.0 (synthetic)" },
    email: null,
    external_id: "teamzone-e2e-synthetic-check",
  });
}

// ---- Stripe --------------------------------------------------------------

/// The subscription and its metadata on an invoice, in the API since
/// 2025-03-31.basil (parent.subscription_details) and before it.
export function invoiceSubscription(invoice: Record<string, unknown>): {
  subscription: string | null;
  metadata: Record<string, unknown>;
} {
  const parent = invoice.parent as { subscription_details?: { subscription?: unknown; metadata?: unknown } } | undefined;
  const legacy = invoice.subscription_details as { metadata?: unknown } | undefined;
  const raw = parent?.subscription_details?.subscription ?? invoice.subscription;
  const subscription = typeof raw === "string" ? raw : (raw as { id?: unknown } | null)?.id;
  const metadata = parent?.subscription_details?.metadata ?? legacy?.metadata ?? {};
  return {
    subscription: typeof subscription === "string" && /^sub_[A-Za-z0-9]+$/.test(subscription) ? subscription : null,
    metadata: metadata && typeof metadata === "object" ? metadata as Record<string, unknown> : {},
  };
}

/// The first payment's value at checkout, from Stripe's price and coupon (VAT
/// included, as the prices are). Null when it cannot be told.
export function checkoutValue(
  price: { unit_amount?: number | null; currency?: string | null } | null,
  coupon: { percent_off?: number | null; amount_off?: number | null; valid?: boolean | null } | null,
): { value: number; currency: string } | null {
  if (!price || typeof price.unit_amount !== "number" || price.unit_amount <= 0 || !price.currency) return null;
  let amount = price.unit_amount;
  if (coupon && coupon.valid !== false) {
    if (typeof coupon.percent_off === "number") amount = Math.round(amount * (100 - coupon.percent_off) / 100);
    else if (typeof coupon.amount_off === "number") amount = Math.max(0, amount - coupon.amount_off);
  }
  return amount > 0 ? { value: amount / 100, currency: price.currency.toUpperCase() } : null;
}
