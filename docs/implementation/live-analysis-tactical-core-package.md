# Taktisk kärna 1.2.0 (T2.1) – innehållspaketet i läsbar form

Genererat av `tool/live_analysis/core_package.mjs` från `core_content.mjs`. Ändra där, inte här.
Paketet: `assets/live_analysis/teamzone_core.json`. Lagnivå för IF Eksjö A: `docs/content/eksjo-a-core.json`.

Engelska texter är ett utkast (kopior av svenskan) och markeras så i paketet (`settings.draft_languages`).

Innehåll: 7 grundfrågor (varav grundformationen utanför spåren), 68 fördjupningsfrågor, 24 grundlösningar med 19 varianter, 37 urvalsregler.

## Grundobservationer

**Grundformation** (`q_base_formation`, utanför spåren): 4-4-2, 4-3-3, 4-2-3-1, 4-1-4-1, 4-4-1-1, 4-5-1, 3-4-3, 3-5-2, 3-4-2-1, 5-3-2, 5-4-1, Annan, Oklart

**Pressformation** (`q_a_base_formation`, Vi har bollen): 4-4-2, 4-3-3, 4-2-3-1, 4-1-4-1, 4-4-1-1, 4-5-1, 3-4-3, 3-5-2, 3-4-2-1, 5-3-2, 5-4-1, Annan, Oklart

**Presstyp** (`q_a_base_type`, Vi har bollen): Man, Zon, Blandad, Oklart

**Presshöjd** (`q_a_base_height`, Vi har bollen): Hög, Mellan, Låg, Blandad, Oklart

**Antal i speluppbyggnad** (`q_b_base_structure`, De har bollen): 2+1, 2+2, 2+3, 3+1, 3+2, 3+3, 4+1, 4+2, Annan, Oklart

**Typ av speluppbyggnad** (`q_b_base_type`, De har bollen): Kort, Lång, Varierad, Oklart

**Spelyta som söks** (`q_b_base_area`, De har bollen): Kant, Centralt, Varierat, Oklart

## Aktivering: grundobservation → lösning

Vikt 2 = matrisen i §14. Vikt 1 = det som bara §12 nämner (lösningen blir relevant men väger lättare). Stöd = gör inte lösningen relevant ensam.

| Observation | Lösningar |
|---|---|
| Pressformation = 4-4-2 | S_A07 RUNT (2), S_A08 IGENOM (2) |
| Pressformation = 4-3-3 | S_A03 HITTA FRIA (2), S_A07 RUNT (2) |
| Pressformation = 4-2-3-1 | S_A08 IGENOM (2), S_A11 ÖVERBELASTA (2) |
| Pressformation = 4-1-4-1 | S_A08 IGENOM (2), S_A11 ÖVERBELASTA (2) |
| Pressformation = 4-4-1-1 | S_A07 RUNT (2), S_A08 IGENOM (2) |
| Pressformation = 4-5-1 | S_A05 DRIV (2), S_A12 VÄND (2) |
| Pressformation = 3-4-3 | S_A10 BAKOM (2), S_A07 RUNT (2) |
| Pressformation = 3-5-2 | S_A07 RUNT (2), S_A10 BAKOM (2) |
| Pressformation = 3-4-2-1 | S_A07 RUNT (2), S_A10 BAKOM (2) |
| Pressformation = 5-3-2 | S_A07 RUNT (2), S_A12 VÄND (2) |
| Pressformation = 5-4-1 | S_A11 ÖVERBELASTA (2), S_A12 VÄND (2) |
| Presstyp = Man | S_A01 ROTERA (2), S_A04 TREDJE MAN (2), S_A03 HITTA FRIA (2), S_A10 BAKOM (1), S_A02 ANVÄND MV (stöd 1) |
| Presstyp = Zon | S_A11 ÖVERBELASTA (2), S_A08 IGENOM (2), S_A12 VÄND (2) |
| Presstyp = Blandad | S_A01 ROTERA (2), S_A04 TREDJE MAN (2), S_A10 BAKOM (2), S_A11 ÖVERBELASTA (1) |
| Presshöjd = Hög | S_A02 ANVÄND MV (2), S_A07 RUNT (2), S_A08 IGENOM (2), S_A09 ÖVER (2), S_A03 HITTA FRIA (1), S_A10 BAKOM (1) |
| Presshöjd = Mellan | S_A05 DRIV (2), S_A06 LOCKA (2), S_A08 IGENOM (2), S_A03 HITTA FRIA (1), S_A07 RUNT (1), S_A12 VÄND (1) |
| Presshöjd = Låg | S_A11 ÖVERBELASTA (2), S_A12 VÄND (2), S_A05 DRIV (2) |
| Presshöjd = Blandad | S_A06 LOCKA (2), S_A03 HITTA FRIA (2) |
| Antal i speluppbyggnad = 2+1 | S_B08 LÅS SPELARE (2), S_B01 STÄNG MITTEN (2) |
| Antal i speluppbyggnad = 2+2 | S_B01 STÄNG MITTEN (2), S_B02 STYR UT (2) |
| Antal i speluppbyggnad = 2+3 | S_B01 STÄNG MITTEN (2), S_B09 ANPASSA PRESS (2) |
| Antal i speluppbyggnad = 3+1 | S_B09 ANPASSA PRESS (2), S_B08 LÅS SPELARE (2) |
| Antal i speluppbyggnad = 3+2 | S_B09 ANPASSA PRESS (2), S_B02 STYR UT (2) |
| Antal i speluppbyggnad = 3+3 | S_B01 STÄNG MITTEN (2), S_B09 ANPASSA PRESS (2) |
| Antal i speluppbyggnad = 4+1 | S_B08 LÅS SPELARE (2), S_B04 LÅS KANT (2) |
| Antal i speluppbyggnad = 4+2 | S_B01 STÄNG MITTEN (2), S_B02 STYR UT (2) |
| Typ av speluppbyggnad = Kort | S_B09 ANPASSA PRESS (2), S_B07 KLIV (2), S_B01 STÄNG MITTEN (1), S_B02 STYR UT (1), S_B03 STYR IN (1), S_B04 LÅS KANT (1), S_B05 FÄLLA MITTEN (1), S_B06 TVINGA LÅNGT (1), S_B08 LÅS SPELARE (1) |
| Typ av speluppbyggnad = Lång | S_B10 FÖRSTABOLL (2), S_B11 ANDRABOLL (2), S_B12 SÄKRA DJUP (2) |
| Typ av speluppbyggnad = Varierad | S_B09 ANPASSA PRESS (2), S_B06 TVINGA LÅNGT (2), S_B02 STYR UT (1), S_B07 KLIV (1), S_B10 FÖRSTABOLL (1), S_B11 ANDRABOLL (1), S_B12 SÄKRA DJUP (1) |
| Spelyta som söks = Kant | S_B02 STYR UT (2), S_B04 LÅS KANT (2), S_B03 STYR IN (1) |
| Spelyta som söks = Centralt | S_B01 STÄNG MITTEN (2), S_B05 FÄLLA MITTEN (2) |
| Spelyta som söks = Varierat | S_B02 STYR UT (2), S_B01 STÄNG MITTEN (2) |

## Urval: grundobservation → fördjupningsfrågor (§10)

