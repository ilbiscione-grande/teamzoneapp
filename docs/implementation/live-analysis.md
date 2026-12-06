# Live Analysis – implementationsplan

Status: **steg 1a klart på test-DB** (2026-12-04, commit ddd733c):
migration `20270521090000_match_live_analysis.sql`, test
`supabase/tests/match_live_analysis.local.mjs`, `match.analysis` i
`leader_permissions.dart`. Inte på live-DB. **Steg 1b klart** (2026-12-04,
commit 5de01ad). **Steg 1c och 1d klara** (commit 3b4c77c, testmiljön
driftsatt 2026-12-05). **Steg 2a klart** (commit 805848f). **Steg 2b klart**
(commit 75a577e): migration `20270524090000` körd på test-DB, inte på
live-DB. 2a och 2b driftsatta i testmiljön 2026-12-05. **Steg 2c klart**
(commit 970f078), ingen migration. **Steg 3a klart** (2026-12-05), ingen
migration. **Steg 3b klart** (2026-12-05, commit 406acb0), ingen migration. **Steg 3c
klart** (2026-12-05, commit dd8dc04), ingen migration. **Steg 3d klart**
(2026-12-05), ingen migration; Eksjö-profilen på test-DB, inte live-DB. **Steg 3e (guidad matchstart) klart** (2026-12-05), ingen
migration. Se avsnitt 9. Underlag: kravspecifikationen
"TeamZone – Live Match Analysis" och en genomgång av den faktiska
kodbasen. Beslut som behöver fattas står sist (avsnitt 10).

---

## 1. Befintlig arkitektur (det som påverkar Live Analysis)

### Match-modulen
- Modulen `module.match_workspace` (beslutspaket 11) öppnas från
  `lib/src/features/match_workspace/match_module.dart`. En match är
  `_MatchPage` (`match_page.dart`) med tre faser i appbaren:
  **Förberedelse** (Uppställning | Matchplan), **Live** och **Efteranalys**.
- Live = `_MatchLiveView` (`match_live_view.dart`, 1 223 rader) med
  Planläge (`match_live_pitch_mode.dart`), egna knappar och Min vy
  (`match_live_counters.dart`), publik liverapportering
  (`match_live_public.dart`).
- Efteranalys = `_MatchAnalysisView` + `match_analysis_models.dart`
  (spelminuter, lagtotaler – allt härlett ur fakta, inget lagras två gånger).
- Händelsens gamla Matchläge (`features/match/match_mode_page.dart`,
  2 180 rader) använder samma backend.

### Match Space v2 (backend)
- Tabeller `core.match_workspaces`, `core.match_facts`,
  `core.match_projections`, `audit.match_commands`,
  `audit.match_fact_versions` (migration `20260815074741…` m.fl.). Ingen
  direktläsning (RLS `using(false)`); allt via `api.*`-RPC:er som anropar
  `internal.*_for_actor` (security definer).
- **Kommandomönster**: klienten skapar `p_command_id` (UUID) före anropet;
  `internal.register_match_command` gör omsändning idempotent,
  `pg_advisory_xact_lock` per event serialiserar skrivningar.
- **Matchklocka**: i workspace (`started_at`, `paused_at`,
  `paused_seconds`, `period_minutes`, `current_period`) plus
  `period_end`-fakta som ankare. `MatchSnapshot.elapsedNow()` räknar tid
  med `server_now`-offset så alla enheter visar samma matchtid.
- **Snapshot** `api.get_match_v2_snapshot` kräver bara
  `actor_can_read_event` – **spelare kan läsa alla `match_facts`**.
- **Publik live** (`20261207…public_live_match*.sql`) visar en vitlista av
  faktatyper (`goal, shot, save, penalty, card, substitution, injury`).

### Realtid
- Privat broadcast-topic `event:live:<event_id>`, endast
  "invalidate"-signaler utan data (`20260928150000_event_preparations_v1.sql`).
  Klienten debouncar 300 ms och hämtar om snapshot. RLS på topic:
  `actor_can_read_event` – alltså även spelare.
- Tacticsboard live använder egna privata topics med `realtime.send`.

### Behörigheter
- Händelsekapabiliteter via ledarmallar
  (`internal.leader_template_capabilities`): `match.plan` (förbereda),
  `match.live` (köra matchen), `match.unlock`. Huvudtränare har allt,
  assisterande `match.plan + match.live`, lagledare `match.live`.
- Modulgrind: `internal.module_allows_read/_write(club, 'module.match_workspace')`.
- Hela behörighetsområdet ska ses över senare
  (`docs/implementation/permissions-review.md`).

### Offline
- **Ingen offlinekö finns.** `shared/async/mutation_policy.dart` har en
  `queue`-policy som ingen använder; alla mutationer är `retryExplicitly`.
  Lokal lagring = `shared_preferences` (fungerar även på webb).
- Idempotenta kommando-id:n finns redan – en kö kan bygga på dem.

### Internationalisering
- `AppStrings.of(context).feature('Svensk text')` slår upp engelska i en
  map; egna strängfiler per område (`board_strings.dart`,
  `economy_strings.dart`).

### Spelidé, formationer, Tacticsboard
- **Spelidé** finns i Säsongsplanering: `TeamPrinciple` med
  `PrincipleArea` (SvFF:s åtta spelfaser i par med/utan boll) –
  `team_development_models.dart`.
- **Formationer per spelform** (3v3–11v11) i `match_formations.dart`.
- **Tacticsboard**: matchplanen har redan tavlreferenser
  (`MatchPlanBoard` med förhandsbild, öppnas via kortlänk i delad vy),
  `tactics_board_preview.dart` ritar en ram.

### Tester
- Flutter-widget/modelltester i `test/` (`match_live_test.dart`,
  `match_analysis_test.dart` …), SQL-scenarier i `supabase/tests/*.local.mjs`.

---

## 2. Integration i Match-modulen

**Förslag:** Live-fasen får två delar, på samma sätt som Förberedelse har
Uppställning | Matchplan:

```
[Förberedelse] [Live] [Efteranalys]
            Live: [Rapportering] [Analys]
```

- *Rapportering* = dagens Live, oförändrad.
- *Analys* = ny vy. Matchhuvudet (resultat, matchtid, period, status)
  återanvänds från samma `MatchSnapshot` – ingen egen klocka.
- Ledare A kan stå i Rapportering och ledare B i Analys på var sin enhet.
  På surfplatta i liggande läge kan Analys visa en kompakt
  resultatrad med mål-knappar, men full rapportering stannar i sin del.
- Efteranalys får en ny sektion **Taktisk analys** (sammanfattning,
  tidslinje, slutsatser) bredvid dagens statistik.
- Delen visas bara för den som har analysbehörighet (avsnitt 4). Spelare
  ser den aldrig.
- Händelsens gamla Matchläge (`match_mode_page.dart`) rörs inte.

All ny kod i egna filer under `lib/src/features/match_workspace/analysis_*`
(och en `analysis_strings.dart`). `match_live_view.dart` får bara den lilla
växeln – den är redan för stor.

---

## 3. Datamodell

### Grundprincip
Analysdata lagras **inte** i `core.match_facts`: snapshoten är läsbar för
spelare och publika sidor bygger på fakta. Egen lagring med egen
behörighet, kopplad till samma `event_id`.

### Tabeller (konceptuella entiteter → tabeller)

