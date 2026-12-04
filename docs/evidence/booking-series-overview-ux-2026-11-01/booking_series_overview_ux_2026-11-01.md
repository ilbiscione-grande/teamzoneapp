# Tydligare översikt för återkommande bokningar

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Förbättringen

- Återkommande bokningar har sökning på rubrik, resurs och datum samt filter för aktiv automatik, pausad automatik och sådant som behöver ses över.
- Summeringar visar aktiva och pausade planer samt planer med blockerade tillfällen, fel eller okänd status. Sådant som behöver ses över visas först.
- Varje plan visar läsbar upprepning, veckodagar, tider, datumintervall, tidszon och resurser. Resursnamn ersätter tekniska identifierare.
- Antal skapade, köade och blockerade tillfällen redovisas separat. Felbesked kan granskas vidare i det befintliga hanteringsflödet.
- Förklaringen skiljer mellan nya framtida tillfällen och bokningar som redan har skapats. Paus stoppar automatiken och avbokar inte befintliga bokningar.
- Hanteringen rullas fram när den öppnas. Sökning, serieurval och andra hanteringsknappar låses tills hanteringen stängs. Stängning återställer valet och lämnar övriga sökfilter kvar.
- Befintlig förhandsvisning och bekräftelse används. Inga spar-, paus-, återupptagnings- eller genereringsanrop ändrades.
- Hämtning har tydlig laddningsstatus, uppdateringsknapp och skydd mot gamla svar. Tomt sökresultat skiljs från en tom serieöversikt.

## Verifiering

- Alla 183 tester godkända. Fyra nya tester täcker behov av granskning, kombinerad sökning och statusfilter, bibehållet beslutsunderlag, resursnamn samt läsbar upprepning utan att ändra konfigurationen.
- Slutbygget godkänt. Publicerad version build-2026-11-01-016, lyckad publicering. HTTP 200 och nya komponenter verifierade i auditmiljön.
- Den publicerade vyn visar en tydlig tomstatus och väg till kalenderns planering av framtida tillfällen. Sökfält, val av pausade serier, återställning och uppdatering av listan har kontrollerats.
- Mobilkontroll vid faktisk sidbredd 375 CSS-pixlar: ingen horisontell överströmning. Sökfält och statusval har 16 px text.

## Omfattning

Utgår från build-2026-11-01-015. Fyra filer ändrades eller tillkom: series-plans.tsx, workspace.css, series-overview.ts och series-overview.test.ts. Övrig publicerad källa och beroenden bevarades. Ingen schema-, API- eller bokningsregeländring.

Inga serieplaner eller verksamhetsbokningar sparas, pausas eller ändras under kontrollen. Om klubben saknar en viss planstatus täcks den av testdata. Mobilkontrollen använder responsiv webbläsarvy, inte en fysisk telefon.

Klubben saknar sparade serieplaner. Fyllda seriekort och deras filtrering verifierades därför med tester. Öppning/stängning av en sparad plans hantering och låsningen av serieurval granskades i implementationen, men kunde inte provas mot en befintlig plan i den manuella kontrollen.
