# Meta Pixel och Conversions API för Tacticsboard

**Status 2026-11-28:** byggt, granskat och provat lokalt. Testmiljön har ett eget dataset, och driftsättningen i test är förberedd men väntar på ditt godkännande. Inget är committat. Produktionen är orörd.

**Dataseten:**

| Miljö | Dataset | Id | Testkod |
|---|---|---|---|
| Produktion | Teamzone Web | `1165728329270371` | ingen, aldrig |
| Test | Teamzone Web - Test | `2734767356957604` | `TEST44597` |

Spärren gäller åt båda hållen, i både klient och server: produktionen skickar bara till produktionsdatasetet, och ingen annan miljö skickar någonsin dit (se "Testmiljön").

**Läget i testmiljön (A1–A5 och A4b klara och kontrollerade 2026-11-28):**
- **Supabase-testprojektet** (`hgcshgunvooyudvrcpig`):
  - `META_TRACKING_ENABLED=false`.
  - Hemligheterna: `META_PIXEL_ID=2734767356957604`, `META_TEST_EVENT_CODE=TEST44597`, `META_GRAPH_API_VERSION=v25.0`, `META_ACCESS_TOKEN` och `META_WORKER_TOKEN`, och Vault `meta_worker_token`.
  - Migrationerna `20270427090000`, `20270428090000` och `20270429090000` är körda och loggade. Det finns sex tabeller med RLS och tre cron-jobb.
  - De nya versionerna av `meta-conversions`, `stripe-webhook` och `tacticsboard-billing` är driftsatta.
- **A4:** tokenkontrollen via Vault-token gav HTTP 200, `tokenValid: true` och `datasetConfirmed: true` (via Dataset Quality API). Att svaret var 200 visar att Vault-token och `META_WORKER_TOKEN` är samma.
- **A4b:** en syntetisk InitiateCheckout (`tz_a4fb0aae448c48a1966320ff20e3176f`) togs emot av Meta för datasetet `2734767356957604` med `TEST44597`. Den köades inte.
- **Webtools på testadressen** har testdatasetets id, men `metaPixelId: null` eftersom spårningen är av. Provat med "ja"-cookie, `fbclid` och navigering över elva sidor: ingen pixel, inga anrop till Meta, inga Meta-cookies.
- **Produktionen är orörd** (kontrollerat): inga Meta-hemligheter, senaste migrationen är `20270426090000`, ingen utkorg, inga Meta-jobb, ingen `meta-conversions`, och Webtools är utan pixel.

## Kort om lösningen

- **Bara Tacticsboard, bara med samtycke.** Pixeln är aktiv bara på `/`, `/tacticsboard`, `/appar/tacticsboard`, `/logga-in` och `/konto`. På alla andra sidor är den återkallad och kastar varje anrop, även om den laddades tidigare under besöket.
- **En central väg till Meta.** All kontakt med Conversions API går via Edge-funktionen `meta-conversions` och `_shared/meta_capi.ts`. Åtkomsttoken finns bara där.
- **Utkorg i databasen** (`internal.meta_events`) för det servern vet: registrering, provperiod, checkout, prenumeration och köp. Den ger idempotens, återförsök, samtyckeskontroll precis innan något skickas, och Stripe väntar aldrig på Meta.
- **Inget parallellt flöde.** Betalning, provperiod, inloggning och åtkomst är oförändrade. Cookiebannern är ny, eftersom Webtools inte hade något samtyckessystem.

## Händelserna: exakt när de skickas

| Händelse | När | Varifrån | event_id | Värde |
|---|---|---|---|---|
| ViewContent | En utloggad besökare med samtycke visar produktsidan. En gång per sidvisning. | Pixel och server (direkt, inte via utkorgen) | Slumpas i webbläsaren, samma i båda | – |
| CompleteRegistration | Personen kommer tillbaka via bekräftelselänken (`/logga-in?konto=bekraftat`). Servern kräver ett Webtools-konto (`signup_app = webtools`) med bekräftad adress, högst 3 dagar gammalt, och ingen tidigare rapport. Registreringar i TeamZone-appen räknas aldrig. | Servern köar, pixeln får serverns id | `tz_…` | – |
| StartTrial | `api.start_tacticsboard_trial` har startat provperioden. Servern kräver en provperiod som är högst ett dygn gammal. En gång per person. | Servern köar, pixeln får serverns id | `tz_…` | – |
| InitiateCheckout | `tacticsboard-billing` har skapat en giltig Stripe Checkout-session. | Servern köar, pixeln skickas innan sidan går till Stripe | `tz_…`, en per checkout | Stripes pris minus kupong, med moms |
| Subscribe | Första betalda fakturan (`invoice.paid`, belopp > 0) för en prenumeration, direkt eller efter provperioden. En gång per prenumeration. | Bara server | `tz_…` | Faktiskt betalt belopp |
| Purchase | Samma första betalda faktura. Förnyelser bara om `META_TRACK_RENEWALS=true`. | Bara server | `tz_…` | Faktiskt betalt belopp, `order_id` = faktura-id |

**Händer innan besökaren har svarat:** sker registreringen eller provperioden innan bannern är besvarad (till exempel när bekräftelselänken öppnas i en annan webbläsare) väntar händelsen i fliken. Den skickas om besökaren säger ja, och kastas vid nej. Servern kontrollerar den fortfarande.

