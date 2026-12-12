# Live Analysis 2.0 – förändringsplan

Status: **plan godkänd, steg 1a–1e, 2a–2c, 3b–3c och 4a–4c klara** (2026-12-07; 1c:s, 3b:s och 4b:s migrationer bara på test-DB; ny Analys i alla byggen utom produktion). Underlag: kravspecifikationen
"TeamZone – Live Analysis 2.0" (nedan *specen*, avsnittsnummer §). Den
ersätter arbetsflöde, UI och analysmetodik i `live-analysis.md`; krav på
integration, säkerhet, behörigheter och infrastruktur därifrån gäller
fortfarande. Inget i den gamla liveanalysens arbetsflöde byggs vidare.

---

## 1. Så är nuvarande liveanalys uppbyggd

**Databas** (två migrationer, **bara på test-DB** – live-DB har inga
analystabeller och därmed inga produktionsdata att migrera):
- `20270521090000_match_live_analysis.sql`: `core.match_analysis_items`
  (append-only poster med klientgenererat id, `kind`, `phase`,
  `definition_key`, `definition_snapshot`, matchtid, `detail`,
  `related_ids`, `status`, `state` active/voided, `revision`), revision i
  `audit.match_analysis_item_versions`, `core.team_analysis_profiles`
  (fri JSON per lag), RPC:er `api.get/record/update/void_match_analysis_item`,
  `api.save_team_analysis_profile`, realtidstopic `match:analysis:<event>`.
  Behörighet `match.analysis` (registrera) och `match.plan` (besluta),
  RLS per lag/klubb, PT409 vid konflikt.
- `20270524090000_club_analysis_responses.sql`: klubbens responsbank
  `core.club_analysis_responses` med spara/arkivera-RPC.

**Klient** (`lib/src/features/match_workspace/analysis_*.dart`, 31 filer,
≈ 12 100 rader):

| Lager | Filer |
|---|---|
| Data/synk | `analysis_models`, `analysis_services`, `analysis_outbox`, `analysis_sync` (outbox + cache + realtid, offline-kö), `analysis_live_phase` (inkoppling i Live) |
| Innehåll (hårdkodat) | `analysis_bank` (≈ 120 observationer i 7 faser, formationer), `analysis_response_bank` (allmänna responser), `analysis_profile` (favoriter, egna observationer, trösklar), `analysis_play_idea` (spelidé) |
| Motor | `analysis_patterns` (upprepning → mönster), `analysis_responses` (mönster → förslag), `analysis_adjustments` (justeringar, före/efter), `analysis_windows` (systematiska fönster), `analysis_summary` (halvtidsbild), `analysis_review` (efteranalys), `analysis_guide` (guidad start 3e) |
| UI | `analysis_live_view` (flikarna Observera/Matchbild/Taktik/Logg), `analysis_observe`, `analysis_picture`, `analysis_tactics`, `analysis_log`, `analysis_sheets`, `analysis_adjustment_sheet/_cards`, `analysis_response_editor`, `analysis_window_view`, `analysis_summary_view`, `analysis_play_idea_view`, `analysis_guide_view`, `analysis_review_view` + `_pdf` |

**Kopplingar utanför:** `match_page.dart` (Live = Rapportering | Analys),
`match_analysis_view.dart` (Efteranalys visar Taktisk analys),
`calendar_services.dart` (tjänsten), `leader_permissions.dart`,
`teamzone_app.dart` (imports/parts). Matchklockan läses från
`MatchSnapshot` (`analysisTimeNow`). Liverapporteringen (`match_live_*`,
`reporting_queue`) är separat och rörs inte.

**Tester:** 11 Dart-filer (`test/match_live_analysis_*_test.dart`,
`match_analysis_test.dart` gäller den äldre efteranalysen) och
`supabase/tests/match_live_analysis.local.mjs`.

## 2. Klassificering

| Del | Klass | Kommentar |
|---|---|---|
| `match_analysis_items` + audit + RPC:er + RLS | **Återanvänd**, utökas | Nya `kind` och statusar (§6). Append-only + revision + void ger historik och ändring utan förlust (§10, §26). |
| `AnalysisSync` (outbox, cache, realtid, offline, konflikter) | **Återanvänd** | Oförändrad kärna; nya poster går samma väg. |
| Matchklocka, Live-växeln Rapportering/Analys, behörigheter | **Återanvänd** | Ingen ny klocka (§4). |
| `team_analysis_profiles` + spelidé (3d) | **Anpassa** | Blir lagnivån i innehållsprofilen (§21): formationer, principer, kommandon, inövade lösningar. Eksjö-seeden återanvänds. |
| `club_analysis_responses` | **Anpassa** | Klubbens responser blir klubbnivån i innehållspaket (§20–21). Tabellen ersätts av paket (se §8); test-data konverteras eller arkiveras. |
| Observationsbank (`analysis_bank`) | **Ersätt** | Hårdkodad Dart → datadrivet innehållspaket. Nycklarna kan bli frågor/svar i startpaketet. |
| Responsbank (`analysis_response_bank`) | **Ersätt** | → responsdefinitioner i innehållspaket. |
| Mönstermotor, förslagsmotor, fönster | **Ersätt** | → en regelbaserad beroendemotor (§7). Fönster (procent) avvecklas. |
| Justeringar + utvärdering (2c) | **Anpassa** | Statuskedjan finns nästan (proposed…replaced); utökas med *vald* och *justerad*, kontextögonblicksbild, snabb + fördjupad utvärdering, effekt skild från genomförande. |
| Halvtidsbild (3a), efteranalys + PDF (3b) | **Anpassa** | Samma tre budskap; innehållet byggs från de nya posterna. |
| UI: flikar, Observera-rutnät, Matchbild, Taktik, Logg, guide 3e, fönstervy | **Ersätt → avveckla** | En sammanhängande arbetsyta (§10). Koden tas bort när den nya är verifierad (fas 4). |
| Erfarenhetsbank, innehållsimport, likhetssökning | **Nytt** | |

## 3. Konflikter med tidigare specifikation (den nya gäller)

- *Selektiv observation som förval, bank i flikar* → guidat, beroendestyrt
  flöde i tre tidsblock.
- *Mönster av upprepade tryck (3 gånger)* → svar på frågor; upprepning
  blir frekvens-svar där frågan kräver det.
- *Fyra flikar* → en arbetsyta.
- *Systematiska fönster med procent* → avvecklas.
- *Klubbens responsbank i egen tabell, allmän bank i kod* → versionerade
  innehållspaket på global/klubb/lag/match-nivå.
- *Guidad matchstart 3e* (byggd 2026-12-05) → ersätts av block 1–3.
- *Justeringens statusar* → specens åtta statusar (§14).

## 4. Ny arkitektur

```
Innehållspaket (JSON, versionerat)  ──►  AnalysisContent (validerad modell)
         global / klubb / lag / match         │
                                              ▼
Poster (match_analysis_items) ──► AnalysisState ──► Beroendemotor (ren Dart)
  svar, markeringar, beslut,         (aktuella svar,      │ frågor + prioritet + "varför"
  utvärderingar                       historik)           │ fokusområden
                                                          │ lösningar + förutsättningar
Erfarenhetsbank (server) ─────────────────────────────────┘ rangordning
                                              ▼
                              Arbetsytan (en vy, mobil/surfplatta/desktop)
```

- **Motorn är ren Dart** utan I/O: `evaluate(content, state, context,
  experiences) → Suggestions`. Deterministisk, testbar, ingen AI (§19).
