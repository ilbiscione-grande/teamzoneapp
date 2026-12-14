# Liveanalys – ny taktisk kärna 1.0 (förslag)

Status: **godkänt med justeringar 2026-12-14; T1 och T2 byggda och väntar
på granskning** – se
[live-analysis-tactical-core-review.md](live-analysis-tactical-core-review.md).
T3 (gränssnittet) börjar efter granskningen.
Styrande specifikation: "TeamZone – Live Analysis: Ny taktisk kärna 1.0"
(inklistrad av användaren 2026-12-14, §1–37). Vid konflikt med tidigare
planer (live-analysis-2.md, -match-mode.md, -responsive.md,
-knowledge-levels.md) gäller specifikationen.

Det här dokumentet är den första leveransen enligt §36: hur det fungerar i
dag, vad som återanvänds, vad som ändras och tas bort, hur den nya banken
representeras, databas, gränssnitt, tester, och luckor i specifikationen.

---

## 1. Hur analysmotorn fungerar i dag

All taktik ligger i ett **innehållspaket** (JSON, deklarativt, ingen kod):
`assets/live_analysis/teamzone_example.json`, version 0.7.0, med 80
frågor, 45 regler, 30 lösningar, 4 taktiska samband och 6 situationer.
Paketet läses av `content_model.dart` och valideras av
`content_validate*.dart`. Klubb- och lagpaket läggs ovanpå (`extends`) och
sparas versionerat i `core.analysis_content_packages`. På testdatabasen
finns lagpaketet `eksjo.a` 1.0.4 (extends `teamzone.example`). Det globala
paketet ligger bara i appen, inte i databasen.

Motorn är ren Dart utan I/O:

- **Frågor** (`engine.dart`, `engine_branches.dart`, `engine_tracks.dart`):
  regler (`when` → `questions`, `priority`) ger poäng; till det kommer
  bonusar för taktiska grenar (kritisk förutsättning +25, bekräfta +20,
  fokus +15, upptäcka +15) och avdrag (ingen nytta −15, bekräftelse −25).
  Varje spår (Vi har bollen / De har bollen) visar en grupp på ca fem
  frågor med svep.
- **Lösningar** (`solutions.dart`): `requires` (krav), `supports`
  (förstärker), `blocks` (stoppar), `verify` (kontroller),
  `situational_when`. Internt en procent av uppfyllda krav; tränaren ser
  Rekommenderad / Situationsberoende / Undersök vidare. Okända kontroller
  ger verifieringsfrågor (`questionsWanted`).
- **Taktiska samband** (`insights`) och **situationer** (Problem/Möjlighet)
  ligger mellan svar och lösningar.
- **Erfarenheter** (`experience_match.dart`): likhet över taktiska faktorer
  flyttar en lösning högst några poäng inom sin kategori.

Allt som registreras är rader i `core.match_analysis_items` (svar, flaggor,
beslut, utvärderingar, fasta situationer), med realtid, kö offline och två
enheter. Ett beslut som utvärderas fördjupat blir en rad i
`core.tactical_experiences`.

## 2. Det som återanvänds oförändrat

Match-modulens integration, matchklockan, realtid och två enheter,
offlinekön, behörigheterna, de responsiva layouterna (R1–R5), den
gemensamma arbetsytan med rapporteringspanelen, det svepbara frågekortet,
det kompakta matchhuvudet, aktiva instruktioner med fast plats och
snabbutvärdering, statusmodellen för beslut, erfarenhetstabellen,
paketsystemet med versioner, import/export och lagnivåer,
lösningseditorn, halvtid och efteranalys, samt analysraden i
Rapportering.

## 3. Det som ändras