**Blir ingenting:** en faktura på 0 kr (provperioden), misslyckade betalningar, `checkout.session.completed`, Stripes testbetalningar i produktion, upprepade eller omkastade webhooks.

**Purchase och Subscribe samtidigt:** den första betalningen ger båda med samma värde. Optimera på en av dem (förslag: Purchase), annars räknas värdet dubbelt i ROAS. `META_TRACK_RENEWALS` bör vara av: förnyelser beror inte på annonsen och blåser upp ROAS.

## Deduplicering och idempotens

- Pixel och server använder samma `event_name` och samma `event_id`. För verifierade händelser skapar servern id:t och ger det till webbläsaren.
- Subscribe och Purchase skickas bara från servern. Ingen konstgjord webbläsarhändelse.
- Utkorgen har en unik nyckel per affärshändelse. En upprepad webhook eller omladdad sida ger samma rad och samma id. Ett återförsök behåller `event_id` och `event_time`.
- `internal.tacticsboard_first_payments` minns den första betalda fakturan per prenumeration, så att en förnyelse aldrig tas för en ny prenumerant.
- En webhook som kommer igen efter att utkorgsraden rensats (30 dagar) köas inte. Betalningen är då äldre än 7 dagar, och sådana händelser köas aldrig (Meta tar inte emot dem).

## Samtycke

- **Enheten:** cookien `tz_consent` sparar valet, policyversionen och tidpunkten (nödvändig, 6 månader). Inget är förvalt, "Nej tack" och "Ja" är likvärdiga, och "Cookieinställningar" i sidfoten öppnar frågan igen.
- **Kontot:** `internal.marketing_consents` har kontots senaste val med tidpunkt. Webbläsaren skickar tidpunkten för sitt val, och **det nyaste valet vinner**. Ett gammalt "ja" på datorn skriver aldrig över ett senare "nej" från mobilen. Datorn får kontots nyare "nej" tillbaka och slutar spåra.
  - Ett "ja" från en annan enhet sätter aldrig cookies på den här enheten. Cookiesamtycke gäller per enhet, så enheten frågar själv.
- **Servern kontrollerar även** policyversionen (`internal.marketing_policy_version()`) och att valet är högst 182 dagar gammalt, precis som cookien. Varje köad händelse kontrolleras, även Stripes, och utkorgen kontrolleras igen precis innan något skickas.
- **Utloggning och byte av konto:** ett val som gjorts utloggad tas över av det första konto som loggar in. Loggar ett annat konto in på samma enhet frågas det igen och ärver inte valet. Efter utloggning gäller enhetens val bara de publika sidorna.
- **Återkallat samtycke:** pixeln återkallas, `_fbp` och `_fbc` tas bort, den sparade landningen och väntande händelser i fliken tas bort, attributionen raderas i databasen och köade händelser avbryts. En senare betalning från Stripe köas inte. **Det som redan har skickats till Meta raderas inte** av detta.
- **Kända minderåriga** (kopplade till en klubbmedlem under 18 år) spåras aldrig. Se "Minderåriga" nedan.

## Kunduppgifter till Meta

| Fält | ViewContent | Övriga | Hur |
|---|---|---|---|
| client_ip_address, client_user_agent | ja | ja | Från webbläsarens egen förfrågan. Webhooken använder det personen senast hade med samtycke, högst 30 dagar gammalt, aldrig Stripes. |
| fbp, fbc | ja | ja | Pixelns cookies. fbc byggs enligt Metas dokumentation (`fb.1.<ms>.<fbclid>`) bara från ett verkligt fbclid. fbp skapas aldrig av oss. |
| em | – | ja | Trimmad, gemener, SHA-256. Hashas när den skickas och sparas aldrig. |
| external_id | – | ja | Profilens id, SHA-256. Hashas när den skickas och sparas aldrig. |

Inga telefonnummer, namn, födelsedatum, kön, adresser, lag- eller klubbuppgifter. `event_source_url` skickas utan frågesträng.

## Lagring och motivering

| Uppgift | Var | Hur länge | Varför just så länge |
|---|---|---|---|
| IP-adress, user agent | `internal.marketing_attribution` | 30 dagar från senaste besöket med samtycke, sedan tömda | Behövs bara för att Meta ska kunna matcha en händelse med besöket. 30 dagar täcker provperioden (7 dagar) och första betalningen. |
| fbc (annonsklick) | samma | 90 dagar från senaste annonsklick | Metas tidsfönster för klick och `_fbc`-cookiens livslängd |
| fbp | samma | 90 dagar | `_fbp`-cookiens livslängd |
| UTM-parametrar | samma, och localStorage (`tz-marketing-landing`) | 90 dagar | Samma attributionsfönster som klicket. Värden med `@` sparas aldrig. |
| Köade händelser | `internal.meta_events` | IP, user agent, fbc och fbp töms så fort händelsen är skickad eller avbruten. Raden (profil-id, händelse, belopp, faktura-id) tas bort efter 30 dagar. | Spårbarhet vid fel och återförsök. Meta tar inte emot äldre än 7 dagar. |
| Hashad e-post, hashat external_id | – | Sparas aldrig | Räknas fram i Edge-funktionen precis innan något skickas |
| Samtycket | `internal.marketing_consents` | Så länge kontot finns, gäller i 182 dagar | Visar vad personen valt och när |
| Första betalningen | `internal.tacticsboard_first_payments` | Så länge kontot finns | Bara hashar av Stripes id:n, inga personuppgifter |

