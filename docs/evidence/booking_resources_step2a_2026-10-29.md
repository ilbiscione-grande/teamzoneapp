# Booking Manager – steg 2a: ägare och dispositionsperiod

## Levererat

- Resurser kan anges som egna eller externt disponerade.
- Externa resurser kräver resursägare och både från- och tilldatum.
- Dispositionsdatum räknas som hela lokala dagar i resursens valda tidszon.
  Samma modell fungerar för sommartidsdygn med 23 eller 25 timmar.
- En period får inte ändras så att en aktiv, ej avslutad bokning hamnar utanför.
- Administrationsformuläret skickar förväntad revision vid ändringar. Gamla
  revisioner avvisas i stället för att skriva över ett senare beslut.
- Bokningsformuläret visar dispositionsperioden. Gruppförhandskontroll,
  återkommande bokningar och appens tillgänglighetslista tar hänsyn till den.
- Ett databasskydd omfattar även äldre boknings-API:er och direkta skrivningar.
- Befintliga resurser lämnas som **Ägande ej angivet** med oförändrat
  bokningsbeteende tills deras faktiska ägande har inventerats. Inga kommunala
  resurser klassas automatiskt som föreningens egendom.

## Verifiering

- Befintliga bokningstester och nya resurstester i PGlite passerar.
- PostgreSQL 17 med flera anslutningar verifierar både bokning före periodändring
  och periodändring före bokning. Ingendera ordningen kan lämna en ogiltig bokning.
- TypeScript, de tolv befintliga riktade WebTools-testerna och produktionsbygge
  passerar. Ändrade PL/pgSQL-funktioner och triggers passerar `plpgsql_check`.
- Supabase säkerhetskontroll i den isolerade testmodellen: inga varningar.
- Migration `20261226090000_booking_resource_ownership` är installerad atomiskt
  i det godkända auditprojektet `hgcshgunvooyudvrcpig`, med exakt versionslogg.
- Funktionerna som ersattes jämfördes med förväntad bas; deras gamla definitioner
  sparades före installation.
- Återställd testtransaktion i den fullständiga auditdatabasen verifierar skapa/läsa
  extern resurs, periodskydd, befintliga bokningar, revisionskontroll,
  tillgänglighet, gruppförhandskontroll och periodändring efter avbokning.
- Audit har fortfarande elva resurser och åtta bokningar. Inga testorganisationer
  eller testresurser blev kvar. De elva befintliga resurserna är oklassificerade.
- WebTools-rollout `build-2026-10-29-012` slutfördes. Källpaketet utgår från
  den senaste publicerade versionen `011` med tre resursfiler uppdaterade;
  övriga samtidiga WebTools-ändringar bevarades.
- Inloggad visuell kontroll passerade: resurslistans övergångsläge, formuläret
  för extern resurs, obligatorisk ägare och båda datumfälten samt tidszon.
  Ändringsformuläret för en befintlig resurs visar ”Ägande ej angivet”.
  Formulären avbröts utan sparande och webbläsarkonsolen saknar registrerade fel.
- Installerad migrations SQL matchar repositoryfilens MD5 efter normalisering
  av radslut: `c6efe5ffeb685d4a15beaa77194bdfb4`.

Auditprojektets tidigare varningar om [pg_net i public](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public)
och [skydd mot läckta lösenord](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection)
är oförändrade; inga nya säkerhetsvarningar tillkom.

## Avgränsning och nästa del

Detta är **första delen av steg 2**, inte hela resursmodellen. Nästa del omfattar
veckovisa öppettider/dispositionstider och undantag. Mängd-/kapacitetsbokning
kommer därefter. Resursrelationer, ombokning och tvåvägssynk ligger i senare steg.

Tidszonen används här för dispositionsdatumen. Kalenderns och bokningsformulärets
klockslag har kvar sin tidigare klientbaserade presentation. Kapacitetsfältet
är fortfarande beskrivande och innebär ännu inte delad kapacitetsbokning.

Inga befintliga resurser ändrades till externa under verifieringen. En ansvarig
administratör behöver ange verklig ägare och dispositionsperiod för respektive
extern resurs.

[Öppna Bokningshanteraren i audit](https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app/bokningar)
