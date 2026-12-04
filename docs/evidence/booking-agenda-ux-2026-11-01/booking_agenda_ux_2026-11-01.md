# Kalender med sökbar veckolista

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Ändringen

- Kalendern har nu valen Dag, Vecka och Lista. Listan visar vald veckas resursbokningar grupperade per dag, med tid, rubrik, resursens hela sökväg, lag/bokare och status i text.
- En rad öppnar den befintliga bokningsdialogen för granskning och ändring. Dag och Vecka används fortsatt för att välja en ledig tid i kalendern.
- Sökning omfattar rubrik, lag, resursens namn och överordnade delar, aktivitet och bokare. Flera sökord kan kombineras.
- Befintliga resurs-, lag-, ägar-, status- och tidsfilter används även i listan. Kalendern tonar ned övriga bokningar; listan visar enbart matchande bokningar och anger tydligt när urvalet är filtrerat.
- Tomma resultat får ett förklarande besked och filtrerade urval kan rensas med en knapp.
- Bokningar över midnatt visas på varje berörd dag. Antalet räknar unika resursbokningar, även om en bokning visas flera dagar.
- Listan anpassas till mobil utan kalenderns breda kolumner. Status framgår av text och kräver inte färgseende.
- Äldre laddningssvar ignoreras när datumintervallet byts snabbt.
- Kalenderns tidigare beräkning av veckonummer rättades till ISO-veckor, även över årsskiften och vecka 53.

## Verifiering

- Produktionsbygget godkänt.
- Alla 166 tester godkända, inklusive fyra nya tester för sökning/behörigt resursurval, kombinerade filter, dygnsgränser/sortering och ISO-veckonummer.
- Publicerad slutversion: build-2026-11-01-011, lyckad publicering. HTTP 200 och listkomponenterna verifierade mot auditmiljön.
- Manuell kontroll: P2012 och D-plan i samma sökning visar rätt bokning. Resursgrupp D-plan visar en resursbokning. Statusfiltret för väntande ger ett tydligt tomt resultat och återställning visar båda bokningarna igen.
- En bokning öppnades från listan och stängdes utan ändring. Plan och omklädningsrum visas som separata resursbokningar för samma aktivitet.
- Slutversionen visar korrekt vecka 45 för 2–8 november 2026.
- Mobilgranskning vid faktisk sidbredd 375 CSS-pixlar: sidan och båda bokningskorten saknar horisontell överströmning. Dator- och mobilskärmbilder finns sparade.

## Avgränsning

Utgår från publicerad build-2026-11-01-009. Fyra filer ändrades eller tillkom: calendar.tsx, workspace.css, booking-agenda.ts och booking-agenda.test.ts. Övriga publicerade ändringar bevarades. Beroenden, API:er, databas och bokningsregler ändrades inte.

Kontrollen skapar, ändrar eller avbokar inga verksamhetsbokningar. Den responsiva webbläsarvyn ersätter inte ett användartest på fysisk telefon.
