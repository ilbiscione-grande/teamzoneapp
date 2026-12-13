# Liveanalys – responsivt och adaptivt Matchläge

Status: förslag 2026-12-13, väntar på godkännande. Ingenting är byggt.
Prototyper: [live-analysis-responsive-prototype.html](live-analysis-responsive-prototype.html).
Bygger på [live-analysis-match-mode.md](live-analysis-match-mode.md) (M1–M5).

## 1. Granskning av nuvarande version

Skärmbilder togs av riktiga widgets (matchsidan i Live, med testdata och
riktiga typsnitt) i alla åtta storlekar. Testet `screenshots of Live at
eight sizes` i `test/match_live_analysis_ui_test.dart` tar dem igen. Det
körs bara med `--dart-define=SCREENS=<mapp>` och
`--dart-define=ICON_FONT=<materialicons-regular.otf>`.

| Storlek | Analys (Matchläge) | Rapportering |
|---|---|---|
| 360×640, 390×844 | Fungerar som avsett | Planläge, som förut |
| 844×390 (liggande mobil) | **Det andra spåret klipps.** Bara Vi har bollen syns, och De har bollen kräver rullning. | Fungerar |
| 768×1024 | Mobillayouten utdragen: spåren staplade, svaren i en lång rad, halva skärmen tom | Matchhuvudet, fasflikar, växeln och resultattavlan tar 300 px innan något kan rapporteras |
| 1024×768, 1280×800, 1366×768, 1920×1080 | Samma utdragna kolumn. Knappraden är sträckt över hela bredden. Matchbild, aktiva instruktioner och alternativ ligger bakom tryck fast det finns plats. | Tre rubrikrader: växeln, ett blått huvud med resultat och klocka, och sedan verktygsraden. Rapportering och analys kan aldrig ses samtidigt. |

## 2. Begränsningar i Match-modulen

1. **Rapportering och Analys är två flikar i en `IndexedStack`.** Bara en
   syns åt gången, även på en 1920 px skärm.
2. **Rapporteringen väljer layout efter fönstret, inte efter sitt eget
   utrymme.** `MediaQuery.sizeOf(context).width >= 720` avgör om den är
   bred, och `shortestSide < 600` avgör Planläge
   (`match_live_view.dart`). Lagd i en panel på 340 px i ett fönster på
   1366 px skulle den tro att den är bred. Det måste bli `LayoutBuilder`
   eller en `MediaQuery` med panelens storlek.
3. **Resultat och klocka visas två gånger på bred skärm,** i
   rapporteringens huvud och i analysens topprad.
4. **Matchläget har bara en regel för storlek** (under 480 px höjd visas
   ett spår). Bredden används inte alls.
5. **Fördjupat har egen bredd-logik** (två kolumner från 840 px) som inte
   delar något med Matchläget.
6. **Ett byte av layout får inte tappa något.** Om rapportering och
   analys flyttas mellan flik och panel när fönstret ändrar storlek,
   byggs widgetarna om från början. Det tappar sådant som är halvskrivet,
   en öppen flervalsfråga eller rapporteringens räknare. Båda måste ha en
   `GlobalKey` så att samma tillstånd följer med till den nya platsen.

## 3. Principer

- **Samma analys överallt.** En motor, en kontroller, samma komponenter
  (`MatchTrack`, `MatchActive`, `MatchRecommendation`, knappraden). Bara
  placeringen ändras. Inga funktioner kräver en viss skärm.
- **Ytan styr, inte enheten.** Besluten tas på den yta analysen faktiskt
  har (`LayoutBuilder`): bredd och höjd delas med textskalningen, så att
  stor text ger samma layout som en smalare skärm. Delad skärm,
  vikbara enheter och ett fönster som ändrar storlek följer av det.
- **Större skärm ger inte mer att göra.** Fortfarande högst två frågor
  och en rekommendation. Extra plats används för sådant som annars
  ligger bakom ett tryck: matchbilden, aktiva instruktioner, senaste
  utvärdering, alternativ, tidigare beslut och händelser.
- **Fasta platser.** Vi har bollen står alltid till vänster eller överst
  och De har bollen till höger eller under. Den aktiva instruktionen har
  en fast plats ovanför rekommendationen, så en ny rekommendation flyttar
  inte instruktionen. Ett svar byter bara frågan i sitt eget spår.
- **Ingen text klipps.** Frågor, instruktioner och förutsättningar radbryts
  i stället. Om höjden inte räcker får en panel rulla, men aldrig
  knappraden eller utvärderingsknapparna.

## 4. Layouter (se prototyperna)

Gränserna gäller den effektiva ytan, alltså bredd delad med textskala.

