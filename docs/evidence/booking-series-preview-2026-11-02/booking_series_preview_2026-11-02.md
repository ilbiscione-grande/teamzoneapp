# Tydligare förhandsvisning av bokningsserier

Publicerad 2 november 2026 som `build-2026-11-02-002`, publicering SUCCEEDED och bygge READY.

Förhandsvisningen visar nu hur många av seriens tillfällen som kan bokas, tillsammans med vald resurs och omfattning. Den säger uttryckligen att inget har bokats ännu och att tillgängligheten kontrolleras igen vid bekräftelse.

Överhoppade tillfällen visas med datum, årtal, start- och sluttid samt orsak. Serverns befintliga flagga skiljer mellan tider utanför resursens bokningsbara tider/dispositionsperiod och en upptagen resurs eller överlappande plandel. Uppgifterna räcker inte för att ange exakt vilken del som orsakar en krock eller skilja dispositionsdatum från veckotider; förhandsvisningen gör därför inga sådana antaganden.

Alla överhoppade datum går att se i en expanderbar, rullningsbar lista, även när de är fler än åtta. Det finns råd om vilka val som kan ändras och tydlig information när inga tillfällen kan bokas. Serier som kräver godkännande får rätt formulering för godkännandeflödet.

Ändringen gäller presentationen. Inga databasstrukturer, bokningsregler, resurser eller bokningar ändras.

Verifiering: produktionsbygge och typkontroll godkända, samtliga 194 befintliga tester godkända. Separat rendering av den verkliga komponenten kontrollerade antal lediga tillfällen, båda orsakerna, årsskifte, samtliga tillfällen blockerade, godkännande och fler än åtta överhoppade datum.

Den publicerade appen kontrollerades med återkommande ¾-plan på Konstgräset. Sammanfattningen visade 8 av 13 tillfällen och fem överhoppade datum: en krock 2 november 2026 samt fyra datum i januari 2027 utanför bokningsbara tider/dispositionsperiod. Vald omfattning och informationen om att inget sparats var synliga. Testformuläret avbröts; ingen serie skapades.

![Publicerad förhandsvisning, inget sparat](booking_series_preview_2026-11-02.jpg)
