// Where marketing tracking may happen at all: Tacticsboard's public product
// pages and the commercial customer flow (sign-up, account and payment).
// Never the editor, shared boards, live lessons, surveys, bookings,
// tournaments or support, where club, team and player data is shown.

const trackedPaths = new Set(["/", "/tacticsboard", "/appar/tacticsboard", "/logga-in", "/konto"]);

/**
 * A sign-in or confirmation link on its way through (Supabase's one-time
 * code or token in the address). The page goes on at once, so it is no page
 * view of its own: counted, it went out with the next page's address, as the
 * pixel's queue is sent only once the script has loaded (found end to end
 * 2026-11-29), and the one-time code must never reach Meta either way.
 */
export function isTransitAddress(search: string | null | undefined): boolean {
  if (!search) return false;
  const params = new URLSearchParams(search.startsWith("?") ? search.slice(1) : search);
  return ["code", "token_hash", "token", "access_token", "error_code"].some(key => params.has(key));
}

/** Whether a page may load the pixel and count a PageView. */
export function isTrackedPath(path: string | null | undefined): boolean {
  if (!path) return false;
  const clean = path.split("?")[0].split("#")[0].replace(/\/+$/, "") || "/";
  return trackedPaths.has(clean);
}
