# Tydligare Mina bokningar

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Förbättringen

- Mina bokningar visar egna pågående och kommande aktiva resursbokningar under de närmaste 60 dagarna, grupperade per startdatum och sorterade efter tid.
- Sök på resurs, lag, rubrik, aktivitet eller anteckning. Kombinera med bokad/väntande status och period 7, 30 eller 60 dagar.
- Antal bokade och väntande resursbokningar visas för hela 60-dagarsperioden. Träffantalet beskriver det aktuella urvalet.
- Både bekräftad och väntande status skrivs ut på bokningen. Färg är en kompletterande markering.
- ”Öppna bokning” leder till den befintliga kalenderns detaljdialog för granskning, ändring och avbokning. Direkt avbokning från listan ersätts med denna väg.
- Varje resursbokning behåller en egen rad, även när flera resurser gäller samma aktivitet.
- Tomma resultat och återställning är tydliga. Misslyckad hämtning kan göras om.
- Avbokade och nekade bokningar ingår inte i befintligt API-svar och visas inte som historik.

## Verifiering

- Alla 176 tester godkända. Tre nya tester täcker egna/andras och pågående/avslutade bokningar, kombinerad sökning/status samt periodgränser och sortering utan ändring av källdata.
- Slutbygget godkänt. Publicerad version build-2026-11-01-014, lyckad publicering. HTTP 200 och nya komponenter verifierade i auditmiljön.
- Egna två bekräftade resursbokningar visas under torsdag 5 november, med status Bokad och separata rader för plan och omklädningsrum.
- Sökning på ”P2012 D-plan” tillsammans med sju dagars period visar en träff. Väntande status ger ett tydligt tomt resultat, och återställning visar båda bokningarna.
- Öppna D-plan leder till befintlig detaljdialog med rätt datum, 17:30–19:00, P2012, Träning och sammanhörande resurser. Dialogen stängdes utan ändring eller avbokning.
- Mobilkontroll vid faktisk sidbredd 375 CSS-pixlar: ingen horisontell överströmning. Sökfält, status och period har 16 px text.

## Omfattning

Utgår från build-2026-11-01-013. Fyra filer ändrades eller tillkom: organization.tsx, workspace.css, my-bookings.ts och my-bookings.test.ts. Befintliga API:er, beslutsanrop, revisionskontroller, bokningsregler och databas ändrades inte. Övrig publicerad källa och beroenden bevarades.

Kontrollen ändrar eller avbokar inga verksamhetsbokningar. Den manuella kontrollen använder det befintliga inloggade administratörskontots egna bokningar; urval av andras bokningar och pågående bokningar täcks av testdata. Mobilkontrollen använder responsiv webbläsarvy, inte en fysisk telefon.
