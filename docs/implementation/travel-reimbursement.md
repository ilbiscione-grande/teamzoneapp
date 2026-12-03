# Reseersättning

**Status: byggd 2026-11-30, i produktion 2026-12-01** (migrationen på test och live, commit e32e990, webben driftsatt på app.teamzoneapp.se). IF Eksjö Fotboll har paketet på live. Beslutad av produktägaren samma dag: journalen skickas till klubben, mäts i tid och/eller km, och aktiviteter föreslås från kalendern med en sparad standardresa.

**Paket:** ingår i Styrelse & ekonomi (`module.economy`), se [contracts.md](contracts.md). Utan paketet syns inget och inget kan läsas eller skrivas. När paketet gått ut kan resorna läsas men inte ändras.

## Hur det fungerar

- **Mina resor** (`/trips`): i menyn under *Verktyg* för ledare och klubbfunktionärer, och för alla under *Inställningar*, när klubben har paketet. Gäller den aktiva klubben.
- **Standardresa:** till exempel 30 min och 12 km enkel väg, tur och retur. Ett tryck på en aktivitet lägger till resan med standardresan; ett tryck på raden öppnar resan för ändring först.
- **Dina aktiviteter:** lagets träningar, matcher och möten de senaste 60 dagarna (de lag personen har en aktiv roll i, bara aktiviteter personen kan se) som inte har en resa ännu. Aktiviteter där personen är markerad frånvarande, eller har tackat nej till kallelsen, föreslås inte. Där personen är markerad närvarande står *Närvarande*, och knappen *Lägg till där du var närvarande* lägger till alla med standardresan. En aktivitet i ett annat lag föreslås när personen var närvarande eller tackade ja. **Flera aktiviteter samma dag (t.ex. möte, träning, möte) blir en resa:** ett tryck på en av dem sparar en resa för dagen med alla aktiviteterna i syftet (kopplad till dagens första), knappen för närvaro lägger till en resa per dag, och när dagen har en resa föreslås inte dagens övriga aktiviteter. Behövs en resa till samma dag lägger personen till den själv med *Ny resa*.
- **Ny resa** för resor utan aktivitet (styrelsemöte, utbildning). Datum högst cirka ett år tillbaka.
- **Skicka till klubben:** välj resor (alla förvalda), se summan med klubbens ersättning, skriv ett valfritt meddelande. Skickade resor är låsta. *Ta tillbaka* fungerar tills klubben har beslutat.
- **Reseersättningar** (`/travel-claims`, menyn under *Administration*): kassören (`economy.approve` eller `economy.manage`) och klubbadministratörer godkänner, avslår (med skäl som personen ser) och markerar utbetalt, flera åt gången. *Kopiera lista* ger godkända inskick som tabbseparerad text för utbetalningen. Ingen beslutar om sitt eget inskick.
  - **Bokföring i Ekonomi** (2026-12-02): i inställningarna väljer klubben vilket konto i Ekonomi utbetalningarna ska bokföras på (*Bokför inte* är standard, och då händer inget). När inskick markeras som utbetalda blir varje inskick en post på kontot: utbetalning, kategori *Reseersättning*, inskickets totala belopp för resor och utlägg, och "Reseersättning: namn, period" som text. Posten väntar på att bokföras i Ekonomi, precis som en post som skapats för hand. Kassören bokför den där, och från 10 000 kr krävs två godkännanden först. Varje inskick bokförs en gång (`travel_claim_id` är unik). Inskick på 0 kr bokförs inte. I listan står hur långt posten har kommit (väntar på bokföring, bokförd, återförd). I Ekonomi visar nu alla poster sin text. Migration `20270511090000_travel_ledger.sql`, test `supabase/tests/travel_ledger.local.mjs`.
  - *Exportera* (2026-12-02) sparar inskicken som listan visar som en fil. Det gäller den valda statusen, och man väljer ett år eller alla år när inskicken spänner över flera år. Filen kan vara ett kalkylark (CSV med semikolon för svenskt Excel) med en rad per inskick, en summarad och sedan en rad per resa och utlägg (med kvitto ja/nej), eller en PDF med inskicken och summan. Listan har högst de 300 senaste inskicken per status. Exporten görs i appen (`travel_export.dart`, `core/share/export_file.dart`), och databasen ändras inte.
- **Klubbens inställningar:** på/av, kr/mil, kr/timme och en instruktion till medlemmarna (`economy.manage` eller klubbadministratör). Beloppet räknas vid inskick och sparas på inskicket; ändrade belopp gäller nya inskick.
- **Aviseringar** (steg 2, 2026-12-01), i notislistan och som push:
  - Kassören och klubbadministratörerna får *Reseersättning att godkänna* när någon skickar in. Pushen visar antal resor och belopp, aldrig vem. Ingen får avisering om sitt eget inskick.
  - Personen får en avisering när inskicket godkänns, avslås eller betalas ut.
  - Den 26:e varje månad kl. 16 UTC får den som har resor som inte är inskickade en påminnelse, högst en gång per månad. Det gäller bara när klubben har paketet och har slagit på reseersättning.
  - En push skickas inte om inskicket redan har gått vidare, eller om inga resor är kvar.
