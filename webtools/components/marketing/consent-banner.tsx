"use client";

// The cookie question. "Nej" and "Ja" are equal buttons, nothing is chosen
// beforehand, and only necessary storage is used until "Ja".
import { useAccount } from "../account";
import { useT } from "../language";
import type { ConsentChoice } from "../../lib/marketing/consent.ts";

export function ConsentBanner({ current, onChoose, onClose }: {
  current: ConsentChoice;
  onChoose: (choice: "granted" | "denied") => void;
  onClose?: () => void;
}) {
  const t = useT();
  const { links } = useAccount();
  return (
    <section className="wt-consent" role="dialog" aria-modal="false" aria-labelledby="wt-consent-title">
      <h2 id="wt-consent-title">{t("Cookies för marknadsföring")}</h2>
      <p>
        {t("Vi använder bara det som behövs för att Webtools ska fungera. Säger du ja använder vi också Meta Pixel och Metas Conversions API, så att vi kan mäta och förbättra våra annonser för Tacticsboard på Facebook och Instagram. Då delas bland annat din webbläsares identitet och, om du har ett konto, din e-postadress omvandlad till en hashkod med Meta. Även en hashkod räknas som en personuppgift.")}
        {" "}<a href={`${links.siteUrl}/integritet`} target="_blank" rel="noreferrer">{t("Läs mer i integritetspolicyn")}</a>.
      </p>
      {current && <p className="wt-small">{t(current === "granted" ? "Du har sagt ja till marknadsföring." : "Du har sagt nej till marknadsföring.")}</p>}
      <div className="wt-consent-actions">
        <button type="button" className="wt-button secondary" onClick={() => onChoose("denied")}>{t("Nej tack")}</button>
        <button type="button" className="wt-button secondary" onClick={() => onChoose("granted")}>{t("Ja, det går bra")}</button>
        {onClose && <button type="button" className="wt-link-button" onClick={onClose}>{t("Stäng")}</button>}
      </div>
    </section>
  );
}

/** The footer's link back to the question. */
export function CookieSettingsLink({ onOpen }: { onOpen: () => void }) {
  const t = useT();
  return <button type="button" className="wt-link-button wt-footer-link" onClick={onOpen}>{t("Cookieinställningar")}</button>;
}