| Tabell | Innehåll | Entiteter i specen |
|---|---|---|
| `core.match_analysis_items` | En rad per registrering, append-först: `kind` = `observation`, `structure`, `insight` (möjlighet/hot), `adjustment`, `evaluation`, `pattern_review`, `window`, `summary` | MatchObservation, OpponentStructure, TacticalOpportunity/Threat, TacticalAdjustment, AdjustmentEvaluation, DetectedPattern (manuellt beslut), ObservationWindow, AnalysisSummary |
| `audit.match_analysis_item_versions` | Varje ändring/annullering, som `match_fact_versions` | Spårbarhet |
| `core.team_analysis_profiles` | Lagets profil: grundformation, formationer per skede, egna observationer, favoriter, egna responser, kommandon, trösklar, `revision` | AnalysisProfile, egna ObservationDefinition/TacticalResponse |
| `core.club_analysis_responses` (etapp 2b) | Klubbens responsbank | TacticalResponse (klubbnivå) |

`MatchAnalysis`/`AnalysisSession` behövs inte som egna tabeller: matchens
analys = alla items för `event_id`; vem som registrerat står på varje item.

### `core.match_analysis_items` (kolumner)
- `id uuid primary key` – **skapas av klienten**; insert `on conflict do
  nothing` ⇒ omsändning ger aldrig dubbletter.
- `event_id`, `team_id`, `club_id`, `kind`, `phase` (stabil nyckel, t.ex.
  `opp_build_up`), `definition_key` (t.ex. `press.first_line_two`),
  `definition_snapshot jsonb` (etikett sv/en + version vid
  registreringen – historiken ändras aldrig retroaktivt).
- Tid: `period`, `elapsed_seconds`, `display_minute` (text, "45+2"),
  `clock_source` (`match_clock` | `manual` | `device`), `recorded_at`
  (enhetens tid), `received_at` (serverns).
- `detail jsonb` – valfria fält (spelarnummer, position, sida
  vänster/centralt/höger, zon `{x,y}` 0–1 sett från vår anfallsriktning som
  `factLocation`, utfall, anteckning ≤ 280 tecken, prioritet, säkerhet).
  Valideras i SQL per `kind`.
- `related_ids uuid[]` – kopplar justering → observationer/insikt,
  utvärdering → justering, struktur → ersatt struktur.
- `status` (för justeringar: föreslagen → beslutad → kommunicerad →
  aktiv → utvärderad → avslutad/ersatt), `revision`, `state`
  (`active`/`voided`), `created_by`, `updated_by`.
- Index: `(event_id, received_at)`, `(team_id, kind)` för framtida
  motståndardatabas.

### Observations- och responsbanker
- **Generell bank i appen** som Dart-konstanter med stabila nycklar och
  version (som `liveEventKinds`), texter sv/en i `analysis_strings.dart`.
  Fungerar offline utan nedladdning. Varje item sparar ändå
  `definition_snapshot`, så att historik är oberoende av senare ändringar.
- **Lag/klubb**: egna definitioner i profil/klubbtabell med egna id:n;
  "kopiera generell" skapar en ny post med `source_key`, originalet ändras
  aldrig.
- **Regel** (TacticalResponseRule): `{triggers: [keys], min_count,
  combination: all|any, phase, window_minutes}` på responsen.

### Formationer
Lista per spelform (återanvänder `match_formations.dart` och lagets
format); 11v11-listan utökas med specens formationer, fri text tillåts.

### Integritet
Motståndarspelare anges bara med **tröjnummer**, aldrig namn.

---

## 4. Behörighetsmodell

Ny händelsekapabilitet **`match.analysis`** (beslut 2026-12-04), tillagd
på samma sätt som `player.sensitive` (`20270517090000`): i
`internal.leader_permission_catalog()`, i mallarna och i appens
`roster/leader_permissions.dart`. Mallar: huvudtränare (hela katalogen),
assisterande tränare och standard får den; lagledare och
specialisttränare får den inte. Befintliga ledare får den om de i dag har
`match.plan` (migrationen lägger till den), "Anpassad" lämnas orörd.

| Handling | Kräver |
|---|---|
| Läsa analysen | `match.analysis` + modulens läsrätt |
| Registrera/ändra observationer, strukturer | `match.analysis` + modulens skrivrätt |
| Besluta justering, halvtidsbudskap, egna slutsatser | `match.analysis` **och** `match.plan` |
| Ändra lagets analysprofil/responser | `match.analysis` **och** `match.plan` |
| Klubbens responsbank | `club.admin` |

Skäl: analysen är känslig och kan senare brytas ut till en egen modul
(Taktik & Analys); en egen kapabilitet gör att t.ex. en lagledare kan
rapportera resultat (`match.live`) utan att se taktiken, och att en
analytiker kan få analysen utan rätt att köra matchen.

- Kontroll i `internal.*_for_actor` (security definer), aldrig bara i UI.
  `api.get_match_analysis` kräver kapabilitet – **inte**
  `actor_can_read_event`, så spelare och vårdnadshavare får `not_found`.
- Publika sidor läser aldrig analystabellerna.
- Klubb- och lagisolering via `event.owning_team_id/club_id`.
- Ändra annans observation: tillåtet för samma behörighet (rätta
  felregistreringar), loggas i audit.

---

## 5. Realtid och offline

### Realtid
- **Eget privat topic** `match:analysis:<event_id>` med RLS =
  analysbehörighet. Skäl: `event:live` är läsbart för spelare – även tomma
  signaler avslöjar att analys pågår och får spelarnas klienter att hämta
  om i onödan.
- Trigger på `match_analysis_items` skickar "invalidate"; klienten hämtar
  **bara nya items** (`since`-markör = senaste `received_at`/id), inte hela
  analysen.
- Analysvyn lyssnar även på `event:live` för klocka och resultat
  (befintlig snapshot).

### Samtidighet
- Nya items kan aldrig skriva över varandra (egna id:n).
- Ändringar skickar `expected_revision`; konflikt ⇒ `PT409`
  (**inte** 40001/`serialization_failure` – PostgREST loopar, se
  CPU-larmet 2026-11-07. Obs: `save_match_buttons` använder fortfarande
  `serialization_failure`).
- Dubbletter: samma id = omsändning (ignoreras). Två ledare som
  registrerar samma beteende samma minut = två items; vyn kan **visa**
  "möjlig dubblett (2 ledare, minut 23)" och låta ledaren slå ihop, men
  inget raderas automatiskt.

### Offline (grundskydd redan i etapp 1)
- **Utkorg** per event i `shared_preferences`: varje kommando sparas
  lokalt *före* nätverksanropet, med sitt id. Skickas i ordning vid
  återanslutning/app-resume; tas bort först när servern svarat.
  Idempotens på servern gör omsändning ofarlig.
- **Optimistiskt UI**: knappens räknare och matchloggen uppdateras direkt
  från utkorgen + senaste snapshot.
- **Lokal cache** av senaste analys, profil och matchklocka. Matchtid
  offline räknas från cachad klocka + serveroffset; saknas klocka används
  manuell minut eller enhetstid (`clock_source` sparas).
- **Synkstatus** i analyshuvudet: "Synkat" / "3 väntar" / "Offline".
- Mönsterregler körs lokalt i Dart ⇒ fungerar offline.
- Ny infrastruktur: utkorgen byggs generellt nog (`analysis_outbox.dart`)
  för att kunna återanvändas, men används bara av analysen nu.
