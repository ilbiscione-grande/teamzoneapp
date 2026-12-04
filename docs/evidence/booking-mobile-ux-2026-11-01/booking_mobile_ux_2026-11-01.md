# Enklare bokning och ändring på mobil

Datum: 1 november 2026. Miljö: befintlig audit/testmiljö för TeamZone WebTools.

## Ändringen

- En vanlig bokning börjar med ett enkelt resursval, grupperat efter resurstyp. Resursens hela sökväg och krav på godkännande visas i listan.
- ”Boka fler resurser samtidigt” öppnar det befintliga flervalet. Valda resurser bevaras när vyn öppnas. Återgång till enkelt val erbjuds först när högst en resurs är vald.
- Val av ett ledigt alternativ återgår till det enkla resursvalet.
- Anteckningar öppnas vid behov. Innehållet bevaras även när fältet fälls ihop och visas i bokningssammanfattningen.
- Bokningsuppgifter visas vid öppning och fälls ihop när huvudflödet för ändring öppnas. Uppgifterna går fortfarande att öppna under ändringen.
- Mobilanpassade informationskolumner och fältstorlekar gör längre resursnamn och formulär lättare att läsa.

## Avgränsning

Tre presentationsfiler ändrades: booking-form.tsx, calendar.tsx och workspace.css. Utgångspunkten var den senaste publicerade versionen, build-2026-11-01-008, med övriga ändringar bevarade. Beroenden, API-anrop, bokningsregler och databas ändrades inte.

## Verifiering

- Produktionsbygget godkänt.
- Samtliga 162 befintliga tester godkända.
- Publicerad version: build-2026-11-01-009, lyckad publicering. HTTP 200 och nya komponenter verifierade mot auditmiljön.
- Manuell mobilkontroll vid 375 CSS-pixlars faktisk sidbredd: formulär och ändringsdialog utan horisontell överströmning; alla kontrollerade väljare har 16 px text.
- Enkelt val → flerval bevarar C-plan. Med två resurser valda döljs återgången till enkelt val; efter att den andra avmarkerats går det att återgå och C-plan är kvar.
- P2012 och aktiviteten Träning den 5 november fyller i datum, tid och rubrik. Sammanfattningen bevarar resurs, lag, aktivitet och anteckning trots att anteckningsfältet fällts ihop.
- Vid ”Ändra tid och resurser” fälls bokningsuppgifterna ihop, kan öppnas manuellt och visas åter efter ”Avbryt ändringen”.
- Upptagen D-plan blockerar fortsatt bokning. Ett serverkontrollerat byte till lediga C-plan återgår till enkelt resursval och bevarar lag, aktivitet och tider.

Kontrollen görs utan att skapa, ändra eller avboka verksamhetsbokningar.

Skärmbilder: booking_mobile_resource_2026-11-01.jpg och booking_mobile_change_2026-11-01.jpg. Mobilkontrollen använder webbläsarens responsiva vy, inte en fysisk telefon.