| Del | I dag | Ny kärna |
|---|---|---|
| Innehåll | `teamzone.example` 0.7.0 | nytt paket `teamzone.core` 1.0.0: grundformation, 6 grundfrågor, 66 fördjupningsfrågor, 24 grundlösningar med varianter |
| Frågeurval | regler + grenbonusar, ca 5 per spår | regler från §10 + frågans prioritet + spridning, **högst 4 per spår** |
| Lösningar | procent internt, tre kategorier | tre nivåer: Grundförslag, Förstärkt, Rekommendation; villkorad när förutsättning är okänd |
| Varianter | finns inte | varianter under en grundlösning, väljs av svar |
| Nej | stoppar ofta lösningen | nedprioriterar bara varianten; kan ge en hypotes (§17) |
| Förutsättningar | verifieringsfrågor | visas på kortet; inga automatiska frågor (§19) |
| Lösningar per spår | en primär rekommendation | **upp till tre kort per spår** |
| Laganpassning | lagpaket skriver om hela lösningen | lagpaket lägger bara till lagets instruktion per lösning |
| Utvärdering | fyra knappar | samma, med lösningens egen utvärderingsfråga |
| Fördjupad utvärdering | Bra/Delvis/Dåligt, 0 / 1–2 / 3–5 / 6+ | Ja/Delvis/Nej/Oklart, 1 / 2 / 3 / 4 / 5+ / Oklart |

## 4. Det som avvecklas

Ur den aktiva metodiken (koden finns kvar bara där historiken behöver den):

- de taktiska sambanden (`insights`) och kortet "vägen mot en lösning"
  (`match_mode_path.dart`); motiveringen kommer i stället direkt från
  observationerna;
- grenbonusarna och nivålogiken (`engine_branches.dart`), bekräftelsen
  "Ser du det igen?" och verifieringsfrågorna;
- procentmodellen och tröskeln i `solutions.dart`;
- de sex situationerna och områdesflaggorna (se beslut 5);
- Fördjupats områdesflikar (Press, Speluppbyggnad, Försvar, Omställningar,
  Fasta), som ersätts av flikar per spår.

Det gamla paketet ligger kvar i appen som historiskt paket (avsnitt 8).

## 5. Frågebanken i paketet

Frågorna använder befintlig `ContentQuestion`. Tekniska id:n skrivs med
gemener (`q_a01`, `s_a01`), eftersom databasen bara godtar gemener i
nycklar. Specifikationens Q_A01 och S_A01 visas aldrig för tränaren.

- **Grundformation:** en fråga `q_base_formation` utan spår, med de 13
  alternativen. Den visas i matchbildsraden, inte i spåren, och påverkar
  ingen lösning direkt (§5).
- **Block 1:** sex frågor med `track: us|them` och nivå b1.
  - Spår A: `q_a_base_formation`, `q_a_base_type` och `q_a_base_height`.
  - Spår B: `q_b_base_structure`, `q_b_base_type` och `q_b_base_area`.
  - Oklart är svaret `unclear`. En obesvarad fråga har inget svar alls.
- **Block 2:** 66 frågor, nivå b2. Alla har svaren `yes`, `sometimes`, `no`
  och `unclear` (Ja / Ibland / Nej / Oklart). Grupperna A–E respektive A–G
  sparas i `group`.
- **Urvalet i §10** blir befintliga regler (`rules`), en per rad: till
  exempel "presstyp = Man → q_a01–q_a06, q_a16". Inga nya regeltyper.
- **Kopplingar (§15):** ett nytt fält `links` på varje fråga.
  - Fältet listar `{solution, type, on, variant?, note?}`.
  - `type` är en av activates, supports, limits, risk, variant och context.
  - `on` säger vilka svar som räknas, till exempel `["yes","sometimes"]`.
  - Det täcker även texter som inte är lösningar, till exempel "Behåll
    fungerande organisation" (type context, note).
- **Nej-hypoteser (§17):** ett fält `if_no` med en kort text.

## 6. Lösningsbanken och varianterna

Lösningarna använder befintlig `ContentResponse` med tre nya fält:

