# Meta-spårning i testmiljön: driftsättning och end-to-end-test

Hör till [meta-conversions.md](meta-conversions.md). Gäller **bara testmiljön**:
- Supabase `hgcshgunvooyudvrcpig`
- Webtools på `teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app`
- datasetet "Teamzone Web - Test" (`2734767356957604`)
- Stripe i testläge

Produktionen (`zfxcblgnemuenaqjkaic`, `webtools.teamzoneapp.se`, datasetet `1165728329270371`) rörs inte.

Inga riktiga kunder, medlemmar eller kort. Bara syntetiska konton, demoklubbens påhittade personer och Stripes testkort.

**Läge 2026-11-29:** A1–A6 och A4b är klara. Anropsgränsen för A4b är driftsatt i test (`meta-conversions` version 7). Metas Dataset Quality API svarar kod 1 ("försök igen") sedan 2026-11-29, så `datasetConfirmed` är `false`, men token är giltig. A6b är klar 2026-11-29: listan med 7 adresser är satt, `meta-conversions` version 9 och Webtools är driftsatta i test, och spårningen är fortfarande av. A7 väntar på ditt ja. **A7 aktiverad 2026-11-29** (META_TRACKING_ENABLED=true i testprojektet, Webtools i test med spårningen på, `meta-conversions` version 12). **Spårningen stängdes av igen samma dag** (servern och Webtools) när felet med nycklarna upptäcktes. Rättelserna är driftsatta i test, och spårningen förblir av tills ägaren säger ja.

### Bara testkonton (tillfällig lista under testperioden)

Testdatabasen har också riktiga medlemmar från IF Eksjö. Under testperioden får därför bara listade syntetiska testkonton och kontrollerade testsessioner ge Meta-händelser. Spärren gäller både pixeln och Conversions API. Utanför produktionen gäller:

| Del | Spärr |
|---|---|
| Listan | Edge-hemligheten `META_TEST_ACCOUNTS` i testprojektet: exakta e-postadresser, inga mönster. Adresserna ligger inte i Git. Sätts med `ops\meta\set-test-accounts.ps1`. **En tom eller saknad lista betyder inget konto alls.** |
| Testsession | Loggar ett listat konto in i en webbläsare får den en signerad token som gäller i 12 timmar (`tz-meta-test-session` i localStorage). Token signeras på servern med en nyckel härledd ur `META_WORKER_TOKEN` och kan inte skapas i webbläsaren. |
| Pixeln (Webtools) | Läses in bara i en testsession, och som inloggad bara för det konto sessionen gäller. Utan session visas ingen banner och ingen `fbevents.js`. `metaTestMode` i `/api/config` gäller allt utom `WEBTOOLS_ENV=production`. Saknas uppgiften räknas det som testläge. |
| ViewContent (anonym) | Servern skickar bara med en giltig testsessionstoken. |
| Samtycke, attribution, registrering, provperiod | Ett konto som inte är listat får `enabled:false`. Ingenting sparas, inte ens valet, och ingenting köas. |
| Betalningar (InitiateCheckout, Subscribe, Purchase) | Köas bara med ett sparat samtycke, och olistade konton får inget. Dessutom avbryter utkorgens arbetare allt till en olistad adress (`cancelled`, `not_test_account`) innan något skickas. |
| Produktionen | Läser aldrig listan och har inga testsessioner. Där gäller de vanliga reglerna. |

Läge 2026-11-29 i testdatabasen: 0 samtycken, 0 attributioner och 0 rader i utkorgen. Inget behöver städas.

**Listan som föreslås:** `+tb1`, `+meta1`, `+meta2`, `+meta3`, `+meta4`, `+minderarig` och `+tranare` (för 18), alla i ägarens testbrevlåda. Ett konto kan listas innan det skapas, så att registreringen kan testas. `+minderarig` listas med avsikt, så att 17 visar att spärren för minderåriga stoppar kontot och inte listan.

Att ta bort ett konto ur listan stoppar det direkt i servern. Dess testsessioner för anonyma ViewContent gäller högst 12 timmar till. För att avsluta dem direkt byter man `META_WORKER_TOKEN` (kör `install-test-secrets.ps1` igen).

### Testkonton och testdata

Plusadresser till ägarens testbrevlåda: plusadresser (`<brevlåda>+<namn>`) levereras till samma inkorg, som i `supabase/seeds/demo_club_logins.sql`.

| Konto | Finns | Används till |
|---|---|---|
| `+support` | Ja, aktiv supportadministratör, inte kopplad till någon klubb | 16: spärren |
| `+tb1` | Ja, Tacticsboard-konto | Serverkontrollerna (rullas tillbaka). Provperioden kan redan vara förbrukad, så det används inte för 5. |
| `+spelare`, `+tranare`, `+lagledare`, `+styrelse`, `+vardnadshavare` | Ja, kopplade till demoklubben | 18: interna funktioner i TeamZone-appen och Webtools |
| `+meta1` | **Skapas av dig, efter A7**, i scenario 4 | 2, 4, 5, 6, 7, 8, 13, 14 |
| `+meta2` | **Skapas av dig, efter A7** (som `+meta1`): registreringen är själva testet | 4b: bekräftelsen i en annan webbläsare, och 15: byte av konto |
| `+meta3` | **Skapas av dig** | 9: årsabonnemang direkt (köp när provperioden har mindre än 48 timmar kvar, eller utan provperiod) |
| `+meta4` | **Skapas av dig** | 10: misslyckad betalning |
| `+minderarig` | **Skapas av dig** | 17: kopplas av `supabase/seeds/meta_e2e_minor.sql` till "Albin Johansson" (syntetisk, född 2015, med vårdnadshavare) i Demoklubben IF |

Demoklubben IF (`demoklubben-if`) har 132 personer, alla `provenance = demo_seed`. Inga riktiga medlemmar används. IF Eksjö finns också i testdatabasen med riktiga uppgifter och rörs inte.

### Testprotokoll: serverkontroller och end-to-end hålls isär

Två olika sorters resultat. En godkänd serverkontroll är **inte** ett genomfört end-to-end-test.

- **Serverkontroll:** `ops/meta/e2e-server-checks.sql` anropar databasfunktionerna direkt med syntetiska konton och påhittade Stripe-id:n, i en transaktion som alltid rullas tillbaka. Ingen webbläsare, ingen pixel, ingen Edge-funktion, ingen Stripe och ingen Meta.
- **Testkontonas adresser finns inte i Git (sedan 2026-11-30).** `e2e-server-checks.sql` och `meta_e2e_minor.sql` läser brevlådan från inställningen `e2e.mailbox`, som anges vid körningen. Kommandot står överst i respektive fil. Utan inställningen stoppar skripten direkt. Prövat i test 2026-11-30: serverkontrollen gick igenom (rullades tillbaka), stoppade som väntat utan inställningen, och uppslaget i `meta_e2e_minor.sql` hittade `+minderarig` med en aktiv koppling.
- **End-to-end:** hela kedjan i testmiljön efter A7: webbläsaren, bannern, pixeln, Edge-funktionen, Stripe i testläge, utkorgen och händelsen i Events Manager.

