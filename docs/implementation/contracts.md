# Kontrakt

**Status: byggd 2026-11-30, i produktion 2026-12-01** (migrationen på test och live, commit e32e990, webben driftsatt på app.teamzoneapp.se). IF Eksjö Fotboll har paketet på live. Beslutad av produktägaren samma dag: kontrakt skapas från klubbens mallar och det signerade avtalet laddas upp, styrelse/kassör hanterar alla och personen ser sina egna, och allt ingår i paketet Styrelse & ekonomi.

## Paketet Styrelse & ekonomi

- Paketet är den befintliga nyckeln `module.economy` (`core.club_entitlements`). Det omfattar Ekonomi, Reseersättning och Kontrakt.
- `internal.board_economy_access(club)` ger `write`, `read_only` (efter att paketet gått ut) eller `none`. `internal.require_board_economy(club, edit)` stoppar med `package_missing` eller `package_read_only`.
- `api.get_club_packages(club)` säger appen vad klubben har. Menyn visar *Mina resor*, *Reseersättningar* och *Kontrakt* bara när paketet finns. På Inställningar gäller samma sak för *Mina resor* och *Mina kontrakt* (`ClubPackages`, sparas i fem minuter).
- Efter att paketet gått ut kan allt läsas, men inget ändras.
- Sedan 2026-12-04 (beslutspaket 14, PRD-04, migration `20270514090000_economy_package_in_catalog.sql`) finns paketet i `core.module_catalog` (`scope = 'club'`, stängt, syns inte i lagets Arbetsytor). Även bokföringen (Ekonomi) och Hem-kortet läser nu `club_module_access`: efter avslut kan bokföringen läsas, ändringar stoppas med `package_read_only`, och sidan döljer knapparna. Test: `supabase/tests/economy_package.local.mjs`, `test/economy_package_test.dart`.

## Hur det fungerar

- **Kontrakt** (`/contracts`, menyn under *Administration*) har två flikar:
  - **Kontrakt:** överst siffror för gällande, avtal som löper ut inom 60 dagar, kommande, utkast och signerade avtal som saknar uppladdat dokument. Under dem filter (gällande, löper ut snart, utkast, avslutade, alla), roll (spelare, ledare, övrigt) och sökning.
  - **Mallar:** klubbens mallar med fält som `{klubb}`, `{namn}`, `{roll}`, `{lag}`, `{startdatum}`, `{slutdatum}`, `{ersättning}`, `{villkor}` (förmånerna som punktlista, sedan övriga villkor), `{förmåner}` och `{datum}`. En klubb utan mallar kan lägga till TeamZones förslag (Spelaravtal, Ledaravtal). Klubben ansvarar för innehållet, och det står på sidan. Mallar kan arkiveras.
- **Ett kontrakt** innehåller person (aktiva spelare och ledare), typ, rubrik, lag, roll, period (eller tills vidare), ersättning med period, förmåner, övriga villkor, avtalstext och interna anteckningar.
  - *Fyll i från mall* sätter in uppgifterna i mallens text.
- **Översikt först** (2026-12-02): ett befintligt kontrakt öppnas som en översikt med status, uppgifter, förmånerna som punktlista, övriga villkor, avtalstexten (fälls ut), filer och versionshistorik. Fälten öppnas med *Redigera*. För ett utkast öppnas de direkt. För ett signerat avtal frågar appen först och ber om en anledning (valfri), och en ruta visar att ändringen sparas i historiken. *Avbryt* lämnar allt som det var. Ett nytt kontrakt öppnas i fälten.
- **Förmåner** (2026-12-02): väljs bland förslag för spelare, ledare eller övrigt (fri utrustning, gymkort, reseersättning, tränarutbildning …) eller skrivs in för hand. De visas som en punktlista i översikten och i *Mina kontrakt*. Högst 40, var och en högst 200 tecken. Dubbletter och tomma rader tas bort. Den gamla villkorsrutan finns kvar som *Övriga villkor*.
- **Versionshistorik** (2026-12-02): varje ändring sparas med vem, när, vad (från och till) och anledning. Det gäller skapat, ändrat, signerat, avslutat och tillbaka till utkast. Avtalstexten och de interna anteckningarna visas bara som ändrade, utan innehåll. En trigger på `core.contracts` skriver historiken, så att alla vägar kommer med, även äldre appversioner. Historiken visas för styrelsen, aldrig för personen. Kontrakt från före historiken får en rad för när de skapades.
- **Förläng** (2026-12-02): på ett signerat kontrakt med slutdatum. Det skapar ett utkast för samma person med samma ersättning, förmåner och villkor, från dagen efter slutdatum och lika långt (ett kalenderår blir nästa kalenderår). En avtalstext från en mall töms så att den fylls i igen med de nya datumen, medan en egen text behålls. Utkastet öppnas direkt. Kontrakten länkar till varandra. När förlängningen är signerad påminns man inte längre om att det gamla löper ut.
  - *Skapa PDF* gör en A4-PDF med underskriftsrader (vårdnadshavare för spelare) och sparar den på kontraktet.
  - *Ladda upp signerat avtal* tar en PDF eller bild. Bilagor går också att ladda upp.
