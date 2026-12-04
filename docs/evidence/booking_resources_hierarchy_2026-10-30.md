# Bokningshanteraren – resurser i flera nivåer

Resurser kan nu delas i underresurser som i sin tur kan delas vidare. Exempel: helplan → halvplan → kvartsplan. Modellen är inte låst till tre nivåer eller två delar per nivå.

## Så fungerar det

- I resursadministrationen väljer administratören **Del av en annan resurs**. Varje resurs har högst en direkt överordnad resurs.
- Skapa exempelvis två halvplaner och välj helplanen som överordnad. Skapa sedan två kvartsplaner och välj den aktuella halvplanen som överordnad.
- En bokning spärrar själva resursen, alla överordnade resurser och alla underordnade resurser. Andra grenar förblir bokningsbara.
- En bokning av Kvartsplan A1 spärrar Halvplan A och Helplanen. Kvartsplan A2 och Halvplan B kan fortfarande bokas samtidigt.
- En bokning av Helplanen spärrar samtliga halvplaner, kvartsplaner och ytterligare delar under den.
- Delresurser följer både sina egna och samtliga överordnade resursers dispositionsperioder, veckotider och datumundantag. Att en överordnad resurs är avstängd för direkt bokning stänger däremot inte automatiskt dess underdelar.
- Cirkelkopplingar, kopplingar till andra organisationer och en resurs som överordnad till sig själv stoppas.
- En ändring av indelningen stoppas om kvarvarande väntande eller bekräftade bokningar skulle krocka eller hamna utanför tillåtna tider. Ändring av en överordnad resurs tidsschema skyddar även bokningar av dess underdelar.
- Äldre klienter som inte skickar någon resursrelation bevarar den befintliga relationen vid sparande.

Resurslistan och bokningsformulärets resursval visar hela resursvägen. Befintliga resurser kopplas inte ihop automatiskt.

## Konfliktskydd

En privat tabell håller varje aktiv boknings anspråk på de yttersta delarna i hierarkin. Ett databasvillkor förbjuder överlappande tidsanspråk på samma del. Den tidigare kontrollen för dubbelbokning av exakt samma resurs finns kvar.

Bokning och strukturändringar samordnas med transaktionslås per organisation. Därmed kan en ny bokning och en samtidig ändring av indelningen inte godtas utifrån oförenliga versioner. Den första versionen prioriterar säkerhet genom att kortvarigt samordna även bokningar i separata grenar; vid betydligt större bokningsvolymer kan låsens omfattning optimeras.

Kontrollen omfattar enskilda bokningar, grupper, serier, tillgänglighetsanrop och äldre bokningsanrop. En grupp får inte innehålla både en resurs och en av dess underdelar. Serier markerar konflikter i förhandskontrollen och hoppar över otillåtna tillfällen enligt befintligt beteende.

## Verifiering

- Hela den lokala bokningssviten passerar, inklusive tidigare säkerhetskommandon, ägande, dispositionsperioder och veckotider.
- Nya tester täcker helplan → halvplan → kvartsplan → ytterligare nivå, separata grenar, avbokning, tillägg av underdelar till redan bokade resurser, omkopplingar, cirklar, åtkomst, revisioner och ärvda tider.
- Konfliktvillkoret har testats separat från den förberedande kontrollen i en lokal testdatabas.
- Tester med separata anslutningar mot PostgreSQL 17.6 passerar för helplan/kvartsplan i båda ordningsföljderna, samtidiga bokningar i separata grenar, omkoppling kontra bokning, samtidiga cirkelkopplingar samt överordnade öppettider kontra underdelsbokning.
- Granskning av berörda databasfunktioner rapporterar inga fel eller varningar.
- WebTools typkontroll och produktionsbygge passerar. De 12 tidigare klienttesterna samt 3 nya tester för resursvägar och tillåtna överordnade val passerar.
- API-test mot audit/test passerar i en transaktion som rullas tillbaka: hel-/halv-/kvartsplaner, separata grenar, avbokning, cirklar, konfliktfyllda omkopplingar, ärvda tider, tillgänglighet och grupper med interna konflikter.
- Efter testet finns fortfarande 11 resurser och 8 bokningar. Alla 11 resurser är fristående. De 2 kvarvarande aktiva bokningarna har korrekta interna anspråk. Ingen testorganisation finns kvar.
- Den interna anspråkstabellen har RLS och saknar klientbehörigheter. Anonyma resursändringar är fortsatt förbjudna. Säkerhetsrådgivarens varningar är oförändrade; tabellen följer avsiktligt samma privata åtkomstmodell som övriga interna bokningstabeller.

## Installation

Migration: `20261229090000_booking_resource_hierarchy.sql`.

Audit/testprojekt: `hgcshgunvooyudvrcpig`. Installationen är atomär. Normaliserad migrationskontrollsumma, MD5: `ef52e3b34f2777e5482bc4f8b148adeb`.

Den senaste gemensamma WebTools-källan användes som grund för publiceringen, så samtidiga taktikändringar bevaras. Den vanliga Flutter-publiceringen ersätts inte av detta steg.

WebTools-publicering: `build-2026-10-30-005`, slutförd med status `SUCCEEDED` och bygge `READY`.

Den inloggade kontrollen i Demoklubben IF passerar: det nya valet av överordnad resurs finns vid skapande och redigering, ett valt värde ligger kvar efter andra formulärändringar och resursen själv saknas bland tillåtna överordnade val. Utseendet har granskats. Inga webbläsarfel registrerades. Samtliga utkast avbröts utan att verkliga resursuppgifter eller relationer sparades.

HTTP-kontrollen av den publicerade klienten visar bokningssidan med status 200, de nya hierarkifälten och felmeddelandena i klientfilerna samt fortsatt nekad anonym resursändring med status 401.

Miljö: [TeamZone WebTools audit/test](https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/bokningar).

## Kvar i planen

Full tvåvägssynk mellan aktiviteter och bokningar återstår. Den här delen inför inte kvantitetsbokning eller resursrelationer med flera överordnade resurser.
