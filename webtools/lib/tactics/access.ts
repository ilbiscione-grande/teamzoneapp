// Tacticsboard sold per person, or per team through the club (PRD-06,
// 2026-12-05): what the person's access is and what the page says about it
// (api.get_my_tacticsboard_access). The lock itself is in the database;
// this only explains it.

import { swedishLanguage, type Language } from "../i18n/translate.ts";

export type TacticsAccess = {
  access_mode: "write" | "denied";
  /** "team": a leader in a team the club gave a team seat. */
  source: "subscription" | "grace" | "trial" | "team" | "none";
  trial_available: boolean;
  trial_ends_at: string | null;
  subscription_state: "active" | "grace" | "ended" | "unknown" | null;
  billing_interval: "month" | "year" | null;
  current_period_ends_at: string | null;
  cancel_at_period_end: boolean;
  grace_ends_at: string | null;
  /** The teams that give access through the club; older servers leave it out. */
  team_seats?: { team_id: string; team_name: string; club_name: string }[];
};

export type Interval = "month" | "year";

/** The prices as Stripe charges them, VAT included. */
export const prices = {
  month: { label: "39 kr/mån", amount: 39 },
  year: { label: "390 kr/år", amount: 390 },
  launch: { label: "292,50 kr första året", amount: "292,50", until: "2026-12-31" },
};

/** Whether the launch offer on the yearly price still applies (Swedish time). */
export function launchOfferOpen(now = new Date()): boolean {
  return now.getTime() < Date.parse("2027-01-01T00:00:00+01:00");
}

/** Whole days left, rounded up: 6 days and 1 hour is "7 dagar". */
export function daysLeft(until: string | null, now = Date.now()): number {
  if (!until) return 0;
  return Math.max(0, Math.ceil((Date.parse(until) - now) / 86_400_000));
}

const stockholmYear = (at: number) =>
  new Date(at).toLocaleDateString("en", { year: "numeric", timeZone: "Europe/Stockholm" });

/** "29 november", with the year when it is not this year: "29 november 2027". */
const longDate = (value: string, intl: string, now: number) => {
  const at = Date.parse(value);
  const year = stockholmYear(at) === stockholmYear(now) ? {} : { year: "numeric" as const };
  return new Date(at).toLocaleDateString(intl, { day: "numeric", month: "long", ...year, timeZone: "Europe/Stockholm" });
};

/** "F2014 (IF Klubben)", the teams that give access through the club. */
export function seatTeams(access: TacticsAccess): string {
  return (access.team_seats ?? []).map(seat => `${seat.team_name} (${seat.club_name})`).join(", ");
}

/** Access through a team seat: no trial to count down and nothing to pay. */
const throughTeam = (access: TacticsAccess) =>
  (access.team_seats ?? []).length > 0 && (access.source === "team" || access.source === "trial");

/** The line above Tacticsboard while it is open; empty when nothing needs saying. */
export function accessNote(access: TacticsAccess, now = Date.now(), { t, intl }: Language = swedishLanguage): string {
  if (throughTeam(access)) return "";
  if (access.source === "trial") {
    const days = daysLeft(access.trial_ends_at, now);
    return days <= 1 ? t("Sista dagen av provperioden.") : t("{days} dagar kvar av provperioden.", { days });
  }
  if (access.source === "grace" && access.grace_ends_at) {
    return t("Betalningen gick inte igenom. Uppdatera kortet senast {date} så fortsätter allt att fungera.", { date: longDate(access.grace_ends_at, intl, now) });
  }
  if (access.source === "subscription" && access.cancel_at_period_end && access.current_period_ends_at) {
    return t("Prenumerationen avslutas {date}.", { date: longDate(access.current_period_ends_at, intl, now) });
  }
  return "";
}