- Utloggning tömmer utkorg och cache (samma princip som övrig session).

---

## 6. UI och användarflöden

### Analys (mobil, stående)
```
┌ 1–0  ·  34'  ·  1:a halvlek  ·  ● Synkat ┐
│ [Observera] [Matchbild] [Taktik] [Logg]   │  ← en yta i taget
├───────────────────────────────────────────┤
│ Skede: (Deras uppspel)(Deras anfall)(Press)…  ← horisontell rad
│ Struktur: 4-4-2 ▸                          │
│ ★ Favoriter                                │
│ ┌─────────────┐ ┌─────────────┐           │
│ │ Två i första│ │ Manorienterad│           │  stora knappar
│ │ presslinjen │ │ press     3  │           │  med räknare
│ └─────────────┘ └─────────────┘           │
│ …                                          │
└ [Ångra: "Manorienterad press" 34'] ───────┘
```
- **Ett tryck** registrerar (minut från matchklockan, observatör = jag).
  Snackbar med *Ångra* och *Lägg till detaljer* (progressiv visning: ett
  bottenark med nummer, sida, zon, utfall, anteckning, prioritet,
  säkerhet – allt valfritt).
- Långtryck på knapp = detaljer direkt. Svep/redigera i Logg.
- **Struktur**: tryck på formationen ⇒ väljare med lagets format;
  "ändrades nu" skapar ny struktur som ersätter den gamla (historik kvar).
  Flera strukturer per skede tillåts ("Varierar").
- Skedenamn alltid ur vårt perspektiv med motståndaren som subjekt:
  *Deras press (vårt uppspel)*, *Deras försvar (vårt anfall)*, *Deras
  uppspel/anfall (vårt försvar)*, *Efter vår bollvinst*, *Efter vår
  bollförlust*, *Fasta – deras*, *Fasta – våra*.
- **Matchbild**: aktuella strukturer per skede, prioriterade
  observationer, bekräftade mönster.
- **Taktik**: möjligheter/hot, förslag (märkta *Förslag – ej verifierat*),
  aktiva instruktioner med status och snabb utvärdering
  (Fungerar / Delvis / Inte / För tidigt).
- **Logg**: kronologisk, filtrerbar per typ och ledare.
- **Sammanfattning** (etapp 3) nås från Taktik och i halvtid
  automatiskt erbjuden när perioden avslutas.

### Surfplatta, liggande
Tre paneler: Observera | Matchbild + mönster | Taktik + aktiva
instruktioner. Två paneler i stående läge. Samma widgets, annan
layout (`LayoutBuilder`-brytpunkter som resten av appen).

### Läsbarhet utomhus
Hög kontrast, minst 56 px knapphöjd (som fasväljaren), räknare i fet stil,
inga animationer som kräver uppmärksamhet. Inga notiser – nya förslag
visas som en diskret prick på fliken Taktik.

---

## 7. Återanvändbart

| Behov | Återanvänds |
|---|---|
| Klocka, period, resultat, status | `MatchSnapshot`, `get_match_v2_snapshot`, `event:live` |
| Kommando-id/idempotens | `_newUuid()`, mönstret i `register_match_command` |
| Planzon `{x,y}` | `factLocation`/`locationDetail`, `match_pitch.dart`, `match_location_pitch.dart` |
| Formationer | `match_formations.dart`, lagets spelform |
| Spelidé | `TeamPrinciple`/`PrincipleArea` (koppling respons → princip) |
| Tacticsboard | `MatchPlanBoard`, `TacticsBoardChoice`, `tactics_board_preview.dart`, kortlänk till delad vy |
| Egna knappar/Min vy | mönstret i `team_match_buttons`/`match_button_views` för favoriter |
| Behörighet | `match_plan_event`, `actor_has_event_capability`, `module_allows_*` |
| i18n | `AppStrings.feature` + egen strängfil |

---

## 8. Risker och arkitekturproblem

1. **Snapshot och `event:live` läsbara för spelare** – löses med egen
   lagring och eget topic (avsnitt 3, 5). Kritiskt; testas i SQL-scenario.
2. **Ingen offline-infrastruktur** – utkorgen är ny för appen. Avgränsas
   till analysen; webben har begränsad lagring men räcker för en match.
3. **Stora filer**: `match_live_view.dart` (1 223) och
   `match_mode_page.dart` (2 180) – ingen ny logik där.
4. **Klocka offline/tilläggstid**: `currentMinute` fortsätter förbi 45;
   visad minut "45+2" måste härledas från period + periodlängd.
   Item sparar både sekunder och visad minut.
5. **Spelformer**: specen utgår från 11v11; ungdomslag spelar 5v5–9v9.
   Banker och formationer filtreras per format.
6. **Mönster ≠ fakta**: UI och datamodell skiljer `observation` (fakta),
   `pattern` (beräknat, lagras inte), `pattern_review` (ledarens beslut),
   `insight`/`adjustment` (bedömning/beslut).
7. **Procent** visas bara inom ett avslutat systematiskt fönster
   (`window`) med registrerad nämnare; annars bara antal och tider.
8. **Före/efter-jämförelse** visas med period, antal och texten "samband,
   inte bevisad orsak".
9. **Behörighetsöversyn pågår** – ny kapabilitet nu kan krocka med den.
10. **Realtidslast**: en signal per registrering; debounce + inkrementell
    hämtning håller läsningarna nere.
11. **Migrationsnummer**: kontrollera att numret är ledigt (senaste nu
    `20270520090000`).

---

## 9. Etapper

Varje steg = en commit med tester; SQL körs på test-DB och verifieras
innan nästa steg. Inga produktionsdriftsättningar utan godkännande.

### Etapp 1 – Grundläggande liveanalys
- **1a Backend**: tabeller, audit, `api.get_match_analysis(event, since)`,
  `api.record_match_analysis_item`, `api.update_…`, `api.void_…`, profil
  get/save, topic + RLS, trigger. SQL-scenario: behörig ledare,
  spelare nekas, annan klubb nekas, publik sida opåverkad, omsändning
  ger ingen dubblett, `PT409` vid gammal revision.
  *Accept: krav 17, 18, 7 (server).*
