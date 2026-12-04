import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { fbcFrom, fbpCookie, forgetLanding, landingFrom, loadLanding, newFbp, saveLanding } from "../lib/marketing/attribution.ts";
import { consentCookieValue, consentFor, expiredMetaCookies, marketingPolicyVersion, readConsent, readConsentDetail, serverChoiceWins } from "../lib/marketing/consent.ts";
import { metaPixelId } from "../lib/marketing/environment.ts";
import { checkoutData, content, newEventId, validEventId } from "../lib/marketing/events.ts";
import { isTrackedPath, isTransitAddress } from "../lib/marketing/scope.ts";
import { resetPixelForTests, startPixel, stopPixel, trackPixel } from "../lib/marketing/meta-pixel.ts";
import { english } from "../lib/i18n/en/index.ts";

const read = (path: string) => readFileSync(new URL(path, import.meta.url), "utf8");

test("no choice means no consent; only this version's choice counts", () => {
  assert.equal(readConsent(""), null);
  const yes = consentCookieValue("granted", 1764324000000).split(";")[0];
  const no = consentCookieValue("denied").split(";")[0];
  assert.equal(readConsent(`a=1; ${yes}`), "granted");
  assert.equal(readConsent(no), "denied");
  assert.equal(readConsent(yes.replace(marketingPolicyVersion, "2020-01-01")), null);
  assert.match(consentCookieValue("granted"), /Max-Age=\d+; Path=\/; SameSite=Lax; Secure/);
});

test("withdrawn consent expires Meta's cookies on the host and its parents", () => {
  const cookies = expiredMetaCookies("webtools.teamzoneapp.se");
  assert.ok(cookies.includes("_fbp=; Max-Age=0; Path=/; Domain=.teamzoneapp.se"));
  assert.ok(cookies.includes("_fbc=; Max-Age=0; Path=/"));
  assert.ok(!cookies.some(cookie => cookie.includes("Domain=.se")));
});

test("only Tacticsboard's marketing pages and the customer flow are tracked", () => {
  for (const path of ["/", "/tacticsboard", "/appar/tacticsboard", "/logga-in?skapa=1", "/konto"]) assert.ok(isTrackedPath(path), path);
  for (const path of ["/tacticsboard/abc", "/live/1234", "/delad/token", "/enkat/token", "/bokningar", "/turneringar/1",
    "/support/tacticsboard", "/tacticsboard/bibliotek", "/tacticsboard/mapp/1", "/aviseringar", null]) {
    assert.ok(!isTrackedPath(path), String(path));
  }
});

test("the landing keeps fbclid and campaign tags, nothing else", () => {
  const landing = landingFrom("?fbclid=IwAR2F4-abcdefghij&utm_source=facebook&utm_term=a%40b.se&token=secret&email=x", 1764324000000);
  assert.deepEqual(landing, { fbclid: "IwAR2F4-abcdefghij", fbclidAt: 1764324000000, utm: { utm_source: "facebook" } });
  assert.equal(fbcFrom(landing), "fb.1.1764324000000.IwAR2F4-abcdefghij");
  assert.equal(landingFrom("?code=abc&konto=bekraftat"), null);
  assert.equal(fbcFrom(landingFrom("?utm_source=x")), null, "no fbc is made up without a click");
});

test("the landing is stored for 90 days and forgotten on withdrawal", () => {
  const map = new Map<string, string>();
  const storage = { getItem: (k: string) => map.get(k) ?? null, setItem: (k: string, v: string) => void map.set(k, v), removeItem: (k: string) => void map.delete(k) } as Storage;
  const now = 1764324000000;
  saveLanding(storage, landingFrom("?fbclid=IwAR2F4-abcdefghij", now)!, now);
  saveLanding(storage, landingFrom("?utm_source=newsletter", now)!, now + 1000);
  const loaded = loadLanding(storage, now + 2000)!;
  assert.equal(loaded.fbclid, "IwAR2F4-abcdefghij", "tags without a click keep the click");
  assert.deepEqual(loaded.utm, { utm_source: "newsletter" });
  assert.equal(loadLanding(storage, now + 91 * 86400_000), null);
  forgetLanding(storage);
  assert.equal(loadLanding(storage, now), null);
});