/** The heading and text of the locked page. */
export function lockedText(access: TacticsAccess): { title: string; text: string } {
  const kept = "Dina projekt finns kvar, och det du har delat fungerar fortfarande för andra. Allt öppnas igen så fort du prenumererar.";
  if (access.subscription_state === "ended" || access.subscription_state === "grace") {
    return { title: "Prenumerationen har upphört", text: kept };
  }
  if (access.trial_ends_at) return { title: "Provperioden är slut", text: kept };
  return { title: "Prenumerera på Tacticsboard", text: "Börja prenumerera för att använda Tacticsboard." };
}

/** What the account page says about Tacticsboard, and which actions it offers. */
export function subscriptionSummary(access: TacticsAccess, now = Date.now(), language: Language = swedishLanguage): {
  lines: string[];
  subscribe: boolean;
  manage: "card" | "manage" | null;
  tryIt: boolean;
} {
  const { t, intl } = language;
  if (throughTeam(access)) {
    return {
      lines: [t("Du har Tacticsboard genom klubben, som ledare i {teams}.", { teams: seatTeams(access) })],
      subscribe: false, manage: null, tryIt: false,
    };
  }
  const interval = t(access.billing_interval === "year" ? "Årsabonnemang" : "Månadsabonnemang");
  const price = t(access.billing_interval === "year" ? prices.year.label : prices.month.label);
  if (access.source === "subscription") {
    const end = access.current_period_ends_at ? longDate(access.current_period_ends_at, intl, now) : null;
    return {
      lines: [`${interval}, ${price}.`,
        access.cancel_at_period_end
          ? t("Uppsagt. Gäller till och med {date}.", { date: end ?? "" })
          : end ? t("Nästa betalning {date}.", { date: end }) : "",
        (access.team_seats ?? []).length > 0 && !access.cancel_at_period_end
          ? t("Klubben ger dig också Tacticsboard som ledare i {teams}. Du kan säga upp ditt eget abonnemang; dina egna tavlor går att ändra så länge du är ledare i laget.", { teams: seatTeams(access) })
          : ""].filter(Boolean),
      subscribe: false, manage: "manage", tryIt: false,
    };
  }
  if (access.source === "grace") {
    return { lines: [accessNote(access, now, language)], subscribe: false, manage: "card", tryIt: false };
  }
  if (access.source === "trial") {
    const trial = access.trial_ends_at
      ? t("Provperiod (till och med {date})", { date: longDate(access.trial_ends_at, intl, now) })
      : t("Provperiod");
    return { lines: [`${trial}. ${accessNote(access, now, language)}`], subscribe: true, manage: null, tryIt: false };
  }
  if (access.trial_available) {
    return { lines: [t("Prova Tacticsboard gratis i 7 dagar. Inget kort behövs.")], subscribe: false, manage: null, tryIt: true };
  }
  const ended = access.subscription_state === "ended" || access.subscription_state === "grace";
  return {
    lines: [t(ended ? "Prenumerationen har upphört. Dina projekt finns kvar." : "Provperioden är slut. Dina projekt finns kvar.")],
    subscribe: true, manage: ended ? "manage" : null, tryIt: false,
  };
}

/**
 * Whether to warn that the person may have signed in with another address
 * than in the TeamZone app: the account belongs to no club in TeamZone, and
 * Tacticsboard does not come from a subscription or a team seat. Unknown
 * connections (still loading) say nothing.
 */
export function mayBeWrongAccount(access: TacticsAccess, connections: readonly unknown[] | null): boolean {
  if (connections === null || connections.length > 0) return false;
  return access.source === "trial" || access.source === "none";
}

/** Whether an RPC failed because the account is locked. */
export const isLockedError = (message: string | undefined) => (message ?? "").includes("tacticsboard_locked");

/** The person's message when checkout or the portal cannot be opened. */
export function billingErrorText(code: string): string {
  if (code === "already_subscribed") return "Du har redan en prenumeration. Ladda om sidan.";
  if (code === "no_customer") return "Det finns ingen betalning att hantera än.";
  if (code === "not_signed_in") return "Logga in igen och försök på nytt.";
  return "Betalningen går inte att öppna just nu. Försök igen om en stund.";
}