- **1b Modeller + bank + utkorg**: Dart-modeller, generell
  observationsbank (alla specens observationer, sv/en), formationer,
  utkorg + cache + synkstatus. Enhetstester för utkorg
  (offline → online, omsändning, ordning).
  *Accept: krav 20, 7 (klient).*

  **Byggt 2026-12-04** (`lib/src/features/match_workspace/`):
  - `analysis_models.dart`: `AnalysisItem`, `MatchAnalysis` (sammanslagning
    per id och revision, räknare per observation, aktuella strukturer per
    skede), matchtid ur `MatchSnapshot` med tilläggstid som "45+2".
  - `analysis_bank.dart`: skeden (alltid ur vårt perspektiv), strukturskeden,
    alla 107 observationer i specen (sv/en, stabila nycklar, version),
    fasta-typer (`detail.set_piece`) och motståndarformationer.
  - `analysis_outbox.dart`: generell utkorg i `shared_preferences`; sparas
    före sändning, skickas i ordning, stannar vid första kommando utan
    svar, tas bort vid ja eller nej från servern.
  - `analysis_services.dart`: anropen mot `api.*`; PT409 →
    `AnalysisConflict`, serverns nej → `AnalysisRejected`, allt annat =
    inget svar (försök igen).
  - `analysis_sync.dart`: `AnalysisSync` = cache + utkorg + server; vyn
    är serverns analys med väntande kommandon pålagda (märkta *pending*),
    synkstatus Synkat / väntar / Offline, nytt försök var 15:e sekund,
    en synkning åt gången. Utloggning tömmer utkorg och cache.
  - Test: `test/match_live_analysis_sync_test.dart` (18 tester).

  **Avvikelser från planen:**
  - Motståndarformationerna är en egen lista (specens tolv för 11v11, annars
    uppställningens). `formationsByFormat` rörs inte, eftersom
    uppställningen behöver positioner för varje formation den erbjuder.
  - Texterna ligger i banken (sv + en per post) i stället för i en egen
    `analysis_strings.dart`: samma text sparas i `definition_snapshot`.
  - Tjänsten kopplas in i appens tjänster och synkstatusens texter skrivs i
    1c, när vyn finns.
  - Öppnas analysen första gången offline utan cache är rättigheterna
    okända (`can_edit` falsk) tills servern svarat.
- **1c Observera + Logg**: delväxeln i Live, skedesrad, knappar med
  räknare, favoriter, senast använda, ångra, detaljark, redigera/annullera,
  struktur med historik, egna observationer. Widgettester.
  *Accept: krav 1, 2, 3, 8, 9.*

  **Byggt 2026-12-04** (delfiler till `teamzone_app.dart`):
  - `analysis_live_phase.dart`: Live = Rapportering | Analys. Växeln visas
    bara när servern (eller cachen) gett analysen, aldrig för spelare,
    lagledare eller den som saknar `match.analysis`. Båda delarna lever
    kvar (IndexedStack), så klockan och det som skrivs i Rapportering
    påverkas inte. Tjänsten nås via `MatchAnalysisProvider` på
    `SupabaseCalendarServices`, så kalenderns testattrapper inte behöver
    ändras.
  - `analysis_live_view.dart`: huvudet (resultat · minut · period ·
    Synkat/väntar/Offline, tryck = försök igen) och Observera | Logg.
    Matchklockan är samma snapshot som Rapportering använder; analysen läses
    om när `event:live` signalerar och när appen återupptas.
  - `analysis_observe.dart`: skedesrad, motståndarens struktur per skede,
    Favoriter, Senast använda, alla observationer som stora knappar
    (minst 64 px) med räknare. Ett tryck registrerar, långtryck öppnar
    detaljerna först. Raden längst ned har Detaljer och Ångra.
  - `analysis_sheets.dart`: detaljark (tröjnummer 0–99, sida, utfall,
    prioritet, säkerhet, typ av fast situation, minut och period,
    anteckning ≤ 280), formationsväljare (formatets formationer, fri text,
    "Varierar"), textdialog för egna observationer.
  - `analysis_log.dart`: allt nyast först, filter per typ och ledare;
    tryck = rätta, ångra-knapp. Ångrade och ersatta står kvar överstrukna.
  - `analysis_profile.dart`: lagets favoriter och egna observationer i
    `team_analysis_profiles.profile`; övriga nycklar lämnas orörda.
  - Test: `test/match_live_analysis_ui_test.dart` (6 tester: ett tryck med
    matchtid 30+3 och ångra, detaljer med egen minut, strukturbyte med
    historik i loggen, egen observation, ingen Analys utan rätt,
    profilens regler).

  **Avvikelser och avgränsningar:**
  - Bara Observera och Logg. Matchbild och Taktik kommer i etapp 2.
  - Favoriter och egna observationer gäller laget och kräver `match.plan`
    (de sparas i lagets profil, som kräver beslutsrätt) och anslutning.
  - "Senast använda" = de senaste olika observationerna i skedet i den här
    matchen, av alla ledare. Ingen lagring per enhet behövs.
  - Zon `{x,y}` på planen finns inte i detaljarket än.
  - Växeln döljs i Rapporteringens Planläge (som tar hela skärmen).
  - Matchklockan offline: senaste snapshoten hålls kvar så länge vyn är
    öppen; den sparas inte mellan omstarter.
- **1d Realtid + layout**: eget topic, inkrementell hämtning, två-/
  trepanelslayout, verifiering med två enheter (rapportering på en,
  analys på en annan). Regressionskörning av befintliga matchtester.
  *Accept: krav 4, 5, 6, 19, 21.*

  **Byggt 2026-12-05:**
  - `MatchAnalysisServices.watch(event)`: den privata kanalen
    `match:analysis:<event>` (samma mönster som `event:live`; signal även vid
    (åter)anslutning, eftersom signaler kan ha missats). Bara den med
    analysrätt kan lyssna (RLS från 1a).
  - `AnalysisSync` lyssnar efter `open()`, samlar en skur signaler (400 ms)
    till en läsning av bara det som ändrats sedan markören, och skickar
    väntande registreringar när en signal visar att servern nås igen.
    Analysvyn läser inte längre om analysen på `event:live`, som nu bara
    ger klockan och resultatet.
  - Bred skärm (från 900 px, surfplatta liggande, dator): Observera och
    Logg sida vid sida; vyerna behåller sitt läge när skärmen vrids.
    Tre paneler (Matchbild, Taktik) kommer med etapp 2.
  - **Rättat**: växeln Rapportering | Analys doldes när Rapportering tog
    hela skärmen. Det gäller en telefon under pågående match (Planläge) och
    en liggande surfplatta, så Analys gick inte att nå där. Växeln syns nu
    alltid, kompaktare i det läget.
  - Tester: två enheter mot samma server (en registrering och en ångring
    syns på den andra utan att den frågar, en skur ger högst två
    läsningar), en signal skickar det som väntat offline, bred layout,
    telefon i Planläge.

  **Kvar att verifiera av användaren:** två riktiga enheter mot test-DB
  (rapportering på en, analys på en annan). Det kräver inloggning, som jag
  inte gör.

  **Rättat efter test med två enheter (2026-12-05):**
  - Händelsekartan i Rapportering uppdaterades inte på den andra enheten.
    Orsak: analysvyn öppnade en egen kanal på samma topic `event:live`, och
    servern stänger då den första. `watchEventLive` delar nu en ström per
    match.
  - Växeln Rapportering | Analys låg under telefonens statusrad. Den ligger
    nu i `SafeArea`.
  - Offline sa Rapportering att matchen kanske ändrats av en annan ledare.
    Nu står det att händelsen inte är sparad och att man trycker Försök igen
    när man har nät. Rapportering har ingen kö; det har bara Analys.

