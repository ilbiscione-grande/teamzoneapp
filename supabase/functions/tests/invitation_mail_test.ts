import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1.0.14";
import {
  appBaseUrl,
  displayName,
  invitationHtml,
  invitationSubject,
  invitationText,
  invitationUrl,
  passwordProblem,
  type InvitationEmail,
} from "../_shared/invitation_mail.ts";

const token = "a".repeat(36) + "b".repeat(36);
const base: InvitationEmail = {
  kind: "targeted",
  clubName: "Eksjö FF",
  teamName: "P2014",
  personName: "Anna Andersson",
  childName: null,
  inviterName: "Thomas",
  expiresAt: "2026-12-18T10:00:00Z",
  link: invitationUrl("https://test.teamzoneapp.se", token),
  code: "K7MX4R",
};

Deno.test("the link opens the right app with the code", () => {
  assertEquals(appBaseUrl("https://hgcshgunvooyudvrcpig.supabase.co"), "https://test.teamzoneapp.se");
  assertEquals(appBaseUrl("https://zfxcblgnemuenaqjkaic.supabase.co"), "https://app.teamzoneapp.se");
  assertEquals(appBaseUrl(undefined), "https://app.teamzoneapp.se");
  assertEquals(invitationUrl("https://app.teamzoneapp.se/", token), `https://app.teamzoneapp.se/invite?token=${token}`);
});

Deno.test("a player invitation names the team, inviter, date and same address", () => {
  assertEquals(invitationSubject(base), "Du är inbjuden till P2014 i TeamZone");
  const text = invitationText(base);
  assertStringIncludes(text, "Thomas har bjudit in dig till P2014 (Eksjö FF) i TeamZone.");
  assertStringIncludes(text, base.link);
  assertStringIncludes(text, "18 december 2026");
  assertStringIncludes(text, "Använd den här e-postadressen");
  // The long code is only in the link; people type the short one.
  assertStringIncludes(text, "K7MX4R");
  assertEquals(text.split(token).length, 2);
  assertStringIncludes(invitationHtml(base), "K7MX4R");
});

Deno.test("a guardian invitation names the child", () => {
  const mail = { ...base, kind: "guardian" as const, childName: "Olle", inviterName: null };
  assertEquals(invitationSubject(mail), "Koppla dig som vårdnadshavare i P2014");
  const text = invitationText(mail);
  assertStringIncludes(text, "En ledare har bjudit in dig som vårdnadshavare för Olle i P2014 (Eksjö FF).");
  assert(!text.includes("Använd den här e-postadressen"));
});

Deno.test("names cannot inject markup or headers", () => {
  const html = invitationHtml({ ...base, personName: "<b>x</b>", teamName: "A\r\nBcc: y" });
  assert(!html.includes("<b>x</b>"));
  assert(!invitationSubject({ ...base, teamName: "A\r\nBcc: y" }).includes("\n"));
  assertEquals(displayName('"Lag" <x>\r\n'), "Lag x");
});

Deno.test("an account from an invitation needs the app's password rule", () => {
  assertEquals(passwordProblem("Abcdef1!"), false);
  assertEquals(passwordProblem("abcdef1!"), true);
  assertEquals(passwordProblem("Abcdefg!"), true);
  assertEquals(passwordProblem("Abcdef12"), true);
  assertEquals(passwordProblem("Ab1!"), true);
});

Deno.test("a reminder says so in the subject", () => {
  assertEquals(
    invitationSubject({ ...base, reminder: true }),
    "Påminnelse: Du är inbjuden till P2014 i TeamZone",
  );
});
