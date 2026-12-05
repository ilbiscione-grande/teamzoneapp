"use client";

// Tacticsboard opens only with a trial or a subscription. Without them the
// page is locked and offers to subscribe; nothing is deleted, and links the
// person has shared keep working for others. The database enforces this
// (internal.require_tacticsboard); this explains it.
import { useState } from "react";
import { accessNote, launchOfferOpen, lockedText, prices } from "../../lib/tactics/access.ts";
import { useLanguage } from "../language";
import { useBilling, useTacticsboardAccess } from "./use-tacticsboard-access.ts";
import { tacticsboardTermsUrl } from "../../lib/support.ts";
import { WrongAccountNote } from "./WrongAccountNote.tsx";

export function SubscribeButtons() {
  const { busy, error, subscribe } = useBilling();
  const { t, locale } = useLanguage();
  const offer = launchOfferOpen();
  return (
    <>
      <div className="wt-actions">
        <button type="button" className="wt-button" disabled={busy} onClick={() => subscribe("month")}>
          {t(prices.month.label)}
        </button>
        <button type="button" className="wt-button secondary" disabled={busy} onClick={() => subscribe("year")}>
          {t(prices.year.label)}{offer ? ` – ${t(prices.launch.label)}` : ""}
        </button>
      </div>
      {offer && <p className="wt-small">{t("25 % rabatt första året gäller årsabonnemang som tecknas senast 31 december 2026.")}</p>}
      <p className="wt-small">{t("Priserna är inklusive moms. Du betalar hos Stripe och kan säga upp när du vill. I 14 dagar från köpet kan du ångra det med knappen Ångra köpet på kontosidan. Läs")} <a href={tacticsboardTermsUrl(locale)}>{t("villkoren för Tacticsboard")}</a>.</p>
      {error && <p className="wt-error" role="alert">{error}</p>}
    </>
  );
}

/** During the trial it offers to subscribe; after a failed payment or a cancellation, Stripe's portal. */
function AccessNote({ note, trial, grace }: { note: string; trial: boolean; grace: boolean }) {
  const { busy, error, manage } = useBilling();
  const { t, locale } = useLanguage();
  const [open, setOpen] = useState(false);
  return (
    <div className="wt-note" role="status">
      {note}{" "}
      {trial
        ? <button type="button" className="wt-link-button" aria-expanded={open} onClick={() => setOpen(!open)}>{t("Prenumerera")}</button>
        : <button type="button" className="wt-link-button" disabled={busy} onClick={manage}>{grace ? t("Uppdatera kortet") : t("Fortsätt prenumerera")}</button>}
      {error && <span className="wt-error"> {error}</span>}
      {open && <SubscribeButtons />}
    </div>
  );
}

/**
 * Wraps a Tacticsboard page. `note` shows the trial's days or a failed
 * payment above it; `lockedFrame` gives the full-screen editor a page frame
 * for the locked state.
 */
export function RequireTacticsboard(
  { children, note = true, lockedFrame = false }: { children: React.ReactNode; note?: boolean; lockedFrame?: boolean },
) {
  const { access, error } = useTacticsboardAccess();
  const language = useLanguage();
  const { t } = language;
  const frame = (content: React.ReactNode) => lockedFrame ? <div className="wt-wrap wt-section">{content}</div> : content;
  if (error) return frame(<p className="wt-status" role="alert">{error}</p>);
  if (!access) return frame(<p className="wt-status">{t("Laddar…")}</p>);
  if (access.access_mode !== "write") {
    const { title, text } = lockedText(access);
    return frame(
      <section className="wt-panel" aria-labelledby="tb-locked-title">
        <h2 id="tb-locked-title">{t(title)}</h2>
        <WrongAccountNote access={access} />
        <p>{t(text)}</p>
        <SubscribeButtons />
      </section>,
    );
  }
  const line = note ? accessNote(access, undefined, language) : "";
  return (
    <>
      {note && <WrongAccountNote access={access} closable />}
      {line && <AccessNote note={line} trial={access.source === "trial"} grace={access.source === "grace"} />}
      {children}
    </>
  );
}