| Observation | Frågor |
|---|---|
| Presstyp = Man | Q_A01, Q_A02, Q_A03, Q_A04, Q_A05, Q_A06, Q_A16 |
| Presstyp = Zon | Q_A07, Q_A08, Q_A09, Q_A10, Q_A11, Q_A12, Q_A17, Q_A18, Q_A21, Q_A31 |
| Presstyp = Blandad | Q_A01, Q_A03, Q_A06, Q_A13, Q_A14, Q_A15, Q_A16, Q_A31 |
| Pressformation = 4-4-2 | Q_A10, Q_A17, Q_A18, Q_A25 |
| Pressformation = 4-3-3 | Q_A04, Q_A17, Q_A18, Q_A25 |
| Pressformation = 4-2-3-1 | Q_A07, Q_A17, Q_A18, Q_A21, Q_A31 |
| Pressformation = 4-1-4-1 | Q_A07, Q_A17, Q_A21, Q_A28, Q_A31 |
| Pressformation = 4-4-1-1 | Q_A10, Q_A17, Q_A18, Q_A25 |
| Pressformation = 4-5-1 | Q_A10, Q_A25, Q_A27, Q_A29 |
| Pressformation = 3-4-3 | Q_A02, Q_A18, Q_A19, Q_A20 |
| Pressformation = 3-5-2 | Q_A17, Q_A18, Q_A19, Q_A20 |
| Pressformation = 3-4-2-1 | Q_A18, Q_A19, Q_A20, Q_A25 |
| Pressformation = 5-3-2 | Q_A18, Q_A19, Q_A20, Q_A29 |
| Pressformation = 5-4-1 | Q_A19, Q_A27, Q_A28, Q_A29 |
| Presshöjd = Hög | Q_A04, Q_A17, Q_A24, Q_A25 |
| Presshöjd = Mellan | Q_A10, Q_A17, Q_A26, Q_A28 |
| Presshöjd = Låg | Q_A10, Q_A27, Q_A28, Q_A29 |
| Presshöjd = Blandad | Q_A15, Q_A26, Q_A30 |
| Antal i speluppbyggnad = 2+1 | Q_B01, Q_B02, Q_B03, Q_B13 |
| Antal i speluppbyggnad = 2+2 | Q_B01, Q_B04, Q_B06, Q_B28 |
| Antal i speluppbyggnad = 2+3 | Q_B01, Q_B28, Q_B29, Q_B31 |
| Antal i speluppbyggnad = 3+1 | Q_B01, Q_B02, Q_B04, Q_B05 |
| Antal i speluppbyggnad = 3+2 | Q_B01, Q_B04, Q_B05, Q_B28 |
| Antal i speluppbyggnad = 3+3 | Q_B01, Q_B28, Q_B30, Q_B31 |
| Antal i speluppbyggnad = 4+1 | Q_B02, Q_B08, Q_B13, Q_B23 |
| Antal i speluppbyggnad = 4+2 | Q_B01, Q_B08, Q_B23, Q_B24 |
| Typ av speluppbyggnad = Kort | Q_B09, Q_B10, Q_B11, Q_B12, Q_B13 |
| Typ av speluppbyggnad = Lång | Q_B14, Q_B15, Q_B16, Q_B17, Q_B18 (vikt 20) |
| Typ av speluppbyggnad = Varierad | Q_B19, Q_B20, Q_B21, Q_B22 (vikt 15) |
| Spelyta som söks = Kant | Q_B08, Q_B23, Q_B24, Q_B25, Q_B26, Q_B27 |
| Spelyta som söks = Centralt | Q_B02, Q_B09, Q_B28, Q_B29, Q_B30, Q_B31, Q_B32, Q_B37 |
| Spelyta som söks = Varierat | Q_B33, Q_B34, Q_B35, Q_B36 (vikt 20) |
| Q_A01 = Nej | Q_A31 |
| Q_B09 = Ja | Q_B37 |
| Q_B09 = Ibland | Q_B37 |

Nedprioriteras (−10):

- Typ av speluppbyggnad = Lång: Q_B09, Q_B10, Q_B11, Q_B12, Q_B13, Q_B02, Q_B06, Q_B37
- Typ av speluppbyggnad = Kort: Q_B14, Q_B15, Q_B16, Q_B17, Q_B18

## Fördjupningsfrågor – Vi har bollen

Svar: Ja, Ibland, Nej, Oklart. Kopplingar gäller Ja och Ibland om inget annat anges. Ibland ger aldrig mer än Stöds (situationsberoende). Inom parentes: frågans taktiska funktion för just den lösningen.

### Man-orienterad press

**Q_A01** Följer de våra centrala mittfältare vid positionsbyten?
- stöd (primär): S_A01 ROTERA (möjlighetsidentifierande)
- stöd (sekundär): S_A04 TREDJE MAN (fördjupande)
- vid Nej, undersök i stället: Lokala numerära överlägen centralt

**Q_A02** Följer deras mittbackar våra mötande forwards?
- variant (primär): S_A10 BAKOM → BAKOM MITTBACK (variantidentifierande)
- vid Nej, undersök i stället: Spel på mötande forward

**Q_A03** Följer deras kantspelare våra ytterbackar när de ändrar position?
- variant (primär): S_A10 BAKOM → BAKOM KANTSPELARE (variantidentifierande)

**Q_A04** Kan vi skapa en fri uppspelare genom att använda målvakten?
- stöd (primär): S_A02 ANVÄND MV (möjlighetsidentifierande)
- bekräftar förutsättningen: S_A02 ANVÄND MV (förutsättningsidentifierande)
- stöd (sekundär): S_A03 HITTA FRIA (fördjupande)
- vid Nej, undersök i stället: Alternativa uppspelsvägar utan aktiv målvakt

**Q_A05** Kan våra spelare vända bort sina direkta motståndare?
- stöd (sekundär): S_A03 HITTA FRIA (fördjupande)
- sammanhang: S_A03 HITTA FRIA (fördjupande) – Individuell pressbrytning

**Q_A06** Uppstår fria spelare genom väggspel eller tredjemansspel?
- stöd (primär): S_A04 TREDJE MAN (möjlighetsidentifierande)
- bekräftar förutsättningen: S_A04 TREDJE MAN (förutsättningsidentifierande)
- stöd (sekundär): S_A03 HITTA FRIA (fördjupande)

### Zonpress

**Q_A07** Finns det spelbar yta mellan deras lagdelar? *(överlappar: Q_A28)*
- stöd (primär): S_A08 IGENOM (möjlighetsidentifierande)
- variant (sekundär): S_A11 ÖVERBELASTA → ÖVERBELASTA MELLANYTAN (variantidentifierande)

**Q_A08** Finns det yta utanför deras pressorganisation? *(överlappar: Q_A18)*
- stöd (primär): S_A07 RUNT (möjlighetsidentifierande)
- stöd (sekundär): S_A03 HITTA FRIA (fördjupande)

**Q_A09** Öppnas bortre sidan när de flyttar mot bollen? *(överlappar: Q_A29)*
- stöd (primär): S_A12 VÄND (möjlighetsidentifierande)
- variant (sekundär): S_A11 ÖVERBELASTA → ÖVERBELASTA EN SIDA (variantidentifierande)

**Q_A10** Kan våra mittbackar driva framåt utan att bli pressade?
- stöd (primär): S_A05 DRIV (möjlighetsidentifierande)
- stöd (sekundär): S_A06 LOCKA (fördjupande)
- vid Nej, undersök i stället: Bollcirkulation och alternativa passningsvägar

**Q_A11** Uppstår luckor mellan deras spelare när de flyttar över?
- stöd (primär): S_A08 IGENOM (möjlighetsidentifierande)
- stöd (sekundär): S_A12 VÄND (fördjupande)

