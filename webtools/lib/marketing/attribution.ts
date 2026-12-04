// The ad click and campaign tags a visitor arrived with. Read from the
// landing address, kept in memory until the visitor decides, and stored in
// this browser (90 days) only with consent. Nothing else from the address is
// kept: no tokens, codes or e-mail addresses.

export const utmKeys = ["utm_source", "utm_medium", "utm_campaign", "utm_content", "utm_term"] as const;
export type Utm = Partial<Record<typeof utmKeys[number], string>>;
export type Landing = { fbclid: string | null; fbclidAt: number | null; utm: Utm };

const storageKey = "tz-marketing-landing";
const keepMs = 90 * 24 * 3600 * 1000;

const tag = (value: string | null) =>
  value && value.length <= 100 && !/[\r\n@]/.test(value) ? value : null;

/** What an address carries; fbclid is kept exactly as Meta sent it. */
export function landingFrom(search: string, now = Date.now()): Landing | null {
  const params = new URLSearchParams(search);
  const fbclid = params.get("fbclid");
  const validClick = fbclid && /^[A-Za-z0-9_-]{10,500}$/.test(fbclid) ? fbclid : null;
  const utm: Utm = {};
  for (const key of utmKeys) {
    const value = tag(params.get(key));
    if (value) utm[key] = value;
  }
  if (!validClick && Object.keys(utm).length === 0) return null;
  return { fbclid: validClick, fbclidAt: validClick ? now : null, utm };
}

/** fbc as Meta documents it when there is no _fbc cookie: fb.1.<ms>.<fbclid>. */
export function fbcFrom(landing: Landing | null): string | null {
  return landing?.fbclid && landing.fbclidAt ? `fb.1.${landing.fbclidAt}.${landing.fbclid}` : null;
}

/**
 * A browser id in Meta's documented fbp format, fb.1.<ms>.<random>, made only
 * after a "yes": the pixel's script sets _fbp itself only once it has loaded,
 * which is after the first server events of a signed-in "yes" (found end to
 * end 2026-11-29, meta5). The pixel keeps an _fbp it finds, so both halves
 * carry the same id. Never called without consent.
 */
export function newFbp(now = Date.now(), random = () => Math.random()): string {
  const digits = String(Math.floor(1_000_000_000 + random() * 8_999_999_999));
  return `fb.1.${now}.${digits}`;
}

/** The _fbp cookie for newFbp: 90 days like the pixel's, cleared with the others on "no". */
export function fbpCookie(value: string, secure: boolean): string {
  return `_fbp=${value}; Max-Age=${90 * 24 * 3600}; Path=/; SameSite=Lax${secure ? "; Secure" : ""}`;
}

/** A cookie's value from a cookie header. */
export function cookieValue(cookieHeader: string, name: string): string | null {
  const raw = cookieHeader.split(/;\s*/).find(part => part.startsWith(`${name}=`));
  return raw ? decodeURIComponent(raw.slice(name.length + 1)) || null : null;
}

type Stored = Landing & { savedAt: number };

export function saveLanding(storage: Storage, landing: Landing, now = Date.now()): void {
  // A new click replaces the old one; tags without a click keep it.
  const previous = loadLanding(storage, now);
  const next: Stored = landing.fbclid ? { ...landing, savedAt: now } : { ...(previous ?? landing), utm: landing.utm, savedAt: now };
  try { storage.setItem(storageKey, JSON.stringify(next)); } catch { /* storage full or blocked */ }
}

export function loadLanding(storage: Storage, now = Date.now()): Landing | null {
  try {
    const value = JSON.parse(storage.getItem(storageKey) ?? "null") as Stored | null;
    if (!value || typeof value.savedAt !== "number" || now - value.savedAt > keepMs) return null;
    return { fbclid: value.fbclid ?? null, fbclidAt: value.fbclidAt ?? null, utm: value.utm ?? {} };
  } catch {
    return null;
  }
}

export function forgetLanding(storage: Storage): void {
  try { storage.removeItem(storageKey); } catch { /* blocked */ }
}