| # | Serverkontroll (SQL, rullas tillbaka) | End-to-end |
|---|---|---|
| 1 | Godkänd 2026-11-28 | **Godkänd 2026-11-29**: bara `tz_consent` (m=0), ingen `fbevents.js`, inga `_fbp`/`_fbc`, ingen landning, inga anrop till Meta |
| 2 | Godkänd 2026-11-28 | **Webbläsaren godkänd 2026-11-29**: PageView och ViewContent till `2734767356957604` (eid `tz_327be9dc3d084419aa06e15770f31bbb`), `_fbp`, `_fbc` och landningen sparade, och serverns ViewContent anropad. Om servern och pixeln dedupliceras ska kontrolleras i Events Manager. |
| 3 | Ingen (bara webbläsaren) | **Godkänd 2026-11-29**: inga anrop till `/tr` på `/tacticsboard/demo`, `/support/tacticsboard` och `/live` (navigering i appen), och en ny PageView och ViewContent tillbaka på produktsidan. En delad tavla och en enkät är inte prövade. |
| 4 | Godkänd 2026-11-28 | **Godkänd 2026-11-29 i omtestet** (meta2): pixel och server med samma event_id `tz_7e988ca8172042968a4efc977eb43f01`, nyckel per konto, skickad med kvitto, med fbc och fbp sparade. Första försöket (meta1) gav samma id men saknade fbc, och nyckeln var delad mellan konton (rättat i migration 0430). |
| 4b | Ingen | **Godkänd 2026-11-29** (meta5): registrering och provperiod väntade i fliken utan pixel, utan anrop och med 0 rader tills meta5 sa "Ja". Sedan skickades båda med egna id. Att fbp saknades är rättat och verifierat (se "Rättelser efter betalflödena"). |
| 5 | Godkänd 2026-11-28 | **Godkänd 2026-11-29 i omtestet**: tre provperioder (meta2, meta5, meta6) med tre egna event_id, och tre registreringar, alltså sex unika id. Samtidighetstestet gav en rad. Det första försöket var underkänt (delad nyckel), och rättelsen finns i migration 0430. |
| 6 | Godkänd 2026-11-28 | **Godkänd 2026-11-29** (meta1, efter prisrättelsen). Pixelns anrop till `facebook.com/tr` lästes i webbläsaren, och InitiateCheckout gick med `eid` `tz_abe3a2628d7f458dbac5625ff14ee879`, `cd[value]` 39, SEK, `tacticsboard_monthly` och samma fbp som servern. Serverns InitiateCheckout har samma event_id och värde och skickades med kvitto. Checkout visade 39,00 kr. Efter betalningen kom Subscribe `tz_1d44434983b04d16a6599366146a0b9e` och Purchase `tz_f54d40cf490a46d0bfacab1a08ed275e` (`in_1UhDwZ4Skh2WBbLCCshg9F82`), båda på 39 och skickade. Tidigare (meta6) gav serverdelen 79 på grund av det gamla testpriset. Dedupliceringen i Metas gränssnitt är fortfarande öppen. |
| 7 | Godkänd 2026-11-28 | **Godkänd 2026-11-29** (meta6): betalningen under provperioden gav fakturan S7MSACVR-0005 på 0 kr. Den beslutades (15:01 UTC) som `free_invoice`, och det kom ingen Subscribe och ingen Purchase förrän den riktiga betalningen i scenario 8. |
| 8 | Godkänd 2026-11-28 | **Godkänd 2026-11-29** (meta6, ny Checkout efter provperioden): `invoice.paid` på 79 kr gav en Subscribe och en Purchase, båda skickade med kvitto. `order_id` är faktura-id:t. `action_source` är `website`, eftersom det är prenumerationens första faktura (`subscription_create`). `system_generated` gäller förnyelser. Se "Betalflöden". |
| 9 | Ingen | **Godkänd 2026-11-29** (meta2): meta2 sa "Ja" igen (19:03:13 UTC). Provperioden i testdatabasen kortades, och meta2 köpte årsabonnemanget med 4242. Det gav en InitiateCheckout `tz_380a55663438417fb3b516df53373748`, en Subscribe `tz_279e62d8e408488e96a0688745875d07` och en Purchase `tz_a6732758f42a4cc089c5d0292fb44fc1`, med `order_id` `in_1UhDOA4Skh2WBbLCiY1Gxi2W`. Alla gick med `tacticsboard_yearly`, SEK och `website`, och alla skickades med kvitto. Prenumerationen är `active` och årlig. **Värdet är 395**, inte 292,50 eller 390, eftersom testpriset eller kupongen i Stripe skiljer sig från Webtools (öppen punkt). |
| 10 | Ingen | **Godkänd 2026-12-04.** En nekad förnyelse gav grace, kontosidan visade meddelandet, och betalningen med 4242 gav `active` utan Meta-händelser. Se "Scenario 10: kontroll av den misslyckade förnyelsen". Tidigare, **delvis godkänd 2026-11-29:** Nekat kort i Checkout (meta1, `0341`): bara InitiateCheckout `tz_9bcb785bbf9745ad8750a7b9ee94d8e0`, ingen prenumeration, faktura, Subscribe eller Purchase. **En misslyckad förnyelse pågår:** meta1:s prenumeration har kortet 0341 och en provperiod som slutar 2026-11-30 21:40 UTC. Då förnyar Stripe själv (`subscription_cycle`) och misslyckas. Därefter betalar ägaren med 4242, och det ska ge `renewal` och ingen ny konvertering. Test Clocks går inte att använda, eftersom bara nya kunder kan läggas på en testklocka och vår databas inte känner dem. |
| 11 | Godkänd 2026-11-28 | **Godkänd 2026-11-29** (meta6): ägaren skickade om `invoice.paid` för `in_1UhCtw4Skh2WBbLCWBZcFnsl` från Stripe. Efteråt finns fortfarande 1 beslutad faktura och 1 Subscribe och 1 Purchase, och inga nya rader. Samma anrop i en återställd transaktion svarar `already_processed`. Webhooken svarar 200 i båda fallen. |
| 12 | Ingen | **Godkänd 2026-11-29** (meta6): ägaren skickade om `customer.subscription.created` för `sub_1UhCtx4Skh2WBbLC8D6OdQbI` efter `invoice.paid`. Ingen ny rad i `billing_provider_events`, eftersom samma event-id ger `duplicate`. Prenumerationen är oförändrad: `active`, månad, period till 2026-12-29 och `updated_at` från 18:32:43. Det kom inga nya Meta-händelser. |
| 13 | Godkänd 2026-11-28 | **Godkänd 2026-11-29** (meta5, anpassat). Stripe-dashboarden ger ingen betald faktura när provperioden avslutas (se "Betalflöden"). Därför gjordes så här: meta5 sa "Nej tack" som inloggad (18:51:47 UTC), och servern fick marketing = false. Attributionen raderades (1 → 0) och 0 händelser väntade. Provperioden i testdatabasen kortades, och meta5 betalade 79 kr i Checkout (18:59 UTC). Prenumerationen blev `active`, fakturan beslutades en gång och första betalningen registrerades. Men det blev ingen InitiateCheckout, ingen Subscribe och ingen Purchase. meta5 har fortfarande bara CompleteRegistration och StartTrial från före återkallandet. |
| 14 | Godkänd 2026-11-28 (det nyaste valet vinner) | **Godkänd 2026-11-29**: tb1 sa "Ja" i panelen (A), med attributionen sparad, och "Nej" i ägarens webbläsare (B). Efter omladdning tog A över B:s nyare "Nej" (10:19:20 UTC): `_fbp`, `_fbc` och landningen togs bort, och det blev inga pixelanrop. Servern har marketing = false, attributionen är raderad och 0 händelser väntar. Testsessionen var giltig hela tiden. Spärren från `+minderarig` låg kvar på enheten och stoppade även tb1, som avsett. Den togs bort som testförberedelse. |
| 15 | Ingen | **Godkänd 2026-11-29**: tb1 till lagledare (olistat konto, testsessionen borttagen), och i omtestet meta6 till meta2 (frågan ställdes igen, inget ärvt val, ingen pixel före svaret, en PageView per sidvisning). |
| 16 | Godkänd 2026-11-28 | **Godkänd 2026-11-29**: meta3 sa "Ja", och PageView och StartTrial gick från pixeln. Serverns StartTrial skickades med samma event_id (`tz_c3b8cecba1104ff08d058b41a111741b`) och kvitto från Meta. Sedan spärrade `+support` meta3 via `api.support_set_marketing_block` med anledningen "E2E-test av spärren". Status: `blocked`. Det loggades som `support.marketing_blocked` utan e-postadress, och attributionen raderades. Inga händelser väntade. När meta3 loggade in igen satte webbläsaren `tz-marketing-blocked`, och det blev ingen pixel, inga Meta-cookies och ingen banner. |
| 17 | Godkänd 2026-11-28 | **Godkänd 2026-11-29**: `+minderarig` loggade in på en enhet med en besökares "Ja". Servern svarade `blocked`, `tz-marketing-blocked` sattes, `_fbp`, `_fbc` och landningen togs bort, och det blev ingen pixel och inga anrop till Meta. Bara valet sparades: 0 attributioner och 0 händelser. |
| 18 | Ingen | **Godkänd 2026-11-29** (meta4, med samtycke och giltig testsession): `/bokningar`, `/turneringar`, `/tacticsboard/bibliotek` och `/aviseringar` gav ingen `fbq` och inga anrop till Meta. Kontrollen `/konto` laddade pixeln. Live, demo och support är prövade i scenario 3. TeamZone-appen (`lib`, `web`) innehåller ingen Meta-kod. **Inte prövat i webbläsaren:** en delad tavla och en enkät med riktig länk. De täcks av `isTrackedPath`-testerna. |
| 19 | Delvis 2026-11-28: en testbetalning köas aldrig i produktionsläge. Meta nere kräver Edge-funktionen. | **Godkänd 2026-11-29**: simulerad störning med `META_SIMULATE_OUTAGE` (bara i test). StartTrial för meta4 misslyckades två gånger med `network`, låg kvar som `pending` och skickades en gång med samma event_id efter återställningen. Konfigurationen återställdes och kontrollerades. Se "Scenario 19". |
| 20 | Godkänd 2026-11-28 | **Godkänd 2026-11-29**: `internal.invoke_meta_invoice_recovery()` kördes en gång efter scenario 8 och 11, kl. 18:38 UTC. Edge-funktionen svarade 200 `{"seen":2,"saved":2}`, alltså meta6:s fakturor på 0 kr och 79 kr hämtade från Stripe och skickade genom samma databasfunktion. Det blev 0 nya händelser (12 före och efter) och 0 nya fakturabeslut (2 före och efter). Båda var redan beslutade. |
| 21 | Enhetstest i Deno (listan, testsessionen) | **Godkänd 2026-11-29 med spårningen på**: ingen banner, ingen pixel, inga anrop till Meta, ingen testsession, och 0 rader i databasen |

### Statusrapport inför slutgranskningen (2026-11-29, kväll)

| Status | Scenarier |
|---|---|
| **Godkända end-to-end** | 1, 3, 4, 4b, 5, 6, 7, 8, 9, 11, 12, 14, 15, 16, 17, 18, 19, 20, 21 |
| **Godkända med anpassning** | 13: återkallat före betalningen, med provperioden kortad i databasen i stället för "avsluta provperioden" i Stripe, eftersom det inte gav någon betald faktura. 18: en delad tavla och en enkät är bara täckta av enhetstester. |
| **Delvis godkända** | 2: webbläsaren och servern skickar samma id, men Metas deduplicering är inte bekräftad. 10: ett nekat kort i Checkout är godkänt, och en misslyckad förnyelse pågår (Stripe försöker 2026-11-30 21:40 UTC). |
| **Underkända** | Inga kvar. 5 och den delade nyckeln var underkända och är rättade (migration 0430) och omtestade. |
| **Återstår** | 10: verifiera den misslyckade förnyelsen (grace, ingen konvertering) och den senare betalningen (`renewal`, ingen konvertering). Metas deduplicering: kontrollera "Deduplicering av händelser" igen, eller testa från en webbläsare som öppnats via Testhändelser. |

**Öppna punkter, inga markerade som godkända:**
1. Dedupliceringen i Meta är inte verifierad. Senast visade Meta "Vi analyserar fortfarande dina data".
2. Kupongens sluttid i Stripe (31 dec, utan klockslag) mot databasens 1 jan 00:00 svensk tid. Ska kontrolleras på produktionens kupong.
3. Ett fel utanför Meta: inloggningssidan visar "Din e-postadress är bekräftad" när en bekräftelselänk har gått ut (`components/sign-in.tsx:18` läser bara `?konto=bekraftat`). Upptäckt med meta4. **Rättat 2026-11-30, driftsatt i Webtools test samma dag:** en länk som kommer tillbaka med `error`/`error_code` (i adressen eller efter `#`) visar nu att bekräftelselänken inte gick att använda och hur man får en ny. En vanlig bekräftelse visar som förut att adressen är bekräftad. Prövat lokalt mot testbackenden i alla tre fallen, och med enhetstester (`tests/sign-in-link.test.ts`). Före driftsättningen gick alla 356 Webtools-tester igenom, och typkontrollen var ren. Efteråt innehåller den driftsatta inloggningssidan den nya texten och kontrollen av `error_code`. Sidan visades inte i testmiljön, eftersom webbläsaren var inloggad. Kontosidan för meta4 visar "Provperiod (till och med 6 december)" utan år, som den ska.

