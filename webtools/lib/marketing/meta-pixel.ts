// The one place the Meta Pixel is loaded and called. It is never loaded
// before consent, initialised once, with automatic configuration and the
// automatic PageView on navigation turned off: PageView is counted by
// MarketingProvider on tracked pages only, and nothing is read from forms.
// docs/implementation/meta-conversions.md
import type { PixelEvent } from "./events.ts";
import { isTrackedPath } from "./scope.ts";

type Fbq = ((...args: unknown[]) => void) & {
  callMethod?: (...args: unknown[]) => void;
  queue: unknown[];
  push: Fbq;
  loaded: boolean;
  version: string;
  disablePushState?: boolean;
  allowDuplicatePageViews?: boolean;
};

declare global {
  interface Window { fbq?: Fbq; _fbq?: Fbq }
}

const scriptUrl = "https://connect.facebook.net/en_US/fbevents.js";
let initialisedFor: string | null = null;
const sent = new Set<string>();

/** Meta's base code, without its automatic PageView. */
function installStub(): Fbq {
  if (window.fbq) return window.fbq;
  // Every call goes through here, also after Meta's script has loaded. On a
  // page outside the tracked ones a call is dropped, not held: a revoked
  // pixel keeps what it is given and sends it once consent is granted again.
  const fbq = function (...args: unknown[]) {
    if (args[0] !== "consent" && !isTrackedPath(window.location?.pathname)) return;
    if (fbq.callMethod) fbq.callMethod(...args); else fbq.queue.push(args);
  } as Fbq;
  fbq.push = fbq;
  fbq.loaded = true;
  fbq.version = "2.0";
  fbq.queue = [];
  window.fbq = fbq;
  if (!window._fbq) window._fbq = fbq;
  const script = document.createElement("script");
  script.async = true;
  script.src = scriptUrl;
  document.head.appendChild(script);
  return fbq;
}

/** Loads and initialises the pixel once; only call with consent. */
export function startPixel(pixelId: string): void {
  if (typeof window === "undefined" || !/^\d{5,20}$/.test(pixelId)) return;
  const fbq = installStub();
  if (initialisedFor === pixelId) { fbq("consent", "grant"); return; }
  // A single-page app: PageView is ours to count, not the pixel's.
  fbq.disablePushState = true;
  // Ours, one per navigation; the pixel would drop a return to the same page.
  fbq.allowDuplicatePageViews = true;
  fbq("set", "autoConfig", false, pixelId);
  fbq("consent", "grant");
  fbq("init", pixelId);
  initialisedFor = pixelId;
}

/**
 * Withdrawn consent, or a page that is not tracked: the pixel sends nothing.
 * Once loaded, the pixel stays in a single-page app, so leaving the product
 * page for the editor or a shared board revokes it until the next tracked page.
 */
export function stopPixel(): void {
  if (typeof window === "undefined" || !window.fbq) return;
  window.fbq("consent", "revoke");
}

export const pixelRunning = () => initialisedFor !== null;

/**
 * Sends one event, at most once per event id on this page, so a re-render
 * never counts twice. The event id is the server's for the same event.
 */
export function trackPixel(event: PixelEvent, data: Record<string, unknown> | undefined, eventId: string): boolean {
  if (typeof window === "undefined" || !window.fbq || !initialisedFor || sent.has(eventId)) return false;
  // Never from a page outside the tracked ones, whoever asks.
  if (!isTrackedPath(window.location?.pathname)) return false;
  sent.add(eventId);
  window.fbq("track", event, data ?? {}, { eventID: eventId });
  return true;
}

/** For tests: forget what this page has done. */
export function resetPixelForTests(): void {
  initialisedFor = null;
  sent.clear();
}