**Q_A12** Kan vi skapa numerärt överläge på ena kanten?
- variant (primär): S_A11 ÖVERBELASTA → ÖVERBELASTA KANTEN (variantidentifierande)
- stöd (sekundär): S_A07 RUNT (fördjupande)

### Blandad press

**Q_A13** Bevakar de vår 6:a individuellt?
- stöd (primär): S_A01 ROTERA (identifierande)
- stöd (sekundär): S_A04 TREDJE MAN (fördjupande)

**Q_A14** Överlämnar de spelare vid positionsbyten?
- sänker: S_A01 ROTERA (fördjupande, vid Ja)
- sammanhang: S_A01 ROTERA (fördjupande) – Undersök ytor och osäkerhet vid överlämningar

**Q_A15** Övergår de till man-man när bollen spelas ut på kanten?
- stöd (primär): S_A06 LOCKA (möjlighetsidentifierande)
- stöd (sekundär): S_A04 TREDJE MAN (fördjupande)

**Q_A16** Kliver spelare ur sin zon för att följa våra rörelser?
- stöd (primär): S_A10 BAKOM (möjlighetsidentifierande)
- stöd (sekundär): S_A01 ROTERA (fördjupande)

### Formationsspecifikt

**Q_A17** Finns det spelbar yta bakom deras första presslinje?
- stöd (primär): S_A08 IGENOM (möjlighetsidentifierande)
- stöd (sekundär): S_A03 HITTA FRIA (fördjupande)
- stöd (sekundär): S_A04 TREDJE MAN (fördjupande)
- vid Nej, undersök i stället: Spel utanför första presslinjen

**Q_A18** Finns det yta utanför deras centrala mittfält? *(överlappar: Q_A08)*
- stöd (primär): S_A07 RUNT (möjlighetsidentifierande)
- stöd (sekundär): S_A11 ÖVERBELASTA (fördjupande)

**Q_A19** Kliver deras wingbacks upp på våra ytterbackar?
- variant (primär): S_A10 BAKOM → BAKOM WINGBACK (variantidentifierande)
- vid Nej, undersök i stället: Spel via ytterback eller andra frigjorda ytor

**Q_A20** Kliver deras yttre mittbackar långt ut mot kanten?
- variant (primär): S_A10 BAKOM → MELLAN MITTBACKAR (variantidentifierande)

**Q_A21** Finns det yta på sidorna om deras defensiva mittfältare?
- stöd (primär): S_A08 IGENOM (möjlighetsidentifierande)
- variant (sekundär): S_A11 ÖVERBELASTA → ÖVERBELASTA MELLANYTAN (variantidentifierande)

**Q_A22** Kliver deras ytterbackar ur backlinjen för att pressa?
- variant (primär): S_A10 BAKOM → BAKOM YTTERBACK (variantidentifierande)

**Q_A23** Finns det yta mellan deras ytterback och mittback?
- variant (primär): S_A10 BAKOM → INRE KORRIDOR (variantidentifierande)

### Presshöjd och ytor

**Q_A24** Finns det spelbar yta bakom deras backlinje?
- stöd (primär): S_A09 ÖVER (möjlighetsidentifierande)
- variant (sekundär): S_A10 BAKOM → BAKOM BACKLINJEN (variantidentifierande)

**Q_A25** Har våra ytterbackar tid och yta med bollen?
- stöd (primär): S_A07 RUNT (möjlighetsidentifierande)
- stöd (sekundär): S_A03 HITTA FRIA (fördjupande)
- vid Nej, undersök i stället: Centrala uppspelsalternativ

**Q_A26** Kan vi locka fram deras första presslinje genom att hålla bollen?
- stöd (primär): S_A06 LOCKA (möjlighetsidentifierande)
- stöd (sekundär): S_A05 DRIV (fördjupande)

**Q_A27** Försvarar de smalt?
- stöd (primär): S_A12 VÄND (möjlighetsidentifierande)
- stöd (primär): S_A07 RUNT (möjlighetsidentifierande)
- variant (sekundär): S_A11 ÖVERBELASTA → ÖVERBELASTA KANTEN (variantidentifierande)
- vid Nej, undersök i stället: Centrala luckor och mellanrum

**Q_A28** Finns det yta mellan deras mittfält och backlinje? *(överlappar: Q_A07)*
- stöd (primär): S_A08 IGENOM (möjlighetsidentifierande)
- variant (sekundär): S_A11 ÖVERBELASTA → ÖVERBELASTA MELLANYTAN (variantidentifierande)

**Q_A29** Flyttar de över långsamt vid spelvändningar? *(överlappar: Q_A09)*
- stöd (primär): S_A12 VÄND (möjlighetsidentifierande)
- vid Nej, undersök i stället: Lokala kombinationer och överlägen

**Q_A30** Kliver de upp i hög press vid tillbakaspel?
- stöd (primär): S_A06 LOCKA (möjlighetsidentifierande)
- stöd (sekundär): S_A09 ÖVER (fördjupande)

### Zonpress

**Q_A31** Kan vi skapa ett numerärt överläge centralt genom att flytta in ytterligare en spelare?
- variant (primär): S_A11 ÖVERBELASTA → ÖVERBELASTA CENTRALT (variantidentifierande)
- vid Nej, undersök i stället: Överläge på kanten eller i mellanytan

## Fördjupningsfrågor – De har bollen

Svar: Ja, Ibland, Nej, Oklart. Kopplingar gäller Ja och Ibland om inget annat anges. Ibland ger aldrig mer än Stöds (situationsberoende). Inom parentes: frågans taktiska funktion för just den lösningen.

### Uppspelsstruktur

**Q_B01** Använder de målvakten aktivt i uppbyggnaden?
- variant (primär): S_B09 ANPASSA PRESS → MÅLVAKTEN MED (variantidentifierande)

**Q_B02** Söker de sin defensiva mittfältare tidigt?
- stöd (primär): S_B08 LÅS SPELARE (möjlighetsidentifierande)
- stöd (sekundär): S_B01 STÄNG MITTEN (fördjupande)
- stöd (sekundär): S_B05 FÄLLA MITTEN (fördjupande)
- vid Nej, undersök i stället: Andra återkommande uppspelspunkter

**Q_B03** Faller en central mittfältare ner i backlinjen?
- variant (primär): S_B09 ANPASSA PRESS → MITTFÄLTARE NER (variantidentifierande)

**Q_B04** Driver deras mittbackar framåt med boll?
- variant (primär): S_B09 ANPASSA PRESS → LOCKA MITTBACK (variantidentifierande)

**Q_B05** Söker deras yttre mittbackar spel längs kanten?
- stöd (primär): S_B02 STYR UT (möjlighetsidentifierande)
- stöd (sekundär): S_B04 LÅS KANT (fördjupande)

**Q_B06** Spelar de ofta i sidled mellan sina uppspelare?
- stöd (primär): S_B02 STYR UT (möjlighetsidentifierande)
- stöd (sekundär): S_B09 ANPASSA PRESS (fördjupande)

**Q_B07** Har deras centrala mittfältare svårt att bli spelbara?
- stöd (primär): S_B01 STÄNG MITTEN (möjlighetsidentifierande, avsikt: bibehålla)
- bekräftar förutsättningen: S_B09 ANPASSA PRESS (förutsättningsidentifierande)
- sammanhang: S_B01 STÄNG MITTEN (fördjupande) – Behåll fungerande organisation