**Rättat och verifierat den här kvällen:** priserna i test, saknat fbp vid första samtycket, PageView-adressen efter en bekräftelselänk och den säkra störningssimuleringen för scenario 19.

**Testdata att känna till:**
- Provperioderna för meta1, meta2, meta5 och meta6 är kortade i testdatabasen.
- meta4 är bekräftat direkt i databasen.
- meta2, meta5, meta6 och meta1 har testprenumerationer i Stripe. meta1 har kortet 0341 och en provperiod till 30 nov.
- Testets gamla priser är inaktiva i databasen men finns kvar i Stripe.

**Produktionen är orörd.** Det enda som gjordes där var läsningar: prisraderna, läsning med `--read-only`, och Stripe live (ägaren). Inget är committat.

Utöver detta är A4b, en syntetisk testhändelse direkt från Edge-funktionen till testdatasetet, genomförd 2026-11-28 och accepterad av Meta. Den upprepades 2026-11-29 efter A6b med en ny InitiateCheckout, `tz_0f958ab0e0d44ac4aff2b9873dab58d0`, till `2734767356957604` med `TEST44597`. Meta svarade 200 `ok`, och utkorgen var fortfarande tom. **Händelsen syntes inte under Testhändelser.**

**Analys 2026-11-29 (inga nya händelser skickade):**
- `ok:true` betydde bara att Meta svarade med HTTP 2xx. Vår hantering läste aldrig `events_received`, `messages` eller `fbtrace_id`, och svaret sparades inte. Metas fullständiga svar för båda A4b-händelserna går därför inte att ta fram i efterhand.
- **Åtgärdat lokalt, inte driftsatt:** en 2xx räknas som skickad bara om `events_received` är lika med antalet skickade händelser. Annars blir resultatet `meta_no_receipt` eller `meta_not_all_received`. Det gäller också den vanliga utkorgen. Testhändelsen returnerar hela kvittot (`eventsReceived`, `messages`, `fbtraceId`, `eventTime` och `graphApiVersion`). Inget av detta loggas.
- Payloaden är kontrollerad:
  - `test_event_code` ligger på översta nivån bredvid `data`, som Meta anger.
  - Anropet går till `v25.0/2734767356957604/events`.
  - `event_time` är 1795942625, alltså 2026-11-29 08:57:05 UTC, samma tid som anropet.
- **Testkoden är utesluten som orsak:** sidan Testhändelser för "Teamzone Web - Test" (`2734767356957604`) visar fortfarande `TEST44597`, och sidan visar inga mottagna händelser alls. Koden och datasetet stämmer alltså.
- **Möjlig orsak, inte bekräftad:** den syntetiska händelsens användaragent (`TeamZone-E2E-check/1.0`) är ingen webbläsare, och IP-adressen 192.0.2.10 är en dokumentationsadress. Ingen källa säger att Meta filtrerar bort sådana händelser.
- **Kvittot, 2026-11-29 09:03 UTC:** kvittoändringen är driftsatt (`meta-conversions` version 10). En ny syntetisk InitiateCheckout, `tz_7a088f774f5147998128891654b16838`, `event_time` 1795943034, gick till `2734767356957604` med `TEST44597` och `v25.0`. Meta svarade HTTP 200 med `events_received: 1`, inga `messages` och `fbtrace_id` `Abq5SIhft_XuMI06IpYqgTL`. Meta tog alltså emot händelsen. **Trots det syntes den inte under Testhändelser efter tio minuter.**
- **Översikten bekräftar mottagningen:** under Översikt visar "Teamzone Web - Test" händelsen Påbörja betalning (InitiateCheckout) som aktiv, med källan Conversions API, 2 händelser och "senast mottagen för 1 timme sedan". Det motsvarar A4b från 2026-11-28 och den från 08:57 UTC 2026-11-29. Den från 09:03 kan ta upp till 30 minuter innan den räknas, och datumintervallet i skärmbilden slutar dessutom 28 november. Händelserna tas alltså emot och räknas i testdatasetet. Det som återstår är bara varför de inte visas under Testhändelser. Den förberedda Chrome-användaragenten är därför inte använd och är återställd.
- **Löst 2026-11-29:** båda händelserna dök upp under Testhändelser efter en fördröjning: `tz_0f958ab…` (09:57:05 svensk tid) och `tz_7a088f7…` (10:03:54 svensk tid). Båda visas som "Påbörja betalning", med statusen "Behandlad", "Server" och "Manuell konfigurering", med testkoden `TEST44597`. **A4b är därmed bekräftad i Events Manager.** Felet var alltså en fördröjning i Metas visning, inte i vår kedja. Kod 1 från Dataset Quality API påverkade inte mottagningen.
- **Dataset Quality API, kod 1:** ett allmänt fel för den läsningen. Det hindrar inte mottagningen av händelser, men det kan tyda på något i datasetet eller behörigheten. Det är inte bekräftat. Den prövar token och dataset, inte något av scenarierna.

### Vad som är automatiserat

| Del | Hur | Vem |
|---|---|---|
| Serverlogiken för 1, 2, 4–8, 11, 13, 14, 16, 17, 19 och 20 | `ops/meta/e2e-server-checks.sql`: körs mot testdatabasen i en transaktion som alltid rullas tillbaka. Inget sparas, utkorgen ser inget och inget når Meta. Ett fel stoppar med "E2E FAILED …". **Körd 2026-11-28: allt godkänt, ingenting sparat** (bevisat med ett avsiktligt fel sist och att räknarna är oförändrade). Detta är serverkontroller, inte end-to-end, se protokollet ovan. | Jag, när som helst |
| Webbläsaren: 1, 2, 3, 14 och 15 | Jag styr webbläsarpanelen mot testadressen och läser nätverket (`/tr` med `id=2734767356957604`) och cookies | Jag, efter A7. Du loggar in där inloggning behövs. |
| Utkorgen och samtycket efter varje steg | Läsfrågorna i C | Jag |
| Registrering och bekräftelse (4, 4b) | Mejlet måste öppnas | Du |
| Stripe Checkout (6–10) | Stripes publicerade testkort i testläget. Jag kan fylla i dem i webbläsarpanelen om du vill, annars gör du det. | Du eller jag |
| "End trial now" och "Resend" i Stripe (8, 11, 12) | Stripes dashboard i testläge | Du |
| Händelserna i Events Manager | Testa händelser i "Teamzone Web - Test" | Du |

## A. Driftsättning i test (väntar på ditt godkännande)

Ordningen är vald så att spårningen är av tills allt är på plats och kontrollerat.

| Steg | Vem | Vad | Kontroll |
|---|---|---|---|
| A1 | Du | Kör `ops\meta\install-test-secrets.ps1` (se nedan) | "Token is valid" (eller inget kod 190-fel) och "Done". Med en token bara för Conversions API står det att datasetet inte kan bekräftas utan en händelse. Det är väntat. |
| A2 | Jag, efter ditt ja | Kör migrationerna `20270428090000` och `20270429090000` i testprojektet och loggar dem i `schema_migrations` | Funktionerna och tabellerna finns, `authenticated` når inte utkorgen, cron-jobben finns |
| A3 | Jag, efter ditt ja | Driftsätter `meta-conversions`, `stripe-webhook` och `tacticsboard-billing` i testprojektet | Fel origin ger 403, fel arbetartoken 401, och `view_content` svarar `enabled:false` |
| A4 | Jag | `select internal.invoke_meta_dataset_check();` och läser svaret i `net._http_response` | `tokenValid: true`, `trackingEnabled: false`. `datasetConfirmed` är `true` bara med läsrätt (Dataset Quality API), annars `false` med koder som `meta_100_33`. Ingen händelse skickas, och token visas inte. |
| A4b | Jag, bara efter ditt ja | **En** testhändelse till testdatasetet: InitiateCheckout från ett syntetiskt testkonto med testkoden `TEST44597`, med spårningen på bara i testprojektet | Händelsen syns under Testa händelser i "Teamzone Web - Test". Det bekräftar token och dataset. Inget skickas till produktionsdatasetet (spärren). |
| A5 | Jag, efter ditt ja | Driftsätter Webtools i test (testdatasetets id, spårningen av) | `/api/config` ger `metaPixelId: null` och ingen banner |
| A6 | Du | Lägger till `invoice.paid` på Stripe-webhooken i **testläge** (Workbench → Webhooks → endpointen som pekar på `stripe-webhook`) | Händelsen syns i endpointens lista |
| A4c | Jag, efter ditt ja (fått 2026-11-29) | Driftsätter anropsgränsen för A4b (högst 3 testhändelser per minut och instans) | **Klart 2026-11-29**: `meta-conversions` version 7, fel arbetartoken ger 401. Ingen händelse skickades. |
| A6b | Jag, efter ditt ja (fått 2026-11-29). **Klart 2026-11-29**, se "Kontroll av A6b" | Du kör `ops\meta\set-test-accounts.ps1 -Addresses …` med listan ovan, eller ger mig ja att köra det. Jag driftsätter `meta-conversions` och Webtools i test med listan (spårningen fortfarande av). | Olistat konto: `test_session` ger `null` och `context` ger `enabled:false`. Listat konto: en token. `/api/config` ger `metaTestMode: true`. **Måste vara klart före A7.** |
| **A7** | **Jag, bara efter ditt uttryckliga ja till aktivering** | Sätter `META_TRACKING_ENABLED=true` i testprojektet och i `webtools/apphosting.yaml`, och driftsätter Webtools i test igen | `/api/config` ger `metaPixelId: "2734767356957604"`, och bannern visas på produktsidan |

**Avstängning när som helst:** `META_TRACKING_ENABLED=false` i testprojektet stänger av Conversions API direkt. Webtools behöver en ny driftsättning för att ta bort pixeln.

### Installera token (A1)

