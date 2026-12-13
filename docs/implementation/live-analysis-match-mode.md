# Liveanalys – Matchläge och förenklad UX (förslag)

Status: **huvudinriktningen godkänd 2026-12-13 med justeringar (§13); bygget pågår.** Underlag:
uppdraget "TeamZone Live Analysis – Matchläge och förenklad UX" (nedan
*uppdraget*, avsnittsnummer §). Bygger på
[live-analysis-2.md](live-analysis-2.md) och
[live-analysis-solution-editor.md](live-analysis-solution-editor.md).
Prototyper: [live-analysis-match-mode-prototype.html](live-analysis-match-mode-prototype.html).

Produktmål: **liveanalys för tränare som inte har en matchanalytiker.**
Ingen tredje analysimplementation: matchläget är en ny vy ovanpå samma
kontroller, motor, poster och synk som dagens arbetsyta.

---

## 1. Inventering: vad finns i dag

| Del | Filer | Bedömning för matchläget |
|---|---|---|
| Innehåll, lager, validering | `content_*.dart`, `content_merge.dart` | Återanvänds. Tillägg: `insights` (§4), `min_question_score`. |
| Motor (frågor) | `engine.dart`, `engine_state.dart` | Återanvänds. Kvoten per block tas bort; spår, värdetröskel och verifieringsfrågor läggs till (§5). |
| Lösningar | `solutions.dart` | Återanvänds. Kategorier i stället för procent; Problem/Möjlighet väger in (§5). |
| Poster, synk, offline, realtid | `workspace_records.dart`, `AnalysisSync` | Oförändrat. |
| Kontroller | `workspace_controller.dart`, `workspace_decisions.dart`, `workspace_evaluations.dart` | Delas av båda lägena. Tillägg: två frågeplatser, Använd, snabbutvärdering som lämnar instruktionen aktiv. Kvoten (`shareTaken`, `askMore`) tas bort. |
| Arbetsytan | `workspace_view.dart`, `workspace_top.dart`, `workspace_solutions.dart`, `workspace_decide.dart`, `workspace_answers.dart`, … | Blir **Fördjupat analysläge**, med kategorier i stället för träffprocent. |
| Ark (Problem, Möjlighet, Fast sit., Övrigt, beslut, utvärdering) | `workspace_sheets.dart`, `workspace_decide.dart`, `workspace_evaluate.dart` | Återanvänds av båda lägena. |
| Halvtid, efteranalys | `match_picture.dart`, `workspace_picture.dart`, `workspace_review.dart` | Oförändrat; tar emot preliminära erfarenheter och flera utvärderingar. |
| Erfarenhetsbank | `experiences.dart`, `experience_match.dart`, migration `20270527090000` | Tillägg: preliminär erfarenhet från snabbutvärdering (§6). |
| Lösningseditor | `solution_*.dart`, `team_solution_store.dart` | Oförändrad; förhandsvisningen visar kategori i stället för procent. |
| Liverapportering | `match_live_*`, `reporting_queue` | Rörs inte. Förslag om kompakt analysrad i §9, byggs inte utan godkännande. |

Det som gör dagens yta tung för en ensam tränare: flikrad/blockmeny och
framsteg (8/8) som antyder ett formulär, kvoten som säger "klart för
blocket", fem lösningskort med procent, fyra statussteg innan en
instruktion är aktiv, och en ensam fråga i taget som stoppar allt när den
inte går att se.

## 2. Två lägen av samma analys (§2)

- **Matchläge** – standard. En skärm utan scroll på en vanlig telefon i
  stående läge, en hand.
- **Fördjupat** – dagens arbetsyta (städad 2026-12-12), med kategorier i
  stället för procent och alla detaljer, statusar och listor kvar.
- Växeln sitter i toppraden ("Fördjupat ›" / "‹ Matchläge"). Valet sparas
  per enhet. Bytet ändrar inga poster: båda lägena läser och skriver samma
  `match_analysis_items` genom samma kontroller.
- Två ledare kan stå i olika lägen på samma match.

## 3. Matchläget (§3–§6, §10–§13, §17)

