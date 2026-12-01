# Reseersättning

**Status: byggd 2026-11-30, i produktion 2026-12-01** (migrationen på test och live, commit e32e990, webben driftsatt på app.teamzoneapp.se). IF Eksjö Fotboll har paketet på live. Beslutad av produktägaren samma dag: journalen skickas till klubben, mäts i tid och/eller km, och aktiviteter föreslås från kalendern med en sparad standardresa.

**Paket:** ingår i Styrelse & ekonomi (`module.economy`), se [contracts.md](contracts.md). Utan paketet syns inget och inget kan läsas eller skrivas. När paketet gått ut kan resorna läsas men inte ändras.

## Hur det fungerar

- **Mina resor** (`/trips`): i menyn under *Verktyg* för ledare och klubbfunktionärer, och för alla under *Inställningar*, när klubben har paketet. Gäller den aktiva klubben.
- **Standardresa:** till exempel 30 min och 12 km enkel väg, tur och retur. Ett tryck på en aktivitet lägger till resan med standardresan; ett tryck på raden öppnar resan för ändring först.
- **Dina aktiviteter:** lagets träningar, matcher och möten de senaste 60 dagarna (de lag personen har en aktiv roll i, bara aktiviteter personen kan se) som inte har en resa ännu.
- **Ny resa** för resor utan aktivitet (styrelsemöte, utbildning). Datum högst cirka ett år tillbaka.
- **Skicka till klubben:** välj resor (alla förvalda), se summan med klubbens ersättning, skriv ett valfritt meddelande. Skickade resor är låsta. *Ta tillbaka* fungerar tills klubben har beslutat.
- **Reseersättningar** (`/travel-claims`, menyn under *Administration*): kassören (`economy.approve` eller `economy.manage`) och klubbadministratörer godkänner, avslår (med skäl som personen ser) och markerar utbetalt, flera åt gången. *Kopiera lista* ger godkända inskick som tabbseparerad text för utbetalningen. Ingen beslutar om sitt eget inskick.
- **Klubbens inställningar:** på/av, kr/mil, kr/timme och en instruktion till medlemmarna (`economy.manage` eller klubbadministratör). Beloppet räknas vid inskick och sparas på inskicket; ändrade belopp gäller nya inskick.

## Behörighet och data

- Bara den egna inloggningen (aktiv `person_account_links`) läser och skriver sin journal. Ingen annan, inte vårdnadshavare eller administratörer, skriver åt någon.
- Tabeller: `core.travel_trips`, `core.travel_claims`, `core.travel_defaults`, `core.travel_settings`. Allt nås via `api.*`-funktioner; tabellerna är stängda för `authenticated`.
- Konflikter ger `PT409` (aldrig 40001). Id:n väljs i appen, så en sparning eller ett inskick som skickas igen blir inte dubbelt.
- Spårning (`audit.command_events`): inskick, tillbakatagande, godkännande, avslag och utbetalning.
- När en person raderas (anonymiseras) försvinner öppna resor, standardresan och inskick som är skickade eller avslagna. Godkända och utbetalda inskick med sina resor är bokföring och finns kvar, med mottagarens namn sparat på inskicket.
- Migration `20270501090000_travel_reimbursement.sql`. Tester: `supabase/tests/travel_reimbursement.local.mjs`, `test/travel_reimbursement_test.dart`.

## Kvar

- Aviseringar: till kassören när något skickas in, till personen vid avslag och utbetalning.
- Export som fil (CSV/PDF) och koppling till Ekonomis bokföring.
- Om vårdnadshavare ska kunna föra resor åt barn (nu: nej).
