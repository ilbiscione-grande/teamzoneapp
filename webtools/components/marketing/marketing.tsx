"use client";

// Marketing consent and Meta events for Tacticsboard
// (docs/implementation/meta-conversions.md). Without a pixel id from
// /api/config (META_TRACKING_ENABLED off) none of this does anything and no
// banner is shown. With one, the banner asks on tracked pages; only "yes"
// loads the pixel, counts PageView there and lets the server send events.
//
// After review (2026-11-28):
// - The pixel is revoked on every page outside the tracked ones, also when
//   it was loaded earlier in the same visit (a single-page app keeps it).
// - The device's choice belongs to the account that made or took it over;
//   another account on the device is asked again.
// - The server keeps the newest choice; a newer withdrawal made elsewhere
//   replaces an older "yes" here.
// - A sign-up or trial that happens before the visitor has answered waits
//   for the answer (this tab only) instead of being lost.
import { usePathname } from "next/navigation";
import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import {
  cookieValue, fbcFrom, fbpCookie, forgetLanding, type Landing, landingFrom, loadLanding, newFbp, saveLanding,
} from "../../lib/marketing/attribution.ts";
import {
  type ConsentChoice, type ConsentDetail, consentCookieValue, consentFor, consentOwnerKey, expiredMetaCookies,
  marketingPolicyVersion, readConsentDetail, serverChoiceWins,
} from "../../lib/marketing/consent.ts";
import { newEventId, type PixelEvent, registrationData, trialData, validEventId, viewContentData } from "../../lib/marketing/events.ts";
import { startPixel, stopPixel, trackPixel } from "../../lib/marketing/meta-pixel.ts";
import { isTrackedPath, isTransitAddress } from "../../lib/marketing/scope.ts";
import { readTestSession, type TestSession, testSessionAllows, testSessionKey } from "../../lib/marketing/test-session.ts";
import { useAccount } from "../account";
import { ConsentBanner } from "./consent-banner.tsx";

type Claim = "registration" | "trial";

type Marketing = {
  /** Whether tracking is configured at all (a pixel id in the configuration). */
  enabled: boolean;
  consent: ConsentChoice;
  choose: (choice: "granted" | "denied") => void;
  openSettings: () => void;
  /** A Tacticsboard sign-up confirmed, or a trial just started: checked by the server first. */
  claim: (action: Claim) => void;
  /** The pixel half of an event the server already queued (InitiateCheckout). */
  pixel: (event: PixelEvent, data: Record<string, unknown>, eventId: string) => boolean;
  /** The product page was shown. */
  viewContent: () => void;
};

type ServerConsent = { marketing: boolean; decidedAt: number; blocked?: boolean } | null;

const Context = createContext<Marketing | null>(null);
let pageLanding: Landing | null = null;
const pendingKey = "tz-marketing-pending";
/**
 * Support's block (or a known minor) for an account that signed in here: the
 * pixel stays off on this device, also signed out, until that account is
 * unblocked. Holds the account's id.
 */
const blockedKey = "tz-marketing-blocked";

const sourceUrl = () => `${window.location.origin}${window.location.pathname}`;
const inTransit = () => isTransitAddress(window.location.search);
const store = {
  get: (storage: Storage, key: string) => { try { return storage.getItem(key); } catch { return null; } },
  set: (storage: Storage, key: string, value: string | null) => {
    try { if (value === null) storage.removeItem(key); else storage.setItem(key, value); } catch { /* blocked */ }
  },
};

