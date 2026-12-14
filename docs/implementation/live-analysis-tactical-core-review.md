# Liveanalys – taktisk kärna 1.0: T1 och T2 för granskning

Status: **T1 och T2 byggda, väntar på granskning** (2026-12-14). Inget i
gränssnittet är ändrat. Appen på test använder fortfarande paket 0.7.0;
den nya kärnan körs bara i testerna tills T3 kopplar in den.

Underlag:

- Förslaget och de åtta besluten:
  [live-analysis-tactical-core.md](live-analysis-tactical-core.md).
- **Punkt 1, paketet i läsbar form:**
  [live-analysis-tactical-core-package.md](live-analysis-tactical-core-package.md)
  (alla frågor med kopplingar, alla lösningar med varianter, förutsättning,
  risk, utvärdering och Eksjös anpassning).
- **Punkt 5–7, svar för svar:**
  [live-analysis-tactical-core-walkthrough.md](live-analysis-tactical-core-walkthrough.md)
  (alla scenarier och exempel, rad för rad).

Båda läsbara filerna skapas av verktyg från samma källa som paketet, så de
kan inte glida isär: `node tool/live_analysis/core_package.mjs` och
`flutter test test/live_analysis_core_probe_test.dart`.

---

## Vad som är byggt

| Del | Var |
|---|---|
| Paketet `teamzone.core` 1.0.0: 7 grundfrågor (formation + 3 per spår), 66 fördjupningsfrågor, 24 lösningar, 19 varianter, 34 urvalsregler, 229 kopplingar | `assets/live_analysis/teamzone_core.json`, källa `tool/live_analysis/core_content.mjs` |
| Eksjös lagpaket `eksjo.a.core` 1.0.0: 24 anpassningar, ingen kopia av banken | `docs/content/eksjo-a-core.json` |
| Validering: kopplingstyper, varianter, anpassningar, att varje fördjupningsfråga har en koppling och varje lösning instruktion, förutsättning, risk och utvärderingsfråga | `content_validate_core.dart` |
| Frågeurval per spår | `core_questions.dart` |
| Lösningar, nivåer, varianter | `core_solutions.dart` |
| Ögonblicksbild vid aktivering | `core_context.dart` |
| Tester: 30 för motorn, PGlite-test för databasen | `test/live_analysis_core_test.dart`, `supabase/tests/live_analysis_tactical_core.local.mjs` |
| Migrering 20270611090000, **körd på testdatabasen** (inte live) | `supabase/migrations/20270611090000_live_analysis_tactical_core.sql` |

Den gamla motorn och paket 0.7.0 är orörda. Paketet säger själv vilken
metod det använder (`settings.method: "core"`), så historiska matcher
visas med sitt eget paket.

---

## Punkt 2 – aktiverings- och beroendereglerna

### Sju kopplingstyper

En koppling sitter på en fråga och pekar på en lösning, ibland på en
variant av den. Den gäller vid Ja och Ibland om inget annat sägs.

| Typ | Betyder | Antal |
|---|---|---|
| Aktiverande | En grundobservation gör lösningen relevant (grundförslag). | 92 |
| Förstärkande, primär | Frågan undersöker just den lösningen. | 53 |
| Förstärkande, sekundär | Frågan stöder lösningen lite. | 45 |
| Variantväljande | Ja eller Ibland pekar ut en variant; Nej tar bort varianten, inte lösningen. | 19 |
| Bekräftar förutsättningen | Ett Ja visar att den kritiska förutsättningen finns (bara Ja). | 7 |
| Begränsande | Ett Ja motsäger förutsättningen: ett hinder (bara Ja). | 2 |
| Riskmarkerande | Visar en risk på kortet och sänker lösningen. | 5 |
| Kontextgivande | En anmärkning på kortet, påverkar inte ordningen. | 6 |

"Bekräftar förutsättningen" är min egen typ utöver specifikationens sex.
Den behövs för att skilja "frågan stöder lösningen" från "frågan visar att
förutsättningen finns" (godkännandet punkt 7: ett Ja får inte automatiskt
betyda att förutsättningarna är uppfyllda).

### Aktivering: §12 och §14 i en uppsättning (godkännandet punkt 1)

- Allt i §14:s matris aktiverar med vikt 2.
- Det §12 nämner utöver §14 aktiverar med vikt 1:
  - Man → BAKOM
  - Blandad → ÖVERBELASTA
  - Hög → HITTA FRIA, BAKOM
  - Mellan → HITTA FRIA, RUNT, VÄND
  - Kort → STÄNG MITTEN, STYR UT, STYR IN, LÅS KANT, FÄLLA MITTEN,
    TVINGA LÅNGT, LÅS SPELARE
  - Varierad → STYR UT, KLIV, FÖRSTABOLL, ANDRABOLL, SÄKRA DJUP
  - Kant → STYR IN
