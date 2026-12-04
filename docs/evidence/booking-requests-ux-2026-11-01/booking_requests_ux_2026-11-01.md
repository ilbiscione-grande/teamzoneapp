# Tydligare hantering av väntande förfrågningar

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Ändringen

- ”Att godkänna” visar antal förfrågningar, väntande resursbokningar och serier. En grupp eller serie räknas som en förfrågan.
- Sök på resurs, lag, rubrik, aktivitet, bokare eller anteckning. Filtrera på en bokning, flera resurser eller återkommande serie. Sökning mot en del av en grupp behåller hela beslutet.
- Förfrågningarna sorteras efter första väntande tillfället. Antal träffar, tomt urval och återställning visas tydligt.
- Granskningen visar exakt de väntande resurser och datum som finns i svaret. ”Visa alla som ingår” öppnar varje väntande bokning med datum, tid och eventuell anteckning.
- Beslutstexterna anger att grupp- och seriebeslut gäller de väntande bokningarna. Redan bekräftade bokningar lämnas kvar av dessa beslut.
- Befintliga beslutsanrop och deras revisionskontroller används. Grupper och serier delas inte upp av sökning eller filter.
- Efter lyckat beslut visas ett besked. I hela förfrågningsvyn bevaras sökning och typ medan listan laddas om. Översikten behåller sin befintliga uppdatering.
- Ett misslyckat laddningsförsök kan göras om direkt i vyn.

## Verifiering

- Produktionsbygget godkänt.
- Alla 170 tester godkända. Fyra nya tester täcker fullständiga väntande grupper/serier, separata identifierare, sökning mot andra gruppmedlemmar samt sortering utan ändring av beslutsunderlag och revisioner.
- Granskningskomponenten har kontrollerats lokalt med tydligt märkta exempeldata för resursgrupp och serie.
- Publicerad version: build-2026-11-01-012, lyckad publicering. HTTP 200 och de nya komponenterna verifierade i auditmiljön.
- Den publicerade tomma kön visar antal, sökfält och typfilter. Sökning och val av återkommande serie kan återställas tillsammans.
- Mobilkontroll vid faktisk sidbredd 375 CSS-pixlar: ingen horisontell överströmning, sökfält och typval har 16 px text.
- Samma granskningskomponent har öppnats med två väntande gruppresurser respektive tre serietillfällen. Alla rader och anteckningar visas, även i mobilstorlek, utan horisontell överströmning.

Det finns inga väntande förfrågningar i den valda testklubben. Godkännande och avslag av verkliga förfrågningar ingår därför inte i den manuella kontrollen. Inga verksamhetsbokningar skapades, ändrades eller avbokades och inga beslut sparades.

Bevarande av sökning efter ett lyckat beslut kontrollerades i implementationen, inte genom ett verkligt beslut. Skärmbilden med granskningsinnehåll använder tydligt märkta lokala exempeldata; den är ingen verklig förfrågan.

## Omfattning

Utgångspunkt: build-2026-11-01-011. Ändrade filer: organization.tsx och workspace.css. Nya filer: booking-requests.ts, request-review.tsx och booking-requests.test.ts. Övrig publicerad källa och beroenden bevarade. Inga schema-, API- eller bokningsregeländringar.
