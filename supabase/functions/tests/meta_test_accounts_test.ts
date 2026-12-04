import { assert, assertEquals } from "jsr:@std/assert@1.0.14";
import { parseBrowserMetaRequest } from "../_shared/meta_browser.ts";
import { accountAllowed, issueTestSession, testAccounts, testSessionSeconds, verifyTestSession } from "../_shared/meta_test_accounts.ts";

const env = (values: Record<string, string>) => (name: string) => values[name];
const worker = "w".repeat(43);
const listed = "tester+meta1@example.test";

Deno.test("test accounts: production is unrestricted, elsewhere only the list, empty means no one", () => {
  assertEquals(testAccounts(env({ TEAMZONE_ENV: "production", META_TEST_ACCOUNTS: listed })), null);
  const none = testAccounts(env({}));
  assert(none !== null && none.size === 0);
  assert(!accountAllowed(none, listed), "fails closed without a list");
  const accounts = testAccounts(env({ META_TEST_ACCOUNTS: ` ${listed.toUpperCase()} , not-an-address, other@example.test` }));
  assertEquals(accounts?.size, 2);
  assert(accountAllowed(accounts, listed));
  assert(accountAllowed(accounts, "Tester+Meta1@Example.test"));
  assert(!accountAllowed(accounts, "tester@example.test"), "no plus-address folding");
  assert(!accountAllowed(accounts, "tester+meta2@example.test"));
  assert(!accountAllowed(accounts, null));
  assert(accountAllowed(null, "anyone@example.test"), "production: the ordinary rules decide");
});

Deno.test("test session: signed, expires, and cannot be made or changed by the browser", async () => {
  const now = Date.parse("2026-11-29T10:00:00Z");
  const session = await issueTestSession(worker, "11111111-1111-4111-8111-111111111111", now);
  assert(session);
  assertEquals(session.expiresAt, now / 1000 + testSessionSeconds);
  assertEquals(await verifyTestSession(worker, session.token, now + 1000), "11111111-1111-4111-8111-111111111111");
  assertEquals(await verifyTestSession(worker, session.token, now + testSessionSeconds * 1000 + 1), null, "expired");
  assertEquals(await verifyTestSession("x".repeat(43), session.token, now), null, "another key");
  const [payload, signature] = session.token.split(".");
  const forged = btoa(JSON.stringify({ sub: "22222222-2222-4222-8222-222222222222", exp: session.expiresAt }))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  assertEquals(await verifyTestSession(worker, `${forged}.${signature}`, now), null, "changed payload");
  assertEquals(await verifyTestSession(worker, `${payload}.`, now), null);
  assertEquals(await verifyTestSession(worker, `${session.token}.x`, now), null);
  assertEquals(await verifyTestSession(worker, null, now), null);
  assertEquals(await issueTestSession("short", "x", now), null, "no worker token, no sessions");
});

Deno.test("test session request: only the action, nothing else", () => {
  assertEquals(parseBrowserMetaRequest({ action: "test_session" }), { action: "test_session", ids: { fbc: null, fbp: null } });
  assertEquals(parseBrowserMetaRequest({ action: "test_session", consent: true }), null);
  const view = parseBrowserMetaRequest({ action: "view_content", consent: true, eventId: `tz_${"a".repeat(32)}`, sourceUrl: "https://x", testSession: "a.b" });
  assertEquals(view && "testSession" in view ? view.testSession : undefined, "a.b");
  const without = parseBrowserMetaRequest({ action: "view_content", consent: true, eventId: `tz_${"a".repeat(32)}`, sourceUrl: "https://x" });
  assertEquals(without && "testSession" in without ? without.testSession : undefined, null);
});
