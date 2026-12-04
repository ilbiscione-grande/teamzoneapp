# Booking Manager – auditrelease 29 oktober 2026

Användaren godkände installation och verifiering i befintlig audit/testmiljö,
med kännedom om att den även används av publika adresser.

## Installerat

- Supabase: TeamzoneApp, `hgcshgunvooyudvrcpig`.
- Migration: `20261225090000_booking_safety_commands`, installerad atomiskt
  tillsammans med exakt versionsregistrering. Ingen annan migration kördes.
- Alla 14 befintliga funktionskroppar som ersattes jämfördes med repositoryts
  förväntade basversion. Tidigare definitioner sparades lokalt före installation.
- WebTools: Firebase App Hosting `teamzoneapp-webtools`, rollout
  `build-2026-10-29-010`, status `SUCCEEDED`.
- WebTools-källpaketet baserades på föregående publicerade rollout `009`.
  Endast sex bokningsfiler lades ovanpå; publicerade övriga ändringar bevarades.
- Flutter byggdes för audit och publicerades till en separat förhandskanal
  `booking-safety`, version `71d0c14ed38bb081`. Appens befintliga huvudpublicering
  ersattes inte. Förhandskanalen gäller till 5 november 2026.

## Efterkontroll

- Åtta befintliga bokningar före och efter verifieringen; inga överlappningar.
- Överlappningsconstraint och båda privata RLS-tabellerna är installerade.
- API-test i den fullständiga auditdatabasen passerade: skapande, säkert
  återförsök, avvisad gammal revision, väntande bokning, administratörens
  godkännande, avbokning, historik, aktivitetsbokning och visning på aktiviteten.
- Testet kördes med `authenticated`-rollen och befintliga auditidentiteter.
  Samtliga teständringar och aviseringar rullades tillbaka. Inga testbokningar,
  testorganisationer, kommandoresultat eller historikposter blev kvar.
- WebTools `/bokningar`, inloggningssidan och `/api/config`: HTTP 200 med
  `nosniff`. Runtimekonfigurationen pekar på rätt auditprojekt.
- Publicerade JavaScript-filer innehåller det nya bokningskommandot.
- Oinloggat anrop mot kommandots verkliga REST-adress avvisas med HTTP 401.
- Publicerad Flutter-förhandsversion har samma SHA-256 som verifierat lokalt bygge:
  `817965f52b099078c26ecf6c248c39ec4a8d3bb752329085292edf5e7c3774f3`.
- Tolv riktade WebTools-tester och typkontroll passerade även mot källpaketet
  som användes för auditutrullningen.

Supabase security advisors visar inga nya varningar från bokningsändringen.
Befintliga varningar kvarstår för [pg_net i public-schemat](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public)
och [avstängt skydd mot läckta lösenord](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection).
RLS utan klientpolicies rapporteras som information för privata tabeller;
direkt klientåtkomst till de nya tabellerna är återkallad.

## Inloggad visuell verifiering

Efter att användaren loggat in kontrollerades organisationens administratörsvy:

- Organisationslistan och den kopplade organisationen laddas.
- Dag- och veckokalender samt filter visas och går att öppna.
- Klick på en framtida ledig tid öppnar rätt resurs och tid i bokningsformuläret.
- Administratören får tillgång till lagval och kommande TeamZone-aktiviteter.
- Vald match fyller i datum, start/slut och rubrik; hemma/borta visas i listan.
- Flera resurser kan väljas och knappen ändras till ”Boka 2 resurser”.
- Mina bokningar och Att godkänna visar korrekta tomlägen för det aktuella kontot.
- Resurslistan, formuläret för ny resurs, organisationsinställningar,
  klubbkoppling och medlemsadministration visas utan upptäckta blockerande fel.
- Inga fel registrerades i webbläsarens konsol under kontrollen.

Alla öppnade formulär avbröts. Inga bokningar, resurser, medlemsroller eller
inställningar sparades under den visuella kontrollen. Skapande, beslut och
avbokning är verifierade genom audit-API-testet ovan; motsvarande sparande via
webbgränssnittet har inte genomförts. Fysisk mobilprovning och
Flutter-förhandsversionens kompletta inloggningsflöde återstår.

## Öppna

- [Bokningshanteraren i audit](https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/bokningar)
- [Flutter-förhandsversion, auditdatabas](https://teamzoneapp-b02a2--booking-safety-5hsymkm1.web.app)

Resursrelationer, dispositionsrätter, ombokning och tvåvägssynk ingick inte i denna release.
