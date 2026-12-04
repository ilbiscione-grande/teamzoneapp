# Resursbyte för ett enskilt tillfälle

WebTools har nu valet **Byt resurs** i bokningsdetaljerna för framtida, aktiva bokningar. Bytet förhandsvisas och bekräftas innan det sparas.

## Omfattning

- En befintlig bokning byter till en annan aktiv resurs i samma organisation. Samtliga resurstyper kan väljas.
- Bokningens id, tider, bokare, titel, anteckningar, serietillhörighet, tillfällets ordningsnummer, bokningsgrupp och aktivitetskoppling behålls.
- Andra resurser i gruppen och andra tillfällen i serien ändras inte. Seriens grundresurs ändras inte.
- Aktivitetens tider och historik ändras inte av resursbytet. Resursens tidsmarginaler mot aktiviteten behålls. Senare aktivitetsändringar flyttar den nya resursbokningen med den befintliga synken.
- Den nya resursens krav på godkännande gäller. En bokare får väntande status när det krävs; administratör kan bekräfta direkt. Tidigare godkännande överförs inte till den nya resursen.
- Den gamla resursen släpps i samma transaktion som den nya bokas. Misslyckas bytet behålls hela den ursprungliga bokningen.

Behörighet, resursens öppettider/dispositionsperiod, hierarkiska resurskonflikter och aktuella versioner kontrolleras på servern igen vid bekräftelse. Pågående och tidigare bokningar kan inte byta resurs i detta steg. Byte över organisationsgränser och resursbyte för flera serietillfällen ingår inte.

## Genomförande

Ny förhandsvisning: `api.preview_booking_resource(uuid,uuid)`. Sparandet använder det befintliga kommandot `api.execute_booking_command` med `change_booking_resource` och den bekräftade förhandsvisningen. Befintlig mekanism för återförsök utan dubbla ändringar återanvänds.

Aktivitetsseriens lås, aktivitetsraden, organisationens lås och bokningsraden tas i samma ordning som vid aktivitetsflytt. Resursanspråk och bokningshistorik uppdateras av befintliga lagringskontroller. Både den gamla och den nya resursens överordnade resursversioner ingår i förhandsvisningen.

En bokare som berörs av någon annans resursbyte får meddelandet **Bokningen har bytt resurs**. WebTools, TeamZones servergenererade inkorgstexter och pushtexter hanterar den nya meddelandetypen. Ny begäran om godkännande skickas vid behov.

Migration: `20270106090000_booking_resource_swap.sql`, installerad atomiskt i auditprojektet `hgcshgunvooyudvrcpig`. Kontrollerad normaliserad MD5: `bdf8c20be8d3ebfc1db90f755579c80f`.

Den senast publicerade WebTools-källan, build `2026-10-30-021`, användes som underlag. Bara kalenderns inkoppling, den nya resursredigeraren, bokningsfeltexter och WebTools aviseringsrubrik ändrades i webbpaketet. Parallellt arbete bevarades. Ordinarie Flutter-publicering och befintlig Flutter-förhandsversion är oförändrade. Ingen commit eller pull request har skapats.

## Automatiserad verifiering

| Kontroll | Resultat |
| --- | --- |
| Befintlig lokal bokningssvit samt nya resursbytestester | Godkänd |
| Obehörig/utloggad användare, annan organisation och samma resurs nekas | Godkänd |
| Godkännandekrav, beslutsfält, bokaravisering och upprepade anrop | Godkänd |
| Historik och exklusiva resursanspråk, gammal resurs frigörs först vid lyckat byte | Godkänd |
| Krock mot hel-/delplan, egen helplan kan ersättas av egen delplan | Godkänd |
| Externa resursers tider och inaktiva resurser | Godkänd |
| Bara valt serietillfälle ändras; seriens grundresurs och syskontillfällen bevaras | Godkänd |
| Aktivitetskoppling, gruppens övriga resurser och individuella marginaler bevaras | Godkänd |
| Konkurrerande bokning, avbokning och aktivitetsflytt med separata anslutningar i PostgreSQL 17.6 | Godkänd |
| Riktiga aktivitets-/boknings-API:er i audit, återställd testtransaktion före och efter installation | Godkänd |
| Riktig aviserings-outbox och pushtext i återställd testtransaktion; inget utskick | Godkänd |
| WebTools typkontroll och produktionsbygge | Godkänd |
| Anonym förhandsvisning och direkt klientanrop till intern sparfunktion saknar EXECUTE | Godkänd |
| Säkerhetsrådgivare | Inga nya varningskategorier; befintliga pg_net- och lösenordsskyddsvarningar kvarstår |

Fullständiga audit-API-tester kördes inom en återställd transaktion. Tillfälliga meddelanden och outboxposter blev aldrig synliga för utskicksarbetare. Den lokala PostgreSQL-testcontainern är borttagen.

## Publicering och manuell kontroll

WebTools-publicering **build-2026-10-30-022** är **SUCCEEDED**, med build **READY**. Den publicerade webbkontrollen bekräftade den nya förhandsvisningen, sparkommandot och aviseringsrubriken samt att de tidigare serieomfattningarna finns kvar. Anonymt API-anrop nekades med HTTP **401**.

I en privat tillfällig organisation skapades tre söndagsbokningar 8, 15 och 22 november. Från det mittersta tillfället visade ”Byt resurs” både planer och fordon, med godkännandekrav markerat. Ett byte från ursprungsplan till fjärdedelsplan blockerades av en helplansbokning samma tid. Ursprungliga bokningen och samtliga versioner var då oförändrade.

![Blockerat resursbyte behåller originalbokningen](booking_resource_swap_conflict_2026-10-30.jpg)

Efter avbokning av bara testkonflikten visades resursbytet med oförändrade tider 18–19. Bytet bekräftades och sparades i det publicerade gränssnittet.

![Förhandsvisning före bekräftelse](booking_resource_swap_preview_2026-10-30.jpg)

Den återöppnade bokningen visade fjärdedelsplanen, samma tider och samma serie. Databaskontrollen bekräftade att bara mittentillfället fått ny resurs och version 2; första och sista tillfället låg kvar på ursprungsplanen med version 1.

![Sparat byte för ett enda tillfälle i serien](booking_resource_swap_saved_2026-10-30.jpg)

## Städning

Den tillfälliga organisationen med fyra resurser, en serie och fyra bokningar är borttagen efter kontroller av exakta test-id:n och det förväntade resultatet. Den enda testkommandoposten och organisationens testhistorik är också borttagna. Inga meddelanden skapades av webbläsartestet eftersom organisationen var privat och aktören själv ägde bokningarna.

Slutkontrollen gav **11 resurser, 8 bokningar, 256 aktiviteter, 0 fristående bokningsserier och 0 tillfälliga testorganisationer**, samma verksamhetsantal som före testet. Befintliga verksamhetsbokningar och aktiviteter ändrades inte.

Nästa inkrement är att utöka samma resursbyte till **detta och följande** respektive **hela den kommande serien**, med en gemensam förhandsvisning och atomisk konfliktkontroll.