**Q_B08** Blir deras ytterbackar isolerade när de får bollen?
- stöd (primär): S_B04 LÅS KANT (möjlighetsidentifierande)
- stöd (sekundär): S_B02 STYR UT (fördjupande)
- vid Nej, undersök i stället: Kontroll av kantspelarens understöd

### Kort speluppbyggnad

**Q_B09** Tar deras centrala mottagare ofta emot bollen felvända?
- stöd (primär): S_B05 FÄLLA MITTEN (identifierande, avsikt: utnyttja)
- stöd (sekundär): S_B03 STYR IN (fördjupande)
- stöd (sekundär): S_B01 STÄNG MITTEN (fördjupande)
- vid Nej, undersök i stället: Förhindra central passning eller begränsa mottagaren

**Q_B10** Spelar de ofta tillbaka till målvakten under press?
- stöd (primär): S_B07 KLIV (möjlighetsidentifierande)
- stöd (sekundär): S_B06 TVINGA LÅNGT (fördjupande)

**Q_B11** Har deras uppspelare svårt att hantera aggressiv press?
- variant (primär): S_B09 ANPASSA PRESS → TRIGGA PRESS (variantidentifierande)
- stöd (sekundär): S_B06 TVINGA LÅNGT (fördjupande)

**Q_B12** Spelar de kort även när vi pressar högt?
- stöd (primär): S_B09 ANPASSA PRESS (fördjupande)
- stöd (sekundär): S_B07 KLIV (fördjupande)

**Q_B13** Söker de ofta samma spelare i uppbyggnaden?
- stöd (primär): S_B08 LÅS SPELARE (möjlighetsidentifierande)
- stöd (sekundär): S_B05 FÄLLA MITTEN (fördjupande)

### Lång speluppbyggnad

**Q_B14** Söker de en tydlig targetspelare?
- stöd (primär): S_B10 FÖRSTABOLL (möjlighetsidentifierande)
- stöd (sekundär): S_B11 ANDRABOLL (fördjupande)
- vid Nej, undersök i stället: Alternativa mottagare och nedfallsytor

**Q_B15** Söker de ytan bakom vår backlinje? *(överlappar: Q_B22)*
- stöd (primär): S_B12 SÄKRA DJUP (möjlighetsidentifierande)
- risk: S_B06 TVINGA LÅNGT (riskidentifierande, kritisk) – De söker ytan bakom vår backlinje
- vid Nej, undersök i stället: Kontroll framför backlinjen

**Q_B16** Fyller deras mittfält på aggressivt runt mottagaren?
- stöd (primär): S_B11 ANDRABOLL (möjlighetsidentifierande)
- stöd (sekundär): S_B10 FÖRSTABOLL (fördjupande)
- vid Nej, undersök i stället: Möjlighet till snabb omställning efter bollvinst

**Q_B17** Söker de långa bollar mot våra kanter?
- stöd (sekundär): S_B10 FÖRSTABOLL (fördjupande)
- stöd (sekundär): S_B12 SÄKRA DJUP (fördjupande)

**Q_B18** Slår de långt även när bollhållaren inte är pressad?
- stöd (primär): S_B10 FÖRSTABOLL (möjlighetsidentifierande)
- stöd (sekundär): S_B11 ANDRABOLL (fördjupande)
- vid Nej, undersök i stället: Möjlighet att påverka deras val av uppspel

### Varierad speluppbyggnad

**Q_B19** Spelar de långt när vi stänger centrala alternativ?
- stöd (primär): S_B06 TVINGA LÅNGT (möjlighetsidentifierande)
- stöd (sekundär): S_B01 STÄNG MITTEN (fördjupande)

**Q_B20** Spelar de kort när vi avvaktar?
- stöd (primär): S_B09 ANPASSA PRESS (möjlighetsidentifierande)
- stöd (sekundär): S_B04 LÅS KANT (fördjupande)
- stöd (sekundär): S_B05 FÄLLA MITTEN (fördjupande)

**Q_B21** Söker de långt när målvakten blir pressad?
- stöd (primär): S_B07 KLIV (möjlighetsidentifierande)
- stöd (sekundär): S_B06 TVINGA LÅNGT (fördjupande)

**Q_B22** Söker de snabbt djupled när vi flyttar upp? *(överlappar: Q_B15)*
- stöd (primär): S_B12 SÄKRA DJUP (möjlighetsidentifierande)
- risk: S_B09 ANPASSA PRESS → EN PRESSARE TILL (riskidentifierande, hanterbar) – De söker djupled när vi flyttar upp – backlinjen följer upp och säkrar djupled
- risk: S_B09 ANPASSA PRESS → TRIGGA PRESS (riskidentifierande, hanterbar) – De söker djupled när vi flyttar upp – backlinjen följer upp och säkrar djupled

### Kantorienterat uppspel

**Q_B23** Söker de tidigt sin ytterback eller wingback?
- stöd (primär): S_B04 LÅS KANT (möjlighetsidentifierande)
- stöd (sekundär): S_B02 STYR UT (fördjupande)
- vid Nej, undersök i stället: Identifiera annan primär uppspelspunkt

**Q_B24** Söker kantspelaren passningar in centralt?
- variant (primär): S_B01 STÄNG MITTEN → STÄNG INSIDAN (variantidentifierande)
- stöd (sekundär): S_B03 STYR IN (fördjupande)
- stöd (sekundär): S_B05 FÄLLA MITTEN (fördjupande)
- vid Nej, undersök i stället: Kontrollera spel längs kanten

**Q_B25** Söker de ofta spel längs sidlinjen?
- stöd (primär): S_B04 LÅS KANT (möjlighetsidentifierande)
- sammanhang: S_B04 LÅS KANT (fördjupande) – Kontrollera nästa mottagare

**Q_B26** Använder de ofta tillbakaspel från kanten?
- stöd (primär): S_B07 KLIV (möjlighetsidentifierande)
- stöd (sekundär): S_B04 LÅS KANT (fördjupande)
- vid Nej, undersök i stället: Kontrollera nästa passning framåt

**Q_B27** Vänder de snabbt spelet när vi pressar på kanten?
- risk: S_B04 LÅS KANT (riskidentifierande, hanterbar) – Snabb spelvändning – bortre ytterbacken säkrar bortre sidan

### Centralt orienterat uppspel

**Q_B28** Söker de spelare bakom vår första presslinje?
- stöd (primär): S_B01 STÄNG MITTEN (möjlighetsidentifierande)
- stöd (sekundär): S_B09 ANPASSA PRESS (fördjupande)

**Q_B29** Blir deras centrala mottagare ofta rättvända?
- stöd (primär): S_B01 STÄNG MITTEN (möjlighetsidentifierande)
- hinder (motsäger förutsättningen): S_B05 FÄLLA MITTEN (riskidentifierande, vid Ja) – Mottagaren vänder upp
- hinder (motsäger förutsättningen): S_B03 STYR IN (riskidentifierande, vid Ja) – Mottagaren vänder upp

**Q_B30** Använder de ofta tredjemansspel centralt?
- stöd (primär): S_B01 STÄNG MITTEN (möjlighetsidentifierande)
- stöd (sekundär): S_B09 ANPASSA PRESS (fördjupande)
- sammanhang: S_B01 STÄNG MITTEN (fördjupande) – Stäng nästa passningsalternativ

**Q_B31** Överbelastar de centrala ytor med flera spelare?
- stöd (primär): S_B01 STÄNG MITTEN (möjlighetsidentifierande)
- stöd (sekundär): S_B09 ANPASSA PRESS (fördjupande)

