// The visitor's choice about marketing cookies (Meta Pixel), kept in a
// first-party cookie that is itself necessary: it only remembers the choice.
// Nothing is decided by default, and nothing is tracked until "yes".
// docs/implementation/meta-conversions.md

/** Raised when the policy text changes enough to ask again. */
export const marketingPolicyVersion = "2026-11-28";
export const consentCookie = "tz_consent";
/** Asked again after six months. */
const consentMaxAgeSeconds = 182 * 24 * 3600;

export type ConsentChoice = "granted" | "denied" | null;

/** The choice in a cookie header, or null when there is none for this version. */
export function readConsent(cookieHeader: string): ConsentChoice {
  const raw = cookieHeader.split(/;\s*/).find(part => part.startsWith(`${consentCookie}=`));
  if (!raw) return null;
  const params = new URLSearchParams(decodeURIComponent(raw.slice(consentCookie.length + 1)));
  if (params.get("v") !== marketingPolicyVersion) return null;
  const marketing = params.get("m");
  return marketing === "1" ? "granted" : marketing === "0" ? "denied" : null;
}

/** The Set-Cookie text for a choice. */
export function consentCookieValue(choice: "granted" | "denied", now = Date.now(), secure = true): string {
  const value = new URLSearchParams({ v: marketingPolicyVersion, m: choice === "granted" ? "1" : "0", t: String(Math.floor(now / 1000)) });
  return `${consentCookie}=${encodeURIComponent(value.toString())}; Max-Age=${consentMaxAgeSeconds}; Path=/; SameSite=Lax${secure ? "; Secure" : ""}`;
}

/** Meta's own cookies, removed when consent is withdrawn. */
export const metaCookies = ["_fbp", "_fbc"];

/** Expiring cookie texts for Meta's cookies on this host and its parent domains. */
export function expiredMetaCookies(hostname: string): string[] {
  const parts = hostname.split(".");
  const domains = [""];
  for (let index = 0; index < parts.length - 1; index++) domains.push(`; Domain=.${parts.slice(index).join(".")}`);
  return metaCookies.flatMap(name => domains.map(domain => `${name}=; Max-Age=0; Path=/${domain}`));
}

export type ConsentDetail = { choice: "granted" | "denied"; decidedAt: number };

/** The choice and when it was made (Unix seconds), or null. */
export function readConsentDetail(cookieHeader: string): ConsentDetail | null {
  const choice = readConsent(cookieHeader);
  if (!choice) return null;
  const raw = cookieHeader.split(/;\s*/).find(part => part.startsWith(`${consentCookie}=`)) ?? "";
  const decidedAt = Number(new URLSearchParams(decodeURIComponent(raw.slice(consentCookie.length + 1))).get("t"));
  return Number.isInteger(decidedAt) && decidedAt > 0 ? { choice, decidedAt } : null;
}

/**
 * The account the device's choice belongs to. A choice made signed out is the
 * visitor's, and the first account that signs in takes it over. Another
 * account on the same device is asked again rather than inheriting it.
 */
export const consentOwnerKey = "tz-consent-account";

export function consentFor(detail: ConsentDetail | null, owner: string | null, userId: string | null): ConsentDetail | null {
  if (!detail || !userId || !owner || owner === userId) return detail;
  return null;
}

/**
 * Whether the account's choice on the server should replace this device's:
 * only a newer "no". An old "yes" here never wins over a later withdrawal made
 * elsewhere; a "yes" made elsewhere never sets cookies on this device, which
 * is asked itself (cookie consent is per device).
 */
export function serverChoiceWins(local: ConsentDetail | null, server: { marketing: boolean; decidedAt: number } | null): boolean {
  if (!server || server.marketing) return false;
  return !local || (local.choice === "granted" && server.decidedAt > local.decidedAt);
}