- **Status:** utkast → signerat (datum) → avslutat i förtid (datum). Ett signerat kontrakt kan gå tillbaka till utkast, och ett avslutat kan återaktiveras. Bara utkast kan tas bort. Översikten räknar fram kommande, aktivt, löper ut snart och utgånget från datumen.
- **Påminnelser** (2026-12-02): när ett signerat kontrakt kommer inom 60 dagar från slutdatum, och igen inom 14 dagar, får de som hanterar kontrakt (klubbadministratörer, `board.manage`, `economy.manage`) *Kontrakt löper ut* i notislistan och som push. Det blir en avisering per klubb och dag, utan namn: "2 kontrakt löper ut inom 60 dagar, det första om 14 dagar." Länken öppnar Kontrakt med filtret *Löper ut snart*. Ett förlängt kontrakt (nytt slutdatum) påminns igen. Pushen skickas inte om inget kontrakt längre löper ut. Jobbet `contract-expiry-reminder` körs varje dag kl. 06 UTC och tar igen en dag det inte körts.
- **I Ekonomi** (2026-12-02): kortet *Åtaganden enligt kontrakt* visar vad signerade avtal kostar klubben ett kalenderår, med en total, en fördelning på spelare, ledare och övrigt och en rad per månad. Man kan bläddra mellan år. Det visas bara för den som får läsa kontrakten, och aldrig per namn. Inget bokförs.
  - Ett avtal räknas varje månad det gäller, även en del av månaden. Månadsbelopp räknas fullt, årsbelopp delas på 12, säsongsbelopp delas på avtalets månader det året, och engångsbelopp räknas i startmånaden.
  - Ersättning per match går inte att summera och visas för sig ("1 avtal med 500 kr per match räknas inte in").
  - Utkast räknas inte. Ett avslutat avtal räknas till och med avslutsdagen, och ett avtal utan slutdatum löper vidare.
- **Minderåriga** (produktägaren 2026-12-02: minderåriga får ha kontrakt, men en vårdnadshavare skriver under och ser avtalet):
  - Ett kontrakt gäller en minderårig om personen är under 18 år den dag avtalet börjar. Om bara födelseåret är känt räknas den som fyller 18 samma år också, så att appen hellre frågar en gång för mycket. Utan födelsedatum och födelseår är det okänt, och då frågar appen inte.
  - Översikten visar *Minderårig när avtalet börjar*. Där står om en vårdnadshavare har skrivit under, och vilka kopplade vårdnadshavare som ser avtalet. Om ingen vårdnadshavare är kopplad står det också.
  - Innan ett sådant avtal markeras som signerat frågar appen om en vårdnadshavare har skrivit under. Databasen stoppar signeringen annars (`guardian_signature_missing`), även från äldre appversioner. Svaret sparas på kontraktet (`guardian_signed`) och i historiken. Tillbaka till utkast nollställer det.
  - Barnets aktiva vårdnadshavare (`core.guardian_relations`) ser barnets signerade och avslutade kontrakt i *Mina kontrakt* med barnets namn, på samma sätt som barnet ser dem. De ser den skapade PDF:en och det signerade avtalet, men aldrig utkast, interna anteckningar, bilagor eller historik. Det gäller bara så länge barnet säkert är under 18 år. Med bara födelseår slutar det året barnet fyller 18.
