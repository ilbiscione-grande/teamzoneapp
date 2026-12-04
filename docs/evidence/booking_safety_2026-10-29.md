# Booking Manager: steg 1 – säker bokningsmotor

Uppdatering: ändringen är installerad i audit/test. Se [auditrelease](booking_audit_release_2026-10-29.md) för aktuell driftsättningsstatus; verifieringen nedan beskriver den ursprungliga lokala kontrollen.

## Leverans

Vid samtidig avbokning och godkännande kunde ett äldre beslut återaktivera en
bokning. Statusändringar låser nu alla berörda bokningsrader i samma ordning.
Databasen förbjuder dessutom överlappande aktiva bokningar per resurs, även om
en skrivning går utanför det vanliga API-flödet. Intilliggande tider är tillåtna.

Det nya API:t `api.execute_booking_command` hanterar skapande, beslut och
avbokning av enstaka bokningar, grupper och serier. En nyckel per användare
identifierar kommandot. Samma nyckel och samma underlag återger det ursprungliga
resultatet utan dubbla bokningar, aviseringar eller historikposter. Återanvänd
nyckel med annat underlag avvisas. Dry-run fortsätter använda befintligt API.

Beslut och avbokning skickar förväntade revisioner. För en grupp eller serie
måste hela revisionsvektorn stämma; för en enskild bokning kontrolleras dess
revision. WebTools och Flutter använder det nya kontraktet. Klienterna behåller
kommandonyckeln i minnet efter uteblivet/felaktigt svar så att användaren kan
försöka igen. Nyckeln överlever inte omstart eller omladdning.

Bokningsändringar får historik med före/efter-värden och aktör. Tabellerna är
privata, RLS-aktiverade och utan klienternas direkta tabellbehörigheter.
Organisationsadministratörer kan läsa historik via `api.list_booking_history`.
Historiken börjar när migrationen installeras; äldre händelser återskapas inte.

Administratörer får nu välja aktiva lag i den kopplade klubben. Aktivitetsmål
innehåller ett behörigt lag även om administratören inte själv är lagledare.
Bokning till annan klubb, inställd eller arkiverad aktivitet avvisas. Kravet på
att kunna läsa aktiviteten kvarstår. Övriga bokare behåller sina lagbegränsningar.

## Verifiering

- 12 riktade WebTools-tester passerade; TypeScript-kontroll utan fel.
- Dart-analys av de ändrade tjänsterna, modellerna och kommandohjälparen utan fel.
- Flutter-testet `booking_approvals_sheet_test.dart` passerade.
- Befintlig reducerad databasmodell i PGlite plus nya regressioner passerade:
  idempotens, revisionskonflikter, historik/behörighet, grupper, serier,
  databasskydd mot överlappning och administratörens aktivitetsbokning.
- Separat PostgreSQL 17.6 med flera riktiga anslutningar verifierade konkurrerande
  skapande, avbokning kontra godkännande, samtidig upprepning av samma kommando,
  två beslut mot samma revision samt gruppbokningar i omvänd resursordning.
- Supabase security advisors: inga varningar i den reducerade testdatabasen.
- `plpgsql_check`: inga anmärkningar för de ändrade PL/pgSQL-funktionerna och
  historiktriggern.

Testerna använder en reducerad modell. Fullständig migrationskedja, produktion
och visuell end-to-end-verifiering har inte körts. En bred funktionsgranskning
av testmodellen träffar en äldre pushfunktion vars övriga TeamZone-tabeller inte
ingår i modellen; de ändrade bokningsfunktionerna kontrollerades separat.

## Inför driftsättning

Migrationen skapades med Supabase CLI och placerades efter repositoryts redan
befintliga decembermigrationer:
`20261225090000_booking_safety_commands.sql`.

1. Kontrollera befintliga överlappningar i staging med frågan nedan. Migrationen
   stoppar om befintliga aktiva bokningar överlappar; ingen bokning tas bort
   automatiskt. Tillägget `btree_gist` måste vara tillgängligt.
2. Installera migrationen i staging före de nya klienterna. Äldre RPC:er finns
   kvar för kompatibilitet och har samma låsnings- och databasskydd, men äldre
   klienter skickar inte revisionskontroll eller kommandonycklar.
3. Verifiera inloggning, bokning, godkännande, avbokning och administratörens
   aktivitetsbokning i den fullständiga stagingmiljön före produktionsrelease.

```sql
select a.id booking_a, b.id booking_b, a.resource_id
from core.booking_bookings a
join core.booking_bookings b on b.resource_id = a.resource_id and a.id < b.id
where a.status in ('pending', 'confirmed')
  and b.status in ('pending', 'confirmed')
  and a.starts_at < b.ends_at and b.starts_at < a.ends_at;
```

Ingen migration har applicerats på staging eller produktion. Resursrelationer,
dispositionsrätter, ombokning och tvåvägssynk hör till följande plansteg.

## Köra om samtidighetstestet

Skapa en tom, tillfällig PostgreSQL 17-databas med namnet `booking_safety_test`.
Sätt `BOOKING_TEST_DB_URL` till dess anslutningsadress och eventuell autentisering
via exempelvis `PGPASSWORD`. Kör `python supabase/tests/booking_concurrency.py`.
Testet behöver Node, psql och samma PGlite-installation som det befintliga
`booking_manager.local.mjs`. Det vägrar använda en databas där schemat `core`
redan finns och använder aldrig projektets länkade Supabase-anslutning.