| Yta | Matchläge | Rapportering |
|---|---|---|
| Bredd < 600 | Som i dag: spår över spår, mittrutan fast ovanför knappraden. | En egen flik. Analysraden kan slås på. |
| Bredd ≥ 600 och höjd < 480 (liggande mobil) | Tre kolumner: Vi har bollen, De har bollen, mittrutan. Resultat och klocka flyttar upp i huvudet, och knappraden blir lägre (46 px). | En egen flik. |
| 600–1023 (stående surfplatta) | Spåren sida vid sida, matchbilden som en rad, aktiv instruktion och rekommendation sida vid sida ovanför knappraden. | En egen flik. Analysraden kan slås på. |
| ≥ 1024 | Mitten: matchbilden och spåren sida vid sida. Höger (340–420 px): aktiv instruktion, rekommendation, andra lösningar och tidigare beslut. | **En panel till vänster (340–400 px)** med resultattavla, mål, händelseknappar och de senaste händelserna. Den slås av och på med ▤ i huvudet. Den är på från 1280 px och av under det, där samma knapp slår på den. |
| ≥ 1024 med panelen på och mindre än 1280 kvar | Spåren över varandra i en kolumn bredvid panelen (som på surfplattan med panel i prototypen). | Panel. |

**Matchhuvudet på bred skärm** är en rad: bakåt, "P2012 – Yesterday
United", resultat, klocka med start och paus, ▤ rapportering, läge och
meny. Analysens topprad visar då inte resultat och minut en gång till.
Datum, fasflikar och föregående och nästa match ligger i menyn under
matchen, som på mobilen i M4.

**Fördjupat** använder samma ram: rapporteringspanelen till vänster,
Fördjupats nuvarande två kolumner till höger. Inget annat ändras i
Fördjupat.

## 5. Kombinerad rapportering och analys

- Panelen är den befintliga rapporteringen (`_MatchLiveView`) i ett
  smalt läge, inte en ny rapportering. Den har samma kö, klocka,
  offline och behörigheter. Räknare, skottkarta och Planläge nås som
  förut, i panelen eller i den hela fliken.
- **Utan flikbyte** kan man registrera en observation (spåren), en
  händelse (panelen) och utvärdera en instruktion (höger). Ett tryck på
  en händelse som behöver mer, till exempel ett byte, öppnar samma ark
  som i dag, ovanpå.
- Med panelen dold får en analytiker hela bredden. Rapporteringen finns
  då kvar bakom ▤.
- På stående surfplatta och mobil är det som i dag: växeln och
  analysraden.
- Två ledare på olika enheter (en telefon i Matchläge, en laptop med
  panelen) delar allt via samma synk, precis som i dag.

## 6. Genomförande (efter godkännande)

| Steg | Innehåll | Test |
|---|---|---|
| R1 | `LiveLayout`: en enda funktion som räknar fram layouten ur ytan och textskalan (compact, short, medium, wide, wide+panel). `GlobalKey` för rapportering och analys. | Enhetstest av alla gränser, och att tillståndet följer med vid storleksbyte |
| R2 | Matchläge: liggande mobil i tre kolumner och 600–1023 med spåren sida vid sida. | Widgettest i 844×390 och 768×1024 |
| R3 | Matchläge ≥ 1024: mitten och höger med matchbild, andra lösningar och tidigare beslut. | Widgettest i 1024×768, 1280×800, 1366×768 och 1920×1080 |
| R4 | Rapporteringspanelen: rapporteringen väljer layout efter sitt eget utrymme. Panel och ▤, ett matchhuvud på bred skärm. Fördjupat i samma ram. | Händelse i panelen och svar i spåret i samma test, rapporteringskön oförändrad |
| R5 | Verifiering: alla åtta storlekar och storleksbyte mitt i match, med skärmbilder från testmatchen på test.teamzoneapp.se och telefonen. | Manuellt och skärmbilder |

Inga migreringar behövs. Inget ändras i motor, poster eller synk.

## 7. Testning

Automatiskt, i alla åtta storlekar (360×640, 390×844, 844×390,
768×1024, 1024×768, 1280×800, 1366×768, 1920×1080), också med
textskala 1,3:

- inget overflow och ingen klippt text i spår, instruktioner eller
  förutsättningar
- svars- och utvärderingsknappar minst 48 px höga
- ett svar och en utvärdering kan göras utan rullning i Matchläge
- en ändrad fönsterstorlek mitt i en flervalsfråga och mitt i en
  rapportering tappar inget
- med panelen: en händelse och ett svar efter varandra, utan flikbyte
- två enheter: en smal och en bred, samma match, båda ser varandras svar

Manuellt i en öppnad testmatch på test.teamzoneapp.se: webbläsaren dras
från 360 till 1920 px under pågående match, på telefonen i stående och
liggande läge, och på en surfplatta om en finns. Skärmbilderna läggs i
det här dokumentet.

