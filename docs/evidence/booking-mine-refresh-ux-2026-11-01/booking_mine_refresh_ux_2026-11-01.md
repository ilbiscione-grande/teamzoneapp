# Uppdatera Mina bokningar utan att tappa urvalet

Datum: 1 november 2026. Befintlig audit/testmiljö för TeamZone WebTools.

## Ändringen

Mina bokningar låg tidigare under en arbetsyta som monterades om efter varje sparad bokningsändring. Därför återställdes sökning, status och period, trots att stängning utan sparande redan bevarade urvalet.

Nu får Mina bokningar en stabil komponentidentitet. Arbetsytans uppdateringssignal hämtar om listans data via en effekt, medan filtertillståndet ligger kvar. Övriga vyers befintliga uppdateringsbeteende är oförändrat.

En ny ”Uppdatera bokningar”-knapp anropar samma hämtningsfunktion. Under hämtning visas en tydlig uppdateringsstatus och extra uppdateringar spärras utan att tangentbordsfokus flyttas. Listans befintliga data ligger kvar tills svaret kommer. Sena svar och svar efter avmontering ignoreras. Nätverksfel kan göras om via befintlig återförsöksknapp.

## Verifiering

- Alla 183 befintliga tester godkända. Ingen ny test som enbart speglar komponentens tillståndshantering lades till.
- Slutbygget godkänt. Publicerad slutversion build-2026-11-01-019, lyckad publicering. HTTP 200 och de nya komponenterna verifierade i auditmiljön.
- Manuellt: sökning ”D-plan”, status Bokade och sju dagars period bevaras efter uppdatering. Listan visar fortsatt en av två resursbokningar.
- En första kontroll fångade att en nativt inaktiverad knapp tappade tangentbordsfokus. Slutversionen spärrar i stället fler aktiveringar med aria-disabled och ett skydd i klickhanteraren. Fokus stannar på Uppdatera bokningar både under och efter hämtningen.
- Öppna bokning med Enter och stängning med Escape lämnar urvalet kvar även efter uppdatering.
- Samma uppdateringskontroll godkänd i responsiv mobilvy, faktisk sidbredd 375 CSS-pixlar, utan horisontell överströmning.
- Bokningsurval och fokus från den manuella kontrollen finns i booking_mine_refresh_browser_2026-11-01.json.

Den manuella kontrollen använder uppdateringsknappen och befintliga bokningar, utan sparad ändring eller avbokning. Automatisk uppdatering efter en verklig sparad ändring granskas i implementationen; den provas inte genom att ändra verksamhetsdata.

## Omfattning

Utgår från build-2026-11-01-017. Endast organization.tsx ändrades. Inga ändringar av API:er, databas, bokningsregler, CSS eller beroenden. Övrig publicerad källa bevarades.
