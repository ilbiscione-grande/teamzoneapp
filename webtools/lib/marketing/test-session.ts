// Temporary, for the test period (docs/implementation/meta-conversions-e2e.md,
// "Bara testkonton"). Outside production the pixel runs only in a test
// session: a browser where one of the listed synthetic test accounts signed
// in, for 12 hours. The server makes and signs the token
// (supabase/functions/_shared/meta_test_accounts.ts) and checks it again
// before ViewContent; here it only says whether to load the pixel.

export const testSessionKey = "tz-meta-test-session";

export type TestSession = { token: string; account: string; expiresAt: number };

/** The stored session if it is well formed and not over; never trusted by the server. */
export function readTestSession(raw: string | null, now = Date.now()): TestSession | null {
  if (!raw || raw.length > 400) return null;
  const [payload, signature, extra] = raw.split(".");
  if (!payload || !signature || extra !== undefined) return null;
  try {
    const claims = JSON.parse(atob(payload.replace(/-/g, "+").replace(/_/g, "/")));
    if (typeof claims?.sub !== "string" || !Number.isInteger(claims?.exp) || claims.exp <= now / 1000) return null;
    return { token: raw, account: claims.sub, expiresAt: claims.exp };
  } catch {
    return null;
  }
}

/**
 * Whether the pixel may run for whoever uses the page: always outside test
 * mode; in test mode only in a live session, and signed in only as its account.
 */
export function testSessionAllows(testMode: boolean, session: TestSession | null, userId: string | null): boolean {
  if (!testMode) return true;
  return session !== null && (userId === null || userId === session.account);
}