Från repots rot, i PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File ops\meta\install-test-secrets.ps1
```

Vad skriptet gör:
- Det vägrar köra om repot inte är länkat till testprojektet.
- Det frågar efter token dolt, så att token inte hamnar i skalets historik.
- Det kontrollerar token med läsanrop, utan händelser:
  1. `/me`. Kod 190 betyder ogiltig token, och då avbryts skriptet.
  2. `dataset_quality` för testdatasetet.
  3. Testdatasetet självt.
  
  Kan datasetet inte bekräftas, vilket är normalt för en token bara för Conversions API, frågar skriptet om token ändå ska sparas (`ja`/`nej`). Produktionsdatasetet anropas aldrig, och hjälpfunktionen vägrar det.
- Metas fel visas med status, meddelande, typ, kod, underkod och `fbtrace_id`, utan token eller känsliga parametrar (`ops/meta/meta-helpers.ps1`).
- Det skapar en slumpad arbetartoken och lägger in `META_ACCESS_TOKEN` och `META_WORKER_TOKEN` som Edge-hemligheter och `meta_worker_token` i Vault. Det sker via tillfälliga filer i `%TEMP%` som tas bort direkt.
- Det skriver aldrig ut någon hemlighet och rör inte `META_TRACKING_ENABLED`.

Klistra aldrig in token här i chatten, i en fil i repot eller på kommandoraden.

### Kontroll av A6b (2026-11-29)

| Krav | Kontrollerat | Hur |
|---|---|---|
| Spårningen är av | Ja, i drift | `check_dataset` ger `trackingEnabled: false`. `/api/config` ger `metaPixelId: null` och `metaTestMode: true`. Produktsidan läser inte in `fbevents.js`, gör inga anrop till Meta, sätter inga cookies och visar ingen banner. |
| En tom eller saknad lista stoppar allt | Enhetstest | Deno: `testAccounts` utan lista ger en tom mängd, och `accountAllowed` nekar då alla. Inte prövat i drift, eftersom listan då hade behövt tas bort. |
| En testsession återanvänds inte vid byte av konto | **Servern i drift 2026-11-29.** Webbläsarens borttagning av sessionen prövas först efter A7. | Samma flik: som `+tb1` gav `test_session` en signerad token för just tb1, som gäller i 12 timmar. Efter bytet till `+lagledare` gav `test_session` `null`, `context` gav `enabled:false` och `registration` gav `enabled:false`. En token i en inloggad begäran avvisas med 400 (`invalid_request`). Fortfarande 0 samtycken, 0 attributioner och 0 rader i utkorgen, och inga anrop till Meta. Servern prövar varje inloggad begäran mot det inloggade kontots egen adress, inte mot sessionen. Webbläsaren laddar pixeln bara för sessionens konto och tar bort sessionen när ett olistat konto loggar in. |
| Kopplingen för scenario 17 | **Klar 2026-11-29** | `meta_e2e_minor.sql` kopplade `+minderarig` till "Albin Johansson" (syntetisk, född 2015). `marketing_known_minor` ger `true`. |
| Spärren för minderåriga går före listan, även för pixeln | Serverkontroll 17 (SQL). Pixeln i kod och tester. I drift efter A7 (scenario 17). | Listan ger bara tillträde till de vanliga reglerna, och servern svarar `blocked`. Som inloggad startar pixeln nu först efter serverns svar för kontot. Tidigare kunde ett första "Ja" hinna ge en PageView innan `blocked` kom. Vid registrering och provperiod laddas pixeln först när servern har köat händelsen. |
| Ett återkallat samtycke gäller även med en giltig testsession | Serverkontroll 13 och 14 (SQL). Webbläsaren i kod. | Testsessionen ger inget samtycke. "Nej" stänger av pixeln, och servern kräver ett giltigt samtycke för allt som köas. |
| meta1 och meta2 kan registreras innan de finns | Enhetstest. I drift i scenario 4 och 4b. | Listan består av e-postadresser. En registrering innan testsessionen har svarat väntar i fliken och skickas efter svaret. |
| Inga riktiga medlemsuppgifter kan nå Meta | Ja, i drift och i kod | 0 samtycken, 0 attributioner och 0 rader i utkorgen. Ett olistat konto får inget sparat. Utkorgens arbetare avbryter allt till en olistad adress, och en anonym ViewContent kräver en signerad testsession: en förfalskad token gav `enabled:false`. |

Tester: Deno 75/75 och Webtools 347/347. `e2e-server-checks.sql` är godkänd igen 2026-11-29, och allt rullades tillbaka.

### Fynd i end-to-end-testet 2026-11-29

| Fynd | Allvar | Läge |
|---|---|---|
| **CompleteRegistration och StartTrial räknades en gång totalt, inte en gång per konto.** Nycklarna var `registration` och `trial` utan konto, och utkorgen är unik på `(event_name, dedupe_key)`. Konto två och senare fick tillbaka det första kontots event_id: meta1:s pixel skickade StartTrial med meta3:s id `tz_c3b8cecb…`, och meta1 fick ingen egen serverhändelse. | **Hög.** Hade räknat fel i produktionen. | Rättat lokalt i `20270430090000_meta_event_keys_per_account.sql`: nycklarna blir `registration:<konto>` och `trial:<konto>`, en upprepning hämtar bara det egna kontots rad, och befintliga rader byter nyckel. PGlite-testet visar felet utan migrationen och går igenom med den. **Körd i test 2026-11-29** (loggad i `schema_migrations`). De två befintliga raderna bytte bara nyckel, och event_id, `sent`, `sent_at` och antalet rader är oförändrade. |
| **`_fbc` och `_fbp` med index 3 kastas.** Testadressen har många domännivåer, så Meta sätter `fb.3.…`. Vår kontroll godtog bara 0–2, i Edge-funktionen och i databasen. | Låg. Sämre matchning i test. Produktionens adress får 1–2. | **Rättat och driftsatt i test 2026-11-29.** Metas dokumenterade format är `fb.<index>.<tid i ms>.<fbclid eller slumptal>`, och Parameter Builder kan lägga till `.<appendix>`. Nu godtas index 0–9 och ett valfritt appendix (högst 32 tecken av `A–Z a–z 0–9 _ -`). Allt annat avvisas som förut. Regeln finns i `internal.marketing_fbc`/`marketing_fbp`, som tabellkontrollerna och funktionerna använder, och i Edge (`validFbc`/`validFbp`). `fbp` får vara upp till 100 tecken. |
| Två PageView på `/` när en besökare loggar in och testsessionen byts | Låg, bara i testläget | **Rättat och driftsatt i test 2026-11-29.** En PageView hör till sidvisningen: ett uppehåll på samma sida (inloggning, byte av testsession, ändrat val) räknas inte igen. Den räknas på nytt först efter att man lämnat för en sida som inte spåras, eller vid byte till en annan spårad sida. |

### Granskning av dedupliceringen 2026-11-29

| Händelse | Från | event_id | En gång per | Pixeln och servern | Granskning |
|---|---|---|---|---|---|
| PageView | Bara pixeln | Nytt slumpat för varje sidvisning | Sidvisning | Ingen serverhändelse | Inget delat id. Dubbel PageView vid inloggning är rättad (se ovan). |
| ViewContent | Pixeln och servern direkt, aldrig köad | Webbläsaren slumpar ett id och skickar samma till pixeln och servern | Visning av produktsidan | Samma id | Inget lagrat id kan lämnas ut till någon annan. Servern kräver testsession i test. |
| CompleteRegistration | Servern köar, pixeln får id:t från servern | Databasens, per rad | **Konto** (`registration:<konto>`) | Samma id | **Var en gång totalt. Rättat i 20270430090000.** |
| StartTrial | Som ovan | Som ovan | **Konto** (`trial:<konto>`) | Samma id | **Var en gång totalt. Rättat i 20270430090000.** |
| InitiateCheckout | Servern köar, pixeln får `metaEventId` från betalfunktionen | Databasens | Betalförsök (`checkout:<begäran>`, en begäran hör till ett konto) | Samma id | Rätt. Ett nytt betalförsök är en ny händelse. |
| Subscribe | Bara servern (Stripe) | Databasens | Prenumeration (`subscribe:<sub_…>`) | Ingen pixel | Rätt. En ny prenumeration senare är en ny Subscribe. |
| Purchase | Bara servern (Stripe) | Databasens | Faktura (`purchase:<in_…>`) | Ingen pixel | Rätt. Varje betald faktura är ett eget köp. Förnyelser räknas bara med `META_TRACK_RENEWALS`. |

- **Konton delar aldrig event_id:** nycklarna innehåller nu kontot, betalförsöket, prenumerationen eller fakturan. Dessutom hämtar en upprepning bara det egna kontots rad (`profile_id = target_profile_id`). Även om en nyckel någon gång skulle krocka kan ett annat kontos id därför inte lämnas ut, och då köas ingenting.
- **Upprepade Stripe-webhooks:** `internal.tacticsboard_processed_invoices` beslutar varje faktura en gång (`already_processed`). Webhooken och den dagliga återställningen använder samma spärr. Serverkontrollerna 11 och 20 är godkända.
- **Samtidiga anrop:** dubbletter stoppas av unika index: `(event_name, dedupe_key)` i utkorgen och fakturaspärren. Med `insert … on conflict do nothing` väntar det andra anropet tills det första är klart och får sedan samma rad, eller `already_processed`. Det går inte att pröva i PGlite, som har en enda anslutning. Det vilar på Postgres garantier för unika index.
- **Flytten av befintliga rader:** den uppdaterar bara `dedupe_key`. Arbetaren tar bara rader som är `pending`, och de två raderna i test var `sent`. PGlite prövar en `sent` och en `pending` rad: samma event_id, samma tillstånd, samma `sent_at` och inga nya rader.

**Regressionstester:**
- PGlite (`meta_conversions.local.mjs`): tre nya konton registrerar sig och startar varsin provperiod. Det ger sex olika event_id, ingen delning med tidigare konton, samma id vid upprepning och nycklar per konto. Kontona sparar `_fbc`/`_fbp` med index 3. Flytten av gamla rader prövas, och formatet prövas med giltiga och ogiltiga värden.
  - Testet fångar felet: med de gamla nycklarna avbryts det på "never another account's event_id".
- Deno: formatet för `_fbc`/`_fbp`, 77/77.
- Webtools: en PageView per sidvisning, 350/350.
- `e2e-server-checks.sql` har en ny kontroll: ett andra konto får en egen registrering med nyckeln `registration:<konto>`. Den är godkänd i test efter migrationen, och allt rullades tillbaka.
  - Skriptet tålde inte dagens riktiga testdata: ett verkligt "Nej" för tb1 och den riktiga kopplingen för `+minderarig`. Nu börjar det med tomt samtycke för sina två konton och använder ett befintligt minderårigt konto. Båda ändringarna sker inne i den tillbakarullade transaktionen.

### Omtest efter rättelserna

**Resultat 2026-11-29**, med spårningen på igen. Listan har 9 adresser, inklusive `+meta5` och `+meta6`.

**Samtidighet** i testdatabasen, med tre sessioner som startade samtidigt:
- Samma StartTrial (meta1) gav **en** rad. Sessionerna B och C väntade på A och fick A:s event_id `tz_f47fe0e07aba4de6a48d533d4bfd8de1`.
- Samma faktura (`in_concurrencyTest1`) gav **en** spärrad faktura. B och C fick `already_processed`.
- Raden sköts upp en timme i samma transaktion och skickades aldrig. Den och fakturaspärren är borttagna efter testet.

**Tre registreringar och tre provperioder** i drift. Varje konto började i en rensad webbläsarpanel:

| Konto | Konvertering | event_id (pixel = server) | Nyckel | Status (UTC) | `fbc`/`fbp` på servern |
|---|---|---|---|---|---|
| meta2 | CompleteRegistration | `tz_7e988ca8172042968a4efc977eb43f01` | per konto | sent 11:10:07, med kvitto | `fb.3.1795950463015.E2Eretest_meta2_reg` / `fb.3.1795950447552.169012919338965615` |
| meta2 | StartTrial | `tz_898dbcd8a6be44e7a9d8bcb3db3af7a0` | per konto | sent 11:10:56 | samma |
| meta5 (4b) | CompleteRegistration | `tz_34ccc7fe08654beda2c3848a81de2c38` | per konto | sent 11:47:29, **först efter "Ja"** | inga (se nedan) |
| meta5 (4b) | StartTrial | `tz_901d24bf0e4249339f2c58813f1dce08` | per konto | sent 11:47:29, först efter "Ja" | inga |
| meta6 | CompleteRegistration | `tz_39592e59d4734db9bb524dc1d8066d8a` | per konto | sent 12:46:33 | `fb.3.1795952887250.E2Eretest_meta6_reg` / `fb.3.1795952887276.636007920755586976` |
| meta6 | StartTrial | `tz_89b2d6fa93a843e0bdd4a7d392f8f4e1` | per konto | sent 12:47:08 | samma |

- Sex rader och sex unika event_id. Inga delas med varandra eller med tidigare konton.
- **4b:** innan svaret väntade både registreringen och provperioden i fliken (`registration,trial`). Då fanns ingen pixel, inga anrop och 0 rader på servern. Efter "Ja" skickades båda.
- **Dedupliceringen i Meta** (webbläsare och server med samma event_id) och att `fbc`/`fbp` kom fram ska kontrolleras av ägaren under Testhändelser innan aktiviteten rensas. Den skickade raden töms på sammanhang efter sändning (dataminimering), så de faktiska parametrarna syns bara i Meta.

**Ägarens kontroll i Testhändelser (2026-11-29):**
- meta2:s registrering och provperiod visas som behandlade serverhändelser med rätt event_id.
- För StartTrial har Meta tagit emot både `fbc` och `fbp`.
- Det visas inga webbläsarhändelser och ingen deduplicering. meta5 och meta6 syns inte ännu.

**Analys av pixeln:**
- Webbläsarpanelen skickar riktiga anrop till `www.facebook.com/tr/` (bild-anrop som har slutförts, med `id=2734767356957604`, `eid`, `fbc` och `fbp`).
- Det finns inga CSP-fel och ingen testparameter.
- Pixelhändelser hamnar under Testhändelser bara från en webbläsare som har öppnat sajten via Testhändelsers egen knapp. I alla andra fall går de som vanlig aktivitet till testdatasetet och syns under Översikt.
- Serverhändelserna med `TEST44597` syns under Testhändelser. Panelens pixelhändelser gör det inte.
- Dedupliceringen kan därför inte visas under Testhändelser för händelser från panelen. Den prövas från ägarens webbläsare, öppnad via Testhändelser.

**Översikt i Meta (ägaren, 2026-11-29 cirka 14:30 svensk tid):**
- Integrationer: "Conversions API • Meta-pixel".
- PageView: 25, källa Webbläsare.
- ViewContent: 11, källa Flera, matchningskvalitet 3,0.
- StartTrial: 7, källa Flera, matchningskvalitet 6,2.
- CompleteRegistration: 6, källa Flera, matchningskvalitet 6,2.
- InitiateCheckout: 3, källa Conversions API.
- Uppdelningen för StartTrial: 5 webbläsarhändelser, vilket stämmer med pixelns 5 anrop, och 2 via Conversions API direkt, med cirka 20 minuters fördröjning.
- **Pixeln når alltså testdatasetet.** Dedupliceringen visas som "Vi analyserar fortfarande dina data". Den bedöms senare, när Meta har räknat färdigt.

**Nya fynd, båda låga:**
- **meta5 saknar `fbp` på servern.** Ett "Ja" som inloggad skickas till servern innan pixeln hunnit sätta `_fbp`. `fbc` saknas med rätta: annonsklicket kom innan något samtycke fanns, och då sparas ingenting. Matchningen sker ändå via hashad e-post och kund-id.
- **PageView med fel adress när en bekräftelselänk öppnas.** Sidan öppnas på `/logga-in?code=…` och går vidare till `/`. Den första PageView köas innan Metas skript har laddats, så båda skickas med adressen `/`. Det är två riktiga sidvisningar, men den första får fel adress. Det är inte samma fel som den dubbla PageView som rättades.

**Omtester i webbläsaren efter rättelserna (2026-11-29). Alla godkända:**

| # | Resultat |
|---|---|
| 3 | Navigering inom appen: inga pixelanrop på `/tacticsboard/demo`, `/support/tacticsboard` och `/live`. En ny PageView tillbaka på `/tacticsboard` och på `/konto`, men ingen ny när samma sida öppnas igen. |
| 15 | Byte från meta6 till meta2 i samma fönster: meta2 fick frågan i bannern igen och ärvde inget val. Ingen pixel innan meta2 svarade. Alla PageView i fönstret hör till olika sidvisningar. |
| 1 | meta2, inloggad, "Nej tack": bara `tz_consent` m=0 och ingen pixel. Servern: marketing = false, attributionen raderad och 0 väntande. Eftersom meta2 tidigare sagt "Ja" prövas också ett återkallat samtycke på samma enhet. |
| 14 | meta2 "Ja" i panelen och "Nej" i ägarens webbläsare. Efter omladdning tog panelen över det nyare "Nej": `_fbp`/`_fbc` borta och inga pixelanrop. |
| 17 | `+minderarig` sa "Ja". Pixeln laddades **aldrig**, inte ens en PageView före serverns `blocked`, och spärrflaggan sattes. Det visar att väntan på serverns svar fungerar. |
| 16 | Spärrade meta3 sa "Ja" på en nollställd enhet. Servern svarade `blocked`, och det blev ingen pixel och inga Meta-cookies. Enheten nollställdes först, så att den minderårigas spärr inte avgjorde. |
| 21 | `+lagledare` på en nollställd enhet: testsessionen togs bort, och det blev ingen banner, ingen pixel och 0 rader på servern. |

**Öppna punkter inför slutgranskningen:**
- Dedupliceringen i Meta. Översikten visar källan "Flera", men dedupliceringen visas som "analyserar fortfarande". Den ska **inte** godkännas förrän den är verifierad. **2026-11-30:** panelen visade samma sak efter över 12 timmar. Testdatasetet har för få händelser för panelens analys, och serverhändelserna bär testkoden. Panelen räknas därför inte som verifieringsväg i test. Samma dag visade Testhändelser en ny testkod, `TEST4886`, medan servern skickade `TEST44597`. Listan slutade 2026-11-29 14:27, och senare serverhändelser gick till testdatasetets vanliga aktivitet. Med ägarens godkännande byttes `META_TEST_EVENT_CODE` i testprojektet 2026-11-30 05:35 UTC (sammandrag före `2b7cb2ec…` = `TEST44597`, efter `2fd48b42…` = `TEST4886`). Produktionen har ingen testkod och berördes inte.
  **Försök under Testhändelser 2026-11-30 (meta4, webbläsaren kopplad till Testhändelser):** båda källorna kom fram med samma namn och id. ViewContent `tz_26c36763f47f44afa2fb1025e33aeea3` kom från webbläsaren och servern samtidigt. InitiateCheckout `tz_dd73a6b1f7704f38a91586fd8afd42d2` kom från webbläsaren 12:24:22, och servern skickade den 12:25:06 (värde 39 SEK, `website`, e-post, externt id, fbp, IP och användaragent). Serverns pixel-id stämmer med datasetet (sammandrag `8b3c1dd4…`). **Ändå visas alla fyra raderna som "Behandlad", och ingen som deduplicerad.** Enligt Metas dokumentation borde den senare serverhändelsen ha kastats och markerats. Dedupliceringen är därför fortfarande inte verifierad.

  **Ny kontroll samma dag, efter flera timmar:** oförändrat. Båda raderna för InitiateCheckout har samma id och visas fortfarande som "Behandlad". Panelen Deduplicering av händelser säger fortfarande "Vi analyserar fortfarande dina data". Under Diagnostik finns inga aktiva fel och inget om deduplicering eller saknade händelse-id. Det enda som syns är ett tidigare fel, "Bekräfta domäner som tillhör dig" (upptäckt 30 nov 2026), som Meta själv markerar som "Problemet hittas inte längre". **Slutsats:** på vår sida är villkoren för deduplicering uppfyllda: samma händelsenamn, samma händelse-id, samma pixel och inom 48 timmar. Men Metas testvy bekräftar inte dedupliceringen för händelser med testkod. Punkten står kvar som öppen. Den kan bara verifieras med riktig trafik, i produktionsdatasetets diagram Deduplicering av händelser efter lanseringen. Det steget gör användaren, eftersom produktionen inte ska röras här.
- Utanför Meta (2026-11-30): kontosidan visar "Nästa betalning 29 november" utan år för meta2:s årsabonnemang, som förnyas 2027-11-29. Det ser ut som gårdagens datum. **Rättat 2026-11-30, driftsatt i Webtools test samma dag:** datum på kontosidan och i Tacticsboards rader får året när det inte är innevarande år i svensk tid ("29 november 2027"). Prövat med enhetstester, också för nyårsnatten. Inte prövat på kontosidan i webbläsaren, eftersom det kräver inloggning.
- ~~`fbp` saknas för de första serverhändelserna efter ett "Ja" som inloggad (meta5).~~ **Rättat och verifierat 2026-11-29**, se "Rättelser efter betalflödena".
- ~~En köad PageView får fel adress när en bekräftelselänk öppnas.~~ **Rättat och verifierat 2026-11-29**, se samma avsnitt.
- ~~Testpriset i Stripe är 79 kr/mån och årspriset gav 395, mot 39 och 390/292,50 i Webtools.~~ **Utrett och rättat i test 2026-11-29**: produktionen stämmer med Webtools, och test hade gamla priser. Se "Prisavvikelsen". Kvar att kontrollera: kupongens exakta sluttid i Stripe (31 dec) mot databasens 1 jan 00:00 svensk tid.

### Prisavvikelsen (utredd 2026-11-29)

Checkout tar pris och kupong från `internal.personal_billing_prices`. Webtools visar fasta texter (`webtools/lib/tactics/access.ts`: 39 kr/mån, 390 kr/år, 292,50 kr första året till 31 december).

| | Produktion (läst, inget ändrat) | Test före | Test efter (ägaren skapade, 2026-11-29) |
|---|---|---|---|
| Månad | `price_1UYJHd4Skh2WBbLCTw1nnx12`: 39,00 SEK/månad | `price_1UXkSR…`: 79 SEK | `price_1UhDma4Skh2WBbLCOGec8PUS`: 39,00 SEK/månad |
| År | `price_1UYJHd4Skh2WBbLCywURPPaT`: 390,00 SEK/år | `price_1UXkTK…`: 790 SEK (395 med kupongen) | `price_1UhDnC4Skh2WBbLCQjmzYMtU`: 390,00 SEK/år |
| Kupong | `m8CM1yCH` LANSERING25: 25 %, en faktura, går ut 31 dec, bara Tacticsboard Individual | `LANSERING50`: 50 % | `UKuttDo8` LANSERING25: 25 %, en faktura, går ut 31 dec |

- Skattebeteendet är "Standard (härledd från valuta)" i båda miljöerna. Fakturorna i test visar moms 25 % inklusive, som Webtools anger.
- **Produktionen stämmer alltså med Webtools.** Konverteringsvärdena följer Stripe: InitiateCheckout räknar pris och kupong (390 × 0,75 = 292,50), och Subscribe och Purchase använder det betalda beloppet.
- I testdatabasen är de gamla raderna satta till `active = false`, inte borttagna, eftersom meta2, meta5 och meta6 har prenumerationer på dem. De nya raderna gäller.
- Verifierat efteråt: meta1:s Checkout visade 39,00 kr, och Subscribe och Purchase blev 39 (scenario 6).
- **Kvar:** Stripe visar kupongens slut som "31 dec." utan klockslag, och databasen slutar använda kupongen 2027-01-01 00:00 svensk tid. Går kupongen ut 31 dec 00:00 i Stripe kan en årsbetalning den 31 december få kupongfel i Checkout. Det kontrolleras på kupongen i produktionen (hovra över datumet).

### Rättelser efter betalflödena (2026-11-29, driftsatta i Webtools test)

**fbp vid första samtycket.** Metas skript sätter `_fbp` först när det har laddats, och det sker efter serverns svar. Därför saknade de första serverhändelserna fbp. Nu skapar `ids()` i `components/marketing/marketing.tsx` ett `_fbp` i Metas dokumenterade format, `fb.1.<ms>.<10 siffror>` (`newFbp` i `lib/marketing/attribution.ts`), om det saknas. `ids()` anropas bara efter ett "Ja", så inget skapas eller samlas in före samtycket. Kakan tas bort med de andra vid "Nej", spärr eller minderårig.
- *Verifierat i test:* meta1 på en enhet utan Metas kakor sa "Ja". Det gav ett `_fbp`, `fb.1.1795981042644.4739100376`. Servern sparade samma fbp, och pixeln tog över värdet: PageView och InitiateCheckout bär samma fbp, och det finns ingen andra `_fbp`-kaka.

**PageView-adressen efter en bekräftelselänk.** En adress med en engångskod från Supabase (`code`, `token_hash`, `token`, `access_token` eller `error_code`) räknas inte som en sidvisning. Den går vidare direkt (`isTransitAddress` i `lib/marketing/scope.ts`). Pixeln startar inte där, och en registrering som sker där väntar till nästa sida. Som bonus kan engångskoden aldrig hamna i `dl` hos Meta.
- *Verifierat i test:* meta1, med samtycke, öppnade `/logga-in?code=e2e-transit-check`. Sidan gick vidare till `/`, och det blev **en** PageView med `dl` = `/` och ingen för adressen med koden. Före rättelsen blev det två, båda med `/`.

**Regressionstester:** tre nya tester i `webtools/tests/marketing.test.ts`: fbp-formatet mot serverns mönster och kakan, att fbp bara skapas bakom ett "Ja" och tas bort vid "Nej", och adresser på väg igenom. Webtools har 353/353 godkända tester, och tsc är utan fel.

### Scenario 19: Meta nere (godkänt av ägaren 2026-11-29)

**Metoden är ändrad.** Med en ogiltig `META_GRAPH_API_VERSION` (`v99.0`) svarar Meta med kod 2500, och den klassas som ett permanent fel. Händelsen skulle då bli `failed` och försvinna, vilket bryter mot villkoret att inga händelser får försvinna. I stället finns `META_SIMULATE_OUTAGE` (`_shared/meta_capi.ts`), som bara verkar utanför produktionen. Den skickar utkorgen till `graph.facebook.invalid`, en reserverad adress som aldrig går att slå upp. Workern får då ett riktigt nätverksfel och försöker igen, och åtkomsttoken lämnar aldrig servern. Ändringen har Deno-tester och är driftsatt som `meta-conversions` v17 i test.

**Första försöket, 19:41–20:11 UTC: avbrutet utan resultat.** Utgångsläget sparades: `META_SIMULATE_OUTAGE` fanns inte, och `META_GRAPH_API_VERSION` = `v25.0` (fingeravtryck `9eadb647…`). Brytaren sattes kl. 19:41:24, och en vakt i bakgrunden tog bort den automatiskt kl. 20:11:50. Ingen händelse köades under tiden, så scenariot är **inte genomfört**. Efteråt är brytaren borta och versionen oförändrad, och det finns 0 händelser med fel från fönstret. Görs om när meta4 kan öppna Checkout direkt efter att brytaren slagits på.

**Andra försöket, 21:12–21:15 UTC: godkänt.** meta4 hade aldrig bekräftats, eftersom länken från 08:47 hade gått ut. Kontot bekräftades därför i testdatabasen på ägarens ja. Det gav CompleteRegistration `tz_9ce2feffb3ec422391e59668d3c9918f`, som skickades 21:12:41, före störningen.

1. **Sparat:** brytaren saknades, och `META_GRAPH_API_VERSION` hade fingeravtrycket `9eadb647…` (`v25.0`). Brytaren sattes 21:12:59, med en ny vakt på 25 minuter.
2. meta4 startade provperioden. StartTrial `tz_8907e57663744449814a7c6f6d25269b` köades 21:13:21.
3. Försök 1 gav `network` och `pending`, nästa försök 21:14:21. Försök 2 gav `network` och `pending`, nästa försök 21:20:08 (1 och 5 minuter enligt `retryDelayMs`).
4. **Återställt** 21:15:29: brytaren borttagen och vakten stoppad. Kontrollerat: brytaren finns inte längre, och versionens fingeravtryck är oförändrat.
5. Försök 3 skickades 21:21:02 med kvitto, `state` `sent` och `attempts` 3.

Det finns en enda rad med detta event_id och en StartTrial för meta4, så inget räknades dubbelt. Efteråt finns 0 öppna nätverksfel i utkorgen. Pixelns halva går direkt från webbläsaren och påverkas inte av störningen.

### Betalflöden (Stripes testläge, 2026-11-29)

**Scenario 8, meta6.** Att avsluta provperioden i Stripe-dashboarden gav ingen betald faktura. Perioden flyttades utan debitering, och ändringen gjorde prenumerationen till ett schema med slutdatum. En engångsfaktura räknas inte, eftersom den inte hör till prenumerationen, och webhooken ignorerar den som avsett. Därför gjordes så här:
1. Ägaren avbröt prenumerationen direkt. `customer.subscription.deleted` behandlades.
2. meta6:s provperiod i testdatabasen kortades till en timme. Checkout tar då betalningen direkt, eftersom mindre än 48 timmar återstår.
3. meta6 gick till Checkout igen. Stripe visade 79 kr utan provperiod, och ägaren betalade med 4242.

Resultat. Alla rader är `sent`, vilket kräver att `events_received` stämmer:

| Händelse | event_id | Detaljer |
|---|---|---|
| InitiateCheckout | `tz_1ce6a2f55a1e4bc7a538f004d71fe926` | Ny checkout med egen nyckel `checkout:7499…`. 79 SEK |
| Subscribe | `tz_52f7ab1ed4634cafa5d7eafc3ad335f4` | `subscribe:sub_1UhCtx4Skh2WBbLC8D6OdQbI`, 79 SEK, `website` |
| Purchase | `tz_19b21896cdac4e1a90614c4a8473ea7a` | `purchase:in_1UhCtw4Skh2WBbLCWBZcFnsl`, `order_id` = fakturan, 79 SEK, `website` |

Fakturan beslutades en gång i `tacticsboard_processed_invoices` (18:32:43 UTC). meta6 har totalt 1 CompleteRegistration, 1 StartTrial, 2 InitiateCheckout, 1 Subscribe och 1 Purchase. Den avbrutna prenumerationen gav varken Subscribe eller Purchase, eftersom 0 kr aldrig betalades.

Det här scenariot prövar inte en förnyelse (`system_generated`). Det gör scenario 20 och en verklig förnyelse.

**Måste göras om:**

| # | Varför | Med |
|---|---|---|
| 4 | Registreringens nyckel är ändrad, och `fbc`/`fbp` sparas nu | `+meta2` (aldrig skapat) |
| 4b | Samma grundfel, och det har aldrig prövats | `+meta5` (nytt) |
| 5 | Provperiodens nyckel. Underkänd förut | Kontot från 4 (`+meta2`) och från 4b (`+meta5`): två provperioder som ska få olika id |
| 2 | `_fbc`/`_fbp` med index 3 ska nu sparas på servern | Samma fönster som 4 |
| 15 | PageView-logiken är ändrad. Bytet ska nu ge en PageView, inte två | `+meta2` till `+meta5` |
| 3 | PageView-logiken är ändrad. Tillbaka från en sida som inte spåras ska ge en ny PageView | Ingen inloggning |

**Kontrolleras kort igen**, eftersom `record_marketing_context` och `enqueue` är ersatta. Serverkontrollerna är redan godkända efter migrationen:
- 1 (nej)
- 14 (återkallat)
- 16 (spärr)
- 17 (minderårig)
- 21 (olistat)

**Betalflödena 6–13** testas först efter detta, med `+meta2` och `+meta5`. `+meta3` är fortfarande spärrat och `+meta1` saknar en egen StartTrial, så de används inte.

**Så att tidigare händelser i Meta inte påverkar resultatet:**
- Nya konton (`+meta2`, `+meta5`, `+meta6` i reserv) ger nya `em` och `external_id`. Inget av dem har några händelser i Meta. `+meta5` och `+meta6` måste läggas till i listan över testkonton.
- Webbläsarpanelen töms på cookies och lagring för testadressen före varje registrering, så att varje konto får ett nytt `_fbp` och en ny landning.
- Före varje scenario: "Rensa aktivitet" under Testhändelser. Bedöm sedan på **event_id**, aldrig på antal i Översikt. Vänta minst 15 minuter innan en händelse räknas som saknad.
- De gamla händelserna (meta1:s StartTrial med meta3:s id) ligger kvar i testdatasetet. Bara testdatasetet påverkas, och den nya bedömningen bygger på nya event_id.

### Scenario 10: kontroll av den misslyckade förnyelsen (förberedd 2026-11-30)

**Tider:** perioden slutar 2026-11-30 21:40 UTC (22:40 svensk tid). Stripe skapar då förnyelsefakturan, men den dras normalt först ungefär en timme senare. Kontrollen görs därför tidigast **22:45 UTC (23:45 svensk tid)**.

**Förväntat efter det misslyckade försöket:**
- `customer.subscription.updated` behandlad, utan `failure_code`.
- meta1:s prenumeration har `state = grace`, `grace_ends_at` är satt, och `current_period_ends_at` har flyttats fram.
- Kontosidan säger "Betalningen gick inte igenom. Uppdatera kortet senast …". Tacticsboard är fortfarande öppet (grace).
- **Inga** nya rader i `internal.meta_events` för meta1: ingen Subscribe och ingen Purchase.
- Ingen ny rad i `internal.tacticsboard_processed_invoices`, eftersom fakturan inte är betald.

**Utfall, kontrollerat 2026-12-01 11:30 UTC: förnyelsen misslyckades inte.**
- 21:40:37 UTC: `customer.subscription.updated` behandlades utan `failure_code`. meta1 är `active`, revision 4, perioden har flyttats till 2026-12-30 21:40 UTC, och `grace_ends_at` är tom.
- 22:40:47 UTC: en betald faktura registrerades i `tacticsboard_processed_invoices` (hash `92fc31e088…`). Ingen annan prenumeration uppdaterades i fönstret, så det är meta1:s förnyelse.
- Inga nya rader i `internal.meta_events` sedan 21:00 UTC, för något konto.
- **Godkänt:** en betald förnyelse ger ingen Subscribe och ingen Purchase, och prenumerationen fortsätter.
- **Inte prövat:** grace efter en nekad förnyelse. Stripe drog betalningen i stället för att neka den. Ägaren kontrollerade i Stripe: faktura `S7MSACVR-0011`, betald 30 november 2026 med Visa •••• 4242, 38,89 kr. Prenumerationen drogs alltså från 4242 och inte från 0341. 0341 användes bara i det nekade Checkout-försöket. Beloppet 38,89 kr förklaras av fakturans två proportionella rader: 37,59 kr för 30 nov–29 dec och 1,30 kr för 29 dec–30 dec. Stripe kallar betalningen "Subscription update", inte en vanlig förnyelse, och det beror på att provperioden kortades tidigare. Prenumerationen kostar fortfarande 39 kr/mån. Det är rätt att ingen Meta-händelse skapades, eftersom det inte var den första betalningen. Ägaren har därefter gjort kortet 0341 till standard för kunden och för prenumerationen. Punkten är fortfarande öppen.

**Försök 2026-12-01: "Återställ referensdag för faktureringscykel nu" utan proportionell fördelning.** Ägaren tog bort 4242 (`payment_method.detached` 12:34 svensk tid) och återställde cykeln 12:38. Stripe skickade bara `customer.subscription.updated`, och vi behandlade båda utan fel. Perioden flyttades till 2027-01-01 11:38 UTC. Men Stripe skapade **ingen faktura**: det finns ingen `invoice.created` och ingen faktura från 1 december, och prenumerationen är fortfarande "Aktivt". Kontrollerat 2026-12-02 16:20 UTC: meta1 är `active`, revision 6, inte i grace, och det finns inga Meta-händelser eller betalda fakturor sedan dess. Grace efter en nekad förnyelse är alltså fortfarande inte prövad.

**Försök 2026-12-02: en provperiod på en dag, utan proportionell fördelning.** Ägaren lade till provperioden kl. 17:35 UTC. Vi behandlade `customer.subscription.updated` utan fel. meta1 är `active` (Stripes `trialing` räknas som aktiv), revision 7, och perioden slutar 2026-12-03 17:33:54 UTC. En faktura registrerades som betald 17:35:21 (hash `e7c20a6d50…`). Den är sannolikt provperiodens fakturor på 0 kr, som 29 nov. Ingen Meta-händelse skapades. Enligt Stripe kommer nästa faktura att bli 36,91 kr den 3 dec, med proportionella rader. **Kontrolleras tidigast 2026-12-03 18:45 UTC:** fakturan ska ha nekats på 0341, prenumerationen ska vara `past_due`, meta1 ska vara i grace, och inga Meta-händelser eller betalda fakturor ska ha tillkommit.

**Grace godkänd, kontrollerad 2026-12-04 15:12 UTC.**
- 2026-12-03 17:34:51 UTC: provperioden tog slut. `customer.subscription.updated` behandlades utan fel.
- 18:35:23 UTC: förnyelsen nekades på 0341, och Stripe skickade `customer.subscription.updated`. Vi behandlade den utan fel.
- meta1 är i `grace`, revision 9. `grace_ends_at` är 2026-12-17 18:35 UTC, alltså 14 dagar. Perioden slutar 2027-01-03.
- Inga betalda fakturor och inga Meta-händelser sedan 2026-12-02 17:40 UTC.
- Kontosidan (testadressen, meta1) visade "Betalningen gick inte igenom. Uppdatera kortet senast 17 december så fortsätter allt att fungera." och knappen "Uppdatera kortet". Godkänt.
- Ett första klick på "Uppdatera kortet" gav "Betalningen går inte att öppna just nu". Felet berodde inte på koden: anropen kom från en lokal utvecklingsserver, `http://localhost:3101`, som inte finns i `TEAMZONE_EXTRA_WEB_ORIGINS`. Funktionen svarade därför 403 redan på förfrågan före anropet. Från testadressen och från `localhost:3100` svarar samma förfrågan 204. Ingen ändring gjordes.

