"use client";

// The person's access to Tacticsboard. The first visit starts the 7-day
// trial (api.start_tacticsboard_trial is idempotent and starts it only once);
// afterwards it only reads the status.
import { useCallback, useEffect, useRef, useState } from "react";
import { useAccount } from "../account";
import { useLanguage } from "../language";
import { useMarketing } from "../marketing/marketing.tsx";
import { checkoutData } from "../../lib/marketing/events.ts";
import { billingErrorText, type Interval, type TacticsAccess } from "../../lib/tactics/access.ts";

/** `startTrial` is false where only the status is shown, such as the account page. */
export function useTacticsboardAccess({ startTrial = true }: { startTrial?: boolean } = {}) {
  const { client } = useAccount();
  const { t } = useLanguage();
  // A ref, so a change in the marketing setup never reloads the access.
  const marketing = useMarketing();
  const claim = useRef(marketing.claim);
  claim.current = marketing.claim;
  const [access, setAccess] = useState<TacticsAccess | null>(null);
  const [error, setError] = useState("");

  const load = useCallback(async () => {
    if (!client) return;
    setError("");
    const read = await client.schema("api").rpc("get_my_tacticsboard_access");
    let next = read.data as TacticsAccess | null;
    // A leader with a team seat already has access: the trial is kept for later.
    if (startTrial && !read.error && next?.trial_available && next.access_mode !== "write") {
      const started = await client.schema("api").rpc("start_tacticsboard_trial");
      next = started.error ? next : (started.data as TacticsAccess);
      // The trial really started: Meta's StartTrial, checked again by the server.
      if (!started.error && next?.source === "trial") claim.current("trial");
    }
    if (read.error || !next) { setError(t("Tacticsboard går inte att öppna just nu. Försök igen om en stund.")); return; }
    setAccess(next);
  }, [client, startTrial, t]);

  useEffect(() => { void load(); }, [load]);

  return { access, error, reload: load };
}

/** Opens Stripe Checkout or the Customer Portal; returns an error text, or navigates away. */
export function useBilling() {
  const { client } = useAccount();
  const { t, locale } = useLanguage();
  const { pixel } = useMarketing();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const open = useCallback(async (body: Record<string, string>) => {
    if (!client || busy) return;
    setBusy(true);
    setError("");
    const { data, error: invokeError } = await client.functions.invoke("tacticsboard-billing", { body: locale === "en" ? { ...body, locale } : body });
    if (!invokeError && typeof data?.url === "string") {
      // The server queued InitiateCheckout (with consent) and gave its id: the
      // pixel's half, given a moment to leave before the page does.
      const interval = body.interval === "year" ? "year" : "month";
      const value = typeof data.metaValue === "number" ? data.metaValue : null;
      const currency = typeof data.metaCurrency === "string" ? data.metaCurrency : null;
      if (body.action === "checkout" && pixel("InitiateCheckout", checkoutData(interval, value, currency), data.metaEventId)) {
        await new Promise(resolve => setTimeout(resolve, 300));
      }
      window.location.assign(data.url);
      return;
    }
    const answer = await (invokeError as { context?: Response } | null)?.context?.json?.().catch(() => null);
    setError(t(billingErrorText(answer?.error ?? "")));
    setBusy(false);
  }, [client, busy, t, locale, pixel]);

  return {
    busy,
    error,
    subscribe: (interval: Interval) => open({ action: "checkout", interval, idempotencyKey: crypto.randomUUID() }),
    manage: () => open({ action: "portal" }),
  };
}