Rensningen körs varje natt (`marketing-retention`, 04:23). Allt tas bort direkt när kontot avslutas (`on delete cascade`). Tabellerna har RLS och inga rättigheter för `anon` eller `authenticated`.

## Testmiljön

- **Meta räknar testhändelser.** Enligt Metas dokumentation sorteras händelser med `test_event_code` inte bort: de används för mätning och målgrupper. Testhändelser till produktionsdatasetet förorenar det, även med testkod.
- **Därför en hård spärr åt båda hållen**, i klient och server:
  - Webtools (`lib/marketing/environment.ts`): med `WEBTOOLS_ENV=production` ges bara `1165728329270371` ut. Utan den ges allt **utom** det id:t ut. `WEBTOOLS_ENV=production` står bara i `apphosting.production.yaml`.
  - Edge (`_shared/meta_capi.ts`, `datasetAllowed`): med `TEAMZONE_ENV=production` skickas bara till `1165728329270371`. Utan den skickas aldrig dit. Det gäller även tokenkontrollen.
  - Testmiljön har ett eget dataset, "Teamzone Web - Test" (`2734767356957604`). Det står i testprojektets `META_PIXEL_ID` och i `webtools/apphosting.yaml`, och produktionen vägrar det.
- **Kontroll av token utan händelser** (rättad 2026-11-28, se "Tokenkontrollen" nedan): installationsskriptet lokalt, och `meta-conversions` med `{"action":"check_dataset"}` (`internal.invoke_meta_dataset_check()`) på servern, gör samma tre läsanrop. Inget av dem skickar en händelse eller anropar produktionsdatasetet.

### Tokenkontrollen

**Felet 2026-11-28:** skriptet läste datasetobjektet (`GET /2734767356957604?fields=id,name`) och fick HTTP 400. Det var fel metod.
- Enligt Metas dokumentation får en token som skapas i Events Manager för Conversions API skicka händelser till sitt dataset, och med Dataset Quality API även läsa kvalitetsdata. Att läsa själva datasetobjektet är inte en dokumenterad rättighet.
- En ogiltig token ger i stället HTTP 401 med kod 190. Det är provat med en påhittad token mot `/me`.
- HTTP 400 talar alltså för en giltig token utan läsrätt. Det nya skriptet visar Metas exakta kod och underkod.

**Vad som går att kontrollera utan händelse:**

| Anrop | Vad det visar | Token bara för Conversions API | Med Dataset Quality API |
|---|---|---|---|
| `GET /me?fields=id` | Att token är giltig (kod 190 = ogiltig eller utgången) | Väntas fungera | Fungerar |
| `GET /dataset_quality?dataset_id=…` | Att token når testdatasetet | Nekas (väntat) | Bekräftar datasetet |
| `GET /{testdataset}?fields=id,name` | Att token når testdatasetet | Nekas (väntat, ditt 400) | Beror på rättigheterna |

- Meta dokumenterar inget valideringsläge för Conversions API, och händelser med testkod räknas.
- `debug_token` kräver en app-token, som Events Manager-flödet inte ger.
- En token bara för Conversions API kan alltså inte knytas till testdatasetet utan en händelse. Det bekräftas av den första testhändelsen till "Teamzone Web - Test" med koden `TEST44597`, som ett eget steg med ditt godkännande (A4b i [meta-conversions-e2e.md](meta-conversions-e2e.md)).

**Felutskriften:** skriptet visar HTTP-status, Metas `message`, `type`, `code`, `error_subcode` och `fbtrace_id`. Token, allt som liknar en Meta-token (`EA…`) och parametrar som `access_token=` och `input_token=` byts mot `[token]` eller `[removed]`. Servern returnerar bara koder som `meta_100_33`, aldrig meddelanden.
- `META_TEST_EVENT_CODE` skickas aldrig när `TEAMZONE_ENV=production`. Stripes testbetalningar köas bara när en testkod är satt.
- **Kontroll av projektet:** `hgcshgunvooyudvrcpig` är testprojektet. Det används av `webtools/apphosting.yaml` (testbackenden) och `.claude/launch.json`. Produktionen är `zfxcblgnemuenaqjkaic` (`webtools/apphosting.production.yaml`). Supabase CLI märker båda som "production", vilket inte säger något om vilket projekt det är.
- Automatiska tester använder ett mockat Meta. Inget test anropar Meta.

## Säkerhet i meta-conversions

