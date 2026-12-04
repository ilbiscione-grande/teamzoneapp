# Detta och följande tillfällen – 30 oktober 2026

Funktionen är genomförd och publicerad i WebTools audit/testmiljö.

## Beteende

- En fristående återkommande bokning kan flyttas från valt tillfälle och framåt i seriens ordning.
- En återkommande aktivitet kan flyttas från valt tillfälle och framåt tillsammans med samtliga kvarvarande resursbokningar. Även berörda aktiviteter utan resursbokningar visas och flyttas.
- Bokningsmarginaler före och efter varje aktivitet behålls. Resurser som kräver godkännande prövas på nytt enligt tidigare regler.
- Tidigare, avslutade, avbokade och arkiverade tillfällen flyttas inte. Ett enskilt tillfälle som tidigare fått en annan tid behåller sin plats i bokningsserien genom en stabil ordningsposition.
- Samma lokala tidsförändring tillämpas i seriens tidszon. Lokal klocktid bevaras över sommar- och vintertidsbyten. Ogiltiga eller tvetydiga tidpunkter som inte motsvarar vald tid avvisas.
- Förhandsvisningen visar samtliga berörda aktiviteter och resursbokningar med gamla och nya tider. Konflikter visas med resurs, datum, tid och anledning. Ingen bekräftelse erbjuds när konflikter finns.
- Servern kontrollerar hela underlaget på nytt vid sparandet. En konflikt eller ändring sedan förhandsvisningen stoppar hela kommandot. Återförsök med samma oförändrade kommando skapar inte dubbla ändringar.

## Installation

- Supabase auditprojekt: `hgcshgunvooyudvrcpig`.
- Migration: `20270103080000_booking_forward_time.sql`.
- Normaliserad migrations-MD5: `365913add4d2aa043ffe906cbf700fe2`.
- WebTools: `build-2026-10-30-017`, SUCCEEDED; produktionsbygget READY.
- Aktuell WebTools-källa från publicering 016 användes som grund, med endast två frontendfiler ersatta. Parallella ändringar för taktiktavlan bevarades. Migrationen placerades efter dess redan installerade migrationer för att undvika versionskollision.
- Ordinarie Flutter-app och den tidigare Flutter-testkanalen har inte publicerats om i detta steg.

## Verifiering

Hela den lokala bokningssviten är godkänd, inklusive tidigare säkerhet, disposition, öppettider, resursträd och synk i båda riktningarna. Nya funktionstester täcker:

- Fristående serier och aktivitetsserier från början och från mitten.
- Stabil serieordning efter en tidigare enstaka tidsändring.
- Oförändrat tidigare tillfälle och oförändrad avbokningshistorik.
- Klocktid över både vårens och höstens tidsomställning samt avvisad saknad vårtimme.
- Bevarade individuella resursmarginaler och förnyat godkännande.
- Hela aktivitetsomfattningen, även tillfällen utan resursbokningar.
- Behörighet till varje berörd aktivitet, inklusive en aktivitet utan resurser.
- Konflikt med en helplan mot delresurs i ett senare tillfälle, utan delvis sparad flytt.
- Gamla förhandsvisningar efter avbokning eller ändring mitt i serien samt idempotenta återförsök.

Fleranslutningstester i isolerad PostgreSQL 17.6 är godkända. Dessa omfattar konkurrerande resursbokning i seriens mitt, två sparningar av samma förhandsvisning, avbokning och samtidig ändring av ett senare aktivitetstillfälle i båda ordningsföljderna. Även tidigare samtidighetstester passerar.

Verkliga API:er mot audits fullständiga datamodell är verifierade före och efter installationen i transaktioner som återställdes helt. Kontroll inkluderar resursmarginaler, lokal tid vid sommartidsbyte, orörd tidigare del av serien, konflikt i mitten, återförsök, revisionshistorik och händelsekö för samtliga berörda aktiviteter samt en gammal förhandsvisning efter ändrad aktivitetstitel.

TypeScript-kontroll och WebTools produktionsbygge är godkända. Publicerade JavaScript-filer innehåller båda serieomfattningarna och konfliktvyn. Anonyma anrop till förhandsvisnings-API:t nekas med HTTP 401. De nya interna läs- och skrivfunktionerna är inte körbara av vanliga klientroller. Säkerhetsrådgivarens resultat är oförändrat jämfört med kontrollen före denna installation.

## Manuell kontroll och städning

En privat, tillfällig organisation för det inloggade kontot skapades för bildkontrollen. Den innehöll en helplan med en delresurs, en serie med tre tillfällen och en separat testbokning som blockerade det andra tillfällets tänkta nya tid. Inga andra personer bjöds in eller fick aviseringar.

Den publicerade vyn visade alla tre tillfällen, den blockerande tiden och knappen ”Förhandsvisa igen” i stället för bekräftelse. När testkonflikten avbokats gav samma förhandsvisning möjlighet att bekräfta. Tidsändringen avbröts utan att sparas. Det verifierades att samtliga serietillfällen fortfarande hade sin ursprungliga tid och revision.

Testorganisation, testresurser, testserie, testbokningar och enbart deras tillfälliga revisionsposter har därefter tagits bort med kontroller av exakta identiteter, namn och innehåll. Den isolerade PostgreSQL-testdatabasen är också borttagen.

Slutkontrollen visar åter samma **11 resurser, 8 bokningar och 256 aktiviteter** som före arbetet, samt 0 fristående bokningsserier. Befintliga riktiga aktiviteter och bokningar har inte ändrats av verifieringen.

## Avgränsning

Detta steg tillför ”detta och följande”. Ett separat val för hela den kommande serien har inte införts. Funktionen flyttar redan skapade, kvarvarande tillfällen; den skapar inte nya tillfällen för bokningar som tidigare hoppats över eller avbokats. Ursprungliga skapandemallar och regler för eventuell framtida nygenerering ändras inte. Plats, plan och underlag i aktivitetens fritext ändras inte automatiskt.

## Bilder från det borttagna testutrymmet

![Konflikt i seriens andra tillfälle](booking_forward_conflict_2026-10-30.jpg)

![Förhandsvisning när testkonflikten är löst](booking_forward_preview_2026-10-30.jpg)