### Etapp 2 – Taktiskt beslutsstöd
- **2a Mönstermotor** (ren Dart, lokal): upprepning, trösklar 1/2/3 från
  profilen, tidsfönster, kombinationer, bekräfta/avfärda/inaktuellt.
  *Accept: krav 10, 11.*

  **Byggt 2026-12-05:**
  - `analysis_patterns.dart` (ren Dart, fungerar offline):
    `detectPatterns` räknar aktiva observationer per nyckel
    (`repeat:<nyckel>`). Ett tillfälle är enstaka, två är möjligen
    återkommande, tre är ett möjligt mönster att verifiera. Laget kan ändra
    trösklarna i profilen (`pattern_thresholds`). Ångrade observationer
    räknas inte. Varje fynd har antal, antal de senaste 15 minuterna,
    minuterna, antal per period och en flagga för hög prioritet.
  - Sju generella kombinationer, till exempel två i första presslinjen och
    manorienterad press, eller hög backlinje och långsam överflyttning.
    En kombination är bara så stark som sin minst sedda del.
  - Ledarens bedömning sparas som `pattern_review` (bekräftat, avfärdat,
    inaktuellt) med antalet vid bedömningen och de observationer den
    bygger på (högst 20). Ett avfärdat mönster som händer igen kommer
    tillbaka. Att ångra bedömningen öppnar mönstret igen.
  - Analysvyn har tre flikar: Observera, Matchbild och Logg. Matchbild
    visar motståndarens struktur, Att verifiera, Bekräftade mönster och
    Möjligen återkommande. Avfärdade och inaktuella ligger hopfällda.
    Ett mönster märks "Möjligt mönster – inte verifierat" tills en ledare
    bekräftar det. När något behöver en blick får Matchbild en diskret
    prick, ingen notis. På en bred skärm ligger Observera till vänster och
    Matchbild eller Logg till höger.
  - Tester: nio enhetstester för motorn, ett UI-test (tre tryck ger ett
    mönster som bekräftas) och ett SQL-fall: analytikern X får spara en
    bedömning med relaterade observationer, men inte med en okänd status
    eller en observation som inte finns.

  **Avvikelser från specen:**
  - Inga procent, eftersom selektiv observation saknar nämnare. Visas
    först när systematiska fönster finns.
  - "Förändring efter justering" väntar på justeringarna i 2c.
  - Trösklarna går att ändra i profilen men har inget eget reglage än.
  - Lagets egna kombinationer kommer senare. Nu finns bara de generella.
- **2b Responsbank**: generella responser (specens tabell + fler),
  lagets egna, klubbens (`club_analysis_responses`), kopiera-och-anpassa,
  regelmatchning, prioritering, tystnad för redan visade/hanterade.
  *Accept: krav 12, 16.*

  **Byggt 2026-12-05:**
  - Migration `20270524090000_club_analysis_responses.sql`: tabellen
    `core.club_analysis_responses` med klientens id, revision och arkivering
    i stället för radering. `api.save_club_analysis_response` (ny med
    revision 0, ändring med lästa revisionen, PT409 vid konflikt) och
    `api.archive_club_analysis_response` kräver `club.admin`.
    `get_match_analysis` ger nu också `club_id`, klubbens aktiva
    responser och `can_manage_club_responses`. Körd och loggad på test-DB
    (hgcshgunvooyudvrcpig), inte på live-DB.
  - `analysis_responses.dart` (ren Dart, offline): `TacticalResponse` med
    namn, kommando, beskrivning, skede, utlösande observationer, regel
    (alla/någon, minsta antal, valfritt tidsfönster), möjlighet eller hot,
    åtgärd, berörda, effekt, risker, hur den utvärderas och en plats för
    spelprincip. `suggestResponses` matchar registreringarna mot banken.
    En enstaka observation föreslår inget; en upprepning eller två olika
    som hör ihop gör det. En observation med hög prioritet räcker direkt.
    Förslag på ett mönster som ledaren avfärdat visas inte; ett bekräftat
    mönster lyfter förslaget först.
  - `analysis_response_bank.dart`: 18 generella responser, specens 13
    exempel och fem till (bland annat specens kombinerade exempel med sexans
    rörelse). Stabila nycklar `resp.*`, text på svenska och engelska.
  - Nivåer: TeamZone, klubben, laget. En kopia (`source_key`) ersätter
    originalet för laget, lagets kopia går före klubbens. Originalet ändras
    aldrig. Lagets responser ligger i analysprofilen (`responses`) och
    kräver `match.plan`.
  - Fliken Taktik: förslagskort märkta "Förslag – ej verifierat", med
    underlaget (antal per observation, minuter, bekräftat mönster), åtgärden
    och "Mer" för effekt, risker och utvärdering. "Inte nu" sparas som en
    `insight`-registrering (`response:<nyckel>`, dismissed) och tystar
    förslaget tills beteendet upprepas. "Anpassa" öppnar en kopia.
    Responsbanken nås från Taktik, där man skapar, ändrar, kopierar och tar
    bort. En diskret prick på Taktik bara för förslag man inte sett.
  - Historiken: en registrering sparar namnet och åtgärden den gjordes med,
    så en senare ändring i banken ändrar inte gamla matcher (krav 16).
  - Tester: tio enhetstester för motorn, tre UI-tester (förslag och Inte
    nu, anpassa för laget, klubbadmin lägger till i klubbens bank) och
    SQL-fall för klubbens bank (rättighet, konflikt, validering, annan klubb,
    arkivering, skrivskyddat).

  **Avvikelser och kvar:**
  - Matchspecifika responser och hänsyn till tidigare justeringar kommer
    med justeringarna i 2c.
  - Responsbanken sparas bara med nät. Förslag och "Inte nu" fungerar
    offline.
  - Egna responser skrivs på ett språk, det användaren skriver på.
  - Två paneler i stället för tre på bred skärm: Observera till vänster,
    Matchbild, Taktik eller Logg till höger.
  - Koppling till spelprinciper har en plats (`principle`) men inget val
    förrän 3d. Tacticsboard-referens kommer i etapp 4.
- **2c Justeringar + utvärdering**: från observation/mönster/förslag/bank/
  manuellt, statusflöde, aktiva instruktioner, snabbutvärdering.
  *Accept: krav 13.*

  **Byggt 2026-12-05** (ingen migration; backenden från 1a räckte):
  - `analysis_adjustments.dart` (ren Dart): en justering är en
    `adjustment`-registrering med instruktion, berörda, förväntad effekt,
    ansvarig ledare, prioritet, möjlighet eller hot, vald respons och de
    observationer den bygger på (`related_ids`). Status: föreslagen,
    beslutad, kommunicerad, aktiv, utvärderad, avslutad, ersatt. När den
    kommuniceras sparas när den började gälla (`started_seconds`), så att
    tiden då den föreslogs står kvar.
  - En utvärdering är en egen `evaluation`-registrering kopplad till
    justeringen: Fungerar, Fungerar delvis, Fungerar inte, För tidigt att
    bedöma (eller Ej utvärderad), med fritext, oönskade konsekvenser och
    beslut (fortsätt, ändra, avsluta). "Ändra" öppnar en ny justering som
    ersätter den gamla. Alla utvärderingar står kvar i historiken.
  - En justering görs från en observation (flaggan i Logg), ett mönster
    (Matchbild), ett förslag ("Gör till justering"), responsbanken (tryck på
    en respons) eller manuellt ("Ny justering").
  - Taktik visar överst Aktiva instruktioner (kommunicerad, aktiv,
    utvärderad) med snabbutvärdering i ett tryck, sedan Föreslagna och
    beslutade, sedan förslagen. Avslutade och ersatta ligger hopfällda.
  - Rättigheter som i backenden: den som analyserar föreslår och
    utvärderar. Att besluta, kommunicera och ändra status kräver
    `match.plan`. Den som bara analyserar ser "Väntar på beslut".
  - Tidigare justeringar: ett förslag som blivit en justering visas inte
    längre som förslag. Det kommer tillbaka först om justeringen avslutats
    eller ersatts och beteendet upprepas.
  - Före och efter: för en instruktion som gäller räknas samma
    observationer de 15 minuterna före och lika länge efter (högst 15).
    Perioderna och antalen visas, och "osäkert" vid kort tid eller få
    registreringar. Texten säger att jämförelsen inte visar orsak.
  - Logg: filter för Justeringar och Utvärderingar, med status i raden.
  - Tester: fem enhetstester, tre UI-tester (förslag blir instruktion som
    utvärderas och avslutas, analytiker föreslår, observation i loggen blir
    justering) och SQL-fall i samma form som appen skickar.

  **Avvikelser och kvar:**
  - Ansvarig ledare är fri text, inte ett val bland lagets ledare.
  - Jämförelsen räknar bara registreringar; systematiska fönster (3c) ger
    säkrare underlag.
  - En statusändring offline som följs av en till på samma justering innan
    nätet är tillbaka kan ge en konflikt; då visas den senaste versionen.
  - Den praktiska testmatchen (två enheter, 20 min, nät av och på) återstår.