test("event ids and content match the server's", () => {
  assert.ok(validEventId(newEventId()));
  assert.notEqual(newEventId(), newEventId());
  const server = read("../../supabase/functions/_shared/meta_capi.ts");
  for (const value of [content.content_name, content.content_category, ...Object.values(content.ids)]) assert.ok(server.includes(`"${value}"`), value);
  assert.match(read("../../supabase/functions/_shared/meta_browser.ts"), /eventIdPattern = \/\^tz_\[0-9a-f\]\{32\}\$\//);
  assert.deepEqual(checkoutData("year", 292.5, "SEK"), { content_type: "product", content_name: "Tacticsboard", content_ids: ["tacticsboard_yearly"], num_items: 1, value: 292.5, currency: "SEK" });
  assert.equal("value" in checkoutData("month", null, null), false);
});

test("the policy version is the same in the browser and on the server", () => {
  assert.match(read("../../supabase/functions/_shared/meta_browser.ts"), new RegExp(`marketingPolicyVersion = "${marketingPolicyVersion}"`));
});

test("the pixel: once, without autoConfig or pushState PageViews, one event per id, revocable", () => {
  const calls: unknown[][] = [];
  const appended: { src?: string }[] = [];
  const g = globalThis as unknown as { window: Record<string, unknown>; document: unknown };
  const location = { pathname: "/tacticsboard" };
  g.window = { location };
  g.document = { createElement: () => ({}), head: { appendChild: (node: { src?: string }) => appended.push(node) } };
  resetPixelForTests();
  assert.equal(trackPixel("PageView", undefined, newEventId()), false, "nothing before consent");
  startPixel("1165728329270371");
  const fbq = g.window.fbq as ((...args: unknown[]) => void) & { queue: unknown[][]; disablePushState?: boolean };
  assert.equal(fbq.disablePushState, true);
  startPixel("1165728329270371");
  assert.equal(appended.length, 1);
  assert.equal(appended[0].src, "https://connect.facebook.net/en_US/fbevents.js");
  calls.push(...fbq.queue);
  assert.deepEqual(calls.slice(0, 3), [["set", "autoConfig", false, "1165728329270371"], ["consent", "grant"], ["init", "1165728329270371"]]);
  assert.equal(calls.filter(call => call[0] === "init").length, 1, "initialised once");
  const id = newEventId();
  assert.equal(trackPixel("CompleteRegistration", { content_name: "Tacticsboard", status: "completed" }, id), true);
  assert.equal(trackPixel("CompleteRegistration", { content_name: "Tacticsboard", status: "completed" }, id), false, "a re-render does not count twice");
  assert.deepEqual(fbq.queue.at(-1), ["track", "CompleteRegistration", { content_name: "Tacticsboard", status: "completed" }, { eventID: id }]);
  // 1. Navigated (without a reload) to an untracked page: nothing is sent.
  for (const path of ["/tacticsboard/abc", "/delad/token", "/live/1234", "/enkat/token", "/bokningar"]) {
    location.pathname = path;
    const before = fbq.queue.length;
    assert.equal(trackPixel("PageView", undefined, newEventId()), false, path);
    assert.equal(fbq.queue.length, before, path);
  }
  stopPixel();
  assert.deepEqual(fbq.queue.at(-1), ["consent", "revoke"]);
  resetPixelForTests();
});

test("2. an old yes on this device never overrides a newer withdrawal; a yes elsewhere never sets cookies here", () => {
  const yesOld = { choice: "granted" as const, decidedAt: 1_795_000_000 };
  assert.equal(serverChoiceWins(yesOld, { marketing: false, decidedAt: 1_795_100_000 }), true);
  assert.equal(serverChoiceWins(yesOld, { marketing: false, decidedAt: 1_794_000_000 }), false, "this device's newer yes is sent up instead");
  assert.equal(serverChoiceWins({ choice: "denied", decidedAt: 1 }, { marketing: true, decidedAt: 1_795_100_000 }), false);
  assert.equal(serverChoiceWins(null, { marketing: true, decidedAt: 1_795_100_000 }), false);
  assert.equal(serverChoiceWins(null, { marketing: false, decidedAt: 1_795_100_000 }), true);
  const cookie = consentCookieValue("granted", 1_795_000_000_000).split(";")[0];
  assert.deepEqual(readConsentDetail(cookie), yesOld);
});

test("2. another account on the same device is asked again", () => {
  const detail = { choice: "granted" as const, decidedAt: 1_795_000_000 };
  assert.equal(consentFor(detail, null, null), detail, "signed out: the device's choice");
  assert.equal(consentFor(detail, null, "user-a"), detail, "a visitor's choice is taken over at sign-in");
  assert.equal(consentFor(detail, "user-a", "user-a"), detail);
  assert.equal(consentFor(detail, "user-a", "user-b"), null);
  assert.equal(consentFor(detail, "user-a", null), detail, "after sign-out, the device's choice for public pages");
});

test("4. production's dataset only in production", () => {
  const on = { META_TRACKING_ENABLED: "true" };
  assert.equal(metaPixelId({ ...on, META_PIXEL_ID: "1165728329270371" }), null);
  assert.equal(metaPixelId({ ...on, META_PIXEL_ID: "1165728329270371", WEBTOOLS_ENV: "production" }), "1165728329270371");
  assert.equal(metaPixelId({ ...on, META_PIXEL_ID: "1200000000000001" }), "1200000000000001", "a test dataset");
  assert.equal(metaPixelId({ META_PIXEL_ID: "1200000000000001" }), null, "off unless enabled");
  const test = read("../apphosting.yaml");
  assert.ok(!test.includes('value: "1165728329270371"'), "the test environment does not carry production's id");
  assert.match(read("../apphosting.production.yaml"), /WEBTOOLS_ENV\s+value: production/);
});

test("every banner text has English", () => {
  const banner = read("../components/marketing/consent-banner.tsx");
  for (const [, text] of banner.matchAll(/t\("([^"]+)"/g)) assert.ok(english[text], text);
  assert.ok(english["Du har sagt ja till marknadsföring."]);
});

test("the access token never reaches Webtools", () => {
  for (const file of ["../app/api/config/route.ts", "../next.config.ts", "../apphosting.yaml", "../apphosting.production.yaml",
    "../components/marketing/marketing.tsx", "../lib/marketing/meta-pixel.ts"]) {
    assert.ok(!/META_ACCESS_TOKEN|access_token/.test(read(file)), file);
  }
});

test("1. a call on an untracked page is dropped, not held for later", () => {
  const location = { pathname: "/tacticsboard" };
  const g = globalThis as unknown as { window: Record<string, unknown>; document: unknown };
  g.window = { location };
  g.document = { createElement: () => ({}), head: { appendChild: () => undefined } };
  resetPixelForTests();
  startPixel("1165728329270371");
  const fbq = g.window.fbq as ((...args: unknown[]) => void) & { queue: unknown[][] };
  location.pathname = "/delad/token";
  const before = fbq.queue.length;
  fbq("track", "PageView");
  fbq("trackCustom", "Stray");
  assert.equal(fbq.queue.length, before, "nothing kept on the shared board");
  fbq("consent", "revoke");
  assert.deepEqual(fbq.queue.at(-1), ["consent", "revoke"], "revoking works anywhere");
  resetPixelForTests();
});

test("4. the hard block both ways: test never production's dataset, production never another", () => {
  const on = { META_TRACKING_ENABLED: "true" };
  assert.equal(metaPixelId({ ...on, META_PIXEL_ID: "2734767356957604" }), "2734767356957604", "test with its own dataset");
  assert.equal(metaPixelId({ ...on, META_PIXEL_ID: "1165728329270371" }), null, "test with production's: refused");
  assert.equal(metaPixelId({ ...on, META_PIXEL_ID: "2734767356957604", WEBTOOLS_ENV: "production" }), null, "production with the test dataset: refused");
  assert.equal(metaPixelId({ ...on, META_PIXEL_ID: "1165728329270371", WEBTOOLS_ENV: "production" }), "1165728329270371");
  assert.match(read("../apphosting.yaml"), /META_PIXEL_ID\s+value: "2734767356957604"/);
  assert.match(read("../apphosting.production.yaml"), /META_PIXEL_ID\s+value: "1165728329270371"/);
});

test("test period: outside production the pixel needs a live test session of the signed-in account", async () => {
  const { metaTestMode } = await import("../lib/marketing/environment.ts");
  const { readTestSession, testSessionAllows } = await import("../lib/marketing/test-session.ts");
  assert.equal(metaTestMode({ WEBTOOLS_ENV: "production" }), false);
  assert.equal(metaTestMode({}), true, "unset counts as test");
  const now = Date.parse("2026-11-29T10:00:00Z");
  const payload = (claims: object) => btoa(JSON.stringify(claims)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const live = readTestSession(`${payload({ sub: "acc-1", exp: now / 1000 + 60 })}.sig`, now);
  assert.equal(live?.account, "acc-1");
  assert.equal(readTestSession(`${payload({ sub: "acc-1", exp: now / 1000 - 1 })}.sig`, now), null, "over");
  assert.equal(readTestSession("garbage", now), null);
  assert.equal(readTestSession(null, now), null);
  assert.equal(testSessionAllows(false, null, "anyone"), true, "production: the ordinary rules");
  assert.equal(testSessionAllows(true, null, null), false, "no session, no pixel");
  assert.equal(testSessionAllows(true, live, null), true, "signed out on the tester's browser");
  assert.equal(testSessionAllows(true, live, "acc-1"), true);
  assert.equal(testSessionAllows(true, live, "acc-2"), false, "another account on the tester's browser");
});

test("test period: the provider asks for a session and sends it with ViewContent", () => {
  const source = read("../components/marketing/marketing.tsx");
  assert.match(source, /action: "test_session"/);
  assert.match(source, /testSessionAllows\(links\.metaTestMode, testSession, userId\)/);
  assert.match(source, /testSession: testSession\.token/);
  assert.match(read("../components/account.tsx"), /metaTestMode: config\.metaTestMode !== false/);
});

test("signed in, the pixel waits for the server; an unlisted account ends the browser's test session", () => {
  const source = read("../components/marketing/marketing.tsx");
  assert.match(source, /\(userId === null \|\| checkedFor === userId\)/, "a known minor's yes never starts the pixel first");
  assert.match(source, /setCheckedFor\(server && server\.marketing && !server\.blocked \? userId : null\)/);
  assert.match(source, /reply\.testSession === null\) \{[\s\S]*?store\.set\(window\.localStorage, testSessionKey, null\)/);
  const send = source.slice(source.indexOf("const send = useCallback"), source.indexOf("const claim = useCallback"));
  assert.ok(send.indexOf("startPixel(pixelId)") > send.indexOf("validEventId(answer?.eventId)"), "the pixel loads only after the server queued the event");
});

test("one PageView per page view: a pause on the same page does not count it again, leaving and coming back does", () => {
  const source = read("../components/marketing/marketing.tsx");
  const effect = source.slice(source.indexOf("The pixel runs only on tracked pages"), source.indexOf("A visitor's choice is taken over"));
  assert.match(effect, /if \(!tracked\) lastPageView\.current = null;/, "reset only when leaving for an untracked page");
  assert.doesNotMatch(effect, /^\s*lastPageView\.current = null;\s*$/m, "never reset on a pause");
  assert.match(effect, /if \(lastPageView\.current === path\) return;/);
});

test("a browser id made after a yes follows Meta's fbp format and the server's check", () => {
  // The same pattern as fbpPattern in supabase/functions/_shared/meta_capi.ts.
  const serverPattern = /^fb\.\d\.\d{10,14}\.\d{5,25}(\.[A-Za-z0-9_-]{1,32})?$/;
  for (const random of [0, 0.5, 0.999999]) {
    const fbp = newFbp(1764324000000, () => random);
    assert.match(fbp, /^fb\.1\.1764324000000\.\d{10}$/);
    assert.match(fbp, serverPattern);
  }
  assert.notEqual(newFbp(), newFbp(), "a new random part each time");
  const cookie = fbpCookie("fb.1.1764324000000.1234567890", true);
  assert.equal(cookie, "_fbp=fb.1.1764324000000.1234567890; Max-Age=7776000; Path=/; SameSite=Lax; Secure");
  assert.ok(!fbpCookie("x", false).includes("Secure"));
});

test("a browser id is only made where consent is checked, and cleared on no", () => {
  const source = read("../components/marketing/marketing.tsx");
  // ids() is the only caller, and every call to ids() sits behind a yes.
  assert.equal(source.split("newFbp(").length - 1, 1);
  assert.ok(source.includes('current.choice === "granted" ? ids()'));
  assert.ok(expiredMetaCookies("example.se").some(cookie => cookie.startsWith("_fbp=; Max-Age=0; Path=/") && !cookie.includes("Domain")),
    "the host-only _fbp made here is removed on no");
});

test("a sign-in or confirmation link on its way through is no page view", () => {
  for (const search of ["?code=abc", "code=abc&next=/", "?token_hash=x&type=signup", "?error_code=otp_expired", "?access_token=x"]) {
    assert.ok(isTransitAddress(search), search);
  }
  for (const search of ["", "?skapa=1", "?utm_source=facebook", "?fbclid=IwAR2F4-abcdefghij", null]) assert.ok(!isTransitAddress(search), String(search));
  const source = read("../components/marketing/marketing.tsx");
  assert.match(source, /!tracked \|\| inTransit\(\)\) \{\s*stopPixel\(\);/, "no pixel and no PageView on the way through");
  assert.ok(source.includes("pixelId && !inTransit()) { send(action, detail); return; }"), "a claim there waits for the next page");
  assert.ok(source.includes("[granted, userId, current, tracked, path, send]"), "and is sent when the address changes");
});