**Betalningen med 4242, kontrollerad 2026-12-04 15:27 UTC. Scenario 10 är godkänt.**
- Ägaren öppnade kundportalen från kontosidan på testadressen, lade till 4242 och betalade.
- 15:27:10 UTC: en betald faktura registrerades (hash `4124c467d8…`). Två `customer.subscription.updated` behandlades utan fel.
- meta1 är `active`, revision 11. `grace_ends_at` är tom, och perioden slutar 2027-01-03.
- Inga nya rader i `internal.meta_events` sedan 15:00 UTC. Betalningen räknades som en förnyelse och gav varken Subscribe eller Purchase.

**Sedan betalar ägaren:** i Stripes testläge byter ägaren prenumerationens betalmetod till 4242 och betalar den öppna fakturan (eller via "Hantera betalning och kvitton" på kontosidan). Förväntat:
- En ny rad i `tacticsboard_processed_invoices`.
- Prenumerationen tillbaka till `active`, utan `grace_ends_at`.
- **Fortfarande inga** nya Meta-rader. Fakturan är inte den första i prenumerationen, så funktionen svarar `renewal` (spårning av förnyelser är avstängd).

**Läsfrågan** (testprojektet, `--read-only`; byt `<meta1>` mot kontots profile_id och tiden mot fönstrets början). Händelserna från Stripe är inte knutna till ett konto och visar all testtrafik i fönstret.