### Etapp 3 – Komplett matcharbetsflöde
- **3a Halvtid**: sammanställning för vald period, tre budskap
  (Fortsätt med / Korrigera / Utnyttja) som `summary`-item, även vid
  valfri tidpunkt. *Accept: krav 14.*

  **Byggt 2026-12-05** (ingen migration; `summary` fanns från 1a):
  - `analysis_summary.dart` (ren Dart, offline, inget externt anrop):
    `buildDigest` sammanställer en vald period (eller matchen hittills)
    i specens ordning: motståndarens struktur, återkommande beteenden,
    möjligheter, hot, justeringar i perioden med utvärdering och de
    instruktioner som gäller nu. Observationer, strukturer och justeringar
    räknas bara från perioden (krav 14). Ledarnas bedömningar (avfärdat,
    inte nu) gäller oavsett när de gjordes.
  - `suggestMessages` föreslår texter till de tre budskapen: Fortsätt med
    (justeringar som fungerar, instruktioner som gäller), Korrigera
    (justeringar som inte fungerar, hot), Utnyttja (möjligheter).
    Huvudtränaren väljer med ett tryck, skriver om och sparar.
  - Sparas som `summary` med nyckeln `summary:period_<n>` eller
    `summary:so_far`, en per period; en ny sparning ändrar den befintliga.
    Att spara kräver `match.plan` (backenden); den som bara analyserar
    läser.
  - Vyn "Sammanställning" nås från Taktik och öppnas på perioden som just
    slutat, annars "Hittills". Stor text, korta rader, för omklädningsrummet.
  - När en period slutar (paus efter periodslut, eller matchen klar) visar
    Analys ett diskret kort med "Öppna" tills sammanställningen sparats
    eller satts åt sidan.
  - **Rättat**: helskärmsdialogerna (sammanställningen och redigeraren för
    responser från 2b) saknade stängknapp. Båda har nu ett kryss.
  - Tester: fem enhetstester (rätt period, struktur och justeringar,
    föreslagna budskap, bortvalt hålls utanför, sparning per period), två
    UI-tester (halvtidskortet, tre budskap sparas och ändras; analytikern
    läser) och SQL-fall för sammanställningen i appens form.

  **Avvikelser:**
  - Strukturer visas som de gäller nu, begränsat till perioden. En struktur
    som ersattes senare i matchen visas därför som ersatt även i första
    halvlekens bild.
  - Budskapen prioriteras genom val och omskrivning; deras ordning (1–3)
    är fast enligt specen.
- **3b Efteranalys**: sektion i Efteranalys, halvleksjämförelse,
  strukturtidslinje, slutsatser, A4-utskrift/PDF.

  **Byggt 2026-12-05** (ingen migration; `summary` fanns från 1a):
  - `analysis_review.dart` (ren Dart): `comparePeriods` räknar aktiva
    observationer och justeringar per period (förlängning får egna
    kolumner), per skede och de vanligaste observationerna, med skillnaden
    mellan sista och första perioden. Observationer utan period räknas
    för sig. `structureTimeline` visar motståndarens strukturer per skede i
    matchordning, även de som ersattes. `periodSummaries` hämtar budskapen
    från halvtid/efter period (3a).
  - Slutsatser: tre fält (Det här fungerade / Det här utvecklar vi / Till
    träningen), max 500 tecken var, sparas som `summary` med nyckeln
    `summary:match`, en per match; en ny sparning ändrar den befintliga.
    Förslag med ett tryck kommer ur justeringar med utvärdering, budskapen
    under matchen, hot, återkommande beteenden och möjligheter. Att spara
    kräver `match.plan` (backenden); analytikern läser.
  - `analysis_review_view.dart`: kortet **Taktisk analys** i Efteranalys,
    efter matchrapporten. Visas bara när servern låter läsaren se analysen
    (samma `AnalysisSync` som Live, med cache och kö); spelare ser det
    aldrig.
  - `analysis_review_pdf.dart`: hela sektionen som A4 stående (PDF:ens
    inbyggda typsnitt, som övriga exporter), sparas via `saveExportFile`
    som `taktisk-efteranalys-<datum>.pdf`.
  - **Rättat i förbigående**: `watch` i `SupabaseMatchAnalysisServices`
    delas nu per match, så att Analys och Taktisk analys aldrig ansluter
    två gånger till `match:analysis:<event>` (samma fel som `event:live`).
  - Tester: `test/match_live_analysis_review_test.dart` (sex enhetstester:
    perioder, förlängning och borttaget, strukturtidslinje, föreslagna
    slutsatser, en per match, sektioner och PDF; tre UI-tester:
    huvudtränaren sparar och ändrar, PDF sparas, analytikern läser och
    utan rätt syns inget).

  **Avvikelser:**
  - Halvleksjämförelsen räknar registreringar, inte matchfakta (skott,
    mål). Matchfakta finns redan i Efteranalys statistik ovanför.
  - Utskrift sker via PDF-filen (skrivs ut från telefonens eller datorns
    PDF-visare); ingen egen utskriftsdialog.