Allt utom toppraden och knappraden prioriteras efter läget i matchen (se
§7). Inga rubriker, ingen framstegsindikator, ingen procent, inga
bekräftelsedialoger.

```
┌──────────────────────────────────────┐
│ 23'  0–0                Fördjupat ›  │  toppraden (synk som ikon vid fel)
├──────────────────────────────────────┤
│ DE HAR BOLLEN                        │  spår A
│ Primär spelväg                       │
│ [Centralt] [Kant] [Varierad]   [?]   │  ? = Oklart
├──────────────────────────────────────┤
│ UTAN BOLL                            │  spår B
│ Presshöjd                            │
│ [Hög] [Mellan] [Låg]           [?]   │
├──────────────────────────────────────┤
│ STÄNG INSIDAN                        │  en rekommendation
│ YF styr utåt. Närmaste CM stänger    │
│ passningen in centralt.              │
│ De söker insidan från ytterbacken.   │  kort motivering (taktiskt samband)
│ [ Använd ]                 Fler (2)  │
├──────────────────────────────────────┤
│ Problem  Möjlighet  Fast sit.  Mer   │  knappraden
└──────────────────────────────────────┘
```

När en instruktion används ersätts rekommendationen av den aktiva
instruktionen (en ny rekommendation syns bara när den är starkare än det
som redan gäller, se §7):

```
│ FÄLLA KANT · given 34'               │  "given", inte "genomförd"
│ [Fungerar] [Delvis] [Inte] [Tidigt]  │  ett tryck, instruktionen står kvar
```

**Frågorna (§5–§6, §8, §17)**
- Två spår: **A – motståndaren med bollen** (situation `their_ball`,
  `they_win`) och **B – motståndaren utan bollen** (`our_ball`,
  `they_lose`). Organisationsfrågorna (`shape`) får gå i det spår som har
  plats. En omställning, fast situation eller "fråga igen" som väger
  tyngst tar över ett spår tills den besvarats.
- Svar i valfri ordning. Ett svar visar nästa fråga i samma spår; det
  andra spåret står kvar.
- **Ett tryck registrerar.** Flervalsfrågor registreras också per tryck
  (växlar), samlade till en post när trycken slutat i 2 s, så Klar behövs
  inte.
- Ej observerat = inget svar. Oklart = **?** (en liten knapp). Bekräftat
  = ett svar. Hoppa finns inte: en fråga som står obesvarad i 5
  matchminuter lämnar plats åt nästa i spåret (ingen post) och kan komma
  tillbaka senare. Ett tryck på frågetexten byter direkt.
- Grundbildens åtta frågor föreslås igen (formation med och utan boll och
  presskaraktär, borttagna ur förslagen 2026-12-06). De som inte hunnits
  med kommer tillbaka; inget måste vara klart efter 5 minuter.

**Rekommendationen (§9–§11)**
- En enda: den starkaste i kategorin **Rekommenderad**. Finns ingen, den
  starkaste **Situationsberoende** (märkt "Ibland"). Annars ingen ruta.
