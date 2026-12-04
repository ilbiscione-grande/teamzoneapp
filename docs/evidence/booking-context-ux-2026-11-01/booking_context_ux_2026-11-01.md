# Behåll sammanhanget när en bokning öppnas

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Förbättringen

Tidigare flyttade ”Öppna bokning” från Översikt och Mina bokningar användaren till kalendern. Mina bokningars sökning, status och period försvann när listan avmonterades.

Nu öppnas den befintliga bokningsdialogen ovanpå ursprungsvyn. Att stänga dialogen eller använda Escape lämnar listan och dess urval kvar. Dialogen återanvänds direkt, med samma behörigheter, ändringsflöden, beslutsanrop och revisionskontroller.

När en verklig ändring sparas laddas arbetsytan om enligt det befintliga uppdateringsflödet. Bevarande av sökurval utlovas för stängning utan sparad ändring.

## Verifiering

- Alla 183 befintliga tester godkända. Inga nya tester som enbart speglar denna presentationsändring lades till.
- Slutbygget godkänt efter rättning av en saknad organisationsparameter som typkontrollen fångade. Publicerad version build-2026-11-01-017, lyckad publicering. HTTP 200 och auditmiljön verifierade.
- Från Mina bokningar: sökning ”D-plan”, status Bokade och period sju dagar bevaras när dialogen stängs.
- Bokningen öppnades med Enter. Både Stäng och Escape återför tangentbordsfokus till ”Öppna bokning för D-plan”.
- Från Översikt: stängning lämnar Översikt vald och återför fokus till dess Öppna bokning-knapp.
- Mobil: stängning lämnar Mina bokningar vald med sökningen kvar. Ingen horisontell överströmning vid faktisk sidbredd 375 CSS-pixlar.
- Synliga vyval, filtervärden och fokus från webbläsarkontrollen finns i booking_context_browser_2026-11-01.json.

## Omfattning

Utgår från build-2026-11-01-016. Två filer ändrades: organization.tsx och calendar.tsx. Ingen ändring av formulär, dialoginnehåll, CSS, API:er, databas, bokningsregler eller beroenden. Övrig publicerad källa bevarades.

Inga verksamhetsbokningar sparas, ändras eller avbokas i kontrollen. Mobilkontrollen använder responsiv webbläsarvy, inte en fysisk telefon.