- **Innehållet styr allt fotbollsmässigt**; UI känner bara svarstyper.
- **Paketet låses per match** vid första registreringen (versionen sparas
  på posterna), så ett nytt paket mitt i en match inte ändrar frågorna
  och historiska analyser inte förändras (§26).

## 5. Datamodell

Allt matchnära i `core.match_analysis_items` (samma realtid, offline,
behörighet). Migrationen är **additiv** (vidgar check-villkor, nya
tabeller), inte destruktiv.

| kind | Innehåll | Status |
|---|---|---|
| `answer` | `definition_key` = fråge-id, `detail.values` (svar-id:n), `detail.qualifier` = `observed`/`unclear`/`absent`, `detail.content` = paket + version, snapshot av fråga och svar | `current` / `replaced` (ändrat svar ersätter, det gamla finns kvar) / `stale` (överordnat svar ändrat – behöver verifieras) |
| `flag` | Problem eller möjlighet: `detail.type`, `detail.area` (+ ev. svar) | `open` / `resolved` |
| `decision` | Vald lösning: respons-id + version, instruktion, förväntad effekt, bekräftade förutsättningar, **kontextögonblicksbild** (minut, period, resultat, relevanta svar-id:n med värden) | `suggested`, `chosen`, `communicated`, `active`, `evaluated`, `adjusted`, `closed`, `replaced` |
| `evaluation` | Till ett beslut: `quick` (fungerade/delvis/inte/för tidigt + behåll/justera/avsluta) eller `deep` (genomförande, antal situationer, effekter +/−, kommentar, fortsatt beslut) | – |
| `summary` | Halvtidsbild / efteranalys (finns) | – |
| `set_piece` | Fast situation (typ, sida, utfall) | – |

"Ej observerat" = ingen post. "Oklart" och "frånvarande" är explicita
svar (§9). Gamla `kind` (observation, structure, …) får finnas kvar som
läsbar historik men skapas inte längre.

**Nya tabeller:**
- `core.analysis_content_packages`: `id`, `scope` (`global`/`club`/`team`),
  `club_id?`, `team_id?`, `package_key`, `version` (semver),
  `schema_version`, `content jsonb`, `checksum`, `status`
  (`draft`/`active`/`retired`), `imported_by/at`. Aktiva paket är
  oföränderliga; ny version = ny rad. Global läses av alla inloggade, klubb/lag
  enligt RLS.
- `core.tactical_experiences` (§17): `team_id`, `club_id`, `event_id`,
  `decision_item_id`, motståndare, datum, minut, period, resultat,
  `response_key` + version, `factors jsonb` (taktiska faktorer, se §9),
  `own_setup jsonb`, förväntad/observerad effekt, `execution`,
  `situations`, `side_effects`, `next_step`, `comment`, `classification`
  (beräknad enligt §16), `content_version`. Skapas av en RPC när ett beslut
  utvärderas fördjupat (eller efter match), uppdateras om utvärderingen
  kompletteras. RLS: lagets ledare med `match.analysis`; klubbens
  sportansvariga läser klubbens. Aldrig mellan klubbar.

## 6. Beroendemotorn

**Villkor** (JSON, ingen kod): `all` / `any` / `not` över
- `answer`: fråga har svar ∈ mängd (med qualifier),
- `answered` / `unanswered`, `unclear`,
- `flag`: problem/möjlighet inom område,
- `context`: block, period, minut, resultat (leder/lika/under),
- `count`: antal svar inom ett område,
- `decision`: lösning aktiv.

**Regeltyper** (de fyra i §10 är olika villkor på samma format):
1. `activate`: fråga/gren blir föreslagen med prioritet och förklaring.
2. `deprioritize`: fråga blir mindre relevant (t.ex. *Nej* → följdfrågor ned).
3. `focus`: fokusområde i block 3 (2–3 visas).
4. `response`: lösning med `requires` (måste), `supports` (stärker),
   `verify` (saknas → "behöver verifieras"), `blocks`.

**Utvärdering per tick** (vid varje ny post): räkna fram aktuella svar →
aktiva regler → kandidatfrågor sorterade på (prioritet, block, beroende
av nyss besvarad, inte redan besvarad/hoppad) → topp N per block
(konfigurerbart, standard 8–12 i block 2, 4–6 i block 3). Lösningar:
alla `requires` uppfyllda → förstahandsförslag; delvis (svar *ibland*,
*delvis*) → situationsberoende; `verify` saknas → att undersöka. Max tre,
rangordnade på regelns prioritet × stöd × erfarenhet (§9). En
*behåll*-respons föreslås när aktiv instruktion utvärderats positivt.

