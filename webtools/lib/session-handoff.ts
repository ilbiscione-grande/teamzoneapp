// TeamZone opens Webtools with "#tz_handoff=<code>": a sealed 60-second code
// that the session-handoff function trades for a single-use sign-in token
// (supabase/functions/_shared/session_handoff.ts). The code is taken out of
// the address before anything else runs, so it stays in no history or link.

export const handoffParameter = "tz_handoff";

/** The code in a fragment, and the fragment without it. */
export function takeHandoff(hash: string): { code: string | null; rest: string } {
  const params = new URLSearchParams(hash.replace(/^#/, ""));
  const code = params.get(handoffParameter);
  params.delete(handoffParameter);
  const rest = params.toString();
  return { code: code && /^[A-Za-z0-9_-]{40,400}$/.test(code) ? code : null, rest: rest ? `#${rest}` : "" };
}

/** Removes the code from the address bar and the history entry; the code, if any. */
export function stripHandoffFromLocation(): string | null {
  if (typeof window === "undefined" || !window.location.hash.includes(handoffParameter)) return null;
  const { code, rest } = takeHandoff(window.location.hash);
  const { pathname, search } = window.location;
  window.history.replaceState(window.history.state, "", `${pathname}${search}${rest}`);
  return code;
}