- **Utlägg med kvitto** (steg 3, 2026-12-01): parkering, tåg/buss/taxi, bro/trängselskatt, material, mat och annat, under *Utlägg* på Mina resor.
  - Datum, typ, vad det gällde och belopp i kronor med öre (högst 50 000 kr). Kvittot fotas (mobil) eller väljs som bild eller PDF, högst 10 MB. Ett nytt kvitto ersätter det gamla.
  - Utlägg skickas i samma inskick som resorna, eller ensamma. Ett utlägg utan kvitto kan inte skickas (klubbens bokföring behöver underlaget); det står *Kvitto saknas* på raden.
  - Inskicket sparar resornas belopp (hela kronor, som förut) och utläggens summa bredvid; kassören ser totalen och öppnar kvittot. *Kopiera lista* har kolumner för utlägg och total.
  - Månadspåminnelsen och pushen räknar med utläggen ("1 resa · 1 utlägg · 105,50 kr").
- **Avstånd per plats** (steg 4, 2026-12-02): var och en sparar sin egen restid och sträcka till en plats (bortaplan, hall). Platsen är aktivitetens plats i kalendern; namnet jämförs utan skillnad på stora och små bokstäver eller extra mellanslag.
  - Förslagen visar platsen. Ett tryck lägger till resan till platsen i stället för standardresan, även när ingen standardresa finns. Har dagen aktiviteter på flera sparade platser används den längsta resan.
  - När en ny resa görs från en aktivitet på en plats som inte är sparad är *Kom ihåg för <plats>* förvald; resans tid och km sparas då för platsen. En sparad plats fyller i resan.
  - Sparade platser listas under standardresan och kan ändras eller glömmas. Högst 200 per person.

## Behörighet och data

- Bara den egna inloggningen (aktiv `person_account_links`) läser och skriver sin journal. Ingen annan, inte vårdnadshavare eller administratörer, skriver åt någon.
- Tabeller: `core.travel_trips`, `core.travel_expenses`, `core.travel_receipts`, `core.travel_claims`, `core.travel_defaults`, `core.travel_places`, `core.travel_settings`. Allt nås via `api.*`-funktioner; tabellerna är stängda för `authenticated`.
- Konflikter ger `PT409` (aldrig 40001). Id:n väljs i appen, så en sparning eller ett inskick som skickas igen blir inte dubbelt.
- Kvitton ligger i den privata lagringsplatsen `travel-receipts` under `klubb/person/utlägg/kvitto`. Personen läser och laddar upp sina egna; klubbens godkännare (samma som beslutar om inskick) läser kvitton för inskickade utlägg. Ingen annan. Raderas ett utlägg eller ersätts kvittot tar appen bort filen.
- Spårning (`audit.command_events`): inskick, tillbakatagande, godkännande, avslag och utbetalning.
- När en person raderas (anonymiseras) försvinner öppna resor, standardresan, sparade platser och inskick som är skickade eller avslagna. Öppna utlägg försvinner också. Godkända och utbetalda inskick med sina resor och utlägg är bokföring och finns kvar, med mottagarens namn sparat på inskicket.
- Migration `20270501090000_travel_reimbursement.sql`. Steg 2: `20270503090000_travel_notifications.sql`. Steg 3: `20270504090000_travel_expenses.sql`. Steg 4: `20270506090000_travel_places.sql`. Tester: `supabase/tests/travel_reimbursement.local.mjs`, `supabase/tests/travel_notifications.local.mjs`, `supabase/tests/travel_expenses.local.mjs`, `supabase/tests/travel_places.local.mjs`, `test/travel_reimbursement_test.dart`, `test/travel_expenses_test.dart`, `test/travel_places_test.dart`.

## Kvar

- Steg 4 (avstånd per plats) är i produktion sedan 2026-12-02 (migrationen på test och live, webben driftsatt).
- Steg 3 (utlägg med kvitto) är i produktion sedan 2026-12-02 (migrationen på test och live, webben driftsatt).
- Filer utan rad (till exempel när en person raderas) städas bort. Ett städjobb (`20270513090000_storage_file_cleanup.sql` och edge-funktionen `storage-cleanup-worker`, 2026-12-03) tar varje natt kl. 03.30 UTC bort filer i `contract-files` och `travel-receipts` som saknar rad och är äldre än ett dygn. Kört och driftsatt på test och live 2026-12-03.
- Steg 2 (aviseringar, närvaro och en resa per dag) är kört på test och live och driftsatt på webben 2026-12-01.
- Android: en live-APK med steg 2–4 är installerad på produktägarens telefon 2026-12-02 (491434a). Ingen version är publicerad för andra.
- Exporten som fil är i produktion sedan 2026-12-02. Bokföringen i Ekonomi (`20270511090000`) är körd på test och live 2026-12-02.
- Vårdnadshavare för inte resor åt barn: beslutat av produktägaren 2026-12-03 (inte i dagsläget).
