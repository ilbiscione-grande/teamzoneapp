# Seriegrund och gemensamma ändringar i TeamZone-appen

**Uppföljning:** Den tidigare återstående manuella auditverifieringen är nu genomförd och godkänd med befintliga behörigheter. Se [acceptanstestet](booking_acceptance_2026-10-31.md). Uppgifterna nedan beskriver det föregående implementationssteget.

Aktivitetsvyn är kopplad till den befintliga, verifierade bokningsmotorn. Ändringen är införd i originalprojektet och publicerad på den befintliga [booking-safety-testadressen](https://teamzoneapp-b02a2--booking-safety-5hsymkm1.web.app). Ordinarie produktionspublicering ingår inte.

## Det som är nytt

- Under **Resursbokningar** kan behöriga användare välja **Ändra tid och resurser**. En annan bokad resurs kan väljas som utgångspunkt när aktiviteten har flera grupper eller organisationer.
- Omfattningen är detta tillfälle, detta och följande tillfällen eller hela den kommande aktivitetsserien. Start och slut väljs med appens datum- och tidsväljare. Tiderna visas i enhetens tidszon; servern bevarar seriens lokala tidszon och resursers individuella tidsmarginaler.
- Förhandsvisningen visar aktiviteter, gamla och nya tider, resurser som läggs till eller avbokas, godkännandekrav, manuella undantag och konflikter. En aktiv seriegrund visas med de ännu inte skapade tillfällenas datum och framtida resurser.
- **Bekräfta tid och resurser** visas endast efter en konfliktfri förhandsvisning med en faktisk ändring. Alla ändringar sparas tillsammans. Ändrade val gör förhandsvisningen inaktuell; kända samtidiga ändringar kräver en ny granskning.
- Seriegrunden visar aktiv/pausad automatik, slutdatum, skapade, väntande och blockerade tillfällen samt blockeringsorsaker. Den kan pausas, återupptas och göra ett uttryckligt återförsök med blockerade tillfällen. Status kan uppdateras från aktiviteten.
- När en seriegrund finns begränsas det äldre aktivitetsformuläret till ett tillfälle och hänvisar till den gemensamma åtgärden för serieändringar. Serverns tidigare skydd gäller även om statusläsningen misslyckas.
- Efter sparning hämtas både aktivitetsinformationen och resursbokningarna på nytt. Funktionerna visas i en hanterande lagkontext; servern kontrollerar all behörighet på nytt.

Den befintliga kommandofunktionen används för säkra återförsök. Vid ett osäkert svar behålls samma granskade underlag och kommandonyckel, så att ett lyckat första försök inte ger dubbla ändringar.

## Verifiering

| Kontroll | Resultat |
| --- | --- |
| Befintliga aktivitets-, bokningsstatus- och synkfelstester tillsammans med de första nya komponenttesterna | 53 testfall godkända |
| Nya komponent- och RPC-tester, inklusive mobil layout vid 390 × 844 | 7 testfall godkända |
| Riktiga aktivitetsvyn visar serieverktygen och det äldre formuläret begränsar serien korrekt | 2 integrationstester godkända |
| Konflikter kan inte bekräftas; ändrade val tar bort godkänd förhandsvisning | Godkänd |
| Inaktuell revision kräver ny granskning; uteblivet svar behåller samma underlag | Godkänd |
| RPC-adapter använder api-schemat, organisationen från serverunderlaget och exakt förhandsvisning | Godkänd |
| RPC-återförsök använder samma kommandonyckel | Godkänd |
| Paus, återupptagning och återförsök använder aktuell revision och uppdaterar föräldravyn | Godkänd |
| Kodanalys av alla berörda app- och testfiler | Utan anmärkningar |
| Produktionsbygge av Flutter-webbappen | Godkänt |
| Publicerad testfil jämförd med lokalt byggd fil | Exakt SHA-256-matchning |
| Befintlig inloggad testapp efter publicering | Öppnas korrekt |
| Visuell kontroll av nya komponenter med syntetiska lokala data | Godkänd |

Testurvalen överlappar. Ingen fullständig omkörning av alla projektets tester påstås här.

Publicerad Hosting-version: `a0a172c044b17b1a`. Testkanalen löper ut den 7 november 2026. Detaljer och byggfingeravtryck finns i [byggverifieringen](booking_app_series_preview_build_2026-10-31.json). Supabase-adaptern använder befintliga RPC-anrop enligt [Dart-dokumentationen](https://supabase.com/docs/reference/dart/rpc); inga SDK-uppgraderingar, nya tabeller eller behörighetsändringar behövdes.

## Visuell kontroll

Bilderna visar de riktiga nya Flutter-komponenterna i en lokal testvy med syntetiska data. De är inte dokumentation av sparade bokningar i auditdatabasen.

![Seriegrund, blockeringsorsak och paus i den lokala kontrollen](booking_app_series_status_2026-10-31.jpg)

![Gemensam förhandsvisning med framtida tillfällen](booking_app_series_preview_2026-10-31.jpg)

## Omfattning och begränsningar

Seriegrundens skapande och konfigurering av återkomstregler görs fortsatt i WebTools. Appen hanterar dess status och de gemensamma ändringarna. Verktygen utgår från en kopplad resursbokning; aktiviteter som helt saknar bokningskoppling använder fortfarande det befintliga aktivitetsflödet. En gemensam ändring kräver ett aktivt framtida bokningsankare. Arkiverade och enbart delade läskontexter får inte hanteringsverktygen.

Automatisk säkerhetsgranskning avslog dels en kontrollfråga om profilnamn, dels skapandet av en separat testklubb med kontoanknytning och testbehörigheter i den delade auditdatabasen. Dessa åtgärder genomfördes inte och kringgicks inte. Därför gjordes ingen ny fullständig manuell sparning av en testserie mot auditdatabasen i detta steg. I stället verifierades appen genom komponent- och integrationstester, en verklig HTTP/RPC-adapter mot en lokal testserver, visuell kontroll med syntetiska data och kontroll av den publicerade appen. Den befintliga servermotorn är oförändrad och verifierades i föregående steg.

## Leverans och dataläge

Tio avgränsade app- och testfiler har synkroniserats till `C:/Dev/TeamzoneApp` efter kontroll att originalfilerna inte ändrats samtidigt. Pågående övrigt arbete har bevarats. Ingen commit eller pull request har skapats.

Databasens slutkontroll visar samma utgångsläge: **11 resurser, 8 bokningar, 256 aktiviteter, 0 framtidsplaner och 0 framtida tillfällen**. Den avvisade testfixturen skapades aldrig. Den lokala visuella testservern avslutas efter kontrollen. Den inloggade appfliken lämnas på den befintliga testadressen.
