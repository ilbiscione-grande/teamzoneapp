# Bokningshanteraren – veckotider och datumundantag

Veckovisa dispositionstider och datumundantag är införda i WebTools och bokningskontrollen. Befintliga resurser får inga nya tidsbegränsningar automatiskt.

## Beteende

- Resursadministratören väljer hela dygnet eller angivna tider för varje veckodag. Flera tidsintervall per dag stöds.
- Ett datumundantag ersätter hela dagens veckotider. Ett tomt undantag stänger dagen. Särskilda tider kan även öppna en annars stängd dag.
- Tiderna gäller i resursens tidszon och inom eventuell dispositionsperiod. Slutgränsen är exklusiv. Till 00:00 betyder nästa midnatt; nattöppna tider delas mellan två dagar.
- Hela bokningen måste täckas av tillåtna tider. Angränsande intervall kan täcka en sammanhängande bokning; en lucka mellan intervallen gör den otillåten.
- Både väntande och bekräftade framtida bokningar skyddas. En ändring som skulle göra dem ogiltiga avvisas. Administratören behöver först hantera berörda bokningar.
- Äldre klienter som saknar tidsfältet bevarar befintligt schema när resursens övriga uppgifter sparas.

Samma kontroll gäller enskilda bokningar, grupper, serier, förhandskontroller och TeamZone-appens tillgänglighetsanrop. Äldre bokningsanrop och direkta databasinsättningar omfattas också. Serier hoppar över otillåtna tillfällen enligt befintligt beteende.

## Genomförande

Resursens schema sparas som validerad JSON på samma resursrad som dispositionsperioden. Befintlig revisionskontroll och radlås samordnar resursändringar med bokningar. Inga nya publika tabeller eller bredare behörigheter införs.

Migration: `20261228090000_booking_resource_schedule.sql`. Den har installerats atomärt i audit/testprojektet `hgcshgunvooyudvrcpig`. Normaliserad migrationskontrollsumma, MD5: `4559a0555ce1ecb410844902f98c7450`.

Ett första installationsförsök mötte ett migrationsnummer som samtidigt hade använts av en taktikändring. Hela transaktionen rullades tillbaka. Bokningsmigrationen flyttades till nästa lediga nummer och installerades därefter. Den andra ändringen bevarades.

## Verifiering

- Bokningssviten med lokal PostgreSQL-motor passerar: säkerhetskommandon, ägande, perioder och nya schematester.
- Schematesterna täcker tidsgränser, luckor, angränsande intervall, nattöppna tider, stängda datum, extra öppettider, ogiltiga scheman, rättigheter, revisioner, äldre klienter, grupper och serier.
- Sommartidsdagar med 23 respektive 25 timmar samt saknade och upprepade klockslag är testade.
- Tester med separata anslutningar mot PostgreSQL 17.6 passerar. En bokning och en samtidig stängning av tider kan inte båda godtas om de är oförenliga, oavsett vilken transaktion som kommer först.
- Granskningen av ändrade databasfunktioner rapporterar inga fel eller varningar.
- WebTools typkontroll och produktionsbygge passerar. De 12 befintliga klienttesterna för bokningar passerar.
- API-test i audit/test passerar inom en transaktion som rullas tillbaka: skapande, läsning, veckotider, stängda datum, extra tider, skydd för befintliga bokningar, klientkompatibilitet, tillgänglighet, grupper, serier och avbokning.
- Efter testet finns fortfarande 11 resurser och 8 bokningar. Alla 11 resurser behåller obegränsade veckotider utan datumundantag. Ingen tillfällig testorganisation finns kvar.
- Anonyma resursändringar nekas med HTTP 401. Säkerhetsrådgivarens tidigare anmärkningar är oförändrade; ändringen tillför inga nya.
- Inloggad kontroll i Demoklubben IF visar de nya fälten och fungerande tillägg/borttagning av tidsintervall och datumundantag. Vanlig tangentbordsinmatning av tider, midnatt och datum ligger kvar efter andra formulärändringar. Utkastet avbröts; inga verkliga resursuppgifter sparades genom webbläsaren.

## Avgränsningar

Kalendern visar ännu inte stängda tider som skuggade områden. Otillåtna tider markeras vid tillgänglighetskontroll och stoppas vid bokning. Kalenderns befintliga tidsvisning har inte byggts om.

Vid återgång från sommartid använder en tidsgräns i den upprepade timmen det andra klockslaget, enligt PostgreSQL:s tidszonstolkning. Gränssnittet förklarar detta. En tidslucka som helt försvinner vid övergång till sommartid ger ingen bokningsbar tid.

Den här delen omfattar inte resursrelationer, kapacitetsbokning eller full tvåvägssynk med aktiviteter. Dessa återstår i den inkrementella planen.

## Publicering

Slutlig WebTools-publicering: `build-2026-10-30-003`, slutförd. Den bygger på senaste gemensamma publiceringen och bevarar de samtidiga taktikändringarna. Den inloggade slutkontrollen av veckotider och formulärets läsbarhet passerar utan webbläsarfel. Resurslistan är lämnad utan osparade utkast.

Miljö: [TeamZone WebTools audit/test](https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/bokningar). Den vanliga Flutter-publiceringen har inte ersatts i detta steg.