- "Man-press förstärker ANVÄND MV" (§12) är förstärkande, inte
  aktiverande, eftersom §12 säger förstärks.
- En enda grundobservation räcker för att en lösning ska visas.
- Annan och Oklart aktiverar ingenting (§14).

Hela listan per observation står i paketdokumentet under "Aktivering".

### De kopplingar jag har lagt till utöver specifikationen

Alla går att ta bort i `core_content.mjs`. De behövs för att varianterna och
förutsättningarna ska kunna bli tydliga:

- **Bekräftar förutsättningen:**
  - Q_A04 → ANVÄND MV
  - Q_A06 → TREDJE MAN
  - Q_A09 och Q_A29 → VÄND
  - Q_A23 → BAKOM, inre korridor
  - Q_A24 → BAKOM, bakom backlinjen
  - Q_B09 → STYR IN
- **Hinder:** Q_B29 → FÄLLA MITTEN och STYR IN, med "Mottagaren vänder
  upp" (§13 säger det om FÄLLA MITTEN; STYR IN har samma förutsättning).
- **Risker:**
  - Q_B15 → TVINGA LÅNGT
  - Q_B22 → ANPASSA PRESS, varianterna "en till pressare" och
    "trigger"
  - Q_B27 och Q_B36 → LÅS KANT, med "Säkra bortre sidan"
- **Variant:** Q_A27 (försvarar smalt) → ÖVERBELASTA kanten, sekundär.
  Utan den kan ÖVERBELASTAs kantvariant inte bli vald i scenario 3.

---

## Punkt 3 – frågeprioriteringen

En fråga kommer med i urvalet för ett spår om en grundobservation lyfter
fram den (§10) eller om den kan säga något om en lösning som är relevant
just nu. Den får poäng så här:

| Del | Poäng | Varför (godkännandet punkt 2) |
|---|---|---|
| Varje grundobservation i §10 som lyfter fram den | +10 (långt uppspel +20) | Relevans för matchbilden. Vid långt uppspel väger mottagare, djupled och andrabollar tyngre (§10). |
| Uppspelstypen gör den irrelevant | −10 | §10: "nedprioriteras". Långt: Q_B09–B13, B02, B06. Kort: Q_B14–B18. |
| Den undersöker en relevant lösning (primärt) | +4, +2 till om lösningen är bland korten | Kan ge en användbar lösning. |
| Sekundärt stöd för en relevant lösning | +1 | |
| Den kan visa förutsättning, hinder eller risk för ett kort som stöds | +6 | Kan hitta ett viktigt hinder eller en risk. |
| Lösningen har redan ett primärt Ja | −12 | Informationsvärde: ett Ja gör samma fråga överflödig. En variant av lösningen räknas inte som samma sak. |
| Lösningen har fått ett primärt Nej | −3 | Lägre värde, men inte noll. |
| Varje redan vald fråga om samma lösning och variant | −8 | Spridning. Mjuk regel: två frågor om samma lösning går, en tredje kommer bara om inget annat är värt mer. |

- **Högst fyra** obesvarade frågor per spår.
- **Besvarade frågor tar aldrig plats** bland förslagen, inte heller
  Oklart eller svar som ska kontrolleras igen. De ligger kvar bland de
  besvarade och kan ändras där.
- **Frågan tränaren tittar på ligger kvar** (`pinned`), så ett svar på en
  annan fråga flyttar den aldrig.
- **Inga kedjor:** en fråga utlöser aldrig en följdfråga direkt. Den kan
  bara ändra poängen för andra.
- **Inget behövs till slut:** när ingen kandidat har positiv poäng är
  urvalet tomt, och appen är tyst.

**Inte överanpassat:** de sex scenarierna styrde bara två saker, båda
redovisade: vikten 20 för långt uppspel och Q_A27:s koppling till
ÖVERBELASTA kanten. Testerna kräver inte att urvalet blir exakt det i §30,
bara att det är sunt: rätt spår, obesvarat, med ett skäl och högst två
frågor per lösning. Det gäller i alla matchbilder i testerna. I scenario 1
föreslås till exempel Q_A02, Q_A18, Q_A19, Q_A20 och inte exakt §30:s
lista. Skillnaden går att motivera taktiskt, eftersom 3-4-3 lyfter fram
frågorna om wingbacks och mittbackar.

