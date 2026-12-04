// What the browser may send to meta-conversions, checked strictly: only these
// actions and fields, and nothing that names a price or a purchase. Purchases,
// subscriptions and checkouts come from Stripe and the billing function only.

export const marketingPolicyVersion = "2026-11-28";

export type BrowserMetaRequest =
  | { action: "context"; consent: boolean; policyVersion: string; decidedAt: number; ids: BrowserIds; utm: Utm }
  | { action: "view_content"; eventId: string; sourceUrl: string; ids: BrowserIds; testSession: string | null }
  | { action: "test_session"; ids: BrowserIds }
  | { action: "registration" | "trial"; sourceUrl: string; policyVersion: string; decidedAt: number; ids: BrowserIds; utm: Utm };

export type BrowserIds = { fbc: string | null; fbp: string | null };
export type Utm = Partial<Record<"utm_source" | "utm_medium" | "utm_campaign" | "utm_content" | "utm_term", string>>;

const utmKeys = ["utm_source", "utm_medium", "utm_campaign", "utm_content", "utm_term"] as const;
const eventIdPattern = /^tz_[0-9a-f]{32}$/;

const text = (value: unknown, max: number) =>
  typeof value === "string" && value.length > 0 && value.length <= max && !/[\r\n]/.test(value) ? value : null;

function ids(body: Record<string, unknown>): BrowserIds {
  return { fbc: text(body.fbc, 520), fbp: text(body.fbp, 100) };
}

function utm(value: unknown): Utm | null {
  if (value === undefined) return {};
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const result: Utm = {};
  for (const [key, raw] of Object.entries(value as Record<string, unknown>)) {
    if (!(utmKeys as readonly string[]).includes(key)) return null;
    const clean = text(raw, 100);
    // An address in a campaign tag is personal data and is not kept.
    if (clean && !clean.includes("@")) result[key as typeof utmKeys[number]] = clean;
  }
  return result;
}

const allowed: Record<string, string[]> = {
  context: ["action", "consent", "policyVersion", "decidedAt", "fbc", "fbp", "utm"],
  view_content: ["action", "eventId", "sourceUrl", "consent", "fbc", "fbp", "testSession"],
  // Temporary, outside production only (meta_test_accounts.ts): may this browser be a test session?
  test_session: ["action"],
  registration: ["action", "sourceUrl", "consent", "policyVersion", "decidedAt", "fbc", "fbp", "utm"],
  trial: ["action", "sourceUrl", "consent", "policyVersion", "decidedAt", "fbc", "fbp", "utm"],
};

/// When the browser's choice was made (Unix seconds, from its cookie): the
/// server keeps the newest choice, so an old "yes" on one device never
/// overwrites a later "no" on another. A little leeway for clock skew.
function decidedAt(value: unknown, now = Date.now()): number | null {
  return Number.isInteger(value) && (value as number) >= 1_767_225_600 && (value as number) <= now / 1000 + 300
    ? value as number
    : null;
}

/// The request, or null. Every event needs consent: true from the banner.
export function parseBrowserMetaRequest(value: unknown): BrowserMetaRequest | null {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const body = value as Record<string, unknown>;
  const action = typeof body.action === "string" ? body.action : "";
  const keys = allowed[action];
  if (!keys || Object.keys(body).some((key) => !keys.includes(key))) return null;
  if (action === "test_session") return { action, ids: { fbc: null, fbp: null } };
  if (typeof body.consent !== "boolean") return null;
  const policyVersion = text(body.policyVersion, 20);
  if (action === "context") {
    const tags = utm(body.utm);
    const decided = decidedAt(body.decidedAt);
    if (!policyVersion || !/^[0-9a-z.-]+$/.test(policyVersion) || !tags || decided === null) return null;
    return { action, consent: body.consent, policyVersion, decidedAt: decided, ids: ids(body), utm: tags };
  }
  if (body.consent !== true) return null;
  const sourceUrl = text(body.sourceUrl, 2048);
  if (!sourceUrl) return null;
  if (action === "view_content") {
    if (typeof body.eventId !== "string" || !eventIdPattern.test(body.eventId)) return null;
    return { action, eventId: body.eventId, sourceUrl, ids: ids(body), testSession: text(body.testSession, 400) };
  }
  const tags = utm(body.utm);
  const decided = decidedAt(body.decidedAt);
  if (!policyVersion || !/^[0-9a-z.-]+$/.test(policyVersion) || !tags || decided === null) return null;
  return { action: action as "registration" | "trial", sourceUrl, policyVersion, decidedAt: decided, ids: ids(body), utm: tags };
}

/// A per-instance limit on requests per key (address or account) and minute.
/// Best effort: each Edge instance counts on its own. It stops a loop or a
/// script from one place, not a distributed flood; the events it guards are
/// verified (or, for ViewContent, of little worth) anyway.
export class MinuteLimiter {
  private counts = new Map<string, { minute: number; count: number }>();
  constructor(private readonly perMinute: number) {}
  allow(key: string, now = Date.now()): boolean {
    const minute = Math.floor(now / 60_000);
    const entry = this.counts.get(key);
    if (!entry || entry.minute !== minute) {
      if (this.counts.size > 10_000) this.counts.clear();
      this.counts.set(key, { minute, count: 1 });
      return true;
    }
    entry.count++;
    return entry.count <= this.perMinute;
  }
}