## 8. Att godkänna

1. Brytpunkterna i avsnitt 4 (600, 1024, 1280, och höjd 480).
2. Rapporteringspanelen till vänster från 1024 px, på som standard från
   1280 px.
3. Den aktiva instruktionen på en fast plats ovanför rekommendationen,
   på alla storlekar. På mobil gäller det när båda visas: då är
   rekommendationen en rad, som i dag.
4. Ett matchhuvud på bred skärm med resultat och klocka, där fasflikarna
   flyttar in i menyn under match.

## 9. Godkänt 2026-12-13, med kompletteringar

Användaren godkände huvudinriktningen och alla fyra besluten. Följande
kompletteringar gäller:

1. **Brytpunkterna 600, 1024, 1280 och höjd 480 är utgångspunkter.**
   Komponenternas faktiska behov avgör. Hänsyn tas till webbläsarens yta,
   textskalning, panelbredd och höjd.
2. **Rapporteringspanelen:** användarens senaste val (synlig eller dold)
   sparas per enhet och påverkar inga andra. Blir fönstret för smalt
   ligger valet kvar och används igen när det blir bredare. Layouten
   förbereds för justerbar bredd, men det krävs inte nu.
3. **Fasta platser:** den aktiva instruktionen står ovanför
   rekommendationen när de visas lodrätt, och till vänster om den när de
   visas sida vid sida. Aktiva instruktioner och utvärderingsknappar går
   före historik och alternativ.
4. **Ett gemensamt matchhuvud** utan dubblerat resultat och dubblerad
   klocka. Rapporteringspanelen börjar direkt med rapporteringen.
   Klockans kontroller finns kvar i huvudet, med befintlig logik och
   behörighet.
5. **Surfplatta:** ingen tom yta mellan spåren och instruktionerna.
   Ordningen är spår, aktiva instruktioner och rekommendation, matchbild
   och sist övrigt. Skärmen fylls inte bara för att det finns plats.
6. **Bred skärm:** högst två frågor och en rekommendation. Alternativ och
   tidigare beslut har lägre visuell prioritet och rullas separat när
   höjden inte räcker.
7. **Liggande mobil:** tre kolumner verifieras med långa frågor, många
   svar, aktiv instruktion och rekommendation. Blir kolumnerna för smala
   byts layouten.
8. **Verifiering** utöver R5:
   - långa frågor och svar
   - flera aktiva instruktioner
   - en aktiv instruktion samtidigt som en ny rekommendation
   - inga frågor och ingen rekommendation
   - textskalning
   - ändrad fönsterstorlek under rapportering
   - sparade val
   - surfplatta i båda lägena
   - laptop med och utan panel

   Testerna görs i en öppnad match. Saknas en fysisk surfplatta
   dokumenteras det som kvar.
9. **Avgränsning:** inga nya frågor eller lösningar, och inga ändringar i
   motor, datamodell eller synk utom för att bevara funktion.

## 10. Byggt (R1–R5), 2026-12-13

| Steg | Var |
|---|---|
| R1 Layoutregler, sparat panelval, GlobalKeys | `live_layout.dart`. `analysis_live_phase.dart` sparar valet under `live2.panel`. Rapporteringen och analysen har var sin `GlobalKey`. |
| R2 Liggande mobil och surfplatta | `match_mode_view.dart` (`_short`, `_medium`) och en lägre knapprad i `workspace_view.dart` |
| R3 Bred skärm | `match_mode_view.dart` (`_wide`), `match_mode_side.dart` (matchbildsrad, andra lösningar, tidigare beslut) |
| R4 Delad arbetsyta | `match_live_view.dart` (rapporteringen som panel, layout efter sitt eget utrymme), `match_live_pitch_mode.dart` (huvudet respekterar rättigheter och har knappen ▤), `SharedMatchHead` (analysen visar inte resultatet en gång till) |
| R5 Tester | `test/live_analysis_responsive_test.dart` (22 tester) och `test/match_live_analysis_ui_test.dart` (gruppen "the shared workspace", skärmbilder) |

**Avvikelser från förslaget, och varför:**

- **Bred layout från 900 px i analysens egen bredd, inte 1024.**
  Brytpunkterna gäller analysens yta. Mittdelen med två spår (minst
  280 px vardera) och högerspalten (340 px) får plats från 900 px. Den
  delade arbetsytan (fönstret) börjar fortfarande vid 1024, och panelen
  är på från 1280.
- **Låg skärm från 600 px bredd.** Tre kolumner kräver 760 px. Under det
  (till exempel liggande mobil med stor text) visas det starkaste spåret
  bredvid mittrutan, som på en låg telefon.