**Q_B32** Söker de ofta en mötande central forward?
- stöd (primär): S_B08 LÅS SPELARE (möjlighetsidentifierande)
- stöd (sekundär): S_B12 SÄKRA DJUP (fördjupande)

**Q_B37** Kan vi sätta omedelbar press på deras felvända centrala mottagare?
- bekräftar förutsättningen: S_B05 FÄLLA MITTEN (förutsättningsidentifierande)
- bekräftar förutsättningen: S_B03 STYR IN (förutsättningsidentifierande)
- hinder (motsäger förutsättningen): S_B05 FÄLLA MITTEN (riskidentifierande, vid Nej) – Vi hinner inte pressa den felvända mottagaren
- hinder (motsäger förutsättningen): S_B03 STYR IN (riskidentifierande, vid Nej) – Vi hinner inte pressa den felvända mottagaren
- vid Nej, undersök i stället: Förhindra den centrala passningen i stället

### Varierad spelyta

**Q_B33** Söker de kanten när vi stänger mitten?
- stöd (primär): S_B02 STYR UT (möjlighetsidentifierande)
- stöd (sekundär): S_B04 LÅS KANT (fördjupande)

**Q_B34** Söker de centralt när vi pressar brett?
- stöd (primär): S_B03 STYR IN (möjlighetsidentifierande)
- stöd (sekundär): S_B05 FÄLLA MITTEN (fördjupande)

**Q_B35** Föredrar de en viss sida i uppbyggnaden?
- sammanhang: S_B02 STYR UT (fördjupande) – Rikta pressen mot vald sida

**Q_B36** Använder de spelvändningar för att undvika vår press?
- stöd (primär): S_B09 ANPASSA PRESS (möjlighetsidentifierande)
- risk: S_B04 LÅS KANT (riskidentifierande, hanterbar) – Snabb spelvändning – bortre ytterbacken säkrar bortre sidan

## Lösningar

### S_A01 ROTERA – Rotera centralt (Vi har bollen)

- Instruktion: Dra med bevakaren ur sin position och låt en annan spelare söka den frigjorda ytan.
- Kritisk förutsättning: Den frigjorda ytan är spelbar.
- Risk: Förlorad central balans.
- Utvärdering: Skapar vi fria spelare centralt?
- IF Eksjö A: 6:an drar bort sin bevakare, 8:an eller 10:an fyller ytan.
- Kontextuell relevans: avsedd för presstyp = Man/Blandad; svag i presstyp = Zon
- Viktigaste grundobservationer: presstyp (avgörande); övriga räknas normalt
- Påverkas av: Q_A01 (stöd (primär)), Q_A13 (stöd (primär)), Q_A14 (sänker), Q_A14 (sammanhang), Q_A16 (stöd (sekundär))

### S_A02 ANVÄND MV – Använd målvakten (Vi har bollen)

- Instruktion: Använd målvakten som extra uppspelare för att skapa numerärt överläge.
- Kritisk förutsättning: Målvakten har kontrollerade passningsalternativ.
- Risk: Bollförlust nära eget mål.
- Utvärdering: Skapar målvaktens deltagande en fri uppspelare?
- IF Eksjö A: Målvakten används tillsammans med mittbackarna och 6:an.
- Kontextuell relevans: avsedd för presshöjd = Hög; motsägs av presshöjd = Låg
- Viktigaste grundobservationer: presshöjd (avgörande); övriga räknas normalt
- Påverkas av: Q_A04 (stöd (primär)), Q_A04 (bekräftar förutsättningen)

### S_A03 HITTA FRIA – Hitta fri spelare (Vi har bollen)

- Instruktion: Identifiera den fria spelaren och flytta bollen dit innan motståndaren hinner ställa om.
- Kritisk förutsättning: Den fria mottagaren har en användbar nästa aktion.
- Risk: Passning till en fri men isolerad spelare.
- Utvärdering: Hittar vi fria spelare som kan föra spelet framåt?
- IF Eksjö A: Hitta den fria mittbacken, ytterbacken eller centrala mittfältaren.
- Kontextuell relevans: avsedd för presstyp = Man; avsedd för presshöjd = Hög
- Viktigaste grundobservationer: presstyp (viktig); övriga räknas normalt
- Påverkas av: Q_A04 (stöd (sekundär)), Q_A05 (stöd (sekundär)), Q_A05 (sammanhang), Q_A06 (stöd (sekundär)), Q_A08 (stöd (sekundär)), Q_A17 (stöd (sekundär)), Q_A25 (stöd (sekundär))

### S_A04 TREDJE MAN – Tredjemansspel (Vi har bollen)

- Instruktion: Spela via en mötande spelare till en tredje spelare med bättre position.
- Kritisk förutsättning: Understöd och tajming finns.
- Risk: Dålig tajming och bristande understöd.
- Utvärdering: Spelar vi förbi deras individuella bevakning?
- IF Eksjö A: Använd en mötande 6:a eller 9:a för att hitta nästa spelare.
- Kontextuell relevans: avsedd för presstyp = Man/Blandad
- Viktigaste grundobservationer: presstyp (viktig); övriga räknas normalt
- Påverkas av: Q_A01 (stöd (sekundär)), Q_A06 (stöd (primär)), Q_A06 (bekräftar förutsättningen), Q_A13 (stöd (sekundär)), Q_A15 (stöd (sekundär)), Q_A17 (stöd (sekundär))

### S_A05 DRIV – Driv framåt (Vi har bollen)

- Instruktion: Driv med bollen tills en motståndare tvingas lämna sin position.
- Kritisk förutsättning: Defensiv balans och passningsalternativ finns.
- Risk: Bollförlust när uppspelaren lämnat sin position.
- Utvärdering: Tvingar vi motståndare att kliva och öppna passningsvägar?
- IF Eksjö A: Den fria mittbacken driver tills motståndaren kliver.
- Kontextuell relevans: avsedd för presshöjd = Mellan/Låg; svag i presshöjd = Hög
- Viktigaste grundobservationer: presshöjd (avgörande); övriga räknas normalt
- Påverkas av: Q_A10 (stöd (primär)), Q_A26 (stöd (sekundär))

### S_A06 LOCKA – Locka fram pressen (Vi har bollen)

- Instruktion: Behåll bollen kontrollerat tills motståndaren kliver fram. Spela därefter förbi pressen.
- Kritisk förutsättning: En förberedd väg ut ur pressen finns.
- Risk: Vi lockar fram press utan att kunna spela förbi.
- Utvärdering: Skapar vi större spelbara ytor bakom pressen?
- IF Eksjö A: Behåll ett kontrollerat uppspel tills en presslinje öppnas.
- Kontextuell relevans: avsedd för presshöjd = Mellan/Blandad; svag i presshöjd = Låg
- Viktigaste grundobservationer: presshöjd (avgörande); övriga räknas normalt
- Påverkas av: Q_A10 (stöd (sekundär)), Q_A15 (stöd (primär)), Q_A26 (stöd (primär)), Q_A30 (stöd (primär))

### S_A07 RUNT – Spela runt pressen (Vi har bollen)

- Instruktion: Använd bredden och spela utanför deras presslinje.
- Kritisk förutsättning: Mottagaren på kanten har understöd.
- Risk: Isolering mot sidlinjen.
- Utvärdering: Spelar vi förbi pressen kontrollerat via kanten?
- IF Eksjö A: Hitta ytterbacken med understöd från CM och YF.
- Kontextuell relevans: avsedd för presshöjd = Hög/Mellan; avsedd för presstyp = Zon; svag i presstyp = Man
- Viktigaste grundobservationer: pressformation (avgörande), presstyp (viktig); övriga räknas normalt
- Påverkas av: Q_A08 (stöd (primär)), Q_A12 (stöd (sekundär)), Q_A18 (stöd (primär)), Q_A25 (stöd (primär)), Q_A27 (stöd (primär))

