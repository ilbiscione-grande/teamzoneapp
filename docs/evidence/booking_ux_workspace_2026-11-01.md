# Bokningshanteraren – första UX-etappen

## Förändringar

- Ny startsida med förfrågningar att hantera och kommande bokningar under de närmaste sju dagarna. Bokare ser sina egna bokningar; administratören ser organisationens tillgängliga bokningsuppgifter.
- Upp till tre förfrågningar på startsidan, med länk till hela kön. Återkommande serier och resursgrupper räknas som separata beslut enligt befintliga API-kommandon.
- En förfrågan granskas före beslut. Det framgår om beslutet gäller en bokning, en serie eller en resursgrupp. Dubbelklick under pågående sparning blockeras.
- Bokningar i översikten öppnar det befintliga detaljfönstret på rätt kalenderdatum.
- Navigationen skiljer bokning och planering från administration och fungerar utan horisontellt rullande flikar på mindre skärmar.
- Ny bokning kan startas från alla vyer. Enstaka bokningar och bokningar av flera resurser får en sammanfattning före bekräftelse. Befintlig förhandsgranskning för återkommande bokningar används fortfarande.
- Direktlänkar från TeamZone fortsätter att öppna en förifylld bokningsdialog.

## Omfattning och säkerhet

Sju UI- och testfiler ändrades. Befintliga revisionskontroller, behörigheter, konfliktregler och aktivitetskopplingar används. Ingen databasinstallation eller förändring av verksamhetsdata ingår.

Publiceringspaketet utgår från den senast publicerade WebTools-versionen `build-2026-10-31-012`. Övriga filer i paketet bevarades. Projektfilerna synkroniserades med kontroll mot sparade ursprungshashar.

## Kontroller

- 149 tester i publiceringspaketet godkända, inklusive fyra nya tester för beslutsgruppering, filtrering och ordning i översikten.
- Typkontroll godkänd.
- Optimerat Next.js-releasebygge godkänt med webpack. Den lokala beroendekatalogen återanvändes utan ändrade paketversioner; Turbopack kunde inte följa kataloglänken utanför paketets rot.

## Publicering och manuell kontroll

Slutversion: `build-2026-11-01-002`, rollout `SUCCEEDED`, build `READY`. Första utrullningen `001` följdes av en förenkling av mobilnavigationen. Föregående version före UX-etappen var `build-2026-10-31-012`.

Publicerad i den befintliga auditmiljön på https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/bokningar/6e4c5713-b69b-48ab-afd1-9c09113a9375 . HTTP-kontrollen bekräftade 200, rätt auditmiljö och de nya komponenterna.

Manuellt kontrollerat med befintlig inloggning:

- Startsidan visade de befintliga kommande bokningarna och en tom förfrågningskö.
- Öppna bokning visade rätt resurs, datum, tid och aktivitetskoppling.
- Ny bokning kunde startas, en resurs väljas och sammanfattningen öppnas före bekräftelse.
- Ändra uppgifter behöll valen, och dialogen avbröts utan att en bokning skapades.
- Mobilvyn vid 390 px hade ingen sidledsrullning. Mobilens vyväljare växlade till kalendern och tillbaka.

Ingen verklig förfrågan godkändes eller nekades i den manuella kontrollen eftersom kön var tom. Beslutsgrupperingen täcks av automatiska tester. Befintliga verksamhetsdata lämnades orörda.

## Nästa UX-etapp

Grupperad kalender med bättre resursöversikt, visuell uppdelning av resurser och enklare inställningar för ägande och tillgänglighet. Dessa delar av prototypförslaget är ännu inte införda i denna etapp.