- **3c Systematiska fönster och före/efter**. *Accept: krav 15.*

  **Byggt 2026-12-05** (ingen migration; `window` med status
  open/closed fanns från 1a):
  - `analysis_windows.dart` (ren Dart): ett fönster är en `window`-
    registrering i ett skede med 2–4 alternativ (observationsnycklar och
    deras etiketter i `detail`), längd 5, 10 eller 15 minuter och
    valfritt den justering det följer upp (`adjustment_id`, även i
    `related_ids`). Situationerna är vanliga observationer; fönstret
    räknar dem efter skede, nyckel och matchtid, så inget registreras två
    gånger och mönstren ser dem som förut.
  - Fönstret slutar när tiden har gått eller när någon trycker Avsluta
    (status `closed`, `ended_seconds`; aldrig senare än planerat). Andelar
    i procent visas **bara** för ett avslutat fönster med minst en
    situation; under fönstret bara antal. Färre än sex situationer märks
    "få situationer, osäkert" (risk 7).
  - Före/efter: för en justering jämförs det senaste avslutade fönstret
    som slutade innan justeringen började med det första avslutade efter
    den (ett som öppnats för justeringen går först), om de räknar samma
    sak (samma skede, minst ett gemensamt alternativ). Andelarna visas
    med antal situationer och texten "samband, inte bevisad orsak"
    (risk 8).
  - `analysis_window_view.dart`: i Observera startas ett fönster i det
    visade skedet (Systematiskt fönster → välj alternativ, längd,
    justering). Ett pågående fönster visas överst med sina alternativ som
    stora knappar, antal, tid kvar och Avsluta; i ett annat skede finns
    Visa skedet. Matchbild har avsnittet Systematiska fönster; korten för
    justeringar visar Fönster före/efter; Taktisk analys i Efteranalys och
    PDF:en har fönstren och jämförelserna.
  - Rättigheter: den som analyserar startar, registrerar och avslutar
    fönster (backenden kräver inte `match.plan` för `window`).
  - Tester: `test/match_live_analysis_windows_test.dart` (sex
    enhetstester: registreringen, räkning och andelar, avslut för hand,
    före/efter, olika saker jämförs inte, Efteranalys) och ett UI-test
    (starta, tre tryck, avsluta, andelar i Matchbild).

  **Avvikelser:**
  - Ett fönster startas bara när matchklockan går (inte i efterhand).
  - Bara ett pågående fönster per skede; i olika skeden kan flera pågå.
  - Före/efter-jämförelsen med räkning på 15 minuter (2c) finns kvar
    bredvid; fönstren ger andelar när de finns.
- **3d Analysprofiler** (grundformation, skeden, kommandon, pressfällor,
  koppling till `TeamPrinciple`). Eksjö-profilen läggs upp som lagdata,
  inte som standard.

  **Byggt 2026-12-05** (ingen migration; profilen är fri JSON i
  `core.team_analysis_profiles.profile`, max 64 kB):
  - `analysis_play_idea.dart` (ren Dart): lagets spelidé i profilen med
    nycklarna `base_formation`, `formations` (vårt uppspel, etablerade
    anfall, press, försvar: formation och "så spelar vi"), `principles`
    (med `area` och `team_principle_id` mot Säsongsplanering),
    `guiding_principle`, `commands` (ord och betydelse) och `prepared`
    (pressfällor, anfallsmönster, taktiska alternativ med namn, kommando,
    beskrivning, valfritt skede). Bara de nycklarna skrivs; favoriter,
    egna observationer, responser och trösklar lämnas orörda.
  - `analysis_play_idea_view.dart`: Taktik → **Lagets spelidé**. Den som
    beslutar (`match.plan`, som backenden kräver för profilen) ändrar och
    sparar; analytikern läser. **Hämta från Säsongsplanering** länkar
    säsongens spelprinciper (`get_team_development`, via
    `TeamPrincipleSource` på analystjänsten) utan dubbletter; en länkad
    princip tar säsongens text.
  - Under matchen: Taktik visar **Förberett** (pressfällor m.m.); ett tryck
    öppnar en justering med kommandot och beskrivningen som instruktion.
    I justeringen finns lagets kommandon som val med ett tryck (egen
    terminologi). En responses fält för spelprincip (sedan 2b) väljs nu
    bland lagets principer och visas under "Mer" på förslaget.
  - **Eksjö-profilen** som lagdata: `supabase/seeds/eksjo_a_analysis_profile.sql`
    (hittar IF Eksjö Fotboll / A på namn; lagets egna värden vinner vid ny
    körning). Bara det specen anger: 1-4-3-3, etablerat anfall 3-2-5 med
    sexan nedfallande och höga ytterbackar, de tre spelprinciperna, den
    vägledande principen och de elva kommandona. Kommandonas betydelse och
    pressfällor fyller laget i själv. Körd på test-DB 2026-12-05 (team
    01e2685f…, revision 1), **inte** på live-DB.
  - **Rättat**: ett litet inmatningsfönster släppte sina textfält medan det
    stängdes (fel i debug-läge); fönstret äger nu sina fält.
  - Tester: `test/match_live_analysis_play_idea_test.dart` (tre
    enhetstester: läsa, spara utan att röra annat, länka säsongens
    principer) och två UI-tester (huvudtränaren sätter spelidén och Taktik
    använder den; analytikern läser).

  **Avvikelser:**
  - Spelidén är lagets egen i analysprofilen. Säsongsplaneringens
    principer kopieras in med länk; de skrivs aldrig tillbaka dit.
  - Positionsroller och offensiva/defensiva principer per skede finns som
    fritext (formation + "så spelar vi", principer med område), inte som
    egna strukturerade fält.

- **Steg 3e – Guidad matchstart** (planerad 2026-12-05, efter praktiskt
  test: hela Analys är för avancerad att sköta under match).
  - **Mål:** de första 20–30 minuterna går ledaren systematiskt igenom
    motståndaren, **en fråga i taget**, med 2–4 stora svarsknappar. Inget
    rutnät, inga flikar att välja mellan.
  - **Var:** överst i Analys, standardläge i period 1 tills guiden är klar
    eller ledaren väljer **Fri registrering** (val per enhet; guiden går att
    öppna igen). Efter period 1 visas den inte av sig själv.
  - **Frågor** (ordning = spelets naturliga följd; svar registrerar
    befintliga bankobservationer/strukturer, så mönster, förslag,
    halvtidssammanfattning och efteranalys fungerar oförändrat):

    | # | Fråga | Svar → registrering |
    |---|-------|---------------------|
    | 1 | Deras formation i uppspel? | formationsväljare (formatets lista, vanligaste först) → struktur `opp_build_up` |
    | 2 | Spelar de kort eller långt från målvakten? | `opp_attack.short_build_up` / `long_build_up` |
    | 3 | Vem söker de i uppspelet? | `seeks_holding_mid` / `seeks_striker` / `seeks_full_back` / `seeks_winger` |
    | 4 | Hur många pressar högt? | `opp_press.first_line_one` … `first_line_four` |
    | 5 | Hur pressar de? | `opp_press.aggressive` / `passive`, därefter `man_oriented` / `zonal` |
    | 6 | Vart styr pressen? | `opp_press.forces_wide` / `forces_inside` |
    | 7 | Var står deras försvar? | struktur `opp_high_press` / `opp_mid_block` / `opp_low_block` med formationen från fråga 1 som förval + `opp_defence.narrow_compact` / `wide` |
    | 8 | När de vinner bollen? | `after_our_loss.counter_central` / `counter_wide` / `keeps_ball` |
    | 9 | När de tappar bollen? | `after_our_win.counter_press` / `quick_retreat` |

  - **Per fråga:** **Vet inte än** (frågan läggs sist och kommer tillbaka),
    **Hoppa över** (inte relevant), föreslagen minut ("ca 5–10 min") och
    "Fråga 3 av 9". Ett svar kan bekräftas igen senare med ett tryck
    (**Igen**), vilket ger upprepning och mönster i stället för en enstaka
    bild. Ångra som vanligt (makulera).
  - **Avslut:** när alla frågor är besvarade eller hoppade visas
    **Motståndarbilden** – en kort sammanfattning ur samma `buildDigest`
    som halvtid – med knappar *Fri registrering* och *Föreslå justering*
    (öppnar justeringen med lagets kommandon).
  - **Princip:** selektiv observation som förval (spec avsnitt 7), inga
    procent, ingen ny datamodell eller migration. Frågorna är ren Dart
    (`analysis_guide.dart`) + en vy (`analysis_guide_view.dart`, part).
  - **Tester:** enhetstest för frågeordning, Vet inte än och vilka
    registreringar ett svar ger; UI-test att guiden syns i period 1, att
    ett svar ger rätt item, att Fri registrering stänger guiden och att
    Motståndarbilden visas på slutet.
  - **Inte nu:** egna frågor per lag, guidade frågor för andra halvlek och
    för vårt eget lag.

  **Byggt 2026-12-05** (användarens krav vid start: tydliga val, så lite
  text som möjligt – det ska gå att sköta samtidigt som byten och allt
  annat):
  - `analysis_guide.dart` (frågor, framsteg, Vet inte än, Motståndarbilden)
    och `analysis_guide_view.dart`. Analys visar guiden i stället för
    flikarna i period 1 (och före avspark) för den som får registrera.
    **Fri registrering** stänger den på enheten för matchen
    (`SharedPreferences`); en ikon i huvudraden öppnar den igen. Efter
    period 1, i paus och för den som bara läser visas den inte.
  - Varje fråga är en rubrik på 1–3 ord och 2–4 svar på högst 16 tecken,
    i stora knappar. Framsteg som stapel och "3/11". Ett svar registreras
    direkt och nästa fråga kommer. Svar från en annan enhet räknas också.
  - **Byta val** (användarens återkoppling samma kväll: ett tryck la bara
    till): pilen bakåt går till tidigare frågor, där det givna svaret är
    markerat. Ett tryck på ett annat svar **byter** – guidens tidigare svar
    makuleras och det nya registreras; samma svar igen ändrar inget.
    Guidens svar märks `detail.via = 'guide'`, så ett byte tar bara
    tillbaka det guiden registrerade, aldrig det som setts i Observera.
    En formation byts som ersatt struktur (finns kvar i historiken).
    Ångra-knappen togs bort (bytet ersätter den).
  - Motståndarbilden: alla frågor med sina svar som val; det givna är
    markerat, ett tryck på ett annat byter, ett tryck på det givna tar
    tillbaka det. Formationen öppnar sin fråga. Upprepningar registreras i
    Fri registrering, inte här. Knappar *Fri registrering* och
    *Sammanfatta* (samma sammanfattning som halvtid, "hittills").
  - Tester: `test/match_live_analysis_guide_test.dart` (fem enhetstester)
    och ett UI-test i `match_live_analysis_ui_test.dart`. Övriga UI-tester
    går via Fri registrering.

  **Avvikelser från planen ovan:**
  - Elva frågor i stället för nio. Fråga 5 och 7 är delade i två
    ("Pressen" och "Presstyp", "Backlinje" och "Försvaret"), så att varje
    fråga har ett enda val.
  - "Var står deras försvar" registrerar backlinjen som observation
    (Hög/Låg) i stället för struktur per block: en struktur kräver
    formationen i det blocket, och det blir en fråga till.
  - Ingen föreslagen minut per fråga och ingen *Föreslå justering* på
    slutet: det blir mindre text (justering finns kvar på Taktik).