| Fråga | Läge |
|---|---|
| JWT avstängd i gatewayen | Medvetet: ViewContent är anonym och pg_cron har ingen JWT. Funktionen kontrollerar själv användarens token (`auth.getUser`) för allt utom ViewContent och avvisar anonyma gästkonton. |
| Origin | Bara Webtools ursprung (produktionen och `TEAMZONE_EXTRA_WEB_ORIGINS`). Det stoppar andra webbplatser men inte ett skript som förfalskar huvudet. Därför verifieras allt som räknas på servern. |
| Rate limiting | Nytt: 30 förfrågningar per minut och adress, 10 per minut och konto. Räknas per Edge-instans och är därför ett skydd mot loopar och enskilda skript, inte mot en distribuerad attack. |
| Förfalskade konverteringar | Webbläsaren kan inte skicka Purchase, Subscribe eller InitiateCheckout, och inte heller något pris (strikt fältlista). CompleteRegistration och StartTrial kontrolleras mot databasen och räknas en gång per konto. **Kvarstår:** ViewContent kan skickas av vem som helst som efterliknar Webtools, upp till gränsen. Det påverkar bara visningsstatistiken. |
| IP-adressens ursprung | Sista posten i `X-Forwarded-For`, som plattformen lägger till (samma som inloggningens gränser). Klientens egna poster ignoreras. |
| Utkorgen | Bara `service_role`. Arbetaranropet kräver en token som jämförs i konstant tid. |
| Egen arbetartoken | Nytt: `META_WORKER_TOKEN` (Edge) och `meta_worker_token` (Vault) ersätter `SUPPORT_WORKER_TOKEN`. En läcka av den ena når inte längre den andra. |
| Loggar | Bara `sanitizedLog` med godkända fält: händelsenamn, felkod (`meta_100`, `http_503`) och antal försök. Aldrig payload, e-post, IP-adress, token eller Metas felmeddelande. Token skickas i anropets body, inte i adressen. |

## Stripe och återförsök

- Webhooken skriver bara till utkorgen och anropar aldrig Meta. Fel hos Meta hanteras av arbetaren med återförsök (efter 1, 5 och 30 minuter och 2 timmar, därefter `failed`).
- **Databasfel** när en `invoice.paid` sparas ger nu **HTTP 500** under händelsens första dygn, så att Stripe försöker igen och ingen betalningskonvertering går förlorad vid ett kort avbrott. Efter ett dygn ges den upp med 200 och loggas. Det hindrar att webhooken, som betalningarna hänger på, fortsätter att fela i dagar på grund av marknadsföring. Stripe stänger av en endpoint först efter flera dagars fel.
- Andra händelser än Tacticsboards `invoice.paid` går precis som förut. Betalning, prenumeration och åtkomst påverkas inte.
- **Återställning efter Stripes dygn.** `meta-conversions` läser en gång om dygnet (05:17, `meta-invoice-recovery`) Stripes `invoice.paid`-händelser från de senaste sex dagarna. Stripe sparar händelserna i 30 dagar, och Meta tar emot högst 7 dagar gamla. Varje händelse går genom samma databasfunktion som webhooken.
  - **Inga dubbletter:** varje faktura beslutas en gång (`internal.tacticsboard_processed_invoices`, bara hashar). Återställningen rör alltså bara fakturor som verkligen gick förlorade, och samma unika nycklar som förut gäller.
  - **Samtycket kringgås inte:** en faktura som redan beslutades medan samtycket saknades eller kontot var spärrat väcks aldrig till liv. En förlorad faktura kontrolleras mot samtycke och spärr som vanligt, när den återställs.
  - **Gränsen:** en betalning äldre än 7 dagar köas aldrig.
  - Körs bara när spårningen är på. Med `x-teamzone-worker-token` och `{"action":"recover_invoices"}` kan den också köras för hand.

## Minderåriga

**Beslut 2026-11-28:**
- Ingen åldersfråga och ingen 18-årskryssruta, varken i cookiebannern eller vid registreringen. Bannern förblir enkel, med likvärdiga knappar för att acceptera och neka.
- Inga ytterligare åldersuppgifter samlas in, och ingen ålderskontroll införs utan ditt uttryckliga godkännande.
- Marknadsföringen riktas till vuxna fotbollstränare. Annonserna riktas till personer som är 18 år eller äldre.
- Inga anpassade målgrupper byggs till en början på registreringar eller provperioder. Det finns dock ingen teknisk spärr mot det, så det kan göras senare utan kodändring.

**Skydden som finns:**
- Kända minderåriga spåras aldrig:
  - konton som är kopplade till en klubbmedlem under 18 år, enligt födelsedatum eller födelseår som klubben redan har registrerat
  - **nytt:** konton som är kopplade till en klubbmedlem som har en aktiv vårdnadshavare (`core.guardian_relations`), även utan födelsedatum
- **Nytt: supportens spärr** (se nedan) stoppar all spårning för ett konto.
- Ingen spårning på interna sidor eller sidor med klubb-, lag- eller spelaruppgifter (editorn, delade tavlor, livelektioner, enkäter, bokningar, turneringar och support).
- Ingen pixel och inget Conversions API utan giltigt samtycke.
- Inga uppgifter om lag, klubb, spelare eller vårdnadshavare skickas till Meta, bara fälten under "Kunduppgifter till Meta".