### S_A08 IGENOM – Spela genom pressen (Vi har bollen)

- Instruktion: Sök spelbara mottagare mellan eller bakom deras presslinjer.
- Kritisk förutsättning: Den centrala mottagaren kan kontrollera bollen och spela vidare.
- Risk: Central bollförlust.
- Utvärdering: Bryter vi deras linjer med bibehållen kontroll?
- IF Eksjö A: Hitta 6:an, 8:an, 10:an eller en mötande 9:a bakom presslinjen.
- Kontextuell relevans: avsedd för presstyp = Zon; avsedd för presshöjd = Mellan
- Viktigaste grundobservationer: pressformation (viktig), presstyp (viktig); övriga räknas normalt
- Påverkas av: Q_A07 (stöd (primär)), Q_A11 (stöd (primär)), Q_A17 (stöd (primär)), Q_A21 (stöd (primär)), Q_A28 (stöd (primär))

### S_A09 ÖVER – Spela över pressen (Vi har bollen)

- Instruktion: Spela en riktad längre boll bakom pressen eller backlinjen.
- Kritisk förutsättning: Mottagare, djupledslöpning eller förberett andrabollsspel finns.
- Risk: Okontrollerad bollförlust.
- Utvärdering: Kan vi etablera kontrollerat spel efter den längre passningen?
- IF Eksjö A: Sök 9:an med understöd eller YF i djupled.
- Kontextuell relevans: avsedd för presshöjd = Hög; svag i presshöjd = Låg; talar emot vid pressformation = 3-4-3/3-5-2/3-4-2-1/5-3-2/5-4-1
- Viktigaste grundobservationer: presshöjd (avgörande); övriga räknas normalt
- Påverkas av: Q_A24 (stöd (primär)), Q_A30 (stöd (sekundär))

### S_A10 BAKOM – Attackera frigjord yta (Vi har bollen)

- Instruktion: Attackera ytan som en motståndare lämnar när denne kliver fram eller följer en spelare ur sin position.
- Kritisk förutsättning: Ytan är spelbar och kan nås innan motståndaren hinner täcka den.
- Risk: Ytan täcks av en annan försvarare eller löpningen sker för tidigt.
- Utvärdering: Kan vi utnyttja den frigjorda ytan?
- IF Eksjö A: Använd rörelser från YB, YF och 9:an för att frigöra ytor.
- Kontextuell relevans: avsedd för presstyp = Man; avsedd för presshöjd = Hög; svag i presshöjd = Låg
- Viktigaste grundobservationer: pressformation (avgörande); övriga räknas normalt
- Att kontrollera: Kontrollera att vi når ytan innan den täcks.
- Variant **BAKOM WINGBACK** (`behind_wb`): Locka fram deras wingback med vår ytterback. Låt ytterforwarden attackera ytan bakom. Ibland: Attackera bakom wingback när denne kliver fram på vår ytterback.
- Variant **BAKOM YTTERBACK** (`behind_fb`): Dra fram deras ytterback och attackera ytterkorridoren bakom honom. Ibland: Attackera bakom ytterbacken när denne kliver ur backlinjen.
- Variant **INRE KORRIDOR** (`inner_channel`): Attackera ytan mellan deras ytterback och mittback med en tajmad löpning.
- Variant **BAKOM MITTBACK** (`behind_cb`): Använd en mötande forward för att dra ur mittbacken och låt en annan spelare attackera ytan. Ibland: Dra ur mittbacken med en mötande forward när denne följer.
- Variant **MELLAN MITTBACKAR** (`between_cbs`): Utnyttja avståndet som uppstår när en yttre mittback kliver ut mot kanten.
- Variant **BAKOM KANTSPELARE** (`behind_winger`): Låt ytterbacken dra med sig deras kantspelare och spela in i ytan han lämnar.
- Variant **BAKOM BACKLINJEN** (`behind_line`): Utnyttja djupledsytan bakom backlinjen med tajmade löpningar.
- Påverkas av: Q_A02 (variant (primär) BAKOM MITTBACK), Q_A03 (variant (primär) BAKOM KANTSPELARE), Q_A16 (stöd (primär)), Q_A19 (variant (primär) BAKOM WINGBACK), Q_A20 (variant (primär) MELLAN MITTBACKAR), Q_A22 (variant (primär) BAKOM YTTERBACK), Q_A23 (variant (primär) INRE KORRIDOR), Q_A24 (variant (sekundär) BAKOM BACKLINJEN)

### S_A11 ÖVERBELASTA – Skapa lokalt numerärt överläge (Vi har bollen)

- Instruktion: Samla fler spelare än motståndaren i en utvald yta för att skapa ett lokalt numerärt överläge.
- Kritisk förutsättning: Överläget kan utnyttjas utan att laget förlorar nödvändig bredd, djup eller defensiv balans.
- Risk: För många spelare samlas i samma yta utan att skapa användbara passningsalternativ.
- Utvärdering: Skapar överläget fria spelare och möjlighet att avancera?
- IF Eksjö A: Skapa lokalt överläge med närmaste spelare utan att förlora bredd, djupled eller balans.
- Kontextuell relevans: avsedd för presstyp = Zon; avsedd för presshöjd = Låg
- Viktigaste grundobservationer: pressformation (viktig), presstyp (viktig); övriga räknas normalt
- Variant **ÖVERBELASTA CENTRALT** (`central`): Flytta in ytterligare en spelare centralt för att skapa ett numerärt överläge eller en fri spelare. Behåll tillräcklig bredd och balans. IF Eksjö A: Använd en mötande 9:a, en inflyttande ytterforward eller en ytterback som går in centralt. Skapa en fri central spelare utan att förlora nödvändig bredd, djupled eller defensiv balans.
- Variant **ÖVERBELASTA KANTEN** (`wide`): Skapa överläge på kanten med ytterback, ytterforward och närmaste mittfältare. IF Eksjö A: Skapa lokalt överläge på kanten med YB, YF och närmaste CM. Bortre YF håller bredden.
- Variant **ÖVERBELASTA MELLANYTAN** (`between_lines`): Fyll mellanytan med fler spelare än de kan bevaka. IF Eksjö A: Fyll mellanytan med 8:an, 10:an och en mötande 9:a. Ytterforwards håller bredden.
- Variant **ÖVERBELASTA EN SIDA** (`one_side`): Överbelasta ena sidan för att frigöra bortre sidan. IF Eksjö A: Samla YB, YF och närmaste CM på ena sidan. Bortre YF håller bredd för spelvändningen.
- Påverkas av: Q_A07 (variant (sekundär) ÖVERBELASTA MELLANYTAN), Q_A09 (variant (sekundär) ÖVERBELASTA EN SIDA), Q_A12 (variant (primär) ÖVERBELASTA KANTEN), Q_A18 (stöd (sekundär)), Q_A21 (variant (sekundär) ÖVERBELASTA MELLANYTAN), Q_A27 (variant (sekundär) ÖVERBELASTA KANTEN), Q_A28 (variant (sekundär) ÖVERBELASTA MELLANYTAN), Q_A31 (variant (primär) ÖVERBELASTA CENTRALT)

### S_A12 VÄND – Vänd spelet (Vi har bollen)

