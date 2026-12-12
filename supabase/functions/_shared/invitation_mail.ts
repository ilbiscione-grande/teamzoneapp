// Inbjudan via e-post: the invitation e-mail's text and link. Shared by the
// invitation-email function and its tests; nothing here logs addresses.

const testProjectUrl = "https://hgcshgunvooyudvrcpig.supabase.co";

/** The app the link opens: the test app on the test project, else live. */
export function appBaseUrl(supabaseUrl: string | undefined): string {
  return supabaseUrl === testProjectUrl
    ? "https://test.teamzoneapp.se"
    : "https://app.teamzoneapp.se";
}

/** The link the app reads (invitationTokenFromUri). */
export function invitationUrl(baseUrl: string, token: string): string {
  return `${baseUrl.replace(/\/+$/, "")}/invite?token=${encodeURIComponent(token)}`;
}

export type InvitationEmail = {
  kind: "targeted" | "guardian";
  clubName: string;
  teamName: string | null;
  personName: string;
  childName: string | null;
  inviterName: string | null;
  expiresAt: string;
  link: string;
  /** What people type under Min zon → Använd kod: the six-character code. */
  code: string;
  /** A reminder from the squad list: the subject says so. */
  reminder?: boolean;
};

/** A display name may not carry quotes or angle brackets into the header. */
export const displayName = (value: string) => value.replace(/["<>\r\n]/g, "").slice(0, 80);

const oneLine = (value: string) => value.replace(/[\r\n]+/g, " ").trim();

function where(email: InvitationEmail): string {
  return email.teamName
    ? `${oneLine(email.teamName)} (${oneLine(email.clubName)})`
    : oneLine(email.clubName);
}

/** "12 december 2026". */
export function swedishDate(iso: string): string {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return "";
  return new Intl.DateTimeFormat("sv-SE", {
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "Europe/Stockholm",
  }).format(date);
}

export function invitationSubject(email: InvitationEmail): string {
  return (email.reminder ? "Påminnelse: " : "") + subjectText(email);
}

function subjectText(email: InvitationEmail): string {
  return email.kind === "guardian"
    ? `Koppla dig som vårdnadshavare i ${oneLine(email.teamName ?? email.clubName)}`
    : `Du är inbjuden till ${oneLine(email.teamName ?? email.clubName)} i TeamZone`;
}

function lead(email: InvitationEmail): string {
  const who = email.inviterName ? oneLine(email.inviterName) : "En ledare";
  return email.kind === "guardian"
    ? `${who} har bjudit in dig som vårdnadshavare för ${oneLine(email.childName ?? "")} i ${where(email)}.`
    : `${who} har bjudit in dig till ${where(email)} i TeamZone.`;
}

// A targeted invitation is claimed only by an account with this address.
const sameAddress = "Använd den här e-postadressen när du skapar kontot eller loggar in.";

export function invitationText(email: InvitationEmail): string {
  const until = swedishDate(email.expiresAt);
  return [
    `Hej ${oneLine(email.personName)}!`,
    "",
    lead(email),
    "",
    "Öppna länken för att skapa ett konto eller logga in, så kopplas du till laget:",
    email.link,
    "",
    ...(email.kind === "targeted" ? [sameAddress, ""] : []),
    until ? `Länken gäller en gång, till och med ${until}.` : "Länken gäller en gång.",
    "",
    "Fungerar inte länken? Öppna TeamZone, gå till Min zon → Använd kod och ange:",
    email.code,
    "",
    "Väntade du dig inte det här mejlet kan du bortse från det.",
    "",
    "Hälsningar",
    "TeamZone",
  ].join("\n");
}

const escape = (value: string) =>
  value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

export function invitationHtml(email: InvitationEmail): string {
  const until = swedishDate(email.expiresAt);
  const button = email.kind === "guardian" ? "Koppla mig" : `Gå med i ${email.teamName ?? email.clubName}`;
  return `<!doctype html><html lang="sv"><body style="margin:0;padding:24px;background:#f4f6f8;font-family:Arial,Helvetica,sans-serif;color:#1d2733">
<div style="max-width:520px;margin:0 auto;background:#ffffff;border-radius:12px;padding:28px">
<p style="font-size:16px;margin:0 0 12px">Hej ${escape(oneLine(email.personName))}!</p>
<p style="font-size:16px;line-height:1.5;margin:0 0 20px">${escape(lead(email))}</p>
<p style="margin:0 0 24px"><a href="${escape(email.link)}" style="display:inline-block;background:#1565c0;color:#ffffff;text-decoration:none;font-weight:bold;padding:12px 20px;border-radius:8px">${escape(oneLine(button))}</a></p>
${email.kind === "targeted" ? `<p style="font-size:14px;line-height:1.5;color:#52606d;margin:0 0 8px">${sameAddress}</p>\n` : ""}<p style="font-size:14px;line-height:1.5;color:#52606d;margin:0 0 16px">${until ? `Länken gäller en gång, till och med ${escape(until)}.` : "Länken gäller en gång."}</p>
<p style="font-size:14px;line-height:1.5;color:#52606d;margin:0 0 4px">Fungerar inte länken? Öppna TeamZone, gå till Min zon → Använd kod och ange:</p>
<p style="font-size:20px;font-weight:bold;letter-spacing:4px;font-family:monospace;word-break:break-all;background:#f4f6f8;padding:10px;border-radius:6px;margin:0 0 20px">${escape(email.code)}</p>
<p style="font-size:13px;color:#7b8794;margin:0">Väntade du dig inte det här mejlet kan du bortse från det.</p>
</div></body></html>`;
}

// The app's and Supabase Auth's rule (lower_upper_letters_digits_symbols,
// at least 8): an account made by invitation-signup meets the same bar.
const passwordSymbols = "!@#$%^&*()_+-=[]{};'\\:\"|<>?,./`~";
export function passwordProblem(password: string): boolean {
  return password.length < 8 ||
    !/[a-z]/.test(password) ||
    !/[A-Z]/.test(password) ||
    !/[0-9]/.test(password) ||
    !password.split("").some((char) => passwordSymbols.includes(char));
}