**Metas villkor** ([villkor för företagsverktyg](https://www.facebook.com/legal/technology_terms), gäller från 3 november 2025, avsnitt 1): ni garanterar att inte dela data med Meta som ni vet, eller rimligen borde veta, kommer från eller rör barn under 13 år. Facebook kräver att användaren är minst 13 år ([användarvillkoren](https://www.facebook.com/terms), avsnitt 3.1). Metas annonsregler om tonåringar och åldersinriktning gick inte att läsa automatiskt 2026-11-28 och är inte kontrollerade. Läs dem i Ads Manager och i [annonsstandarderna](https://transparency.meta.com/policies/ad-standards/).

**Kvarvarande risk:** en minderårig som registrerar sig för Tacticsboard på egen hand, och som inte är kopplad till en klubbmedlem med registrerat födelsedatum eller födelseår, går inte att känna igen. Säger den personen ja till cookies spåras den som en vuxen, med hashad e-post och kund-id. Risken bedöms som låg, eftersom produkten och annonserna riktas till vuxna tränare och eget konto med egen e-post krävs. Den är dock inte noll, och Metas krav gäller det ni "rimligen borde veta". Det som kommer fram måste därför kunna stoppas.

**Supportens spärr** (byggd, inte körd eller driftsatt):
- `api.support_set_marketing_block(target_email, blocked, reason)` spärrar eller häver spärren för ett konto, och `api.support_marketing_block_status(target_email)` visar läget. Bara aktiva supportadministratörer (`internal.actor_is_support_admin()`) kommer åt dem. Alla andra får `not_found`, och anonyma når dem inte alls.
- En motivering på 5–500 tecken krävs. Varje ändring loggas i `audit.command_events` (`support.marketing_blocked` eller `support.marketing_unblocked`) med motiveringen, utan e-postadress.
- **Spärren** stoppar Conversions API direkt, också för Stripes betalningar. Den avbryter allt som väntar i kön och raderar attributionen.
  - Webbläsaren får beskedet nästa gång personen är inloggad på en enhet. Där stoppas pixeln, Metas cookies tas bort och spärren sparas på enheten (`tz-marketing-blocked`), så att pixeln är av även efter utloggning.
  - Kvarvarande lucka: på en enhet där personen inte loggar in efter spärren kan pixeln fortfarande gå för anonyma besök, utan e-post och kund-id.
- **Att häva spärren** gör bara att personens eget samtycke gäller igen. Det som avbröts väcks inte till liv.
- **Gränssnitt:** det finns inget än. Supporten kör funktionen i SQL Editor som sig själv, eller så läggs en knapp till på supportsidan senare. I SQL Editor körs den som `postgres`, och då stoppar behörighetskontrollen anropet. Från supportsidan, med supportadministratörens inloggning, fungerar den.

**Övriga skydd utan kod** (ditt beslut, enligt ovan):
- Annonserna riktas till 18 år och äldre i Ads Manager.
- Inga anpassade målgrupper på registreringar eller provperioder till en början.
- Tacticsboards villkor och integritetspolicy säger att tjänsten riktar sig till vuxna fotbollstränare, utan någon obligatorisk åldersgräns (se policyförslaget).

**Inte infört:** identifierad data bara för betalande, och alla former av åldersfråga.

## Filer

**Nya:** `supabase/migrations/20270427090000_meta_conversions.sql`, `supabase/migrations/20270428090000_meta_conversions_review.sql`, `supabase/migrations/20270429090000_marketing_minors_and_blocks.sql`, `supabase/migrations/20270430090000_meta_event_keys_per_account.sql`, `supabase/functions/_shared/{meta_capi,meta_browser,meta_stripe,meta_test_accounts}.ts`, `supabase/functions/meta-conversions/{index,recovery}.ts`, `ops/meta/install-test-secrets.ps1`, `ops/meta/meta-helpers.ps1`, `ops/meta/e2e-server-checks.sql`, `ops/meta/remove-test-event.sql`, `ops/meta/set-test-accounts.ps1`, `supabase/seeds/meta_e2e_minor.sql`, `docs/implementation/meta-conversions-e2e.md`, `supabase/functions/tacticsboard-billing/marketing.ts`, `webtools/lib/marketing/{consent,scope,attribution,events,meta-pixel,environment,test-session}.ts`, `webtools/components/marketing/{marketing,consent-banner}.tsx`, `webtools/lib/i18n/en/marketing.ts`, och testerna `supabase/functions/tests/meta_capi_test.ts`, `supabase/functions/tests/meta_test_accounts_test.ts`, `supabase/tests/meta_conversions.local.mjs` och `webtools/tests/marketing.test.ts`.

**Ändrade:** `ops/secret_inventory.json` (namnen, utan värden), `supabase/functions/stripe-webhook/index.ts`, `supabase/functions/tacticsboard-billing/index.ts`, `supabase/config.toml`, `webtools/app/layout.tsx`, `components/shell.tsx`, `components/account.tsx`, `components/sign-in.tsx`, `components/tactics/use-tacticsboard-access.ts`, `TacticsboardEntry.tsx`, `TacticsProductPage.tsx`, `app/api/config/route.ts`, `next.config.ts`, `app/globals.css`, `apphosting.yaml`, `apphosting.production.yaml`, `lib/i18n/en/index.ts` och `.claude/launch.json` (`webtools-meta-local` med ett påhittat pixel-id).

**Migrationernas nummer:** `20270427090000`, `20270428090000` och `20270429090000` följer på den senaste, `20270426090000_tactics_starter_boards`. Repot numrerar framåt med 2027-datum, så numren är avsiktliga.

## Miljövariabler

**Supabase Edge, produktionen** (`zfxcblgnemuenaqjkaic`):
- `META_PIXEL_ID=1165728329270371`
- `META_ACCESS_TOKEN` (du lägger in den)
- `META_GRAPH_API_VERSION=v25.0`
- `META_WORKER_TOKEN` (ny, lång slumpad sträng, samma som Vault `meta_worker_token`)
- `TEAMZONE_ENV=production`
- `META_TRACKING_ENABLED=false` tills du säger ja
- Ingen `META_TEST_EVENT_CODE`, ingen `META_TRACK_RENEWALS`.

**Supabase Edge, test** (`hgcshgunvooyudvrcpig`):
- `META_PIXEL_ID=2734767356957604` (satt)
- `META_TEST_EVENT_CODE=TEST44597` (satt)
- `META_GRAPH_API_VERSION=v25.0` (satt)
- `META_TRACKING_ENABLED=false` (satt, tills du säger ja)
- `META_ACCESS_TOKEN` för testdatasetet, utan Dataset Quality API (skriptet)
- `META_WORKER_TOKEN` och Vault `meta_worker_token` (skriptet)
- Inte `TEAMZONE_ENV=production`.

Namnen, utan värden, finns i `ops/secret_inventory.json`.

**Simulerad störning (bara i test):** `META_SIMULATE_OUTAGE=true` skickar utkorgen till `graph.facebook.invalid`, en adress som aldrig går att slå upp. Workern får då ett nätverksfel och försöker igen, och token lämnar aldrig servern. Brytaren ignoreras i produktionen och ska vara borttagen utom under scenario 19 (se meta-conversions-e2e.md). En ogiltig API-version duger inte som störning: Meta svarar kod 2500, och händelsen blir då `failed` för gott.

**Graph API-versionen:** `v25.0` är standard. Conversions API följer Graph API:s cykel med minst två års stöd, och v25.0 gäller till 29 juli 2028 enligt Metas versionstabell. Senaste versionen är v27.0 (4 november 2026). Byt med `META_GRAPH_API_VERSION` utan kodändring.

**Webtools (App Hosting):**
- Produktionen: `WEBTOOLS_ENV=production`, `META_PIXEL_ID=1165728329270371` (vid bygget, för CSP) och `META_TRACKING_ENABLED=false`, i `apphosting.production.yaml`.
- Test: `META_PIXEL_ID=2734767356957604` (vid bygget, för CSP) och `META_TRACKING_ENABLED=false`, i `apphosting.yaml`. Ingen `WEBTOOLS_ENV`.

## Det här gör du

Klart: testadressen är utan spårning, testdatasetet är skapat och testprojektet har dess id.

Kvar, i ordning (detaljer i [meta-conversions-e2e.md](meta-conversions-e2e.md)):
1. **Installera token:** kör `ops\meta\install-test-secrets.ps1` (A1). Skriptet frågar dolt efter token och kontrollerar den mot testdatasetet utan att skicka händelser.
2. **Godkänn driftsättningen i test** (A2–A5): migrationerna, de tre funktionerna och Webtools. Spårningen förblir av.
3. **Lägg till `invoice.paid`** på Stripe-webhooken i testläge (A6).
4. **Godkänn aktiveringen i test** (A7) och gör end-to-end-testerna (B) tillsammans med mig.
5. Uppdatera integritetspolicyn och villkoren (förslag nedan) innan produktionen.
6. Säg ja till produktionen per steg.

## Förslag till integritetspolicyn

Avsnitt 9 säger i dag att inga cookies används för marknadsföring. Det måste ändras innan spårningen slås på i produktion. Förslag:

> **9. Cookies, lokal lagring och marknadsföring**
>
> *Nödvändigt.* Webtools sparar din inloggning, dina inställningar och ditt val om cookies (cookien `tz_consent`, 6 månader) i din webbläsare. Det krävs för att tjänsten ska fungera.
>
> *Marknadsföring, bara om du säger ja.* På Tacticsboards sidor (produktsidan, inloggning och konto) använder vi då Meta Pixel och Metas Conversions API. Ändamålet är att mäta och förbättra våra annonser för Tacticsboard på Facebook och Instagram. Då gäller följande:
> - Meta sätter cookierna `_fbp` och `_fbc` (90 dagar).
> - Vi sparar i din webbläsare (localStorage, `tz-marketing-landing`, 90 dagar) och hos oss vilken annons eller kampanj du kom från: Metas klick-id (fbclid) och kampanjtaggar (utm_source, utm_medium, utm_campaign, utm_content och utm_term).
> - Vi delar med Meta att du har visat produktsidan, skapat konto, startat provperioden, påbörjat ett köp eller betalat (med belopp och valuta), din IP-adress och webbläsare, Metas cookie-id och, om du har ett konto, din e-postadress och ett kund-id i hashad form. En hashad uppgift är fortfarande en personuppgift.
> - Vi spårar inga sidor med lag-, klubb- eller spelaruppgifter.
> - Tacticsboard och vår marknadsföring riktar sig till vuxna fotbollstränare, och våra annonser visas för personer som är 18 år eller äldre. Vi spårar aldrig personer som vi vet är under 18 år. Är du under 18 år, eller tror du att ett konto tillhör ett barn, kontakta support@teamzoneapp.se, så stänger vi av marknadsföringen för kontot.
>
> *Rättslig grund.* Ditt samtycke (artikel 6.1 a i dataskyddsförordningen och 9 kap. 28 § lagen om elektronisk kommunikation).
>
> *Ändra dig.* Du kan återkalla samtycket när som helst under "Cookieinställningar" längst ner på sidan. Då slutar vi skicka uppgifter till Meta, Metas cookies tas bort, och det vi sparat om var du kom ifrån raderas. Uppgifter som redan har skickats till Meta raderas inte av att du återkallar. Dem kan du be Meta om, eller oss om att begära.
>
> *Hur länge.* Uppgifter om var du kom ifrån sparar vi i högst 90 dagar, din IP-adress och webbläsare i högst 30 dagar, och de händelser som väntar på att skickas i högst 30 dagar.
>
> *Mottagare.* Meta Platforms Ireland Limited.
> - För insamlingen och överföringen till Meta är vi och Meta gemensamt personuppgiftsansvariga (artikel 26). Meta ansvarar självständigt för sin egen behandling därefter, enligt [Metas integritetspolicy](https://www.facebook.com/privacy/policy/).
> - När Meta matchar och mäter för vår räkning är Meta vårt personuppgiftsbiträde.
> - Fördelningen av ansvaret står i Metas [villkor för företagsverktyg](https://www.facebook.com/legal/technology_terms) och [tillägg för personuppgiftsansvariga](https://www.facebook.com/legal/controller_addendum).
> - Meta kan föra över uppgifter till USA. Hur överföringen skyddas står i villkoren.
>
> *Dina rättigheter.* Du har rätt att få veta vilka uppgifter vi har om dig, få dem rättade eller raderade, invända mot och begränsa behandlingen, få ut dem (dataportabilitet) och klaga hos Integritetsskyddsmyndigheten (imy.se). Mot Meta utövar du rättigheterna för Metas egen behandling direkt hos Meta. För den gemensamma delen kan du vända dig till oss eller till Meta.

Lägg också till Meta under "Leverantörer och mottagare", och en motsvarande engelsk text på `/en/privacy`.

**Förslag till Tacticsboards villkor** (`public-site/app/villkor/tacticsboard`), en mening under vem tjänsten är till för:

> Tacticsboard är gjort för vuxna fotbollstränare och ledare, och vår marknadsföring riktar sig till vuxna.

Texten inför ingen åldersgräns och ingen kontroll.

**Kontrollerat mot Metas sidor 2026-11-28:**
- *Villkoren för företagsverktyg* (gäller från 3 november 2025):
  - För händelsedata är ni och Meta Platforms Ireland gemensamt personuppgiftsansvariga för insamling och överföring.
  - Tillägget för personuppgiftsansvariga ingår genom hänvisning.
  - För matchning och mätning är Meta biträde enligt Metas [villkor för databehandling](https://www.facebook.com/legal/terms/dataprocessing).
  - Meta får spara händelsedata i högst två år.
  - Ni ska se till att samtycke finns innan Metas cookies sparas eller läses.
- *Ej verifierat:* tilläggets egen text och integritetspolicyns innehåll gick inte att läsa automatiskt (sidorna returnerade ingen text). Läs dem själv innan du publicerar. Villkoren nämner inte uttryckligen dataskyddsramverket eller standardavtalsklausulerna, så policytexten säger bara att skyddet står i villkoren.

## Juridiska frågor du behöver bedöma

- Godkänn villkoren för företagsverktyg och tillägget i Business Manager, och läs Metas villkor för databehandling.
- Överföringen till USA: bedöm vilket skydd Metas villkor ger och om det räcker.
- Samtycket ska vara frivilligt. Bannern blockerar inget, och "nej" fungerar fullt ut.
- Minderåriga: den kvarvarande risken och förslagen står under "Minderåriga". Ingen ålderskontroll är beslutad.
- En konsekvens- eller intresseavvägning för annonsmatchning med hashad e-post.
- Juridisk granskning av bannerns och policyns ordalydelse.
- Ingen implementation garanterar i sig att GDPR följs.

## Granskningen 2026-11-28: resultat

| Punkt | Fanns risken? | Åtgärd |
|---|---|---|
| 1. Pixel vid SPA-navigering | **Ja, två fel.** (a) Ett pixelanrop på en intern sida hölls kvar av den återkallade pixeln och skickades när man kom tillbaka till en spårad sida. (b) Tillbaka på en spårad sida räknades ingen ny PageView. Vår egen kod anropade aldrig pixeln på interna sidor, och inget nätverksanrop gick därifrån. | Pixeln återkallas utanför spårade sidor, och varje anrop där kastas i stället för att hållas kvar. `allowDuplicatePageViews` är på, eftersom vi själva räknar en gång per navigering. Provat med uppfångade och blockerade nätverksanrop: 0 anrop från editorn, demo, support, live, delade tavlor, biblioteket och enkäter, även vid direkta `fbq`-anrop. |
| 2. Samtycke mellan enheter | **Ja.** Datorns gamla "ja" skrevs över mobilens senare "nej" på servern. Byte av konto på samma enhet ärvde valet. Servern kontrollerade varken giltighetstid eller policyversion. | Det nyaste valet vinner. Ett nyare "nej" förs tillbaka till enheten. Varje konto äger sitt val på enheten. Servern kräver policyversion och högst 182 dagar. |
| 3. Minderåriga | Delvis: bara kända minderåriga utesluts. Okänd ålder är en kvarvarande risk. | Beslut: ingen åldersfråga. Byggt: konton med vårdnadshavare utesluts, och supporten kan spärra (Pixel och CAPI). |
| 4. Testmiljön | **Ja.** Testhändelser till produktionsdatasetet räknas av Meta, även med testkod. Testmiljön var konfigurerad med produktionens id. | Spärr i Webtools och Edge, produktions-id:t bara i produktionsfilen. Ett eget testdataset behövs. |
| 5. Edge-säkerhet | Delvis: ingen rate limiting, delad arbetartoken. Autentisering, validering, IP-ursprung, utkorgens åtkomst och loggar var redan rätt. | Rate limiting, egen `META_WORKER_TOKEN`. ViewContent kan fortfarande förfalskas (låg påverkan). |
| 6. Stripe | **Ja.** Ett databasfel gav 200 och förlorade konverteringen för gott. Upprepade webhooks efter rensningen var redan skyddade av 7-dagarsgränsen. | 500 under första dygnet, därefter 200, och en daglig återställning från Stripe för det som ändå gick förlorat. Varje faktura beslutas en gång, så återställningen ger inga dubbletter och väcker inget som stoppades av samtycke eller spärr. |
| 7. Lagring | Delvis: IP och user agent sparades 90 dagar, servern kontrollerade inte samtyckets ålder. Hashad e-post och external_id sparades aldrig. | IP och user agent 30 dagar, inaktuella värden skickas inte. Samtyckets ålder kontrolleras på servern. |
| 8. Policy | – | Kompletterat förslag ovan. |
| 9. Graph API | Nej: v25.0 stöds till juli 2028. | Dokumenterat. v27.0 är senast. |
| 9. Migrationsnumret | Nej: avsiktligt och i följd. | – |
| 9. Felet i `password_sign_in_handler_test.ts` | **Fanns inte.** Jag hade kört Deno utan `--allow-env`. Med flaggan går testet igenom. | Rättat i redovisningen. |
| 9. CompleteRegistration och StartTrial | **Ja.** De tappades när bannern inte var besvarad, vanligast när bekräftelselänken öppnas i en annan webbläsare. | Väntar i fliken på svaret. |

**Next.js:** byggkommandot rapporterar att Next.js 16.4.3 har en känd sårbarhet och avbryter första körningen; andra körningen bygger. Utskriften innehåller instruktioner till en AI-assistent om att köra ett uppgraderingskommando, och dem har jag inte följt. Uppgradering av Next.js är en separat fråga för dig.

## Testresultat (efter granskningen)

- `deno test --allow-env supabase/functions/tests/`: 71 av 71 (`meta_capi_test.ts` 22). Testerna täcker bland annat spärren åt båda hållen, att testprojektets konfiguration är av även med en token, tokenkontrollen utan händelser och återställningen. `deno check` på de tre funktionerna: utan fel.
- `node supabase/tests/meta_conversions.local.mjs` (PGlite, alla tre migrationerna): alla fall. Det täcker:
  - scenario 1–3, 6–14, 18 och 19
  - att det nyaste valet vinner, giltighetstiden och policyversionen
  - rensningen av IP och user agent, och upprepning efter rensning
  - den egna arbetartoken
  - vårdnadshavare som minderårighet, och att en avslutad vårdnad inte räknas
  - supportspärren: behörighet, motivering, okänd adress, att väntande händelser avbryts, loggning utan adress, att en spärr stoppar Stripes betalning och att en hävd spärr inte väcker något
  - återställningen: förlorad faktura återställs en gång, beslutade fakturor rörs inte, och en betalning äldre än 7 dagar köas inte
- Webtools: `npm test` 344 av 344 (`marketing.test.ts` 15), `tsc --noEmit` utan fel, `next build` klart.
- Inte provat i webbläsaren: att spärrbeskedet stoppar pixeln. Det kräver att migrationen och funktionerna är driftsatta i test.
- I webbläsaren lokalt (påhittat pixel-id, alla anrop till facebook.com uppfångade och blockerade, så att inget lämnade datorn):
  - Före svaret laddas ingen pixel och sätts ingen cookie.
  - "Ja" ger ViewContent och PageView på produktsidan.
  - Interna sidor ger 0 anrop.
  - Tillbaka på produktsidan ges ViewContent och PageView, och på `/logga-in` en PageView.
  - "Nej" och återkallelse via sidfoten fungerar.
- Inte provat: riktiga anrop till Meta och Stripe (kräver testdataset och token) och scenario 15 mot det riktiga API:t. Återförsöken är provade mot ett mockat Meta.

## Dataset Quality API

Ingen övervakning är byggd. Utkorgen har det som behövs för att lägga till den senare: `state`, `attempts`, `finished_code`, `event_time` och `sent_at` per händelse ger täckning, fel, aktualitet och värden. Event Match Quality och deduplicering läses i Events Manager eller med Dataset Quality API mot dataset-id:t.