- Instruktion: Locka motståndaren mot ena sidan och flytta därefter snabbt bollen till bortre sidan.
- Kritisk förutsättning: Bortre sidan har spelbara mottagare.
- Risk: Spelvändningen går för långsamt och motståndaren hinner flytta över.
- Utvärdering: Får vi tid och yta på bortre sidan?
- IF Eksjö A: Behåll bredd på bortre sidan och flytta bollen snabbt.
- Kontextuell relevans: avsedd för presstyp = Zon; avsedd för presshöjd = Låg
- Viktigaste grundobservationer: presstyp (viktig); övriga räknas normalt
- Påverkas av: Q_A09 (stöd (primär)), Q_A11 (stöd (sekundär)), Q_A27 (stöd (primär)), Q_A29 (stöd (primär))

### S_B01 STÄNG MITTEN – Begränsa centralt uppspel (De har bollen)

- Instruktion: Prioritera centrala passningsvägar och tvinga motståndaren att söka alternativa spelvägar.
- Kritisk förutsättning: Laget behåller tillräcklig kontroll över kanterna.
- Risk: Motståndaren får för mycket tid och yta utanför vår centrala organisation.
- Utvärdering: Minskar deras kontrollerade centrala uppspel?
- IF Eksjö A: 9:an och de centrala mittfältarna begränsar centrala alternativ.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort; avsedd för spelyta som söks = Centralt; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: spelyta som söks (avgörande); övriga räknas normalt
- Variant **STÄNG INSIDAN** (`close_inside`): Ytterforwarden styr utåt. Närmaste centrala mittfältare stänger passningen in centralt.
- Påverkas av: Q_B02 (stöd (sekundär)), Q_B07 (stöd (primär)), Q_B07 (sammanhang), Q_B09 (stöd (sekundär)), Q_B19 (stöd (sekundär)), Q_B24 (variant (primär) STÄNG INSIDAN), Q_B28 (stöd (primär)), Q_B29 (stöd (primär)), Q_B30 (stöd (primär)), Q_B30 (sammanhang), Q_B31 (stöd (primär))

### S_B02 STYR UT – Styr uppspelet mot kanten (De har bollen)

- Instruktion: Pressa med en vinkel som begränsar centrala alternativ och leder bollen mot önskad kant.
- Kritisk förutsättning: Laget är förberett på nästa aktion när bollen når kanten.
- Risk: Motståndaren kan avancera obehindrat längs kanten.
- Utvärdering: Kan vi styra deras uppspel mot önskad sida?
- IF Eksjö A: Första presslinjen styr mot en förberedd kant.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: spelyta som söks (avgörande); övriga räknas normalt
- Påverkas av: Q_B05 (stöd (primär)), Q_B06 (stöd (primär)), Q_B08 (stöd (sekundär)), Q_B23 (stöd (sekundär)), Q_B33 (stöd (primär)), Q_B35 (sammanhang)

### S_B03 STYR IN – Styr uppspelet centralt (De har bollen)

- Instruktion: Begränsa spelet längs kanten och styr bollen mot en förberedd central pressyta.
- Kritisk förutsättning: Vi kan kontrollera den centrala mottagaren.
- Risk: Motståndaren får en rättvänd central mottagare och spelar förbi vår press.
- Utvärdering: Kan vi styra in bollen till en kontrollerad central pressituation?
- IF Eksjö A: Styr mot en central yta där närmaste CM och 6:an kan agera.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: spelyta som söks (viktig); övriga räknas normalt
- Rekommenderas först när: Q_B37 = Ja
- Att kontrollera: Kontrollera att vi kan sätta omedelbar press på den centrala mottagaren.
- Påverkas av: Q_B09 (stöd (sekundär)), Q_B24 (stöd (sekundär)), Q_B29 (hinder (motsäger förutsättningen)), Q_B37 (bekräftar förutsättningen), Q_B37 (hinder (motsäger förutsättningen)), Q_B34 (stöd (primär))

### S_B04 LÅS KANT – Lås kanten (De har bollen)

- Instruktion: Pressa bollhållaren och samordna stängning av insida, tillbakaspel och nästa passningsalternativ längs kanten.
- Kritisk förutsättning: Ytan bakom pressen och bortre sidan kan kontrolleras.
- Risk: Motståndaren spelar bakom vår ytterback eller vänder spelet till en fri bortre sida.
- Utvärdering: Vinner vi bollen eller tvingar fram ett okontrollerat uppspel?
- IF Eksjö A: YF, CM och YB samverkar. Bortre YB säkrar tillsammans med mittbackarna, och ytan bakom pressen hålls under kontroll.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort; avsedd för spelyta som söks = Kant; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: spelyta som söks (avgörande); övriga räknas normalt
- Att kontrollera: Kontrollera att vi kan säkra ytan bakom vår ytterback och bortre sidan.
- Påverkas av: Q_B05 (stöd (sekundär)), Q_B08 (stöd (primär)), Q_B20 (stöd (sekundär)), Q_B23 (stöd (primär)), Q_B25 (stöd (primär)), Q_B25 (sammanhang), Q_B26 (stöd (sekundär)), Q_B27 (risk), Q_B33 (stöd (sekundär)), Q_B36 (risk)

### S_B05 FÄLLA MITTEN – Skapa central pressfälla (De har bollen)

- Instruktion: Locka fram en central passning till en mottagare som vi kan pressa från flera håll.
- Kritisk förutsättning: Vi kan förhindra att mottagaren vänder upp eller spelar förbi pressen med nästa aktion.
- Risk: Motståndaren spelar förbi flera av våra spelare genom en central mottagning.
- Utvärdering: Vinner vi bollen eller förhindrar fortsatt centralt spel?
- IF Eksjö A: Locka fram en passning till en kontrollerbar central mottagare.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort; avsedd för spelyta som söks = Centralt; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: spelyta som söks (avgörande), typ av speluppbyggnad (viktig); övriga räknas normalt
- Rekommenderas först när: Q_B37 = Ja
- Att kontrollera: Kontrollera att vi kan sätta omedelbar press på den felvända mottagaren.
- Påverkas av: Q_B02 (stöd (sekundär)), Q_B09 (stöd (primär)), Q_B13 (stöd (sekundär)), Q_B20 (stöd (sekundär)), Q_B24 (stöd (sekundär)), Q_B29 (hinder (motsäger förutsättningen)), Q_B37 (bekräftar förutsättningen), Q_B37 (hinder (motsäger förutsättningen)), Q_B34 (stöd (sekundär))

### S_B06 TVINGA LÅNGT – Tvinga fram långt uppspel (De har bollen)

- Instruktion: Stäng korta passningsalternativ och pressa bollhållaren så att denne tvingas spela långt.
- Kritisk förutsättning: Vi har kontroll över förstabollar, andrabollar och djupled.
- Risk: Motståndaren är bättre på långt spel eller utnyttjar ytan bakom vår backlinje.
- Utvärdering: Tvingar vi fram långa bollar som vi sedan kan kontrollera?
- IF Eksjö A: Stäng korta alternativ med förberedd kontroll av nedfallsytorna.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort/Varierad; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: typ av speluppbyggnad (viktig); övriga räknas normalt
- Att kontrollera: Kontrollera att vi vinner förstabollar och kontrollerar djupled.
- Påverkas av: Q_B10 (stöd (sekundär)), Q_B11 (stöd (sekundär)), Q_B15 (risk), Q_B19 (stöd (primär)), Q_B21 (stöd (sekundär))

### S_B07 KLIV – Pressa vid tillbakaspel (De har bollen)

