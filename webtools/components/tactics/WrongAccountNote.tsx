"use client";

// A leader whose club gave the team a Tacticsboard seat gets it with the
// same account as in the TeamZone app. Signed in with another address, the
// account belongs to no team and Tacticsboard is locked or on a trial: this
// says so and offers to sign out. During the trial it can be closed, since
// most people on a trial simply bought Tacticsboard on its own.
import { useEffect, useState } from "react";
import { mayBeWrongAccount, type TacticsAccess } from "../../lib/tactics/access.ts";
import { useAccount } from "../account";
import { useLanguage } from "../language";

const closedKey = "tb-wrong-account-closed";

export function WrongAccountNote({ access, closable = false }: { access: TacticsAccess; closable?: boolean }) {
  const { session, connections, signOut } = useAccount();
  const { t } = useLanguage();
  const [closed, setClosed] = useState(closable);
  useEffect(() => {
    if (closable) setClosed(window.localStorage.getItem(closedKey) === session?.user.id);
  }, [closable, session?.user.id]);
  if (closed || !mayBeWrongAccount(access, connections)) return null;
  const email = session?.user.email ?? "";
  const close = () => {
    if (session) window.localStorage.setItem(closedKey, session.user.id);
    setClosed(true);
  };
  return (
    <div className="wt-note" role="note" data-testid="tb-wrong-account">
      <p>
        {t("Du är inloggad som {email}, och kontot är inte kopplat till något lag i TeamZone.", { email })}{" "}
        {t("Är du ledare i ett lag vars klubb har Tacticsboard? Logga in med samma e-postadress som i TeamZone-appen.")}
      </p>
      <div className="wt-actions">
        <button type="button" className="wt-button secondary" onClick={() => void signOut()}>{t("Logga ut")}</button>
        {closable && <button type="button" className="wt-link-button" onClick={close}>{t("Stäng")}</button>}
      </div>
    </div>
  );
}