```sql
with p as (select '<meta1>'::uuid as id), since as (select timestamptz '2026-11-30 21:30:00+00' as t)
select 'subscription' as what, s.updated_at as at, jsonb_build_object('state', s.state, 'period_end', s.current_period_ends_at,
  'grace_ends', s.grace_ends_at, 'cancel_at_end', s.cancel_at_period_end, 'revision', s.revision) as detail
from core.personal_billing_subscriptions s join p on s.profile_id = p.id
union all
select 'stripe_event', e.received_at, jsonb_build_object('type', e.event_type, 'state', e.processing_state, 'failure', e.failure_code)
from internal.billing_provider_events e, since where e.received_at >= since.t and e.environment <> 'live'
union all
select 'meta_event', m.created_at, jsonb_build_object('name', m.event_name, 'id', m.event_id, 'state', m.state)
from internal.meta_events m join p on m.profile_id = p.id, since where m.created_at >= since.t
union all
select 'paid_invoice', i.processed_at, '{}'::jsonb
from internal.tacticsboard_processed_invoices i, since where i.processed_at >= since.t
order by at;
```

**Provkörd 2026-11-30** på gårdagens fönster. Den visade meta1:s köp (Subscribe och Purchase, en betald faktura) och de två uppdateringarna när provperioden ändrades. Ett fynd: provperioden som förkortades 21:42 gav en betald faktura på 0 kr. Den registrerades men gav ingen Meta-händelse, vilket är rätt.