---

## Punkt 4 – lösningsprioriteringen

### Nivåer: en regel, så att samma svar aldrig ger två nivåer

| Nivå på kortet | När |
|---|---|
| **Grundförslag** | Relevant genom en eller flera grundobservationer, men utan fördjupningsstöd och inte två aktiveringar. |
| **Stöds av dina observationer** | Ett Ja eller Ibland på en fråga som undersöker lösningen, ett sekundärt Ja, eller två aktiverande grundobservationer. |
| **Rekommenderad** | Ett primärt Ja, förutsättningen bekräftad av en fråga som observerar just den, och ingen risk eller inget hinder. |

Flaggorna ligger ovanpå nivån:

- **Situationsberoende:** det primära stödet är bara Ibland. Lösningen
  stöds men blir aldrig rekommenderad på enbart Ibland. Instruktionen har
  då en "när"-text, till exempel "Attackera bakom wingback när denne
  kliver fram på vår ytterback".
- **Villkorad:** förutsättningen är inte bekräftad. Kortet visar
  förutsättningen (§19), och ingen kontrollfråga skapas.
- **Risk:** en riskkoppling gäller. Risken visas, och lösningen tappar 2
  poäng och kan inte bli rekommenderad.
- **Hinder:** en begränsande koppling gäller. Lösningen hamnar sist och
  är aldrig förstahandsval, oavsett stöd eller erfarenhet.

### Ordning

1. Hinder sist.
2. Nivå: rekommenderad, sedan stöds, sedan grundförslag.
3. Stöd från en fråga i block 2 om just den lösningen (§18 punkt 2).
4. Poäng:
   - aktivering 2 eller 1;
   - primärt Ja 8, Ibland 4, Nej −4;
   - sekundärt Ja 3, Ibland 1;
   - risk −2;
   - erfarenhet högst ±2.
5. Lösningens prioritet i paketet, och sist id.

**Tre kort per spår.** Två varianter av samma lösning visas bara om båda
står på egna Ja, som bakom wingback och bakom mittback i scenario 1. Övriga
relevanta lösningar finns i listan efter korten.

**Varianter:** en variant väljs bara när en fråga pekar ut den med Ja eller
Ibland, aldrig bara för att den är standard. Utan sådant stöd visas
grundlösningen. Nej på en variants fråga tar bort varianten, men
grundlösningen finns kvar om något annat stöder den (§16).

**Erfarenhet:** rör en lösning högst 2 poäng inom samma nivå. Den gör
aldrig en lösning relevant och flyttar den aldrig förbi ett hinder (§26).
Hur erfarenheterna räknas ihop till de ±2 byggs i T5.

**Lagets instruktion:** visas på kortet när laget har en anpassning.
Varianten kan ha en egen, annars gäller lösningens.

---

## Punkt 5 – testscenarierna

Alla tester går igenom: 30 i `live_analysis_core_test.dart` och 5
PGlite-tester för databasen. Hela förloppet svar för svar finns i
genomgångsfilen.

| Scenario | Tre kort efter alla svar | Krav från §30 |
|---|---|---|
| 1 Hög man-man i 3-4-3 | BAKOM MITTBACK, BAKOM WINGBACK, ROTERA | ✓ samma tre. ANVÄND MV finns kvar som situationsberoende. Ordningen är inte §30:s numrering: varianterna står på egna Ja. |
| 2 Mellanhög zon i 4-4-2 | VÄND (rekommenderad), IGENOM, DRIV | ✓ RUNT sänks av Q_A25 = Nej |
| 3 Lågt zon i 5-4-1 | VÄND (rekommenderad), BAKOM WINGBACK (situationsberoende), ÖVERBELASTA KANTEN | ✓ IGENOM är bara grundförslag och inte bland korten |
| 4 Kort centralt i 3+2 | LOCKA MITTBACK (ANPASSA PRESS), FÄLLA MITTEN (villkorad), STÄNG MITTEN | ✓ LÅS SPELARE inte bland korten; FÄLLA MITTEN är villkorad |
| 5 Kort kant i 4+2 | LÅS KANT, STÄNG INSIDAN, KLIV (situationsberoende) | ✓ Eksjös LÅS KANT nämner bortre YB och ytan bakom pressen |
| 6 Långt centralt i 4+1 | FÖRSTABOLL, ANDRABOLL, STÄNG MITTEN (grundförslag) | ✓ SÄKRA DJUP finns kvar men är inte bland korten; frågorna om mottagare, djupled och andrabollar kommer först |

