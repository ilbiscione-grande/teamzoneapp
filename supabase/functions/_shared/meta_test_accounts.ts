// Temporary, for the test period (docs/implementation/meta-conversions-e2e.md,
// "Bara testkonton"): outside production only the listed synthetic test
// accounts, and browsers they have signed in on, may make Meta events. The test
// database also holds real club members, and they must never reach Meta, not
// even the test dataset.
//
// - META_TEST_ACCOUNTS (Edge secret, test project only): the test accounts'
//   e-mail addresses, exact and comma separated, so an account can be listed
//   before it is created (the sign-up is one of the events). Empty or missing
//   outside production means no one: the rule fails closed. Never in Git.
// - Production ignores the list: there the ordinary rules (consent, known
//   minors, support's block) decide.
// - A test session: a short-lived signed token for a browser where a listed
//   account signed in, so the signed-out steps (ViewContent) work there too.
//   Signed with a key derived from META_WORKER_TOKEN; the browser cannot make one.

const address = /^[^\s@,]+@[^\s@,]+\.[a-z]{2,}$/;
export const testSessionSeconds = 12 * 3600;

/// null: no restriction (production). Otherwise the accounts that may.
export function testAccounts(env: (name: string) => string | undefined): Set<string> | null {
  if (env("TEAMZONE_ENV") === "production") return null;
  return new Set((env("META_TEST_ACCOUNTS") ?? "").split(",").map((entry) => entry.trim().toLowerCase()).filter((entry) => address.test(entry)));
}

/// By the account's e-mail address, exactly (no patterns, no plus-address folding).
export const accountAllowed = (accounts: Set<string> | null, email: string | null | undefined) =>
  accounts === null || (typeof email === "string" && accounts.has(email.trim().toLowerCase()));

const encoder = new TextEncoder();
const base64url = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const fromBase64url = (text: string) => Uint8Array.from(atob(text.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));

async function signingKey(workerToken: string): Promise<CryptoKey | null> {
  if (workerToken.length < 20) return null;
  return await crypto.subtle.importKey("raw", encoder.encode(`meta-test-session:${workerToken}`),
    { name: "HMAC", hash: "SHA-256" }, false, ["sign", "verify"]);
}

/// A token for this browser: the account and when it ends, signed.
export async function issueTestSession(workerToken: string, profileId: string, now = Date.now()): Promise<{ token: string; expiresAt: number } | null> {
  const key = await signingKey(workerToken);
  if (!key) return null;
  const expiresAt = Math.floor(now / 1000) + testSessionSeconds;
  const payload = base64url(encoder.encode(JSON.stringify({ sub: profileId, exp: expiresAt })));
  const signature = new Uint8Array(await crypto.subtle.sign("HMAC", key, encoder.encode(payload)));
  return { token: `${payload}.${base64url(signature)}`, expiresAt };
}

/// The account a valid, unexpired token was made for, else null. The list was
/// checked when it was made; taking an account off the list ends its sessions
/// within 12 hours (at once: change META_WORKER_TOKEN, see install-test-secrets.ps1).
export async function verifyTestSession(workerToken: string, token: string | null, now = Date.now()): Promise<string | null> {
  if (!token || token.length > 400) return null;
  const [payload, signature, extra] = token.split(".");
  if (!payload || !signature || extra !== undefined) return null;
  const key = await signingKey(workerToken);
  if (!key) return null;
  try {
    if (!await crypto.subtle.verify("HMAC", key, fromBase64url(signature), encoder.encode(payload))) return null;
    const claims = JSON.parse(new TextDecoder().decode(fromBase64url(payload)));
    if (typeof claims?.sub !== "string" || !Number.isInteger(claims?.exp) || claims.exp <= now / 1000) return null;
    return claims.sub;
  } catch {
    return null;
  }
}