- `activates`: grundobservationer som var för sig gör lösningen till ett
  grundförslag. Det är matrisen i §14.
- `variants`: `{id, label, command, instruction}`. Ett beslut sparar både
  `response` och `variant`.
- `evaluation`: utvärderingsfrågan (§25).

Fälten `prerequisites` (den kritiska förutsättningen), `risks`,
`instruction`, `why` och `effect` finns redan. Begränsande observationer,
som Q_B29 för FÄLLA MITTEN, skrivs som `limits`-kopplingar på frågan, inte
som `blocks`.

**Nivåerna** räknas utan procent och utan poäng som tränaren ser:

1. **Uteslut:** en bekräftad begränsning (`limits` med svar som håller)
   tar bort lösningen från förstahandsplatsen.
2. **Rekommendation:**
   - minst ett Ja i block 2 som förstärker lösningen eller väljer en
     variant;
   - ingen öppen risk;
   - Ibland ger samma nivå men märkt Situationsberoende.
3. **Förstärkt:** minst två grundobservationer pekar på den, eller ett
   Ibland i block 2.
4. **Grundförslag:** en enda grundobservation pekar på den.

Inom en nivå ordnas lösningarna efter antal stöd, sedan lagets spelidé,
sedan erfarenhet (högst några poäng), sist paketets prioritet. Varianten är
den som flest svar pekar på. Nej på en variants fråga tar bara bort den
varianten. Högst tre kort per spår visas. Samma variant visas aldrig två
gånger, men två olika varianter av samma lösning får stå bredvid varandra
(§18).

Kortet säger alltid **Förutsättning: …** när den inte uttryckligen är
motsagd. Om en begränsning håller står det **Risk: …**, och lösningen
hamnar sist.

## 7. Enklare beroenderegler

En enda regeltyp för frågeurvalet, och kopplingar med uttrycklig typ för
lösningarna. Det ersätter dagens samband, grenar, kontroller och procent.
Motorn blir mindre: `engine_branches.dart` och större delen av
`solutions.dart` skrivs om, medan villkorsspråket (`content_conditions.dart`)
och tillståndet (`engine_state.dart`) finns kvar.

Valideringen (§29) får nya kontroller:

- varje fördjupningsfråga har minst en koppling;
- varje lösning har instruktion, förutsättning, risk och utvärderingsfråga;
- varianter och kopplingar pekar på lösningar som finns;
- lagets anpassningar pekar på lösningar som finns;
- kopplingar som leder tillbaka till sig själva stoppas.

## 8. Hur tidigare innehållsversioner bevaras

- `teamzone.example` 0.7.0 blir en andra paketfil i appen,
  `teamzone_legacy.json`. Den används bara när en match analyserats med den.
- Nya poster får `content: "teamzone.core@1.0.0"` i `detail`. Det är jsonb,
  så ingen migrering behövs.
- En match vars poster saknar fältet, men har svar, visas med det gamla
  paketet. Svar, beslut och utvärderingar visas då med sina ursprungliga
  texter.
- Lagpaketet `eksjo.a` 1.0.4 ligger kvar för historiken. Eksjös
  anpassningar (§21) blir ett nytt lagpaket ovanpå `teamzone.core`, och det
  importeras bara till testdatabasen.
- En påbörjad analys byter inte version mitt i matchen. Enheten behåller
  den version matchen började med.

## 9. Databasändringar

Bara tillägg, inget tas bort eller skrivs över. Allt körs först på
testdatabasen; livedatabasen saknar ännu hela Live Analysis 2.0.

1. `core.tactical_experiences.situations`: villkoret vidgas så att `1`, `2`,
   `3`, `4`, `5+` och `unclear` godtas. De gamla värdena finns kvar.
2. `core.tactical_experiences.variant_key`: en ny kolumn som får vara tom,
   så att erfarenheter kan filtreras per variant.
3. Grundbilden vid aktivering sparas i den befintliga kolumnen
   `observations`.