**Förklaringar:** varje förslag bär de villkor som uppfylldes ("Kort
uppspel + spelväg kant") – det är texten bakom "Varför".

**Stabilitet i UI:** frågan som visas byts inte medan den är öppen; nya
förslag läggs i kön och syns efter svar/hoppa.

**Ändrat överordnat svar:** beroende svar markeras `stale` (lokalt
beräknat, ingen radering); de visas med "verifiera" och kan bekräftas
med ett tryck.

## 7. Innehållsschema

`docs/content/live-analysis-content.schema.json` (JSON Schema 2020-12)
och en validator i Dart (`analysis_content_validate.dart`) som används
vid import och i tester. Paketets delar, alla med stabila id:n och
texter `{sv, en}`:

```json
{
  "schema_version": 1,
  "package": {"key": "teamzone.global", "version": "1.0.0", "scope": "global"},
  "blocks": [{"id": "b1", "minutes": [0, 5]}, …],
  "areas": [{"id": "build_up", "label": {…}}, …],
  "questions": [{
    "id": "q.build_up.type", "block": "b1", "area": "build_up",
    "type": "single",           // single|multi|yes_no_sometimes|yes_partly_no|number|formation|position|shirt|direction|zone|frequency|outcome
    "label": {"sv": "Uppspel", "en": "Build-up"},
    "answers": [{"id": "short", "label": {…}}, {"id": "long", …}, {"id": "varied", …}],
    "exclusive": ["none", "unclear"], "allow_unclear": true, "allow_other": false,
    "priority": 50
  }],
  "rules": [{"id": "r.short_build_up", "type": "activate",
             "when": {"answer": {"q": "q.build_up.type", "in": ["short"]}},
             "then": ["q.build_up.first_line", "q.build_up.keeper", …], "priority": 80}],
  "responses": [{"id": "resp.close_inside", "version": 1, "name": {…},
                 "command": {…}, "instruction": {…}, "effect": {…},
                 "requires": […], "supports": […], "verify": […],
                 "risks": […], "abort": {…}, "evaluate": {"effects": [...]},
                 "factors": ["build_up.short", "route.wide", …],
                 "tacticsboard": null}],
  "principles": […], "profiles": […]
}
```

- Import/export: JSON-fil via Webtools eller appen (klubbadmin för klubb,
  huvudtränare för lag, TeamZone-admin för global). Valideras i klienten
  och i en `api.import_analysis_content`-RPC (storlek, schema_version,
  unika id:n, alla referenser finns, inga okända regeltyper). Ingen
  exekverbar kod finns i formatet.
- **Sammanslagning:** global ← klubb ← lag ← match: senare nivå kan lägga
  till frågor/responser, ändra prioritet, dölja och sätta lagets
  terminologi/kommando; aldrig ändra ett annat pakets id.
- **Startinnehåll:** ett litet *exempelpaket* från specens exempel (block 1
  komplett, grenarna i §7 och exempel A–D i §8, referenslösningarna i
  §13), uttryckligen inte slutgiltigt. Ert eget innehåll importeras sedan.

## 8. Erfarenhetsbanken

- Rad per utvärderat beslut (§5). **Klassificering** (§16) beräknas av
  genomförande × effekt × antal situationer: positiv, justera,
  ompröva, otillräckligt testad, ej rättvisande test, för lite underlag.
- **Faktorer**: varje svar kan i innehållet ha taktiska faktor-taggar
  (`press.high`, `build_up.short`, `route.wide`, …) med vikt. Vid beslut
  sparas matchens faktorer.
- **Likhet**: viktad Jaccard över faktorer + samma respons (oavsett
  version eller med versionsavdrag) + egna förutsättningar. Bara
  erfarenheter med klassen *positiv/justera/ompröva* räknas som tester;
  övriga visas som "otillräckligt testad".
- **Rangordning**: erfarenhet justerar en lösnings ordning med en
  begränsad faktor; `requires` avgör alltid först (§18). Under 3 tester
  visas "litet underlag".
- **Läsning**: `api.list_tactical_experiences(team, response_keys)`
  hämtas vid analysstart och cachas offline; skrivs via
  `api.save_tactical_experience` (kräver nät, köas annars).
- **Sökning/filter**: egen vy under Match → Erfarenheter (motståndare,
  lösning, klass, period); återkommande genomförandeproblem per lösning.
- **Förbered**: `training_need`-tagg per lösning för framtida koppling
  till Säsongsplanering (§25), Tacticsboard-referens på responsen.

## 9. Användargränssnitt

En arbetsyta i Analys (Live-växeln Rapportering | Analys finns kvar).

```
┌────────────────────────────────────────────┐
│ 1–0 · 12' · 1:a halvlek            Synkat  │
│ Block 2 · Beteenden  ●●○   (Nästa block ›) │
│ 4-3-3 · Kort · Hög press · Återerövrar  ✎  │  ← matchbild, tryck = ändra
├────────────────────────────────────────────┤
│ Antal i första uppspelslinjen              │  ← en fråga i taget (mobil)
│ [ 2 ]  [ 3 ]  [ 4 ]  [ 5+ ]                │
│ [ Oklart ]                       Hoppa ›   │
├────────────────────────────────────────────┤
│ ▸ Lösning: STÄNG INSIDAN (förstahand)      │  ← syns när motorn har en
├────────────────────────────────────────────┤
│ Problem  Möjlighet  Övrigt  Ångra  Aktiva 2│  ← alltid synlig
└────────────────────────────────────────────┘
```

- Besvarade frågor fälls ihop i matchbildsraden; ett tryck öppnar och
  ändrar (ersätter, historiken finns kvar).
- **Problem/Möjlighet**: ett tryck → område (uppspel, press, kant, djup …)
  → motorn prioriterar om.
- **Övrigt**: alla frågor per område + fasta situationer, utan att lämna
  arbetsytan.
- **Lösningskort**: namn, kommando, instruktion, kort varför; "Mer" visar
  förutsättningar (✓/?/✗), risker, avbrott, utvärdering, erfarenhet.
  Knappar *Välj*, *Kommunicerad*, *Aktivera*, *Spara till senare*.
- **Aktiva**: aktiva instruktioner med snabbutvärdering (ett tryck) och
  diskret påminnelse; fördjupad utvärdering i ett ark.
- **Surfplatta/desktop**: tre kolumner – frågor | matchbild | lösningar +
  aktiva. Samma flöde.
- **Mobil, städad 2026-12-09** (användaren: gränssnittet var stökigt på
  mobil):
  - Matchbilden är en rad, "Matchbilden · 28 svar · 2 att kontrollera", som
    fälls ut på plats. Varje rad visar hela frågan och svaret i stället för
    lösryckta svarsknappar. Surfplattan visar den utfälld.
  - Lösningskorten har inga fasrubriker längre (avviker från önskemålet
    2026-12-07). Fasen står på kortets andra rad med fasens ikon och färg.
    De tre bästa visas, resten bakom "Visa fler (n)". Det korta varför står
    i arket.
  - Blockflikarna: på mobil har det valda blocket sitt namn och de andra
    sitt nummer (bock när det är klart).
  - "Det räcker för det här blocket" är en rad med länken Fler frågor.
  - Klockan: från minut 150 visas "Klockan går fortfarande" i stället för
    minuten (en match som aldrig avslutats i Rapportering visade 361').
- **Toppen på två rader 2026-12-12** (användaren: fortfarande för mycket
  plottrig information överst; förslaget godkänt):
  - Rad 1: resultat och minut ("0–0 · 23'", halvleken står inte längre ut;
    från minut 150 "Klockan går"), blocket som en liten meny
    ("Fördjupning 8/8 ▾") i stället för en flikrad, matchbildsikonen och
    synken som ikon. Ordet syns bara vid Offline.
  - Rad 2: besluten som chips med bara kommandot. Ikonen visar läget, ordet
    (Aktiv, Vald, Sparad) står i tooltip.
  - Raden "Klart för blocket – titta på matchen" är borta. Fler frågor och
    öppna Problem/Möjlighet står på rubrikraden "Lösningar · …". Utan
    lösningar visas raden ändå, utan ordet Lösningar.
  - Gäller alla storlekar (kod: workspace_top.dart).

## 10. Migreringsstrategi

- Inga analysdata finns på live-DB. På test-DB finns testmatcher: de
  gamla posterna behålls skrivskyddat (läses i Efteranalys som "Äldre
  analys" tills fas 4) – ingen radering utan godkännande.
- Migrationer är additiva: vidgade `kind`/status-villkor, två nya
  tabeller, nya RPC:er. `club_analysis_responses` lämnas orörd tills
  klubbens innehåll flyttats till paket; borttagning blir ett separat,
  godkänt steg.
- **Ingen parallell upplevelse:** den nya arbetsytan byggs bakom en
  byggflagga som bara är på i testbygget tills fas 1 är verifierad; då
  byts Analys helt och den gamla UI:n nås inte längre. Koden tas bort i
  fas 4.
- Produktion (live-DB och app.teamzoneapp.se) först efter ert godkännande.

## 11. Implementationsordning

Varje steg avslutas med tester, analys och verifiering; commit/driftsättning
när ni säger till.

**Fas 1 – Ersätt arbetsflödet**
- 1a. Innehållsschema + Dart-modell + validator + exempelpaket (block 1,
  grenar för kort/långt/varierat uppspel, hög/mellan/låg press,
  omställningar). Enhetstester. *Ingen DB.*

  **Byggt 2026-12-06:**
  - Schema `docs/content/live-analysis-content.schema.json` och guide
    `docs/content/README.md` för den som skriver innehåll.
  - `lib/src/features/match_workspace/live_analysis/` (ny mapp, så det
    gamla kan tas bort i sin helhet senare): `content_model.dart`
    (paket, block, områden, faktorer, frågor med standardsvar och Oklart/
    Annat, regler, responser), `content_conditions.dart` (villkoren som
    data), `content_validate.dart` + `content_validate_refs.dart`
    (form, unika id:n, referenser, svar som hör till frågan, gränser:
    2 MB, åtta nivåer villkor; okända nycklar är fel; fel med JSON-plats).
  - Exempelpaket `assets/live_analysis/teamzone_example.json`
    (`teamzone.example@0.1.0`): 68 frågor (8 i grundbilden), 19 regler
    (grenarna i specens §7, fokus A–D, ett problem- och ett
    möjlighetsberoende, nedprioritering vid Nej), 6 lösningar (de tre
    referenslösningarna i §13, andrabollar, spela förbi återerövring,
    behåll). Inte registrerat i pubspec än (görs när appen läser det, 1d).
  - Tester: `test/live_analysis_content_test.dart` (16): exempelpaketet
    är giltigt, schema och kod har samma uppräkningar, trasiga paket
    avvisas med rätt plats.

  **Avvikelser:**
  - Ingen generell JSON Schema-motor i appen (inget nytt beroende):
    Dart-validatorn är den som gäller, och ett test håller schemats
    uppräkningar i takt med koden.
  - Sammanslagning av nivåer (global ← klubb ← lag ← match) flyttas till
    4b, där import byggs; motorn i 1b arbetar mot ett paket.
  - Eksjös spelprinciper ligger inte i det globala exempelpaketet (de är
    lagets, §22) utan kommer som lagpaket.
  - `$schema` får finnas i paketets rot (för redigerare).
- 1b. Beroendemotorn (frågor, prioritet, förklaring, stale, block 3
  fokusområden). Enhetstester per acceptanskriterium 3–10, 13–14.

  **Byggt 2026-12-06:**
  - `live_analysis/engine_state.dart`: vad motorn läser (aktuella svar med
    ordning och första ordning, hoppade frågor, Problem/Möjlighet, beslut,
    block/period/minut/resultat), `tapAnswer` (enkelval ersätter, flerval
    växlar, exklusiva svar står ensamma), `validAnswer`, `blockAt`.
  - `live_analysis/engine.dart`: `conditionHolds` (alla villkorstyper)
    och `evaluateEngine` → föreslagna frågor i ordning med "varför",
    sänkta frågor, fokusområden (högst paketets antal), varje svars
    ställning och framsteg per block.
  - **Rangordning:** styrka = högsta prioritet bland reglerna som håller
    (grundbildens frågor: frågans egen) + 15 om en regel läser frågan som
    nyss besvarades (följdfrågan direkt) + 10 om regeln läser en
    Problem/Möjlighet-markering − 20 per block före det aktuella − 10 per
    block efter. Lika poäng: ordningen i den starkaste regelns lista, sedan
    frågans prioritet, sedan paketets ordning. Högst paketets antal per
    block. En `deprioritize`-regel som är minst lika stark som det som
    för fram frågan tar den ur förslagen (den finns kvar i Övrigt).
  - **Ställning:** *historisk* = ingen regel för fram frågan längre (svaret
    finns kvar, används inte); *verifiera* = en fråga dess regler läser har
    ändrats efter svaret. Ett nytt svar (samma eller annat) gör den
    aktuell igen. Inget raderas.
  - Tester: `test/live_analysis_engine_test.dart` (14), spårade mot
    acceptanskriterierna 3–14 i specen.

  **Avvikelser och beslut:**
  - I block 1 går grundbilden före följdfrågorna; följdfrågorna föreslås
    och leder så fort tränaren är i block 2 (eller går vidare). Problem
    och Möjlighet går före oavsett block.
  - Att frågan som visas inte byts under tummen är arbetsytans sak (1d):
    motorn är tillståndslös och räknar om vid varje registrering.
  - Lösningar (responser) räknas i 2a, inte här.
- 1c. Migration A (test-DB): nya `kind`/statusar, `analysis_content_packages`
  + läs-RPC. SQL-test.

  **Byggt 2026-12-06:**
  - `supabase/migrations/20270526090000_live_analysis_2_items.sql`, körd
    och loggad på test-DB (hgcshgunvooyudvrcpig), inte live. Additiv: inget
    tas bort, gamla poster (49 på test-DB) orörda.
  - Nya `kind` `answer`, `flag`, `decision`, `set_piece` med formkontroller
    (svar: fråge-id + 1–20 svar-id:n; flagga: typ + område; beslut:
    respons-id) och statusar enligt §5. Beslut efter `suggested` kräver
    `match.plan`, som justeringar.
  - Ändrat svar: en ny `answer`-post som nämner den gamla i `related_ids`;
    en trigger sätter den gamla till `replaced` (med versionsrad). Inget
    raderas.
  - `core.analysis_content_packages`: RLS på och inga direkta rättigheter;
    aktivt paket är fryst, utgånget kan inte bli aktivt igen; unikt per
    scope/ägare/nyckel/version; checksumma och rad måste stämma med
    innehållet.
  - `api.get_analysis_content(event)`: matchens aktiva paket (global, klubb,
    lag) för den som får analysera matchen.
  - Test: `supabase/tests/live_analysis_2.local.mjs`; det gamla
    `match_live_analysis.local.mjs` passerar oförändrat.

  **Avvikelser:**
  - Ingen status `stale` och inget `detail.qualifier`: att ett svar behöver
    verifieras räknar motorn fram (1b), och Oklart/frånvarande är vanliga
    svar-id:n i paketet. Färre lagrade tillstånd som kan bli fel.
  - Paket läses inte direkt ur tabellen (planen sa RLS per scope) utan bara
    via matchen, med matchens analysrätt. Import kommer med 4b.
  - Utvärdering av beslut använder befintlig `evaluation`.
- 1d. Arbetsytan (mobil + surfplatta) med svar, ändra, ångra, hoppa,
  oklart, Övrigt, Problem/Möjlighet, fasta situationer. Byggflagga.

  **Byggt 2026-12-06:**
  - `live_analysis/workspace_*.dart`: innehåll (`workspace_content`),
    poster och motortillstånd (`workspace_records`), styrning
    (`workspace_controller`), frågekort (`workspace_question`), ark
    (`workspace_sheets`) och vyn (`workspace_view`).
  - Byggflagga `--dart-define=LIVE_ANALYSIS_2=true`: då visar Live → Analys
    den nya arbetsytan i stället för den gamla. Utan flaggan är allt som
    förut (de gamla analystesterna passerar oförändrade).
  - En fråga i taget med stora svarsknappar; ett val registrerar direkt,
    flerval ges med Klar. Oklart och Hoppa ligger under svaren. Frågan på
    skärmen byts inte förrän den besvarats eller hoppats över.
  - Matchbilden: aktuella svar som chips; ett tryck öppnar frågan och ett
    annat svar ersätter (det gamla finns kvar i historiken). Svar som
    behöver verifieras märks, och samma svar igen bekräftar.
  - Blockväljare med framsteg (besvarade/aktuella). Blocket följer minuten;
    tränaren kan gå före eller stanna tills minuten når nästa block.
  - Alltid nåbart längst ned: Problem, Möjlighet (område med ett tryck),
    Fast situation (vår/deras + typ), Övrigt (alla frågor per område),
    Ångra. Öppna markeringar visas och bockas av som lösta.
  - Surfplatta/desktop (≥ 840 px): frågan till vänster, matchbild,
    markeringar och "Sedan" till höger.
  - Innehåll: matchens aktiva paket via `api.get_analysis_content` (sparas
    på enheten för offline), annars det inbyggda exempelpaketet
    (`assets/live_analysis/teamzone_example.json`, nu registrerat i
    pubspec).
  - Test: `test/live_analysis_workspace_test.dart` (12).

  **Avvikelser och beslut:**
  - Aktuellt svar = senaste aktiva svarsposten för frågan. Serverns
    `replaced` är information; enheten bygger inte på den, så Ångra (void)
    gör det tidigare svaret aktuellt igen på alla enheter utan omskrivning.
  - Hoppa och valt block sparas bara på enheten (ingen post): det är
    navigering, inte analys. Ångra gäller enhetens egna steg i passet.
  - Paketlager (global ← klubb ← lag) slås inte ihop än: det mest
    specifika giltiga paketet används helt. Sammanslagning kommer med 4b.
  - Fast situation sparar typ och vems; utfall läggs till om det behövs
    (ingen fråga om det i paketet än).
  - Lösningskort och Aktiva kommer i fas 2 (2a–2c).

  **Efter återkoppling 2026-12-06** ("väldigt många frågor", "otydligt
  vilket skede/situation det gäller"):
  - Områden får ett valfritt `situation` i paketet: `shape`
    (Organisation), `their_ball` (De har bollen), `our_ball` (Vi har
    bollen), `they_win` (De vinner bollen), `they_lose` (De tappar
    bollen). Visas som färgad rubrik med ikon över varje fråga, i
    ändringsarket och i Övrigt; områdets namn läggs till när flera delar
    skede ("VI HAR BOLLEN · Deras press").
  - Efter rubriken står frågans stadium ur paketets block: "Grundbilden
    0–5 min", "Beteenden 6–15 min", "Fördjupning från 16 min".
  - Matchbilden grupperas per område under samma rubrik. På telefon
    kommer frågan först och matchbilden under den; "Sedan" visas bara på
    bred skärm.
  - Exempelpaketet 0.3.0: grundbilden är fem frågor (formation,
    presshöjd, speluppbyggnad, när de vinner, när de tappar); formation
    med/utan boll och presskaraktär finns bara i Övrigt. Högst 5/5/4
    förslag åt gången i block 1/2/3 (var 8/10/5).
  - Paketversioner 0.2.0 (uppspelsform 3+2 m.fl., presslinje 1+2) och
    0.3.0 skiljer svar gjorda med olika innehåll åt.
- 1e. Byt Analys till den nya arbetsytan; gamla UI ej nåbar. Två-enhetstest.

  **Byggt 2026-12-06:**
  - `LiveAnalysis2.enabled` (i `workspace_content.dart`) är på i alla
    byggen utom `TEAMZONE_ENV=production`; där finns den gamla Analys
    kvar tills den nya godkänts för produktion. `LIVE_ANALYSIS_2` kan
    fortfarande slå på eller av i vilket bygge som helst. I testbygget nås
    den gamla Live-analysen inte längre (Efteranalysens äldre analys läses
    som förut).
  - Test: `test/live_analysis_two_devices_test.dart` (3): två enheter på
    samma match – svar, ändring och Ångra (bara egna steg) når den andra;
    Problem markerat på den ena bockas av på den andra; offline registreras
    direkt och delas när nätet är tillbaka. I `match_live_analysis_ui_test`
    öppnar Live → Analys den nya arbetsytan; de gamla testerna kör med den
    gamla (avstängd i `setUp`).

  **Avvikelser:**
  - Ett test-värde i stället för en ren konstant: de gamla UI-testerna ska
    gå tills koden tas bort i 4d.
  - Produktion byts inte i 1e (planen sa "byt Analys"): det kräver ert
    godkännande, och live-DB saknar 1c:s migration.

**Fas 2 – Taktiskt beslutsstöd**
- 2a. Responsdefinitioner i paketet, matchning, förutsättningar, max tre,
  referenslösningarna från §13.

  **Byggt 2026-12-06:**
  - `live_analysis/solutions.dart`: paketets responser matchas mot
    svaren. Alla `requires` måste gälla och `blocks` får inte gälla.
    Ställning: *förstahand* (allt gäller), *att undersöka* (en
    `verify`-fråga obesvarad eller Oklart), *situationsberoende*
    (`situational_when` gäller eller en `verify` är besvarad utanför).
    Ordning: ställning, sedan prioritet + 10 per `supports` som gäller
    − 5 per okontrollerad förutsättning, sedan paketets ordning. Högst
    `max_solutions` (3).
  - `workspace_solutions.dart`: upp till tre korta kort under frågan
    (telefon) eller överst till höger (surfplatta): kommandot, ställning
    och varför på en rad. Ett tryck öppnar arket med instruktion, varför,
    förväntad effekt, förutsättningar ✓/?/✗ (ett tryck på en går till
    frågan), risker och "Avbryt om".
  - Beslut (`kind = decision`) läses in i motorns tillstånd; en lösning
    som redan är vald/aktiv föreslås inte igen, en avslutad kan föreslås.
  - Test: `live_analysis_solutions_test.dart` (9, matchningen),
    `live_analysis_solution_cards_test.dart` (2, korten).

  **Avvikelser:**
  - En *behåll*-respons erbjuds först när en instruktion har utvärderats
    (§6); exempelpaketets `resp.keep` har inga krav och skulle annars
    alltid visas. Sedan 2c: när det senast utvärderades som *Fungerar*.
  - Erfarenhet väger inte in i ordningen än (fas 3c).
  - Välj/Kommunicerad/Aktivera/Spara till senare kom med 2b; i 2a var korten
    bara förslag.
- 2b. Lösningskort, beslut med statuskedja och kontextögonblicksbild,
  aktiva instruktioner, motstridighetsvarning, egen/anpassad instruktion.

  **Byggt 2026-12-06:**
  - Ett beslut är en post `kind = decision`: `definition_key` och
    `detail.response` = responsens id (egen instruktion: `own`),
    `detail.version`, `area`, `instruction` (högst 500 tecken),
    `adapted`/`own`, paketversionen och `context` – ögonblicksbilden:
    period, minut, ställning, block, lösningens ställning och svaren på
    de frågor responsen läser (egen instruktion: upp till 12 aktuella
    svar). Namn och kommando sparas i `definition_snapshot`, så historiken
    står kvar om paketet ändras.
  - Statuskedja: *sparad* (`suggested`) → *vald* (`chosen`) →
    *kommunicerad* → *aktiv*; *avslutad* (`closed`) och *ersatt*
    (`replaced`) lämnar listan men står kvar i historiken.
  - Lösningsarket har Välj, Anpassa och välj (redigera instruktionen) och
    Spara till senare. Välja och stega kräver rätt att planera matchen
    (`match.plan`, samma som servern kräver); spara räcker
    analysrätten.
  - Remsan *Aktiva* under blockväljaren: varje beslut i kraft och varje
    sparat som ett chip (kommando · status). Ett tryck öppnar beslutet med
    nästa steg (Kommunicerad/Aktivera), Välj för ett sparat och Avsluta.
  - Motstridighet: finns redan ett beslut i kraft i samma område frågar
    appen *Ersätt*, *Behåll båda* eller *Avbryt* innan det nya sparas.
    Ersatta pekas ut i det nyas `related_ids`.
  - *Egen instruktion* (för den som får besluta): område, kommando och
    text, sparas direkt som vald.
  - Kod: `workspace_decisions.dart` (del av kontrollern),
    `workspace_decide.dart` (ark, remsa, motstridighet),
    `LiveRecords.decision` i `workspace_records.dart`.
  - Test: `live_analysis_decisions_test.dart` (5).

  **Avvikelser:**
  - Paketformatet har inget fält för vilka responser som motverkar
    varandra; motstridighet avgörs därför på samma område. Ett eget fält
    kan läggas till i paketet senare.
  - Utvärdera/justera (`evaluated`, `adjusted`) kom med 2c; i 2b
    slutade kedjan på *aktiv*.

- 2c. Utvärdering och justering av beslut (tabellen i §2 kallar det 2c;
  ordningen hade lagt det i 3a, som nu bara har erfarenhetsdelen kvar).

  **Byggt 2026-12-06:**
  - En utvärdering är en post `kind = evaluation` (befintlig kind och
    status: `working`, `partly`, `not_working`, `too_early`) med
    `related_ids` = beslutet. `detail.type` = `quick` eller `deep`.
  - **Snabb** (ett tryck i beslutets ark): Fungerar / Delvis / Fungerar
    inte / För tidigt. Allt utom *För tidigt* gör beslutet *utvärderat*.
  - **Fördjupad** (ark): effekt (vad det gav) skild från genomförande
    (`execution`: bra/delvis/dåligt), antal situationer (0, 1–2, 3–5,
    6+), paketets `evaluate`-effekter (+/−/neutrala), kommentar (högst
    500 tecken) och fortsatt beslut (`decision`: behåll/justera/avsluta,
    samma värden som gamla flödet). Justera tar en ny instruktion,
    Avsluta stänger beslutet.
  - **Justera** (även direkt i arket): ny instruktion, status *justerad*,
    `adapted`; den gamla texten finns i auditloggen.
  - **Påminnelse**: ett diskret ikon-byte på chippet i Aktiva när en
    instruktion på planen (aktiv, utvärderad, justerad) gått 5
    matchminuter sedan den började gälla (`active_from`, sätts vid
    Aktivera och Justera) eller senast utvärderades. Utan matchklocka
    ingen påminnelse.
  - *Som nu* (`kind: keep`) föreslås när ett beslut i kraft senast
    utvärderades som *Fungerar* (motorns `EngineDecision.evaluation`).
  - Utvärdera kräver analysrätt; det som ändrar beslutet (utvärderat,
    justerat, avslutat) kräver planrätt, som på servern. Ingen migration.
  - Kod: `workspace_evaluations.dart` (del av kontrollern),
    `workspace_evaluate.dart` (ark), `LiveRecords.evaluation`.
  - Test: `live_analysis_evaluations_test.dart` (7).

  **Avvikelser:**
  - Påminnelsen räknar matchtid, inte klocktid: det är matchens förlopp
    som avgör om en instruktion hunnit prövas.
  - *Delvis* räknas inte som positiv för *Som nu*.

**Fas 3 – Utvärdering och erfarenhet**
- 3a. (Utvärderingen byggdes i 2c.) Kvar: koppla den till
  erfarenhetsbanken (3b).
- 3b. Migration B: `tactical_experiences` + RPC:er + RLS-tester.

  **Byggt 2026-12-06:**
  - Migration `20270527090000_tactical_experiences.sql` (additiv): tabellen
    `core.tactical_experiences`, en rad per beslut. Körd och loggad på
    test-DB, inte live.
  - `api.save_tactical_experience(beslut, utvärdering, extra)`: servern
    hämtar själv match, motståndare, datum, period, minut, ställning,
    lösning + version, instruktion, svaren beslutet togs på, effekt,
    genomförande, situationer, effekter, fortsatt beslut och kommentar
    ur posterna. Enheten lägger bara till det som kräver paketet:
    faktorer (från aktuella svar och lösningen), vilka effekter som var
    negativa och förväntad effekt. Bara från en fördjupad utvärdering
    av just det beslutet. Sparas igen → samma rad uppdateras.
  - Klassificering (§16) räknas på servern
    (`internal.tactical_classification`): positiv, justera, ompröva,
    otillräckligt testad, ej rättvisande test, för lite underlag. Bara de
    tre första räknas som tester (§18, används i 3c).
  - `api.list_tactical_experiences(lag, lösningar)`: lagets ledare med
    `match.analysis` och klubbens Sportansvarig (`club.teams.read`)
    läser; aldrig över klubbgränsen. En ångrad utvärdering tar bort
    erfarenheten ur listan. Tabellen kan inte läsas direkt.
  - Appen: `live_analysis/experiences.dart`. Efter en fördjupad
    utvärdering väntar erfarenheten i en kö på enheten tills
    utvärderingen nått servern, sparas sedan; utan nät ligger den kvar
    (även över omstart), en som servern vägrar släpps och rapporteras.
  - Test: `supabase/tests/tactical_experiences.local.mjs` (regler,
    klassificering, behörighet), `live_analysis_experiences_test.dart` (4).

  **Avvikelser:**
  - Egen organisation (`own_setup`) är tom tills lagets profil finns i
    nya flödet (4b).
  - Snabbutvärderingar blir inga erfarenheter; de saknar genomförande
    och skulle bara bli "otillräckligt testad".
  - Klassificeringen kräver känt genomförande; utan det blir det
    "otillräckligt testad" (§16: ett utfall får inte tillskrivas
    lösningen utan att genomförandet är känt).
- 3c. Likhet, rangordning, "tidigare liknande situationer" på kortet,
  sök-/filtervy.

  **Byggt 2026-12-06:**
  - `live_analysis/experience_match.dart` (ren): likhet = viktad Jaccard
    över faktorer (paketets vikter, annars 1), bara mot samma lösning;
    annan version räknas × 0,8; minst 0,3 för att räknas som liknande.
    Sammanfattning per lösning: fungerade/delvis/inte bland *tester*
    (positiv, justera, ompröva), övriga som "ej fullvärdigt testade",
    upp till tre positiva effekter och tre problem, antal gånger
    genomförandet brast.
  - Rangordning: `bonus` = balansen bland testerna × säkerhet (antal
    tester / 5, högst 1) × 8 poäng. Högst ±8, mindre än ett uppfyllt
    `supports` (10): flyttar lösningar som ligger nära varandra, aldrig
    förbi en klart starkare och aldrig in en vars krav inte gäller.
  - Arbetsytan läser lagets erfarenheter när matchen öppnas (sparas på
    enheten för offline) och igen efter att en ny sparats.
  - Lösningskortet: en rad "Tidigare liknande: 2 fungerade · 1 delvis ·
    1 inte" (+ "litet underlag" under 3 tester). Arket: siffrorna, vad
    som sågs när det fungerade, tidigare problem, ev. träningsbehov och
    en rad om osäkerhet ("Samband i tid, inte bevisad orsak").
  - Match → **Erfarenheter** (ny flik i Match-modulen, alla byggen utom
    produktion): sök (motståndare, lösning, kommentar), filter på
    lösning, klass och halvlek, och "Återkommande genomförandeproblem"
    (lösningar där genomförandet brustit minst två gånger) med
    lösningens träningsbehov.
  - Test: `live_analysis_experience_match_test.dart` (7).

  **Avvikelser:**
  - Träningsbehov har bara id i paketet; vyn har svenska namn för
    specens exempel (§25), annars visas id:t. Bör få etiketter i paketet.
  - Vyn använder appens medföljande paket för namn (ingen match finns att
    hämta paket via).

  **Rättat efter test 2026-12-06 (paket 0.3.1):**
  - FÖRBI läste bara "Var finns fri spelare utanför pressen?", som bara
    ställs vid samordnad återerövring. Vid individuell återerövring
    kom den fria ytan från "Fri yta utanför pressen" och lösningen
    föreslogs aldrig. Nu räcker endera frågan.
  - När blocket inte har fler frågor och ingen lösning passar säger
    arbetsytan det (ändra ett svar, markera Problem/Möjlighet eller
    skriv egen instruktion) i stället för att vara tyst.

**Fas 4 – Sammanställning och kvalitet**
- 4a. Halvtidsbild och efteranalys från nya poster (tre budskap,
  kronologi, slutföra utvärderingar efter match), återaktivera grenar i
  andra halvlek.

  **Byggt (2026-12-07):**
  - **Fråga igen** (återaktivera grenar): i Övrigt har varje område med
    svar knappen "De har ändrat sig här – fråga igen". Områdets frågor
    räknas då som obesvarade för motorn (`EngineState.reopened`), får
    inget blockavdrag och motiveras "Fråga igen: de har ändrat sig här".
    Ett nytt svar – även samma som förut – registreras som en ändring
    med historik.
  - **Halvtidsbild**: knapp i arbetsytans huvud öppnar bilden för
    perioden: grundstruktur, beteenden per fas, hot och möjligheter
    (Problem/Möjlighet), aktiva instruktioner, genomförda förändringar
    med utvärdering och kvarstående frågetecken. Tre budskap – Förhindra
    eller korrigera, Utnyttja, Behåll och förstärk – föreslås ur bilden
    och lösningsförslagen, redigeras och sparas av den som får planera
    matchen.
  - **Efteranalys** (Match → Analys, alla byggen utom produktion): för
    en match analyserad med nya arbetsytan visas "Slutför
    utvärderingarna" (beslut på planen utan utvärdering, snabbknappar och
    Fördjupad), matchbilden efter matchen med tre budskap, sparade
    halvtidsbudskap, och hela matchen i ordning (svar, Problem/Möjlighet,
    beslut, utvärderingar, fasta situationer, budskap) samt matchens
    erfarenheter.
  - Test: `live_analysis_after_match_test.dart` (6).

  **Avvikelser:**
  - "Fråga igen" sparas på enheten; ändringen syns för andra enheter
    först när ett svar ges på nytt.
  - Budskapen sparas som befintlig typ `summary` med nycklarna
    `live2.halftime.p<n>` och `live2.after` – ingen migrering.
  - En match analyserad med det gamla flödet (eller inte alls) behåller
    den gamla efteranalysen orörd.
  - Ingen PDF-export av den nya efteranalysen än.

- 4b. Import/export av innehåll (validering i klient + RPC), Eksjö-profilen
  som lagpaket.

  **Byggt (2026-12-07):**
  - Migration `20270528090000_analysis_content_import.sql` (additiv):
    `api.import_analysis_content` (lag: `match.plan`, klubb:
    `club.admin`, global: TeamZones supportadmin),
    `api.list_analysis_content`, `api.export_analysis_content` och
    `api.retire_analysis_content`. En ny version gör den förra
    "Tidigare" (retired) och ändrar den aldrig. Servern kontrollerar
    storlek, schemaversion, paketets nyckel/version/nivå, okända delar,
    unika id:n, regeltyper och att frågor och regler pekar på block,
    områden och frågor som finns i paketet eller i nivåerna under.
    Körd och loggad på test-DB.
  - Lager (`content_merge.dart`): global ← klubb ← lag. En senare nivå
    lägger till och ersätter med samma id (prioritet, egna ord, eget
    kommando). Basen är TeamZones globala paket, annars exempelpaketet i
    appen. En nivå som skulle göra innehållet ogiltigt hoppas över och
    rapporteras, så en matchanalys stoppas aldrig av ett trasigt paket.
  - Match → **Analysinnehåll** (alla byggen utom produktion): paketen per
    nivå (Används/Tidigare), Importera paket (JSON-fil; kontrolleras i
    appen mot nivåerna under innan något skickas, med antal frågor,
    regler, lösningar och principer att bekräfta), Exportera (JSON) och
    Sluta använda.
  - Eksjö A:s lagpaket `docs/content/packages/eksjo-a.team.json`:
    vägledande princip och de tre spelprinciperna, och lagets kommando
    FÄLLA KANT på kantpressen (`resp.lock_wide`). Lagt på test-DB för
    IF Eksjö Fotboll A. Principerna visas som "Vår spelidé" i halvtids-
    och efterbilden.
  - Test: `supabase/tests/analysis_content_import.local.mjs`,
    `live_analysis_content_layers_test.dart` (11).

  **Avvikelser:**
  - Ingen "dölj": en nivå kan ersätta en fråga (t.ex. lägre prioritet)
    men inte ta bort den, eftersom regler i andra nivåer kan peka på den.
  - Servern kontrollerar referenser och form på toppnivå; den fullständiga
    kontrollen (svar, villkor, gränser) gör appen på hela det lagrade
    innehållet före import och varje gång innehållet läses.
  - Eksjös övriga kommandon (Sex hög, Sex låg, Driv, Locka, Bakom,
    Isolera, Vänd, Säkra) saknar lösningar i exempelpaketet och ligger
    bara i paketbeskrivningen. FÄLLA KANT på `resp.lock_wide` är ett
    antagande som laget kan ändra genom att importera en ny version.
  - Webtools-import kommer inte nu; appens vy och RPC:erna räcker.
  - Erfarenhetsvyn använder fortfarande appens exempelpaket för namn.
- 4c. Simulerat matchtest i matchtempo (skärmtid mäts mot 75 s/25 min),
  behörighetstester, alla skärmstorlekar.

  **Byggt (2026-12-07):**
  - `test/live_analysis_match_sim_test.dart`: en första halvlek i
    matchtempo. Matchklockan går minut för minut till 25'; tränaren
    tittar en gång per minut och svarar på högst två frågor, markerar ett
    Problem (10'), en fast situation (14'), väljer STÄNG INSIDAN när den
    kommer, tar den till aktiv och utvärderar den. Varje beröring (tryck,
    eller scroll för att nå en knapp) räknas som 2 s inklusive läsning.
  - **Mätning, före ändringarna:** 80 s (telefon) och 110 s
    (surfplatta) – över budget, eftersom motorn alltid fyller på med nästa
    fråga. **Efter:** liten telefon 360×640 64 s, telefon 390×844 62 s,
    liggande telefon 844×390 68 s, surfplatta 1024×768 62 s – alla inom
    75 s, med 14 besvarade frågor och hela beslutskedjan.
  - **Blockets andel** (beslut): `suggestions_per_block` gäller nu också
    hur många frågor blocket lägger fram totalt (besvarade under blockets
    minuter + hoppade). Sedan vilar arbetsytan ("Det räcker för det här
    blocket. Titta på matchen.") med **Fler frågor** ett tryck bort; frågor
    som tränaren själv kallat fram (regler på Problem/Möjlighet) och
    frågor som ställs igen kommer ändå. Nästa block har en egen andel.
    Därmed är paketets antal frågor den spak på skärmtiden som §12
    förutsätter.
  - Lösningsarket: Välj / Anpassa / Spara ligger direkt under
    instruktionen och Varför, före effekt, förutsättningar, erfarenhet och
    risker (förut längst ned: en scroll i matchtempo).
  - Kort skärm (höjd < 700, liten eller liggande telefon): långa svar två
    i bredd och frågan i mindre rubrik, så svaren syns utan scroll.
    Rubrikraden (ställning · minut · halvlek) kortas med … i stället för
    att flöda över på smala telefoner.
  - `test/live_analysis_roles_sizes_test.dart`: läsare / analytiker /
    planerare i arbetsytan (svar, Problem, Möjlighet, fast situation, egen
    instruktion), lösningsarket (Välj/Anpassa bara planerare, Spara även
    analytiker), aktiv instruktion (utvärdera: analytiker och planerare;
    justera/avsluta: planerare), halvtidsbilden (budskapen sparas bara av
    planerare) och efteranalysen. Alla vyer och ark i sex storlekar
    (320×568 till 1600×1000) utan överflöde.
  - Serverns behörigheter är redan testade per steg
    (`live_analysis_2`, `tactical_experiences`,
    `analysis_content_import`, `match_live_analysis`); alla körda igen.

  **Avvikelser:**
  - Skärmtiden är en modell (2 s per beröring), inte en tidtagning med
    människa. Den manuella 25-minuterstesten med två enheter (§13) står
    kvar och görs på telefonen.
  - Liggande telefon: Klar på en flervalsfråga och Välj på en liten
    telefon kan kräva en scroll (räknat i mätningen).

  **Ändring efter test (2026-12-07, beslut av användaren): träffprocent.**
  Testmatchen visade att lösningar krävde för specifika svar innan de
  syntes. Nu:
  - Varje lösning får en träffprocent: varje `requires` väger 2, varje
    `verify` 1; Ibland/Delvis/Varierar ger halva. `supports` påverkar
    bara ordningen (en lösning med alla krav uppfyllda hålls inte nere av
    valfria stöd).
  - Lösningar visas från paketets `settings.solution_threshold`
    (standard 30 %), sorterade på bästa träffprocent, sedan förstahand och
    prioritet (± erfarenhet). Högst `max_solutions`.
  - Kortet: ram och ton går från röd (vid tröskeln) till grön (100 %),
    procenten i en ring. Under 100 % står "Delvis inprickad".
  - Arket listar "Bygger på – tryck för att svara": kraven och
    kontrollerna med ✓ / ◎ (delvis) / ? / ✗; ett tryck öppnar frågan.
  - Ett krav som besvarats annorlunda, eller `blocks` som gäller: visas
    inte (svaret säger att lösningen inte passar).
  - Förstahand i halvtidsbilden gäller fortfarande bara 100 %.

  **Ändring efter test (2026-12-07, beslut av användaren): rubriker och
  svar i arket.**
  - Lösningskorten står under spelfasen de gäller (områdets `situation`):
    t.ex. FÄLLA/STÄNG INSIDAN under "De har bollen", FÖRBI under "De
    tappar bollen". Fasen med bäst träff kommer först; inom fasen bäst
    träffprocent först.
  - Arket visar "Bygger på – tryck för att ändra": varje fråga med svaret
    som redan getts ("Ditt svar: …", annars "Inte besvarad än") och, när
    det inte stämmer, vad lösningen söker ("Passar: …"). Ett tryck öppnar
    svarsknapparna direkt i arket med nuvarande svar markerat; arket
    stannar öppet och procent/status följer med. Faller lösningen under
    tröskeln står "Passar inte svaren längre".

  **Ändring efter test (2026-12-08, beslut av användaren): fler lösningar.**
  Exempelpaketet 0.4.0 har 24 nya lösningar (30 i allt), så att valen i
  varje spelfas leder till något att göra:
  - De har bollen: PRESSA MÅLVAKTEN, SKUGGA SEXAN, MATCHA UPP, MELLANBLOCK,
    STÄNG HALVYTAN (kort uppspel), FÖRSTABOLLEN, DJUPLEDSSKYDD (långt),
    TVINGA LÅNGT (varierat).
  - Vi har bollen: HITTA FRIA, ÖVER PRESSEN, SPELA INSIDE, DRA SEXAN (hög
    press), BYT SIDA, MELLAN LEDERNA (mellanblock), HALVYTOR, BORTRE
    STOLPEN (lågt block), BAKOM BACKEN (yta bakom ytterbacken).
  - De vinner bollen: ÅTERERÖVRA, RESTFÖRSVAR, STOPPA FÖRSTA, KANTSPÄRR.
  - De tappar bollen: INNAN DE SAMLAS, ANFALL RESTEN, VÄGGEN.
  - Varje lösning bygger på ett svar i grundbilden plus ett beteende, så
    den syns (50 %, röd) redan efter grundbilden och blir grön när
    beteendet bekräftas. `max_solutions` höjt från 3 till 5 (schemats
    tak).
  - Innehållet är ett exempel för test, inte slutgiltigt tränarinnehåll.
  - Teknik: paketet passerade 50 kB; Flutter avkodar då `loadString` i
    en annan isolate, som widgettester inte väntar på. Paketet avkodas nu
    direkt (`workspace_content.dart`).
  **Ändring efter test (2026-12-09, beslut av användaren): Problem och
  Möjlighet i alla områden.** Tidigare gav bara Problem i Vårt uppspel och
  Möjlighet i Djupled på kanten frågor; övriga blev bara en markering.
  Exempelpaketet 0.4.1 har en regel (`r.<typ>.<område>`, prioritet 90) för
  varje markerbart område och typ, 14 i allt. Markeringen tar fram
  frågorna om just det, före blockordningen. De nya reglerna har 3 frågor
  var: med 5 gick matchtestet i liggande telefon över 75 s (76 s), med 3
  landar det på 64–72 s. Markeringar påverkar fortfarande inte
  lösningarnas procent; fasta situationer registreras bara.
  **Ändring efter test (2026-12-09, beslut av användaren): fasta
  situationer ger frågor.**
  - Nytt villkor `set_piece` (`type` hörna/frispark/inkast/straff,
    `side` us/them, `min` antal gånger, standard 1) i schemat, validering
    och motor. Som en markering tar det fram sina frågor först, oavsett
    block, och Fast sit. släpper frågan som visas.
  - Exempelpaketet 0.5.0: område `set_pieces` (situation `set_piece`,
    rubrik Fasta situationer, inte markerbart) med 12 frågor och 14
    regler, deras och våra var för sig. Första gången en fråga, när samma
    fasta situation kommer igen (`min: 2`) en eller två till – så att
    matchtempot håller. Straff ger en fråga inför nästa.
  - Avvikelse i matchtestet: tiden för frågor som tränaren själv tar
    fram med en fast situation räknas för sig (tak 8 s); 75 s gäller den
    guidade analysen. Med hörnans fråga i budgeten blev liggande telefon
    76 s, eftersom varje svar där kostar en skrollning.
  - Fasta situationer påverkar inte lösningarna; det finns inga
    lösningar för dem än.
- 4d. Avveckla gamla filer, gamla tabeller efter godkännande.

## 12. Risker och begränsningar

- **Innehållet finns inte än.** Motorn är bara så bra som paketet;
  exempelpaketet räcker för acceptanstest men inte för match. Ert innehåll
  behöver komma i schemaformatet – därför schemat först.
- **Skärmtid 75 s** kräver att varje fråga tar ~2 s: få och stora svar,
  ingen läsning. Mäts i 4c; justeras via innehållets antal frågor.
- **Instabilt UI** när förslag ändras – hanteras med kö (frågan byts aldrig
  under tummen).
- **Två ledare svarar samtidigt** på samma fråga: senaste ersätter, båda
  finns i historiken; konflikt visas som "ändrad av …".
- **Paketversion mitt i match** – låses per match.
- **Erfarenhet med lite data** – visas som osäker; ingen kausalitet
  påstås.
- **Offline**: svar/beslut/utvärdering köas som i dag; import och
  erfarenhetssparande kräver nät (köas).
- **Omfång**: fyra faser är stort; varje steg är självständigt testbart
  och kan pausas.

## 13. Teststrategi

- **Enhetstester** (ren Dart): schema/validator (giltiga + trasiga paket),
  motor (alla villkorstyper, beroendekedjor A–D, stale, prioritet,
  ömsesidigt uteslutande flerval), lösningsmatchning (förstahand/
  situationsberoende/verifiera), klassificering §16, likhet §18.
- **SQL-tester** (`supabase/tests/*.local.mjs`): nya kind/status,
  innehålls-RLS (global/klubb/lag), erfarenheter isolerade mellan
  klubbar, obehörig läser inget.
- **Widgettester**: arbetsytan i stående/liggande/surfplatta, ett tryck
  per svar, ändra/ångra, Problem/Möjlighet, lösning → aktiv →
  snabbutvärdering, Rapportering opåverkad.
- **Acceptans**: en testfil per kriterium-grupp i §29 med spårbar lista.
- **Manuellt**: två enheter mot test-DB, simulerad match 25 min i
  matchtempo med tidtagning.