export function MarketingProvider({ children }: { children: React.ReactNode }) {
  const { client, session, links } = useAccount();
  const userId = session && !session.user.is_anonymous ? session.user.id : null;
  // Temporary, for the test period: outside production only in a test
  // session of a listed synthetic account (lib/marketing/test-session.ts).
  const [testSession, setTestSession] = useState<TestSession | null>(null);
  const pixelId = links.metaPixelId && testSessionAllows(links.metaTestMode, testSession, userId) ? links.metaPixelId : null;
  const path = usePathname();
  const [device, setDevice] = useState<ConsentDetail | null>(null);
  const [owner, setOwner] = useState<string | null>(null);
  const [loaded, setLoaded] = useState(false);
  const [blockedBy, setBlockedBy] = useState<string | null>(null);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const lastPageView = useRef<string | null>(null);
  // The choice that applies to whoever uses the page now.
  const current = consentFor(device, owner, userId);
  const consent: ConsentChoice = current?.choice ?? null;
  // Signed in, the pixel waits for the server's answer for this account, so a
  // known minor or support's block always wins over the device's "yes".
  const [checkedFor, setCheckedFor] = useState<string | null>(null);
  const granted = Boolean(pixelId) && consent === "granted" && !blockedBy && (userId === null || checkedFor === userId);
  const tracked = isTrackedPath(path);

  // The choice already made, and what the landing address carried.
  useEffect(() => {
    setDevice(readConsentDetail(document.cookie));
    setOwner(store.get(window.localStorage, consentOwnerKey));
    setBlockedBy(store.get(window.localStorage, blockedKey));
    setTestSession(readTestSession(store.get(window.localStorage, testSessionKey)));
    pageLanding ??= landingFrom(window.location.search);
    setLoaded(true);
  }, []);

  // Only ever called with consent. Without an _fbp yet (the pixel loads after
  // the server's answer) one is made in Meta's format, so the first server
  // events carry it too and the pixel takes it over (lib/marketing/attribution.ts).
  const ids = useCallback(() => {
    const landing = loadLanding(window.localStorage);
    let fbp = cookieValue(document.cookie, "_fbp");
    if (!fbp) {
      fbp = newFbp();
      document.cookie = fbpCookie(fbp, window.location.protocol === "https:");
    }
    return {
      fbp,
      fbc: cookieValue(document.cookie, "_fbc") ?? fbcFrom(landing),
      utm: landing?.utm ?? {},
    };
  }, []);

  const invoke = useCallback(async (body: Record<string, unknown>) => {
    if (!client) return null;
    const { data } = await client.functions.invoke("meta-conversions", { body }).catch(() => ({ data: null }));
    return data as { enabled?: boolean; eventId?: string | null; consent?: ServerConsent } | null;
  }, [client]);

  // Test mode: ask once per account whether it is a listed test account. The
  // answer stores nothing on the server; a "no" clears this browser's session.
  const askedTestSession = useRef<string | null>(null);
  useEffect(() => {
    if (!loaded || !links.metaTestMode || !links.metaPixelId || !userId || askedTestSession.current === userId) return;
    if (testSession?.account === userId) return;
    askedTestSession.current = userId;
    void invoke({ action: "test_session" }).then(answer => {
      const reply = answer as { testSession?: { token?: string } | null } | null;
      const next = readTestSession(reply?.testSession?.token ?? null);
      if (next?.account === userId) {
        store.set(window.localStorage, testSessionKey, next.token);
        setTestSession(next);
      } else if (reply && "testSession" in reply && reply.testSession === null) {
        // Not a listed account: this browser's test session ends here, so it
        // is not reused signed out after the switch either.
        store.set(window.localStorage, testSessionKey, null);
        setTestSession(null);
      }
    });
  }, [loaded, links.metaTestMode, links.metaPixelId, userId, testSession, invoke]);

  /** Writes a choice on this device; owner is the account it belongs to, or null for a visitor. */
  const remember = useCallback((choice: "granted" | "denied", decidedAtMs: number, account: string | null) => {
    document.cookie = consentCookieValue(choice, decidedAtMs, window.location.protocol === "https:");
    if (choice === "denied") {
      stopPixel();
      for (const cookie of expiredMetaCookies(window.location.hostname)) document.cookie = cookie;
      forgetLanding(window.localStorage);
      store.set(window.sessionStorage, pendingKey, null);
      pageLanding = null;
    }
    store.set(window.localStorage, consentOwnerKey, account);
    setOwner(account);
    setDevice(readConsentDetail(document.cookie));
  }, []);

  /** The server's answer: a newer withdrawal made elsewhere replaces an older "yes" here. */
  const adopt = useCallback((server: ServerConsent | undefined) => {
    if (!server || !userId) return;
    const flagged = store.get(window.localStorage, blockedKey);
    if (server.blocked) {
      stopPixel();
      for (const cookie of expiredMetaCookies(window.location.hostname)) document.cookie = cookie;
      forgetLanding(window.localStorage);
      store.set(window.sessionStorage, pendingKey, null);
      store.set(window.localStorage, blockedKey, userId);
      setBlockedBy(userId);
      return;
    }
    if (flagged === userId) { store.set(window.localStorage, blockedKey, null); setBlockedBy(null); }
    if (serverChoiceWins(consentFor(readConsentDetail(document.cookie), store.get(window.localStorage, consentOwnerKey), userId), server)) {
      remember("denied", server.decidedAt * 1000, userId);
    }
  }, [userId, remember]);

  // The pixel runs only on tracked pages with consent; anywhere else it is
  // revoked, also when it was loaded earlier in this visit.
  useEffect(() => {
    // A sign-in or confirmation link on its way through is no page view, and
    // its one-time code never reaches Meta (lib/marketing/scope.ts).
    if (!granted || !pixelId || !tracked || inTransit()) {
      stopPixel();
      // Leaving for an untracked page: coming back is a new page view. A
      // pause on the same page (a sign-in, a switch of test session, a
      // changed choice) is the same page view and counts once (found end to
      // end 2026-11-29: two PageViews on "/" at sign-in).
      if (!tracked) lastPageView.current = null;
      return;
    }
    if (pageLanding) { saveLanding(window.localStorage, pageLanding); pageLanding = null; }
    startPixel(pixelId);
    if (lastPageView.current === path) return;
    lastPageView.current = path;
    trackPixel("PageView", undefined, newEventId());
  }, [granted, pixelId, tracked, path]);

  // A visitor's choice is taken over by the first account that signs in.
  useEffect(() => {
    if (loaded && userId && device && !owner) {
      store.set(window.localStorage, consentOwnerKey, userId);
      setOwner(userId);
    }
  }, [loaded, userId, device, owner]);

  // The server learns this account's choice (with when it was made), once per change.
  const synced = useRef<string | null>(null);
  useEffect(() => {
    if (!pixelId || !userId || !current) return;
    const key = `${userId}:${current.choice}:${current.decidedAt}`;
    if (synced.current === key) return;
    synced.current = key;
    const { fbc, fbp, utm } = current.choice === "granted" ? ids() : { fbc: null, fbp: null, utm: {} };
    void invoke({ action: "context", consent: current.choice === "granted", policyVersion: marketingPolicyVersion,
      decidedAt: current.decidedAt, ...(fbc ? { fbc } : {}), ...(fbp ? { fbp } : {}), utm })
      .then(answer => {
        adopt(answer?.consent);
        const server = answer?.consent;
        setCheckedFor(server && server.marketing && !server.blocked ? userId : null);
      });
  }, [pixelId, userId, current, ids, invoke, adopt]);

  const choose = useCallback((choice: "granted" | "denied") => {
    remember(choice, Date.now(), userId);
    setSettingsOpen(false);
  }, [remember, userId]);

  const send = useCallback((action: Claim, detail: ConsentDetail) => {
    if (!pixelId) return;
    const { fbc, fbp, utm } = ids();
    void invoke({ action, consent: true, sourceUrl: sourceUrl(), policyVersion: marketingPolicyVersion,
      decidedAt: detail.decidedAt, ...(fbc ? { fbc } : {}), ...(fbp ? { fbp } : {}), utm }).then(answer => {
      adopt(answer?.consent);
      if (!validEventId(answer?.eventId)) return;
      // Loaded only once the server has queued the event for this account.
      startPixel(pixelId);
      if (action === "registration") trackPixel("CompleteRegistration", registrationData(), answer.eventId);
      else trackPixel("StartTrial", trialData(), answer.eventId);
    });
  }, [pixelId, ids, invoke, adopt]);

  // Not answered yet: the claim waits in this tab for the answer. The server
  // still checks it (a sign-up within 3 days, a trial within a day).
  const claim = useCallback((action: Claim) => {
    if (!links.metaPixelId || !userId || store.get(window.localStorage, blockedKey)) return;
    const detail = consentFor(readConsentDetail(document.cookie), store.get(window.localStorage, consentOwnerKey), userId);
    // Test mode: a sign-up can come before the test session's answer; it waits
    // like an unanswered banner (the server checks the list either way).
    if (detail?.choice === "granted" && pixelId && !inTransit()) { send(action, detail); return; }
    if (detail?.choice === "denied") return;
    const pending = new Set((store.get(window.sessionStorage, pendingKey) ?? "").split(",").filter(Boolean));
    pending.add(action);
    store.set(window.sessionStorage, pendingKey, [...pending].join(","));
  }, [links.metaPixelId, pixelId, userId, send]);

  useEffect(() => {
    if (!granted || !userId || !current || !tracked || inTransit()) return;
    const pending = (store.get(window.sessionStorage, pendingKey) ?? "").split(",").filter((a): a is Claim => a === "registration" || a === "trial");
    if (pending.length === 0) return;
    store.set(window.sessionStorage, pendingKey, null);
    for (const action of pending) send(action, current);
  }, [granted, userId, current, tracked, path, send]);

  const pixel = useCallback((event: PixelEvent, data: Record<string, unknown>, eventId: string) =>
    granted && validEventId(eventId) ? trackPixel(event, data, eventId) : false, [granted]);

  const viewContent = useCallback(() => {
    if (!granted || !pixelId || !isTrackedPath(window.location.pathname)) return;
    startPixel(pixelId);
    const eventId = newEventId();
    trackPixel("ViewContent", viewContentData(), eventId);
    const { fbc, fbp } = ids();
    void invoke({ action: "view_content", consent: true, eventId, sourceUrl: sourceUrl(),
      ...(fbc ? { fbc } : {}), ...(fbp ? { fbp } : {}), ...(testSession ? { testSession: testSession.token } : {}) });
  }, [granted, pixelId, ids, invoke, testSession]);

  const value = useMemo<Marketing>(() => ({
    enabled: Boolean(pixelId), consent, choose, openSettings: () => setSettingsOpen(true), claim, pixel, viewContent,
  }), [pixelId, consent, choose, claim, pixel, viewContent]);

  const showBanner = Boolean(pixelId) && loaded && !blockedBy && (settingsOpen || (consent === null && tracked));
  return (
    <Context.Provider value={value}>
      {children}
      {showBanner && <ConsentBanner current={consent} onChoose={choose} onClose={consent ? () => setSettingsOpen(false) : undefined} />}
    </Context.Provider>
  );
}

const inactive: Marketing = {
  enabled: false, consent: null, choose: () => {}, openSettings: () => {}, claim: () => {}, pixel: () => false, viewContent: () => {},
};

export function useMarketing(): Marketing {
  return useContext(Context) ?? inactive;
}

/** Counts the product page once per visit to it, for the signed-out. */
export function ProductViewTracker() {
  const { ready, session } = useAccount();
  const { consent, viewContent } = useMarketing();
  const done = useRef(false);
  useEffect(() => {
    if (done.current || !ready || session || consent !== "granted") return;
    done.current = true;
    viewContent();
  }, [ready, session, consent, viewContent]);
  return null;
}
