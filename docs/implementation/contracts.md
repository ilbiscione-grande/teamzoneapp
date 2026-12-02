# Kontrakt

**Status: byggd 2026-11-30, i produktion 2026-12-01** (migrationen på test och live, commit e32e990, webben driftsatt på app.teamzoneapp.se). IF Eksjö Fotboll har paketet på live. Beslutad av produktägaren samma dag: kontrakt skapas från klubbens mallar och det signerade avtalet laddas upp, styrelse/kassör hanterar alla och personen ser sina egna, och allt ingår i paketet Styrelse & ekonomi.

## Paketet Styrelse & ekonomi

- Paketet är den befintliga nyckeln `module.economy` (`core.club_entitlements`). Det omfattar Ekonomi, Reseersättning och Kontrakt.
- `internal.board_economy_access(club)` ger `write`, `read_only` (efter att paketet gått ut) eller `none`. `internal.require_board_economy(club, edit)` stoppar med `package_missing` eller `package_read_only`.
- `api.get_club_packages(club)` säger appen vad klubben har. Menyn visar *Mina resor*, *Reseersättningar* och *Kontrakt* bara när paketet finns. På Inställningar gäller samma sak för *Mina resor* och *Mina kontrakt* (`ClubPackages`, sparas i fem minuter).
- Efter att paketet gått ut kan allt läsas, men inget ändras.

## Hur det fungerar

- **Kontrakt** (`/contracts`, menyn under *Administration*) har två flikar:
  - **Kontrakt:** överst siffror för gällande, avtal som löper ut inom 60 dagar, kommande, utkast och signerade avtal som saknar uppladdat dokument. Under dem filter (gällande, löper ut snart, utkast, avslutade, alla), roll (spelare, ledare, övrigt) och sökning.
  - **Mallar:** klubbens mallar med fält som `{klubb}`, `{namn}`, `{roll}`, `{lag}`, `{startdatum}`, `{slutdatum}`, `{ersättning}`, `{villkor}` och `{datum}`. En klubb utan mallar kan lägga till TeamZones förslag (Spelaravtal, Ledaravtal). Klubben ansvarar för innehållet, och det står på sidan. Mallar kan arkiveras.
- **Ett kontrakt** innehåller person (aktiva spelare och ledare), typ, rubrik, lag, roll, period (eller tills vidare), ersättning med period, villkor, avtalstext och interna anteckningar.
  - *Fyll i från mall* sätter in uppgifterna i mallens text.
  - *Skapa PDF* gör en A4-PDF med underskriftsrader (vårdnadshavare för spelare) och sparar den på kontraktet.
  - *Ladda upp signerat avtal* tar en PDF eller bild. Bilagor går också att ladda upp.
- **Status:** utkast → signerat (datum) → avslutat i förtid (datum). Ett signerat kontrakt kan gå tillbaka till utkast, och ett avslutat kan återaktiveras. Bara utkast kan tas bort. Översikten räknar fram kommande, aktivt, löper ut snart och utgånget från datumen.
- **Påminnelser** (2026-12-02): när ett signerat kontrakt kommer inom 60 dagar från slutdatum, och igen inom 14 dagar, får de som hanterar kontrakt (klubbadministratörer, `board.manage`, `economy.manage`) *Kontrakt löper ut* i notislistan och som push. Det blir en avisering per klubb och dag, utan namn: "2 kontrakt löper ut inom 60 dagar, det första om 14 dagar." Länken öppnar Kontrakt med filtret *Löper ut snart*. Ett förlängt kontrakt (nytt slutdatum) påminns igen. Pushen skickas inte om inget kontrakt längre löper ut. Jobbet `contract-expiry-reminder` körs varje dag kl. 06 UTC och tar igen en dag det inte körts.
- **I Ekonomi** (2026-12-02): kortet *Åtaganden enligt kontrakt* visar vad signerade avtal kostar klubben ett kalenderår, med en total, en fördelning på spelare, ledare och övrigt och en rad per månad. Man kan bläddra mellan år. Det visas bara för den som får läsa kontrakten, och aldrig per namn. Inget bokförs.
  - Ett avtal räknas varje månad det gäller, även en del av månaden. Månadsbelopp räknas fullt, årsbelopp delas på 12, säsongsbelopp delas på avtalets månader det året, och engångsbelopp räknas i startmånaden.
  - Ersättning per match går inte att summera och visas för sig ("1 avtal med 500 kr per match räknas inte in").
  - Utkast räknas inte. Ett avslutat avtal räknas till och med avslutsdagen, och ett avtal utan slutdatum löper vidare.
- **Mina kontrakt** (`/my-contracts`, under Inställningar): personens egna signerade och avslutade kontrakt med villkor, avtalstext och de skapade och signerade dokumenten. Personen ser aldrig utkast, interna anteckningar eller bilagor.

## Behörighet och data

- Läser: klubbadministratörer (`club.memberships.manage`) och styrelsen (`board.read`, `board.manage`) samt `economy.manage`. Skriver: klubbadministratörer, `board.manage` och `economy.manage`. Ordförande och kassör har detta genom sina mandat.
- Tabeller: `core.contract_templates`, `core.contracts`, `core.contract_files`, `core.contract_reminders` (vilka påminnelser som är köade per kontrakt, gräns och slutdatum). Filerna ligger i den privata bucketen `contract-files`, och RLS på `storage.objects` kontrollerar varje fil. Uppladdningen följer samma mönster som aktivitetsfilerna: reservera, ladda upp och slutför (storleken kontrolleras). När en fil eller ett utkast tas bort tar appen bort filerna ur lagringen. Fram till `20270505090000_contract_files_storage_delete.sql` (2026-12-02) blev de kvar: lagringen raderar bara objekt som läsregeln visar, och läsregeln krävde filens rad, som redan var borta. Nu får den som får radera objektet också se det.
- Konflikter ger `PT409`. Id:n väljs i appen.
- Spårning (`audit.command_events`): skapat, ändrat efter signering, signerat, avslutat, tillbaka till utkast och borttaget. Innehållet spåras aldrig.
- När en person raderas (anonymiseras) försvinner personens utkast. Signerade och avslutade kontrakt finns kvar som underlag. Avtalstexten innehåller fortfarande namnet.
- Migrationer `20270502090000_contracts.sql` `20270505090000_contract_files_storage_delete.sql` `20270507090000_contract_reminders.sql` och `20270508090000_contract_commitments.sql` (paketfunktionerna ligger i `20270501090000_travel_reimbursement.sql`). Tester: `supabase/tests/contracts.local.mjs`, `supabase/tests/contract_reminders.local.mjs`, `supabase/tests/contract_commitments.local.mjs`, `test/contracts_test.dart`. PDF:en görs med paketet `pdf` (3.12.0, nytt beroende).

## Kvar

- Filer för en person som raderas ligger kvar i lagringen (utkasten försvinner, databasen kan inte ta bort filer).

- Påminnelserna (`20270507090000`) och kostnaderna i Ekonomi (`20270508090000`) är körda på test och live 2026-12-02.
- Export av översikten och *Förläng* (nytt utkast med samma villkor).
- Om vårdnadshavare ska se ett minderårigt barns kontrakt (nu: nej).
- E-signering i appen (nu: utskrift och uppladdning).
- Hur paketet köps: idag sätts `module.economy` för hand eller via abonnemangsrad. Det finns ingen köpknapp i appen.