Fördjupningssvar och ögonblicksbilden vid aktivering ryms i `detail`
(4 KB). Ögonblicksbilden innehåller grundbild, relevanta svar, lösning,
variant, version, lagets instruktion och förväntad effekt.

Genomförandet sparas i den befintliga kolumnen `execution`:

| Svar | `execution` |
|---|---|
| Ja | `good` |
| Delvis | `partly` |
| Nej | `poor` |
| Oklart | tomt |

## 10. Gränssnittet

**Matchläge, telefon:**

- **Överst:**
  - matchhuvudet;
  - ett val mellan **Vi har bollen | De har bollen** (se beslut 3);
  - aktiva instruktioner på sin fasta plats, med lösningens
    utvärderingsfråga och de fyra knapparna.
- **Grundbild:** tre chips, till exempel `3-4-3 | Man | Hög`. Ett tryck på
  ett chip öppnar alternativen, och ett tryck till väljer. Obesvarade chips
  visar namnet, till exempel "Presstyp".
- **Fördjupning:** frågekortet med Ja / Ibland / Nej / Oklart som stora
  knappar, svep, Hoppa och högst fyra prickar.
- **Lösningar:** upp till tre korta kort. Varje kort har kommando,
  instruktion, Varför, Förutsättning och Aktivera. Ett tryck på kortet
  fäller ut risker, effekt, varianter och erfarenhet, till exempel
  "Tidigare testad i 4 liknande situationer: fungerade 2, delvis 1,
  fungerade inte 1".
- **Ändrat grundsvar:** de fördjupningssvar som bygger på det märks
  "Kontrollera", och en aktiv instruktion märks "Kan ha tappat relevans".
  Ingen dialogruta.

**Surfplatta och dator:** båda spåren står sida vid sida, vart och ett med
grundbild, fråga och tre lösningar. Instruktionerna har en egen kolumn,
och rapporteringspanelen sitter kvar till vänster.

**Fördjupat:** en flik per spår med alla frågor i grupper (A–E, A–G), en
flik med alla 24 lösningar och varianter, och tidigare beslut.

**Halvtid och efter match:** befintlig vy, med nya rubriker per spår
(§28). Tränaren väljer ut några budskap.

## 11. Teststrategi

- **Innehåll:**
  - paketet validerar;
  - det har exakt 66 fördjupningsfrågor, 24 lösningar och 6 grundfrågor;
  - varje fråga har en koppling och varje lösning sina fyra fält.
- **Motorn:**
  - de sex scenarierna i §30 som vanliga tester, utan specialfall;
  - robusthetsfallen i §31: ofullständig information, motsägande
    observationer, ändrad matchbild och erfarenhetsbanken.
- **Gränssnittet:**
  - de befintliga storlekstesterna (åtta storlekar, text 1,3);
  - svep, ett tryck per svar, aktivering och upprepad utvärdering;
  - två enheter och offline;
  - Rapportering utan regressioner.
- **Hela flödet:** jag provar i en öppnad match på testwebben i tre
  storlekar och på telefonen. Kvar att göra för hand är en riktig match i
  matchtempo och en riktig surfplatta.

**Ordning:** stegen T1–T6 följer §35.

| Steg | Innehåll |
|---|---|
| T1 | Paket och validering |
| T2 | Motor och scenarier |
| T3 | Matchläge |
| T4 | Fördjupat, utvärdering, erfarenheter och halvtid |
| T5 | Eksjö-paket, historiskt paket och tilläggsmigreringen |
| T6 | Avveckling, regression och provning i öppnad match |

## 12. Konflikter och luckor i specifikationen

1. **Aktivering, §12 mot §14.** Avsnitten säger olika saker. Enligt §12
   aktiveras BAKOM av Man och Hög, och HITTA FRIA av Mellan. Matrisen i
   §14 säger inget av det.
   *Förslag:* §14 avgör vad som blir grundförslag, och det extra i §12
   räknas bara som förstärkning.