- **Utvärderingsknapparna två och två** när rutan är smalare än 300 px.
  Annars bröts "Fungerar" mitt i ordet i liggande läge.
- **Analysens egen topprad finns kvar på bred skärm,** men utan resultat
  och minut. Där ligger fortfarande lägesknappen, matchbilden och synken.
  Kan flyttas in i huvudet senare.
- **Panelbredd:** 360 px, och 400 px från 1800 px. Bredden räknas på ett
  enda ställe (`reportingPanelWidth`), så att den kan bli justerbar.
- **Planläge erbjuds inte i den delade arbetsytan.** Rapporteringen är
  då en panel. I flikläget och på mobil finns Planläge kvar.

**Verifierat automatiskt** i alla åtta storlekar, med textskala 1,0 och
1,3:

- **Långa texter syns hela:** långa frågor och svar (paketet förlängt i
  testet), två aktiva instruktioner (en med lång text) och en
  rekommendation samtidigt. Ingen text klipps (`didExceedMaxLines`) och
  inget overflow.
- **Knapparna räcker till:**
  - svars- och utvärderingsknappar är minst 48 px
  - utvärderingen av den senaste instruktionen och minst ett svar i varje
    synligt spår nås utan att rulla
  - ett svar och en utvärdering registreras
- **Placeringen:**
  - bred skärm: instruktionerna står över rekommendationen och spåren
    sida vid sida
  - surfplatta: instruktion och rekommendation står sida vid sida, direkt
    under spåren (mindre än 40 px emellan)
- **Tomma lägen:** inga frågor och ingen rekommendation ger en lugn text.
- **Delad arbetsyta:**
  - ett matchhuvud, ingen växel och inget dubblerat resultat
  - klockan sköts från huvudet
  - en händelse i panelen öppnar sitt ark, och ett svar bredvid
    registreras, utan flikbyte
- **Panelvalet** sparas på enheten, finns kvar när fönstret är för smalt
  och kommer tillbaka.
- **Storleksbyte mitt i matchen:** byten mellan 390×844, 844×390,
  768×1024, 1920×1080 och 1366×768 behåller samma rapportering (klocka,
  kö, räknare) och samma spår (`same` State).

Skärmbilder från testet, med riktiga widgets och typsnitt och en match
under spel:

| | |
|---|---|
| ![390×844](live-analysis-responsive/390x844-analys.png) | ![844×390](live-analysis-responsive/844x390-analys.png) |
| ![768×1024](live-analysis-responsive/768x1024-analys.png) | ![1280×800 utan panel](live-analysis-responsive/1280x800-delad-utan-panel.png) |
| ![1366×768 med panel](live-analysis-responsive/1366x768-delad-med-panel.png) | ![1920×1080 med panel](live-analysis-responsive/1920x1080-delad-med-panel.png) |

**Verifierat i en öppnad testmatch** på test.teamzoneapp.se
(byggt från 64b7a55), i webbläsaren och mitt i matchen:

- **1366×768:** delad arbetsyta med panelen. Huvudet visar "A 1–0
  söndagsmatch", klockan och målknapparna.
- **1024×768:** panelen dold som standard.
- **768×1024:** flikarna tillbaka, och i Analys står spåren sida vid
  sida.
- **390×844:** som förut.
- **844×390:** spåren sida vid sida.

Layouten bytte vid varje storlek utan omladdning, och svar och
rapportering fanns kvar.

| | |
|---|---|
| ![1366×768](live-analysis-responsive/testmatch-1366x768.jpg) | ![1024×768](live-analysis-responsive/testmatch-1024x768.jpg) |
| ![768×1024 Analys](live-analysis-responsive/testmatch-768x1024-analys.jpg) | ![844×390 Analys](live-analysis-responsive/testmatch-844x390-analys.jpg) |

**Kvar att verifiera manuellt:**

1. Telefonen i stående läge (appen installerad från 64b7a55).
2. Två ledare på olika enheter samtidigt.
3. En fysisk surfplatta. Det finns ingen här, så den står kvar som
   manuell verifiering.

## 11. Telefonen stående, surfplattan fritt (beslut 2026-12-13)

Telefonen används aldrig liggande och är låst i stående läge.
Surfplattan får vridas fritt, både stående och liggande.

Det avgörs när appen startar, av skärmens kortaste sida. Från 600 px
räknas den som en surfplatta, samma gräns som layouterna använder
(`lib/src/core/platform/orientation.dart`, anropas från
`lib/main.dart`). Testet ligger i `test/orientation_test.dart`. iOS
tillåter redan alla lägen på iPad i `Info.plist`.

Liggande telefon utgår alltså ur verifieringen. Den låga layouten
(`MatchLayout.short`) finns kvar för låga webbläsarfönster, till exempel
vid delad skärm.