- Kommando, instruktion (högst två rader, resten i arket), kort
  motivering och kritiska förutsättningar som ikonrad ("kräver: YB kan
  kliva").
- **Använd** = beslutet sparas direkt som aktivt (`active`, `active_from`)
  med samma kontext som i dag (minut, period, resultat, block, svar,
  paketversion) och ledaren som `created_by`. Krock i samma område frågar
  som i dag (Ersätt / Behåll båda) – den enda dialogen.
- **Fler (n)** öppnar ett ark med övriga Rekommenderad och
  Situationsberoende, och Egen instruktion.

**Aktiv instruktion (§12–§13)**
- Visar kommando och "given 34'". Snabbutvärdering ett tryck: Fungerar,
  Delvis, Fungerar inte, För tidigt. Instruktionen **förblir aktiv**;
  flera utvärderingar går att göra. Ett tryck på kommandot öppnar arket
  (Avsluta, Ersätt, Fördjupad utvärdering).
- Ingen påminnelseikon i matchläget: utvärderingsknapparna står ändå
  synliga.
- Varje snabbutvärdering sparas som **preliminär erfarenhet** (§6).

**Knappraden (§14)**: Problem, Möjlighet, Fast sit. och **Mer** (Övrigt,
"De har ändrat sig", Ångra, halvtidsbild). Problem/Möjlighet påverkar
både frågor och rekommendationens ordning.

**Lämnas utan uppmärksamhet (§17):** inget är försenat. När tränaren
kommer tillbaka visas det som är starkast *nu*; gamla frågor ligger inte
i kö och gamla rekommendationer försvinner när de inte längre passar.

## 4. Taktiskt samband (§9)

Kedjan *observationer → taktiskt samband → hot eller möjlighet → lösning*
blir data i paketet, så att motiveringen inte är fritext på lösningen.

```json
"insights": [{
  "id": "ins.wide_build_up_needs_cm",
  "area": "build_up",
  "type": "opportunity",
  "label": {"sv": "Kantuppspelet hänger på en central, pressbar mottagare"},
  "short": {"sv": "De söker CM från ytterbacken – han tar emot felvänd"},
  "when": {"all": [ …samma villkorsformat som regler… ]}
}]
```

- En lösning pekar på sina samband: `"insights": ["ins.…"]`. När ett
  samband gäller ger det lösningen sin motivering (`short` i matchläget,
  hela kedjan i fördjupat läge och i halvtidsbilden).
- Ett samband som gäller utan lösning visas i fördjupat läge och i
  halvtidsbilden som hot eller möjlighet.
- Additivt i schema, modell och validator (frivilligt fält). Gamla paket
  fungerar; utan samband används lösningens `why` som motivering.
- Innehållet: exempelpaketet behöver samband för sina 30 lösningar. Det
  är inte nya observationsfrågor (§19 förbjuder att bygga ut
  observationsbanken) men det är innehållsarbete; se beslut 3.

## 5. Ändringar i motorn

| Ändring | Var | Varför |
|---|---|---|
| Ta bort blockkvoten (`suggestions_per_block` som tak, `shareTaken`, Fler frågor) | `engine.dart`, `workspace_controller.dart` | §7: inga hårda kvoter |
| Värdetröskel: frågor under `settings.min_question_score` (förslag 45) föreslås inte | `engine.dart` | §7: avstå när informationen inte tillför tillräckligt |
| Spår: `pickTracks(result, content, shown)` väljer upp till två frågor från olika spår, stabilt (en visad fråga byts inte under tummen) | ny `engine_tracks.dart` | §5 |
| Verifieringsfrågor: `verify`-frågor till de starkaste lösningarna i *Undersök vidare* får bonus | `engine.dart` + `solutions.dart` | §11: verifiering ger en fråga, inte ett kort |
| Efter sista blocket (minut 25): bara frågor som kallats fram (Problem, Möjlighet, fast situation, "fråga igen", verifiering, att kontrollera) | `engine.dart` | §15 |
| Kategorier: Rekommenderad (alla krav fullt uppfyllda, inga stopp), Situationsberoende (krav delvis/ibland eller `situational_when`), Undersök vidare (krav eller kontroll obesvarad/Oklart), Olämplig (krav besvarat annorlunda eller stopp gäller) | `solutions.dart` | §11; procenten behålls internt för ordningen |
| Problem/Möjlighet i lösningens område eller spelfas ger +10 i ordningen (aldrig ny kategori) | `solutions.dart` | §14 |
| Grundbildens åtta frågor `suggested` | paketet → 0.6.0 | §8 |
| "De har ändrat sig" sparas som post (flagga `change`) så att alla enheter frågar om | migration (additiv) + `workspace_records.dart` | §15: synkas mellan ledare |

## 6. Server (additiva migreringar, bara test-DB)

- `match_analysis_items_flag_shape`: tillåt `type = 'change'` (för "de
  har ändrat sig"). Villkoret byts mot ett vidare; inga data ändras.
- `tactical_experiences.classification`: nytt värde `preliminary`.
  `api.save_tactical_experience` tar emot en snabbutvärdering och sparar
  den som preliminär (senaste snabbutvärderingen + antal); en fördjupad
  utvärdering skriver över med full klassning. Preliminära räknas inte
  som tester i likheten (visas "preliminärt").
- Beslut direkt som `active` kräver ingen ändring (servern har ingen
  stegordning, bara planrätt efter `suggested`).
- Inget tas bort; inget körs mot livedatabasen.

## 7. Informationsprioritering under matchen (§4, §15)

Spåren visas alltid när de har en fråga över tröskeln. Mittrutan (en
rekommendation **eller** en aktiv instruktion) väljs så här:

| Läge | Spår A / B | Mittrutan |
|---|---|---|
| 0–5' | grundbildens frågor, en per spår | tom tills en lösning blir Rekommenderad |
| 6–15' | beteenden som svaren låst upp; Problem/Möjlighet först | Rekommenderad om den finns, annars aktiv instruktion |
| 16–25' | fokusområden; verifieringsfrågor till Undersök vidare | som ovan |
| efter 25' | bara frågor som kallats fram; ofta tomma (då krymper rutan) | aktiv instruktion först; en ny Rekommenderad visas under den bara om den är i ett område utan aktiv instruktion |
| tillbaka efter paus | det starkaste nu; inget om vad som missats | aktiv instruktion med utvärdering |
| Problem/Möjlighet markerat | frågor om området tar ett spår direkt | lösningar i området först |
| motståndaren ändrar sig ("Mer → De har ändrat sig") | områdets frågor ställs igen, på alla enheter | gamla rekommendationer som inte passar försvinner |
| två aktiva instruktioner | – | den senast givna med utvärdering; den andra som rad "+1 aktiv" |
| liten telefon (ytan under 480 px) och mittrutan visas | bara det starkaste spåret | som ovan (prototyp 2 använder 493 av 504 px på 390 × 844) |

## 8. Fördjupat läge

Dagens arbetsyta med dessa ändringar:
- Träffprocenten och den färgade ringen ersätts av kategorin (Rekommenderad
  / Situationsberoende / Undersök vidare); Olämplig visas bara i
  lösningsarket under "Passar inte".
- Kvoten och "Fler frågor" tas bort; frågan följer motorns värdetröskel.
- Sambanden (§4) visas i lösningsarket och halvtidsbilden.
- Statuskedjan (Sparad → Vald → Kommunicerad → Aktiv …) finns kvar här.

## 9. Ensam ledare: analysrad i Rapportering (§16, bara förslag)

En hopfälld rad överst i Rapportering, av som standard:
`Analys: Presshöjd [Hög] [Mellan] [Låg]` eller
`FÄLLA KANT [Fungerar] [Delvis] [Inte]`. Den visar högst en sak (aktiv
instruktion som väntar på utvärdering går före en fråga) och kan stängas.
Den läser samma kontroller som matchläget men skriver bara analysposter,
aldrig till rapporteringskön, så rapporteringen påverkas inte. Byggs inte
förrän matchläget är godkänt och testat.

## 10. Användbarhetstest (§18)

Det automatiska matchtestet (2 s per tryck) behålls som skydd mot
regressioner men är inte måttet. Manuellt test på telefon, stående, en
hand, mot test-DB:
1. 25 minuter av en riktig match (eller video) med tidtagning per
   interaktion: läsa, förstå, hitta, trycka. Mål: 2–5 s per interaktion.
2. Tio minuter utan att röra appen, sedan tillbaka: vad visas, hur lång
   tid tills första meningsfulla tryck?
3. Växla Rapportering ↔ Analys under ett mål och ett byte.
4. Två telefoner: svar, "de har ändrat sig", Använd och utvärdering på
   den ena syns på den andra.
5. Motståndaren byter formation efter 30': hittar tränaren "De har
   ändrat sig" och kommer analysen i gång igen?
6. Använd en instruktion, utvärdera den tre gånger, avsluta den.
Protokoll med tider och kommentarer sparas i `docs/evidence/`.

## 11. Steg (efter godkännande)

| Steg | Innehåll | Klart när |
|---|---|---|
| M1 | Motor: bort med kvoten, värdetröskel, spår, verifieringsbonus, läget efter 25', kategorier, Problem/Möjlighet i lösningarna | Enhetstester; dagens arbetsyta fungerar med kategorier |
| M2 | Matchläget (vy, toppradsväxel, två spår, rekommendation, Använd, aktiv instruktion med snabbutvärdering, Mer) | Widgettester i alla storlekar utan scroll på 390×844 och 360×640 (minus appens rubrik) |
| M3 | Sambandslagret i schema, modell, validator, lösningsark, halvtidsbild; paket 0.6.0 med grundbildens åtta och samband för exempelpaketets lösningar | Innehållstester; motivering syns |
| M4 | Migrering (flagga `change`, preliminär erfarenhet), "de har ändrat sig" synkat, preliminära erfarenheter | SQL-test på test-DB, två-enhetstest |
| M5 | Fördjupat läge städas (procent bort, kvoten bort) | Befintliga tester uppdaterade |
| M6 | Manuellt användbarhetstest (§10) och justeringar | Protokoll |
| M7 | (efter separat godkännande) analysraden i Rapportering | – |

## 12. Beslut att ta

1. **Två spår efter boll/ej boll** (förslag) – eller efter våra/deras
   lagdelar?
2. **Fråga som står obesvarad lämnar plats efter 5 matchminuter**
   (förslag) – eller bara när tränaren trycker på den?
3. **Samband för exempelpaketets lösningar**: jag skriver förslag till
   ~30 samband från lösningarnas befintliga krav och varför-texter, som ni
   granskar (förslag) – eller väntar vi på ert innehåll och använder
   `why` tills dess?
4. **Procenten bort även i fördjupat läge och editorns förhandsvisning**
   (förslag, ersätter beslutet 2026-12-07 om procent) – eller kvar där?
5. **Snabbutvärdering lämnar beslutet `active`** (förslag); statusen
   *utvärderad* sätts bara av fördjupad utvärdering.
6. **Matchläge som standard** för alla med analysrätt (förslag).

## 13. Beslut och justeringar (2026-12-13)

Huvudinriktningen godkänd. Där detta avsnitt skiljer sig från §1–§12
gäller detta.

**Besluten i §12**
1. Två spår efter bollinnehav: **Vi har bollen** och **De har bollen**,
   alltid i den ordningen (Vi har bollen överst). Spåret följer områdets
   situation (`our_ball`, `they_lose` → Vi har bollen; `their_ball`,
   `they_win` → De har bollen). Paketet kan sätta `track` på en fråga
   (organisation och fasta situationer).
2. **Ingen automatisk bytning efter 5 minuter.** En fråga ligger kvar så
   länge den är relevant. Tiden får påverka prioriteringen (blockavstånd,
   efter minut 25, efter halvtid). Manuellt byte: **Byt** vid frågan
   (sparas bara på enheten, frågan kan komma igen).
3. Sambandslagret byggs; exempelpaketet får **ett fåtal samband för
   funktionstest**. Det riktiga innehållet tas fram separat.
4. **Träffprocenten bort ur alla gränssnitt**, även fördjupat läge och
   editorns förhandsvisning. Procenten finns kvar internt för ordningen.
5. **Utvärdering är skild från instruktionens livscykel.** Varken snabb
   eller fördjupad utvärdering ändrar beslutets status. Avsluta, Ersätt
   och Justera är egna handlingar. Den fördjupade utvärderingens
   "fortsatt beslut" sparas som data.
6. **Matchläge är standard.**

**Justeringar**
- **Kompakt matchhuvud under live:** när Live är vald krymper
  matchhuvudet till lagnamn, resultat, minut och växeln Rapportering |
  Analys. Datum och flikarna Förberedelse/Efteranalys nås via en meny.
  Ytan går till större svarsknappar.
- **Rekommendationer:** en lösning vars kritiska förutsättningar (krav
  och kontroller) inte är bekräftade visas aldrig som primär
  rekommendation. Den ger i första hand en verifieringsfråga i spåren.
  Alternativ och egen instruktion finns kvar under Fler. **Ingen
  automatisk avkortning** av instruktion eller förutsättningar.
- **Enskild situation eller återkommande beteende:** frågor är
  *tillstånd* (grundbilden, fasta situationer) eller *mönster*
  (beteenden; paketet kan sätta `observes`). Ett mönstersvar räknas som
  bekräftat först när samma svar getts igen, av vilken ledare som helst.
  Tills dess är lösningar som bygger på det *Undersök vidare*, och
  frågan kan komma tillbaka som "Igen?". Inget måste besvaras.
- **Efter minut 25 ingen hård gräns:** grund- och beteendefrågor kan
  fortfarande föreslås, med lägre vikt. Utvärdering, förändringar och
  möjligheter går före. **Efter halvtid** kommer grundbildens frågor
  igen som kontroll ("Samma som förut?"); samma svar bekräftar.
- **Erfarenhetsbanken:** preliminära erfarenheter (snabbutvärdering)
  väger lägre än fördjupade. För tidigt räknas varken positivt eller
  negativt. Flera utvärderingar av samma instruktion i samma match är
  ett test (en rad per beslut). Erfarenhet ändrar bara ordningen inom en
  kategori, aldrig kategorin.
- **Analysrad i Rapportering tidigareläggs** som prototyp bakom en
  växel, av som standard: högst en sak åt gången (fråga, rekommendation
  eller utvärdering). Den skriver bara analysposter och rör inte
  rapporteringskön. Permanent först efter test.
- **Designprioritering:** uppmärksamhet, taktisk nytta, enkelhet och
  förutsägbarhet, analyskvalitet, omfång. Testerna kontrollerar också
  textstorlek, knappstorlek (minst 48 px) och att ytan inte hoppar: spår
  och rutor har fasta platser, och en ny rekommendation ersätter inte den
  som visas förrän nästa svar eller tryck.

## 14. Byggt: M1 motorn (2026-12-13)

- **Ingen kvot per block.** `suggestions_per_block` finns kvar för äldre
  paket men begränsar inget. Paketinställningen `min_question_score`
  (standard 40) avgör i stället vad som är värt att fråga. Det som
  tränaren eller matchen kallat fram (markering, fråga igen, ändrat
  underlag, halvtid) kommer även under tröskeln. "Fler frågor" är borta.
- **Efter sista blocket** (eller i andra halvlek) dras 15 från frågor som
  ingen kallat fram. De kan fortfarande komma, men utvärdering,
  förändringar och möjligheter går först. Ingen hård gräns vid minut 25.
- **Halvtid:** grundbildens svar från första halvlek frågas igen i andra
  ("Efter halvtid: samma som förut?").
- **Tillstånd eller mönster** (`observes` på frågan): block 1 och fasta
  situationer är tillstånd, resten mönster om paketet inte säger annat.
  Ett mönster räknas som bekräftat när samma svar getts två gånger (av
  vilken ledare som helst). Fram till dess är kontrollen "Sett en gång"
  och lösningen Undersök vidare. Samma svar igen är aldrig en ändring, så
  det som bygger på svaret står kvar.
- **Bekräftelse kräver inget extra tryck.** Frågan kommer tillbaka bara
  om en lösning väntar på den, tidigast 5 matchminuter senare och aldrig
  före en fråga som inte ställts än ("Ser du det igen?"). Avvikelse från
  förslaget: inga omformulerade frågetexter. Skillnaden visas med
  bekräftelsesteget i stället, eftersom observationsbanken inte ska
  byggas ut i detta uppdrag.
- **Kategorier** (`SolutionCategory`): Rekommenderad bara när alla krav
  och kontroller håller och är bekräftade. Situationsberoende när något
  håller ibland eller en kontroll inte håller. Undersök vidare när något
  är okänt, Oklart eller sett en gång; då ber den om sina frågor
  (`questionsWanted`, +20, de tre främsta). Olämpliga (motsagda eller
  blockerade) visas inte. Markering (+15 eget område, +5 samma fas) och
  erfarenhet ordnar bara inom kategorin.
- **Procenten är borta** från kort, ark och editorns hjälptext (beslut 4).
  Den finns kvar internt för ordningen.
- **Samband:** `insights` i paketet och `insights` på lösningen. Kortets
  motivering är det första sambandet som håller, annars lösningens
  varför. Paket 0.6.0 har fyra samband för funktionstest och alla åtta
  grundfrågor föreslagna.
- **Spår:** `engine_tracks.dart` väljer en fråga per spår (Vi har bollen
  först). Den ligger kvar tills den är besvarad eller inte längre är
  värd att fråga, och Byt lägger den sist. Vyn byggs i M3.
- **Simuleringen** av Fördjupat (en fråga i taget) gör en sak per blick
  och har budget 80 s. Matchläget får en egen simulering i M3.

## 15. Byggt: M2 utvärdering och erfarenheter (2026-12-13)

- **Utvärdering och livscykel är skilda** (beslut 5). Varken snabb eller
  fördjupad utvärdering ändrar beslutets status. Instruktionen står kvar
  som aktiv och kan utvärderas igen. Bara den fördjupade utvärderingens
  uttryckliga val Ändra eller Avsluta rör beslutet. Status `evaluated`
  finns kvar på servern men sätts inte längre av appen.
- **Snabbutvärdering blir en preliminär erfarenhet** (`preliminary`). Det
  blir en rad per beslut, som förut, så upprepade tryck är inte
  oberoende test. En fördjupad utvärdering ersätter alltid en snabb. En
  snabb ersätter aldrig en fördjupad, varken i enhetens kö eller på
  servern. För tidigt blir `insufficient_data` och räknas varken som
  positiv eller negativ.
- **Vikt:** en preliminär erfarenhet väger 0,3 mot ett riktigt test, både
  i balansen och i säkerheten. En enda preliminär flyttar därför nästan
  inget, men fyra gör det. Erfarenhet ordnar bara inom en kategori och
  gör aldrig en lösning Rekommenderad.
- **"De har ändrat sig" delas.** Den sparas som en markering av typen
  `change` i området. Alla ledares enheter frågar då områdets besvarade
  frågor igen. Den syns inte som Problem eller Möjlighet och står i
  efteranalysen som "De har ändrat sig: område".
- **Migrering 20270610090000_live_analysis_match_mode** (additiv, körd
  och loggad på test-DB hgcshgunvooyudvrcpig 2026-12-13, inte på live).
  Den vidgar två kontroller (flaggtyp `change` och klassen
  `preliminary`) och byter ut `internal.save_tactical_experience_for_actor`.
  Ingen data rörs.

## 16. Byggt: M3 Matchläge-vyn (2026-12-13)

- **Matchläge är standard** (beslut 6). Ikonen i toppraden (blixt eller
  lupp) byter till Fördjupat och tillbaka. Valet sparas per enhet
  (`live2.mode`). Bytet rör inga poster, bara vyn.
- **Två spår på fast plats** (beslut 1). **Vi har bollen** står överst och
  **De har bollen** under. Varje spår visar en fråga i taget med hela
  texten, aldrig avkortad. En svarsknapp registrerar med ett tryck. En
  fråga med flera svar registreras 2 s efter sista trycket. **?** är
  Oklart. En obesvarad fråga står kvar tills ett annat svar eller **Byt**
  gör den mindre relevant. Ingen klocka byter ut den (beslut 2). Knapparna
  är minst 48 px höga.
- **Situation eller beteende.** En mönsterfråga har raden "Det de brukar
  göra". En fråga som ställs igen visar varför, till exempel "Ser du det
  igen?". Det ger inget extra tryck.
- **Mittrutan** sitter fast ovanför verktygsraden, så Använd och
  utvärderingen nås utan skroll hur långa frågorna än är.
  - **Aktiv instruktion:** kommandot, "given 23'" och "Senast: Delvis",
    följt av fyra knappar på en rad (Fungerar, Delvis, Fungerar inte, För
    tidigt). Utvärdering avslutar inte instruktionen (beslut 5). Ett tryck
    på kommandot öppnar beslutet.
  - **En rekommendation:** kommandot, hela instruktionen, en rad varför
    (sambandet) och "Kräver: …". **Använd** gör den aktiv direkt. En
    konflikt i samma område frågar först, och det är den enda dialogen.
    **Fler** listar övriga Rekommenderade och Situationsberoende, plus
    Egen instruktion.
  - Finns redan en aktiv instruktion visas en ny rekommendation som en rad
    ("Förslag: STÄNG INSIDAN ›") som öppnar hela kortet. Det är inte
    avkortning, bara en sak i taget.
  - Rekommendationen byts inte medan man tittar. Den som visas står kvar
    tills nästa svar eller tryck.
- **Undersök vidare blir aldrig en rekommendation.** Den ger i stället en
  fråga i ett spår. Motorn låter en bekräftelse som en lösning väntar på
  gå före nya grenar ("I första hand en verifieringsfråga"). En
  bekräftelse som ingen lösning väntar på väntar fortfarande på sin tur.
- **Blockmenyn döljs i Matchläge.** Blocken styr bara motorn.
- **Liten telefon** (under 480 px kvar): med mittrutan synlig visas bara
  det starkaste spåret.
- **Simulering** (`live_analysis_match_mode_test.dart`): matchklockan går
  0–30 med en paus på tio minuter utan blick. Varje blick räknas i tid för
  att hitta platsen (0,5 s), läsa (fyra ord per sekund) och trycka (1 s).
  Resultatet är 21 blickar, i snitt 4,8 s och högst 8,5 s. En
  rekommendation kom fram, användes och utvärderades två gånger. Det blev
  0 skroll på 390×844 och 1 skroll på 360×640.
- **Avvikelse i Fördjupat:** på den minsta telefonen (360×640) kan upp
  till 3 svar kräva skroll, eftersom verifieringsfrågor nu går först och
  fyller kortet. På större telefoner gäller fortfarande 0. Fördjupat är
  vyn för den som har tid.

## 17. Byggt: M4 kompakt matchhuvud (2026-12-13)

- **När Analys är öppen fälls matchens appfält ihop till en rad på 52
  px.** Raden har bakåt, "Mot X", växeln Rapportering ⇄ Analys och en
  meny med Förberedelse och Efteranalys. Rapportering visas som en ikon
  och Analys med ikon och text. Resultat och minut står redan i analysens
  egen topprad.
- **Datum, föregående och nästa match och fasflikarna tar ingen plats
  under matchen.** På en telefon är det ungefär 120 px som går till
  svarsknapparna i stället.
- **Rapportering är som förut.** Där finns sidans huvud, eller Planlägets
  eget huvud. Den gamla Analys-vyn påverkas inte (bara
  `LiveAnalysis2.enabled`).
- Testet `match_module_dates_test` ("Next match · Tomorrow") fallerar
  också utan denna ändring. Det beror på datumet och hör inte till M4.

## 18. Byggt: M5 analysrad i Rapportering, prototyp (2026-12-13)

- **Raden är av som standard.** Ikonen bredvid växeln Rapportering ⇄
  Analys slår på och av raden per enhet (`live2.strip`). Raden ligger
  mellan växeln och rapporteringen och har ett kryss för att dölja den.
- **Den visar högst en sak, i denna ordning:**
  1. En aktiv instruktion som är mogen för utvärdering, samma regel som
     påminnelsen: "Hur går FÄLLA KANT?" och fyra knappar.
  2. Den starkaste frågan med ett enda svar, som besvaras med ett tryck.
     Frågor med flera svar stannar i Analys.
  3. Rekommendationen, som en rad: "Förslag: STÄNG INSIDAN › Visa". Den
     öppnar Analys, där hela instruktionen och Använd finns. Kritisk text
     kortas aldrig av, den läses där.
- **Samma motor och poster som Analys.** Raden läser samma kontroller och
  skriver bara analysposter, aldrig till rapporteringskön. Med raden av är
  Rapportering exakt som förut. Den gamla Analys-vyn påverkas inte.
- **Kvar att göra innan raden blir permanent** är det manuella testet i
  §10 punkt 3: växla och rapportera ett mål och ett byte med raden på.
  Raden byter innehåll efter varje svar, och det måste prövas på plan om
  det stör.