## B. End-to-end-test (efter A7)

**Förberedelser**
- Öppna Events Manager → "Teamzone Web - Test" → Testa händelser. Ange testadressen under "Testa webbläsarhändelser", så att du ser pixelns händelser live. Serverhändelserna syns där med testkoden `TEST44597`.
- Ha webbläsarens utvecklarverktyg öppna med nätverksfiltret `facebook.com/tr`. Varje anrop ska ha `id=2734767356957604`, aldrig `1165728329270371`.
- Jag kontrollerar utkorgen och samtycket med läsfrågor efter varje steg, se avsnitt C.

**Testsession först:** utan den visas ingen banner (se "Bara testkonton"). För 1 och 2: logga in med `+tb1` i det nya fönstret, logga ut och fortsätt sedan. Sessionen ligger kvar i fönstret i 12 timmar, men inte i ett annat fönster eller en annan webbläsare.

| # | Scenario | Gör så här | Förväntat |
|---|---|---|---|
| 1 | Nekar | Nytt privat fönster med testsession, öppna `/tacticsboard?utm_source=e2e`, välj "Nej tack" | Bara cookien `tz_consent` (m=0). Ingen `fbevents.js`, inga anrop till `/tr`, inga `_fbp` eller `_fbc`, ingen landning i localStorage |
| 2 | Accepterar | Nytt fönster, `/tacticsboard?fbclid=E2Etest_abcdefghij&utm_source=e2e&utm_campaign=launch`, välj "Ja" | PageView och ViewContent i webbläsaren och ViewContent från servern med **samma event_id**. Events Manager visar dem som deduplicerade. `tz-marketing-landing` sparas |
| 3 | Navigering | Från produktsidan till `/tacticsboard/demo`, `/support/tacticsboard`, `/live`, en delad tavla och en enkät, utan att ladda om, och sedan tillbaka | Inga anrop till `/tr` på de interna sidorna. Tillbaka på produktsidan: en ny PageView och ViewContent |
| 4 | Registrering | Fortsätt i fönstret från 2: "Prova gratis", skapa ett konto med en testadress, bekräfta via mejlet **i samma webbläsare** | CompleteRegistration från pixeln och servern med samma event_id, `em` och `external_id` hashade. Händelsen `registration` i utkorgen blir `sent` |
| 4b | Registrering i en annan webbläsare | Bekräfta mejlet i en annan webbläsare utan svar i bannern, och svara "Ja" först på Tacticsboard | CompleteRegistration skickas efter "Ja" (den väntade på svaret) |
| 5 | Provperiod | Första besöket på `/tacticsboard` som inloggad | StartTrial från pixeln och servern, samma event_id, en gång. En omladdning ger ingen ny |
| 6 | Påbörjad betalning | Kontot → "Månad" | InitiateCheckout i webbläsaren innan Stripe öppnas och från servern, samma event_id, `value` 39 och `currency` SEK, `content_ids` `tacticsboard_monthly` |
| 7 | Betalning under provperioden | Betala i Checkout med `4242 4242 4242 4242` (provperioden har mer än 48 timmar kvar) | Ingen Purchase och ingen Subscribe nu: fakturan på 0 kr ger `free_invoice` |
| 8 | Provperioden blir betald | Stripe-dashboarden (testläge) → prenumerationen → "End trial now" | `invoice.paid` på 39 kr ger Subscribe och Purchase från servern, `order_id` är faktura-id:t och `action_source` `system_generated`. En gång |
| 9 | Årsabonnemang direkt | Nytt testkonto utan provperiod kvar → "År" → `4242 …` | Subscribe och Purchase med `value` 292,50 (kampanjen) eller 390, `tacticsboard_yearly`, `action_source` `website` |
| 10 | Misslyckad betalning | Nytt konto → "Månad" → kortet `4000 0000 0000 0341` och avsluta provperioden | Inget Subscribe och ingen Purchase (`invoice.payment_failed` används inte). Åtkomsten följer det befintliga flödet med grace |
| 11 | Upprepad webhook | Workbench → händelsen `invoice.paid` från 8 → "Resend" | Inget nytt i utkorgen. Fakturan är redan beslutad (`already_processed`) |
| 12 | Ordningen | Från 8 och 9, skicka om `customer.subscription.created` efter `invoice.paid` | Prenumerationen blir rätt, och inget nytt i utkorgen |
| 13 | Återkallat under provperioden | Konto från 5 → "Cookieinställningar" → "Nej tack" → avsluta provperioden i Stripe | Attributionen raderas, och väntande händelser blir `cancelled`. Betalningen ger inget Subscribe eller Purchase |
| 14 | Mellan enheter | "Ja" i fönster A, "Nej" i fönster B med samma konto, ladda om A | A får "nej" från servern, pixeln stoppas och `_fbp` tas bort |
| 15 | Byte av konto | Logga ut från konto 1 och in med konto 2 i samma fönster | Bannern frågar igen. Konto 2 ärver inte valet |
| 16 | Supportspärr | `+support` spärrar `+meta3` (se C), och meta3 loggar in igen | Inga nya händelser. Pixeln stoppas på enheten och förblir av efter utloggning. Väntande händelser blir `cancelled` (`blocked`) |
| 17 | Känd minderårig | Kör `supabase/seeds/meta_e2e_minor.sql`. `+minderarig` loggar in och säger "Ja" | Servern svarar `blocked`. Ingen pixel, inga händelser, ingen attribution |
| 18 | Interna funktioner | Med samtycke: använd TeamZone-appen (test.teamzoneapp.se), bokningar, turneringar och enkäter | Inga anrop till `/tr` och inga rader i utkorgen från dem |
| 19 | Meta nere | Jag sätter tillfälligt en ogiltig `META_GRAPH_API_VERSION` (till exempel `v99.0`) i test och gör scenario 6 | Händelsen får `attempts` 1, 2 … och `next_attempt_at` framåt. Med versionen återställd skickas den med samma event_id. *Kräver ditt ja, eftersom det är en ändring i testprojektet.* |
| 20 | Återställning | Efter 8: `select internal.invoke_meta_invoice_recovery();` | `seen` ≥ 1, inget nytt i utkorgen |
| 21 | Olistat konto | Nytt fönster utan testsession: öppna `/tacticsboard` och logga in med `+lagledare` (inte listat) | Ingen banner, ingen `fbevents.js` och inga anrop till `/tr`. `test_session` svarar `null`. Inga rader i samtycken, attribution eller utkorgen |