- Instruktion: Använd tillbakaspel som signal för en gemensam pressaktion.
- Kritisk förutsättning: Närliggande spelare är redo att följa pressen och kontrollera nästa passningsalternativ.
- Risk: Enskilda spelare kliver utan att övriga laget följer.
- Utvärdering: Leder tillbakaspelen till bollvinster eller stressade uppspel?
- IF Eksjö A: Gemensam pressaktion vid tillbakaspel.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: typ av speluppbyggnad (viktig); övriga räknas normalt
- Påverkas av: Q_B10 (stöd (primär)), Q_B12 (stöd (sekundär)), Q_B21 (stöd (primär)), Q_B26 (stöd (primär))

### S_B08 LÅS SPELARE – Begränsa viktig uppspelare (De har bollen)

- Instruktion: Begränsa en återkommande och viktig uppspelspunkt genom positionering, press eller individuell bevakning.
- Kritisk förutsättning: Vi kan begränsa spelaren utan att öppna en viktigare spelväg.
- Risk: Motståndaren utnyttjar ytan som vår bevakande spelare lämnar.
- Utvärdering: Försämras motståndarens uppspel när nyckelspelaren begränsas?
- IF Eksjö A: Begränsa nyckelspelaren utan att förlora central balans.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: antal i speluppbyggnad (viktig); övriga räknas normalt
- Påverkas av: Q_B02 (stöd (primär)), Q_B13 (stöd (primär)), Q_B32 (stöd (primär))

### S_B09 ANPASSA PRESS – Anpassa första presslinjen (De har bollen)

- Instruktion: Anpassa antalet pressande spelare, deras positioner och presstriggers efter motståndarens uppspelsstruktur.
- Kritisk förutsättning: Laget behåller kontroll över centrala passningsvägar och ytor bakom första presslinjen.
- Risk: Ytterligare pressande spelare öppnar centrala ytor.
- Utvärdering: Begränsar vi deras uppspel utan att tappa central kontroll?
- IF Eksjö A: Dynamisk övergång mellan 2+1 och tre aktiva pressare.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Kort/Varierad; svag i typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: antal i speluppbyggnad (avgörande); övriga räknas normalt
- Variant **EN PRESSARE TILL** (`add_presser`): Lägg till en aktiv pressande spelare i första linjen. IF Eksjö A: 9:an kliver fram mellan våra två ytterforwards. Närmaste 8/10 kontrollerar det centrala passningsalternativet och 6:an säkrar bakom.
- Variant **FÄRRE PRESSARE** (`fewer_pressers`): Minska antalet aktiva pressande spelare och skydda ytan bakom. IF Eksjö A: Återgå till 2+1. Ytterforwards styr uppspelet och 9:an prioriterar centrala passningsvägar.
- Variant **STYR, PRESSA INTE** (`steer`): Låt en spelare styra med vinkel snarare än att pressa direkt. IF Eksjö A: Närmaste ytterforward styr bollhållaren mot önskad sida utan att öppna insidan. Övriga spelare behåller kontroll över sina prioriterade ytor.
- Variant **MITTFÄLTARE NER** (`mid_drops`): Anpassa pressen när en mittfältare faller ner i backlinjen: följ inte med en extra spelare utan styr. IF Eksjö A: Behåll central kontroll när deras mittfältare faller ner i uppspelsstrukturen. Anpassa pressen efter bollens position och motståndarens struktur i stället för att automatiskt följa spelaren.
- Variant **MÅLVAKTEN MED** (`gk_active`): Anpassa pressen när målvakten används aktivt: välj vem som pressar målvakten och vem som stänger närmaste passning. Ibland: Pressa målvakten när denne används i uppspelet.
- Variant **TRIGGA PRESS** (`trigger`): Aktivera högre press vid en förutbestämd trigger. IF Eksjö A: Växla från styrande 2+1 till tre aktiva presspelare vid en identifierad presstrigger. Övriga spelare säkrar centrala alternativ och ytan bakom pressen.
- Variant **LOCKA MITTBACK** (`lure_cb`): Locka fram den bollförande mittbacken och pressa när denne lämnat sin position. Ibland: Pressa mittbacken när denne driver upp och lämnat sin position.
- Påverkas av: Q_B01 (variant (primär) MÅLVAKTEN MED), Q_B03 (variant (primär) MITTFÄLTARE NER), Q_B04 (variant (primär) LOCKA MITTBACK), Q_B06 (stöd (sekundär)), Q_B07 (bekräftar förutsättningen), Q_B11 (variant (primär) TRIGGA PRESS), Q_B12 (stöd (primär)), Q_B20 (stöd (primär)), Q_B22 (risk EN PRESSARE TILL), Q_B22 (risk TRIGGA PRESS), Q_B28 (stöd (sekundär)), Q_B30 (stöd (sekundär)), Q_B31 (stöd (sekundär)), Q_B36 (stöd (primär))

### S_B10 FÖRSTABOLL – Kontrollera förstabollen (De har bollen)

- Instruktion: Utse vem som utmanar mottagaren och vem som säkrar bakom.
- Kritisk förutsättning: Försvararna har tydlig ansvarsfördelning för duell och säkring.
- Risk: Flera försvarare går på samma boll och lämnar andra ytor.
- Utvärdering: Vinner vi eller kontrollerar motståndarens första mottagning?
- IF Eksjö A: Närmaste försvarare utmanar, övriga säkrar.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Lång; svag i typ av speluppbyggnad = Kort
- Viktigaste grundobservationer: typ av speluppbyggnad (avgörande); övriga räknas normalt
- Påverkas av: Q_B14 (stöd (primär)), Q_B16 (stöd (sekundär)), Q_B17 (stöd (sekundär)), Q_B18 (stöd (primär))

### S_B11 ANDRABOLL – Kontrollera andrabollen (De har bollen)

- Instruktion: Komprimera runt den förväntade nedfallsytan och förbered nästa aktion.
- Kritisk förutsättning: Laget kan samla tillräckligt många spelare runt nedfallsytan utan att förlora djupledskontroll.
- Risk: För många spelare samlas runt bollen och lämnar andra ytor.
- Utvärdering: Vinner vi andrabollar och kan vi spela vidare kontrollerat?
- IF Eksjö A: 6:an, 8:an och 10:an anpassar positionerna runt nedfallsytan.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Lång; svag i typ av speluppbyggnad = Kort
- Viktigaste grundobservationer: typ av speluppbyggnad (avgörande); övriga räknas normalt
- Påverkas av: Q_B14 (stöd (sekundär)), Q_B16 (stöd (primär)), Q_B18 (stöd (sekundär))

### S_B12 SÄKRA DJUP – Kontrollera djupled (De har bollen)

- Instruktion: Anpassa backlinjens höjd efter pressen på bollhållaren och kontrollera löpningar bakom backlinjen.
- Kritisk förutsättning: Backlinjen agerar samordnat.
- Risk: Vi faller för tidigt och öppnar stora mellanytor.
- Utvärdering: Förhindrar vi kontrollerade mottagningar bakom vår backlinje?
- IF Eksjö A: Backlinjens höjd anpassas efter pressen på bollhållaren.
- Kontextuell relevans: avsedd för typ av speluppbyggnad = Lång
- Viktigaste grundobservationer: typ av speluppbyggnad (avgörande); övriga räknas normalt
- Påverkas av: Q_B15 (stöd (primär)), Q_B17 (stöd (sekundär)), Q_B22 (stöd (primär)), Q_B32 (stöd (sekundär))
