"use client";

import { useRouter, useSearchParams } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { linkFailed, passwordRule, validCredentials } from "../lib/account";
import { safeReturnTo } from "../lib/apps";
import { useAccount } from "./account";
import { Bold, useT } from "./language";
import { ForgotPassword, NewPasswordForm } from "./password";
import { useMarketing } from "./marketing/marketing.tsx";

export function SignIn() {
  const { ready, available, session, signIn, signUp } = useAccount();
  const t = useT();
  const params = useSearchParams();
  const router = useRouter();
  const returnTo = safeReturnTo(params.get("returnTo"));
  // An expired or used link also comes back with konto=bekraftat, but with
  // an error beside it (in the query or the fragment): then nothing was confirmed.
  // Read once on arrival, before the account client tidies the address.
  const [failedLink, setFailedLink] = useState(false);
  useEffect(() => { setFailedLink(linkFailed(window.location.search, window.location.hash)); }, []);
  const confirmed = params.get("konto") === "bekraftat" && !failedLink && !params.has("error_code");
  // Come from the mail's link for a new password: signed in by it, the password is chosen here.
  const recovering = params.get("losenord") === "nytt";
  const [mode, setMode] = useState<"in" | "up" | "forgot">(params.get("skapa") === "1" ? "up" : "in");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [sent, setSent] = useState(false);

  // Signed in (also straight from the confirmation link): on to the page.
  // From the confirmation link, the sign-up is complete: the server checks
  // that before Meta hears of it, and only with consent.
  const { claim } = useMarketing();
  const claimed = useRef(false);
  useEffect(() => {
    if (!session || recovering) return;
    if (confirmed && !claimed.current) { claimed.current = true; claim("registration"); }
    router.replace(returnTo);
  }, [session, recovering, confirmed, claim, returnTo, router]);

  if (!ready) return <p className="wt-status">{t("Laddar…")}</p>;
  if (!available) return <p className="wt-status" role="alert">{t("Inloggningen är inte tillgänglig just nu. Försök igen senare.")}</p>;
  if (recovering && session) {
    return (
      <section className="wt-panel wt-signin" aria-labelledby="signin-title">
        <h1 id="signin-title">{t("Välj ett nytt lösenord")}</h1>
        <NewPasswordForm submitLabel={t("Spara lösenordet")} onDone={() => router.replace(returnTo)} />
      </section>
    );
  }
  if (session) return <p className="wt-status">{t("Du är inloggad. Skickar dig vidare…")}</p>;
  if (mode === "forgot" || recovering) {
    return (
      <section className="wt-panel wt-signin" aria-labelledby="signin-title">
        {recovering && <p className="wt-note" role="alert">{t("Länken gäller inte längre. Be om en ny här.")}</p>}
        <ForgotPassword initialEmail={email} onBack={() => { setMode("in"); setError(""); if (recovering) router.replace("/logga-in"); }} />
      </section>
    );
  }

  const submit = async (event: React.FormEvent) => {
    event.preventDefault();
    const invalid = validCredentials(email, password, mode === "up");
    if (invalid) { setError(t(invalid)); return; }
    setBusy(true);
    setError("");
    const failure = mode === "in" ? await signIn(email, password) : await signUp(email, password);
    setBusy(false);
    if (failure) { setError(failure); return; }
    if (mode === "up") setSent(true);
  };

  return (
    <section className="wt-panel wt-signin" aria-labelledby="signin-title">
      <div className="wt-tabs" role="tablist" aria-label={t("Logga in eller skapa konto")}>
        <button type="button" role="tab" aria-selected={mode === "in"} onClick={() => { setMode("in"); setError(""); setSent(false); }}>{t("Logga in")}</button>
        <button type="button" role="tab" aria-selected={mode === "up"} onClick={() => { setMode("up"); setError(""); }}>{t("Skapa konto")}</button>
      </div>
      <h1 id="signin-title">{mode === "in" ? t("Logga in") : t("Skapa ett konto")}</h1>
      {confirmed && mode === "in" && <p className="wt-note">{t("Din e-postadress är bekräftad. Logga in för att fortsätta.")}</p>}
      {failedLink && <p className="wt-note" role="alert">{t("Bekräftelselänken gick inte att använda. Den kan ha gått ut eller redan använts. Har du bekräftat adressen tidigare loggar du in här. Annars skapar du kontot igen med samma e-postadress, så får du en ny länk.")}</p>}
      {sent ? (
        <p className="wt-note" role="status">
          <Bold text={t("Vi har skickat ett mejl till {value}. Klicka på länken i mejlet för att bekräfta adressen, så kommer du tillbaka hit.")} value={email.trim()} />
        </p>
      ) : (
        <form onSubmit={submit} className="wt-form" noValidate>
          <label>{t("E-post")}<input type="email" autoComplete="email" value={email} onChange={event => setEmail(event.target.value)} required /></label>
          <label>{t("Lösenord")}<input type="password" autoComplete={mode === "in" ? "current-password" : "new-password"} value={password} onChange={event => setPassword(event.target.value)} required minLength={mode === "up" ? 8 : undefined} /></label>
          {mode === "up" && <p className="wt-small">{t(passwordRule)}</p>}
          {mode === "up" && <p className="wt-small">{t("Med kontot använder du Tacticsboard och de andra apparna i Teamzone Webtools. Du behöver inte vara med i något lag eller någon klubb.")}</p>}
          {error && <p role="alert" className="wt-error">{error}</p>}
          <button type="submit" className="wt-button" disabled={busy}>{mode === "in" ? t("Logga in") : t("Skapa konto")}</button>
          {mode === "in" && <p className="wt-small"><button type="button" className="wt-link-button" onClick={() => { setMode("forgot"); setError(""); }}>{t("Glömt lösenordet?")}</button></p>}
        </form>
      )}
    </section>
  );
}