**Andra matchbilder**, som inte användes för att ställa in vikterna
(godkännandet punkt 12):

- **4-3-3, man, hög:** Q_A06 = Ja ger TREDJE MAN som rekommendation, utan
  att något annat behöver besvaras.
- **4-2-3-1, zon, mellan:** IGENOM först, och ÖVERBELASTA mellanytan blir
  vald av Q_A07.
- **3-5-2, blandad, låg:** Q_A19 = Nej tar bort varianten bakom
  wingback, men MELLAN MITTBACKAR kommer på Q_A20. Hypotesen "Spel via
  ytterback eller andra frigjorda ytor" visas.
- **2+2, varierad, varierat:** TVINGA LÅNGT och STYR UT.
- **4+2, lång, kant:** FÖRSTABOLL och SÄKRA DJUP.
- **3+3, kort, centralt med Q_B29 = Ja:** FÄLLA MITTEN blir ett hinder och
  lämnar korten. STÄNG MITTEN går först.

**Robusthet (§31), också i testerna:**

- **En enda observation räcker:** Man, Hög, Lång eller Kant ger tre
  grundförslag och frågor.
- **Allt Oklart eller inget alls:** tyst, utan förslag och utan frågor.
- **Annan:** ger inga formations- eller strukturförslag.
- **Motsägelser:**
  - Man, men mittfältarna följer inte: ROTERA sänks.
  - Hög press utan djupledsyta: ÖVER kommer inte bland korten.
  - Rättvända mottagare: hinder för FÄLLA MITTEN.
  - Snabba spelvändningar: risk på LÅS KANT, som inte kan bli
    rekommenderad.
  - Inga andrabollar: ANDRABOLL sänks, och en hypotes om omställning
    visas.
- **Oklart är inte Nej:** poängen ändras inte, och frågan försvinner ur
  förslagen.
- **Ändrad matchbild:** från zon till man markerar zonsvaren för
  kontroll. Svaren tas inte bort, de räknas till hälften och bekräftar
  ingenting. En instruktion från kort uppspel markeras "kan ha tappat
  relevans" när uppspelet blir långt.
- **Erfarenhet:** flyttar högst 2 poäng, aldrig förbi ett hinder och gör
  aldrig en lösning relevant.
- **Ögonblicksbilden:** ryms i detaljfältet även när alla 73 frågor är
  besvarade (se punkt 11 nedan).

---

## Punkt 6 – frågeurvalet ändras efter svaren

Ur genomgångsfilen:

- **Ett Ja gör en fråga överflödig.** Blandad press och Q_A13 = Ja
  (bevakar vår 6:a) gör att Q_A01 försvinner ur förslagen. Båda handlar
  om ROTERA.
- **Ett Ja ger nästa steg.** I scenario 5 kommer Q_B27 (vänder de spelet
  när vi pressar på kanten?) in så snart LÅS KANT stöds. Frågan kan visa
  lösningens risk.
- **Oklart ersätts av en annan fråga, inte samma.** Zon och Q_A07 =
  Oklart byter Q_A07 mot Q_A11. Lösningarna ändras inte.
- **Långt uppspel byter spår helt.** I scenario 6 byts 4+1-frågorna (Q_B02,
  B08, B13, B23) direkt mot Q_B14, B16, B15, B17 när Lång registreras.
- **Nej leder vidare.** Q_A02 = Nej visar "Spel på mötande forward" som
  hypotes. Ingen följdfråga skapas.

## Punkt 7 – lösningar förstärks, sänks och byter variant

Ur genomgångsfilen, "BAKOM byter variant":

| Svar | BAKOM på kortet |
|---|---|
| Man, Hög | BAKOM (stöds, villkorad) |
| Q_A19 = Nej | BAKOM, inte wingback-varianten |
| Q_A02 = Ja | BAKOM MITTBACK (stöds, villkorad) |
| Q_A23 = Ja | INRE KORRIDOR (**rekommenderad**: Q_A23 visar att ytan finns) överst, BAKOM MITTBACK kvar |

Ur "FÄLLA MITTEN blir villkorad och sedan ett hinder": Kort + Centralt
ger stöd. Q_B09 = Ja (de tar emot felvända) lyfter den överst, men den är
villkorad. Q_B29 = Ja (de blir rättvända) gör den till ett hinder, och den
försvinner ur korten.

Ur "Ibland ger situationsberoende": Q_A04 = Ibland lyfter ANVÄND MV till
"stöds, situationsberoende", men inte till rekommenderad.

---