- **Exportera** (2026-12-02): i översikten sparas kontrakten som listan visar (filter, roll och sökning) som en fil. Filen kan vara ett kalkylark (CSV med semikolon för svenskt Excel) med person, typ, lag, roll, rubrik, status, datum, ersättning, förmåner, signeringsdatum, om det signerade avtalet är uppladdat, minderårig och vårdnadshavarens underskrift. Det kan också vara en liggande PDF med de viktigaste kolumnerna för möten. Avtalstexten och de interna anteckningarna kommer aldrig med. Exporten görs i appen (`contract_export.dart`), och databasen ändras inte.
- **Mina kontrakt** (`/my-contracts`, under Inställningar): personens egna signerade och avslutade kontrakt med villkor, avtalstext och de skapade och signerade dokumenten. Personen ser aldrig utkast, interna anteckningar eller bilagor.

## Behörighet och data

- Läser: klubbadministratörer (`club.memberships.manage`) och styrelsen (`board.read`, `board.manage`) samt `economy.manage`. Skriver: klubbadministratörer, `board.manage` och `economy.manage`. Ordförande och kassör har detta genom sina mandat.
- Tabeller: `core.contract_templates`, `core.contracts`, `core.contract_files`, `core.contract_reminders` (vilka påminnelser som är köade per kontrakt, gräns och slutdatum). Filerna ligger i den privata bucketen `contract-files`, och RLS på `storage.objects` kontrollerar varje fil. Uppladdningen följer samma mönster som aktivitetsfilerna: reservera, ladda upp och slutför (storleken kontrolleras). När en fil eller ett utkast tas bort tar appen bort filerna ur lagringen. Fram till `20270505090000_contract_files_storage_delete.sql` (2026-12-02) blev de kvar: lagringen raderar bara objekt som läsregeln visar, och läsregeln krävde filens rad, som redan var borta. Nu får den som får radera objektet också se det.
- Konflikter ger `PT409`. Id:n väljs i appen.
- Spårning (`audit.command_events`): skapat, ändrat efter signering, signerat, avslutat, tillbaka till utkast och borttaget. Innehållet spåras aldrig.
- När en person raderas (anonymiseras) försvinner personens utkast. Signerade och avslutade kontrakt finns kvar som underlag. Avtalstexten innehåller fortfarande namnet.
- Migrationer `20270502090000_contracts.sql` `20270505090000_contract_files_storage_delete.sql` `20270507090000_contract_reminders.sql`, `20270508090000_contract_commitments.sql` , `20270509090000_contract_versions_benefits.sql` och `20270510090000_contract_minors.sql` (paketfunktionerna ligger i `20270501090000_travel_reimbursement.sql`). Tester: `supabase/tests/contracts.local.mjs`, `supabase/tests/contract_reminders.local.mjs`, `supabase/tests/contract_commitments.local.mjs`, `supabase/tests/contract_versions.local.mjs`, `supabase/tests/contract_minors.local.mjs`, `test/contracts_test.dart`. PDF:en görs med paketet `pdf` (3.12.0, nytt beroende).

## Kvar

- Filer utan rad (till exempel när en person raderas) städas bort. Ett städjobb (`20270513090000_storage_file_cleanup.sql` och edge-funktionen `storage-cleanup-worker`, 2026-12-03) tar varje natt kl. 03.30 UTC bort filer i `contract-files` och `travel-receipts` som saknar rad och är äldre än ett dygn. Kört och driftsatt på test och live 2026-12-03.

- Påminnelserna (`20270507090000`) och kostnaderna i Ekonomi (`20270508090000`) är körda på test och live 2026-12-02.
- Översikt, förmåner, versionshistorik och Förläng (`20270509090000`) är körda på test och live 2026-12-02.
- Exporten av översikten är i produktion sedan 2026-12-02.
- Minderåriga (`20270510090000`) är körda på test och live 2026-12-02.
- **Planerad förbättring: e-signering i appen** (produktägaren 2026-12-02: ska komma, men inte nu). Idag skrivs avtalet ut och det signerade avtalet laddas upp. Tanken är att personen (och vårdnadshavare för minderåriga) signerar i appen, till exempel med BankID, och att det signerade dokumentet sparas på kontraktet.
- Hur paketet köps: idag sätts `module.economy` för hand eller via abonnemangsrad. Det finns ingen köpknapp i appen.