2. **Scenarierna följer inte räkneregeln i §10.** Om frågor med flest
   stödjande grundobservationer går först blir urvalet fel i fyra av sex
   scenarier, och scenario 1 avgörs bara av ordningen mellan frågor med
   lika många stöd:
   - Scenario 2 väljer Q_A25 och Q_A09 före Q_A18, som har två stöd.
   - Scenario 3 väljer Q_A19 före Q_A10, som har två stöd.
   - Scenario 4 väljer Q_B02, Q_B04 och Q_B01 före Q_B28, som har två stöd.
   - Scenario 6 väljer bara frågor från Lång, inte Q_B02, som har två stöd.

   *Förslag:* varje rad i tabellerna i §10 får en vikt i paketet,
   standard 1. Till det kommer frågans prioritet och en spridningsregel:
   högst två frågor med samma primära lösning bland de fyra. Jag ställer in
   vikterna så att alla sex scenarier går igenom och redovisar dem för
   granskning. Det är innehåll som går att justera, inte specialfall i
   koden.
3. **Varianter saknas.**
   - Q_A03 ("bakom kantspelare") och Q_A23 ("inre korridor") pekar på
     varianter av BAKOM som inte finns i listan i §12.
   - Scenario 5 förväntar "Stäng insidan", som inte är någon lösning.
   - Det står inte vilka frågor som väljer ÖVERBELASTAs fyra varianter.

   *Förslag:*
   - lägg till de två BAKOM-varianterna;
   - gör "Stäng insidan" till en variant av STÄNG MITTEN, vald av Q_B24;
   - Q_A12 → kanten, Q_A07/Q_A21 → mellanytan, Q_A09 → ena sidan,
     annars centralt.
4. **Ett eller två spår på telefonen.** §22 vill ha ett val mellan spåren.
   I dag står båda spåren under varandra, och tre lösningar per spår får
   inte plats då.
5. **Problem, Möjlighet och Fast sit.** Specifikationen nämner dem inte.
   Situationerna bygger på det gamla paketet.
6. **Förutsättningar.** §19 ersätter den tidigare regeln att en lösning med
   obekräftad kritisk förutsättning aldrig blir förstahandsval och först
   ger en verifieringsfråga. Nu visas lösningen som villkorad med
   "Förutsättning: …", och inga frågor skapas.
7. **Taktiska samband.** Mellanledet som godkändes 2026-12-13 finns inte i
   den nya specifikationen och avvecklas.
8. **"Valt men inte kommunicerat" (§24).** Statusen `communicated` finns i
   datamodellen. I Matchläge sätter Aktivera direkt `active`, som i dag;
   kommunicerat kan markeras i Fördjupat.

## 13. Beslut att ta

1. §14 avgör grundförslagen, och §12:s extra aktiveringar förstärker bara.
2. Vikter per rad i §10, frågeprioritet och spridning (högst två per
   primär lösning), inställda efter de sex scenarierna och redovisade för
   granskning.
3. Telefonen visar ett spår i taget med ett val överst, och de aktiva
   instruktionerna syns oavsett spår. Surfplatta och dator visar båda.
4. Varianterna enligt punkt 3 ovan: två nya BAKOM-varianter, "Stäng
   insidan" som variant av STÄNG MITTEN, och mappningen för ÖVERBELASTA.
5. Problem, Möjlighet och situationerna tas bort ur Matchläge. Fast sit.
   flyttar in under Övrigt.
6. Förutsättningar och risker visas på kortet, utan verifieringsfrågor
   (§19).
7. De två tilläggen i databasen (avsnitt 9) körs på testdatabasen.
8. Paket 0.7.0 och `eksjo.a` 1.0.4 blir kvar för historiken, och Eksjös
   anpassningar (§21) blir ett nytt lagpaket på testdatabasen.
