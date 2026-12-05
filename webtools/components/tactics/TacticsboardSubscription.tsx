"use client";

// Tacticsboard on the account page: the trial's days, the subscription and
// its next payment, and Stripe's portal for card, receipts and cancelling.
// Back from Stripe Checkout (?betalning=klar) it waits for the webhook.
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useEffect, useState } from "react";
import { subscriptionSummary } from "../../lib/tactics/access.ts";
import { useLanguage } from "../language";
import { SubscribeButtons } from "./RequireTacticsboard.tsx";
import { useBilling, useTacticsboardAccess } from "./use-tacticsboard-access.ts";
import { WithdrawPurchase } from "./WithdrawPurchase.tsx";
import { WrongAccountNote } from "./WrongAccountNote.tsx";

export function TacticsboardSubscription() {
  const { access, error, reload } = useTacticsboardAccess({ startTrial: false });
  const billing = useBilling();
  const language = useLanguage();
  const { t } = language;
  const result = useSearchParams().get("betalning");
  const [waited, setWaited] = useState(0);
  const waiting = result === "klar" && access !== null && access.source !== "subscription" && waited < 10;

  // Stripe tells the database through the webhook, usually within seconds.
  useEffect(() => {
    if (!waiting) return;
    const timer = setTimeout(() => { setWaited(n => n + 1); void reload(); }, 2000);
    return () => clearTimeout(timer);
  }, [waiting, waited, reload]);

  if (error) return <p className="wt-error" role="alert">{error}</p>;
  if (!access) return <p className="wt-status">{t("Laddar…")}</p>;
  const summary = subscriptionSummary(access, undefined, language);
  return (
    <div className="tb-subscription">
      <h3>Tacticsboard</h3>
      {result === "klar" && (
        <p className="wt-note" role="status">
          {access.source === "subscription" ? t("Tack! Prenumerationen är igång.")
            : waiting ? t("Tack! Betalningen är klar. Prenumerationen kopplas på…")
            : t("Tack! Betalningen är klar. Det kan dröja en stund innan prenumerationen syns här. Ladda om sidan om en minut.")}
        </p>
      )}
      {result === "avbruten" && <p className="wt-note" role="status">{t("Betalningen avbröts. Inget har dragits.")}</p>}
      {summary.lines.map(line => <p key={line}>{line}</p>)}
      <WrongAccountNote access={access} />
      {summary.tryIt && <Link className="wt-button" href="/tacticsboard">{t("Prova gratis")}</Link>}
      {summary.manage && (
        <>
          <div className="wt-actions">
            <button type="button" className={summary.subscribe ? "wt-button secondary" : "wt-button"} disabled={billing.busy}
              onClick={billing.manage}>
              {summary.manage === "card" ? t("Uppdatera kortet") : t("Hantera betalning och kvitton")}
            </button>
          </div>
          <p className="wt-small">{t("Hos Stripe byter du kort, ser dina kvitton och säger upp prenumerationen.")}</p>
          {billing.error && <p className="wt-error" role="alert">{billing.error}</p>}
        </>
      )}
      {access.subscription_state && <WithdrawPurchase onReceived={() => void reload()} />}
      {summary.subscribe && <SubscribeButtons />}
    </div>
  );
}