## Punkt 11 – databas och versionslås

Migreringen **20270611090000** är körd på testdatabasen, loggad och
kontrollerad. Den bara lägger till; ingen rad ändras eller tas bort.

- **Genomförande:** Ja, Delvis, Nej eller Oklart (`unclear`). Oklart skiljs
  från ej registrerat (null); båda räknas som otillräckligt testat.
- **Situationer:** 1, 2, 3, 4, 5+ och Oklart. De gamla värdena gäller
  fortfarande för äldre erfarenheter.
- **Variant:** erfarenheten sparar `variant_key`, så historiken hör till
  rätt variant.
- **Upprepade utvärderingar:** fortfarande en rad per instruktion. De räknas
  inte som flera oberoende test. En snabbutvärdering sparas som preliminär,
  utan krav på fördjupad utvärdering, som sedan 2026-12-13.
- **En version per match.** Den första posten som anger sitt innehåll
  låser matchen till den versionen och till de serverpaket som gällde då.
  - Alla senare poster måste ange samma version, annars stoppas de
    (`content_version_conflict`).
  - `get_analysis_content` lämnar ut de låsta paketen, även om ett nyare
    har importerats under matchen.
  - Två ledare kan alltså inte skriva med olika versioner i samma match.
  - Matcher från före låset låses vid sin nästa post.
- **4 KB:** ögonblicksbilden vid aktivering innehåller spår, svar i spåret
  och grundformationen, resultat, nivå, flaggor, variant och vilka svar
  som gjorde lösningen relevant. Testet fyller alla 73 frågor och
  kontrollerar att den blir högst 3 000 tecken. Med en instruktion på 500
  tecken ryms hela detaljfältet under 4 096. Ingenting kapas i efterhand.

## Punkt 8 – kvarstående oklarheter

**Taktiska frågor för er:**

1. **Nästan alla kort är villkorade.** Bara 7 frågor kan bekräfta en
   förutsättning, eftersom §19 säger att inga kontrollfrågor ska skapas.
   Det stämmer med specifikationen, men "villkorad" säger då lite. Förslag
   till T3: ingen etikett. Kortet visar i stället raden "Förutsättning: …"
   (det gör det redan enligt §23), och "Rekommenderad" markeras tydligt.
2. **"Behåll central kontroll" i scenario 4.** Jag har tolkat det som
   STÄNG MITTEN. Det kan också vara ANPASSA PRESS förutsättning. Vilket
   menar ni?
3. **Mina tillägg:** godkänner ni de extra kopplingarna i punkt 2
   (förutsättningar, hinder, risker och Q_A27)?
4. **Q_B09 = Ja bekräftar STYR IN men inte FÄLLA MITTEN.** Så blir det
   för att §30 säger att fällan ska vara fortsatt villkorad. Taktiskt kan
   man hävda att felvända mottagningar talar för båda.
5. **ÖVERBELASTA centralt:** ingen fråga pekar ut den, så den blir aldrig
   vald som variant. Behövs en fråga för den?
6. **Svaret "Varierat" på spelyta:** aktiverar STYR UT och STÄNG MITTEN
   enligt §14. Med Q_B33–B36 osvarade blir de grundförslag samtidigt.
   Det är rimligt, men värt att se i en riktig match.

**Tekniska frågor:**

1. **Engelska texter saknas.** `en` är just nu samma som `sv` i hela
   paketet. Valideringen kräver båda.
2. **Appen behöver hantera versionskonflikten** innan kärnan används i en
   riktig match. Byggs i T3/T5.
   - Om appen får `content_version_conflict` ska den hämta matchens låsta
     version och skicka igen, aldrig kasta svaret.
   - I dag visar den bara ett meddelande, och posten tas bort ur kön.
   - Konflikten uppstår bara om två enheter har olika paketversioner.
   - Det inbyggda baspaketet låses bara genom versionsnamnet: två
     appbyggen med olika inbyggd version krockar. Lägger vi upp
     `teamzone.core` som globalt paket på servern låses även basen per
     match.
3. **Eksjös lagpaket ligger bara i repot, inte på testdatabasen.** Den app
   som nu körs på test skulle läsa det mot fel baspaket. Paketet importeras
   när T3 kopplar in kärnan.
4. **Erfarenhetsbonusen** är byggd men inte matad. Hur tidigare
   erfarenheter i liknande matchbild räknas om till ±2, och visas som
   "Tidigare testad i 4 liknande situationer", byggs i T5.
5. **T3 (gränssnittet)** väntar på er granskning, enligt godkännandet.