## C. Läsfrågor för kontrollen (testprojektet, läser bara)

```sql
-- Utkorgen: varje händelse, dess läge och försök (ingen personuppgift visas)
select event_name, dedupe_key, state, attempts, finished_code, event_time, sent_at
from internal.meta_events order by created_at desc limit 30;

-- Samtycke och spärr per testkonto
select c.profile_id, c.marketing, c.decided_at, internal.marketing_allowed(c.profile_id) allowed,
       internal.marketing_blocked(c.profile_id) blocked, internal.marketing_known_minor(c.profile_id) minor
from internal.marketing_consents c order by c.updated_at desc limit 10;

-- Attributionen finns bara med samtycke (bara om fälten finns, inte värdena)
select profile_id, fbc is not null has_fbc, fbp is not null has_fbp, utm_campaign,
       client_ip_address is not null has_ip, expires_at
from internal.marketing_attribution;

-- Tokenkontrollen (A4): svaret från meta-conversions
select status_code, content from net._http_response order by id desc limit 1;
```

Supportspärren (scenario 16), körd **inloggad som supportadministratör** (inte i SQL Editor, som kör som `postgres`):

```sql
select api.support_set_marketing_block('<testkontots adress>', true, 'E2E-test av spärren');
select api.support_marketing_block_status('<testkontots adress>');
```

## Testverktyget för A4b

**Behörigheter (kontrollerade i testprojektet 2026-11-28):**
- `internal.invoke_meta_test_event()` (och `invoke_meta_dataset_check`, `invoke_meta_invoice_recovery`) kan bara köras av databasens ägare. `anon`, `authenticated`, `service_role` och `authenticator` saknar rätt, och schemat `internal` exponeras inte i API:t.
- Edge-åtgärden `send_test_event` kräver arbetartoken (konstanttidsjämförelse). Den vägrar:
  - när `TEAMZONE_ENV=production`, vilket är satt i produktionen sedan 3 november
  - utan testkod
  - för produktionens dataset
  - utan token
- Den skickar en enda syntetisk händelse, utan e-post, med dokumentationsadressen `192.0.2.10` och ett påhittat kund-id. Den köas aldrig. Nytt lokalt: högst tre per minut per instans.

**Ta bort testverktyget** efter avslutad verifiering, i test och innan något går till produktionen:
1. Kör `ops/meta/remove-test-event.sql` i testprojektet. Den tar bort `internal.invoke_meta_test_event()`.
2. Ta bort ur koden:
   - `send_test_event` och gränsen `testEvents` i `meta-conversions/index.ts`
   - `testEventConfig` och `syntheticTestEvent` i `_shared/meta_capi.ts`
   - testet för dem i `meta_capi_test.ts`
   
   Driftsätt sedan `meta-conversions` i test igen.
3. Lägg till en migration som tar bort funktionen (`drop function if exists internal.invoke_meta_test_event();`) efter `20270429090000`. Annars skapas funktionen när migrationerna körs i produktionen, och då tas den bort direkt efteråt. Utan migrationen skulle den finnas kvar i produktionen, oanvändbar men onödig.

**Listan över testkonton** är också tillfällig, men den tas inte bort samtidigt med testverktyget. Produktionen läser den aldrig. Så länge testdatabasen har riktiga medlemmar ska den finnas kvar, eftersom utan den skulle alla konton i test kunna spåras. Ta bort den (`_shared/meta_test_accounts.ts`, `lib/marketing/test-session.ts`, `metaTestMode` och testerna, och kör `set-test-accounts.ps1 -Clear`) först när testdatabasen inte längre har riktiga uppgifter, eller när spårningen i test stängs av för gott.

## D. Avslut

- Spårningen stängs av i test efter testerna, om du inte säger något annat.
- Testkontona avslutas på kontosidan (Avsluta kontot), och testprenumerationerna avslutas i Stripes testläge.
- Resultatet förs in i [meta-conversions.md](meta-conversions.md) under "Testresultat".