### Etapp 4 – Utökad analys
Planmarkering (zoner, ytor, löpningar på `match_pitch`),
Tacticsboard-referens på respons (samma kortlänk som matchplanen),
motståndardatabas (kräver motståndaridentitet – i dag bara fritext
`opponent_name`), jämförelser mellan matcher, videoreferenser, AI
(server-funktion som läser items + profil; aldrig krav för grundflödet,
jfr `tacticsboard-ai.md`).

### Praktiskt test
Efter 1d och 2c: simulerad match (två enheter, 20 min speltid,
nätverk av/på) där tiden per registrering mäts mot målet ≤ 2 s.

**Första körningen (2026-12-05)** gick i stort som väntat: utkorgen i Analys
klarade att appen sveptes bort offline. Den kom fram när nätet kom tillbaka,
utan dubbletter. Två fel hittades:

1. **Appen startade inte offline.** Villkorskontrollen, och efter den profil,
   lag och match, hämtades bara från servern ("Villkor kunde inte
   kontrolleras"). Planens "lokal cache av analys, profil och matchklocka"
   var bara byggd för själva analysen.
2. **Ett osparat skott i Rapportering försvann** när appen stängdes.
   Rapportering hade ingen kö, bara Försök igen.

Åtgärdat (efter körningen):
- **Start offline** (`core/offline/offline_reads.dart`): läsningarna på vägen
  in till en livematch (villkor, profil, lag och titlar, moduler, matchlistor,
  matchplan, uppställning, knappar, uppföljning, händelseinfo, trupp och
  matchläge) sparar sitt senaste svar på enheten, per användare. När servern
  inte går att nå används det sparade. Varje svar från servern vinner, och
  andra fel (t.ex. behörighet) går vidare som förut. Det görs i anropet,
  inte i nätlagret, eftersom Supabase stoppar anropen redan innan nätet när
  inloggningens nyckel gått ut offline (efter en timme). En remsa överst
  säger "Offline – visar det som senast hämtades". Bara i appen, inte på
  webben, där en sida inte startar offline. Högst 120 svar à 512 kB.
  Utloggning tömmer allt. Nya villkor kräver fortfarande nät, eftersom det
  sparade svaret är det senaste godkända.
- **Kö i Rapportering** (`reporting_queue.dart`, `match_live_queue.dart`):
  nya händelser (mål, självmål, straffmål, avslut, byten, kort, hörnor,
  frisparkar, räddningar, skador, anteckningar) sparas först på enheten och
  skickas sedan i ordning. Det sker direkt om det finns nät, annars var 15:e
  sekund, när appen kommer tillbaka och med Skicka nu. Det bygger på samma
  utkorg som Analys. Servern svarar ett upprepat kommando-id med sitt första
  svar, så inget registreras två gånger. Väntande händelser syns i listan och
  på planen, räknas med i vem som är på planen, och kan tas bort (Ångra, eller
  tryck och Ta bort) men inte ändras innan de skickats. Säger servern nej
  (t.ex. resultatet fastställt) visas varför. Går inget att spara på enheten
  skickas händelsen direkt, som förut.
- Tester: `test/offline_reads_test.dart` (5) och
  `test/match_live_queue_test.dart` (5).

**Avvikelser:**
- **Klockan köas inte.** Start, paus, periodslut och slutsignal kräver
  fortfarande nät, eftersom servern sätter tiderna. En upprepad slutsignal
  vore dessutom fel i efterhand.
- **Ställningen i huvudet följer servern.** Ett väntande mål syns i listan
  men räknas in i ställningen först när det skickats.
- Rättningar och borttag av skickade händelser köas inte. De visar
  "Ingen anslutning … Försök igen" som förut.

---

## 10. Beslut (2026-12-04)

1. **Placering**: *Analys* är en del inom Live.
2. **Behörighet**: ny kapabilitet `match.analysis` (avsnitt 4).
3. **Paket**: ingår i Match-modulen (`module.match_workspace`). Kan senare
   brytas ut till en modul *Taktik & Analys* – därför egen kapabilitet,
   egna tabeller och egna filer (`analysis_*`), så att en utbrytning bara
   byter modulgrind.
4. **Vem besluter**: alla med `match.plan` (och `match.analysis`).
5. **Eksjö-profilen**: läggs upp på IF Eksjö Fotbolls A-lag i steg 3d.
6. **Motståndaridentitet**: fritext (`opponent_name`) nu,
   motståndardatabas i etapp 4.
